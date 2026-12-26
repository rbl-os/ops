#ifndef RBOS_DRIVERS_VIRTIO_NET_H
#define RBOS_DRIVERS_VIRTIO_NET_H

#include <stdint.h>

#define VIRTIO_NET_HEADER_SIZE 12u
#define VIRTIO_NET_MAX_FRAME 1514u
#define VIRTIO_NET_RX_SLOTS 8u

int virtio_net_probe(void);
int virtio_net_selftest(void);
int virtio_net_ready(void);
void virtio_net_mac(uint8_t out[6]);
int virtio_net_send(const void *frame, uint32_t length);
int virtio_net_receive(void *buffer, uint32_t capacity, uint32_t *length_out);

#endif
