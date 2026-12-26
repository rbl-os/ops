#include <stdint.h>

#define COM1_DATA 0x3F8
#define ELF_PAYLOAD_MAGIC 0x52424F53u
#define ELF_DATA_MAGIC 0x1122334455667788ULL
#define ELF_BSS_MAGIC 0xA5A5A5A5A5A5A5A5ULL
#define ELF_EXPECTED_ARGC 3
#define ELF_EXPECTED_ENVC 3

volatile uint64_t elf_payload_data = ELF_DATA_MAGIC;
volatile uint64_t elf_payload_bss;

static inline void outb(uint16_t port, uint8_t value)
{
    __asm__ volatile("outb %0, %1" : : "a"(value), "Nd"(port));
}

static void write_text(const char *text)
{
    while (*text != '\0') {
        outb(COM1_DATA, (uint8_t)*text);
        ++text;
    }
}

static int text_equal(const char *left, const char *right)
{
    while (*left != '\0' && *right != '\0') {
        if (*left != *right) {
            return 0;
        }
        ++left;
        ++right;
    }

    return *left == *right;
}

static int has_env(char **envp, const char *expected)
{
    if (envp == 0) {
        return 0;
    }

    for (int index = 0; envp[index] != 0; ++index) {
        if (text_equal(envp[index], expected) != 0) {
            return 1;
        }
    }

    return 0;
}

int elf_payload_main(int argc, char **argv, char **envp)
{
    write_text("RBOS_L4_ELF_PAYLOAD_OK\n");

    if (argc != ELF_EXPECTED_ARGC || argv == 0 || envp == 0) {
        return -10;
    }
    if (argv[1] == 0 || argv[2] == 0 ||
        text_equal(argv[0], "hello.elf") == 0 ||
        text_equal(argv[1], "alpha") == 0 ||
        text_equal(argv[2], "beta") == 0) {
        return -11;
    }
    if (has_env(envp, "RBOS=sovereign") == 0 ||
        has_env(envp, "PHASE=rbos-024") == 0 ||
        has_env(envp, "TERM=serial") == 0) {
        return -12;
    }

    int envc = 0;
    while (envp[envc] != 0) {
        ++envc;
    }
    if (envc != ELF_EXPECTED_ENVC) {
        return -13;
    }

    write_text("RBOS_L6_ELF_ARGV_OK ARGC=3\n");
    write_text("RBOS_L6_ELF_ENVP_OK ENVC=3\n");

    if (elf_payload_data != ELF_DATA_MAGIC) {
        return -1;
    }
    if (elf_payload_bss != 0) {
        return -2;
    }

    elf_payload_bss = ELF_BSS_MAGIC;
    if (elf_payload_bss != ELF_BSS_MAGIC) {
        return -3;
    }

    return (int)ELF_PAYLOAD_MAGIC;
}
