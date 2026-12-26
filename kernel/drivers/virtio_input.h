#ifndef RBOS_DRIVERS_VIRTIO_INPUT_H
#define RBOS_DRIVERS_VIRTIO_INPUT_H

#include <stdint.h>

#define VIRTIO_INPUT_EV_SYN 0x00u
#define VIRTIO_INPUT_EV_KEY 0x01u
#define VIRTIO_INPUT_EV_REL 0x02u
#define VIRTIO_INPUT_EV_ABS 0x03u

struct virtio_input_event {
    uint16_t type;
    uint16_t code;
    uint32_t value;
} __attribute__((packed));

int virtio_input_probe(void);
int virtio_input_selftest(void);
int virtio_input_ready(void);
int virtio_input_poll_event(struct virtio_input_event *event);

#endif
