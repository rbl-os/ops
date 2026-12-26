#include "usb_hid.h"

#include "memutil.h"
#include "pci.h"
#include "pmm.h"
#include "serial.h"
#include "vmm.h"

#define USB_XHCI_CLASS 0x0Cu
#define USB_XHCI_SUBCLASS 0x03u
#define USB_XHCI_PROG_IF 0x30u

#define XHCI_MMIO_WINDOW_BASE 0x0000008300000000ULL
#define XHCI_MMIO_WINDOW_STRIDE 0x0000000000020000ULL
#define XHCI_MMIO_MAX_PAGES 64u

#define XHCI_RING_TRBS 256u
#define XHCI_EVENT_RING_TRBS 256u
#define XHCI_SPIN_LIMIT 50000000ULL
#define XHCI_LIVE_SPIN_LIMIT 20000000ULL

#define XHCI_USBCMD_RUN (1u << 0)
#define XHCI_USBCMD_HCRST (1u << 1)
#define XHCI_USBCMD_INTE (1u << 2)
#define XHCI_USBSTS_HCHALTED (1u << 0)
#define XHCI_USBSTS_CNR (1u << 11)

#define XHCI_PORT_CCS (1u << 0)
#define XHCI_PORT_PED (1u << 1)
#define XHCI_PORT_PR (1u << 4)
#define XHCI_PORT_PP (1u << 9)
#define XHCI_PORT_PRC (1u << 21)
#define XHCI_PORT_WPR (1u << 31)
#define XHCI_PORT_CHANGE_BITS 0x00FE0000u

#define XHCI_TRB_LINK 6u
#define XHCI_TRB_NORMAL 1u
#define XHCI_TRB_SETUP 2u
#define XHCI_TRB_DATA 3u
#define XHCI_TRB_STATUS 4u
#define XHCI_TRB_ENABLE_SLOT 9u
#define XHCI_TRB_ADDRESS_DEVICE 11u
#define XHCI_TRB_CONFIGURE_ENDPOINT 12u
#define XHCI_TRB_EVALUATE_CONTEXT 13u
#define XHCI_TRB_DISABLE_SLOT 10u
#define XHCI_TRB_EVENT_TRANSFER 32u
#define XHCI_TRB_EVENT_COMMAND 33u

#define XHCI_EP_TYPE_CONTROL 4u
#define XHCI_EP_TYPE_INTERRUPT_IN 7u

#define USB_HID_EVENT_QUEUE 128u
#define USB_HID_MAX_BUTTONS 16u
#define USB_HID_CTL_BUFFER 4096u
#define USB_HID_MAX_BITS (USB_HID_MAX_REPORT_BYTES * 8u)
#define USB_HID_MAX_FIELDS USB_HID_MAX_BITS
#define USB_HID_REPORT_ID_COUNT 256u

#define USB_HID_BTN_LEFT 0x110u
#define USB_HID_REL_WHEEL 8u
#define USB_HID_REL_HWHEEL 6u

struct xhci_trb {
    uint32_t d0;
    uint32_t d1;
    uint32_t d2;
    uint32_t d3;
};

struct xhci_erst_entry {
    uint64_t base;
    uint32_t size;
    uint32_t reserved;
} __attribute__((packed));

struct xhci_ring {
    struct xhci_trb *trbs;
    uint64_t phys;
    uint32_t index;
    uint32_t cycle;
};

struct usb_hid_field {
    uint16_t page;
    uint16_t usage;
    uint32_t bit_offset;
    uint32_t bit_size;
    int32_t logical_min;
    int32_t logical_max;
    uint8_t report_id;
    int relative;
    int valid;
};

struct usb_hid_layout {
    int has_report_id;
    uint8_t report_id;
    uint32_t report_bits[USB_HID_REPORT_ID_COUNT];
    struct usb_hid_field x;
    struct usb_hid_field y;
    struct usb_hid_field wheel;
    struct usb_hid_field hwheel;
    struct usb_hid_field buttons[USB_HID_MAX_BUTTONS];
    uint32_t button_count;
    uint32_t report_bytes;
};

struct usb_hid_device {
    uint32_t slot;
    uint32_t port;
    uint32_t speed;
    uint32_t dci;
    uint8_t address;
    uint16_t ep_mps;
    uint8_t ep_interval;
    uint16_t vendor;
    uint16_t product;
    struct xhci_ring ep0;
    struct xhci_ring intr;
    uint8_t *report;
    uint64_t report_phys;
    uint32_t report_len;
    struct usb_hid_layout layout;
    uint32_t events;
    uint32_t live_events;
    uint32_t live_rel;
    uint32_t live_abs;
    uint32_t live_key;
    uint32_t live_wheel;
    uint32_t live_hwheel;
    uint64_t device_context_phys;
    uint16_t ep0_mps;
    uint16_t prev_buttons;
    int ready;
};

struct xhci_state {
    struct pci_device pci;
    volatile uint8_t *base;
    uint32_t cap_length;
    uint32_t op_offset;
    uint32_t db_offset;
    uint32_t rt_offset;
    uint32_t max_slots;
    uint32_t max_ports;
    uint32_t context_stride;
    uint64_t dcbaa_phys;
    uint64_t *dcbaa;
    struct xhci_ring command;
    struct xhci_trb *event_ring;
    uint64_t event_phys;
    uint32_t event_index;
    uint32_t event_cycle;
    uint64_t erst_phys;
    uint8_t *control_buffer;
    uint64_t control_phys;
    int ready;
};

static struct xhci_state xhci;
static struct usb_hid_device devices[USB_HID_MAX_DEVICES];
static uint32_t device_count;
static struct virtio_input_event event_queue[USB_HID_EVENT_QUEUE];
static uint32_t event_head;
static uint32_t event_tail;
static uint32_t event_count;
static uint64_t next_xhci_window = XHCI_MMIO_WINDOW_BASE;

static void barrier(void)
{
    __asm__ volatile("mfence" : : : "memory");
}

static uint8_t reg8(uint32_t offset)
{
    return *(volatile uint8_t *)(xhci.base + offset);
}

static uint32_t reg32(uint32_t offset)
{
    return *(volatile uint32_t *)(xhci.base + offset);
}

static void regw32(uint32_t offset, uint32_t value)
{
    *(volatile uint32_t *)(xhci.base + offset) = value;
}

static void regw64(uint32_t offset, uint64_t value)
{
    regw32(offset, (uint32_t)(value & 0xFFFFFFFFu));
    regw32(offset + 4u, (uint32_t)(value >> 32));
}

static uint64_t alloc_page_zero(void)
{
    uint64_t phys = pmm_alloc_frame();

    if (phys == 0) {
        return 0;
    }

    memset((void *)(uintptr_t)phys, 0, PMM_PAGE_SIZE);
    return phys;
}

static uint64_t alloc_pages_zero(size_t pages)
{
    uint64_t phys = 0;

    if (pages == 0 || pmm_alloc_contiguous(pages, &phys) != 0) {
        return 0;
    }

    memset((void *)(uintptr_t)phys, 0, pages * PMM_PAGE_SIZE);
    return phys;
}

static int map_mmio(uint64_t physical, uint64_t size, volatile uint8_t **out)
{
    uint64_t page;
    uint64_t window;
    uint32_t page_offset;
    uint64_t span;
    uint64_t pages;

    if (out == 0 || physical == 0 || size == 0) {
        return -1;
    }

    if (size > XHCI_MMIO_MAX_PAGES * VMM_PAGE_SIZE) {
        size = XHCI_MMIO_MAX_PAGES * VMM_PAGE_SIZE;
    }

    page = physical & ~(VMM_PAGE_SIZE - 1ULL);
    page_offset = (uint32_t)(physical & (VMM_PAGE_SIZE - 1ULL));
    span = (uint64_t)page_offset + size;
    pages = (span + VMM_PAGE_SIZE - 1ULL) / VMM_PAGE_SIZE;
    if (pages == 0 || pages > XHCI_MMIO_MAX_PAGES) {
        return -1;
    }

    window = next_xhci_window;
    for (uint64_t index = 0; index < pages; ++index) {
        if (vmm_map_page(window + index * VMM_PAGE_SIZE,
                         page + index * VMM_PAGE_SIZE,
                         VMM_FLAG_WRITABLE | VMM_FLAG_PCD | VMM_FLAG_PWT) != 0) {
            return -1;
        }
    }

    *out = (volatile uint8_t *)(uintptr_t)(window + page_offset);
    next_xhci_window = window + XHCI_MMIO_WINDOW_STRIDE;
    return 0;
}

static void ring_reserve(struct xhci_ring *ring, uint32_t count)
{
    if (ring->index + count > XHCI_RING_TRBS - 1u) {
        struct xhci_trb link;

        link.d0 = (uint32_t)(ring->phys & 0xFFFFFFFFu);
        link.d1 = (uint32_t)(ring->phys >> 32);
        link.d2 = 0;
        link.d3 = (XHCI_TRB_LINK << 10) | (1u << 1) | ring->cycle;
        ring->trbs[ring->index] = link;
        ring->cycle ^= 1u;
        ring->index = 0;
    }
}

static void ring_push(struct xhci_ring *ring, struct xhci_trb trb)
{
    trb.d3 = (trb.d3 & ~1u) | ring->cycle;
    ring->trbs[ring->index] = trb;
    ring->index++;
}

static void doorbell(uint32_t slot, uint32_t target)
{
    barrier();
    *(volatile uint32_t *)(xhci.base + xhci.db_offset + slot * 4u) = target;
}

static int next_event(struct xhci_trb *out)
{
    struct xhci_trb *trb;
    uint32_t control;

    if (out == 0 || xhci.event_ring == 0) {
        return -1;
    }

    trb = &xhci.event_ring[xhci.event_index];
    control = trb->d3;
    if ((control & 1u) != xhci.event_cycle) {
        return 0;
    }

    out->d0 = trb->d0;
    out->d1 = trb->d1;
    out->d2 = trb->d2;
    out->d3 = control;

    xhci.event_index++;
    if (xhci.event_index >= XHCI_EVENT_RING_TRBS) {
        xhci.event_index = 0;
        xhci.event_cycle ^= 1u;
    }

    regw64(xhci.rt_offset + 0x38u,
           (xhci.event_phys + (uint64_t)xhci.event_index * 16u) | 8u);
    barrier();
    return 1;
}

static int wait_command(uint32_t expected_slot, uint32_t *slot_out,
                        uint32_t *code_out)
{
    for (uint64_t spin = 0; spin < XHCI_SPIN_LIMIT; ++spin) {
        struct xhci_trb event;
        int status = next_event(&event);

        if (status < 0) {
            return -1;
        }
        if (status == 0) {
            __asm__ volatile("pause");
            continue;
        }

        if (((event.d3 >> 10) & 0x3Fu) != XHCI_TRB_EVENT_COMMAND) {
            continue;
        }

        uint32_t slot = (event.d3 >> 24) & 0xFFu;
        uint32_t code = (event.d2 >> 24) & 0xFFu;

        if (expected_slot != 0 && slot != expected_slot) {
            continue;
        }

        if (slot_out != 0) {
            *slot_out = slot;
        }
        if (code_out != 0) {
            *code_out = code;
        }
        return 0;
    }

    return -1;
}

static int wait_transfer(uint32_t slot, uint32_t dci, uint32_t *code_out,
                         uint32_t *residual_out)
{
    for (uint64_t spin = 0; spin < XHCI_SPIN_LIMIT; ++spin) {
        struct xhci_trb event;
        int status = next_event(&event);

        if (status < 0) {
            return -1;
        }
        if (status == 0) {
            __asm__ volatile("pause");
            continue;
        }

        if (((event.d3 >> 10) & 0x3Fu) != XHCI_TRB_EVENT_TRANSFER) {
            continue;
        }

        uint32_t event_slot = (event.d3 >> 24) & 0xFFu;
        uint32_t event_dci = (event.d3 >> 16) & 0x1Fu;

        if (event_slot != slot || event_dci != dci) {
            continue;
        }

        if (code_out != 0) {
            *code_out = (event.d2 >> 24) & 0xFFu;
        }
        if (residual_out != 0) {
            *residual_out = event.d2 & 0x00FFFFFFu;
        }
        return 0;
    }

    return -1;
}

static int submit_command(struct xhci_trb trb)
{
    ring_reserve(&xhci.command, 1);
    ring_push(&xhci.command, trb);
    doorbell(0, 0);
    return 0;
}

static int submit_command_wait(uint32_t slot, struct xhci_trb trb,
                               uint32_t *completion_slot,
                               uint32_t *completion_code)
{
    if (submit_command(trb) != 0) {
        return -1;
    }

    return wait_command(slot, completion_slot, completion_code);
}

static uint32_t context_stride(void)
{
    return xhci.context_stride;
}

static uint8_t *slot_context(uint8_t *context)
{
    return context + context_stride();
}

static uint8_t *endpoint_context(uint8_t *context, uint32_t dci, int input)
{
    if (input != 0) {
        return context + (uint64_t)(dci + 1u) * context_stride();
    }

    return context + (uint64_t)dci * context_stride();
}

static void slot_context_fill(uint8_t *context, uint32_t speed, uint32_t port,
                              uint32_t last_dci, uint8_t address)
{
    uint32_t *words = (uint32_t *)context;

    memset(context, 0, 32);
    words[0] = (speed & 0xFu) << 20 | (last_dci & 0x1Fu) << 27;
    words[1] = (port & 0xFFu) << 16;
    words[2] = 0;
    words[3] = (uint32_t)address << 4;
}

static void endpoint_context_fill(uint8_t *context, uint32_t type,
                                  uint32_t max_packet, uint32_t interval,
                                  uint64_t dequeue, uint32_t average)
{
    uint32_t *words = (uint32_t *)context;

    memset(context, 0, 32);
    words[0] = (interval & 0xFFu) << 16;
    words[1] = (3u << 1) | ((type & 7u) << 3) |
               ((max_packet & 0x7FFu) << 16);
    *(uint64_t *)(context + 8) = (dequeue & ~0xFULL) | 1ULL;
    words[4] = average & 0xFFFFu;
}

static int enable_slot(uint32_t *slot_out)
{
    struct xhci_trb command;
    uint32_t slot = 0;
    uint32_t code = 0;

    memset(&command, 0, sizeof(command));
    command.d3 = XHCI_TRB_ENABLE_SLOT << 10;

    if (submit_command_wait(0, command, &slot, &code) != 0) {
        return -1;
    }
    if (code != 1 || slot == 0) {
        return -1;
    }

    *slot_out = slot;
    return 0;
}

static int address_device(struct usb_hid_device *device, uint32_t ep0_mps)
{
    uint64_t input_phys = alloc_page_zero();
    uint8_t *input;
    struct xhci_trb command;
    uint32_t code = 0;
    int result;

    if (input_phys == 0) {
        return -1;
    }
    input = (uint8_t *)(uintptr_t)input_phys;

    if (device->device_context_phys == 0) {
        device->device_context_phys = alloc_page_zero();
        if (device->device_context_phys == 0) {
            (void)pmm_free_frame(input_phys);
            return -1;
        }
    }

    xhci.dcbaa[device->slot] = device->device_context_phys;

    *(uint32_t *)(input + 0u) = 0;
    *(uint32_t *)(input + 4u) = 1u | (1u << 1);
    slot_context_fill(slot_context(input), device->speed, device->port, 1u,
                      device->address);
    endpoint_context_fill(endpoint_context(input, 1u, 1),
                          XHCI_EP_TYPE_CONTROL, ep0_mps, 0,
                          device->ep0.phys, 8u);

    memset(&command, 0, sizeof(command));
    command.d0 = (uint32_t)(input_phys & 0xFFFFFFFFu);
    command.d1 = (uint32_t)(input_phys >> 32);
    command.d3 = (XHCI_TRB_ADDRESS_DEVICE << 10) |
                 (device->slot << 24);

    result = submit_command_wait(device->slot, command, 0, &code);
    (void)pmm_free_frame(input_phys);
    return result == 0 && code == 1 ? 0 : -1;
}

static int evaluate_ep0_mps(struct usb_hid_device *device, uint32_t ep0_mps)
{
    uint64_t input_phys = alloc_page_zero();
    uint8_t *input;
    struct xhci_trb command;
    uint32_t code = 0;
    int result;

    if (input_phys == 0) {
        return -1;
    }
    input = (uint8_t *)(uintptr_t)input_phys;

    *(uint32_t *)(input + 0u) = 0;
    *(uint32_t *)(input + 4u) = 1u | (1u << 1);
    slot_context_fill(slot_context(input), device->speed, device->port, 1u,
                      device->address);
    endpoint_context_fill(endpoint_context(input, 1u, 1),
                          XHCI_EP_TYPE_CONTROL, ep0_mps, 0,
                          device->ep0.phys + (uint64_t)device->ep0.index *
                          sizeof(struct xhci_trb), 8u);

    memset(&command, 0, sizeof(command));
    command.d0 = (uint32_t)(input_phys & 0xFFFFFFFFu);
    command.d1 = (uint32_t)(input_phys >> 32);
    command.d3 = (XHCI_TRB_EVALUATE_CONTEXT << 10) |
                 (device->slot << 24);

    result = submit_command_wait(device->slot, command, 0, &code);
    (void)pmm_free_frame(input_phys);
    return result == 0 && code == 1 ? 0 : -1;
}

static void release_frame(uint64_t *phys)
{
    if (*phys != 0) {
        (void)pmm_free_frame(*phys);
        *phys = 0;
    }
}

static void disable_slot(uint32_t slot)
{
    struct xhci_trb command;
    uint32_t code = 0;

    if (slot == 0) {
        return;
    }

    memset(&command, 0, sizeof(command));
    command.d3 = (XHCI_TRB_DISABLE_SLOT << 10) | (slot << 24);
    (void)submit_command_wait(slot, command, 0, &code);
    if (slot <= xhci.max_slots) {
        xhci.dcbaa[slot] = 0;
    }
}

static void teardown_device(struct usb_hid_device *device)
{
    if (device == 0) {
        return;
    }

    disable_slot(device->slot);
    release_frame(&device->report_phys);
    release_frame(&device->intr.phys);
    release_frame(&device->ep0.phys);
    release_frame(&device->device_context_phys);
    memset(device, 0, sizeof(*device));
}

static int configure_endpoint(struct usb_hid_device *device)
{
    uint64_t input_phys = alloc_page_zero();
    uint8_t *input;
    struct xhci_trb command;
    uint32_t code = 0;
    int result;

    if (input_phys == 0) {
        return -1;
    }
    input = (uint8_t *)(uintptr_t)input_phys;

    *(uint32_t *)(input + 0u) = 0;
    *(uint32_t *)(input + 4u) = 1u | (1u << device->dci);
    slot_context_fill(slot_context(input), device->speed, device->port,
                      device->dci, device->address);
    endpoint_context_fill(endpoint_context(input, device->dci, 1),
                          XHCI_EP_TYPE_INTERRUPT_IN, device->ep_mps,
                          device->ep_interval, device->intr.phys,
                          device->report_len);

    memset(&command, 0, sizeof(command));
    command.d0 = (uint32_t)(input_phys & 0xFFFFFFFFu);
    command.d1 = (uint32_t)(input_phys >> 32);
    command.d3 = (XHCI_TRB_CONFIGURE_ENDPOINT << 10) |
                 (device->slot << 24);

    result = submit_command_wait(device->slot, command, 0, &code);
    (void)pmm_free_frame(input_phys);
    return result == 0 && code == 1 ? 0 : -1;
}

static int control_transfer(struct usb_hid_device *device,
                            uint8_t request_type, uint8_t request,
                            uint16_t value, uint16_t index, uint16_t length,
                            void *data)
{
    struct xhci_ring *ring = &device->ep0;
    uint64_t data_phys = (uint64_t)(uintptr_t)data;
    int data_in = (request_type & 0x80u) != 0;
    uint32_t count = length != 0 ? 3u : 2u;
    struct xhci_trb setup;
    uint32_t code = 0;
    uint32_t residual = 0;

    if (length != 0 && data == 0) {
        return -1;
    }

    ring_reserve(ring, count);

    memset(&setup, 0, sizeof(setup));
    setup.d0 = (uint32_t)request_type | ((uint32_t)request << 8) |
               ((uint32_t)value << 16);
    setup.d1 = (uint32_t)index | ((uint32_t)length << 16);
    setup.d2 = 8u;
    setup.d3 = (XHCI_TRB_SETUP << 10) | (1u << 6);
    ring_push(ring, setup);

    if (length != 0) {
        struct xhci_trb transfer;

        memset(&transfer, 0, sizeof(transfer));
        transfer.d0 = (uint32_t)(data_phys & 0xFFFFFFFFu);
        transfer.d1 = (uint32_t)(data_phys >> 32);
        transfer.d2 = (uint32_t)length;
        transfer.d3 = (XHCI_TRB_DATA << 10) |
                      (data_in != 0 ? (1u << 16) : 0u);
        ring_push(ring, transfer);
    }

    struct xhci_trb status;

    memset(&status, 0, sizeof(status));
    status.d3 = (XHCI_TRB_STATUS << 10) |
                (data_in != 0 ? 0u : (1u << 16)) |
                (1u << 5);
    ring_push(ring, status);

    doorbell(device->slot, 1u);

    if (wait_transfer(device->slot, 1u, &code, &residual) != 0) {
        return -1;
    }
    if (code != 1u && code != 13u) {
        return -1;
    }
    if (data_in != 0 && length != 0) {
        if (residual > (uint32_t)length) {
            return -1;
        }
        return (int)((uint32_t)length - residual);
    }

    return residual == 0 ? 0 : -1;
}

static uint32_t hid_item_u32(const uint8_t *data, uint32_t size)
{
    uint32_t value = 0;

    for (uint32_t index = 0; index < size; ++index) {
        value |= (uint32_t)data[index] << (index * 8u);
    }

    return value;
}

static int32_t hid_item_s32(const uint8_t *data, uint32_t size)
{
    uint32_t value;

    if (size == 0) {
        return 0;
    }

    value = hid_item_u32(data, size);
    if (size == 1) {
        return (int32_t)(int8_t)(uint8_t)value;
    }
    if (size == 2) {
        return (int32_t)(int16_t)(uint16_t)value;
    }
    return (int32_t)value;
}

static void hid_field_set(struct usb_hid_field *field, uint16_t page,
                          uint16_t usage, uint32_t bit_offset,
                          uint32_t bit_size, int32_t logical_min,
                          int32_t logical_max, uint8_t report_id,
                          int relative)
{
    field->page = page;
    field->usage = usage;
    field->bit_offset = bit_offset;
    field->bit_size = bit_size;
    field->logical_min = logical_min;
    field->logical_max = logical_max;
    field->report_id = report_id;
    field->relative = relative;
    field->valid = 1;
}

static int hid_parse_input(struct usb_hid_layout *layout, uint32_t flags,
                            uint32_t usage_page, int32_t logical_min,
                            int32_t logical_max, uint32_t report_size,
                            uint32_t report_count, uint8_t report_id,
                            const uint16_t *usage_pages,
                            const uint16_t *usage_values,
                            uint32_t usage_count, int has_range,
                            uint16_t range_page, uint16_t range_min,
                            uint16_t range_max)
{
    uint64_t offset = layout->report_bits[report_id];
    uint32_t count = report_count;
    int variable = (flags & 0x02u) != 0;
    int relative = (flags & 0x04u) != 0;

    if (report_size == 0u || report_size > 32u) {
        return -1;
    }
    if (count == 0u) {
        return 0;
    }
    if (count > USB_HID_MAX_FIELDS) {
        return -1;
    }
    if (offset > USB_HID_MAX_BITS) {
        return -1;
    }

    if (variable != 0) {
        for (uint32_t index = 0; index < count; ++index) {
            uint16_t page = usage_page;
            uint16_t usage = 0;

            if (offset + (uint64_t)report_size > USB_HID_MAX_BITS) {
                return -1;
            }

            if (usage_count > 0) {
                uint32_t pick = index < usage_count ? index : usage_count - 1u;

                page = usage_pages[pick];
                usage = usage_values[pick];
            } else if (has_range != 0) {
                uint32_t sum = (uint32_t)range_min + index;

                page = range_page;
                usage = sum > range_max ? range_max : (uint16_t)sum;
            }

            if (page == 0x01u && usage == 0x30u) {
                hid_field_set(&layout->x, page, usage, (uint32_t)offset,
                              report_size, logical_min, logical_max,
                              report_id, relative);
            } else if (page == 0x01u && usage == 0x31u) {
                hid_field_set(&layout->y, page, usage, (uint32_t)offset,
                              report_size, logical_min, logical_max,
                              report_id, relative);
            } else if (page == 0x01u && usage == 0x38u) {
                hid_field_set(&layout->wheel, page, usage, (uint32_t)offset,
                              report_size, logical_min, logical_max,
                              report_id, relative);
            } else if (page == 0x0Cu && usage == 0x0238u) {
                hid_field_set(&layout->hwheel, page, usage, (uint32_t)offset,
                              report_size, logical_min, logical_max,
                              report_id, relative);
            } else if (page == 0x09u && usage >= 1u &&
                       layout->button_count < USB_HID_MAX_BUTTONS) {
                hid_field_set(&layout->buttons[layout->button_count],
                              page, usage, (uint32_t)offset, report_size,
                              logical_min, logical_max, report_id, 0);
                layout->button_count++;
            }

            offset += report_size;
        }
    } else {
        uint64_t advance = (uint64_t)report_size * (uint64_t)count;

        if (offset + advance > USB_HID_MAX_BITS) {
            return -1;
        }
        offset += advance;
    }

    layout->report_bits[report_id] = (uint32_t)offset;
    return 0;
}

static int hid_parse_report(const uint8_t *descriptor, uint32_t length,
                            struct usb_hid_layout *layout)
{
    uint32_t index = 0;
    uint32_t usage_page = 0;
    uint32_t report_size = 0;
    uint32_t report_count = 0;
    uint8_t report_id = 0;
    int32_t logical_min = 0;
    int32_t logical_max = 0;
    uint16_t usage_pages[32];
    uint16_t usage_values[32];
    uint32_t usage_count = 0;
    uint16_t range_page = 0;
    uint16_t range_min = 0;
    uint16_t range_max = 0;
    int has_range = 0;
    int has_range_min = 0;
    int has_range_max = 0;

    memset(layout, 0, sizeof(*layout));

    while (index < length) {
        uint8_t prefix = descriptor[index++];
        uint32_t size = (uint32_t)(prefix & 0x03u);
        uint8_t type;
        uint8_t tag;
        uint32_t value;
        int32_t signed_value;

        if (size == 3u) {
            size = 4u;
        }
        if (index + size > length) {
            return -1;
        }

        type = (uint8_t)((prefix >> 2) & 0x03u);
        tag = (uint8_t)((prefix >> 4) & 0x0Fu);
        value = hid_item_u32(&descriptor[index], size);
        signed_value = hid_item_s32(&descriptor[index], size);
        index += size;

        if (type == 0u) {
            if (tag == 0x08u) {
                if (hid_parse_input(layout, value, usage_page, logical_min,
                                    logical_max, report_size, report_count,
                                    report_id, usage_pages, usage_values,
                                    usage_count, has_range, range_page,
                                    range_min, range_max) != 0) {
                    return -1;
                }
            }

            usage_count = 0;
            has_range = 0;
            has_range_min = 0;
            has_range_max = 0;
        } else if (type == 1u) {
            if (tag == 0x00u) {
                usage_page = value;
            } else if (tag == 0x01u) {
                logical_min = signed_value;
            } else if (tag == 0x02u) {
                logical_max = signed_value;
            } else if (tag == 0x07u) {
                report_size = value;
            } else if (tag == 0x08u) {
                if (value == 0u || value > 0xFFu) {
                    return -1;
                }
                report_id = (uint8_t)value;
                layout->has_report_id = 1;
            } else if (tag == 0x09u) {
                report_count = value;
            }
        } else if (type == 2u) {
            if (tag == 0x00u) {
                uint16_t page = (uint16_t)usage_page;
                uint16_t usage = (uint16_t)value;

                if (size == 4u) {
                    page = (uint16_t)(value >> 16);
                    usage = (uint16_t)(value & 0xFFFFu);
                }
                if (usage_count < 32u) {
                    usage_pages[usage_count] = page;
                    usage_values[usage_count] = usage;
                    usage_count++;
                }
            } else if (tag == 0x01u) {
                range_page = (uint16_t)usage_page;
                range_min = (uint16_t)value;
                if (size == 4u) {
                    range_page = (uint16_t)(value >> 16);
                    range_min = (uint16_t)(value & 0xFFFFu);
                }
                has_range_min = 1;
            } else if (tag == 0x02u) {
                range_page = (uint16_t)usage_page;
                range_max = (uint16_t)value;
                if (size == 4u) {
                    range_page = (uint16_t)(value >> 16);
                    range_max = (uint16_t)(value & 0xFFFFu);
                }
                has_range_max = 1;
            }

            if (has_range_min != 0 && has_range_max != 0) {
                has_range = 1;
            }
        }
    }

    if (layout->x.valid == 0 || layout->y.valid == 0 ||
        layout->x.bit_size == 0 || layout->y.bit_size == 0) {
        return -1;
    }

    uint8_t chosen = layout->x.report_id;
    uint64_t bits = layout->report_bits[chosen];
    uint64_t bytes = (bits + 7u) / 8u;

    if (bits == 0u || bits > USB_HID_MAX_BITS) {
        return -1;
    }
    if (layout->has_report_id != 0) {
        layout->report_id = chosen;
        bytes++;
    }
    if (bytes == 0u || bytes > USB_HID_MAX_REPORT_BYTES) {
        return -1;
    }

    layout->report_bytes = (uint32_t)bytes;
    return 0;
}

static void boot_mouse_layout(struct usb_hid_layout *layout,
                              uint32_t report_length)
{
    memset(layout, 0, sizeof(*layout));

    hid_field_set(&layout->x, 0x01u, 0x30u, 8u, 8u, -127, 127, 0, 1);
    hid_field_set(&layout->y, 0x01u, 0x31u, 16u, 8u, -127, 127, 0, 1);
    if (report_length >= 4u) {
        hid_field_set(&layout->wheel, 0x01u, 0x38u, 24u, 8u, -127, 127, 0, 1);
    }
    for (uint32_t index = 0; index < 3u; ++index) {
        hid_field_set(&layout->buttons[index], 0x09u, (uint16_t)(index + 1u),
                      index, 1u, 0, 1, 0, 0);
    }
    layout->button_count = 3u;
    layout->report_bytes = report_length >= 4u ? 4u : 3u;
}

static int hid_extract(const struct usb_hid_field *field,
                       const uint8_t *payload, uint32_t payload_length,
                       int32_t *value_out)
{
    uint32_t raw = 0;
    uint32_t bits = field->bit_size;

    if (field->valid == 0 || bits == 0 || bits > 32u) {
        return -1;
    }

    for (uint32_t index = 0; index < bits; ++index) {
        uint32_t bit = field->bit_offset + index;
        uint32_t byte = bit >> 3;
        uint32_t shift = bit & 7u;

        if (byte >= payload_length) {
            return -1;
        }
        raw |= ((uint32_t)(payload[byte] >> shift) & 1u) << index;
    }

    if (field->logical_min < 0 && bits < 32u &&
        (raw & (1u << (bits - 1u))) != 0) {
        raw |= ~((1u << bits) - 1u);
    }

    *value_out = (int32_t)raw;
    return 0;
}

static void hid_store(const struct usb_hid_field *field, uint8_t *payload,
                      uint32_t payload_length, uint32_t raw)
{
    uint32_t bits = field->bit_size;

    if (field->valid == 0 || bits > 32u) {
        return;
    }

    for (uint32_t index = 0; index < bits; ++index) {
        uint32_t bit = field->bit_offset + index;
        uint32_t byte = bit >> 3;
        uint32_t shift = bit & 7u;
        uint32_t mask = 1u << shift;

        if (byte >= payload_length) {
            return;
        }
        if (((raw >> index) & 1u) != 0) {
            payload[byte] |= (uint8_t)mask;
        } else {
            payload[byte] &= (uint8_t)~mask;
        }
    }
}

static uint32_t normalize_field(const struct usb_hid_field *field,
                                int32_t value)
{
    int64_t span;
    int64_t relative;

    if (field->logical_max <= field->logical_min) {
        return 0;
    }

    span = (int64_t)field->logical_max - (int64_t)field->logical_min;
    relative = (int64_t)value - (int64_t)field->logical_min;
    if (relative < 0) {
        relative = 0;
    }
    if (relative > span) {
        relative = span;
    }

    return (uint32_t)((relative * 32767) / span);
}

static int queue_event(uint16_t type, uint16_t code, uint32_t value)
{
    if (event_count >= USB_HID_EVENT_QUEUE) {
        return 0;
    }

    event_queue[event_tail].type = type;
    event_queue[event_tail].code = code;
    event_queue[event_tail].value = value;
    event_tail = (event_tail + 1u) % USB_HID_EVENT_QUEUE;
    event_count++;
    return 1;
}

static void live_note(struct usb_hid_device *device, uint16_t type,
                      uint16_t code, uint32_t value, uint32_t length)
{
    uint32_t *counter = 0;

    if (type == VIRTIO_INPUT_EV_KEY) {
        counter = &device->live_key;
    } else if (type == VIRTIO_INPUT_EV_ABS) {
        counter = &device->live_abs;
    } else if (type == VIRTIO_INPUT_EV_REL) {
        if (code == USB_HID_REL_WHEEL) {
            counter = &device->live_wheel;
        } else if (code == USB_HID_REL_HWHEEL) {
            counter = &device->live_hwheel;
        } else {
            counter = &device->live_rel;
        }
    }

    if (device->live_events == 0u) {
        serial_puts("RBOS_L4_USB_HID_REPORT SLOT=");
        serial_write_hex(device->slot);
        serial_puts(" PORT=");
        serial_write_hex(device->port);
        serial_puts(" LEN=");
        serial_write_hex(length);
        serial_puts("\n");
    }

    if (counter != 0 && *counter == 0u) {
        serial_puts("RBOS_L4_USB_HID_EVENT SLOT=");
        serial_write_hex(device->slot);
        serial_puts(" PORT=");
        serial_write_hex(device->port);
        serial_puts(" TYPE=");
        serial_write_hex(type);
        serial_puts(" CODE=");
        serial_write_hex(code);
        serial_puts(" VALUE=");
        serial_write_hex(value);
        serial_puts("\n");
    }

    device->live_events++;
    if (counter != 0) {
        (*counter)++;
    }
}

static int emit_decoded(struct usb_hid_device *device, uint16_t type,
                        uint16_t code, uint32_t value, int synthetic,
                        uint32_t length)
{
    if (queue_event(type, code, value) == 0) {
        return 0;
    }

    device->events++;
    if (synthetic == 0) {
        live_note(device, type, code, value, length);
    }
    return 1;
}

static int decode_report(struct usb_hid_device *device, const uint8_t *data,
                         uint32_t length, int synthetic)
{
    const struct usb_hid_layout *layout = &device->layout;
    const uint8_t *payload = data;
    uint32_t payload_length = length;
    uint32_t emitted = 0;
    int32_t x_value = 0;
    int32_t y_value = 0;

    if (layout->has_report_id != 0) {
        if (length < 1u || data[0] != layout->report_id) {
            return 0;
        }
        payload = data + 1;
        payload_length = length - 1u;
    }

    for (uint32_t index = 0; index < layout->button_count; ++index) {
        const struct usb_hid_field *field = &layout->buttons[index];
        int32_t value;

        if (hid_extract(field, payload, payload_length, &value) != 0) {
            continue;
        }

        uint16_t mask = (uint16_t)(1u << index);
        int pressed = value != 0;

        if (((device->prev_buttons & mask) != 0) != pressed) {
            uint16_t code = (uint16_t)(USB_HID_BTN_LEFT +
                                       (uint32_t)(field->usage - 1u));

            if (pressed != 0) {
                device->prev_buttons |= mask;
            } else {
                device->prev_buttons &= (uint16_t)~mask;
            }

            if (emit_decoded(device, VIRTIO_INPUT_EV_KEY, code,
                             pressed ? 1u : 0u, synthetic, length) != 0) {
                emitted++;
            }
        }
    }

    if (layout->x.valid != 0 && layout->y.valid != 0 &&
        hid_extract(&layout->x, payload, payload_length, &x_value) == 0 &&
        hid_extract(&layout->y, payload, payload_length, &y_value) == 0) {
        if (layout->x.relative != 0) {
            if (x_value != 0) {
                if (emit_decoded(device, VIRTIO_INPUT_EV_REL, 0,
                                 (uint32_t)x_value, synthetic, length) != 0) {
                    emitted++;
                }
            }
            if (y_value != 0) {
                if (emit_decoded(device, VIRTIO_INPUT_EV_REL, 1,
                                 (uint32_t)y_value, synthetic, length) != 0) {
                    emitted++;
                }
            }
        } else {
            uint32_t x_normalized = normalize_field(&layout->x, x_value);
            uint32_t y_normalized = normalize_field(&layout->y, y_value);

            if (emit_decoded(device, VIRTIO_INPUT_EV_ABS, 0, x_normalized,
                             synthetic, length) != 0) {
                emitted++;
            }
            if (emit_decoded(device, VIRTIO_INPUT_EV_ABS, 1, y_normalized,
                             synthetic, length) != 0) {
                emitted++;
            }
        }
    }

    if (layout->wheel.valid != 0) {
        int32_t wheel = 0;

        if (hid_extract(&layout->wheel, payload, payload_length, &wheel) == 0 &&
            wheel != 0) {
            if (emit_decoded(device, VIRTIO_INPUT_EV_REL, USB_HID_REL_WHEEL,
                             (uint32_t)wheel, synthetic, length) != 0) {
                emitted++;
            }
        }
    }

    if (layout->hwheel.valid != 0) {
        int32_t hwheel = 0;

        if (hid_extract(&layout->hwheel, payload, payload_length, &hwheel) == 0 &&
            hwheel != 0) {
            if (emit_decoded(device, VIRTIO_INPUT_EV_REL, USB_HID_REL_HWHEEL,
                             (uint32_t)hwheel, synthetic, length) != 0) {
                emitted++;
            }
        }
    }

    return (int)emitted;
}

static void submit_interrupt(struct usb_hid_device *device)
{
    struct xhci_trb transfer;

    ring_reserve(&device->intr, 1);
    memset(&transfer, 0, sizeof(transfer));
    transfer.d0 = (uint32_t)(device->report_phys & 0xFFFFFFFFu);
    transfer.d1 = (uint32_t)(device->report_phys >> 32);
    transfer.d2 = device->report_len;
    transfer.d3 = (XHCI_TRB_NORMAL << 10) | (1u << 5);
    ring_push(&device->intr, transfer);
    doorbell(device->slot, device->dci);
}

static void service_transfers(void)
{
    for (;;) {
        struct xhci_trb event;
        int status = next_event(&event);

        if (status <= 0) {
            break;
        }
        if (((event.d3 >> 10) & 0x3Fu) != XHCI_TRB_EVENT_TRANSFER) {
            continue;
        }

        uint32_t slot = (event.d3 >> 24) & 0xFFu;
        uint32_t dci = (event.d3 >> 16) & 0x1Fu;
        uint32_t code = (event.d2 >> 24) & 0xFFu;
        uint32_t residual = event.d2 & 0x00FFFFFFu;
        struct usb_hid_device *device = 0;

        for (uint32_t index = 0; index < device_count; ++index) {
            if (devices[index].slot == slot && devices[index].dci == dci) {
                device = &devices[index];
                break;
            }
        }
        if (device == 0 || device->ready == 0) {
            continue;
        }

        if ((code == 1u || code == 13u) &&
            device->report_len >= residual) {
            uint32_t received = device->report_len - residual;

            if (received != 0) {
                (void)decode_report(device, device->report, received, 0);
            }
        }

        submit_interrupt(device);
    }
}

static int poll_event(struct virtio_input_event *event)
{
    service_transfers();

    if (event_count == 0) {
        return 0;
    }

    if (event != 0) {
        *event = event_queue[event_head];
    }
    event_head = (event_head + 1u) % USB_HID_EVENT_QUEUE;
    event_count--;
    return 1;
}

static uint16_t ep0_mps_for_speed(uint32_t speed)
{
    if (speed == 4u) {
        return 512u;
    }
    if (speed == 3u) {
        return 64u;
    }
    return 8u;
}

static int ep0_mps_valid(uint32_t speed, uint32_t mps)
{
    if (speed == 1u) {
        return mps == 8u || mps == 16u || mps == 32u || mps == 64u;
    }
    if (speed == 2u) {
        return mps == 8u;
    }
    if (speed == 3u) {
        return mps == 64u;
    }
    if (speed == 4u) {
        return mps == 512u;
    }
    return 0;
}

static int read_device_descriptor(struct usb_hid_device *device,
                                  uint8_t *descriptor)
{
    uint8_t header[8];
    uint32_t mps;
    int transferred;

    memset(header, 0, sizeof(header));
    transferred = control_transfer(device, 0x80u, 0x06u, 0x0100u, 0, 8u,
                                   header);
    if (transferred != 8) {
        return -1;
    }
    if (header[0] < 8u || header[1] != 0x01u) {
        return -1;
    }

    mps = header[7];
    if (ep0_mps_valid(device->speed, mps) == 0) {
        return -1;
    }
    if (mps != device->ep0_mps) {
        if (evaluate_ep0_mps(device, mps) != 0) {
            return -1;
        }
        device->ep0_mps = (uint16_t)mps;
    }

    memset(descriptor, 0, 18u);
    transferred = control_transfer(device, 0x80u, 0x06u, 0x0100u, 0, 18u,
                                   descriptor);
    if (transferred != 18) {
        return -1;
    }
    if (descriptor[0] < 18u || descriptor[1] != 0x01u) {
        return -1;
    }
    if (descriptor[7] != mps) {
        return -1;
    }
    return 0;
}

static int read_config_descriptor(struct usb_hid_device *device,
                                  uint8_t *descriptor, uint32_t *length_out)
{
    uint8_t header[9];
    uint32_t total_length;
    int transferred;

    memset(header, 0, sizeof(header));
    transferred = control_transfer(device, 0x80u, 0x06u, 0x0200u, 0, 9u,
                                   header);
    if (transferred != 9) {
        return -1;
    }
    if (header[0] < 9u || header[1] != 0x02u) {
        return -1;
    }

    total_length = (uint32_t)header[2] | ((uint32_t)header[3] << 8);
    if (total_length < 9u || total_length > USB_HID_CTL_BUFFER) {
        return -1;
    }

    memset(descriptor, 0, USB_HID_CTL_BUFFER);
    transferred = control_transfer(device, 0x80u, 0x06u, 0x0200u, 0,
                                   (uint16_t)total_length, descriptor);
    if (transferred != (int)total_length) {
        return -1;
    }
    if (descriptor[0] < 9u || descriptor[1] != 0x02u) {
        return -1;
    }
    if (((uint32_t)descriptor[2] | ((uint32_t)descriptor[3] << 8)) !=
        total_length) {
        return -1;
    }

    *length_out = total_length;
    return 0;
}

static int parse_config(const uint8_t *descriptor, uint32_t length,
                        uint8_t *config_value, uint8_t *interface_number,
                        uint8_t *interface_protocol, uint8_t *endpoint_address,
                        uint16_t *endpoint_mps, uint8_t *endpoint_interval,
                        uint16_t *report_length)
{
    uint32_t index = 0;
    int in_hid = 0;
    int have_hid = 0;
    int have_endpoint = 0;
    uint8_t current_interface = 0;
    uint8_t current_protocol = 0;
    uint16_t current_report = 0;
    uint8_t current_endpoint = 0;
    uint16_t current_mps = 0;
    uint8_t current_interval = 0;

    *config_value = 0;

    while (index + 2u <= length) {
        uint32_t item_length = descriptor[index];
        uint8_t item_type = descriptor[index + 1u];

        if (item_length < 2u || index + item_length > length) {
            return -1;
        }

        if (item_type == 0x02u && item_length >= 9u) {
            *config_value = descriptor[index + 5u];
        } else if (item_type == 0x04u && item_length >= 9u) {
            current_interface = descriptor[index + 2u];
            current_protocol = descriptor[index + 7u];
            in_hid = descriptor[index + 5u] == 0x03u;
            have_hid = 0;
            have_endpoint = 0;
            current_report = 0;
            current_endpoint = 0;
            current_mps = 0;
            current_interval = 0;
        } else if (item_type == 0x21u && item_length >= 9u && in_hid != 0) {
            current_report = (uint16_t)((uint16_t)descriptor[index + 7u] |
                                        ((uint16_t)descriptor[index + 8u] << 8));
            have_hid = 1;
        } else if (item_type == 0x05u && item_length >= 7u && in_hid != 0) {
            uint8_t address = descriptor[index + 2u];
            uint8_t attributes = descriptor[index + 3u];

            if ((address & 0x80u) != 0 && (attributes & 0x03u) == 0x03u) {
                current_endpoint = address;
                current_mps = (uint16_t)((uint16_t)descriptor[index + 4u] |
                                         ((uint16_t)descriptor[index + 5u] << 8));
                current_interval = descriptor[index + 6u];
                have_endpoint = 1;
            }
        }

        if (in_hid != 0 && have_hid != 0 && have_endpoint != 0 &&
            current_report != 0) {
            *interface_number = current_interface;
            *interface_protocol = current_protocol;
            *endpoint_address = current_endpoint;
            *endpoint_mps = current_mps & 0x7FFu;
            *endpoint_interval = current_interval;
            *report_length = current_report;
            return 0;
        }

        index += item_length;
    }

    return -1;
}

static int read_report_descriptor(struct usb_hid_device *device,
                                  uint8_t interface_number,
                                  uint16_t report_length,
                                  uint32_t *received_out)
{
    int transferred;

    if (report_length == 0 || report_length > USB_HID_CTL_BUFFER) {
        return -1;
    }

    memset(xhci.control_buffer, 0, USB_HID_CTL_BUFFER);
    transferred = control_transfer(device, 0x81u, 0x06u, 0x2200u,
                                   interface_number, report_length,
                                   xhci.control_buffer);
    if (transferred <= 0 || (uint32_t)transferred != report_length) {
        return -1;
    }

    if (received_out != 0) {
        *received_out = (uint32_t)transferred;
    }
    return 0;
}

static int configure_hid(struct usb_hid_device *device,
                         const uint8_t *device_descriptor,
                         uint8_t config_value, uint8_t interface_number,
                         uint8_t interface_protocol, uint8_t endpoint_address,
                         uint16_t endpoint_mps, uint8_t endpoint_interval,
                         uint16_t report_length)
{
    uint32_t endpoint_number = endpoint_address & 0x0Fu;
    uint32_t received = 0;

    device->dci = endpoint_number * 2u +
                  ((endpoint_address & 0x80u) != 0 ? 1u : 0u);
    device->ep_mps = endpoint_mps == 0 ? 8u : endpoint_mps;
    device->ep_interval = endpoint_interval == 0 ? 1u : endpoint_interval;
    device->vendor = (uint16_t)((uint16_t)device_descriptor[8] |
                                ((uint16_t)device_descriptor[9] << 8));
    device->product = (uint16_t)((uint16_t)device_descriptor[10] |
                                 ((uint16_t)device_descriptor[11] << 8));

    if (read_report_descriptor(device, interface_number, report_length,
                               &received) != 0) {
        return -1;
    }

    if (hid_parse_report(xhci.control_buffer, received,
                         &device->layout) != 0) {
        if (interface_protocol == 2u && report_length >= 3u) {
            if (control_transfer(device, 0x21u, 0x0Bu, 0u, interface_number,
                                 0, 0) != 0) {
                return -1;
            }
            boot_mouse_layout(&device->layout, report_length);
        } else {
            return -1;
        }
    }

    device->report_len = device->layout.report_bytes;
    if (device->report_len == 0 ||
        device->report_len > USB_HID_MAX_REPORT_BYTES) {
        return -1;
    }

    if (control_transfer(device, 0x00u, 0x09u, config_value, 0, 0, 0) != 0) {
        return -1;
    }

    (void)control_transfer(device, 0x21u, 0x0Au, 0, interface_number, 0, 0);

    if (configure_endpoint(device) != 0) {
        return -1;
    }

    device->report_phys = alloc_page_zero();
    if (device->report_phys == 0) {
        return -1;
    }
    device->report = (uint8_t *)(uintptr_t)device->report_phys;

    submit_interrupt(device);
    device->ready = 1;
    return 0;
}

static int probe_device(uint32_t port)
{
    uint8_t device_descriptor[18];
    uint8_t config_value = 0;
    uint8_t interface_number = 0;
    uint8_t interface_protocol = 0;
    uint8_t endpoint_address = 0;
    uint8_t endpoint_interval = 0;
    uint16_t endpoint_mps = 0;
    uint16_t report_length = 0;
    uint32_t config_length = 0;
    uint32_t speed = 0;
    struct usb_hid_device *device;
    uint32_t slot = 0;
    uint16_t ep0_mps;

    if (device_count >= USB_HID_MAX_DEVICES) {
        return 1;
    }

    speed = (reg32(xhci.op_offset + 0x400u + (port - 1u) * 0x10u) >> 10) & 0xFu;
    if (speed == 0) {
        return 1;
    }

    if (enable_slot(&slot) != 0) {
        return 1;
    }

    device = &devices[device_count];
    memset(device, 0, sizeof(*device));
    device->slot = slot;
    device->port = port;
    device->speed = speed;
    device->address = (uint8_t)slot;

    uint64_t ep0_phys = alloc_page_zero();
    uint64_t intr_phys = alloc_page_zero();

    if (ep0_phys == 0 || intr_phys == 0) {
        if (ep0_phys != 0) {
            (void)pmm_free_frame(ep0_phys);
        }
        if (intr_phys != 0) {
            (void)pmm_free_frame(intr_phys);
        }
        goto fail;
    }

    device->ep0.trbs = (struct xhci_trb *)(uintptr_t)ep0_phys;
    device->ep0.phys = ep0_phys;
    device->ep0.index = 0;
    device->ep0.cycle = 1;
    device->intr.trbs = (struct xhci_trb *)(uintptr_t)intr_phys;
    device->intr.phys = intr_phys;
    device->intr.index = 0;
    device->intr.cycle = 1;

    ep0_mps = ep0_mps_for_speed(speed);
    device->ep0_mps = ep0_mps;

    if (address_device(device, ep0_mps) != 0) {
        goto fail;
    }

    if (read_device_descriptor(device, device_descriptor) != 0) {
        goto fail;
    }
    if (device_descriptor[4] == 0x09u) {
        goto fail;
    }

    if (read_config_descriptor(device, xhci.control_buffer,
                               &config_length) != 0) {
        goto fail;
    }

    if (parse_config(xhci.control_buffer, config_length, &config_value,
                     &interface_number, &interface_protocol, &endpoint_address,
                     &endpoint_mps, &endpoint_interval,
                     &report_length) != 0) {
        goto fail;
    }
    if (config_value == 0) {
        config_value = 1;
    }

    if (configure_hid(device, device_descriptor, config_value,
                      interface_number, interface_protocol, endpoint_address,
                      endpoint_mps, endpoint_interval, report_length) != 0) {
        goto fail;
    }

    device_count++;
    return 0;

fail:
    teardown_device(device);
    return 1;
}

static int reset_port(uint32_t port, uint32_t *speed_out)
{
    uint32_t offset = xhci.op_offset + 0x400u + (port - 1u) * 0x10u;
    uint32_t portsc = reg32(offset);
    uint32_t neutral;

    if ((portsc & XHCI_PORT_CCS) == 0) {
        return 1;
    }

    neutral = portsc & ~XHCI_PORT_CHANGE_BITS;
    regw32(offset, neutral | XHCI_PORT_PP | XHCI_PORT_PR);

    for (uint64_t spin = 0; spin < XHCI_SPIN_LIMIT; ++spin) {
        portsc = reg32(offset);
        if ((portsc & XHCI_PORT_PR) == 0 &&
            (portsc & (XHCI_PORT_PED | XHCI_PORT_PRC)) != 0) {
            break;
        }
        __asm__ volatile("pause");
    }

    if ((portsc & XHCI_PORT_PED) == 0) {
        regw32(offset, neutral | XHCI_PORT_PP | XHCI_PORT_WPR);
        for (uint64_t spin = 0; spin < XHCI_SPIN_LIMIT; ++spin) {
            portsc = reg32(offset);
            if ((portsc & XHCI_PORT_WPR) == 0 &&
                (portsc & XHCI_PORT_PED) != 0) {
                break;
            }
            __asm__ volatile("pause");
        }
    }

    portsc = reg32(offset);
    regw32(offset, (portsc & ~XHCI_PORT_CHANGE_BITS) | XHCI_PORT_PP |
                   XHCI_PORT_CHANGE_BITS);

    if ((portsc & XHCI_PORT_PED) == 0) {
        return 1;
    }

    *speed_out = (portsc >> 10) & 0xFu;
    return *speed_out != 0 ? 0 : 1;
}

static int controller_reset(void)
{
    uint32_t command = reg32(xhci.op_offset);
    uint32_t status;

    regw32(xhci.op_offset, command & ~(XHCI_USBCMD_RUN | XHCI_USBCMD_INTE));
    for (uint64_t spin = 0; spin < XHCI_SPIN_LIMIT; ++spin) {
        status = reg32(xhci.op_offset + 0x04u);
        if ((status & XHCI_USBSTS_HCHALTED) != 0) {
            break;
        }
        __asm__ volatile("pause");
    }

    regw32(xhci.op_offset, XHCI_USBCMD_HCRST);
    for (uint64_t spin = 0; spin < XHCI_SPIN_LIMIT; ++spin) {
        status = reg32(xhci.op_offset + 0x04u);
        if ((reg32(xhci.op_offset) & XHCI_USBCMD_HCRST) == 0 &&
            (status & XHCI_USBSTS_CNR) == 0) {
            return 0;
        }
        __asm__ volatile("pause");
    }

    return -1;
}

static int controller_init(void)
{
    struct pci_device pci;
    struct pci_bar bar;
    uint32_t hcsparams1;
    uint32_t hcsparams2;
    uint32_t hccparams1;
    uint32_t max_scratchpad;
    uint64_t scratch_array_phys = 0;
    uint32_t scratch_array_pages = 0;

    if (pci_find_class(USB_XHCI_CLASS, USB_XHCI_SUBCLASS, USB_XHCI_PROG_IF,
                       &pci) != 0 &&
        pci_find_device(0x1B36u, 0x000Du, &pci) != 0 &&
        pci_find_device(0x1033u, 0x0194u, &pci) != 0) {
        return 1;
    }
    if (pci_enable_device(&pci) != 0) {
        return -1;
    }
    if (pci_get_bar(&pci, 0, &bar) != 0 || bar.is_io != 0 || bar.base == 0) {
        return -1;
    }
    if (map_mmio(bar.base, bar.size, &xhci.base) != 0) {
        return -1;
    }

    xhci.pci = pci;
    xhci.cap_length = reg8(0x00u);
    if (xhci.cap_length < 0x20u || xhci.cap_length >= 0x100u) {
        return -1;
    }

    xhci.op_offset = xhci.cap_length;
    xhci.db_offset = reg32(0x14u);
    xhci.rt_offset = reg32(0x18u);
    hccparams1 = reg32(0x10u);
    xhci.context_stride = (hccparams1 & 0x04u) != 0 ? 64u : 32u;

    if (controller_reset() != 0) {
        return -1;
    }

    hcsparams1 = reg32(0x04u);
    hcsparams2 = reg32(0x08u);
    hccparams1 = reg32(0x10u);
    xhci.context_stride = (hccparams1 & 0x04u) != 0 ? 64u : 32u;
    xhci.max_slots = hcsparams1 & 0xFFu;
    xhci.max_ports = (hcsparams1 >> 24) & 0xFFu;

    if (xhci.max_slots == 0 || xhci.max_ports == 0) {
        return -1;
    }

    size_t dcbaa_bytes = ((size_t)xhci.max_slots + 1u) * sizeof(uint64_t);
    size_t dcbaa_pages = (dcbaa_bytes + PMM_PAGE_SIZE - 1u) / PMM_PAGE_SIZE;

    xhci.dcbaa_phys = alloc_pages_zero(dcbaa_pages);
    if (xhci.dcbaa_phys == 0) {
        return -1;
    }
    xhci.dcbaa = (uint64_t *)(uintptr_t)xhci.dcbaa_phys;

    max_scratchpad = (((hcsparams2 >> 21) & 0x1Fu) << 5) |
                     ((hcsparams2 >> 27) & 0x1Fu);
    if (max_scratchpad > 64u) {
        return -1;
    }
    if (max_scratchpad != 0) {
        scratch_array_pages = (max_scratchpad * 8u + PMM_PAGE_SIZE - 1u) /
                              PMM_PAGE_SIZE;
        scratch_array_phys = alloc_pages_zero(scratch_array_pages);
        if (scratch_array_phys == 0) {
            return -1;
        }
        uint64_t *scratch = (uint64_t *)(uintptr_t)scratch_array_phys;

        for (uint32_t index = 0; index < max_scratchpad; ++index) {
            uint64_t buffer = alloc_page_zero();

            if (buffer == 0) {
                return -1;
            }
            scratch[index] = buffer;
        }
        xhci.dcbaa[0] = scratch_array_phys;
    }

    uint64_t command_phys = alloc_page_zero();
    uint64_t event_phys = alloc_page_zero();
    uint64_t erst_phys = alloc_page_zero();
    uint64_t control_phys = alloc_page_zero();

    if (command_phys == 0 || event_phys == 0 || erst_phys == 0 ||
        control_phys == 0) {
        return -1;
    }

    xhci.command.trbs = (struct xhci_trb *)(uintptr_t)command_phys;
    xhci.command.phys = command_phys;
    xhci.command.index = 0;
    xhci.command.cycle = 1;
    xhci.event_ring = (struct xhci_trb *)(uintptr_t)event_phys;
    xhci.event_phys = event_phys;
    xhci.event_index = 0;
    xhci.event_cycle = 1;
    xhci.erst_phys = erst_phys;
    xhci.control_phys = control_phys;
    xhci.control_buffer = (uint8_t *)(uintptr_t)control_phys;

    struct xhci_erst_entry *erst =
        (struct xhci_erst_entry *)(uintptr_t)erst_phys;
    erst[0].base = event_phys;
    erst[0].size = XHCI_EVENT_RING_TRBS;
    erst[0].reserved = 0;

    regw32(xhci.op_offset + 0x08u, 1u);
    regw64(xhci.op_offset + 0x30u, xhci.dcbaa_phys);
    regw64(xhci.op_offset + 0x18u, command_phys | 1u);
    regw32(xhci.op_offset + 0x38u, xhci.max_slots);

    regw32(xhci.rt_offset + 0x28u, 1u);
    regw64(xhci.rt_offset + 0x30u, erst_phys);
    regw64(xhci.rt_offset + 0x38u, event_phys);
    regw32(xhci.rt_offset + 0x20u, 0u);

    regw32(xhci.op_offset, XHCI_USBCMD_RUN);
    for (uint64_t spin = 0; spin < XHCI_SPIN_LIMIT; ++spin) {
        uint32_t status = reg32(xhci.op_offset + 0x04u);

        if ((status & XHCI_USBSTS_HCHALTED) == 0) {
            xhci.ready = 1;
            barrier();
            return 0;
        }
        __asm__ volatile("pause");
    }

    return -1;
}

int usb_hid_probe(void)
{
    device_count = 0;
    event_head = 0;
    event_tail = 0;
    event_count = 0;
    memset(&xhci, 0, sizeof(xhci));
    memset(devices, 0, sizeof(devices));

    int status = controller_init();

    if (status != 0) {
        return status;
    }

    for (uint32_t port = 1; port <= xhci.max_ports; ++port) {
        uint32_t speed = 0;

        if (reset_port(port, &speed) != 0) {
            continue;
        }
        (void)probe_device(port);
    }

    return device_count > 0 ? 0 : 1;
}

int usb_hid_ready(void)
{
    return device_count > 0 ? 1 : 0;
}

int usb_hid_device_count(void)
{
    return (int)device_count;
}

int usb_hid_poll_event(struct virtio_input_event *event)
{
    return poll_event(event);
}

static int hid_layout_probe(const uint8_t *descriptor, uint32_t length,
                            struct usb_hid_layout *layout, int relative,
                            int has_report_id, uint8_t report_id,
                            uint32_t report_bytes, uint32_t button_count,
                            int wheel)
{
    if (hid_parse_report(descriptor, length, layout) != 0) {
        return -1;
    }
    if (layout->x.valid == 0 || layout->y.valid == 0) {
        return -1;
    }
    if (layout->x.relative != relative || layout->y.relative != relative) {
        return -1;
    }
    if (layout->has_report_id != has_report_id) {
        return -1;
    }
    if (has_report_id != 0 && layout->report_id != report_id) {
        return -1;
    }
    if (layout->report_bytes != report_bytes) {
        return -1;
    }
    if (layout->button_count != button_count) {
        return -1;
    }
    if ((layout->wheel.valid != 0) != (wheel != 0)) {
        return -1;
    }
    return 0;
}

static void clear_events(void)
{
    event_head = 0;
    event_tail = 0;
    event_count = 0;
}

static int pop_event_check(uint16_t type, uint16_t code, uint32_t value)
{
    if (event_count == 0) {
        return -1;
    }
    if (event_queue[event_head].type != type ||
        event_queue[event_head].code != code ||
        event_queue[event_head].value != value) {
        return -1;
    }
    event_head = (event_head + 1u) % USB_HID_EVENT_QUEUE;
    event_count--;
    return 0;
}

static int hid_hardening_selftest(const uint8_t *mouse, uint32_t mouse_length,
                                  const uint8_t *tablet,
                                  uint32_t tablet_length)
{
    static const uint8_t empty_descriptor[1] = { 0u };
    static const uint8_t truncated[] = { 0x05u, 0x01u, 0x09u };
    static const uint8_t zero_size[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x09u, 0x01u,
        0xA1u, 0x00u, 0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u,
        0x15u, 0x81u, 0x25u, 0x7Fu, 0x75u, 0x00u, 0x95u, 0x02u,
        0x81u, 0x06u, 0xC0u, 0xC0u
    };
    static const uint8_t huge_count[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x09u, 0x01u,
        0xA1u, 0x00u, 0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u,
        0x15u, 0x81u, 0x25u, 0x7Fu, 0x75u, 0x08u, 0x96u, 0x01u,
        0x02u, 0x81u, 0x06u, 0xC0u, 0xC0u
    };
    static const uint8_t report_id_zero[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x85u, 0x00u
    };
    static const uint8_t report_id_split[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u,
        0x85u, 0x01u, 0x05u, 0x09u, 0x19u, 0x01u, 0x29u, 0x01u,
        0x15u, 0x00u, 0x25u, 0x01u, 0x75u, 0x01u, 0x95u, 0x01u,
        0x81u, 0x02u, 0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u,
        0x15u, 0x81u, 0x25u, 0x7Fu, 0x75u, 0x08u, 0x95u, 0x02u,
        0x81u, 0x06u, 0xC0u,
        0xA1u, 0x01u, 0x85u, 0x09u, 0x05u, 0x01u, 0x09u, 0x30u,
        0x09u, 0x31u, 0x15u, 0x00u, 0x26u, 0xFFu, 0x7Fu, 0x75u,
        0x10u, 0x95u, 0x02u, 0x81u, 0x02u, 0xC0u, 0xC0u
    };
    static const uint8_t hwheel_descriptor[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x09u, 0x01u,
        0xA1u, 0x00u, 0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u,
        0x15u, 0x81u, 0x25u, 0x7Fu, 0x75u, 0x08u, 0x95u, 0x02u,
        0x81u, 0x06u, 0x05u, 0x0Cu, 0x0Au, 0x38u, 0x02u, 0x15u,
        0x81u, 0x25u, 0x7Fu, 0x75u, 0x08u, 0x95u, 0x01u, 0x81u,
        0x06u, 0xC0u, 0xC0u
    };
    static const uint8_t five_button[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x09u, 0x01u,
        0xA1u, 0x00u, 0x05u, 0x09u, 0x19u, 0x01u, 0x29u, 0x05u,
        0x15u, 0x00u, 0x25u, 0x01u, 0x95u, 0x05u, 0x75u, 0x01u,
        0x81u, 0x02u, 0x95u, 0x03u, 0x75u, 0x01u, 0x81u, 0x01u,
        0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u, 0x15u, 0x81u,
        0x25u, 0x7Fu, 0x75u, 0x08u, 0x95u, 0x02u, 0x81u, 0x06u,
        0xC0u, 0xC0u
    };
    static struct usb_hid_device device;
    struct usb_hid_layout layout;
    uint8_t report[USB_HID_MAX_REPORT_BYTES];
    int32_t value;

    if (ep0_mps_for_speed(1u) != 8u || ep0_mps_for_speed(3u) != 64u ||
        ep0_mps_for_speed(4u) != 512u) {
        return -1;
    }
    if (ep0_mps_valid(1u, 8u) == 0 || ep0_mps_valid(1u, 16u) == 0 ||
        ep0_mps_valid(1u, 32u) == 0 || ep0_mps_valid(1u, 64u) == 0) {
        return -1;
    }
    if (ep0_mps_valid(1u, 0u) != 0 || ep0_mps_valid(1u, 128u) != 0 ||
        ep0_mps_valid(2u, 8u) == 0 || ep0_mps_valid(2u, 64u) != 0 ||
        ep0_mps_valid(3u, 64u) == 0 || ep0_mps_valid(3u, 8u) != 0 ||
        ep0_mps_valid(4u, 512u) == 0 || ep0_mps_valid(4u, 64u) != 0) {
        return -1;
    }

    if (hid_parse_report(empty_descriptor, 0u, &layout) != -1) {
        return -1;
    }
    if (hid_parse_report(truncated, (uint32_t)sizeof(truncated), &layout) != -1) {
        return -1;
    }
    if (hid_parse_report(zero_size, (uint32_t)sizeof(zero_size), &layout) != -1) {
        return -1;
    }
    if (hid_parse_report(huge_count, (uint32_t)sizeof(huge_count),
                         &layout) != -1) {
        return -1;
    }
    if (hid_parse_report(report_id_zero, (uint32_t)sizeof(report_id_zero),
                         &layout) != -1) {
        return -1;
    }

    if (hid_parse_report(report_id_split, (uint32_t)sizeof(report_id_split),
                         &layout) != 0) {
        return -1;
    }
    if (layout.has_report_id == 0 || layout.report_id != 9u ||
        layout.report_bytes != 5u) {
        return -1;
    }
    memset(report, 0, sizeof(report));
    report[0] = 0x09u;
    report[1] = 0x39u;
    report[2] = 0x30u;
    report[3] = 0xA0u;
    report[4] = 0x5Bu;
    if (hid_extract(&layout.x, report + 1, 4u, &value) != 0 ||
        value != 12345) {
        return -1;
    }
    if (hid_extract(&layout.y, report + 1, 4u, &value) != 0 ||
        value != 23456) {
        return -1;
    }

    if (hid_parse_report(hwheel_descriptor,
                         (uint32_t)sizeof(hwheel_descriptor),
                         &layout) != 0) {
        return -1;
    }
    if (layout.hwheel.valid == 0 || layout.x.relative == 0) {
        return -1;
    }
    memset(report, 0, sizeof(report));
    report[0] = 0x01u;
    report[1] = 0x02u;
    report[2] = 0xFEu;
    if (hid_extract(&layout.x, report, 3u, &value) != 0 || value != 1) {
        return -1;
    }
    if (hid_extract(&layout.hwheel, report, 3u, &value) != 0 ||
        value != -2) {
        return -1;
    }

    if (hid_parse_report(five_button, (uint32_t)sizeof(five_button),
                         &layout) != 0) {
        return -1;
    }
    if (layout.button_count != 5u) {
        return -1;
    }
    memset(report, 0, sizeof(report));
    report[0] = 0x1Fu;
    for (uint32_t index = 0; index < 5u; ++index) {
        if (hid_extract(&layout.buttons[index], report, 3u, &value) != 0 ||
            value != 1) {
            return -1;
        }
    }

    if (hid_parse_report(mouse, mouse_length, &layout) != 0) {
        return -1;
    }
    memset(&device, 0, sizeof(device));
    device.layout = layout;
    clear_events();
    memset(report, 0, sizeof(report));
    report[0] = 0x00u;
    report[1] = 0x7Fu;
    report[2] = 0x81u;
    report[3] = 0xFFu;
    if (decode_report(&device, report, 4u, 1) != 3) {
        return -1;
    }
    if (pop_event_check(VIRTIO_INPUT_EV_REL, 0u, 127u) != 0 ||
        pop_event_check(VIRTIO_INPUT_EV_REL, 1u, (uint32_t)-127) != 0 ||
        pop_event_check(VIRTIO_INPUT_EV_REL, USB_HID_REL_WHEEL,
                        (uint32_t)-1) != 0) {
        return -1;
    }
    if (event_count != 0 || device.events != 3u) {
        return -1;
    }
    device.prev_buttons = 0;

    if (hid_parse_report(tablet, tablet_length, &layout) != 0) {
        return -1;
    }
    if (normalize_field(&layout.x, 0) != 0u ||
        normalize_field(&layout.x, 32767) != 32767u ||
        normalize_field(&layout.x, -1) != 0u ||
        normalize_field(&layout.x, 40000) != 32767u) {
        return -1;
    }

    boot_mouse_layout(&layout, 3u);
    if (layout.report_bytes != 3u || layout.wheel.valid != 0 ||
        layout.button_count != 3u) {
        return -1;
    }
    boot_mouse_layout(&layout, 4u);
    if (layout.report_bytes != 4u || layout.wheel.valid == 0) {
        return -1;
    }

    clear_events();
    for (uint32_t index = 0; index < USB_HID_EVENT_QUEUE + 8u; ++index) {
        int queued = queue_event(VIRTIO_INPUT_EV_KEY, USB_HID_BTN_LEFT, index);

        if ((index < USB_HID_EVENT_QUEUE) != (queued != 0)) {
            return -1;
        }
    }
    if (event_count != USB_HID_EVENT_QUEUE) {
        return -1;
    }
    if (queue_event(VIRTIO_INPUT_EV_KEY, USB_HID_BTN_LEFT, 0u) != 0) {
        return -1;
    }
    clear_events();

    for (uint32_t index = 0; index < USB_HID_EVENT_QUEUE; ++index) {
        if (queue_event(VIRTIO_INPUT_EV_KEY, USB_HID_BTN_LEFT, index) == 0) {
            return -1;
        }
    }
    memset(report, 0, sizeof(report));
    report[0] = 0x01u;
    report[1] = 0x01u;
    report[2] = 0x01u;
    uint32_t events_before = device.events;

    if (decode_report(&device, report, 4u, 1) != 0 ||
        device.events != events_before) {
        return -1;
    }
    clear_events();

    return 0;
}

static int hid_descriptor_selftest(void)
{
    static const uint8_t mouse[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x09u, 0x01u,
        0xA1u, 0x00u, 0x05u, 0x09u, 0x19u, 0x01u, 0x29u, 0x03u,
        0x15u, 0x00u, 0x25u, 0x01u, 0x95u, 0x03u, 0x75u, 0x01u,
        0x81u, 0x02u, 0x95u, 0x01u, 0x75u, 0x05u, 0x81u, 0x01u,
        0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u, 0x09u, 0x38u,
        0x15u, 0x81u, 0x25u, 0x7Fu, 0x75u, 0x08u, 0x95u, 0x03u,
        0x81u, 0x06u, 0xC0u, 0xC0u
    };
    static const uint8_t tablet[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x09u, 0x01u,
        0xA1u, 0x00u, 0x05u, 0x09u, 0x19u, 0x01u, 0x29u, 0x03u,
        0x15u, 0x00u, 0x25u, 0x01u, 0x95u, 0x03u, 0x75u, 0x01u,
        0x81u, 0x02u, 0x95u, 0x01u, 0x75u, 0x05u, 0x81u, 0x01u,
        0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u, 0x15u, 0x00u,
        0x26u, 0xFFu, 0x7Fu, 0x75u, 0x10u, 0x95u, 0x02u, 0x81u,
        0x02u, 0xC0u, 0xC0u
    };
    static const uint8_t tablet_id[] = {
        0x05u, 0x01u, 0x09u, 0x02u, 0xA1u, 0x01u, 0x85u, 0x02u,
        0x09u, 0x01u, 0xA1u, 0x00u, 0x05u, 0x09u, 0x19u, 0x01u,
        0x29u, 0x02u, 0x15u, 0x00u, 0x25u, 0x01u, 0x95u, 0x02u,
        0x75u, 0x01u, 0x81u, 0x02u, 0x95u, 0x01u, 0x75u, 0x06u,
        0x81u, 0x01u, 0x05u, 0x01u, 0x09u, 0x30u, 0x09u, 0x31u,
        0x15u, 0x00u, 0x26u, 0xFFu, 0x7Fu, 0x75u, 0x10u, 0x95u,
        0x02u, 0x81u, 0x02u, 0xC0u, 0xC0u
    };
    static const uint8_t mouse_report[4] = { 0x02u, 0x25u, 0xE9u, 0x01u };
    static const uint8_t tablet_report[5] = { 0x01u, 0x39u, 0x30u, 0xA0u,
                                              0x5Bu };
    static const uint8_t tablet_id_report[6] = { 0x02u, 0x01u, 0x39u, 0x30u,
                                                 0xA0u, 0x5Bu };
    struct usb_hid_layout layout;
    int32_t x_value;
    int32_t y_value;
    int32_t value;

    if (hid_layout_probe(mouse, (uint32_t)sizeof(mouse), &layout, 1, 0, 0,
                         4u, 3u, 1) != 0) {
        return -1;
    }
    if (hid_extract(&layout.x, mouse_report, sizeof(mouse_report),
                    &x_value) != 0 || x_value != 37) {
        return -1;
    }
    if (hid_extract(&layout.y, mouse_report, sizeof(mouse_report),
                    &y_value) != 0 || y_value != -23) {
        return -1;
    }
    if (hid_extract(&layout.wheel, mouse_report, sizeof(mouse_report),
                    &value) != 0 || value != 1) {
        return -1;
    }
    if (hid_extract(&layout.buttons[1], mouse_report, sizeof(mouse_report),
                    &value) != 0 || value != 1) {
        return -1;
    }
    if (hid_extract(&layout.buttons[0], mouse_report, sizeof(mouse_report),
                    &value) != 0 || value != 0) {
        return -1;
    }

    if (hid_layout_probe(tablet, (uint32_t)sizeof(tablet), &layout, 0, 0, 0,
                         5u, 3u, 0) != 0) {
        return -1;
    }
    if (hid_extract(&layout.x, tablet_report, sizeof(tablet_report),
                    &x_value) != 0 || x_value != 12345) {
        return -1;
    }
    if (hid_extract(&layout.y, tablet_report, sizeof(tablet_report),
                    &y_value) != 0 || y_value != 23456) {
        return -1;
    }
    if (normalize_field(&layout.x, x_value) != 12345u ||
        normalize_field(&layout.y, y_value) != 23456u) {
        return -1;
    }

    if (hid_layout_probe(tablet_id, (uint32_t)sizeof(tablet_id), &layout, 0,
                         1, 2u, 6u, 2u, 0) != 0) {
        return -1;
    }
    if (hid_extract(&layout.x, tablet_id_report + 1,
                    sizeof(tablet_id_report) - 1u, &x_value) != 0 ||
        x_value != 12345) {
        return -1;
    }
    if (hid_extract(&layout.y, tablet_id_report + 1,
                    sizeof(tablet_id_report) - 1u, &y_value) != 0 ||
        y_value != 23456) {
        return -1;
    }

    return hid_hardening_selftest(mouse, (uint32_t)sizeof(mouse), tablet,
                                  (uint32_t)sizeof(tablet));
}

static int synthetic_report(struct usb_hid_device *device)
{
    const struct usb_hid_layout *layout = &device->layout;
    uint8_t report[USB_HID_MAX_REPORT_BYTES];
    uint8_t *payload = report;
    uint32_t payload_length = layout->report_bytes;
    uint32_t before = event_count;
    int32_t value;
    uint32_t raw_x;
    uint32_t raw_y;

    memset(report, 0, sizeof(report));
    if (layout->has_report_id != 0) {
        report[0] = layout->report_id;
        payload = report + 1;
        payload_length--;
    }

    value = layout->x.logical_min < 0 ? 1
            : layout->x.logical_min +
              (layout->x.logical_max - layout->x.logical_min) / 2;
    raw_x = (uint32_t)value;
    value = layout->y.logical_min < 0 ? 1
            : layout->y.logical_min +
              (layout->y.logical_max - layout->y.logical_min) / 2;
    raw_y = (uint32_t)value;

    hid_store(&layout->x, payload, payload_length, raw_x);
    hid_store(&layout->y, payload, payload_length, raw_y);
    if (layout->button_count > 0) {
        hid_store(&layout->buttons[0], payload, payload_length, 1u);
    }

    device->prev_buttons = 0;
    (void)decode_report(device, report, layout->report_bytes, 1);
    device->prev_buttons = 0;

    return event_count != before ? 0 : -1;
}

int usb_hid_selftest(void)
{
    uint32_t mice = 0;
    uint32_t tablets = 0;
    int decode_ok = 1;

    if (hid_descriptor_selftest() != 0) {
        serial_puts("RBOS_L4_USB_HID_FIELDS_FAIL\n");
        return -1;
    }
    serial_puts("RBOS_L4_USB_HID_FIELDS_OK\n");

    if (device_count == 0) {
        serial_puts("RBOS_L4_USB_HID_FAIL not_ready\n");
        return -1;
    }

    for (uint32_t index = 0; index < device_count; ++index) {
        struct usb_hid_device *device = &devices[index];

        if (device->ready == 0) {
            decode_ok = 0;
            continue;
        }
        if (device->layout.x.relative != 0) {
            mice++;
        } else {
            tablets++;
        }
        if (synthetic_report(device) != 0) {
            decode_ok = 0;
        }
    }

    while (poll_event(0) == 1) {
    }

    if (decode_ok != 0) {
        serial_puts("RBOS_L4_USB_HID_DECODE_OK\n");
    } else {
        serial_puts("RBOS_L4_USB_HID_DECODE_FAIL\n");
    }

    uint32_t ready_devices = 0;
    uint32_t absolute_devices = 0;
    uint32_t button_devices = 0;
    uint32_t wheel_devices = 0;

    for (uint32_t index = 0; index < device_count; ++index) {
        if (devices[index].ready == 0) {
            continue;
        }
        ready_devices++;
        if (devices[index].layout.x.relative == 0) {
            absolute_devices++;
        }
        if (devices[index].layout.button_count != 0) {
            button_devices++;
        }
        if (devices[index].layout.wheel.valid != 0) {
            wheel_devices++;
        }
    }

    int live = 0;

    for (uint64_t spin = 0; spin < XHCI_LIVE_SPIN_LIMIT; ++spin) {
        struct virtio_input_event event;

        while (poll_event(&event) == 1) {
        }

        uint32_t covered = 0;
        uint32_t absolute_events = 0;
        uint32_t key_events = 0;
        uint32_t wheel_events = 0;

        for (uint32_t index = 0; index < device_count; ++index) {
            if (devices[index].ready == 0) {
                continue;
            }
            if (devices[index].live_events != 0) {
                covered++;
            }
            absolute_events += devices[index].live_abs;
            key_events += devices[index].live_key;
            wheel_events += devices[index].live_wheel;
        }

        if (ready_devices != 0 && covered == ready_devices &&
            (absolute_devices == 0 || absolute_events != 0) &&
            (button_devices == 0 || key_events != 0) &&
            (wheel_devices == 0 || wheel_events != 0)) {
            live = 1;
            break;
        }

        if ((spin & 0x3FFu) == 0) {
            (void)reg32(xhci.op_offset + 0x04u);
        }
        __asm__ volatile("pause");
    }

    for (uint32_t index = 0; index < device_count; ++index) {
        serial_puts("RBOS_L4_USB_HID_LIVE_DEV SLOT=");
        serial_write_hex(devices[index].slot);
        serial_puts(" PORT=");
        serial_write_hex(devices[index].port);
        serial_puts(" READY=");
        serial_write_hex(devices[index].ready ? 1u : 0u);
        serial_puts(" EVENTS=");
        serial_write_hex(devices[index].live_events);
        serial_puts(" REL=");
        serial_write_hex(devices[index].live_rel);
        serial_puts(" ABS=");
        serial_write_hex(devices[index].live_abs);
        serial_puts(" KEY=");
        serial_write_hex(devices[index].live_key);
        serial_puts(" WHEEL=");
        serial_write_hex(devices[index].live_wheel);
        serial_puts(" HWHEEL=");
        serial_write_hex(devices[index].live_hwheel);
        serial_puts("\n");
    }

    if (live != 0) {
        serial_puts("RBOS_L4_USB_HID_LIVE_OK\n");
    } else {
        serial_puts("RBOS_L4_USB_HID_LIVE_ABSENT\n");
    }

    serial_puts("RBOS_L4_USB_HID_OK DEVICES=");
    serial_write_hex(device_count);
    serial_puts(" MICE=");
    serial_write_hex(mice);
    serial_puts(" TABLETS=");
    serial_write_hex(tablets);
    serial_puts(" EVENTS=");
    uint32_t total_events = 0;

    for (uint32_t index = 0; index < device_count; ++index) {
        total_events += devices[index].events;
    }
    serial_write_hex(total_events);
    for (uint32_t index = 0; index < device_count; ++index) {
        serial_puts(" DEV");
        serial_write_hex(index);
        serial_puts("=SLOT:");
        serial_write_hex(devices[index].slot);
        serial_puts(",PORT:");
        serial_write_hex(devices[index].port);
        serial_puts(",VENDOR:");
        serial_write_hex(devices[index].vendor);
        serial_puts(",PRODUCT:");
        serial_write_hex(devices[index].product);
        serial_puts(",REPORT:");
        serial_write_hex(devices[index].report_len);
    }
    serial_puts("\n");

    return decode_ok != 0 && live != 0 ? 0 : -1;
}
