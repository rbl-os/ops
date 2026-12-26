#include "pci.h"
#include "io.h"

#define PCI_COMMAND 0x04u
#define PCI_STATUS 0x06u
#define PCI_CLASS_REVISION 0x08u
#define PCI_HEADER_TYPE 0x0Eu
#define PCI_BAR0 0x10u
#define PCI_SUBSYSTEM 0x2Eu
#define PCI_CAPABILITY 0x34u
#define PCI_INTERRUPT_LINE 0x3Cu

#define PCI_COMMAND_IO 0x0001u
#define PCI_COMMAND_MEMORY 0x0002u
#define PCI_COMMAND_BUS_MASTER 0x0004u
#define PCI_STATUS_CAP_LIST 0x0010u

static uint32_t pci_address(const struct pci_device *dev, uint8_t offset)
{
    return 0x80000000u |
           ((uint32_t)dev->bus << 16) |
           ((uint32_t)dev->slot << 11) |
           ((uint32_t)dev->function << 8) |
           ((uint32_t)offset & 0xFCu);
}

uint32_t pci_read32(const struct pci_device *dev, uint8_t offset)
{
    outl(PCI_CONFIG_ADDRESS, pci_address(dev, offset));
    return inl(PCI_CONFIG_DATA);
}

uint16_t pci_read16(const struct pci_device *dev, uint8_t offset)
{
    uint32_t value = pci_read32(dev, (uint8_t)(offset & 0xFCu));

    return (uint16_t)((value >> ((offset & 2u) * 8u)) & 0xFFFFu);
}

uint8_t pci_read8(const struct pci_device *dev, uint8_t offset)
{
    uint32_t value = pci_read32(dev, (uint8_t)(offset & 0xFCu));

    return (uint8_t)((value >> ((offset & 3u) * 8u)) & 0xFFu);
}

void pci_write32(const struct pci_device *dev, uint8_t offset, uint32_t value)
{
    outl(PCI_CONFIG_ADDRESS, pci_address(dev, offset));
    outl(PCI_CONFIG_DATA, value);
}

void pci_write16(const struct pci_device *dev, uint8_t offset, uint16_t value)
{
    uint32_t shift = (offset & 2u) * 8u;
    uint32_t old = pci_read32(dev, (uint8_t)(offset & 0xFCu));
    uint32_t mask = 0xFFFFu << shift;

    pci_write32(dev, (uint8_t)(offset & 0xFCu),
                (old & ~mask) | ((uint32_t)value << shift));
}

static void pci_fill_device(struct pci_device *dev, uint8_t bus, uint8_t slot,
                            uint8_t function)
{
    uint32_t class_revision;

    dev->bus = bus;
    dev->slot = slot;
    dev->function = function;
    dev->vendor_id = pci_read16(dev, 0x00);
    dev->device_id = pci_read16(dev, 0x02);
    class_revision = pci_read32(dev, PCI_CLASS_REVISION);
    dev->revision = (uint8_t)(class_revision & 0xFFu);
    dev->prog_if = (uint8_t)((class_revision >> 8) & 0xFFu);
    dev->subclass = (uint8_t)((class_revision >> 16) & 0xFFu);
    dev->class_code = (uint8_t)((class_revision >> 24) & 0xFFu);
    dev->header_type = pci_read8(dev, PCI_HEADER_TYPE);
    dev->irq_line = pci_read8(dev, PCI_INTERRUPT_LINE);
    dev->subsystem_vendor = pci_read16(dev, PCI_SUBSYSTEM);
    dev->subsystem_device = pci_read16(dev, (uint8_t)(PCI_SUBSYSTEM + 2u));
}

int pci_find_device(uint16_t vendor_id, uint16_t device_id,
                    struct pci_device *out)
{
    if (out == 0) {
        return -1;
    }

    for (uint32_t bus = 0; bus < 256; ++bus) {
        for (uint32_t slot = 0; slot < 32; ++slot) {
            struct pci_device probe;
            uint8_t functions = 1;

            probe.bus = (uint8_t)bus;
            probe.slot = (uint8_t)slot;
            probe.function = 0;
            if (pci_read16(&probe, 0x00) == 0xFFFFu) {
                continue;
            }

            pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot, 0);
            if ((probe.header_type & 0x80u) != 0) {
                functions = 8;
            }

            for (uint8_t function = 0; function < functions; ++function) {
                if (function != 0) {
                    pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot,
                                    function);
                }
                if (probe.vendor_id == 0xFFFFu) {
                    continue;
                }
                if ((vendor_id == 0 || probe.vendor_id == vendor_id) &&
                    (device_id == 0 || probe.device_id == device_id)) {
                    *out = probe;
                    return 0;
                }
            }
        }
    }

    return -1;
}

int pci_find_class(uint8_t class_code, uint8_t subclass, uint8_t prog_if,
                   struct pci_device *out)
{
    if (out == 0) {
        return -1;
    }

    for (uint32_t bus = 0; bus < 256; ++bus) {
        for (uint32_t slot = 0; slot < 32; ++slot) {
            struct pci_device probe;
            uint8_t functions = 1;

            probe.bus = (uint8_t)bus;
            probe.slot = (uint8_t)slot;
            probe.function = 0;
            if (pci_read16(&probe, 0x00) == 0xFFFFu) {
                continue;
            }

            pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot, 0);
            if ((probe.header_type & 0x80u) != 0) {
                functions = 8;
            }

            for (uint8_t function = 0; function < functions; ++function) {
                if (function != 0) {
                    pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot,
                                    function);
                }
                if (probe.vendor_id == 0xFFFFu) {
                    continue;
                }
                if (probe.class_code == class_code &&
                    probe.subclass == subclass &&
                    (prog_if == 0xFFu || probe.prog_if == prog_if)) {
                    *out = probe;
                    return 0;
                }
            }
        }
    }

    return -1;
}

static int pci_collect_virtio(uint16_t virtio_id, struct pci_device *devices,
                             int capacity)
{
    int count = 0;

    for (uint32_t bus = 0; bus < 256 && count < capacity; ++bus) {
        for (uint32_t slot = 0; slot < 32 && count < capacity; ++slot) {
            struct pci_device probe;
            uint8_t functions = 1;

            probe.bus = (uint8_t)bus;
            probe.slot = (uint8_t)slot;
            probe.function = 0;
            if (pci_read16(&probe, 0x00) == 0xFFFFu) {
                continue;
            }

            pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot, 0);
            if ((probe.header_type & 0x80u) != 0) {
                functions = 8;
            }

            for (uint8_t function = 0; function < functions; ++function) {
                uint16_t modern = (uint16_t)(0x1040u + virtio_id);
                uint16_t legacy = (uint16_t)(0x1000u + virtio_id - 1u);

                if (function != 0) {
                    pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot,
                                    function);
                }
                if (probe.vendor_id != PCI_VENDOR_VIRTIO) {
                    continue;
                }
                if (probe.device_id != modern && probe.device_id != legacy) {
                    continue;
                }
                devices[count++] = probe;
            }
        }
    }

    return count;
}

int pci_find_virtio_nth(uint16_t virtio_id, int index,
                        struct pci_device *out)
{
    struct pci_device devices[32];
    int count;

    if (out == 0 || index < 0) {
        return -1;
    }

    count = pci_collect_virtio(virtio_id, devices, 32);
    if (index >= count) {
        return -1;
    }

    *out = devices[index];
    return 0;
}

int pci_enumerate(struct pci_device *devices, int capacity)
{
    int count = 0;

    if (devices == 0 || capacity <= 0) {
        return 0;
    }

    for (uint32_t bus = 0; bus < 256 && count < capacity; ++bus) {
        for (uint32_t slot = 0; slot < 32 && count < capacity; ++slot) {
            struct pci_device probe;
            uint8_t functions = 1;

            probe.bus = (uint8_t)bus;
            probe.slot = (uint8_t)slot;
            probe.function = 0;
            if (pci_read16(&probe, 0x00) == 0xFFFFu) {
                continue;
            }

            pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot, 0);
            if ((probe.header_type & 0x80u) != 0) {
                functions = 8;
            }

            for (uint8_t function = 0; function < functions; ++function) {
                if (function != 0) {
                    pci_fill_device(&probe, (uint8_t)bus, (uint8_t)slot,
                                    function);
                }
                if (probe.vendor_id == 0xFFFFu) {
                    continue;
                }
                devices[count++] = probe;
                if (count >= capacity) {
                    break;
                }
            }
        }
    }

    return count;
}

int pci_find_virtio(uint16_t virtio_id, struct pci_device *out)
{
    struct pci_device devices[32];
    int count;

    if (out == 0) {
        return -1;
    }

    count = pci_collect_virtio(virtio_id, devices, 32);
    if (count == 0) {
        return -1;
    }

    for (int index = 0; index < count; ++index) {
        uint16_t modern = (uint16_t)(0x1040u + virtio_id);

        if (devices[index].device_id == modern) {
            *out = devices[index];
            return 0;
        }
    }

    *out = devices[0];
    return 0;
}

int pci_enable_device(const struct pci_device *dev)
{
    uint16_t command = pci_read16(dev, PCI_COMMAND);

    command |= PCI_COMMAND_IO | PCI_COMMAND_MEMORY | PCI_COMMAND_BUS_MASTER;
    pci_write16(dev, PCI_COMMAND, command);

    return (pci_read16(dev, PCI_COMMAND) & PCI_COMMAND_MEMORY) != 0 ? 0 : -1;
}

int pci_get_bar(const struct pci_device *dev, uint8_t index,
                struct pci_bar *bar)
{
    uint8_t offset;
    uint32_t original;
    uint32_t original_high = 0;
    uint32_t mask;
    uint32_t mask_high = 0;
    uint16_t command;
    int is_64bit;

    if (dev == 0 || bar == 0 || index > 5) {
        return -1;
    }

    offset = (uint8_t)(PCI_BAR0 + index * 4u);
    original = pci_read32(dev, offset);
    if (original == 0) {
        bar->base = 0;
        bar->size = 0;
        bar->is_io = 0;
        bar->is_64bit = 0;
        return 0;
    }

    is_64bit = ((original & 0x6u) == 0x4u);
    if (is_64bit) {
        if (index >= 5) {
            return -1;
        }
        original_high = pci_read32(dev, (uint8_t)(offset + 4u));
    }

    command = pci_read16(dev, PCI_COMMAND);
    pci_write16(dev, PCI_COMMAND,
                (uint16_t)(command & ~(PCI_COMMAND_IO | PCI_COMMAND_MEMORY)));

    pci_write32(dev, offset, 0xFFFFFFFFu);
    mask = pci_read32(dev, offset);
    if (is_64bit) {
        pci_write32(dev, (uint8_t)(offset + 4u), 0xFFFFFFFFu);
        mask_high = pci_read32(dev, (uint8_t)(offset + 4u));
        pci_write32(dev, (uint8_t)(offset + 4u), original_high);
    }
    pci_write32(dev, offset, original);
    pci_write16(dev, PCI_COMMAND, command);

    bar->is_io = (original & 0x1u) != 0;
    bar->is_64bit = is_64bit;

    if (bar->is_io) {
        uint32_t io_mask = mask & ~0x3u;
        uint32_t io_size = (~io_mask) + 1u;

        bar->base = original & ~0x3u;
        bar->size = io_size;
    } else if (is_64bit) {
        uint64_t full_mask = ((uint64_t)mask_high << 32) | (mask & ~0xFu);
        uint64_t full_base = ((uint64_t)original_high << 32) |
                             (original & ~0xFu);

        bar->size = (~full_mask) + 1ULL;
        bar->base = full_base;
    } else {
        uint32_t mem_mask = mask & ~0xFu;
        uint32_t mem_size = (~mem_mask) + 1u;

        bar->base = original & ~0xFu;
        bar->size = mem_size;
    }

    if (bar->size == 0) {
        bar->size = 0x1000u;
    }

    return 0;
}
