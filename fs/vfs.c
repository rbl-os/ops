#include "vfs.h"
#include "vfs_internal.h"

#include "heap.h"
#include "memutil.h"
#include "ramfs.h"
#include "smp.h"

static int mode_executable(uint32_t mode);

#define VFS_TX_BACKUP_LIMIT (1024u * 1024u)

#define VFS_LOCK_OWNER_NONE (~(uint64_t)0)
#define VFS_APIC_TOKEN_TAG (1ULL << 32)
#define VFS_LEGACY_TOKEN_TAG (2ULL << 32)

static struct smp_spinlock vfs_state_lock_word;
static volatile uint64_t vfs_state_lock_owner = VFS_LOCK_OWNER_NONE;
static volatile uint32_t vfs_state_lock_depth;

static int vfs_topology_apic_id(uint32_t leaf, uint64_t *out)
{
    uint32_t eax = leaf;
    uint32_t ebx = 0;
    uint32_t ecx = 0;
    uint32_t edx = 0;

    /* Topology leaves report the x2APIC ID for any subleaf; request 0. */
    __asm__ volatile("cpuid"
                     : "+a"(eax), "=b"(ebx), "+c"(ecx), "=d"(edx));
    if (ebx == 0u) {
        return 0;
    }
    *out = (uint64_t)edx;
    return 1;
}

/*
 * Recursive lock ownership must identify a logical CPU unambiguously.
 * Prefer the full 32-bit x2APIC ID reported by the topology leaves rather
 * than the legacy 8-bit initial APIC ID byte (which aliases on large
 * systems and in x2APIC topologies with sparse IDs).
 */
static uint64_t vfs_cpu_token(void)
{
    uint32_t eax = 0;
    uint32_t ebx = 0;
    uint32_t ecx = 0;
    uint32_t edx = 0;
    uint32_t max_leaf;
    uint64_t apic_id = 0;

    __asm__ volatile("cpuid"
                     : "+a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx));
    max_leaf = eax;
    if (max_leaf >= 0x1Fu &&
        vfs_topology_apic_id(0x1Fu, &apic_id) != 0) {
        return VFS_APIC_TOKEN_TAG | apic_id;
    }
    if (max_leaf >= 0x0Bu &&
        vfs_topology_apic_id(0x0Bu, &apic_id) != 0) {
        return VFS_APIC_TOKEN_TAG | apic_id;
    }

    eax = 1u;
    ebx = 0;
    ecx = 0;
    edx = 0;
    __asm__ volatile("cpuid"
                     : "+a"(eax), "=b"(ebx), "+c"(ecx), "=d"(edx));
    /*
     * Without x2APIC topology leaves, legacy APIC itself only provides an
     * 8-bit platform-unique ID; keep it in a tagged 64-bit token and never
     * alias it with the sentinel or an x2APIC token.
     */
    return VFS_LEGACY_TOKEN_TAG | (uint64_t)(ebx >> 24);
}

uint64_t vfs_lock_state(void)
{
    uint64_t flags;
    uint64_t token;

    __asm__ volatile("pushfq; popq %0; cli" : "=r"(flags) : : "memory");
    token = vfs_cpu_token();
    if (__atomic_load_n(&vfs_state_lock_owner, __ATOMIC_ACQUIRE) == token &&
        __atomic_load_n(&vfs_state_lock_depth, __ATOMIC_ACQUIRE) != 0u) {
        __atomic_add_fetch(&vfs_state_lock_depth, 1u, __ATOMIC_RELAXED);
        return flags;
    }
    smp_spin_lock(&vfs_state_lock_word);
    __atomic_store_n(&vfs_state_lock_owner, token, __ATOMIC_RELEASE);
    __atomic_store_n(&vfs_state_lock_depth, 1u, __ATOMIC_RELEASE);
    return flags;
}

void vfs_unlock_state(uint64_t flags)
{
    uint32_t depth = __atomic_load_n(&vfs_state_lock_depth, __ATOMIC_ACQUIRE);

    if (depth != 0u) {
        depth--;
        __atomic_store_n(&vfs_state_lock_depth, depth, __ATOMIC_RELEASE);
        if (depth == 0u) {
            __atomic_store_n(&vfs_state_lock_owner, VFS_LOCK_OWNER_NONE,
                             __ATOMIC_RELEASE);
            smp_spin_unlock(&vfs_state_lock_word);
        }
    }
    if ((flags & (1ULL << 9)) != 0) {
        __asm__ volatile("sti" : : : "memory");
    }
}

static size_t copy_string(char *destination, size_t capacity,
                          const char *source)
{
    size_t index = 0;

    if (destination == 0 || capacity == 0) {
        return 0;
    }

    if (source != 0) {
        while (source[index] != '\0' && index + 1 < capacity) {
            destination[index] = source[index];
            ++index;
        }
    }

    destination[index] = '\0';
    return index;
}

/*
 * All user-facing string helpers are deliberately bounded.  A missing NUL
 * within the VFS maximum is treated as an invalid/overlong string rather
 * than walking off the end of the caller's buffer.
 */
static int bounded_string_length(const char *text, size_t maximum,
                                 size_t *out_length)
{
    size_t index;

    if (text == 0 || out_length == 0) {
        return -1;
    }
    for (index = 0; index < maximum; ++index) {
        if (text[index] == '\0') {
            *out_length = index;
            return 0;
        }
    }
    return -1;
}

size_t vfs_strlen(const char *text)
{
    size_t length = 0;

    if (bounded_string_length(text, VFS_PATH_MAX, &length) != 0) {
        return VFS_PATH_MAX;
    }
    return length;
}

int vfs_streq(const char *left, const char *right)
{
    size_t left_length;
    size_t right_length;
    size_t index;

    if (left == 0 || right == 0) {
        return 0;
    }
    if (bounded_string_length(left, VFS_PATH_MAX, &left_length) != 0 ||
        bounded_string_length(right, VFS_PATH_MAX, &right_length) != 0) {
        return 0;
    }
    if (left_length != right_length) {
        return 0;
    }
    for (index = 0; index < left_length; ++index) {
        if (left[index] != right[index]) {
            return 0;
        }
    }
    return 1;
}

static int utf8_continuation(unsigned char value)
{
    return value >= 0x80u && value <= 0xBFu;
}

static int unicode_control_rejected(uint32_t cp)
{
    if (cp < 0x20u || cp == 0x7Fu) {
        return 1;
    }
    /* C1 controls U+0080..U+009F. */
    if (cp >= 0x80u && cp <= 0x9Fu) {
        return 1;
    }
    /* Soft hyphen / format controls. */
    if (cp == 0x00ADu || cp == 0x061Cu || cp == 0x180Eu) {
        return 1;
    }
    /*
     * Combining marks and variation selectors are rejected so visually
     * identical NFC/NFD and emoji/text presentation sequences cannot
     * create distinct colliding names.
     */
    {
        static const struct {
            uint32_t first;
            uint32_t last;
        } combining_ranges[] = {
            {0x0300u, 0x036Fu}, {0x0483u, 0x0489u},
            /* Hangul Jamo blocks used by NFD Hangul decomposition. */
            {0x1100u, 0x11FFu}, {0xA960u, 0xA97Fu},
            {0xD7B0u, 0xD7FFu},
            {0x0591u, 0x05BDu}, {0x05BFu, 0x05BFu},
            {0x05C1u, 0x05C2u}, {0x05C4u, 0x05C5u},
            {0x05C7u, 0x05C7u}, {0x0610u, 0x061Au},
            {0x064Bu, 0x065Fu}, {0x0670u, 0x0670u},
            {0x06D6u, 0x06DCu}, {0x06DFu, 0x06E4u},
            {0x06E7u, 0x06E8u}, {0x06EAu, 0x06EDu},
            {0x0711u, 0x0711u}, {0x0730u, 0x074Au},
            {0x07A6u, 0x07B0u}, {0x07EBu, 0x07F3u},
            {0x0816u, 0x0819u}, {0x081Bu, 0x0823u},
            {0x0825u, 0x0827u}, {0x0829u, 0x082Du},
            {0x0859u, 0x085Bu}, {0x08D3u, 0x0903u},
            {0x093Au, 0x094Fu}, {0x0951u, 0x0957u},
            {0x0962u, 0x0963u}, {0x0981u, 0x0983u},
            {0x09BCu, 0x09BCu}, {0x09BEu, 0x09C4u},
            {0x09C7u, 0x09C8u}, {0x09CBu, 0x09CDu},
            {0x09D7u, 0x09D7u}, {0x09E2u, 0x09E3u},
            {0x0A01u, 0x0A03u}, {0x0A3Cu, 0x0A3Cu},
            {0x0A3Eu, 0x0A42u}, {0x0A47u, 0x0A48u},
            {0x0A4Bu, 0x0A4Du}, {0x0A51u, 0x0A51u},
            {0x0A70u, 0x0A71u}, {0x0A75u, 0x0A75u},
            {0x0A81u, 0x0A83u}, {0x0ABCu, 0x0ABCu},
            {0x0ABEu, 0x0AC5u}, {0x0AC7u, 0x0AC9u},
            {0x0ACBu, 0x0ACDu}, {0x0AE2u, 0x0AE3u},
            {0x0B01u, 0x0B03u}, {0x0B3Cu, 0x0B3Cu},
            {0x0B3Eu, 0x0B44u}, {0x0B47u, 0x0B48u},
            {0x0B4Bu, 0x0B4Du}, {0x0B55u, 0x0B57u},
            {0x0B62u, 0x0B63u}, {0x0B82u, 0x0B82u},
            {0x0BBEu, 0x0BC2u}, {0x0BC6u, 0x0BC8u},
            {0x0BCAu, 0x0BCDu}, {0x0BD7u, 0x0BD7u},
            {0x0C00u, 0x0C04u}, {0x0C3Eu, 0x0C44u},
            {0x0C46u, 0x0C48u}, {0x0C4Au, 0x0C4Du},
            {0x0C55u, 0x0C56u}, {0x0C62u, 0x0C63u},
            {0x0C81u, 0x0C83u}, {0x0CBCu, 0x0CBCu},
            {0x0CBEu, 0x0CC4u}, {0x0CC6u, 0x0CC8u},
            {0x0CCAu, 0x0CCDu}, {0x0CD5u, 0x0CD6u},
            {0x0CE2u, 0x0CE3u}, {0x0D00u, 0x0D03u},
            {0x0D3Bu, 0x0D4Du}, {0x0D57u, 0x0D57u},
            {0x0D62u, 0x0D63u}, {0x0D81u, 0x0D83u},
            {0x0DCAu, 0x0DCAu}, {0x0DCFu, 0x0DD4u},
            {0x0DD6u, 0x0DD6u}, {0x0DD8u, 0x0DDFu},
            {0x0DF2u, 0x0DF3u}, {0x0E31u, 0x0E31u},
            {0x0E34u, 0x0E3Au}, {0x0E47u, 0x0E4Eu},
            {0x0EB1u, 0x0EB1u}, {0x0EB4u, 0x0EBCu},
            {0x0EC8u, 0x0ECDu}, {0x0F18u, 0x0F19u},
            {0x0F35u, 0x0F35u}, {0x0F37u, 0x0F37u},
            {0x0F39u, 0x0F39u}, {0x0F3Eu, 0x0F3Fu},
            {0x0F71u, 0x0F84u}, {0x0F86u, 0x0F87u},
            {0x0F8Du, 0x0F97u}, {0x0F99u, 0x0FBCu},
            {0x0FC6u, 0x0FC6u}, {0x102Bu, 0x103Eu},
            {0x1056u, 0x1059u}, {0x105Eu, 0x1060u},
            {0x1062u, 0x1064u}, {0x1067u, 0x106Du},
            {0x1071u, 0x1074u}, {0x1082u, 0x108Du},
            {0x108Fu, 0x108Fu}, {0x109Au, 0x109Du},
            {0x135Du, 0x135Fu}, {0x1712u, 0x1714u},
            {0x1732u, 0x1734u}, {0x1752u, 0x1753u},
            {0x1772u, 0x1773u}, {0x17B4u, 0x17D3u},
            {0x17DDu, 0x17DDu}, {0x180Bu, 0x180Du},
            {0x1885u, 0x1886u}, {0x18A9u, 0x18A9u},
            {0x1920u, 0x192Bu}, {0x1930u, 0x193Bu},
            {0x1A17u, 0x1A1Bu}, {0x1A55u, 0x1A5Eu},
            {0x1A60u, 0x1A7Cu}, {0x1A7Fu, 0x1A7Fu},
            {0x1AB0u, 0x1AFFu}, {0x1B00u, 0x1B04u},
            {0x1B34u, 0x1B44u}, {0x1B6Bu, 0x1B73u},
            {0x1B80u, 0x1B82u}, {0x1BA1u, 0x1BADu},
            {0x1BE6u, 0x1BF3u}, {0x1C24u, 0x1C37u},
            {0x1CD0u, 0x1CD2u}, {0x1CD4u, 0x1CE8u},
            {0x1CEDu, 0x1CEDu}, {0x1CF2u, 0x1CF4u},
            {0x1CF7u, 0x1CF9u}, {0x1DC0u, 0x1DFFu},
            {0x20D0u, 0x20F0u}, {0x2CEFu, 0x2CF1u},
            {0x2D7Fu, 0x2D7Fu}, {0x2DE0u, 0x2DFFu},
            {0x302Au, 0x302Fu}, {0x3099u, 0x309Au},
            {0xA66Fu, 0xA672u}, {0xA674u, 0xA67Du},
            {0xA69Eu, 0xA69Fu}, {0xA6F0u, 0xA6F1u},
            {0xA802u, 0xA802u}, {0xA806u, 0xA806u},
            {0xA80Bu, 0xA80Bu}, {0xA823u, 0xA827u},
            {0xA880u, 0xA881u}, {0xA8B4u, 0xA8C5u},
            {0xA8E0u, 0xA8F1u}, {0xA8FFu, 0xA8FFu},
            {0xA926u, 0xA92Du}, {0xA947u, 0xA951u},
            {0xA980u, 0xA983u}, {0xA9B3u, 0xA9C0u},
            {0xA9E5u, 0xA9E5u}, {0xAA29u, 0xAA36u},
            {0xAA43u, 0xAA43u}, {0xAA4Cu, 0xAA4Du},
            {0xAA7Bu, 0xAA7Du}, {0xAAB0u, 0xAAB0u},
            {0xAAB2u, 0xAAB4u}, {0xAAB7u, 0xAAB8u},
            {0xAABEu, 0xAABFu}, {0xAAC1u, 0xAAC1u},
            {0xAAEBu, 0xAAEFu}, {0xAAF5u, 0xAAF6u},
            {0xABE3u, 0xABEAu}, {0xABECu, 0xABEDu},
            {0xFB1Eu, 0xFB1Eu}, {0xFE00u, 0xFE0Fu},
            {0xFE20u, 0xFE2Fu}, {0x101FDu, 0x101FDu},
            {0x102E0u, 0x102E0u}, {0x10376u, 0x1037Au},
            {0x10A01u, 0x10A03u}, {0x10A05u, 0x10A06u},
            {0x10A0Cu, 0x10A0Fu}, {0x10A38u, 0x10A3Fu},
            {0x10AE5u, 0x10AE6u}, {0x10D24u, 0x10D27u},
            {0x10EABu, 0x10EACu}, {0x10F46u, 0x10F50u},
            {0x11000u, 0x11002u}, {0x11038u, 0x11046u},
            {0x1107Fu, 0x11082u}, {0x110B0u, 0x110BAu},
            {0x11100u, 0x11102u}, {0x11127u, 0x11134u},
            {0x11145u, 0x11146u}, {0x11173u, 0x11173u},
            {0x11180u, 0x11182u}, {0x111B3u, 0x111C0u},
            {0x111C9u, 0x111CCu}, {0x1122Cu, 0x11237u},
            {0x1123Eu, 0x1123Eu}, {0x112DFu, 0x112EAu},
            {0x11300u, 0x11303u}, {0x1133Bu, 0x1133Cu},
            {0x1133Eu, 0x11344u}, {0x11347u, 0x11348u},
            {0x1134Bu, 0x1134Du}, {0x11357u, 0x11357u},
            {0x11362u, 0x11363u}, {0x11366u, 0x1136Cu},
            {0x11370u, 0x11374u}, {0x11435u, 0x11446u},
            {0x1145Eu, 0x1145Eu}, {0x114B0u, 0x114C3u},
            {0x115AFu, 0x115B5u}, {0x115B8u, 0x115C0u},
            {0x115DCu, 0x115DDu}, {0x11630u, 0x11640u},
            {0x116ABu, 0x116B7u}, {0x1171Du, 0x1172Bu},
            {0x1182Cu, 0x1183Au}, {0x11930u, 0x11935u},
            {0x11937u, 0x11938u}, {0x1193Bu, 0x1193Eu},
            {0x11940u, 0x11940u}, {0x11942u, 0x11943u},
            {0x119D1u, 0x119D7u}, {0x119DAu, 0x119E0u},
            {0x119E4u, 0x119E4u}, {0x11A01u, 0x11A0Au},
            {0x11A33u, 0x11A39u}, {0x11A3Bu, 0x11A3Eu},
            {0x11A47u, 0x11A47u}, {0x11A51u, 0x11A5Bu},
            {0x11A8Au, 0x11A99u}, {0x11C2Fu, 0x11C36u},
            {0x11C38u, 0x11C3Fu}, {0x11C92u, 0x11CA7u},
            {0x11CA9u, 0x11CB6u}, {0x11D31u, 0x11D36u},
            {0x11D3Au, 0x11D3Au}, {0x11D3Cu, 0x11D3Du},
            {0x11D3Fu, 0x11D45u}, {0x11D47u, 0x11D47u},
            {0x11D8Au, 0x11D8Eu}, {0x11D90u, 0x11D91u},
            {0x11D93u, 0x11D97u}, {0x11EF3u, 0x11EF6u},
            {0x16AF0u, 0x16AF4u}, {0x16B30u, 0x16B36u},
            {0x16F4Fu, 0x16F4Fu}, {0x16F51u, 0x16F87u},
            {0x16F8Fu, 0x16F92u}, {0x1BC9Du, 0x1BC9Eu},
            {0x1D165u, 0x1D169u}, {0x1D16Du, 0x1D172u},
            {0x1D17Bu, 0x1D182u}, {0x1D185u, 0x1D18Bu},
            {0x1D1AAu, 0x1D1ADu}, {0x1D242u, 0x1D244u},
            {0x1DA00u, 0x1DA36u}, {0x1DA3Bu, 0x1DA6Cu},
            {0x1DA75u, 0x1DA75u}, {0x1DA84u, 0x1DA84u},
            {0x1DA9Bu, 0x1DA9Fu}, {0x1DAA1u, 0x1DAAFu},
            {0x1E000u, 0x1E006u}, {0x1E008u, 0x1E018u},
            {0x1E01Bu, 0x1E021u}, {0x1E023u, 0x1E024u},
            {0x1E026u, 0x1E02Au}, {0x1E130u, 0x1E136u},
            {0x1E2ECu, 0x1E2EFu}, {0x1E8D0u, 0x1E8D6u},
            {0x1E944u, 0x1E94Au}, {0xE0100u, 0xE01EFu}
        };
        size_t range_index;

        for (range_index = 0;
             range_index < sizeof(combining_ranges) /
                               sizeof(combining_ranges[0]);
             ++range_index) {
            if (cp >= combining_ranges[range_index].first &&
                cp <= combining_ranges[range_index].last) {
                return 1;
            }
        }
    }
    /* Zero width and bidi embedding/override/isolate controls. */
    if (cp >= 0x200Bu && cp <= 0x200Fu) {
        return 1;
    }
    /* Line and paragraph separators plus bidi formatting block. */
    if (cp >= 0x2028u && cp <= 0x202Eu) {
        return 1;
    }
    if (cp >= 0x2060u && cp <= 0x206Fu) {
        return 1;
    }
    if (cp == 0xFEFFu || (cp >= 0xFFF9u && cp <= 0xFFFBu)) {
        return 1;
    }
    /* Unicode tags and variation selectors supplement. */
    if (cp >= 0xE0000u && cp <= 0xE007Fu) {
        return 1;
    }
    return 0;
}

static int path_bytes_valid(const char *text, size_t length)
{
    size_t index = 0;

    while (index < length) {
        unsigned char value = (unsigned char)text[index];
        uint32_t cp;
        size_t width;

        if (value < 0x80u) {
            if (unicode_control_rejected(value) != 0) {
                return 0;
            }
            ++index;
            continue;
        }
        if (value >= 0xC2u && value <= 0xDFu) {
            if (index + 1u >= length ||
                utf8_continuation((unsigned char)text[index + 1u]) == 0) {
                return 0;
            }
            cp = ((uint32_t)(value & 0x1Fu) << 6) |
                 (uint32_t)((unsigned char)text[index + 1u] & 0x3Fu);
            width = 2u;
        } else if (value == 0xE0u) {
            unsigned char second;

            if (index + 2u >= length) {
                return 0;
            }
            second = (unsigned char)text[index + 1u];
            if (second < 0xA0u || second > 0xBFu ||
                utf8_continuation((unsigned char)text[index + 2u]) == 0) {
                return 0;
            }
            cp = ((uint32_t)(value & 0x0Fu) << 12) |
                 ((uint32_t)(second & 0x3Fu) << 6) |
                 (uint32_t)((unsigned char)text[index + 2u] & 0x3Fu);
            width = 3u;
        } else if ((value >= 0xE1u && value <= 0xECu) ||
                   (value >= 0xEEu && value <= 0xEFu)) {
            if (index + 2u >= length ||
                utf8_continuation((unsigned char)text[index + 1u]) == 0 ||
                utf8_continuation((unsigned char)text[index + 2u]) == 0) {
                return 0;
            }
            cp = ((uint32_t)(value & 0x0Fu) << 12) |
                 ((uint32_t)((unsigned char)text[index + 1u] & 0x3Fu) << 6) |
                 (uint32_t)((unsigned char)text[index + 2u] & 0x3Fu);
            width = 3u;
        } else if (value == 0xEDu) {
            unsigned char second;

            if (index + 2u >= length) {
                return 0;
            }
            second = (unsigned char)text[index + 1u];
            if (second < 0x80u || second > 0x9Fu ||
                utf8_continuation((unsigned char)text[index + 2u]) == 0) {
                return 0;
            }
            cp = ((uint32_t)(value & 0x0Fu) << 12) |
                 ((uint32_t)(second & 0x3Fu) << 6) |
                 (uint32_t)((unsigned char)text[index + 2u] & 0x3Fu);
            width = 3u;
        } else if (value == 0xF0u) {
            unsigned char second;

            if (index + 3u >= length) {
                return 0;
            }
            second = (unsigned char)text[index + 1u];
            if (second < 0x90u || second > 0xBFu ||
                utf8_continuation((unsigned char)text[index + 2u]) == 0 ||
                utf8_continuation((unsigned char)text[index + 3u]) == 0) {
                return 0;
            }
            cp = ((uint32_t)(value & 0x07u) << 18) |
                 ((uint32_t)(second & 0x3Fu) << 12) |
                 ((uint32_t)((unsigned char)text[index + 2u] & 0x3Fu) << 6) |
                 (uint32_t)((unsigned char)text[index + 3u] & 0x3Fu);
            width = 4u;
        } else if (value >= 0xF1u && value <= 0xF3u) {
            if (index + 3u >= length ||
                utf8_continuation((unsigned char)text[index + 1u]) == 0 ||
                utf8_continuation((unsigned char)text[index + 2u]) == 0 ||
                utf8_continuation((unsigned char)text[index + 3u]) == 0) {
                return 0;
            }
            cp = ((uint32_t)(value & 0x07u) << 18) |
                 ((uint32_t)((unsigned char)text[index + 1u] & 0x3Fu) << 12) |
                 ((uint32_t)((unsigned char)text[index + 2u] & 0x3Fu) << 6) |
                 (uint32_t)((unsigned char)text[index + 3u] & 0x3Fu);
            width = 4u;
        } else if (value == 0xF4u) {
            unsigned char second;

            if (index + 3u >= length) {
                return 0;
            }
            second = (unsigned char)text[index + 1u];
            if (second < 0x80u || second > 0x8Fu ||
                utf8_continuation((unsigned char)text[index + 2u]) == 0 ||
                utf8_continuation((unsigned char)text[index + 3u]) == 0) {
                return 0;
            }
            cp = ((uint32_t)(value & 0x07u) << 18) |
                 ((uint32_t)(second & 0x3Fu) << 12) |
                 ((uint32_t)((unsigned char)text[index + 2u] & 0x3Fu) << 6) |
                 (uint32_t)((unsigned char)text[index + 3u] & 0x3Fu);
            width = 4u;
        } else {
            return 0;
        }
        if (unicode_control_rejected(cp) != 0) {
            return 0;
        }
        index += width;
    }

    return 1;
}

static int name_valid(const char *name)
{
    size_t length;
    size_t index;

    if (bounded_string_length(name, VFS_NAME_MAX, &length) != 0) {
        return 0;
    }
    if (length == 0) {
        return 0;
    }
    if (vfs_streq(name, ".") || vfs_streq(name, "..")) {
        return 0;
    }
    if (path_bytes_valid(name, length) == 0) {
        return 0;
    }
    for (index = 0; index < length; ++index) {
        unsigned char value = (unsigned char)name[index];

        if (value == '/') {
            return 0;
        }
    }

    return 1;
}

int vfs_name_valid(const char *name)
{
    return name_valid(name);
}

static int starts_with(const char *text, const char *prefix)
{
    size_t index = 0;

    while (prefix[index] != '\0') {
        if (text[index] != prefix[index]) {
            return 0;
        }
        ++index;
    }

    return 1;
}

static int equals_mount_boundary(struct vfs *vfs,
                                 const char segments[VFS_MAX_SEGMENTS][VFS_NAME_MAX],
                                 int count)
{
    char candidate[VFS_PATH_MAX];
    size_t output = 0;

    if (vfs == 0 || count <= 0) {
        return 0;
    }

    for (int index = 0; index < count; ++index) {
        size_t part_length = vfs_strlen(segments[index]);

        if (output + 1u + part_length >= sizeof(candidate)) {
            return 0;
        }
        candidate[output++] = '/';
        memcpy(candidate + output, segments[index], part_length);
        output += part_length;
    }
    candidate[output] = '\0';

    for (uint32_t index = 0; index < VFS_MAX_MOUNTS; ++index) {
        if (vfs->mounts[index].used != 0 &&
            vfs_streq(vfs->mounts[index].path, candidate)) {
            return 1;
        }
    }
    return 0;
}

static int normalize_path_internal(const char *path, size_t length, char *out,
                                   struct vfs *vfs, int reject_escape)
{
    char segments[VFS_MAX_SEGMENTS][VFS_NAME_MAX];
    int count = 0;
    size_t input = 0;
    size_t output = 0;

    if (out == 0 || path == 0 || length == 0 ||
        length >= VFS_PATH_MAX) {
        return -1;
    }
    for (size_t index = 0; index < length; ++index) {
        if (path[index] == '\0') {
            return -1;
        }
    }
    if (path_bytes_valid(path, length) == 0) {
        return -1;
    }

    while (input < length) {
        size_t start;
        size_t part_length;

        while (input < length && path[input] == '/') {
            ++input;
        }
        if (input >= length) {
            break;
        }

        start = input;
        while (input < length && path[input] != '/') {
            ++input;
        }
        part_length = input - start;

        if (part_length == 1 && path[start] == '.') {
            continue;
        }
        if (part_length == 2 && path[start] == '.' &&
            path[start + 1] == '.') {
            if (count == 0) {
                if (reject_escape != 0) {
                    return -1;
                }
                continue;
            }
            if (vfs != 0 && equals_mount_boundary(vfs, segments, count)) {
                return -1;
            }
            --count;
            continue;
        }

        if (part_length >= VFS_NAME_MAX) {
            return -1;
        }
        if (count >= VFS_MAX_SEGMENTS) {
            return -1;
        }
        memcpy(segments[count], path + start, part_length);
        segments[count][part_length] = '\0';
        ++count;
    }

    if (count == 0) {
        out[0] = '/';
        out[1] = '\0';
        return 0;
    }

    if (length <= VFS_PATH_MAX) {
        for (int index = 0; index < count; ++index) {
            size_t part_length = vfs_strlen(segments[index]);

            if (output + 1u + part_length >= VFS_PATH_MAX) {
                return -1;
            }
            out[output++] = '/';
            memcpy(out + output, segments[index], part_length);
            output += part_length;
        }
    }
    out[output] = '\0';

    return 0;
}

int vfs_normalize_path(const char *path, char *out)
{
    size_t length;

    if (bounded_string_length(path, VFS_PATH_MAX, &length) != 0) {
        return -1;
    }
    return normalize_path_internal(path, length, out, 0, 1);
}

int vfs_normalize_path_len(const char *path, size_t length, char *out)
{
    if (path == 0) {
        return -1;
    }
    return normalize_path_internal(path, length, out, 0, 1);
}

static int normalize_vfs_path(struct vfs *vfs, const char *path, char *out)
{
    size_t length;

    if (bounded_string_length(path, VFS_PATH_MAX, &length) != 0) {
        return -1;
    }
    return normalize_path_internal(path, length, out, vfs, 1);
}

int vfs_path_split(const char *path, char *parent, char *name)
{
    char normalized[VFS_PATH_MAX];
    size_t length;
    size_t split;

    if (parent == 0 || name == 0 ||
        vfs_normalize_path(path, normalized) != 0) {
        return -1;
    }
    /* vfs_normalize_path() rejects leading ".." escapes consistently. */

    length = vfs_strlen(normalized);
    if (length == 0 || vfs_streq(normalized, "/")) {
        return -1;
    }

    split = length;
    while (split > 0 && normalized[split - 1] != '/') {
        --split;
    }

    if (name_valid(normalized + split) == 0) {
        return -1;
    }
    copy_string(name, VFS_NAME_MAX, normalized + split);

    if (split == 1) {
        copy_string(parent, VFS_PATH_MAX, "/");
    } else {
        size_t parent_length = split - 1;

        if (parent_length >= VFS_PATH_MAX) {
            return -1;
        }
        memcpy(parent, normalized, parent_length);
        parent[parent_length] = '\0';
    }

    return 0;
}

static struct vfs_node *vfs_node_create_internal(const char *name,
                                                 enum vfs_node_type type,
                                                 uint32_t mode,
                                                 int allow_root_name)
{
    struct vfs_node *node;

    if (allow_root_name != 0) {
        if (name == 0 || vfs_streq(name, "/") == 0) {
            return 0;
        }
    } else if (name_valid(name) == 0) {
        return 0;
    }
    if (type != VFS_NODE_DIR && type != VFS_NODE_FILE &&
        type != VFS_NODE_DEV) {
        return 0;
    }
    /*
     * Mode validation rejects setuid/setgid/sticky and any other bits
     * outside the owner/group/other permission triplet.  Permission checks
     * below intentionally enforce only the owner triplet (0400/0200/0100)
     * under RBOS's single-user credential model.
     */
    if (mode > 0777u) {
        return 0;
    }

    node = (struct vfs_node *)kzalloc(sizeof(*node));
    if (node == 0) {
        return 0;
    }

    copy_string(node->name, VFS_NAME_MAX, name);
    node->type = type;
    node->mode = mode;
    node->refs = 1;
    node->root_node = allow_root_name != 0 ? 1u : 0u;

    return node;
}

struct vfs_node *vfs_node_create(const char *name, enum vfs_node_type type,
                                 uint32_t mode)
{
    return vfs_node_create_internal(name, type, mode, 0);
}

struct vfs_node *vfs_node_create_root(const char *name,
                                      enum vfs_node_type type,
                                      uint32_t mode)
{
    return vfs_node_create_internal(name, type, mode, 1);
}

void vfs_node_retain(struct vfs_node *node)
{
    uint64_t lock_flags;

    if (node == 0) {
        return;
    }
    lock_flags = vfs_lock_state();
    if (node->refs != 0u && node->refs < ~(uint32_t)0) {
        node->refs++;
    }
    vfs_unlock_state(lock_flags);
}

static int vfs_sibling_pointer_valid(struct vfs_node *node)
{
    return node != 0 &&
           heap_pointer_valid(node, sizeof(*node)) != 0;
}

static void vfs_break_sibling_cycle(struct vfs_node *head)
{
    struct vfs_node *slow = head;
    struct vfs_node *fast = head;
    uint32_t steps = 0;

    if (head == 0 ||
        heap_pointer_valid(head, sizeof(*head)) == 0) {
        return;
    }
    while (steps <= VFS_MAX_DIR_ENTRIES * 2u) {
        struct vfs_node *next1 = fast->next_sibling;
        struct vfs_node *next2;

        if (next1 == 0 ||
            vfs_sibling_pointer_valid(next1) == 0) {
            return;
        }
        next2 = next1->next_sibling;
        if (next2 == 0 ||
            vfs_sibling_pointer_valid(next2) == 0) {
            return;
        }
        slow = slow->next_sibling;
        fast = next2;
        if (slow == fast) {
            struct vfs_node *entry = head;
            struct vfs_node *previous;
            uint32_t cycle_guard = 0;

            while (entry != fast && cycle_guard < VFS_MAX_DIR_ENTRIES &&
                   vfs_sibling_pointer_valid(entry) != 0) {
                entry = entry->next_sibling;
                cycle_guard++;
            }
            if (entry != fast) {
                return;
            }
            previous = entry;
            cycle_guard = 0;
            while (previous->next_sibling != entry &&
                   cycle_guard < VFS_MAX_DIR_ENTRIES &&
                   vfs_sibling_pointer_valid(previous->next_sibling) != 0) {
                previous = previous->next_sibling;
                cycle_guard++;
            }
            if (previous->next_sibling == entry) {
                previous->next_sibling = 0;
            }
            return;
        }
        steps++;
    }
}

void vfs_node_release(struct vfs_node *node)
{
    struct vfs_node *child;
    uint64_t lock_flags;

    if (node == 0) {
        return;
    }
    lock_flags = vfs_lock_state();
    if (node->refs == 0) {
        vfs_unlock_state(lock_flags);
        return;
    }

    node->refs--;
    if (node->refs != 0) {
        vfs_unlock_state(lock_flags);
        return;
    }

    child = node->first_child;
    node->first_child = 0;
    vfs_break_sibling_cycle(child);
    {
        uint32_t child_guard = 0;

        while (child != 0 && child_guard < VFS_MAX_DIR_ENTRIES) {
            struct vfs_node *next;

            if (heap_pointer_valid(child, sizeof(*child)) == 0) {
                break;
            }
            next = child->next_sibling;
            if (next != 0 &&
                heap_pointer_valid(next, sizeof(*next)) == 0) {
                next = 0;
            }
            child->parent = 0;
            child->next_sibling = 0;
            vfs_node_release(child);
            child = next;
            child_guard++;
        }
    }

    if (node->ops != 0 && node->ops->release != 0) {
        node->ops->release(node);
    }
    if (node->data != 0) {
        kfree(node->data);
        node->data = 0;
        node->capacity = 0;
    }
    node->size = 0;
    kfree(node);
    vfs_unlock_state(lock_flags);
}

static struct vfs_node *vfs_node_find_child_locked(struct vfs_node *parent,
                                                    const char *name)
{
    struct vfs_node *cursor;
    size_t name_length;

    if (parent == 0 || parent->type != VFS_NODE_DIR || name == 0 ||
        bounded_string_length(name, VFS_NAME_MAX, &name_length) != 0 ||
        name_length == 0) {
        return 0;
    }
    cursor = parent->first_child;
    {
        uint32_t guard = 0;

        while (cursor != 0 && guard < VFS_MAX_DIR_ENTRIES) {
            if (heap_pointer_valid(cursor, sizeof(*cursor)) == 0) {
                return 0;
            }
            if (vfs_streq(cursor->name, name)) {
                return cursor;
            }
            cursor = cursor->next_sibling;
            guard++;
        }
    }
    return 0;
}

int vfs_node_add_child(struct vfs_node *parent, struct vfs_node *child)
{
    struct vfs_node *cursor;
    uint32_t children = 0;
    uint32_t depth;
    uint64_t lock_flags;

    if (parent == 0 || child == 0 || parent == child ||
        parent->type != VFS_NODE_DIR ||
        (child->type != VFS_NODE_DIR && child->type != VFS_NODE_FILE &&
         child->type != VFS_NODE_DEV)) {
        return -1;
    }
    lock_flags = vfs_lock_state();

    /*
     * Reject reparenting and ancestor/descendant cycles before touching
     * quota accounting or sibling links.  A node with a parent is already
     * owned by that directory; re-attaching it would alias the tree.
     */
    if (child->parent != 0 || child->next_sibling != 0 ||
        child->fs_quota_counted != 0u || child->fs_registered != 0u ||
        (parent->ops != 0
             ? child->ops != parent->ops
             : (child->ops != 0 && child->ops->reserve_node != 0)) ||
        (child->fs_data != 0 && child->fs_data != parent->fs_data) ||
        (child->type == VFS_NODE_DEV &&
         (child->size != 0 || child->fs_accounted_size != 0 ||
          (parent->ops != 0 && parent->ops->reserve_node != 0 &&
           child->private != 0)))) {
        vfs_unlock_state(lock_flags);
        return -1;
    }
    cursor = parent;
    for (depth = 0; cursor != 0; ++depth) {
        if (cursor == child || depth > VFS_MAX_SEGMENTS * 4u) {
            vfs_unlock_state(lock_flags);
            return -1;
        }
        cursor = cursor->parent;
    }

    cursor = parent->first_child;
    {
        struct vfs_node *tail = 0;

        while (cursor != 0) {
            if (children >= VFS_MAX_DIR_ENTRIES ||
                heap_pointer_valid(cursor, sizeof(*cursor)) == 0 ||
                vfs_streq(cursor->name, child->name)) {
                vfs_unlock_state(lock_flags);
                return -1;
            }
            tail = cursor;
            cursor = cursor->next_sibling;
            ++children;
        }
        if (children >= VFS_MAX_DIR_ENTRIES) {
            vfs_unlock_state(lock_flags);
            return -1;
        }
        if (parent->ops != 0 && parent->ops->reserve_node != 0) {
            if (parent->ops->reserve_node(parent) != 0) {
                vfs_unlock_state(lock_flags);
                return -1;
            }
        }

        /*
         * The complete sibling chain was validated and its tail captured
         * before reserving quota; linking cannot fail after the reservation,
         * so node quota can never leak on a late append error.
         */
        child->parent = parent;
        child->next_sibling = 0;
        if (tail == 0) {
            parent->first_child = child;
        } else {
            tail->next_sibling = child;
        }
    }
    if (parent->ops != 0 && parent->ops->reserve_node != 0) {
        child->fs_quota_counted = 1u;
    }
    vfs_unlock_state(lock_flags);
    return 0;
}

struct vfs_node *vfs_node_find_child(struct vfs_node *parent,
                                     const char *name)
{
    struct vfs_node *result;
    uint64_t lock_flags;

    if (parent == 0 || parent->type != VFS_NODE_DIR || name == 0) {
        return 0;
    }

    lock_flags = vfs_lock_state();
    result = vfs_node_find_child_locked(parent, name);
    if (result != 0 && result->refs != 0u &&
        result->refs < ~(uint32_t)0) {
        result->refs++;
    } else if (result != 0 && result->refs == 0u) {
        result = 0;
    }
    vfs_unlock_state(lock_flags);
    return result;
}

static struct vfs_node *vfs_node_lookup_locked(struct vfs_node *root,
                                               const char *path)
{
    char normalized[VFS_PATH_MAX];
    char segment[VFS_NAME_MAX];
    struct vfs_node *current = root;
    size_t path_length = 0;
    size_t index = 0;

    if (root == 0 ||
        bounded_string_length(path, VFS_PATH_MAX, &path_length) != 0 ||
        normalize_path_internal(path, path_length, normalized, 0, 1) != 0) {
        return 0;
    }
    if (vfs_streq(normalized, "/")) {
        return root;
    }

    while (normalized[index] != '\0') {
        size_t start;
        size_t length;

        while (normalized[index] == '/') {
            ++index;
        }
        if (normalized[index] == '\0') {
            break;
        }

        start = index;
        while (normalized[index] != '\0' && normalized[index] != '/') {
            ++index;
        }
        length = index - start;
        if (length >= VFS_NAME_MAX) {
            return 0;
        }
        if (current->type != VFS_NODE_DIR ||
            mode_executable(current->mode) == 0) {
            return 0;
        }

        memcpy(segment, normalized + start, length);
        segment[length] = '\0';

        {
            struct vfs_node *directory = current;

            current = vfs_node_find_child_locked(directory, segment);
            if (current == 0 && directory->type == VFS_NODE_DIR &&
                directory->ops != 0 && directory->ops->lookup != 0) {
                if (directory->ops->lookup(directory, segment) == 0) {
                    current = vfs_node_find_child_locked(directory,
                                                         segment);
                }
            }
        }
        if (current == 0) {
            return 0;
        }
    }

    return current;
}

struct vfs_node *vfs_node_lookup(struct vfs_node *root, const char *path)
{
    struct vfs_node *result;
    uint64_t lock_flags;

    if (root == 0 || path == 0) {
        return 0;
    }
    lock_flags = vfs_lock_state();
    result = vfs_node_lookup_locked(root, path);
    if (result != 0 && result->refs != 0u &&
        result->refs < ~(uint32_t)0) {
        result->refs++;
    } else if (result != 0 && result->refs == 0u) {
        result = 0;
    }
    vfs_unlock_state(lock_flags);
    return result;
}

int vfs_node_set_data_unchecked(struct vfs_node *node,
                                       const void *data, uint32_t length)
{
    uint8_t *buffer;
    uint64_t lock_flags;

    if (node == 0 || length > VFS_MAX_FILE_BYTES) {
        return -1;
    }
    if (length == 0) {
        lock_flags = vfs_lock_state();
        if (node->data != 0) {
            kfree(node->data);
        }
        node->data = 0;
        node->capacity = 0;
        node->size = 0;
        vfs_unlock_state(lock_flags);
        return 0;
    }
    if (data == 0) {
        return -1;
    }

    buffer = (uint8_t *)kmalloc(length);
    if (buffer == 0) {
        return -1;
    }
    memcpy(buffer, data, length);

    lock_flags = vfs_lock_state();
    if (node->data != 0) {
        kfree(node->data);
    }
    node->data = buffer;
    node->capacity = length;
    node->size = length;
    vfs_unlock_state(lock_flags);
    return 0;
}

static int restore_file_content(struct vfs_node *node, uint64_t old_size,
                                const uint8_t *backup, uint32_t backup_length);

static int node_replace_data_locked(struct vfs_node *node, const void *data,
                                    uint32_t length)
{
    const struct vfs_ops *ops;
    uint8_t *backup = 0;
    uint64_t old_size;
    uint32_t written = 0;
    uint32_t restored = 0;

    if (node == 0 || node->ops == 0 || node->ops->write == 0 ||
        node->ops->truncate == 0 ||
        (length > 0 && data == 0) ||
        length > VFS_MAX_FILE_BYTES) {
        return -1;
    }
    ops = node->ops;
    old_size = node->size;
    if (old_size > 0xFFFFFFFFULL) {
        return -1;
    }
    {
        uint32_t backup_length =
            (uint64_t)length < old_size ? length : (uint32_t)old_size;

        if (backup_length > VFS_TX_BACKUP_LIMIT) {
            return -1;
        }
        if (backup_length > 0) {
            uint32_t got = 0;

            if (ops->read == 0) {
                return -1;
            }
            backup = (uint8_t *)kmalloc(backup_length);
            if (backup == 0) {
                return -1;
            }
            if (ops->read(node, 0u, backup, backup_length, &got) != 0 ||
                got != backup_length) {
                kfree(backup);
                return -1;
            }
        }
        if (length > 0) {
            if (ops->write(node, 0u, data, length, &written) != 0 ||
                written != length) {
                if (restore_file_content(node, old_size, backup,
                                         backup_length) != 0) {
                    restored = 1u;
                }
                if (backup != 0) {
                    kfree(backup);
                }
                (void)restored;
                return -1;
            }
        }
        if (ops->truncate(node, length) != 0) {
            if (restore_file_content(node, old_size, backup,
                                     backup_length) != 0) {
                restored = 1u;
            }
            if (backup != 0) {
                kfree(backup);
            }
            (void)restored;
            return -1;
        }
    }
    (void)restored;
    if (backup != 0) {
        kfree(backup);
    }
    return 0;
}

int vfs_node_set_data(struct vfs_node *node, const void *data, uint32_t length)
{
    uint64_t lock_flags;
    int result;

    if (node == 0 || length > VFS_MAX_FILE_BYTES) {
        return -1;
    }
    lock_flags = vfs_lock_state();
    if (node->ops != 0) {
        result = node_replace_data_locked(node, data, length);
    } else {
        result = vfs_node_set_data_unchecked(node, data, length);
    }
    vfs_unlock_state(lock_flags);
    return result;
}

int vfs_node_read_data_unchecked(struct vfs_node *node, uint64_t offset,
                                 void *buffer, uint32_t length,
                                 uint32_t *out_length)
{
    uint32_t available;
    uint64_t lock_flags;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    lock_flags = vfs_lock_state();
    *out_length = 0;
    if (length == 0) {
        vfs_unlock_state(lock_flags);
        return 0;
    }
    if (buffer == 0 || offset >= node->size) {
        vfs_unlock_state(lock_flags);
        return buffer == 0 ? -1 : 0;
    }
    if (node->data == 0) {
        vfs_unlock_state(lock_flags);
        return -1;
    }

    available = (uint32_t)(node->size - offset);
    if (length > available) {
        length = available;
    }

    memcpy(buffer, node->data + offset, length);
    *out_length = length;
    vfs_unlock_state(lock_flags);

    return 0;
}

int vfs_node_read_data(struct vfs_node *node, uint64_t offset, void *buffer,
                       uint32_t length, uint32_t *out_length)
{
    uint64_t lock_flags;
    int result;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    lock_flags = vfs_lock_state();
    *out_length = 0;
    if (node->ops != 0) {
        if (node->ops->read == 0) {
            result = -1;
        } else {
            result = node->ops->read(node, offset, buffer, length,
                                     out_length);
        }
    } else {
        result = vfs_node_read_data_unchecked(node, offset, buffer, length,
                                              out_length);
    }
    vfs_unlock_state(lock_flags);
    return result;
}

int vfs_node_write_data_unchecked(struct vfs_node *node,
                                         uint64_t offset,
                                         const void *buffer, uint32_t length,
                                         uint32_t *out_length)
{
    uint64_t end;
    uint64_t rounded;
    uint32_t new_capacity;
    uint8_t *grown;
    uint64_t lock_flags;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    *out_length = 0;
    if (length == 0) {
        return 0;
    }
    if (buffer == 0) {
        return -1;
    }
    if (offset > VFS_MAX_FILE_BYTES ||
        (uint64_t)length > VFS_MAX_FILE_BYTES - offset) {
        return -1;
    }
    end = offset + (uint64_t)length;
    if (end > VFS_MAX_FILE_BYTES) {
        return -1;
    }

    lock_flags = vfs_lock_state();
    if (node->size > VFS_MAX_FILE_BYTES ||
        node->size > node->capacity) {
        vfs_unlock_state(lock_flags);
        return -1;
    }

    {
        uint8_t *snapshot = 0;
        const uint8_t *source = (const uint8_t *)buffer;

        if (node->data != 0) {
            uintptr_t data_start = (uintptr_t)node->data;
            uintptr_t data_end = data_start + (uintptr_t)node->capacity;
            uintptr_t source_start = (uintptr_t)buffer;
            uintptr_t source_end = source_start + (uintptr_t)length;

            if (source_end > source_start &&
                data_end > data_start &&
                source_start < data_end && data_start < source_end) {
                snapshot = (uint8_t *)kmalloc(length);
                if (snapshot == 0) {
                    vfs_unlock_state(lock_flags);
                    return -1;
                }
                memcpy(snapshot, buffer, length);
                source = snapshot;
            }
        }

        if (end > node->capacity) {
            rounded = ((uint64_t)end + 255ULL) & ~255ULL;
            if (rounded > VFS_MAX_FILE_BYTES) {
                if (snapshot != 0) {
                    kfree(snapshot);
                }
                vfs_unlock_state(lock_flags);
                return -1;
            }
            new_capacity = (uint32_t)rounded;
            grown = (uint8_t *)kmalloc(new_capacity);
            if (grown == 0) {
                if (snapshot != 0) {
                    kfree(snapshot);
                }
                vfs_unlock_state(lock_flags);
                return -1;
            }
            memset(grown, 0, new_capacity);
            if (node->data != 0 && node->size > 0) {
                uint64_t copy = node->size;

                if (copy > new_capacity) {
                    copy = new_capacity;
                }
                memcpy(grown, node->data, (size_t)copy);
            }
            if (node->data != 0) {
                kfree(node->data);
            }
            node->data = grown;
            node->capacity = new_capacity;
        }

        if (offset > node->size) {
            memset(node->data + node->size, 0,
                   (size_t)(offset - node->size));
        }
        memcpy(node->data + offset, source, length);
        if (snapshot != 0) {
            kfree(snapshot);
        }
    }
    if (end > node->size) {
        node->size = end;
    }
    *out_length = length;
    vfs_unlock_state(lock_flags);

    return 0;
}

int vfs_node_write_data(struct vfs_node *node, uint64_t offset,
                        const void *buffer, uint32_t length,
                        uint32_t *out_length)
{
    uint64_t lock_flags;
    int result;

    if (node == 0 || out_length == 0) {
        return -1;
    }
    *out_length = 0;
    lock_flags = vfs_lock_state();
    if (node->ops != 0) {
        if (node->ops->write == 0) {
            result = -1;
        } else {
            result = node->ops->write(node, offset, buffer, length,
                                      out_length);
        }
    } else {
        result = vfs_node_write_data_unchecked(node, offset, buffer, length,
                                               out_length);
    }
    vfs_unlock_state(lock_flags);
    return result;
}

int vfs_node_truncate_data_unchecked(struct vfs_node *node,
                                            uint64_t size)
{
    uint64_t lock_flags;

    if (node == 0 || size > VFS_MAX_FILE_BYTES) {
        return -1;
    }
    lock_flags = vfs_lock_state();
    if (node->size > VFS_MAX_FILE_BYTES ||
        node->size > node->capacity) {
        vfs_unlock_state(lock_flags);
        return -1;
    }

    if (size == 0) {
        if (node->data != 0) {
            kfree(node->data);
        }
        node->data = 0;
        node->capacity = 0;
        node->size = 0;
        vfs_unlock_state(lock_flags);
        return 0;
    }

    if (size > node->size && size > node->capacity) {
        uint64_t rounded = (size + 255ULL) & ~255ULL;
        uint8_t *grown;
        uint32_t new_capacity;

        if (rounded > VFS_MAX_FILE_BYTES) {
            vfs_unlock_state(lock_flags);
            return -1;
        }
        new_capacity = (uint32_t)rounded;
        grown = (uint8_t *)kmalloc(new_capacity);
        if (grown == 0) {
            vfs_unlock_state(lock_flags);
            return -1;
        }
        memset(grown, 0, new_capacity);
        if (node->data != 0 && node->size > 0) {
            memcpy(grown, node->data, (size_t)node->size);
        }
        if (node->data != 0) {
            kfree(node->data);
        }
        node->data = grown;
        node->capacity = new_capacity;
    }

    if (size > node->size) {
        if (node->data == 0) {
            vfs_unlock_state(lock_flags);
            return -1;
        }
        memset(node->data + node->size, 0, (size_t)(size - node->size));
    }

    node->size = size;
    vfs_unlock_state(lock_flags);
    return 0;
}

int vfs_node_truncate_data(struct vfs_node *node, uint64_t size)
{
    uint64_t lock_flags;
    int result;

    if (node == 0) {
        return -1;
    }
    lock_flags = vfs_lock_state();
    if (node->ops != 0) {
        if (node->ops->truncate == 0) {
            result = -1;
        } else {
            result = node->ops->truncate(node, size);
        }
    } else {
        result = vfs_node_truncate_data_unchecked(node, size);
    }
    vfs_unlock_state(lock_flags);
    return result;
}

int vfs_node_set_data_raw(struct vfs_node *node, const void *data,
                          uint32_t length)
{
    if (node != 0 && node->ops != 0) {
        return -1;
    }
    return vfs_node_set_data_unchecked(node, data, length);
}

int vfs_node_write_data_raw(struct vfs_node *node, uint64_t offset,
                            const void *buffer, uint32_t length,
                            uint32_t *out_length)
{
    if (node != 0 && node->ops != 0) {
        if (out_length != 0) {
            *out_length = 0;
        }
        return -1;
    }
    return vfs_node_write_data_unchecked(node, offset, buffer, length,
                                         out_length);
}

int vfs_node_truncate_data_raw(struct vfs_node *node, uint64_t size)
{
    if (node != 0 && node->ops != 0) {
        return -1;
    }
    return vfs_node_truncate_data_unchecked(node, size);
}

void vfs_init(struct vfs *vfs, const char *name)
{
    VFS_LOCK_GUARD();

    if (vfs == 0) {
        return;
    }

    memset(vfs, 0, sizeof(*vfs));
    copy_string(vfs->name, sizeof(vfs->name), name);
    vfs->root = vfs_node_create_root("/", VFS_NODE_DIR, 0755u);
    if (vfs->root != 0) {
        vfs->root->ops = ramfs_ops();
    }
    vfs->next_inode = 1;
}

struct vfs_node *vfs_root(struct vfs *vfs)
{
    struct vfs_node *root;
    VFS_LOCK_GUARD();

    if (vfs == 0) {
        return 0;
    }

    root = vfs->root;
    if (root != 0 && root->refs != 0u &&
        root->refs < ~(uint32_t)0) {
        root->refs++;
    } else {
        root = 0;
    }
    return root;
}

/*
 * RBOS VFS currently models a single-user (owner/root) credential context.
 * Enforce the owner permission triplet rather than the union of owner, group
 * and other bits so group/other-only modes do not grant access to the caller.
 */
static int mode_readable(uint32_t mode)
{
    return (mode & 0400u) != 0;
}

static int mode_writable(uint32_t mode)
{
    return (mode & 0200u) != 0;
}

static int mode_executable(uint32_t mode)
{
    return (mode & 0100u) != 0;
}

static int normalize_open_flags(uint32_t *flags)
{
    uint32_t value;

    if (flags == 0) {
        return -1;
    }
    value = *flags;
    /* Preserve the historical numeric value 3 as write-only append. */
    if (value == 3u) {
        *flags = VFS_O_WRITE_APPEND;
        return 0;
    }
    if ((value & ~(uint32_t)(VFS_O_ACCESS_MASK | VFS_O_APPEND)) != 0) {
        return -1;
    }
    if ((value & VFS_O_ACCESS_MASK) == VFS_O_ACCESS_MASK) {
        return -1;
    }
    *flags = value;
    return 0;
}

static int flags_is_append(uint32_t flags)
{
    return (flags & VFS_O_APPEND) != 0;
}

static int flags_can_read(uint32_t flags)
{
    uint32_t access = flags & VFS_O_ACCESS_MASK;

    return access == VFS_O_READ || access == VFS_O_RDWR;
}

static int flags_can_write(uint32_t flags)
{
    uint32_t access = flags & VFS_O_ACCESS_MASK;

    return access == VFS_O_WRITE || access == VFS_O_RDWR;
}

static int access_allowed(const struct vfs_node *node, uint32_t flags)
{
    if (node == 0) {
        return 0;
    }
    if (flags_can_read(flags) != 0 && mode_readable(node->mode) == 0) {
        return 0;
    }
    if (flags_can_write(flags) != 0 && mode_writable(node->mode) == 0) {
        return 0;
    }
    return 1;
}

static void node_attach_fs(struct vfs_node *node, struct vfs_node *root)
{
    if (node == 0) {
        return;
    }
    node->fs_data = root != 0 ? root->fs_data : 0;
    if (node->ops != 0 && node->ops->retain != 0) {
        node->ops->retain(node);
    }
}

static const struct vfs_mount *resolve_mount(struct vfs *vfs,
                                             const char *normalized,
                                             struct vfs_node **root,
                                             const char **relative,
                                             const struct vfs_ops **ops)
{
    const struct vfs_mount *best = 0;
    size_t best_length = 0;

    for (uint32_t index = 0; index < VFS_MAX_MOUNTS; ++index) {
        const struct vfs_mount *mount = &vfs->mounts[index];
        size_t length;

        if (mount->used == 0) {
            continue;
        }
        if (vfs_streq(mount->path, "/")) {
            continue;
        }

        length = vfs_strlen(mount->path);
        if (vfs_streq(normalized, mount->path) ||
            (starts_with(normalized, mount->path) &&
             normalized[length] == '/')) {
            if (length > best_length) {
                best = mount;
                best_length = length;
            }
        }
    }

    if (best == 0) {
        *root = vfs->root;
        *relative = normalized;
        *ops = 0;
        return 0;
    }

    *root = best->root;
    if (vfs_streq(normalized, best->path)) {
        *relative = "/";
    } else {
        *relative = normalized + best_length;
    }
    *ops = best->ops;

    return best;
}

/*
 * Internal borrowed lookup.  Callers must hold the recursive VFS lock (all
 * public VFS entry points do via VFS_LOCK_GUARD).  The returned pointer is
 * only valid until the caller releases that lock unless separately retained.
 */
static struct vfs_node *vfs_lookup_borrowed(struct vfs *vfs,
                                            const char *path)
{
    char normalized[VFS_PATH_MAX];
    struct vfs_node *root;
    const char *relative;
    const struct vfs_ops *ops;
    struct vfs_node *node;

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized) != 0) {
        return 0;
    }
    (void)resolve_mount(vfs, normalized, &root, &relative, &ops);
    node = vfs_node_lookup_locked(root, relative);
    if (node != 0 && node->type == VFS_NODE_DIR &&
        mode_executable(node->mode) == 0) {
        return 0;
    }
    return node;
}

int vfs_mount(struct vfs *vfs, const char *path, struct vfs_node *root,
              const char *type, int writable, const struct vfs_ops *ops)
{
    char normalized[VFS_PATH_MAX];
    struct vfs_mount *slot = 0;
    uint32_t index;
    VFS_LOCK_GUARD();

    if (vfs == 0 || root == 0 || root->type != VFS_NODE_DIR ||
        root->root_node == 0 || root->parent != 0 ||
        root->next_sibling != 0 || root->ops == 0 || ops == 0 ||
        ops != root->ops) {
        return -1;
    }
    if (normalize_vfs_path(vfs, path, normalized) != 0) {
        return -1;
    }
    if (vfs_streq(normalized, "/")) {
        return -1;
    }

    for (index = 0; index < VFS_MAX_MOUNTS; ++index) {
        struct vfs_mount *existing = &vfs->mounts[index];

        if (existing->used == 0 || existing->root == 0) {
            continue;
        }
        if (existing->root == root ||
            (root->fs_data != 0 &&
             existing->root->fs_data == root->fs_data)) {
            return -1;
        }
    }

    if (vfs_mkdir_p(vfs, normalized, 0755u) != 0) {
        return -1;
    }
    {
        struct vfs_node *mountpoint = vfs_lookup_borrowed(vfs, normalized);

        if (mountpoint == 0 || mountpoint->type != VFS_NODE_DIR ||
            mode_executable(mountpoint->mode) == 0 ||
            mode_writable(mountpoint->mode) == 0) {
            return -1;
        }
    }

    for (index = 0; index < VFS_MAX_MOUNTS; ++index) {
        if (vfs->mounts[index].used != 0 &&
            vfs_streq(vfs->mounts[index].path, normalized)) {
            slot = &vfs->mounts[index];
            break;
        }
        if (slot == 0 && vfs->mounts[index].used == 0) {
            slot = &vfs->mounts[index];
        }
    }

    if (slot == 0) {
        return -1;
    }

    /* The mount table owns its own reference to the root. */
    vfs_node_retain(root);
    for (index = 0; index < VFS_MAX_MOUNTS; ++index) {
        struct vfs_mount *existing = &vfs->mounts[index];

        if (existing->used == 0) {
            continue;
        }
        /*
         * Replacing a mount path replaces only that mount.  Descendant
         * mounts are independent registrations and must remain visible.
         */
        if (vfs_streq(existing->path, normalized)) {
            struct vfs_node *old_root = existing->root;

            memset(existing, 0, sizeof(*existing));
            if (old_root != 0) {
                vfs_node_release(old_root);
            }
        }
    }

    memset(slot, 0, sizeof(*slot));
    slot->used = 1;
    slot->writable = writable != 0;
    copy_string(slot->path, VFS_PATH_MAX, normalized);
    copy_string(slot->type, sizeof(slot->type), type);
    slot->ops = ops;
    slot->root = root;
    vfs->stats.mounts++;

    return 0;
}

int vfs_mounted(struct vfs *vfs, const char *path)
{
    char normalized[VFS_PATH_MAX];
    struct vfs_node *root;
    const char *relative;
    const struct vfs_ops *ops;
    VFS_LOCK_GUARD();

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized) != 0) {
        return 0;
    }

    return resolve_mount(vfs, normalized, &root, &relative, &ops) != 0;
}

struct vfs_node *vfs_lookup(struct vfs *vfs, const char *path)
{
    struct vfs_node *node;
    VFS_LOCK_GUARD();

    node = vfs_lookup_borrowed(vfs, path);
    if (node == 0) {
        return 0;
    }
    /*
     * Retain while the VFS lock still protects the node, then hand the
     * caller an owned reference.  A concurrent unlink can only drop the
     * directory entry reference; this reference keeps the node alive until
     * the caller calls vfs_node_release().
     */
    if (node->refs == 0u || node->refs == ~(uint32_t)0) {
        return 0;
    }
    node->refs++;
    return node;
}

int vfs_mkdir(struct vfs *vfs, const char *path, uint32_t mode)
{
    char normalized[VFS_PATH_MAX];
    char parent_path[VFS_PATH_MAX];
    char name[VFS_NAME_MAX];
    struct vfs_node *root;
    struct vfs_node *parent;
    struct vfs_node *existing;
    struct vfs_node *node;
    const char *relative;
    const struct vfs_ops *ops;
    const struct vfs_mount *mount;
    VFS_LOCK_GUARD();

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized) != 0 ||
        mode > 0777u) {
        return -1;
    }
    if (vfs_streq(normalized, "/")) {
        return 0;
    }

    mount = resolve_mount(vfs, normalized, &root, &relative, &ops);
    if (mount != 0 && mount->writable == 0) {
        return -1;
    }
    if (vfs_streq(relative, "/")) {
        return 0;
    }

    if (vfs_path_split(relative, parent_path, name) != 0) {
        return -1;
    }

    parent = vfs_node_lookup_locked(root, parent_path);
    if (parent == 0 || parent->type != VFS_NODE_DIR ||
        mode_executable(parent->mode) == 0 ||
        mode_writable(parent->mode) == 0) {
        return -1;
    }

    existing = vfs_node_find_child_locked(parent, name);
    if (existing != 0) {
        return existing->type == VFS_NODE_DIR ? 0 : -1;
    }

    node = vfs_node_create(name, VFS_NODE_DIR, mode);
    if (node == 0) {
        return -1;
    }
    node->ops = mount != 0 ? mount->ops : root->ops;
    if (vfs_node_add_child(parent, node) != 0) {
        vfs_node_release(node);
        return -1;
    }
    node_attach_fs(node, root);

    vfs->stats.mkdirs++;
    return 0;
}

int vfs_mkdir_p(struct vfs *vfs, const char *path, uint32_t mode)
{
    char normalized[VFS_PATH_MAX];
    char current[VFS_PATH_MAX];
    size_t index = 0;
    size_t output = 0;
    VFS_LOCK_GUARD();

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized) != 0 ||
        mode > 0777u) {
        return -1;
    }
    if (vfs_streq(normalized, "/")) {
        return 0;
    }

    current[output++] = '/';
    current[output] = '\0';

    while (normalized[index] != '\0') {
        size_t start;
        size_t length;

        while (normalized[index] == '/') {
            ++index;
        }
        if (normalized[index] == '\0') {
            break;
        }

        start = index;
        while (normalized[index] != '\0' && normalized[index] != '/') {
            ++index;
        }
        length = index - start;
        if (length + output + 2 >= VFS_PATH_MAX) {
            return -1;
        }

        if (output > 1) {
            current[output++] = '/';
        }
        memcpy(current + output, normalized + start, length);
        output += length;
        current[output] = '\0';

        {
            struct vfs_node *existing = vfs_lookup_borrowed(vfs, current);

            if (existing != 0) {
                if (existing->type != VFS_NODE_DIR) {
                    return -1;
                }
                continue;
            }
        }

        if (vfs_mkdir(vfs, current, mode) != 0) {
            return -1;
        }
    }

    return 0;
}

int vfs_create(struct vfs *vfs, const char *path, uint32_t mode)
{
    char normalized[VFS_PATH_MAX];
    char parent_path[VFS_PATH_MAX];
    char name[VFS_NAME_MAX];
    struct vfs_node *root;
    struct vfs_node *parent;
    struct vfs_node *existing;
    struct vfs_node *node;
    const char *relative;
    const struct vfs_ops *ops;
    const struct vfs_mount *mount;
    VFS_LOCK_GUARD();

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized) != 0 ||
        mode > 0777u) {
        return -1;
    }
    if (vfs_streq(normalized, "/")) {
        return -1;
    }

    mount = resolve_mount(vfs, normalized, &root, &relative, &ops);
    if (mount != 0 && mount->writable == 0) {
        return -1;
    }

    if (vfs_path_split(relative, parent_path, name) != 0) {
        return -1;
    }

    parent = vfs_node_lookup_locked(root, parent_path);
    if (parent == 0 || parent->type != VFS_NODE_DIR ||
        mode_executable(parent->mode) == 0 ||
        mode_writable(parent->mode) == 0) {
        return -1;
    }

    existing = vfs_node_find_child_locked(parent, name);
    if (existing != 0) {
        return existing->type == VFS_NODE_DIR ? -1 : 0;
    }

    node = vfs_node_create(name, VFS_NODE_FILE, mode);
    if (node == 0) {
        return -1;
    }
    node->ops = mount != 0 ? mount->ops : root->ops;
    if (vfs_node_add_child(parent, node) != 0) {
        vfs_node_release(node);
        return -1;
    }
    node_attach_fs(node, root);

    vfs->stats.creates++;
    return 0;
}

static int restore_file_content(struct vfs_node *node, uint64_t old_size,
                                const uint8_t *backup, uint32_t backup_length)
{
    uint32_t restored = 0;

    if (node == 0 || node->ops == 0 || node->ops->truncate == 0 ||
        node->ops->write == 0) {
        return -1;
    }
    if (backup_length != 0 && backup == 0) {
        return -1;
    }
    if (old_size > 0 && old_size > 0xFFFFFFFFULL) {
        return -1;
    }
    if ((uint64_t)backup_length > old_size) {
        return -1;
    }
    /*
     * Restore the overwritten prefix before trimming back to the original
     * size.  If truncation fails the prefix is still consistent and the
     * caller observes failure instead of silently accepting corruption.
     */
    if (backup_length != 0) {
        if (node->ops->write(node, 0, backup, backup_length,
                             &restored) != 0 ||
            restored != backup_length) {
            return -1;
        }
    }
    if (node->ops->truncate(node, old_size) != 0) {
        return -1;
    }
    return 0;
}

int vfs_write_file(struct vfs *vfs, const char *path, const void *data,
                   uint32_t length)
{
    char normalized[VFS_PATH_MAX];
    char parent_path[VFS_PATH_MAX];
    char name[VFS_NAME_MAX];
    struct vfs_node *node;
    struct vfs_node *parent;
    struct vfs_node *mount_root;
    const char *relative;
    const struct vfs_ops *mount_ops;
    const struct vfs_mount *mount;
    uint8_t *backup = 0;
    uint64_t old_size = 0;
    uint32_t written = 0;
    int created = 0;
    int has_truncate = 0;
    int result = -1;
    VFS_LOCK_GUARD();

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized) != 0) {
        return -1;
    }
    if ((uint64_t)length > VFS_MAX_FILE_BYTES ||
        (length > 0 && data == 0)) {
        return -1;
    }
    if (vfs_streq(normalized, "/")) {
        return -1;
    }
    if (vfs_path_split(normalized, parent_path, name) != 0) {
        return -1;
    }
    parent = vfs_lookup_borrowed(vfs, parent_path);
    if (parent == 0 || parent->type != VFS_NODE_DIR ||
        mode_executable(parent->mode) == 0 ||
        mode_writable(parent->mode) == 0) {
        return -1;
    }

    node = vfs_lookup_borrowed(vfs, normalized);
    if (node == 0) {
        if (vfs_create(vfs, normalized, 0644u) != 0) {
            return -1;
        }
        node = vfs_lookup_borrowed(vfs, normalized);
        created = 1;
    }
    if (node == 0 || node->type == VFS_NODE_DIR ||
        mode_writable(node->mode) == 0) {
        if (created != 0) {
            (void)vfs_unlink(vfs, normalized);
        }
        return -1;
    }

    mount = resolve_mount(vfs, normalized, &mount_root, &relative, &mount_ops);
    if (mount != 0 && mount->writable == 0) {
        if (created != 0) {
            (void)vfs_unlink(vfs, normalized);
        }
        return -1;
    }

    if (node->ops == 0 || node->ops->write == 0) {
        if (created != 0) {
            (void)vfs_unlink(vfs, normalized);
        }
        return -1;
    }

    old_size = node->size;
    if (node->type == VFS_NODE_FILE) {
        if (node->ops->truncate == 0 ||
            (old_size > 0 && old_size > 0xFFFFFFFFULL)) {
            if (created != 0) {
                (void)vfs_unlink(vfs, normalized);
            }
            return -1;
        }
        has_truncate = 1;
    }
    if (has_truncate != 0 && old_size > 0) {
        uint32_t backup_length =
            (uint64_t)length < old_size ? length : (uint32_t)old_size;
        uint32_t got = 0;

        if (backup_length > VFS_TX_BACKUP_LIMIT) {
            if (created != 0) {
                (void)vfs_unlink(vfs, normalized);
            }
            return -1;
        }
        if (backup_length > 0) {
            if (node->ops->read == 0) {
                if (created != 0) {
                    (void)vfs_unlink(vfs, normalized);
                }
                return -1;
            }
            backup = (uint8_t *)kmalloc(backup_length);
            if (backup == 0) {
                if (created != 0) {
                    (void)vfs_unlink(vfs, normalized);
                }
                return -1;
            }
            if (node->ops->read(node, 0, backup, backup_length,
                                &got) != 0 ||
                got != backup_length) {
                kfree(backup);
                if (created != 0) {
                    (void)vfs_unlink(vfs, normalized);
                }
                return -1;
            }
        }
        {
            uint32_t backup_length_local = backup_length;

            if (length > 0) {
                if (node->ops->write(node, 0, data, length,
                                     &written) != 0 ||
                    written != length) {
                    if (created != 0) {
                        (void)vfs_unlink(vfs, normalized);
                    } else if (has_truncate != 0) {
                        (void)restore_file_content(node, old_size, backup,
                                                   backup_length_local);
                    }
                    if (backup != 0) {
                        kfree(backup);
                    }
                    return -1;
                }
            }
            if (has_truncate != 0) {
                if (node->ops->truncate(node, length) != 0) {
                    if (created != 0) {
                        (void)vfs_unlink(vfs, normalized);
                    } else {
                        (void)restore_file_content(node, old_size, backup,
                                                   backup_length_local);
                    }
                    if (backup != 0) {
                        kfree(backup);
                    }
                    return -1;
                }
            }
        }
    } else {
        if (length > 0) {
            if (node->ops->write(node, 0, data, length, &written) != 0 ||
                written != length) {
                if (created != 0) {
                    (void)vfs_unlink(vfs, normalized);
                } else if (has_truncate != 0) {
                    (void)restore_file_content(node, old_size, backup, 0);
                }
                if (backup != 0) {
                    kfree(backup);
                }
                return -1;
            }
        }
        if (has_truncate != 0) {
            if (node->ops->truncate(node, length) != 0) {
                if (created != 0) {
                    (void)vfs_unlink(vfs, normalized);
                } else {
                    (void)restore_file_content(node, old_size, backup, 0);
                }
                if (backup != 0) {
                    kfree(backup);
                }
                return -1;
            }
        }
    }

    if (backup != 0) {
        kfree(backup);
    }
    vfs->stats.writes++;
    result = 0;
    return result;
}

int vfs_read_file(struct vfs *vfs, const char *path, void *buffer,
                  uint32_t capacity, uint32_t *out_length)
{
    struct vfs_node *node;
    uint32_t read_length = 0;
    VFS_LOCK_GUARD();

    if (out_length == 0) {
        return -1;
    }
    *out_length = 0;

    node = vfs_lookup_borrowed(vfs, path);
    if (node == 0 || node->type == VFS_NODE_DIR ||
        mode_readable(node->mode) == 0) {
        return -1;
    }
    if (node->ops == 0 || node->ops->read == 0) {
        return -1;
    }
    /* Refuse to materialize huge sparse files through the helper API. */
    if (node->size > (1024ULL * 1024ULL)) {
        return -1;
    }
    if (node->ops->read(node, 0, buffer, capacity, &read_length) != 0) {
        return -1;
    }

    if (vfs != 0) {
        vfs->stats.reads++;
    }
    *out_length = read_length;
    return 0;
}

int vfs_list(struct vfs *vfs, const char *path, struct vfs_dirent *entries,
             uint32_t capacity, uint32_t *out_count)
{
    char normalized_vfs[VFS_PATH_MAX];
    struct vfs_node *root;
    const char *relative;
    const struct vfs_ops *ops;
    struct vfs_node *node;
    struct vfs_node *cursor;
    uint32_t count = 0;
    VFS_LOCK_GUARD();

    if (out_count == 0) {
        return -1;
    }
    *out_count = 0;

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized_vfs) != 0) {
        return -1;
    }
    (void)resolve_mount(vfs, normalized_vfs, &root, &relative, &ops);
    node = vfs_node_lookup_locked(root, relative);
    if (node == 0 || node->type != VFS_NODE_DIR ||
        mode_readable(node->mode) == 0) {
        return -1;
    }
    if (node->ops != 0 && node->ops->readdir != 0) {
        if (node->ops->readdir(node) != 0) {
            return -1;
        }
    }

    cursor = node->first_child;
    {
        uint32_t guard = 0;

        while (cursor != 0 && guard < VFS_MAX_DIR_ENTRIES) {
            if (heap_pointer_valid(cursor, sizeof(*cursor)) == 0) {
                break;
            }
            if (entries != 0 && count < capacity) {
                copy_string(entries[count].name, VFS_NAME_MAX,
                            cursor->name);
                entries[count].type = cursor->type;
                entries[count].size = cursor->size;
            }
            ++count;
            cursor = cursor->next_sibling;
            guard++;
        }
    }

    *out_count = count;
    return 0;
}

int vfs_unlink(struct vfs *vfs, const char *path)
{
    char normalized[VFS_PATH_MAX];
    char parent_path[VFS_PATH_MAX];
    char name[VFS_NAME_MAX];
    struct vfs_node *root;
    struct vfs_node *parent;
    struct vfs_node *target;
    struct vfs_node *cursor;
    struct vfs_node *previous = 0;
    const char *relative;
    const struct vfs_ops *ops;
    const struct vfs_mount *mount;
    VFS_LOCK_GUARD();

    if (vfs == 0 || normalize_vfs_path(vfs, path, normalized) != 0) {
        return -1;
    }
    if (vfs_streq(normalized, "/")) {
        return -1;
    }

    mount = resolve_mount(vfs, normalized, &root, &relative, &ops);
    if (mount != 0 && mount->writable == 0) {
        return -1;
    }

    if (vfs_path_split(relative, parent_path, name) != 0) {
        return -1;
    }

    parent = vfs_node_lookup_locked(root, parent_path);
    if (parent == 0 || parent->type != VFS_NODE_DIR ||
        mode_executable(parent->mode) == 0 ||
        mode_writable(parent->mode) == 0) {
        return -1;
    }

    target = vfs_node_find_child_locked(parent, name);
    if (target == 0) {
        return -1;
    }
    if (target->type == VFS_NODE_DIR && target->first_child != 0) {
        return -1;
    }

    cursor = parent->first_child;
    {
        uint32_t guard = 0;

        while (cursor != 0 && cursor != target &&
               guard < VFS_MAX_DIR_ENTRIES) {
            if (heap_pointer_valid(cursor, sizeof(*cursor)) == 0) {
                return -1;
            }
            previous = cursor;
            cursor = cursor->next_sibling;
            guard++;
        }
    }
    if (cursor != target) {
        return -1;
    }

    if (target->ops != 0 && target->ops->remove != 0) {
        if (target->ops->remove(target) != 0) {
            return -1;
        }
    }

    if (previous == 0) {
        parent->first_child = target->next_sibling;
    } else {
        previous->next_sibling = target->next_sibling;
    }
    target->parent = 0;
    target->next_sibling = 0;

    vfs->stats.unlinks++;
    vfs_node_release(target);
    return 0;
}

int vfs_stat(struct vfs *vfs, const char *path, struct vfs_stat *out)
{
    struct vfs_node *node;
    VFS_LOCK_GUARD();

    if (out == 0) {
        return -1;
    }

    node = vfs_lookup_borrowed(vfs, path);
    if (node == 0) {
        return -1;
    }

    out->type = node->type;
    out->mode = node->mode;
    out->size = node->size;

    return 0;
}

int vfs_open(struct vfs *vfs, const char *path, uint32_t flags, int *out_fd)
{
    char normalized[VFS_PATH_MAX];
    struct vfs_node *node;
    struct vfs_node *mount_root;
    const char *relative;
    const struct vfs_ops *mount_ops;
    const struct vfs_mount *mount;
    uint32_t normalized_flags = flags;
    int slot = -1;
    VFS_LOCK_GUARD();

    if (vfs == 0 || out_fd == 0) {
        return -1;
    }
    if (normalize_open_flags(&normalized_flags) != 0) {
        return -1;
    }
    if (normalize_vfs_path(vfs, path, normalized) != 0) {
        return -1;
    }

    node = vfs_lookup_borrowed(vfs, normalized);
    if (node == 0) {
        if (flags_can_write(normalized_flags) == 0) {
            return -1;
        }
        if (vfs_create(vfs, normalized, 0644u) != 0) {
            return -1;
        }
        node = vfs_lookup_borrowed(vfs, normalized);
    }
    if (node == 0 || node->type == VFS_NODE_DIR ||
        access_allowed(node, normalized_flags) == 0) {
        return -1;
    }

    if (flags_can_write(normalized_flags) != 0) {
        mount = resolve_mount(vfs, normalized, &mount_root, &relative,
                              &mount_ops);
        if (mount != 0 && mount->writable == 0) {
            return -1;
        }
    }

    for (uint32_t index = 0; index < VFS_MAX_FDS; ++index) {
        if (vfs->fds[index].used == 0) {
            slot = (int)index;
            break;
        }
    }
    if (slot < 0) {
        return -1;
    }

    memset(&vfs->fds[slot], 0, sizeof(vfs->fds[slot]));
    vfs->fds[slot].used = 1;
    copy_string(vfs->fds[slot].path, VFS_PATH_MAX, normalized);
    vfs->fds[slot].flags = normalized_flags;
    vfs->fds[slot].offset =
        flags_is_append(normalized_flags) ? node->size : 0;
    vfs->fds[slot].node = node;
    vfs_node_retain(node);
    vfs->stats.opens++;
    *out_fd = slot;

    return 0;
}

int vfs_close(struct vfs *vfs, int fd)
{
    struct vfs_node *node;
    VFS_LOCK_GUARD();

    if (vfs == 0 || fd < 0 || fd >= VFS_MAX_FDS) {
        return -1;
    }
    if (vfs->fds[fd].used == 0) {
        return -1;
    }

    node = vfs->fds[fd].node;
    memset(&vfs->fds[fd], 0, sizeof(vfs->fds[fd]));
    if (node != 0) {
        vfs_node_release(node);
    }
    vfs->stats.closes++;
    return 0;
}

int vfs_read_fd(struct vfs *vfs, int fd, void *buffer, uint32_t length,
                uint32_t *out_length)
{
    struct vfs_node *node;
    uint32_t read_length = 0;
    VFS_LOCK_GUARD();

    if (vfs == 0 || out_length == 0 || fd < 0 || fd >= VFS_MAX_FDS) {
        return -1;
    }
    *out_length = 0;
    if (vfs->fds[fd].used == 0 || vfs->fds[fd].node == 0 ||
        flags_can_read(vfs->fds[fd].flags) == 0) {
        return -1;
    }
    if (length > 0 && buffer == 0) {
        return -1;
    }
    if (vfs->fds[fd].offset > VFS_MAX_FILE_BYTES ||
        (uint64_t)length > VFS_MAX_FILE_BYTES - vfs->fds[fd].offset) {
        return -1;
    }

    node = vfs->fds[fd].node;
    if (node->type == VFS_NODE_DIR || mode_readable(node->mode) == 0 ||
        node->ops == 0 || node->ops->read == 0) {
        return -1;
    }
    if (node->ops->read(node, vfs->fds[fd].offset, buffer, length,
                        &read_length) != 0) {
        return -1;
    }
    if (read_length > length ||
        (uint64_t)vfs->fds[fd].offset + read_length > VFS_MAX_FILE_BYTES) {
        return -1;
    }

    vfs->fds[fd].offset += read_length;
    vfs->stats.reads++;
    *out_length = read_length;

    return 0;
}

int vfs_write_fd(struct vfs *vfs, int fd, const void *buffer, uint32_t length,
                 uint32_t *out_length)
{
    struct vfs_node *node;
    uint64_t write_offset;
    uint64_t end;
    uint32_t written = 0;
    VFS_LOCK_GUARD();

    if (vfs == 0 || out_length == 0 || fd < 0 || fd >= VFS_MAX_FDS) {
        return -1;
    }
    *out_length = 0;
    if (vfs->fds[fd].used == 0 || vfs->fds[fd].node == 0 ||
        flags_can_write(vfs->fds[fd].flags) == 0) {
        return -1;
    }

    node = vfs->fds[fd].node;
    if (node->type == VFS_NODE_DIR || mode_writable(node->mode) == 0 ||
        node->ops == 0 || node->ops->write == 0) {
        return -1;
    }
    if (length > 0 && buffer == 0) {
        return -1;
    }

    write_offset = flags_is_append(vfs->fds[fd].flags)
                       ? node->size
                       : vfs->fds[fd].offset;
    if (write_offset > VFS_MAX_FILE_BYTES ||
        (uint64_t)length > VFS_MAX_FILE_BYTES - write_offset) {
        return -1;
    }
    end = write_offset + (uint64_t)length;

    if (node->ops->write(node, write_offset, buffer, length, &written) != 0) {
        return -1;
    }
    if (written > length ||
        write_offset > VFS_MAX_FILE_BYTES ||
        (uint64_t)written > VFS_MAX_FILE_BYTES - write_offset ||
        node->size > VFS_MAX_FILE_BYTES ||
        (node->type == VFS_NODE_FILE && written > 0 &&
         node->size < write_offset + (uint64_t)written)) {
        return -1;
    }

    vfs->fds[fd].offset = written == 0 && length == 0
                              ? write_offset
                              : write_offset + written;
    vfs->stats.writes++;
    *out_length = written;

    (void)end;
    return 0;
}

int vfs_seek(struct vfs *vfs, int fd, uint64_t offset)
{
    VFS_LOCK_GUARD();

    if (vfs == 0 || fd < 0 || fd >= VFS_MAX_FDS) {
        return -1;
    }
    if (vfs->fds[fd].used == 0 || vfs->fds[fd].node == 0 ||
        offset > VFS_MAX_FILE_BYTES) {
        return -1;
    }

    vfs->fds[fd].offset = offset;
    return 0;
}
