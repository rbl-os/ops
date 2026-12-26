#include "virtio_input.h"
#include "memutil.h"
#include "pci.h"
#include "serial.h"
#include "virtio.h"

#define VIRTIO_ID_INPUT 18u

#define VIRTIO_INPUT_CFG_ID_NAME 0x01u
#define VIRTIO_INPUT_CFG_ID_SERIAL 0x02u
#define VIRTIO_INPUT_CFG_ID_DEVIDS 0x03u

#define VIRTIO_INPUT_CFG_DATA_OFFSET 0x08u
#define VIRTIO_INPUT_NAME_LENGTH 64u
#define VIRTIO_INPUT_QUEUE_SIZE 32u
#define VIRTIO_INPUT_MAX_DEVICES 4u

struct virtio_input_device {
    struct virtio_dev device;
    struct virtqueue event_queue;
    struct virtio_input_event event_buffer;
    char name[VIRTIO_INPUT_NAME_LENGTH];
    uint16_t vendor;
    uint16_t product;
    uint16_t bustype;
    uint32_t events;
    uint8_t name_length;
    int event_posted;
    int ready;
};

static struct virtio_input_device devices[VIRTIO_INPUT_MAX_DEVICES];
static uint32_t device_count;
static uint32_t poll_cursor;

static uint8_t input_config_read8(struct virtio_input_device *device,
                                  uint8_t select, uint8_t subsel,
                                  uint16_t offset)
{
    virtio_write8(device->device.device_cfg, 0, select);
    virtio_write8(device->device.device_cfg, 1, subsel);

    return virtio_read8(device->device.device_cfg,
                        VIRTIO_INPUT_CFG_DATA_OFFSET + offset);
}

static void input_read_name(struct virtio_input_device *device)
{
    uint8_t size;
    uint32_t copied = 0;

    virtio_write8(device->device.device_cfg, 0, VIRTIO_INPUT_CFG_ID_NAME);
    virtio_write8(device->device.device_cfg, 1, 0);
    size = virtio_read8(device->device.device_cfg, 2);

    if (size > VIRTIO_INPUT_NAME_LENGTH - 1u) {
        size = VIRTIO_INPUT_NAME_LENGTH - 1u;
    }

    for (uint32_t index = 0; index < size; ++index) {
        uint8_t value = input_config_read8(device, VIRTIO_INPUT_CFG_ID_NAME,
                                           0, (uint16_t)index);

        if (value == 0) {
            break;
        }
        device->name[copied++] = (char)value;
    }

    device->name[copied] = '\0';
    device->name_length = (uint8_t)copied;
}

static void input_read_ids(struct virtio_input_device *device)
{
    uint8_t size;

    virtio_write8(device->device.device_cfg, 0, VIRTIO_INPUT_CFG_ID_DEVIDS);
    virtio_write8(device->device.device_cfg, 1, 0);
    size = virtio_read8(device->device.device_cfg, 2);

    if (size >= 8u) {
        device->bustype = (uint16_t)input_config_read8(
            device, VIRTIO_INPUT_CFG_ID_DEVIDS, 0, 0) |
            (uint16_t)((uint16_t)input_config_read8(
                device, VIRTIO_INPUT_CFG_ID_DEVIDS, 0, 1) << 8);
        device->vendor = (uint16_t)input_config_read8(
            device, VIRTIO_INPUT_CFG_ID_DEVIDS, 0, 2) |
            (uint16_t)((uint16_t)input_config_read8(
                device, VIRTIO_INPUT_CFG_ID_DEVIDS, 0, 3) << 8);
        device->product = (uint16_t)input_config_read8(
            device, VIRTIO_INPUT_CFG_ID_DEVIDS, 0, 4) |
            (uint16_t)((uint16_t)input_config_read8(
                device, VIRTIO_INPUT_CFG_ID_DEVIDS, 0, 5) << 8);
    }
}

static int input_post_event(struct virtio_input_device *device)
{
    struct virtq_buffer buffer;
    uint16_t head = 0;

    memset(&device->event_buffer, 0, sizeof(device->event_buffer));
    buffer.addr = (uint64_t)(uintptr_t)&device->event_buffer;
    buffer.len = (uint32_t)sizeof(device->event_buffer);
    buffer.flags = VIRTQ_DESC_F_WRITE;

    if (virtqueue_submit(&device->event_queue, &buffer, 1, &head) != 0) {
        return -1;
    }

    device->event_posted = 1;
    return 0;
}

static int input_probe_one(struct virtio_input_device *device,
                           const struct pci_device *pci)
{
    memset(device, 0, sizeof(*device));

    if (virtio_pci_init(&device->device, pci) != 0) {
        return -1;
    }
    if (virtio_begin(&device->device) != 0) {
        return -1;
    }
    if (virtio_queue_setup(&device->device, 0, &device->event_queue) != 0) {
        return -1;
    }

    input_read_name(device);
    input_read_ids(device);

    if (virtio_finish(&device->device) != 0) {
        return -1;
    }
    if (input_post_event(device) != 0) {
        return -1;
    }

    device->ready = 1;
    return 0;
}

int virtio_input_ready(void)
{
    return device_count > 0 ? 1 : 0;
}

int virtio_input_probe(void)
{
    device_count = 0;
    poll_cursor = 0;

    for (uint32_t index = 0; index < VIRTIO_INPUT_MAX_DEVICES; ++index) {
        struct pci_device pci;
        struct virtio_input_device *device;

        if (pci_find_virtio_nth(VIRTIO_ID_INPUT, (int)index, &pci) != 0) {
            break;
        }

        device = &devices[device_count];
        if (input_probe_one(device, &pci) != 0) {
            continue;
        }
        device_count++;
    }

    return device_count > 0 ? 0 : 1;
}

int virtio_input_poll_event(struct virtio_input_event *event)
{
    if (device_count == 0 || event == 0) {
        return -1;
    }

    for (uint32_t attempt = 0; attempt < device_count; ++attempt) {
        struct virtio_input_device *device;
        struct virtio_input_event decoded;
        uint16_t head = 0;
        uint32_t used_length = 0;
        uint32_t index;
        int result;

        index = poll_cursor % device_count;
        poll_cursor++;
        device = &devices[index];

        if (device->ready == 0) {
            continue;
        }
        if (device->event_posted == 0) {
            if (input_post_event(device) != 0) {
                continue;
            }
        }

        result = virtqueue_poll(&device->event_queue, &head, &used_length);
        if (result < 0) {
            continue;
        }
        if (result != 0) {
            continue;
        }

        if (used_length < sizeof(decoded)) {
            device->event_posted = 0;
            continue;
        }

        decoded = device->event_buffer;
        device->event_posted = 0;
        device->events++;
        *event = decoded;

        if (input_post_event(device) != 0) {
            return -1;
        }

        return 1;
    }

    return 0;
}

static void input_print_name(const struct virtio_input_device *device)
{
    for (uint32_t index = 0; index < device->name_length; ++index) {
        char value = device->name[index];

        if (value < 0x20 || value > 0x7E) {
            value = '.';
        }
        serial_putc(value);
    }
}

int virtio_input_selftest(void)
{
    struct virtio_input_event event;
    uint32_t total_events = 0;
    int polled;

    if (device_count == 0) {
        serial_puts("RBOS_L4_VIRTIO_INPUT_FAIL not_ready\n");
        return -1;
    }

    polled = virtio_input_poll_event(&event);
    for (uint32_t index = 0; index < device_count; ++index) {
        total_events += devices[index].events;
    }

    serial_puts("RBOS_L4_VIRTIO_INPUT_OK NAME=");
    input_print_name(&devices[0]);
    serial_puts(" BUSTYPE=");
    serial_write_hex(devices[0].bustype);
    serial_puts(" VENDOR=");
    serial_write_hex(devices[0].vendor);
    serial_puts(" PRODUCT=");
    serial_write_hex(devices[0].product);
    serial_puts(" DEVICES=");
    serial_write_hex(device_count);
    serial_puts(" EVENTS=");
    serial_write_hex(total_events);
    serial_puts(" QUEUED=");
    serial_write_hex((uint64_t)(polled < 0 ? 0 : polled));
    serial_puts("\n");

    return 0;
}
