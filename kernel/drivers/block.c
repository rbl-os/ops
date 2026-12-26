#include "block.h"

#include "memutil.h"
#include "nvme.h"
#include "virtio_blk.h"

#define BLOCK_MAX_DEVICE_SECTOR 65536u
#define BLOCK_BOUNCE_BYTES BLOCK_MAX_DEVICE_SECTOR
#define BLOCK_BOUNCE_SECTORS (BLOCK_BOUNCE_BYTES / BLOCK_LOGICAL_SECTOR_SIZE)

static uint8_t block_bounce[BLOCK_BOUNCE_BYTES]
    __attribute__((aligned(BLOCK_BOUNCE_BYTES)));

static uint32_t block_nvme_page_size(void)
{
    uint32_t page_size = nvme_page_size();

    if (page_size < BLOCK_LOGICAL_SECTOR_SIZE ||
        (page_size & (page_size - 1u)) != 0) {
        page_size = BLOCK_LOGICAL_SECTOR_SIZE;
    }

    return page_size;
}

static int block_needs_bounce(const void *buffer, uint64_t bytes)
{
    uint64_t page_size = block_nvme_page_size();
    uint64_t address = (uint64_t)(uintptr_t)buffer;
    uint64_t offset = address & (page_size - 1ULL);

    if (offset == 0) {
        return 0;
    }

    return bytes > page_size - offset;
}

static uint32_t block_nvme_chunk_sectors(void)
{
    uint32_t chunk = BLOCK_BOUNCE_SECTORS;
    uint32_t limit = nvme_max_transfer() / BLOCK_LOGICAL_SECTOR_SIZE;

    if (limit != 0 && limit < chunk) {
        chunk = limit;
    }
    if (chunk == 0) {
        chunk = 1;
    }

    return chunk;
}

static int block_nvme_read_512(uint64_t lba, void *buffer, uint32_t count)
{
    uint8_t *destination = (uint8_t *)buffer;
    uint64_t current_lba = lba;
    uint32_t remaining = count;
    uint32_t chunk_limit = block_nvme_chunk_sectors();

    if (block_needs_bounce(buffer,
                           (uint64_t)count * BLOCK_LOGICAL_SECTOR_SIZE) == 0) {
        return nvme_read(lba, buffer, count) < 0 ? -1 : 0;
    }

    while (remaining > 0) {
        uint32_t chunk = remaining > chunk_limit ? chunk_limit : remaining;
        uint32_t chunk_bytes = chunk * BLOCK_LOGICAL_SECTOR_SIZE;

        if (nvme_read(current_lba, block_bounce, chunk) != 0) {
            return -1;
        }
        memcpy(destination, block_bounce, chunk_bytes);

        destination += chunk_bytes;
        current_lba += chunk;
        remaining -= chunk;
    }

    return 0;
}

static int block_nvme_write_512(uint64_t lba, const void *buffer,
                                uint32_t count)
{
    const uint8_t *source = (const uint8_t *)buffer;
    uint64_t current_lba = lba;
    uint32_t remaining = count;
    uint32_t chunk_limit = block_nvme_chunk_sectors();

    if (block_needs_bounce(buffer,
                           (uint64_t)count * BLOCK_LOGICAL_SECTOR_SIZE) == 0) {
        return nvme_write(lba, buffer, count) < 0 ? -1 : 0;
    }

    while (remaining > 0) {
        uint32_t chunk = remaining > chunk_limit ? chunk_limit : remaining;
        uint32_t chunk_bytes = chunk * BLOCK_LOGICAL_SECTOR_SIZE;

        memcpy(block_bounce, source, chunk_bytes);
        if (nvme_write(current_lba, block_bounce, chunk) != 0) {
            return -1;
        }

        source += chunk_bytes;
        current_lba += chunk;
        remaining -= chunk;
    }

    return 0;
}

static int block_use_virtio(void)
{
    return virtio_blk_ready() != 0;
}

static int block_use_nvme(void)
{
    return block_use_virtio() == 0 && nvme_ready() != 0;
}

int block_ready(void)
{
    return block_use_virtio() || block_use_nvme();
}

uint64_t block_capacity(void)
{
    if (block_use_virtio()) {
        return virtio_blk_capacity();
    }
    if (block_use_nvme()) {
        uint32_t device_sector = nvme_sector_size();

        if (device_sector < BLOCK_LOGICAL_SECTOR_SIZE) {
            return 0;
        }
        return nvme_capacity() *
               ((uint64_t)device_sector / BLOCK_LOGICAL_SECTOR_SIZE);
    }

    return 0;
}

uint32_t block_sector_size(void)
{
    return BLOCK_LOGICAL_SECTOR_SIZE;
}

uint32_t block_device_sector_size(void)
{
    if (block_use_virtio()) {
        return VIRTIO_BLK_SECTOR_SIZE;
    }
    if (block_use_nvme()) {
        return nvme_sector_size();
    }

    return 0;
}

const char *block_backend(void)
{
    if (block_use_virtio()) {
        return "virtio-blk";
    }
    if (block_use_nvme()) {
        return "nvme";
    }

    return "none";
}

static int block_nvme_range(uint64_t lba, uint32_t count,
                            uint32_t device_sector, uint64_t *out_offset,
                            uint64_t *out_total)
{
    uint64_t capacity = nvme_capacity();
    uint64_t device_bytes;
    uint64_t byte_offset;
    uint64_t total;

    if (capacity == 0 || device_sector == 0) {
        return -1;
    }
    if (capacity > 0xFFFFFFFFFFFFFFFFULL / device_sector) {
        return -1;
    }
    device_bytes = capacity * (uint64_t)device_sector;

    if (lba > 0xFFFFFFFFFFFFFFFFULL / BLOCK_LOGICAL_SECTOR_SIZE) {
        return -1;
    }
    byte_offset = lba * (uint64_t)BLOCK_LOGICAL_SECTOR_SIZE;
    total = (uint64_t)count * BLOCK_LOGICAL_SECTOR_SIZE;
    if (byte_offset > device_bytes || total > device_bytes - byte_offset) {
        return -1;
    }

    *out_offset = byte_offset;
    *out_total = total;
    return 0;
}

static int block_read_emulated(uint64_t lba, void *buffer, uint32_t count)
{
    uint32_t device_sector = nvme_sector_size();
    uint64_t byte_offset;
    uint64_t total;
    uint8_t *destination = (uint8_t *)buffer;

    if (device_sector <= BLOCK_LOGICAL_SECTOR_SIZE ||
        device_sector > BLOCK_MAX_DEVICE_SECTOR) {
        return -1;
    }
    if (block_nvme_range(lba, count, device_sector, &byte_offset, &total) != 0) {
        return -1;
    }

    while (total > 0) {
        uint64_t device_lba = byte_offset / device_sector;
        uint32_t offset = (uint32_t)(byte_offset % device_sector);
        uint64_t available = (uint64_t)device_sector - offset;
        uint32_t chunk = available < total ? (uint32_t)available
                                           : (uint32_t)total;

        if (nvme_read(device_lba, block_bounce, 1) != 0) {
            return -1;
        }
        memcpy(destination, block_bounce + offset, chunk);

        destination += chunk;
        byte_offset += chunk;
        total -= chunk;
    }

    return 0;
}

static int block_write_emulated(uint64_t lba, const void *buffer,
                                uint32_t count)
{
    uint32_t device_sector = nvme_sector_size();
    uint64_t byte_offset;
    uint64_t total;
    const uint8_t *source = (const uint8_t *)buffer;

    if (device_sector <= BLOCK_LOGICAL_SECTOR_SIZE ||
        device_sector > BLOCK_MAX_DEVICE_SECTOR) {
        return -1;
    }
    if (block_nvme_range(lba, count, device_sector, &byte_offset, &total) != 0) {
        return -1;
    }

    while (total > 0) {
        uint64_t device_lba = byte_offset / device_sector;
        uint32_t offset = (uint32_t)(byte_offset % device_sector);
        uint64_t available = (uint64_t)device_sector - offset;
        uint32_t chunk = available < total ? (uint32_t)available
                                           : (uint32_t)total;

        if (nvme_read(device_lba, block_bounce, 1) != 0) {
            return -1;
        }
        memcpy(block_bounce + offset, source, chunk);
        if (nvme_write(device_lba, block_bounce, 1) != 0) {
            return -1;
        }

        source += chunk;
        byte_offset += chunk;
        total -= chunk;
    }

    return 0;
}

int block_nvme_read(uint64_t lba, void *buffer, uint32_t sector_count)
{
    if (buffer == 0 || sector_count == 0 || nvme_ready() == 0) {
        return -1;
    }
    if (nvme_sector_size() == BLOCK_LOGICAL_SECTOR_SIZE) {
        return block_nvme_read_512(lba, buffer, sector_count);
    }

    return block_read_emulated(lba, buffer, sector_count);
}

int block_nvme_write(uint64_t lba, const void *buffer, uint32_t sector_count)
{
    if (buffer == 0 || sector_count == 0 || nvme_ready() == 0) {
        return -1;
    }
    if (nvme_sector_size() == BLOCK_LOGICAL_SECTOR_SIZE) {
        return block_nvme_write_512(lba, buffer, sector_count);
    }

    return block_write_emulated(lba, buffer, sector_count);
}

int block_read(uint64_t lba, void *buffer, uint32_t sector_count)
{
    if (buffer == 0 || sector_count == 0) {
        return -1;
    }
    if (block_use_virtio()) {
        return virtio_blk_read(lba, buffer, sector_count) < 0 ? -1 : 0;
    }
    if (block_use_nvme() == 0) {
        return -1;
    }

    return block_nvme_read(lba, buffer, sector_count);
}

int block_write(uint64_t lba, const void *buffer, uint32_t sector_count)
{
    if (buffer == 0 || sector_count == 0) {
        return -1;
    }
    if (block_use_virtio()) {
        return virtio_blk_write(lba, buffer, sector_count) < 0 ? -1 : 0;
    }
    if (block_use_nvme() == 0) {
        return -1;
    }

    return block_nvme_write(lba, buffer, sector_count);
}

int block_flush(void)
{
    if (block_use_virtio()) {
        return 0;
    }
    if (block_use_nvme()) {
        return nvme_flush() < 0 ? -1 : 0;
    }

    return -1;
}
