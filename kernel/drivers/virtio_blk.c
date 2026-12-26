#include "virtio_blk.h"
#include "memutil.h"
#include "pci.h"
#include "serial.h"
#include "virtio.h"

#define VIRTIO_ID_BLOCK 2u
#define VIRTIO_BLK_FEATURE_BLK_SIZE 6u

struct virtio_blk_request {
    uint32_t type;
    uint32_t reserved;
    uint64_t sector;
} __attribute__((packed));

struct virtio_blk_state {
    struct virtio_dev device;
    struct virtqueue queue;
    uint64_t capacity;
    uint32_t sector_size;
    int ready;
};

static struct virtio_blk_state block;

static uint32_t checksum32(const uint8_t *data, uint32_t length)
{
    uint32_t hash = 2166136261u;

    for (uint32_t index = 0; index < length; ++index) {
        hash ^= data[index];
        hash *= 16777619u;
    }

    return hash;
}

int virtio_blk_ready(void)
{
    return block.ready;
}

uint64_t virtio_blk_capacity(void)
{
    return block.capacity;
}

static int virtio_blk_transfer(uint64_t sector, void *buffer,
                               uint32_t sector_count, uint32_t type)
{
    struct virtio_blk_request request;
    struct virtq_buffer buffers[3];
    uint8_t status = 0xFFu;
    uint32_t bytes;
    uint32_t received = 0;

    if (block.ready == 0 || buffer == 0 || sector_count == 0) {
        return -1;
    }
    if (sector >= block.capacity ||
        (uint64_t)sector_count > block.capacity - sector) {
        return -1;
    }

    bytes = sector_count * block.sector_size;
    request.type = type;
    request.reserved = 0;
    request.sector = sector;

    buffers[0].addr = (uint64_t)(uintptr_t)&request;
    buffers[0].len = (uint32_t)sizeof(request);
    buffers[0].flags = 0;

    buffers[1].addr = (uint64_t)(uintptr_t)buffer;
    buffers[1].len = bytes;
    buffers[1].flags = type == VIRTIO_BLK_T_IN ? VIRTQ_DESC_F_WRITE : 0;

    buffers[2].addr = (uint64_t)(uintptr_t)&status;
    buffers[2].len = 1;
    buffers[2].flags = VIRTQ_DESC_F_WRITE;

    if (virtio_send(&block.queue, buffers, 3, &received) != 0) {
        return -1;
    }

    if (status != 0) {
        return -2;
    }

    return (int)received;
}

int virtio_blk_read(uint64_t sector, void *buffer, uint32_t sector_count)
{
    return virtio_blk_transfer(sector, buffer, sector_count, VIRTIO_BLK_T_IN);
}

int virtio_blk_write(uint64_t sector, const void *buffer,
                     uint32_t sector_count)
{
    return virtio_blk_transfer(sector, (void *)(uintptr_t)buffer, sector_count,
                               VIRTIO_BLK_T_OUT);
}

int virtio_blk_probe(void)
{
    struct pci_device pci;
    uint64_t capacity;

    block.ready = 0;
    block.capacity = 0;
    block.sector_size = VIRTIO_BLK_SECTOR_SIZE;

    if (pci_find_virtio(VIRTIO_ID_BLOCK, &pci) != 0) {
        return 1;
    }

    if (virtio_pci_init(&block.device, &pci) != 0) {
        return -1;
    }
    if (virtio_begin(&block.device) != 0) {
        return -1;
    }
    if (virtio_queue_setup(&block.device, 0, &block.queue) != 0) {
        return -1;
    }

    capacity = virtio_read64(block.device.device_cfg, 0);
    if (capacity == 0) {
        return -1;
    }

    if (virtio_finish(&block.device) != 0) {
        return -1;
    }

    block.capacity = capacity;
    block.ready = 1;

    return 0;
}

int virtio_blk_selftest(void)
{
    static uint8_t write_buffer[VIRTIO_BLK_SECTOR_SIZE]
        __attribute__((aligned(VIRTIO_BLK_SECTOR_SIZE)));
    static uint8_t read_buffer[VIRTIO_BLK_SECTOR_SIZE]
        __attribute__((aligned(VIRTIO_BLK_SECTOR_SIZE)));
    static uint8_t original_buffer[VIRTIO_BLK_SECTOR_SIZE]
        __attribute__((aligned(VIRTIO_BLK_SECTOR_SIZE)));
    uint64_t sector;
    uint32_t expected;
    uint32_t actual;
    int result;

    if (block.ready == 0 || block.capacity == 0) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL not_ready\n");
        return -1;
    }

    sector = block.capacity > 2 ? block.capacity / 2 : 0;

    for (uint32_t index = 0; index < block.sector_size; ++index) {
        write_buffer[index] = (uint8_t)((index * 37u + 11u) & 0xFFu);
        read_buffer[index] = 0;
    }

    result = virtio_blk_read(sector, original_buffer, 1);
    if (result < 0) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL read_original\n");
        return -1;
    }

    result = virtio_blk_write(sector, write_buffer, 1);
    if (result < 0) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL write\n");
        return -1;
    }

    result = virtio_blk_read(sector, read_buffer, 1);
    if (result < 0) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL read\n");
        return -1;
    }

    expected = checksum32(write_buffer, block.sector_size);
    actual = checksum32(read_buffer, block.sector_size);

    if (memcmp(write_buffer, read_buffer, block.sector_size) != 0 ||
        expected != actual) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL checksum expected=");
        serial_write_hex(expected);
        serial_puts(" actual=");
        serial_write_hex(actual);
        serial_puts("\n");
        return -1;
    }

    result = virtio_blk_write(sector, original_buffer, 1);
    if (result < 0) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL restore\n");
        return -1;
    }
    memset(read_buffer, 0, block.sector_size);
    result = virtio_blk_read(sector, read_buffer, 1);
    if (result < 0 ||
        memcmp(original_buffer, read_buffer, block.sector_size) != 0) {
        serial_puts("RBOS_L4_VIRTIO_BLK_FAIL restore_verify\n");
        return -1;
    }

    serial_puts("RBOS_L4_VIRTIO_BLK_READWRITE_OK\n");
    serial_puts("RBOS_L4_VIRTIO_BLK_OK CAPACITY=");
    serial_write_hex(block.capacity);
    serial_puts(" SECTOR_SIZE=");
    serial_write_hex(block.sector_size);
    serial_puts(" LBA=");
    serial_write_hex(sector);
    serial_puts(" CHECKSUM=");
    serial_write_hex(actual);
    serial_puts("\n");

    return 0;
}
