#ifndef RBOS_DRIVERS_VIRTIO_BLK_H
#define RBOS_DRIVERS_VIRTIO_BLK_H

#include <stdint.h>

#define VIRTIO_BLK_SECTOR_SIZE 512u
#define VIRTIO_BLK_T_IN 0u
#define VIRTIO_BLK_T_OUT 1u
#define VIRTIO_BLK_T_FLUSH 4u

int virtio_blk_probe(void);
int virtio_blk_read(uint64_t sector, void *buffer, uint32_t sector_count);
int virtio_blk_write(uint64_t sector, const void *buffer,
                     uint32_t sector_count);
int virtio_blk_selftest(void);
uint64_t virtio_blk_capacity(void);
int virtio_blk_ready(void);

#endif
