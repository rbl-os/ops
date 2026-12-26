#ifndef RBOS_DRIVERS_PCI_H
#define RBOS_DRIVERS_PCI_H

#include <stdint.h>

#define PCI_VENDOR_VIRTIO 0x1AF4u
#define PCI_CONFIG_ADDRESS 0xCF8u
#define PCI_CONFIG_DATA 0xCFCu

#define PCI_BAR_MEMORY 0
#define PCI_BAR_IO 1

struct pci_bar {
    uint64_t base;
    uint64_t size;
    int is_io;
    int is_64bit;
};

struct pci_device {
    uint8_t bus;
    uint8_t slot;
    uint8_t function;
    uint16_t vendor_id;
    uint16_t device_id;
    uint8_t revision;
    uint8_t prog_if;
    uint8_t subclass;
    uint8_t class_code;
    uint8_t header_type;
    uint8_t irq_line;
    uint16_t subsystem_vendor;
    uint16_t subsystem_device;
};

uint32_t pci_read32(const struct pci_device *dev, uint8_t offset);
uint16_t pci_read16(const struct pci_device *dev, uint8_t offset);
uint8_t pci_read8(const struct pci_device *dev, uint8_t offset);
void pci_write32(const struct pci_device *dev, uint8_t offset, uint32_t value);
void pci_write16(const struct pci_device *dev, uint8_t offset, uint16_t value);

int pci_find_device(uint16_t vendor_id, uint16_t device_id,
                    struct pci_device *out);
int pci_find_class(uint8_t class_code, uint8_t subclass, uint8_t prog_if,
                   struct pci_device *out);
int pci_find_virtio(uint16_t virtio_id, struct pci_device *out);
int pci_find_virtio_nth(uint16_t virtio_id, int index,
                        struct pci_device *out);
int pci_enumerate(struct pci_device *devices, int capacity);
int pci_get_bar(const struct pci_device *dev, uint8_t index,
                struct pci_bar *bar);
int pci_enable_device(const struct pci_device *dev);

#endif
