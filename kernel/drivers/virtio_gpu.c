#include "virtio_gpu.h"
#include "memutil.h"
#include "pci.h"
#include "pmm.h"
#include "serial.h"
#include "virtio.h"

#define VIRTIO_ID_GPU 16u

#define VIRTIO_GPU_CMD_GET_DISPLAY_INFO 0x0100u
#define VIRTIO_GPU_CMD_RESOURCE_CREATE_2D 0x0101u
#define VIRTIO_GPU_CMD_SET_SCANOUT 0x0103u
#define VIRTIO_GPU_CMD_RESOURCE_FLUSH 0x0104u
#define VIRTIO_GPU_CMD_TRANSFER_TO_HOST_2D 0x0105u
#define VIRTIO_GPU_CMD_RESOURCE_ATTACH_BACKING 0x0106u

#define VIRTIO_GPU_RESP_OK_NODATA 0x1100u
#define VIRTIO_GPU_RESP_OK_DISPLAY_INFO 0x1101u

#define VIRTIO_GPU_MAX_SCANOUTS 16u
#define VIRTIO_GPU_DEFAULT_WIDTH 640u
#define VIRTIO_GPU_DEFAULT_HEIGHT 480u
#define VIRTIO_GPU_MAX_PAGES 2048u

struct virtio_gpu_ctrl_hdr {
    uint32_t type;
    uint32_t flags;
    uint64_t fence_id;
    uint32_t ctx_id;
    uint8_t ring_idx;
    uint8_t padding[3];
} __attribute__((packed));

struct virtio_gpu_rect {
    uint32_t x;
    uint32_t y;
    uint32_t width;
    uint32_t height;
} __attribute__((packed));

struct virtio_gpu_display_one {
    struct virtio_gpu_rect rect;
    uint32_t enabled;
    uint32_t flags;
} __attribute__((packed));

struct virtio_gpu_resp_display_info {
    struct virtio_gpu_ctrl_hdr header;
    struct virtio_gpu_display_one pmodes[VIRTIO_GPU_MAX_SCANOUTS];
} __attribute__((packed));

struct virtio_gpu_get_display_info {
    struct virtio_gpu_ctrl_hdr header;
} __attribute__((packed));

struct virtio_gpu_resource_create_2d {
    struct virtio_gpu_ctrl_hdr header;
    uint32_t resource_id;
    uint32_t format;
    uint32_t width;
    uint32_t height;
} __attribute__((packed));

struct virtio_gpu_set_scanout {
    struct virtio_gpu_ctrl_hdr header;
    struct virtio_gpu_rect rect;
    uint32_t scanout_id;
    uint32_t resource_id;
} __attribute__((packed));

struct virtio_gpu_resource_flush {
    struct virtio_gpu_ctrl_hdr header;
    struct virtio_gpu_rect rect;
    uint32_t resource_id;
    uint32_t padding;
} __attribute__((packed));

struct virtio_gpu_transfer_to_host_2d {
    struct virtio_gpu_ctrl_hdr header;
    struct virtio_gpu_rect rect;
    uint64_t offset;
    uint32_t resource_id;
    uint32_t padding;
} __attribute__((packed));

struct virtio_gpu_mem_entry {
    uint64_t addr;
    uint32_t length;
    uint32_t padding;
} __attribute__((packed));

struct virtio_gpu_attach_backing {
    struct virtio_gpu_ctrl_hdr header;
    uint32_t resource_id;
    uint32_t nr_entries;
    struct virtio_gpu_mem_entry entries[1];
} __attribute__((packed));

struct virtio_gpu_state {
    struct virtio_dev device;
    struct virtqueue queue;
    struct virtio_gpu_framebuffer framebuffer;
    int ready;
};

static struct virtio_gpu_state gpu;

static void fill_header(struct virtio_gpu_ctrl_hdr *header, uint32_t type)
{
    memset(header, 0, sizeof(*header));
    header->type = type;
}

static uint32_t framebuffer_checksum(const uint8_t *data, uint64_t length)
{
    uint32_t hash = 2166136261u;

    for (uint64_t index = 0; index < length; ++index) {
        hash ^= data[index];
        hash *= 16777619u;
    }

    return hash;
}

static int gpu_command(const void *request, uint32_t request_length,
                       void *response, uint32_t response_length,
                       uint32_t expected_response)
{
    struct virtq_buffer buffers[2];
    struct virtio_gpu_ctrl_hdr *header = (struct virtio_gpu_ctrl_hdr *)response;

    memset(response, 0, response_length);

    buffers[0].addr = (uint64_t)(uintptr_t)request;
    buffers[0].len = request_length;
    buffers[0].flags = 0;

    buffers[1].addr = (uint64_t)(uintptr_t)response;
    buffers[1].len = response_length;
    buffers[1].flags = VIRTQ_DESC_F_WRITE;

    if (virtio_send(&gpu.queue, buffers, 2, 0) != 0) {
        return -1;
    }

    if (header->type != expected_response) {
        return -2;
    }

    return 0;
}

int virtio_gpu_ready(void)
{
    return gpu.ready;
}

uint32_t virtio_gpu_width(void)
{
    return gpu.framebuffer.width;
}

uint32_t virtio_gpu_height(void)
{
    return gpu.framebuffer.height;
}

const struct virtio_gpu_framebuffer *virtio_gpu_framebuffer(void)
{
    if (gpu.ready == 0 || gpu.framebuffer.pixels == 0) {
        return 0;
    }

    return &gpu.framebuffer;
}

static int gpu_flush_region(uint32_t x, uint32_t y, uint32_t width,
                            uint32_t height)
{
    struct virtio_gpu_transfer_to_host_2d transfer_request;
    struct virtio_gpu_resource_flush flush_request;
    struct virtio_gpu_ctrl_hdr response;

    if (gpu.ready == 0 || gpu.framebuffer.pixels == 0 || width == 0 ||
        height == 0) {
        return -1;
    }

    memset(&transfer_request, 0, sizeof(transfer_request));
    fill_header(&transfer_request.header,
                VIRTIO_GPU_CMD_TRANSFER_TO_HOST_2D);
    transfer_request.rect.x = x;
    transfer_request.rect.y = y;
    transfer_request.rect.width = width;
    transfer_request.rect.height = height;
    transfer_request.offset = (uint64_t)y * gpu.framebuffer.pitch +
                              (uint64_t)x * 4ULL;
    transfer_request.resource_id = VIRTIO_GPU_RESOURCE_ID;
    if (gpu_command(&transfer_request, sizeof(transfer_request), &response,
                    sizeof(response), VIRTIO_GPU_RESP_OK_NODATA) != 0) {
        return -1;
    }

    memset(&flush_request, 0, sizeof(flush_request));
    fill_header(&flush_request.header, VIRTIO_GPU_CMD_RESOURCE_FLUSH);
    flush_request.rect.x = x;
    flush_request.rect.y = y;
    flush_request.rect.width = width;
    flush_request.rect.height = height;
    flush_request.resource_id = VIRTIO_GPU_RESOURCE_ID;
    if (gpu_command(&flush_request, sizeof(flush_request), &response,
                    sizeof(response), VIRTIO_GPU_RESP_OK_NODATA) != 0) {
        return -1;
    }

    return 0;
}

int virtio_gpu_present(void)
{
    if (gpu.framebuffer.pixels == 0) {
        return -1;
    }

    return gpu_flush_region(0, 0, gpu.framebuffer.width,
                            gpu.framebuffer.height);
}

int virtio_gpu_present_rect(uint32_t x, uint32_t y, uint32_t width,
                            uint32_t height)
{
    uint32_t right;
    uint32_t bottom;

    if (gpu.framebuffer.pixels == 0 || width == 0 || height == 0) {
        return -1;
    }
    if (x >= gpu.framebuffer.width || y >= gpu.framebuffer.height) {
        return 0;
    }
    right = x + width;
    bottom = y + height;
    if (right < x || right > gpu.framebuffer.width) {
        right = gpu.framebuffer.width;
    }
    if (bottom < y || bottom > gpu.framebuffer.height) {
        bottom = gpu.framebuffer.height;
    }

    return gpu_flush_region(x, y, right - x, bottom - y);
}

int virtio_gpu_probe(void)
{
    struct pci_device pci;

    gpu.ready = 0;
    memset(&gpu.framebuffer, 0, sizeof(gpu.framebuffer));

    if (pci_find_virtio(VIRTIO_ID_GPU, &pci) != 0) {
        return 1;
    }

    if (virtio_pci_init(&gpu.device, &pci) != 0) {
        return -1;
    }
    if (virtio_begin(&gpu.device) != 0) {
        return -1;
    }
    if (virtio_queue_setup(&gpu.device, 0, &gpu.queue) != 0) {
        return -1;
    }
    if (virtio_finish(&gpu.device) != 0) {
        return -1;
    }

    gpu.ready = 1;
    return 0;
}

int virtio_gpu_selftest(void)
{
    struct virtio_gpu_get_display_info display_request;
    struct virtio_gpu_resp_display_info display_response;
    struct virtio_gpu_resource_create_2d create_request;
    struct virtio_gpu_attach_backing attach_request;
    struct virtio_gpu_set_scanout scanout_request;
    struct virtio_gpu_ctrl_hdr response;
    uint32_t width = 0;
    uint32_t height = 0;
    uint32_t checksum;
    uint64_t framebuffer_bytes;
    uint64_t framebuffer_pages;
    uint64_t framebuffer_phys = 0;
    uint8_t *framebuffer;
    int found_mode = 0;

    if (gpu.ready == 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL not_ready\n");
        return -1;
    }

    fill_header(&display_request.header, VIRTIO_GPU_CMD_GET_DISPLAY_INFO);
    if (gpu_command(&display_request, sizeof(display_request),
                    &display_response, sizeof(display_response),
                    VIRTIO_GPU_RESP_OK_DISPLAY_INFO) != 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL display_info\n");
        return -1;
    }

    for (uint32_t index = 0; index < VIRTIO_GPU_MAX_SCANOUTS; ++index) {
        const struct virtio_gpu_display_one *mode =
            &display_response.pmodes[index];

        if (mode->enabled != 0 && mode->rect.width != 0 &&
            mode->rect.height != 0) {
            width = mode->rect.width;
            height = mode->rect.height;
            found_mode = 1;
            break;
        }
    }

    if (found_mode == 0) {
        width = VIRTIO_GPU_DEFAULT_WIDTH;
        height = VIRTIO_GPU_DEFAULT_HEIGHT;
    }

    if (width > 1024u) {
        height = (height * 1024u) / width;
        width = 1024u;
    }
    if (height > 768u) {
        width = (width * 768u) / height;
        height = 768u;
    }
    if (width < 16u || height < 16u) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL dimensions\n");
        return -1;
    }

    framebuffer_bytes = (uint64_t)width * height * 4ULL;
    framebuffer_pages = (framebuffer_bytes + PMM_PAGE_SIZE - 1ULL) /
                        PMM_PAGE_SIZE;
    if (framebuffer_pages == 0 || framebuffer_pages > VIRTIO_GPU_MAX_PAGES) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL framebuffer_size\n");
        return -1;
    }
    if (pmm_alloc_contiguous((size_t)framebuffer_pages,
                             &framebuffer_phys) != 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL framebuffer_alloc\n");
        return -1;
    }

    framebuffer = (uint8_t *)(uintptr_t)framebuffer_phys;
    for (uint64_t index = 0; index < framebuffer_bytes; ++index) {
        framebuffer[index] = (uint8_t)((index * 13u + (index >> 8)) & 0xFFu);
    }
    checksum = framebuffer_checksum(framebuffer, framebuffer_bytes);

    fill_header(&create_request.header, VIRTIO_GPU_CMD_RESOURCE_CREATE_2D);
    create_request.resource_id = VIRTIO_GPU_RESOURCE_ID;
    create_request.format = VIRTIO_GPU_FORMAT_B8G8R8A8_UNORM;
    create_request.width = width;
    create_request.height = height;
    if (gpu_command(&create_request, sizeof(create_request), &response,
                    sizeof(response), VIRTIO_GPU_RESP_OK_NODATA) != 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL resource_create\n");
        return -1;
    }

    memset(&attach_request, 0, sizeof(attach_request));
    fill_header(&attach_request.header,
                VIRTIO_GPU_CMD_RESOURCE_ATTACH_BACKING);
    attach_request.resource_id = VIRTIO_GPU_RESOURCE_ID;
    attach_request.nr_entries = 1;
    attach_request.entries[0].addr = framebuffer_phys;
    attach_request.entries[0].length = (uint32_t)framebuffer_bytes;
    if (gpu_command(&attach_request, sizeof(attach_request), &response,
                    sizeof(response), VIRTIO_GPU_RESP_OK_NODATA) != 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL attach_backing\n");
        return -1;
    }

    memset(&scanout_request, 0, sizeof(scanout_request));
    fill_header(&scanout_request.header, VIRTIO_GPU_CMD_SET_SCANOUT);
    scanout_request.rect.x = 0;
    scanout_request.rect.y = 0;
    scanout_request.rect.width = width;
    scanout_request.rect.height = height;
    scanout_request.scanout_id = 0;
    scanout_request.resource_id = VIRTIO_GPU_RESOURCE_ID;
    if (gpu_command(&scanout_request, sizeof(scanout_request), &response,
                    sizeof(response), VIRTIO_GPU_RESP_OK_NODATA) != 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL set_scanout\n");
        return -1;
    }

    gpu.framebuffer.pixels = framebuffer;
    gpu.framebuffer.width = width;
    gpu.framebuffer.height = height;
    gpu.framebuffer.pitch = width * 4u;
    gpu.framebuffer.bytes = framebuffer_bytes;

    if (gpu_flush_region(0, 0, width, height) != 0) {
        serial_puts("RBOS_L4_VIRTIO_GPU_FAIL transfer\n");
        return -1;
    }

    serial_puts("RBOS_L4_VIRTIO_GPU_SCANOUT_OK\n");
    serial_puts("RBOS_L4_VIRTIO_GPU_OK WIDTH=");
    serial_write_hex(width);
    serial_puts(" HEIGHT=");
    serial_write_hex(height);
    serial_puts(" RESOURCE=");
    serial_write_hex(VIRTIO_GPU_RESOURCE_ID);
    serial_puts(" CHECKSUM=");
    serial_write_hex(checksum);
    serial_puts(" MODE=");
    serial_puts(found_mode ? "display" : "fallback");
    serial_puts("\n");

    return 0;
}
