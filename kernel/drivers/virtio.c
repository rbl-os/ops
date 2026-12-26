#include "virtio.h"
#include "heap.h"
#include "memutil.h"
#include "vmm.h"

#define VIRTQ_MAX_SIZE 256u
#define VIRTQ_MAX_BUFFERS 8u
#define VIRTIO_SPIN_LIMIT 10000000ULL

#define VIRTIO_COMMON_DEVICE_FEATURE_SELECT 0x00u
#define VIRTIO_COMMON_DEVICE_FEATURE 0x04u
#define VIRTIO_COMMON_DRIVER_FEATURE_SELECT 0x08u
#define VIRTIO_COMMON_DRIVER_FEATURE 0x0Cu
#define VIRTIO_COMMON_NUM_QUEUES 0x12u
#define VIRTIO_COMMON_DEVICE_STATUS 0x14u
#define VIRTIO_COMMON_QUEUE_SELECT 0x16u
#define VIRTIO_COMMON_QUEUE_SIZE 0x18u
#define VIRTIO_COMMON_QUEUE_ENABLE 0x1Cu
#define VIRTIO_COMMON_QUEUE_NOTIFY_OFF 0x1Eu
#define VIRTIO_COMMON_QUEUE_DESC 0x20u
#define VIRTIO_COMMON_QUEUE_DRIVER 0x28u
#define VIRTIO_COMMON_QUEUE_DEVICE 0x30u

#define VIRTIO_MMIO_WINDOW_BASE 0x0000008100000000ULL
#define VIRTIO_MMIO_WINDOW_STRIDE 0x0000000000010000ULL

static uint64_t next_mmio_window = VIRTIO_MMIO_WINDOW_BASE;

struct virtio_caps {
    uint8_t common_bar;
    uint8_t notify_bar;
    uint8_t isr_bar;
    uint8_t device_bar;
    uint32_t common_offset;
    uint32_t common_length;
    uint32_t notify_offset;
    uint32_t notify_length;
    uint32_t isr_offset;
    uint32_t isr_length;
    uint32_t device_offset;
    uint32_t device_length;
    uint32_t notify_off_multiplier;
    int have_common;
    int have_notify;
    int have_isr;
    int have_device;
};

typedef uint8_t (*virtio_cfg_read_fn)(const void *context, uint8_t offset);

static int virtio_cap_bar_is_valid(uint8_t bar)
{
    return bar < 6u;
}

static int virtio_cap_type_is_known(uint8_t cfg_type)
{
    switch (cfg_type) {
    case VIRTIO_PCI_CAP_COMMON_CFG:
    case VIRTIO_PCI_CAP_NOTIFY_CFG:
    case VIRTIO_PCI_CAP_ISR_CFG:
    case VIRTIO_PCI_CAP_DEVICE_CFG:
    case VIRTIO_PCI_CAP_PCI_CFG:
        return 1;
    default:
        return 0;
    }
}

static uint32_t virtio_cfg_read32(const void *context,
                                  virtio_cfg_read_fn read, uint8_t offset)
{
    uint32_t value = 0;

    for (uint32_t index = 0; index < 4u; ++index) {
        value |= (uint32_t)read(context, (uint8_t)(offset + index))
                 << (index * 8u);
    }

    return value;
}

static void virtio_parse_capabilities(const void *context,
                                      virtio_cfg_read_fn read,
                                      struct virtio_caps *caps)
{
    uint8_t pointer;

    memset(caps, 0, sizeof(*caps));
    caps->notify_off_multiplier = 1u;

    pointer = (uint8_t)(read(context, 0x34u) & 0xFCu);
    for (uint32_t guard = 0; guard < 48u; ++guard) {
        uint8_t cap_id;
        uint8_t next;
        uint8_t cap_length;

        if (pointer < 0x40u) {
            break;
        }
        if ((uint16_t)pointer + 4u > 0x100u) {
            break;
        }

        cap_id = read(context, pointer);
        next = read(context, (uint8_t)(pointer + 1u));
        cap_length = read(context, (uint8_t)(pointer + 2u));

        if (cap_id == VIRTIO_PCI_CAP_VNDR && cap_length >= 16u &&
            (uint16_t)pointer + 16u <= 0x100u) {
            uint8_t cfg_type = read(context, (uint8_t)(pointer + 3u));
            uint8_t bar = read(context, (uint8_t)(pointer + 4u));

            if (virtio_cap_type_is_known(cfg_type) != 0 &&
                virtio_cap_bar_is_valid(bar) != 0) {
                uint32_t offset =
                    virtio_cfg_read32(context, read,
                                      (uint8_t)(pointer + 8u));
                uint32_t length =
                    virtio_cfg_read32(context, read,
                                      (uint8_t)(pointer + 12u));

                if (cfg_type == VIRTIO_PCI_CAP_COMMON_CFG) {
                    caps->common_bar = bar;
                    caps->common_offset = offset;
                    caps->common_length = length;
                    caps->have_common = 1;
                } else if (cfg_type == VIRTIO_PCI_CAP_NOTIFY_CFG) {
                    caps->notify_bar = bar;
                    caps->notify_offset = offset;
                    caps->notify_length = length;
                    caps->have_notify = 1;
                    if (cap_length >= 20u &&
                        (uint16_t)pointer + 20u <= 0x100u) {
                        caps->notify_off_multiplier =
                            virtio_cfg_read32(context, read,
                                              (uint8_t)(pointer + 16u));
                    }
                } else if (cfg_type == VIRTIO_PCI_CAP_ISR_CFG) {
                    caps->isr_bar = bar;
                    caps->isr_offset = offset;
                    caps->isr_length = length;
                    caps->have_isr = 1;
                } else if (cfg_type == VIRTIO_PCI_CAP_DEVICE_CFG) {
                    caps->device_bar = bar;
                    caps->device_offset = offset;
                    caps->device_length = length;
                    caps->have_device = 1;
                }
            }
        }

        if (next == 0 || next == pointer) {
            break;
        }
        pointer = (uint8_t)(next & 0xFCu);
    }
}

static uint8_t virtio_test_cfg_read(const void *context, uint8_t offset)
{
    return ((const uint8_t *)context)[offset];
}

static void virtio_test_cfg_write32(uint8_t *config, uint8_t offset,
                                    uint32_t value)
{
    for (uint32_t index = 0; index < 4u; ++index) {
        config[(uint8_t)(offset + index)] =
            (uint8_t)(value >> (index * 8u));
    }
}

static int virtio_capability_parser_selftest(void)
{
    uint8_t config[0x100];
    struct virtio_caps caps;

    memset(config, 0, sizeof(config));
    config[0x34] = 0x40u;
    config[0x40] = VIRTIO_PCI_CAP_VNDR;
    config[0x41] = 0x60u;
    config[0x42] = 16u;
    config[0x43] = VIRTIO_PCI_CAP_COMMON_CFG;
    config[0x44] = 0u;
    virtio_test_cfg_write32(config, 0x48u, 0x1000u);
    virtio_test_cfg_write32(config, 0x4Cu, 0x40u);
    config[0x60] = VIRTIO_PCI_CAP_VNDR;
    config[0x61] = 0x80u;
    config[0x62] = 20u;
    config[0x63] = VIRTIO_PCI_CAP_NOTIFY_CFG;
    config[0x64] = 1u;
    virtio_test_cfg_write32(config, 0x68u, 0x2000u);
    virtio_test_cfg_write32(config, 0x6Cu, 0x100u);
    virtio_test_cfg_write32(config, 0x70u, 4u);
    config[0x80] = VIRTIO_PCI_CAP_VNDR;
    config[0x81] = 0u;
    config[0x82] = 16u;
    config[0x83] = VIRTIO_PCI_CAP_DEVICE_CFG;
    config[0x84] = 2u;
    virtio_test_cfg_write32(config, 0x88u, 0x3000u);
    virtio_test_cfg_write32(config, 0x8Cu, 0x20u);

    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common == 0 || caps.common_bar != 0u ||
        caps.common_offset != 0x1000u || caps.common_length != 0x40u ||
        caps.have_notify == 0 || caps.notify_bar != 1u ||
        caps.notify_offset != 0x2000u || caps.notify_length != 0x100u ||
        caps.notify_off_multiplier != 4u ||
        caps.have_device == 0 || caps.device_bar != 2u ||
        caps.device_offset != 0x3000u || caps.device_length != 0x20u) {
        return -1;
    }

    memset(config, 0, sizeof(config));
    config[0x34] = 0xF0u;
    config[0xF0] = VIRTIO_PCI_CAP_VNDR;
    config[0xF1] = 0u;
    config[0xF2] = 16u;
    config[0xF3] = VIRTIO_PCI_CAP_COMMON_CFG;
    config[0xF4] = 0u;
    virtio_test_cfg_write32(config, 0xF8u, 0x1234u);
    virtio_test_cfg_write32(config, 0xFCu, 0x56u);
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common == 0 || caps.common_offset != 0x1234u ||
        caps.common_length != 0x56u) {
        return -1;
    }

    memset(config, 0, sizeof(config));
    config[0x34] = 0xF8u;
    config[0xF8] = VIRTIO_PCI_CAP_VNDR;
    config[0xF9] = 0u;
    config[0xFA] = 16u;
    config[0xFB] = VIRTIO_PCI_CAP_COMMON_CFG;
    config[0xFC] = 0u;
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common != 0) {
        return -1;
    }

    memset(config, 0, sizeof(config));
    config[0x34] = 0xFCu;
    config[0xFC] = VIRTIO_PCI_CAP_VNDR;
    config[0xFD] = 0u;
    config[0xFE] = 16u;
    config[0xFF] = VIRTIO_PCI_CAP_COMMON_CFG;
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common != 0) {
        return -1;
    }

    memset(config, 0, sizeof(config));
    config[0x34] = 0x40u;
    config[0x40] = VIRTIO_PCI_CAP_VNDR;
    config[0x41] = 0x40u;
    config[0x42] = 16u;
    config[0x43] = VIRTIO_PCI_CAP_COMMON_CFG;
    config[0x44] = 0u;
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common == 0) {
        return -1;
    }

    memset(config, 0, sizeof(config));
    config[0x34] = 0x40u;
    config[0x40] = VIRTIO_PCI_CAP_VNDR;
    config[0x41] = 0u;
    config[0x42] = 16u;
    config[0x43] = VIRTIO_PCI_CAP_COMMON_CFG;
    config[0x44] = 6u;
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common != 0) {
        return -1;
    }

    config[0x44] = 0xFFu;
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common != 0) {
        return -1;
    }

    config[0x44] = 0u;
    config[0x43] = 99u;
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common != 0) {
        return -1;
    }

    config[0x43] = VIRTIO_PCI_CAP_COMMON_CFG;
    config[0x42] = 15u;
    virtio_parse_capabilities(config, virtio_test_cfg_read, &caps);
    if (caps.have_common != 0) {
        return -1;
    }

    return 0;
}

int virtio_capability_selftest(void)
{
    for (uint32_t bar = 0; bar < 256u; ++bar) {
        int expected = bar < 6u ? 1 : 0;

        if (virtio_cap_bar_is_valid((uint8_t)bar) != expected) {
            return -1;
        }
    }

    if (virtio_cap_type_is_known(VIRTIO_PCI_CAP_COMMON_CFG) == 0 ||
        virtio_cap_type_is_known(VIRTIO_PCI_CAP_NOTIFY_CFG) == 0 ||
        virtio_cap_type_is_known(VIRTIO_PCI_CAP_ISR_CFG) == 0 ||
        virtio_cap_type_is_known(VIRTIO_PCI_CAP_DEVICE_CFG) == 0 ||
        virtio_cap_type_is_known(VIRTIO_PCI_CAP_PCI_CFG) == 0 ||
        virtio_cap_type_is_known(0u) != 0 ||
        virtio_cap_type_is_known(99u) != 0) {
        return -1;
    }

    if (virtio_capability_parser_selftest() != 0) {
        return -1;
    }

    return 0;
}

static void memory_barrier(void)
{
    __asm__ volatile("mfence" : : : "memory");
}

uint8_t virtio_read8(volatile uint8_t *base, uint32_t offset)
{
    return *(volatile uint8_t *)(base + offset);
}

uint16_t virtio_read16(volatile uint8_t *base, uint32_t offset)
{
    return *(volatile uint16_t *)(base + offset);
}

uint32_t virtio_read32(volatile uint8_t *base, uint32_t offset)
{
    return *(volatile uint32_t *)(base + offset);
}

uint64_t virtio_read64(volatile uint8_t *base, uint32_t offset)
{
    uint64_t low = *(volatile uint32_t *)(base + offset);
    uint64_t high = *(volatile uint32_t *)(base + offset + 4u);

    return low | (high << 32);
}

void virtio_write8(volatile uint8_t *base, uint32_t offset, uint8_t value)
{
    *(volatile uint8_t *)(base + offset) = value;
}

void virtio_write16(volatile uint8_t *base, uint32_t offset, uint16_t value)
{
    *(volatile uint16_t *)(base + offset) = value;
}

void virtio_write32(volatile uint8_t *base, uint32_t offset, uint32_t value)
{
    *(volatile uint32_t *)(base + offset) = value;
}

void virtio_write64(volatile uint8_t *base, uint32_t offset, uint64_t value)
{
    *(volatile uint32_t *)(base + offset) = (uint32_t)(value & 0xFFFFFFFFu);
    *(volatile uint32_t *)(base + offset + 4u) = (uint32_t)(value >> 32);
}

static int map_mmio_region(uint64_t bar_base, uint32_t offset, uint32_t length,
                           volatile uint8_t **out)
{
    uint64_t physical;
    uint64_t page;
    uint64_t window;
    uint32_t page_offset;
    uint64_t span;
    uint64_t pages;

    if (out == 0 || bar_base == 0) {
        return -1;
    }
    if (length == 0) {
        length = VMM_PAGE_SIZE;
    }

    physical = bar_base + offset;
    page = physical & ~(VMM_PAGE_SIZE - 1ULL);
    page_offset = (uint32_t)(physical & (VMM_PAGE_SIZE - 1ULL));
    span = (uint64_t)page_offset + length;
    pages = (span + VMM_PAGE_SIZE - 1ULL) / VMM_PAGE_SIZE;
    window = next_mmio_window;

    if (pages == 0 || pages > 64) {
        return -1;
    }

    for (uint64_t index = 0; index < pages; ++index) {
        if (vmm_map_page(window + index * VMM_PAGE_SIZE,
                         page + index * VMM_PAGE_SIZE,
                         VMM_FLAG_WRITABLE | VMM_FLAG_PCD | VMM_FLAG_PWT) != 0) {
            return -1;
        }
    }

    *out = (volatile uint8_t *)(uintptr_t)(window + page_offset);
    next_mmio_window = window + VIRTIO_MMIO_WINDOW_STRIDE;

    return 0;
}

static uint16_t lower_power_of_two(uint16_t value)
{
    uint16_t result = 1;

    while ((uint16_t)(result << 1) != 0 && (uint16_t)(result << 1) <= value) {
        result = (uint16_t)(result << 1);
    }

    return result;
}

static uint8_t virtio_pci_cfg_read(const void *context, uint8_t offset)
{
    return pci_read8((const struct pci_device *)context, offset);
}

int virtio_pci_init(struct virtio_dev *dev, const struct pci_device *pci)
{
    struct virtio_caps caps;
    uint64_t bar_base[6] = {0, 0, 0, 0, 0, 0};
    int bar_valid[6] = {0, 0, 0, 0, 0, 0};
    uint16_t status;

    if (dev == 0 || pci == 0) {
        return -1;
    }

    memset(dev, 0, sizeof(*dev));
    dev->pci = *pci;

    if (pci_enable_device(pci) != 0) {
        return -1;
    }

    status = pci_read16(pci, 0x06);
    if ((status & 0x0010u) == 0) {
        return -1;
    }

    virtio_parse_capabilities(pci, virtio_pci_cfg_read, &caps);

    if (!caps.have_common || !caps.have_notify || !caps.have_device) {
        return -1;
    }

    if (bar_valid[caps.common_bar] == 0) {
        struct pci_bar bar;

        if (pci_get_bar(pci, caps.common_bar, &bar) != 0) {
            return -1;
        }
        bar_base[caps.common_bar] = bar.base;
        bar_valid[caps.common_bar] = 1;
    }
    if (bar_valid[caps.notify_bar] == 0) {
        struct pci_bar bar;

        if (pci_get_bar(pci, caps.notify_bar, &bar) != 0) {
            return -1;
        }
        bar_base[caps.notify_bar] = bar.base;
        bar_valid[caps.notify_bar] = 1;
    }
    if (bar_valid[caps.device_bar] == 0) {
        struct pci_bar bar;

        if (pci_get_bar(pci, caps.device_bar, &bar) != 0) {
            return -1;
        }
        bar_base[caps.device_bar] = bar.base;
        bar_valid[caps.device_bar] = 1;
    }

    if (map_mmio_region(bar_base[caps.common_bar], caps.common_offset,
                        caps.common_length, &dev->common) != 0) {
        return -1;
    }
    if (map_mmio_region(bar_base[caps.notify_bar], caps.notify_offset,
                        caps.notify_length, &dev->notify_base) != 0) {
        return -1;
    }
    if (map_mmio_region(bar_base[caps.device_bar], caps.device_offset,
                        caps.device_length, &dev->device_cfg) != 0) {
        return -1;
    }

    if (caps.have_isr) {
        if (bar_valid[caps.isr_bar] == 0) {
            struct pci_bar bar;

            if (pci_get_bar(pci, caps.isr_bar, &bar) != 0) {
                return -1;
            }
            bar_base[caps.isr_bar] = bar.base;
            bar_valid[caps.isr_bar] = 1;
        }
        if (map_mmio_region(bar_base[caps.isr_bar], caps.isr_offset,
                            caps.isr_length, &dev->isr) != 0) {
            dev->isr = 0;
        }
    }

    dev->notify_off_multiplier = caps.notify_off_multiplier;
    dev->device_cfg_length = caps.device_length;
    dev->num_queues = virtio_read16(dev->common, VIRTIO_COMMON_NUM_QUEUES);
    dev->status = 0;

    return 0;
}

int virtio_begin_features(struct virtio_dev *dev, uint64_t extra_features)
{
    uint64_t offered;
    uint64_t wanted = 0;

    if (dev == 0 || dev->common == 0) {
        return -1;
    }

    virtio_write8(dev->common, VIRTIO_COMMON_DEVICE_STATUS, 0);
    for (uint32_t spin = 0; spin < VIRTIO_SPIN_LIMIT; ++spin) {
        if (virtio_read8(dev->common, VIRTIO_COMMON_DEVICE_STATUS) == 0) {
            break;
        }
    }

    dev->status = VIRTIO_STATUS_ACK;
    virtio_write8(dev->common, VIRTIO_COMMON_DEVICE_STATUS, dev->status);
    dev->status |= VIRTIO_STATUS_DRIVER;
    virtio_write8(dev->common, VIRTIO_COMMON_DEVICE_STATUS, dev->status);

    virtio_write32(dev->common, VIRTIO_COMMON_DEVICE_FEATURE_SELECT, 0);
    offered = virtio_read32(dev->common, VIRTIO_COMMON_DEVICE_FEATURE);
    virtio_write32(dev->common, VIRTIO_COMMON_DEVICE_FEATURE_SELECT, 1);
    offered |= (uint64_t)virtio_read32(dev->common, VIRTIO_COMMON_DEVICE_FEATURE) << 32;

    if ((offered & (1ULL << VIRTIO_F_VERSION_1)) != 0) {
        wanted |= 1ULL << VIRTIO_F_VERSION_1;
    }
    wanted |= extra_features & offered;

    virtio_write32(dev->common, VIRTIO_COMMON_DRIVER_FEATURE_SELECT, 0);
    virtio_write32(dev->common, VIRTIO_COMMON_DRIVER_FEATURE,
                   (uint32_t)(wanted & 0xFFFFFFFFu));
    virtio_write32(dev->common, VIRTIO_COMMON_DRIVER_FEATURE_SELECT, 1);
    virtio_write32(dev->common, VIRTIO_COMMON_DRIVER_FEATURE,
                   (uint32_t)(wanted >> 32));

    dev->status |= VIRTIO_STATUS_FEATURES_OK;
    virtio_write8(dev->common, VIRTIO_COMMON_DEVICE_STATUS, dev->status);
    if ((virtio_read8(dev->common, VIRTIO_COMMON_DEVICE_STATUS) &
         VIRTIO_STATUS_FEATURES_OK) == 0) {
        dev->status |= VIRTIO_STATUS_FAILED;
        virtio_write8(dev->common, VIRTIO_COMMON_DEVICE_STATUS, dev->status);
        return -1;
    }

    dev->negotiated_features = wanted;
    return 0;
}

int virtio_begin(struct virtio_dev *dev)
{
    return virtio_begin_features(dev, 0);
}

int virtio_finish(struct virtio_dev *dev)
{
    if (dev == 0 || dev->common == 0) {
        return -1;
    }

    dev->status |= VIRTIO_STATUS_DRIVER_OK;
    virtio_write8(dev->common, VIRTIO_COMMON_DEVICE_STATUS, dev->status);

    return 0;
}

int virtio_queue_setup(struct virtio_dev *dev, uint16_t index,
                       struct virtqueue *vq)
{
    uint16_t device_size;
    uint16_t size;
    size_t desc_bytes;
    size_t avail_bytes;
    size_t used_bytes;
    void *desc_memory;
    void *avail_memory;
    void *used_memory;

    if (dev == 0 || dev->common == 0 || vq == 0) {
        return -1;
    }

    virtio_write16(dev->common, VIRTIO_COMMON_QUEUE_SELECT, index);
    device_size = virtio_read16(dev->common, VIRTIO_COMMON_QUEUE_SIZE);
    if (device_size == 0) {
        return -1;
    }

    size = device_size;
    if (size > VIRTQ_MAX_SIZE) {
        size = VIRTQ_MAX_SIZE;
    }
    if ((size & (uint16_t)(size - 1u)) != 0) {
        size = lower_power_of_two(size);
    }
    if (size == 0) {
        return -1;
    }

    desc_bytes = (size_t)size * sizeof(struct virtq_desc);
    avail_bytes = (size_t)(6u + 2u * size);
    used_bytes = (size_t)(6u + 8u * size);

    desc_memory = kmalloc_aligned(desc_bytes, VMM_PAGE_SIZE);
    avail_memory = kmalloc_aligned(avail_bytes, VMM_PAGE_SIZE);
    used_memory = kmalloc_aligned(used_bytes, VMM_PAGE_SIZE);
    if (desc_memory == 0 || avail_memory == 0 || used_memory == 0) {
        return -1;
    }

    memset(desc_memory, 0, desc_bytes);
    memset(avail_memory, 0, avail_bytes);
    memset(used_memory, 0, used_bytes);

    memset(vq, 0, sizeof(*vq));
    vq->index = index;
    vq->size = size;
    vq->desc = (struct virtq_desc *)desc_memory;
    vq->avail_base = (uint8_t *)avail_memory;
    vq->used_base = (uint8_t *)used_memory;
    vq->avail_flags = (volatile uint16_t *)(vq->avail_base + 0);
    vq->avail_idx = (volatile uint16_t *)(vq->avail_base + 2);
    vq->avail_ring = (volatile uint16_t *)(vq->avail_base + 4);
    vq->used_flags = (volatile uint16_t *)(vq->used_base + 0);
    vq->used_idx = (volatile uint16_t *)(vq->used_base + 2);
    vq->used_ring = (struct virtq_used_elem *)(vq->used_base + 4);

    for (uint16_t slot = 0; slot < size; ++slot) {
        vq->desc[slot].next = (uint16_t)(slot + 1u);
        vq->desc[slot].flags = 0;
    }
    vq->desc[size - 1u].next = 0;
    vq->free_head = 0;
    vq->num_free = size;
    vq->last_used = 0;
    vq->pending_len = 0;

    virtio_write16(dev->common, VIRTIO_COMMON_QUEUE_SIZE, size);
    virtio_write64(dev->common, VIRTIO_COMMON_QUEUE_DESC,
                   (uint64_t)(uintptr_t)desc_memory);
    virtio_write64(dev->common, VIRTIO_COMMON_QUEUE_DRIVER,
                   (uint64_t)(uintptr_t)avail_memory);
    virtio_write64(dev->common, VIRTIO_COMMON_QUEUE_DEVICE,
                   (uint64_t)(uintptr_t)used_memory);
    virtio_write16(dev->common, VIRTIO_COMMON_QUEUE_ENABLE, 1);

    vq->notify_off = virtio_read16(dev->common,
                                   VIRTIO_COMMON_QUEUE_NOTIFY_OFF);
    vq->notify = dev->notify_base +
                 (uint64_t)vq->notify_off * dev->notify_off_multiplier;

    return 0;
}

static uint16_t virtqueue_pop_free(struct virtqueue *vq)
{
    uint16_t index;

    if (vq->num_free == 0) {
        return 0xFFFFu;
    }

    index = vq->free_head;
    vq->free_head = vq->desc[index].next;
    vq->num_free--;

    return index;
}

static void virtqueue_release(struct virtqueue *vq, uint16_t head,
                              uint16_t count)
{
    uint16_t index = head;

    if (vq == 0 || head >= vq->size || count > vq->size) {
        return;
    }

    for (uint16_t item = 0; item < count; ++item) {
        uint16_t next;

        if (index >= vq->size || vq->num_free >= vq->size) {
            break;
        }
        next = vq->desc[index].next;
        vq->desc[index].next = vq->free_head;
        vq->free_head = index;
        vq->num_free++;
        index = next;
    }
}

int virtqueue_submit(struct virtqueue *vq, const struct virtq_buffer *buffers,
                     uint16_t count, uint16_t *head_out)
{
    uint16_t indices[VIRTQ_MAX_BUFFERS];
    uint16_t head;
    uint16_t avail_index;

    if (vq == 0 || buffers == 0 || head_out == 0 || count == 0 ||
        count > VIRTQ_MAX_BUFFERS || vq->num_free < count) {
        return -1;
    }

    for (uint16_t item = 0; item < count; ++item) {
        uint16_t index = virtqueue_pop_free(vq);

        if (index == 0xFFFFu) {
            if (item != 0) {
                virtqueue_release(vq, indices[0], item);
            }
            return -1;
        }
        indices[item] = index;
        vq->desc[index].addr = buffers[item].addr;
        vq->desc[index].len = buffers[item].len;
        vq->desc[index].flags = buffers[item].flags;
        vq->desc[index].next = 0;
    }

    for (uint16_t item = 0; item + 1u < count; ++item) {
        vq->desc[indices[item]].next = indices[item + 1u];
        vq->desc[indices[item]].flags |= VIRTQ_DESC_F_NEXT;
    }

    head = indices[0];
    vq->pending_len = count;

    memory_barrier();

    avail_index = *vq->avail_idx;
    vq->avail_ring[avail_index % vq->size] = head;
    memory_barrier();
    *vq->avail_idx = (uint16_t)(avail_index + 1u);
    memory_barrier();

    *vq->notify = vq->index;
    memory_barrier();

    *head_out = head;
    return 0;
}

int virtqueue_wait(struct virtqueue *vq, uint16_t head, uint16_t count,
                   uint32_t *len_out)
{
    if (vq == 0) {
        return -1;
    }

    for (uint64_t spin = 0; spin < VIRTIO_SPIN_LIMIT; ++spin) {
        if (*vq->used_idx != vq->last_used) {
            struct virtq_used_elem element;
            uint16_t slot;

            memory_barrier();
            slot = (uint16_t)(vq->last_used % vq->size);
            element = vq->used_ring[slot];
            vq->last_used++;

            if (element.id == head) {
                virtqueue_release(vq, head, count);
                if (len_out != 0) {
                    *len_out = element.len;
                }
                return 0;
            }
        }

        __asm__ volatile("pause");
    }

    return -1;
}

int virtqueue_poll(struct virtqueue *vq, uint16_t *head_out,
                   uint32_t *len_out)
{
    struct virtq_used_elem element;
    uint16_t slot;
    uint16_t index;
    uint16_t count = 0;

    if (vq == 0 || head_out == 0) {
        return -1;
    }

    if (*vq->used_idx == vq->last_used) {
        return 1;
    }

    memory_barrier();
    slot = (uint16_t)(vq->last_used % vq->size);
    element = vq->used_ring[slot];
    vq->last_used++;

    if (element.id >= vq->size) {
        return -1;
    }

    index = (uint16_t)element.id;
    while (count < vq->size) {
        count++;
        if ((vq->desc[index].flags & VIRTQ_DESC_F_NEXT) == 0) {
            break;
        }
        index = vq->desc[index].next;
        if (index >= vq->size) {
            return -1;
        }
    }

    virtqueue_release(vq, (uint16_t)element.id, count);
    *head_out = (uint16_t)element.id;
    if (len_out != 0) {
        *len_out = element.len;
    }

    return 0;
}

int virtio_send(struct virtqueue *vq, const struct virtq_buffer *buffers,
                uint16_t count, uint32_t *len_out)
{
    uint16_t head;

    if (virtqueue_submit(vq, buffers, count, &head) != 0) {
        return -1;
    }

    return virtqueue_wait(vq, head, count, len_out);
}
