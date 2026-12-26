#include "virtio_net.h"
#include "heap.h"
#include "memutil.h"
#include "pci.h"
#include "serial.h"
#include "virtio.h"

#define VIRTIO_ID_NET 1u
#define VIRTIO_NET_F_MAC 5u
#define VIRTIO_NET_F_STATUS 16u

#define VIRTIO_NET_RX_BUFFER_SIZE \
    (VIRTIO_NET_HEADER_SIZE + 2048u)

#define VIRTIO_NET_TX_BUFFER_SIZE \
    (VIRTIO_NET_HEADER_SIZE + VIRTIO_NET_MAX_FRAME)

struct virtio_net_state {
    struct virtio_dev device;
    struct virtqueue rx_queue;
    struct virtqueue tx_queue;
    uint8_t mac[6];
    uint8_t rx_slots_used[VIRTIO_NET_RX_SLOTS];
    uint64_t rx_slot_addr[VIRTIO_NET_RX_SLOTS];
    uint16_t rx_slot_head[VIRTIO_NET_RX_SLOTS];
    uint8_t *rx_memory;
    uint8_t tx_buffer[VIRTIO_NET_TX_BUFFER_SIZE]
        __attribute__((aligned(16)));
    uint32_t rx_posted;
    uint32_t tx_frames;
    uint32_t rx_frames;
    uint32_t tx_bytes;
    int ready;
};

static struct virtio_net_state net;

static void serial_write_hex_byte(uint8_t value)
{
    static const char digits[] = "0123456789abcdef";

    serial_putc(digits[(value >> 4) & 0xFu]);
    serial_putc(digits[value & 0xFu]);
}

static uint32_t checksum32(const uint8_t *data, uint32_t length)
{
    uint32_t hash = 2166136261u;

    for (uint32_t index = 0; index < length; ++index) {
        hash ^= data[index];
        hash *= 16777619u;
    }

    return hash;
}

int virtio_net_ready(void)
{
    return net.ready;
}

void virtio_net_mac(uint8_t out[6])
{
    if (out == 0) {
        return;
    }

    for (uint32_t index = 0; index < 6; ++index) {
        out[index] = net.mac[index];
    }
}

static int net_post_rx_slot(uint32_t slot)
{
    struct virtq_buffer buffer;
    uint16_t head = 0;
    uint8_t *memory;

    if (slot >= VIRTIO_NET_RX_SLOTS || net.rx_memory == 0) {
        return -1;
    }

    memory = net.rx_memory + (uint64_t)slot * VIRTIO_NET_RX_BUFFER_SIZE;
    memset(memory, 0, VIRTIO_NET_RX_BUFFER_SIZE);

    buffer.addr = (uint64_t)(uintptr_t)memory;
    buffer.len = VIRTIO_NET_RX_BUFFER_SIZE;
    buffer.flags = VIRTQ_DESC_F_WRITE;

    if (virtqueue_submit(&net.rx_queue, &buffer, 1, &head) != 0) {
        return -1;
    }

    net.rx_slots_used[slot] = 1;
    net.rx_slot_addr[slot] = buffer.addr;
    net.rx_slot_head[slot] = head;
    net.rx_posted++;

    return 0;
}

static int net_refill_rx(void)
{
    for (uint32_t slot = 0; slot < VIRTIO_NET_RX_SLOTS; ++slot) {
        if (net.rx_slots_used[slot] == 0) {
            if (net_post_rx_slot(slot) != 0) {
                return -1;
            }
        }
    }

    return 0;
}

int virtio_net_probe(void)
{
    struct pci_device pci;
    uint64_t wanted;
    int result;

    net.ready = 0;
    net.rx_posted = 0;
    net.tx_frames = 0;
    net.rx_frames = 0;
    net.tx_bytes = 0;
    net.rx_memory = 0;
    memset(net.rx_slots_used, 0, sizeof(net.rx_slots_used));
    memset(net.mac, 0, sizeof(net.mac));

    if (pci_find_virtio(VIRTIO_ID_NET, &pci) != 0) {
        return 1;
    }

    if (virtio_pci_init(&net.device, &pci) != 0) {
        return -1;
    }

    wanted = (1ULL << VIRTIO_NET_F_MAC) | (1ULL << VIRTIO_NET_F_STATUS);
    if (virtio_begin_features(&net.device, wanted) != 0) {
        return -1;
    }

    for (uint32_t index = 0; index < 6; ++index) {
        net.mac[index] = virtio_read8(net.device.device_cfg, index);
    }

    if (virtio_queue_setup(&net.device, 0, &net.rx_queue) != 0) {
        return -1;
    }
    if (virtio_queue_setup(&net.device, 1, &net.tx_queue) != 0) {
        return -1;
    }

    net.rx_memory = (uint8_t *)kmalloc_aligned(
        (size_t)VIRTIO_NET_RX_SLOTS * VIRTIO_NET_RX_BUFFER_SIZE, 16);
    if (net.rx_memory == 0) {
        return -1;
    }
    memset(net.rx_memory, 0,
           (size_t)VIRTIO_NET_RX_SLOTS * VIRTIO_NET_RX_BUFFER_SIZE);

    if (virtio_finish(&net.device) != 0) {
        return -1;
    }

    result = net_refill_rx();
    if (result != 0) {
        return -1;
    }

    net.ready = 1;
    return 0;
}

int virtio_net_send(const void *frame, uint32_t length)
{
    struct virtq_buffer buffer;
    uint8_t *tx;
    uint32_t received = 0;

    if (net.ready == 0 || frame == 0 || length == 0 ||
        length > VIRTIO_NET_MAX_FRAME) {
        return -1;
    }

    tx = net.tx_buffer;
    memset(tx, 0, VIRTIO_NET_HEADER_SIZE);
    memcpy(tx + VIRTIO_NET_HEADER_SIZE, frame, length);

    buffer.addr = (uint64_t)(uintptr_t)tx;
    buffer.len = VIRTIO_NET_HEADER_SIZE + length;
    buffer.flags = 0;

    if (virtio_send(&net.tx_queue, &buffer, 1, &received) != 0) {
        return -1;
    }

    net.tx_frames++;
    net.tx_bytes += length;

    return (int)length;
}

int virtio_net_receive(void *buffer, uint32_t capacity, uint32_t *length_out)
{
    uint16_t head = 0;
    uint32_t used_length = 0;
    uint32_t slot;
    uint8_t *packet;
    uint32_t frame_length;
    int result;

    if (net.ready == 0 || buffer == 0 || capacity == 0) {
        return -1;
    }

    result = virtqueue_poll(&net.rx_queue, &head, &used_length);
    if (result != 0) {
        return result;
    }

    slot = VIRTIO_NET_RX_SLOTS;
    for (uint32_t index = 0; index < VIRTIO_NET_RX_SLOTS; ++index) {
        if (net.rx_slots_used[index] != 0 &&
            net.rx_slot_head[index] == head) {
            slot = index;
            break;
        }
    }

    if (slot >= VIRTIO_NET_RX_SLOTS) {
        return -1;
    }

    packet = (uint8_t *)(uintptr_t)net.rx_slot_addr[slot];
    if (used_length <= VIRTIO_NET_HEADER_SIZE) {
        net.rx_slots_used[slot] = 0;
        net.rx_posted--;
        net_post_rx_slot(slot);
        return -2;
    }

    frame_length = used_length - VIRTIO_NET_HEADER_SIZE;
    if (frame_length > capacity) {
        frame_length = capacity;
    }
    memcpy(buffer, packet + VIRTIO_NET_HEADER_SIZE, frame_length);

    net.rx_slots_used[slot] = 0;
    net.rx_posted--;
    net_post_rx_slot(slot);
    net.rx_frames++;

    if (length_out != 0) {
        *length_out = frame_length;
    }

    return (int)frame_length;
}

int virtio_net_selftest(void)
{
    static const uint8_t arp_request[42] = {
        0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
        0x52, 0x54, 0x00, 0x52, 0x42, 0x4F,
        0x08, 0x06,
        0x00, 0x01, 0x08, 0x00, 0x06, 0x04, 0x00, 0x01,
        0x52, 0x54, 0x00, 0x52, 0x42, 0x4F,
        0xC0, 0xA8, 0x7A, 0x01,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0xC0, 0xA8, 0x7A, 0x02
    };
    uint32_t frame_checksum;
    int result;

    if (net.ready == 0) {
        serial_puts("RBOS_L4_VIRTIO_NET_FAIL not_ready\n");
        return -1;
    }

    frame_checksum = checksum32(arp_request, sizeof(arp_request));
    result = virtio_net_send(arp_request, sizeof(arp_request));
    if (result != (int)sizeof(arp_request)) {
        serial_puts("RBOS_L4_VIRTIO_NET_FAIL tx\n");
        return -1;
    }

    serial_puts("RBOS_L4_VIRTIO_NET_FRAME_OK LENGTH=");
    serial_write_hex((uint64_t)result);
    serial_puts(" CHECKSUM=");
    serial_write_hex(frame_checksum);
    serial_puts("\n");

    serial_puts("RBOS_L4_VIRTIO_NET_OK MAC=");
    for (uint32_t index = 0; index < 6; ++index) {
        if (index != 0) {
            serial_putc(':');
        }
        serial_write_hex_byte(net.mac[index]);
    }
    serial_puts(" RX_POSTED=");
    serial_write_hex(net.rx_posted);
    serial_puts(" TX_FRAMES=");
    serial_write_hex(net.tx_frames);
    serial_puts("\n");

    return 0;
}
