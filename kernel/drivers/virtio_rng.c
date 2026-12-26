#include "virtio_rng.h"

#include "entropy.h"
#include "irq_timer.h"
#include "memutil.h"
#include "pci.h"
#include "serial.h"
#include "virtio.h"

#define VIRTIO_ID_ENTROPY 4u
#define VIRTIO_RNG_LEGACY_DEVICE_ID 0x1005u
#define VIRTIO_RNG_MAX_READ (1024u * 1024u)

struct virtio_rng_state {
    struct virtio_dev device;
    struct virtqueue queue;
    uint32_t max_bytes;
    uint64_t bytes;
    int ready;
};

static struct virtio_rng_state rng;

int virtio_rng_ready(void)
{
    return rng.ready;
}

uint32_t virtio_rng_max_bytes(void)
{
    return rng.max_bytes;
}

uint64_t virtio_rng_bytes(void)
{
    return rng.bytes;
}

int virtio_rng_probe(void)
{
    struct pci_device pci;

    memset(&rng, 0, sizeof(rng));

    if (pci_find_virtio(VIRTIO_ID_ENTROPY, &pci) != 0 &&
        pci_find_device(PCI_VENDOR_VIRTIO, VIRTIO_RNG_LEGACY_DEVICE_ID,
                        &pci) != 0) {
        return 1;
    }
    if (virtio_pci_init(&rng.device, &pci) != 0) {
        return -1;
    }
    if (virtio_begin(&rng.device) != 0) {
        return -1;
    }
    if (virtio_queue_setup(&rng.device, 0, &rng.queue) != 0) {
        return -1;
    }

    if (rng.device.device_cfg == 0 || rng.device.device_cfg_length < 4u) {
        return -1;
    }
    rng.max_bytes = virtio_read32(rng.device.device_cfg, 0);

    if (virtio_finish(&rng.device) != 0) {
        return -1;
    }

    rng.ready = 1;
    return 0;
}

static void virtio_rng_wait_ticks(uint64_t ticks)
{
    uint64_t start = irq_timer_ticks();
    uint64_t guard = 0;

    __asm__ volatile("sti" : : : "memory");
    while ((irq_timer_ticks() - start) < ticks) {
        if (++guard > 50000000ULL) {
            break;
        }
        __asm__ volatile("pause");
    }
    __asm__ volatile("cli" : : : "memory");
}

int virtio_rng_read(void *buffer, uint32_t length)
{
    uint8_t *bytes = (uint8_t *)buffer;
    uint32_t total = 0;
    uint32_t retries = 0;

    if (rng.ready == 0 || (buffer == 0 && length != 0)) {
        return -1;
    }
    if (length > VIRTIO_RNG_MAX_READ) {
        return -1;
    }

    while (total < length) {
        struct virtq_buffer request;
        uint32_t chunk = length - total;
        uint32_t used = 0;
        int rc;

        if (rng.max_bytes != 0 && chunk > rng.max_bytes) {
            chunk = rng.max_bytes;
        }
        if (chunk > 256u) {
            chunk = 256u;
        }
        if (chunk == 0) {
            break;
        }

        request.addr = (uint64_t)(uintptr_t)(bytes + total);
        request.len = chunk;
        request.flags = VIRTQ_DESC_F_WRITE;

        rc = virtio_send(&rng.queue, &request, 1, &used);
        if (rc != 0) {
            if (total > 0) {
                return (int)total;
            }
            if (retries++ < 4u) {
                virtio_rng_wait_ticks(2);
                continue;
            }
            return -1;
        }
        if (used == 0 || used > chunk) {
            if (total > 0) {
                return (int)total;
            }
            if (retries++ < 4u) {
                virtio_rng_wait_ticks(2);
                continue;
            }
            return -1;
        }

        total += used;
        rng.bytes += used;
        retries = 0;
    }

    return (int)total;
}

int virtio_rng_selftest(void)
{
    uint8_t first[32];
    uint8_t second[32];
    uint64_t checksum = 14695981039346656037ULL;
    int first_length;
    int second_length;
    int equal = 1;

    if (rng.ready == 0) {
        serial_puts("RBOS_L4_VIRTIO_RNG_FAIL not_ready\n");
        return -1;
    }

    first_length = virtio_rng_read(first, sizeof(first));
    second_length = virtio_rng_read(second, sizeof(second));
    if (first_length != (int)sizeof(first) ||
        second_length != (int)sizeof(second)) {
        serial_puts("RBOS_L4_VIRTIO_RNG_FAIL read\n");
        return -1;
    }

    for (uint32_t index = 0; index < sizeof(first); ++index) {
        if (first[index] != second[index]) {
            equal = 0;
        }
        checksum = (checksum ^ (uint64_t)first[index]) * 1099511628211ULL;
        checksum = (checksum ^ (uint64_t)second[index]) * 1099511628211ULL;
    }
    if (equal != 0) {
        serial_puts("RBOS_L4_VIRTIO_RNG_FAIL repeated\n");
        return -1;
    }
    if (entropy_seed_material_is_strong(first, sizeof(first)) == 0 ||
        entropy_seed_material_is_strong(second, sizeof(second)) == 0) {
        serial_puts("RBOS_L4_VIRTIO_RNG_FAIL quality\n");
        return -1;
    }

    if (entropy_add_entropy(first, sizeof(first)) != 0 ||
        entropy_add_entropy(second, sizeof(second)) != 0) {
        serial_puts("RBOS_L4_VIRTIO_RNG_FAIL entropy\n");
        return -1;
    }

    checksum = (checksum ^ rng.bytes) * 1099511628211ULL;
    checksum = (checksum ^ (uint64_t)rng.max_bytes) * 1099511628211ULL;
    checksum = (checksum ^ (uint64_t)rng.device.device_cfg_length) *
               1099511628211ULL;

    serial_puts("RBOS_L4_VIRTIO_RNG_OK BYTES=");
    serial_write_hex(rng.bytes);
    serial_puts(" MAX_BYTES=");
    serial_write_hex((uint64_t)rng.max_bytes);
    serial_puts(" SEEDED=");
    serial_write_hex((uint64_t)(sizeof(first) + sizeof(second)));
    serial_puts(" CHECKSUM=");
    serial_write_hex(checksum);
    serial_puts(" CFG_LEN=");
    serial_write_hex((uint64_t)rng.device.device_cfg_length);
    serial_puts(" QUALITY=1\n");

    return 0;
}
