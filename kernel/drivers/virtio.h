#ifndef RBOS_DRIVERS_VIRTIO_H
#define RBOS_DRIVERS_VIRTIO_H

#include <stdint.h>

#include "pci.h"

#define VIRTIO_STATUS_ACK 0x01u
#define VIRTIO_STATUS_DRIVER 0x02u
#define VIRTIO_STATUS_DRIVER_OK 0x04u
#define VIRTIO_STATUS_FEATURES_OK 0x08u
#define VIRTIO_STATUS_FAILED 0x80u

#define VIRTIO_F_VERSION_1 32u

#define VIRTQ_DESC_F_NEXT 0x1u
#define VIRTQ_DESC_F_WRITE 0x2u
#define VIRTQ_DESC_F_INDIRECT 0x4u

#define VIRTIO_PCI_CAP_VNDR 0x09u
#define VIRTIO_PCI_CAP_COMMON_CFG 1u
#define VIRTIO_PCI_CAP_NOTIFY_CFG 2u
#define VIRTIO_PCI_CAP_ISR_CFG 3u
#define VIRTIO_PCI_CAP_DEVICE_CFG 4u
#define VIRTIO_PCI_CAP_PCI_CFG 5u

struct virtq_desc {
    uint64_t addr;
    uint32_t len;
    uint16_t flags;
    uint16_t next;
};

struct virtq_used_elem {
    uint32_t id;
    uint32_t len;
};

struct virtqueue {
    uint16_t index;
    uint16_t size;
    struct virtq_desc *desc;
    uint8_t *avail_base;
    uint8_t *used_base;
    volatile uint16_t *avail_flags;
    volatile uint16_t *avail_idx;
    volatile uint16_t *avail_ring;
    volatile uint16_t *used_flags;
    volatile uint16_t *used_idx;
    struct virtq_used_elem *used_ring;
    volatile uint8_t *notify;
    uint16_t notify_off;
    uint16_t free_head;
    uint16_t num_free;
    uint16_t last_used;
    uint16_t pending_len;
};

struct virtq_buffer {
    uint64_t addr;
    uint32_t len;
    uint16_t flags;
};

struct virtio_dev {
    struct pci_device pci;
    volatile uint8_t *common;
    volatile uint8_t *notify_base;
    volatile uint8_t *isr;
    volatile uint8_t *device_cfg;
    uint32_t device_cfg_length;
    uint32_t notify_off_multiplier;
    uint16_t num_queues;
    uint8_t status;
    uint64_t negotiated_features;
};

int virtio_pci_init(struct virtio_dev *dev, const struct pci_device *pci);
int virtio_capability_selftest(void);
int virtio_begin(struct virtio_dev *dev);
int virtio_begin_features(struct virtio_dev *dev, uint64_t extra_features);
int virtio_finish(struct virtio_dev *dev);
int virtio_queue_setup(struct virtio_dev *dev, uint16_t index,
                       struct virtqueue *vq);
int virtqueue_submit(struct virtqueue *vq, const struct virtq_buffer *buffers,
                     uint16_t count, uint16_t *head_out);
int virtqueue_wait(struct virtqueue *vq, uint16_t head, uint16_t count,
                   uint32_t *len_out);
int virtqueue_poll(struct virtqueue *vq, uint16_t *head_out,
                   uint32_t *len_out);
int virtio_send(struct virtqueue *vq, const struct virtq_buffer *buffers,
                uint16_t count, uint32_t *len_out);

uint8_t virtio_read8(volatile uint8_t *base, uint32_t offset);
uint16_t virtio_read16(volatile uint8_t *base, uint32_t offset);
uint32_t virtio_read32(volatile uint8_t *base, uint32_t offset);
uint64_t virtio_read64(volatile uint8_t *base, uint32_t offset);
void virtio_write8(volatile uint8_t *base, uint32_t offset, uint8_t value);
void virtio_write16(volatile uint8_t *base, uint32_t offset, uint16_t value);
void virtio_write32(volatile uint8_t *base, uint32_t offset, uint32_t value);
void virtio_write64(volatile uint8_t *base, uint32_t offset, uint64_t value);

#endif
