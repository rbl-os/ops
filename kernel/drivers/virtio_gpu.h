#ifndef RBOS_DRIVERS_VIRTIO_GPU_H
#define RBOS_DRIVERS_VIRTIO_GPU_H

#include <stdint.h>

#define VIRTIO_GPU_FORMAT_B8G8R8A8_UNORM 1u
#define VIRTIO_GPU_RESOURCE_ID 0x52424431u

struct virtio_gpu_framebuffer {
    uint8_t *pixels;
    uint32_t width;
    uint32_t height;
    uint32_t pitch;
    uint64_t bytes;
};

int virtio_gpu_probe(void);
int virtio_gpu_selftest(void);
int virtio_gpu_ready(void);
uint32_t virtio_gpu_width(void);
uint32_t virtio_gpu_height(void);
const struct virtio_gpu_framebuffer *virtio_gpu_framebuffer(void);
int virtio_gpu_present(void);
int virtio_gpu_present_rect(uint32_t x, uint32_t y, uint32_t width,
                            uint32_t height);

#endif
