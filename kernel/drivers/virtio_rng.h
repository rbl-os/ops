#ifndef RBOS_DRIVERS_VIRTIO_RNG_H
#define RBOS_DRIVERS_VIRTIO_RNG_H

#include <stdint.h>

#define VIRTIO_RNG_SEED_BYTES 128u

int virtio_rng_probe(void);
int virtio_rng_ready(void);
int virtio_rng_read(void *buffer, uint32_t length);
int virtio_rng_selftest(void);
uint32_t virtio_rng_max_bytes(void);
uint64_t virtio_rng_bytes(void);

#endif
