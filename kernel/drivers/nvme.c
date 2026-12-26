#include "nvme.h"
#include "block.h"
#include "memutil.h"
#include "pci.h"
#include "pmm.h"
#include "serial.h"
#include "vmm.h"

#define NVME_PCI_CLASS 0x01u
#define NVME_PCI_SUBCLASS 0x08u
#define NVME_PCI_PROG_IF 0x02u

#define NVME_REG_CAP 0x00u
#define NVME_REG_VS 0x08u
#define NVME_REG_CC 0x14u
#define NVME_REG_CSTS 0x1Cu
#define NVME_REG_AQA 0x24u
#define NVME_REG_ASQ 0x28u
#define NVME_REG_ACQ 0x30u
#define NVME_REG_DOORBELL_BASE 0x1000u

#define NVME_CAP_MQES_MASK 0xFFFFULL
#define NVME_CAP_DSTRD_SHIFT 32u
#define NVME_CAP_DSTRD_MASK 0xFULL
#define NVME_CAP_MPSMIN_SHIFT 48u
#define NVME_CAP_MPSMIN_MASK 0xFULL
#define NVME_CAP_MPSMAX_SHIFT 52u
#define NVME_CAP_MPSMAX_MASK 0xFULL

#define NVME_CC_ENABLE 0x00000001u
#define NVME_CC_MPS_SHIFT 7u
#define NVME_CC_IOSQES_SHIFT 16u
#define NVME_CC_IOCQES_SHIFT 20u
#define NVME_CSTS_READY 0x00000001u

#define NVME_MIN_PAGE_SHIFT 12u
#define NVME_MAX_PAGE_SHIFT 27u
#define NVME_PRP_TEST_VA 0x000000A000000000ULL
#define NVME_PRP_TEST_PAGES 3u
#define NVME_PRP_TEST_POOL 8u
#define NVME_PRP_TEST_BYTES ((uint32_t)NVME_PRP_TEST_PAGES * 4096u)

#define NVME_ADMIN_QUEUE_SIZE 32u
#define NVME_IO_QUEUE_SIZE 16u
#define NVME_MAX_IO_QUEUES 4u
#define NVME_QUEUE_DEPTH 4u
#define NVME_IO_QUEUE_ID 1u
#define NVME_MAX_PRP_PAGES 512u
#define NVME_MAX_NLB_BLOCKS 0x10000u

#define NVME_OP_ADMIN_DELETE_SQ 0x00u
#define NVME_OP_ADMIN_CREATE_SQ 0x01u
#define NVME_OP_ADMIN_DELETE_CQ 0x04u
#define NVME_OP_ADMIN_CREATE_CQ 0x05u
#define NVME_OP_ADMIN_IDENTIFY 0x06u
#define NVME_OP_IO_FLUSH 0x00u
#define NVME_OP_IO_WRITE 0x01u
#define NVME_OP_IO_READ 0x02u

#define NVME_IDENTIFY_NAMESPACE 0x00u
#define NVME_IDENTIFY_CONTROLLER 0x01u
#define NVME_IDENTIFY_NSID_LIST 0x02u

#define NVME_IDENTIFY_MDTS_OFFSET 77u
#define NVME_IDENTIFY_NN_OFFSET 516u

#define NVME_MMIO_WINDOW_BASE 0x0000008200000000ULL
#define NVME_MMIO_WINDOW_STRIDE 0x0000000000020000ULL
#define NVME_MMIO_MAX_PAGES 64u
#define NVME_SPIN_LIMIT 100000000ULL

struct nvme_command {
    uint32_t cdw0;
    uint32_t nsid;
    uint64_t reserved;
    uint64_t metadata;
    uint64_t prp1;
    uint64_t prp2;
    uint32_t cdw10;
    uint32_t cdw11;
    uint32_t cdw12;
    uint32_t cdw13;
    uint32_t cdw14;
    uint32_t cdw15;
} __attribute__((packed));

struct nvme_completion {
    uint32_t result;
    uint32_t reserved;
    uint16_t sq_head;
    uint16_t sq_id;
    uint16_t cid;
    uint16_t status;
} __attribute__((packed));

struct nvme_queue {
    struct nvme_command *sq;
    struct nvme_completion *cq;
    uint64_t sq_phys;
    uint64_t cq_phys;
    uint16_t size;
    uint16_t sq_tail;
    uint16_t cq_head;
    uint16_t outstanding;
    uint16_t phase;
    volatile uint32_t *sq_doorbell;
    volatile uint32_t *cq_doorbell;
};

struct nvme_state {
    struct pci_device pci;
    volatile uint8_t *regs;
    struct nvme_queue admin;
    struct nvme_queue io[NVME_MAX_IO_QUEUES];
    uint32_t io_queue_count;
    uint32_t io_next;
    uint32_t nsid;
    uint32_t namespace_count;
    uint32_t max_transfer;
    uint32_t max_transfer_blocks;
    uint64_t cap;
    uint64_t capacity;
    uint32_t doorbell_stride;
    uint32_t sector_size;
    uint32_t page_size;
    uint16_t cid;
    uint16_t last_status;
    uint16_t last_cid;
    uint64_t frames_baseline;
    uint64_t mmio_virt_base;
    uint32_t mmio_pages;
    uint32_t submit_count;
    int frames_baseline_valid;
    int mmio_mapped;
    int ready;
    int usable;
    int io_quarantined;
    int fault_mode;
    int fault_delete_armed;
};

#define NVME_FAULT_NONE 0
#define NVME_FAULT_DEPTH 1
#define NVME_FAULT_ABORT 2
#define NVME_FAULT_PROBE 3
#define NVME_STATUS_SC_MASK 0xFFu
#define NVME_STATUS_SC_INVALID_QID 0x02u

static struct nvme_state nvme;

#define NVME_BLOCK_TEST_BYTES (8u * 1024u)
static uint8_t nvme_block_test_buffer[16384] __attribute__((aligned(4096)));

static uint64_t next_nvme_window = NVME_MMIO_WINDOW_BASE;

static void nvme_barrier(void)
{
    __asm__ volatile("mfence" : : : "memory");
}

static uint32_t nvme_read32(uint32_t offset)
{
    return *(volatile uint32_t *)(nvme.regs + offset);
}

static uint64_t nvme_read64(uint32_t offset)
{
    uint64_t low = nvme_read32(offset);
    uint64_t high = nvme_read32(offset + 4u);

    return low | (high << 32);
}

static void nvme_write32(uint32_t offset, uint32_t value)
{
    *(volatile uint32_t *)(nvme.regs + offset) = value;
}

static void nvme_write64(uint32_t offset, uint64_t value)
{
    nvme_write32(offset, (uint32_t)(value & 0xFFFFFFFFu));
    nvme_write32(offset + 4u, (uint32_t)(value >> 32));
}

static int nvme_map_registers(uint64_t physical, uint32_t length,
                              volatile uint8_t **out)
{
    uint64_t page;
    uint64_t window;
    uint32_t page_offset;
    uint64_t span;
    uint64_t pages;

    if (out == 0 || physical == 0 || length == 0) {
        return -1;
    }

    page = physical & ~(VMM_PAGE_SIZE - 1ULL);
    page_offset = (uint32_t)(physical & (VMM_PAGE_SIZE - 1ULL));
    span = (uint64_t)page_offset + length;
    pages = (span + VMM_PAGE_SIZE - 1ULL) / VMM_PAGE_SIZE;
    if (pages == 0 || pages > NVME_MMIO_MAX_PAGES) {
        return -1;
    }

    window = next_nvme_window;
    for (uint64_t index = 0; index < pages; ++index) {
        if (vmm_map_page(window + index * VMM_PAGE_SIZE,
                         page + index * VMM_PAGE_SIZE,
                         VMM_FLAG_WRITABLE | VMM_FLAG_PCD | VMM_FLAG_PWT) != 0) {
            for (uint64_t mapped = 0; mapped < index; ++mapped) {
                (void)vmm_unmap_page(window + mapped * VMM_PAGE_SIZE);
            }
            return -1;
        }
    }

    *out = (volatile uint8_t *)(uintptr_t)(window + page_offset);
    nvme.mmio_virt_base = window;
    nvme.mmio_pages = (uint32_t)pages;
    nvme.mmio_mapped = 1;
    next_nvme_window = window + NVME_MMIO_WINDOW_STRIDE;
    return 0;
}

static uint32_t nvme_make_cid(void)
{
    nvme.cid++;
    if (nvme.cid == 0) {
        nvme.cid = 1;
    }

    return nvme.cid;
}

static int nvme_wait_ready(uint32_t expected)
{
    for (uint64_t spin = 0; spin < NVME_SPIN_LIMIT; ++spin) {
        uint32_t status = nvme_read32(NVME_REG_CSTS) & NVME_CSTS_READY;

        if (status == expected) {
            return 0;
        }
        __asm__ volatile("pause");
    }

    return -1;
}

static uint64_t nvme_alloc_aligned_bytes(uint32_t bytes, uint32_t alignment)
{
    size_t pages;
    size_t align_pages;
    size_t total;
    uint64_t phys = 0;
    uint64_t aligned;
    uint64_t end;

    if (bytes == 0) {
        bytes = 1;
    }
    if (alignment < PMM_PAGE_SIZE) {
        alignment = (uint32_t)PMM_PAGE_SIZE;
    }
    if (alignment == 0 || (alignment & (alignment - 1u)) != 0) {
        return 0;
    }
    if ((alignment % PMM_PAGE_SIZE) != 0) {
        return 0;
    }

    pages = (bytes + PMM_PAGE_SIZE - 1u) / PMM_PAGE_SIZE;
    align_pages = alignment / PMM_PAGE_SIZE;
    total = pages + align_pages - 1u;
    if (total < pages) {
        return 0;
    }
    if (pmm_alloc_contiguous(total, &phys) != 0) {
        return 0;
    }

    aligned = (phys + (uint64_t)alignment - 1ULL) &
              ~((uint64_t)alignment - 1ULL);
    end = aligned + (uint64_t)pages * PMM_PAGE_SIZE;

    for (uint64_t frame = phys; frame < aligned; frame += PMM_PAGE_SIZE) {
        (void)pmm_free_frame(frame);
    }
    for (uint64_t frame = end;
         frame < phys + (uint64_t)total * PMM_PAGE_SIZE;
         frame += PMM_PAGE_SIZE) {
        (void)pmm_free_frame(frame);
    }

    memset((void *)(uintptr_t)aligned, 0, pages * PMM_PAGE_SIZE);
    return aligned;
}

static uint64_t nvme_alloc_page(void)
{
    return nvme_alloc_aligned_bytes(nvme.page_size, nvme.page_size);
}

static void nvme_free_bytes(uint64_t phys, uint32_t bytes)
{
    size_t pages = (bytes + PMM_PAGE_SIZE - 1u) / PMM_PAGE_SIZE;

    if (phys == 0) {
        return;
    }
    if (pages == 0) {
        pages = 1;
    }

    for (size_t index = 0; index < pages; ++index) {
        (void)pmm_free_frame(phys + (uint64_t)index * PMM_PAGE_SIZE);
    }
}

static uint32_t nvme_read_le32(const uint8_t *data)
{
    return (uint32_t)data[0] | ((uint32_t)data[1] << 8) |
           ((uint32_t)data[2] << 16) | ((uint32_t)data[3] << 24);
}

static void nvme_configure_doorbells(struct nvme_queue *queue, uint16_t qid)
{
    uint64_t stride = 4ULL << nvme.doorbell_stride;
    uint64_t base = (uint64_t)(uintptr_t)nvme.regs +
                    NVME_REG_DOORBELL_BASE;

    queue->sq_doorbell = (volatile uint32_t *)(uintptr_t)(
        base + (uint64_t)(2u * qid) * stride);
    queue->cq_doorbell = (volatile uint32_t *)(uintptr_t)(
        base + (uint64_t)(2u * qid + 1u) * stride);
}

static int nvme_queue_init(struct nvme_queue *queue, uint16_t qid,
                           uint16_t size)
{
    uint64_t sq_phys;
    uint64_t cq_phys;

    if (size < 2u || size > NVME_ADMIN_QUEUE_SIZE) {
        return -1;
    }

    sq_phys = nvme_alloc_page();
    if (sq_phys == 0) {
        return -1;
    }
    cq_phys = nvme_alloc_page();
    if (cq_phys == 0) {
        nvme_free_bytes(sq_phys, nvme.page_size);
        return -1;
    }

    queue->sq = (struct nvme_command *)(uintptr_t)sq_phys;
    queue->cq = (struct nvme_completion *)(uintptr_t)cq_phys;
    queue->sq_phys = sq_phys;
    queue->cq_phys = cq_phys;
    queue->size = size;
    queue->sq_tail = 0;
    queue->cq_head = 0;
    queue->outstanding = 0;
    queue->phase = 1;
    queue->sq_doorbell = 0;
    queue->cq_doorbell = 0;

    nvme_configure_doorbells(queue, qid);
    return 0;
}

static int nvme_poll_completion(struct nvme_queue *queue,
                                struct nvme_completion *out)
{
    struct nvme_completion *entry = &queue->cq[queue->cq_head];
    uint16_t status = entry->status;

    if ((status & 0x1u) != queue->phase) {
        return 1;
    }

    if (out != 0) {
        *out = *entry;
    }

    nvme.last_status = status;
    nvme.last_cid = entry->cid;
    if (queue->outstanding > 0) {
        queue->outstanding--;
    }

    queue->cq_head = (uint16_t)((queue->cq_head + 1u) % queue->size);
    *queue->cq_doorbell = queue->cq_head;
    if (queue->cq_head == 0) {
        queue->phase ^= 1u;
    }
    nvme_barrier();

    return 0;
}

static int nvme_wait_cid(struct nvme_queue *queue, uint16_t cid,
                         uint32_t *result)
{
    for (uint64_t spin = 0; spin < NVME_SPIN_LIMIT; ++spin) {
        struct nvme_completion completion;
        int status = nvme_poll_completion(queue, &completion);

        if (status < 0) {
            return -1;
        }
        if (status == 0) {
            if (completion.cid != cid) {
                nvme.usable = 0;
                nvme.io_quarantined = 1;
                return -1;
            }
            if ((completion.status >> 1) != 0) {
                return -2;
            }
            if (result != 0) {
                *result = completion.result;
            }
            return 0;
        }

        __asm__ volatile("pause");
    }

    nvme.usable = 0;
    nvme.io_quarantined = 1;
    return -3;
}

static int nvme_submit(struct nvme_queue *queue,
                       struct nvme_command *command, uint16_t *out_cid)
{
    uint16_t cid;
    uint16_t slot;

    if (queue == 0 || command == 0 || out_cid == 0 ||
        queue->size == 0 || queue->outstanding >= queue->size ||
        nvme.io_quarantined != 0) {
        return -1;
    }

    nvme.submit_count++;
    cid = (uint16_t)nvme_make_cid();
    slot = queue->sq_tail;

    command->cdw0 = ((uint32_t)cid << 16) | (command->cdw0 & 0xFFu);
    queue->sq[slot] = *command;
    nvme_barrier();
    queue->sq_tail = (uint16_t)((queue->sq_tail + 1u) % queue->size);
    queue->outstanding++;
    *queue->sq_doorbell = queue->sq_tail;
    nvme_barrier();
    *out_cid = cid;

    return 0;
}

static int nvme_admin_command(struct nvme_command *command, uint32_t *result)
{
    uint16_t cid;

    if (nvme_submit(&nvme.admin, command, &cid) != 0) {
        return -1;
    }

    return nvme_wait_cid(&nvme.admin, cid, result);
}

static int nvme_translate(uint64_t virt, uint64_t *phys)
{
    if (phys == 0 || vmm_translate(virt, phys) == 0) {
        return -1;
    }

    return 0;
}

static int nvme_translate_page(uint64_t virt, uint64_t *phys)
{
    uint64_t page_mask = (uint64_t)nvme.page_size - 1ULL;
    uint64_t translated = 0;

    if ((virt & page_mask) != 0) {
        return -1;
    }
    if (nvme_translate(virt, &translated) != 0) {
        return -1;
    }
    if ((translated & page_mask) != 0) {
        return -1;
    }
    for (uint64_t offset = PMM_PAGE_SIZE; offset < nvme.page_size;
         offset += PMM_PAGE_SIZE) {
        uint64_t sub = 0;

        if (nvme_translate(virt + offset, &sub) != 0 ||
            sub != translated + offset) {
            return -1;
        }
    }

    *phys = translated;
    return 0;
}

static int nvme_build_prps(uint64_t virt, uint32_t bytes,
                           struct nvme_command *command, uint64_t *list_phys)
{
    uint32_t page_size = nvme.page_size;
    uint64_t page_mask = (uint64_t)page_size - 1ULL;
    uint64_t page_offset = virt & page_mask;
    uint64_t page_base = virt & ~page_mask;
    uint64_t span = page_offset + (uint64_t)bytes;
    uint64_t pages = (span + page_mask) / (uint64_t)page_size;
    uint64_t list;
    uint64_t *entries;

    if (list_phys == 0 || command == 0 || bytes == 0 || page_size == 0) {
        return -1;
    }

    *list_phys = 0;
    command->prp1 = 0;
    command->prp2 = 0;

    if (pages == 0) {
        return -1;
    }
    if (pages == 1) {
        uint64_t phys = 0;

        if (nvme_translate(virt, &phys) != 0) {
            return -1;
        }
        command->prp1 = phys;
        return 0;
    }
    if (page_offset != 0) {
        return -1;
    }
    if (pages - 1u > page_size / (uint32_t)sizeof(uint64_t)) {
        return -1;
    }

    {
        uint64_t first = 0;

        if (nvme_translate_page(page_base, &first) != 0) {
            return -1;
        }
        command->prp1 = first;
    }

    if (pages == 2) {
        uint64_t second = 0;

        if (nvme_translate_page(page_base + page_size, &second) != 0) {
            return -1;
        }
        command->prp2 = second;
        return 0;
    }

    list = nvme_alloc_page();
    if (list == 0) {
        return -1;
    }

    entries = (uint64_t *)(uintptr_t)list;
    for (uint64_t index = 1; index < pages; ++index) {
        uint64_t phys = 0;

        if (nvme_translate_page(page_base + index * page_size, &phys) != 0) {
            nvme_free_bytes(list, nvme.page_size);
            return -1;
        }
        entries[index - 1u] = phys;
    }
    command->prp2 = list;
    *list_phys = list;

    return 0;
}

static uint32_t nvme_clamp_transfer_blocks(uint64_t blocks)
{
    if (blocks > NVME_MAX_NLB_BLOCKS) {
        return NVME_MAX_NLB_BLOCKS;
    }

    return (uint32_t)blocks;
}

static int nvme_nlb_count_valid(uint64_t block_count)
{
    return block_count != 0 && block_count <= NVME_MAX_NLB_BLOCKS;
}

static int nvme_io_prepare(struct nvme_command *command, uint32_t opcode,
                           uint64_t lba, const void *buffer,
                           uint32_t block_count, uint64_t *list_phys)
{
    uint64_t bytes;

    if (command == 0 || list_phys == 0 || buffer == 0 ||
        nvme_nlb_count_valid(block_count) == 0 ||
        nvme.ready == 0 || nvme.nsid == 0 ||
        lba >= nvme.capacity ||
        (uint64_t)block_count > nvme.capacity - lba) {
        return -1;
    }

    bytes = (uint64_t)block_count * nvme.sector_size;
    if (bytes == 0 || bytes > 0xFFFFFFFFULL) {
        return -1;
    }
    if (nvme.max_transfer != 0 && bytes > nvme.max_transfer) {
        return -1;
    }
    if (nvme.max_transfer_blocks != 0 &&
        block_count > nvme.max_transfer_blocks) {
        return -1;
    }

    memset(command, 0, sizeof(*command));
    command->cdw0 = opcode;
    command->nsid = nvme.nsid;
    command->cdw10 = (uint32_t)(lba & 0xFFFFFFFFULL);
    command->cdw11 = (uint32_t)(lba >> 32);
    command->cdw12 = block_count - 1u;

    return nvme_build_prps((uint64_t)(uintptr_t)buffer, (uint32_t)bytes,
                           command, list_phys);
}

static int nvme_io_command(struct nvme_queue *queue,
                           struct nvme_command *command, uint64_t list_phys,
                           uint32_t *result)
{
    uint16_t cid;
    int status;

    if (nvme_submit(queue, command, &cid) != 0) {
        if (list_phys != 0) {
            nvme_free_bytes(list_phys, nvme.page_size);
        }
        return -1;
    }

    status = nvme_wait_cid(queue, cid, result);

    if (list_phys != 0) {
        nvme_free_bytes(list_phys, nvme.page_size);
    }

    return status;
}

static int nvme_io_transfer(struct nvme_queue *queue, uint32_t opcode,
                            uint64_t lba, void *buffer,
                            uint32_t block_count)
{
    struct nvme_command command;
    uint64_t list_phys = 0;
    uint32_t result = 0;
    int status;

    status = nvme_io_prepare(&command, opcode, lba, buffer, block_count,
                             &list_phys);
    if (status != 0) {
        return -1;
    }

    return nvme_io_command(queue, &command, list_phys, &result);
}

static struct nvme_queue *nvme_next_io_queue(void)
{
    struct nvme_queue *queue;

    if (nvme.io_queue_count == 0) {
        return 0;
    }

    queue = &nvme.io[nvme.io_next % nvme.io_queue_count];
    nvme.io_next = (nvme.io_next + 1u) % nvme.io_queue_count;
    return queue;
}

static int nvme_transfer_chunked(uint32_t opcode, uint64_t lba, void *buffer,
                                 uint32_t block_count)
{
    uint64_t current_lba = lba;
    uint8_t *current = (uint8_t *)buffer;
    uint32_t remaining = block_count;
    uint32_t max_blocks;

    if (buffer == 0 || block_count == 0 || nvme.ready == 0 ||
        nvme.nsid == 0 || nvme.max_transfer_blocks == 0 ||
        nvme.io_quarantined != 0) {
        return -1;
    }
    if (lba >= nvme.capacity ||
        (uint64_t)block_count > nvme.capacity - lba) {
        return -1;
    }

    max_blocks = nvme.max_transfer_blocks;
    while (remaining > 0) {
        struct nvme_queue *queue = nvme_next_io_queue();
        uint32_t chunk = remaining > max_blocks ? max_blocks : remaining;

        if (queue == 0) {
            return -1;
        }
        if (nvme_io_transfer(queue, opcode, current_lba, current, chunk) != 0) {
            return -1;
        }

        current_lba += chunk;
        current += (uint64_t)chunk * (uint64_t)nvme.sector_size;
        remaining -= chunk;
    }

    return 0;
}

int nvme_read(uint64_t lba, void *buffer, uint32_t block_count)
{
    return nvme_transfer_chunked(NVME_OP_IO_READ, lba, buffer, block_count);
}

int nvme_write(uint64_t lba, const void *buffer, uint32_t block_count)
{
    return nvme_transfer_chunked(NVME_OP_IO_WRITE, lba,
                                 (void *)(uintptr_t)buffer, block_count);
}

int nvme_flush(void)
{
    struct nvme_queue *queue = nvme_next_io_queue();
    struct nvme_command command;
    uint32_t result = 0;

    if (queue == 0 || nvme.ready == 0 || nvme.nsid == 0 ||
        nvme.io_quarantined != 0) {
        return -1;
    }

    memset(&command, 0, sizeof(command));
    command.cdw0 = NVME_OP_IO_FLUSH;
    command.nsid = nvme.nsid;

    return nvme_io_command(queue, &command, 0, &result);
}

static void nvme_print_field(const uint8_t *buffer, uint32_t offset,
                             uint32_t length)
{
    uint32_t end = length;

    while (end > 0 && (buffer[offset + end - 1u] == ' ' ||
                       buffer[offset + end - 1u] == 0)) {
        end--;
    }

    for (uint32_t index = 0; index < end; ++index) {
        char value = (char)buffer[offset + index];

        if (value < 0x20 || value > 0x7E) {
            value = '.';
        }
        serial_putc(value);
    }
}

static uint32_t nvme_checksum(const uint8_t *data, uint32_t length)
{
    uint32_t hash = 2166136261u;

    for (uint32_t index = 0; index < length; ++index) {
        hash ^= data[index];
        hash *= 16777619u;
    }

    return hash;
}

static int nvme_fail(const char *stage)
{
    serial_puts("RBOS_L4_NVME_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    return -1;
}

static void nvme_queue_release(struct nvme_queue *queue, int release_cq)
{
    if (queue->sq_phys != 0) {
        nvme_free_bytes(queue->sq_phys, nvme.page_size);
    }
    if (release_cq != 0 && queue->cq_phys != 0) {
        nvme_free_bytes(queue->cq_phys, nvme.page_size);
    }

    queue->sq = 0;
    queue->cq = 0;
    queue->sq_phys = 0;
    queue->cq_phys = 0;
    queue->size = 0;
    queue->sq_tail = 0;
    queue->cq_head = 0;
    queue->outstanding = 0;
    queue->phase = 1;
    queue->sq_doorbell = 0;
    queue->cq_doorbell = 0;
}

static int nvme_delete_sq(uint16_t qid)
{
    struct nvme_command command;
    uint32_t result = 0;

    if (nvme.fault_delete_armed != 0) {
        nvme.fault_delete_armed = 0;
        nvme.last_status = (uint16_t)((0x06u << 1) | 0x1u);
        return -2;
    }

    memset(&command, 0, sizeof(command));
    command.cdw0 = NVME_OP_ADMIN_DELETE_SQ;
    command.cdw10 = (uint32_t)qid;

    return nvme_admin_command(&command, &result);
}

static int nvme_delete_cq(uint16_t qid)
{
    struct nvme_command command;
    uint32_t result = 0;

    memset(&command, 0, sizeof(command));
    command.cdw0 = NVME_OP_ADMIN_DELETE_CQ;
    command.cdw10 = (uint32_t)qid;

    return nvme_admin_command(&command, &result);
}

static int nvme_delete_status_invalid_qid(int status)
{
    uint16_t raw;
    uint16_t sc;
    uint16_t sct;

    if (status != -2) {
        return 0;
    }

    raw = nvme.last_status;
    sc = (uint16_t)((raw >> 1) & NVME_STATUS_SC_MASK);
    sct = (uint16_t)((raw >> 9) & 0x7u);
    if (sct == 1u && sc <= 2u) {
        return 1;
    }
    if (sct == 0u && (sc == 0x02u || sc == 0x0Bu)) {
        return 1;
    }

    return 0;
}

static int nvme_delete_status_fatal(int status, int exposed)
{
    if (status == 0) {
        return 0;
    }
    if (nvme_delete_status_invalid_qid(status) != 0) {
        return 0;
    }
    if (exposed == 0 && status == -2) {
        return 0;
    }

    return 1;
}

static void nvme_controller_disable(void)
{
    uint32_t cc;

    if (nvme.regs == 0) {
        nvme.ready = 0;
        return;
    }

    cc = nvme_read32(NVME_REG_CC);
    cc &= ~NVME_CC_ENABLE;
    nvme_write32(NVME_REG_CC, cc);
    (void)nvme_wait_ready(0);
    nvme_barrier();
    nvme.ready = 0;
}

static void nvme_quarantine(void)
{
    nvme_controller_disable();
    nvme.io_quarantined = 1;
}

/*
 * Drop an I/O queue pair whose SQ may not have been created.  DELETE_SQ is
 * attempted before DELETE_CQ because a timed-out CREATE_SQ can still have left
 * the SQ live in the controller.  If either delete reports anything other than
 * "invalid queue id", the controller is disabled before the host frames are
 * released so it can never DMA into freed memory.
 */
static int nvme_abort_io_queue(struct nvme_queue *queue, uint16_t qid,
                               int exposed)
{
    int fatal = 0;

    if (nvme.ready == 0 || nvme.admin.size == 0 ||
        nvme.io_quarantined != 0) {
        fatal = 1;
    } else {
        int sq_status = nvme_delete_sq(qid);
        int cq_status;

        if (nvme_delete_status_fatal(sq_status, exposed) != 0) {
            fatal = 1;
        }
        cq_status = nvme_delete_cq(qid);
        if (nvme_delete_status_fatal(cq_status, exposed) != 0) {
            fatal = 1;
        }
    }

    if (fatal != 0) {
        nvme_quarantine();
    }
    nvme_queue_release(queue, 1);
    return fatal != 0 ? -1 : 0;
}

static void nvme_release_io_queues(void)
{
    for (uint32_t index = 0; index < NVME_MAX_IO_QUEUES; ++index) {
        if (nvme.io[index].sq_phys != 0 || nvme.io[index].cq_phys != 0) {
            nvme_queue_release(&nvme.io[index], 1);
        }
    }
}

static void nvme_release_admin_queue(void)
{
    if (nvme.admin.sq_phys != 0 || nvme.admin.cq_phys != 0) {
        nvme_queue_release(&nvme.admin, 1);
    }
}

static void nvme_release_mmio(void)
{
    if (nvme.mmio_mapped != 0) {
        for (uint32_t index = 0; index < nvme.mmio_pages; ++index) {
            (void)vmm_unmap_page(nvme.mmio_virt_base +
                                 (uint64_t)index * VMM_PAGE_SIZE);
        }
    }

    nvme.regs = 0;
    nvme.mmio_virt_base = 0;
    nvme.mmio_pages = 0;
    nvme.mmio_mapped = 0;
}

static void nvme_teardown(void)
{
    nvme_controller_disable();
    nvme_release_io_queues();
    nvme_release_admin_queue();
    nvme_release_mmio();
    nvme.nsid = 0;
    nvme.capacity = 0;
    nvme.io_queue_count = 0;
    nvme.io_next = 0;
    nvme.ready = 0;
    nvme.usable = 0;
}

static int nvme_selftest_queue_cleanup(void)
{
    struct nvme_queue queue;
    uint64_t before = pmm_free_frames();
    uint64_t page_frames = (uint64_t)nvme.page_size / PMM_PAGE_SIZE;
    uint16_t qid = (uint16_t)(NVME_IO_QUEUE_ID + NVME_MAX_IO_QUEUES);

    memset(&queue, 0, sizeof(queue));
    if (nvme_queue_init(&queue, qid, 2u) != 0) {
        return -1;
    }
    if (before < page_frames * 2u ||
        before - pmm_free_frames() != page_frames * 2u) {
        nvme_queue_release(&queue, 1);
        return -1;
    }

    /* qid was never exposed through the admin queue: both deletes report
     * invalid-queue-id, which must not force a controller reset. */
    if (nvme_abort_io_queue(&queue, qid, 0) != 0 || queue.sq != 0 ||
        queue.cq != 0 || queue.sq_phys != 0 || queue.cq_phys != 0 ||
        queue.size != 0 || nvme.ready == 0 ||
        pmm_free_frames() != before) {
        nvme_queue_release(&queue, 1);
        return -1;
    }

    serial_puts("RBOS_L4_NVME_QUEUE_CLEANUP_OK\n");
    return 0;
}

static int nvme_selftest_abort_fatal(void)
{
    struct nvme_queue queue;
    uint64_t before = pmm_free_frames();
    uint16_t qid = (uint16_t)(NVME_IO_QUEUE_ID + NVME_MAX_IO_QUEUES);

    memset(&queue, 0, sizeof(queue));
    if (nvme_queue_init(&queue, qid, 2u) != 0) {
        return -1;
    }

    nvme.fault_delete_armed = 1;
    if (nvme_abort_io_queue(&queue, qid, 1) == 0) {
        serial_puts("RBOS_L4_NVME_ABORT_FATAL_FAIL\n");
        return -1;
    }
    if (queue.sq != 0 || queue.cq != 0 || queue.sq_phys != 0 ||
        queue.cq_phys != 0 || queue.size != 0 || nvme.ready != 0 ||
        pmm_free_frames() != before) {
        serial_puts("RBOS_L4_NVME_ABORT_FATAL_FAIL\n");
        return -1;
    }

    serial_puts("RBOS_L4_NVME_ABORT_FATAL_OK\n");
    return 0;
}

static int nvme_create_io_queues(uint16_t size)
{
    struct nvme_command command;
    uint32_t result = 0;

    nvme.io_queue_count = 0;
    nvme.io_next = 0;

    for (uint32_t index = 0; index < NVME_MAX_IO_QUEUES; ++index) {
        uint16_t qid = (uint16_t)(NVME_IO_QUEUE_ID + index);
        struct nvme_queue *queue = &nvme.io[index];
        int status;

        if (nvme_queue_init(queue, qid, size) != 0) {
            if (index == 0) {
                return -1;
            }
            break;
        }

        memset(&command, 0, sizeof(command));
        command.cdw0 = NVME_OP_ADMIN_CREATE_CQ;
        command.prp1 = queue->cq_phys;
        command.cdw10 = (uint32_t)qid |
                        ((uint32_t)(size - 1u) << 16);
        command.cdw11 = 1u;
        status = nvme_admin_command(&command, &result);
        if (status != 0) {
            if (index == 0) {
                serial_puts("RBOS_L4_NVME_FAIL create_cq qid=");
                serial_write_hex(qid);
                serial_puts(" status=");
                serial_write_hex((uint64_t)status);
                serial_puts(" io_status=");
                serial_write_hex(nvme.last_status);
                serial_puts("\n");
                (void)nvme_abort_io_queue(queue, qid, 0);
                return -1;
            }
            serial_puts("RBOS_L4_NVME_QUEUE_PARTIAL CQ qid=");
            serial_write_hex(qid);
            serial_puts(" status=");
            serial_write_hex((uint64_t)status);
            serial_puts("\n");
            (void)nvme_abort_io_queue(queue, qid, 0);
            break;
        }

        memset(&command, 0, sizeof(command));
        command.cdw0 = NVME_OP_ADMIN_CREATE_SQ;
        command.prp1 = queue->sq_phys;
        command.cdw10 = (uint32_t)qid |
                        ((uint32_t)(size - 1u) << 16);
        command.cdw11 = 1u | ((uint32_t)qid << 16);
        status = nvme_admin_command(&command, &result);
        if (status != 0) {
            uint16_t sq_io_status = nvme.last_status;

            if (index == 0) {
                serial_puts("RBOS_L4_NVME_FAIL create_sq qid=");
                serial_write_hex(qid);
                serial_puts(" status=");
                serial_write_hex((uint64_t)status);
                serial_puts(" io_status=");
                serial_write_hex(sq_io_status);
                serial_puts("\n");
                (void)nvme_abort_io_queue(queue, qid, 1);
                return -1;
            }
            serial_puts("RBOS_L4_NVME_QUEUE_PARTIAL SQ qid=");
            serial_write_hex(qid);
            serial_puts(" status=");
            serial_write_hex((uint64_t)status);
            serial_puts(" io_status=");
            serial_write_hex(sq_io_status);
            serial_puts("\n");
            (void)nvme_abort_io_queue(queue, qid, 1);
            break;
        }

        *queue->sq_doorbell = 0;
        *queue->cq_doorbell = 0;
        nvme_barrier();
        nvme.io_queue_count++;
    }

    return nvme.io_queue_count == 0 ? -1 : 0;
}

static int nvme_queue_depth_test(uint64_t lba, uint32_t blocks)
{
    struct nvme_queue *queue = &nvme.io[0];
    uint64_t buffers[NVME_QUEUE_DEPTH];
    uint64_t lists[NVME_QUEUE_DEPTH];
    uint16_t cids[NVME_QUEUE_DEPTH];
    uint8_t done[NVME_QUEUE_DEPTH];
    uint32_t depth = NVME_QUEUE_DEPTH;
    uint32_t reaped;
    uint32_t expected = 0;
    int aborted = 0;
    int result = -1;

    (void)blocks;

    if (queue->size != 0 && queue->size < depth) {
        depth = queue->size;
    }
    if (depth == 0) {
        return -1;
    }

    for (uint32_t index = 0; index < NVME_QUEUE_DEPTH; ++index) {
        buffers[index] = 0;
        lists[index] = 0;
        cids[index] = 0;
        done[index] = 0;
    }

    for (uint32_t index = 0; index < depth; ++index) {
        uint8_t *buffer;
        struct nvme_command command;
        uint64_t list_phys = 0;

        buffers[index] = nvme_alloc_aligned_bytes(nvme.sector_size,
                                                  nvme.page_size);
        if (buffers[index] == 0) {
            goto cleanup;
        }
        buffer = (uint8_t *)(uintptr_t)buffers[index];
        for (uint32_t offset = 0; offset < nvme.sector_size; ++offset) {
            buffer[offset] = (uint8_t)((offset * 31u + index * 17u + 0x5Au) &
                                       0xFFu);
        }
        expected ^= nvme_checksum(buffer, nvme.sector_size);

        if (nvme_io_prepare(&command, NVME_OP_IO_WRITE,
                            lba + index, buffer, 1, &list_phys) != 0) {
            goto cleanup;
        }
        lists[index] = list_phys;
        if (nvme_submit(queue, &command, &cids[index]) != 0) {
            goto cleanup;
        }
    }

    if (nvme.fault_mode == NVME_FAULT_DEPTH) {
        goto cleanup;
    }

    reaped = 0;
    for (uint64_t spin = 0; spin < NVME_SPIN_LIMIT; ++spin) {
        struct nvme_completion completion;
        int status = nvme_poll_completion(queue, &completion);

        if (status < 0) {
            goto cleanup;
        }
        if (status == 0) {
            uint32_t matched = 0;

            if ((completion.status >> 1) != 0) {
                goto cleanup;
            }
            for (uint32_t index = 0; index < depth; ++index) {
                if (done[index] == 0 && cids[index] == completion.cid) {
                    done[index] = 1;
                    matched = 1;
                    break;
                }
            }
            if (matched == 0) {
                goto cleanup;
            }
            reaped++;
            if (reaped == depth) {
                break;
            }
        } else {
            __asm__ volatile("pause");
        }
    }
    if (reaped != depth) {
        goto cleanup;
    }

    for (uint32_t index = 0; index < depth; ++index) {
        if (lists[index] != 0) {
            nvme_free_bytes(lists[index], nvme.page_size);
            lists[index] = 0;
        }
        done[index] = 0;
    }

    reaped = 0;
    for (uint32_t index = 0; index < depth; ++index) {
        uint8_t *buffer = (uint8_t *)(uintptr_t)buffers[index];
        struct nvme_command command;
        uint64_t list_phys = 0;

        memset(buffer, 0, nvme.sector_size);
        if (nvme_io_prepare(&command, NVME_OP_IO_READ,
                            lba + index, buffer, 1, &list_phys) != 0) {
            goto cleanup;
        }
        lists[index] = list_phys;
        if (nvme_submit(queue, &command, &cids[index]) != 0) {
            goto cleanup;
        }
    }

    for (uint64_t spin = 0; spin < NVME_SPIN_LIMIT; ++spin) {
        struct nvme_completion completion;
        int status = nvme_poll_completion(queue, &completion);

        if (status < 0) {
            goto cleanup;
        }
        if (status == 0) {
            uint32_t matched = 0;

            if ((completion.status >> 1) != 0) {
                goto cleanup;
            }
            for (uint32_t index = 0; index < depth; ++index) {
                if (done[index] == 0 && cids[index] == completion.cid) {
                    done[index] = 1;
                    matched = 1;
                    break;
                }
            }
            if (matched == 0) {
                goto cleanup;
            }
            reaped++;
            if (reaped == depth) {
                break;
            }
        } else {
            __asm__ volatile("pause");
        }
    }
    if (reaped != depth) {
        goto cleanup;
    }

    for (uint32_t index = 0; index < depth; ++index) {
        const uint8_t *buffer = (const uint8_t *)(uintptr_t)buffers[index];

        for (uint32_t offset = 0; offset < nvme.sector_size; ++offset) {
            uint8_t value = (uint8_t)((offset * 31u + index * 17u + 0x5Au) &
                                      0xFFu);

            if (buffer[offset] != value) {
                goto cleanup;
            }
        }
    }

    serial_puts("RBOS_L4_NVME_QUEUE_DEPTH_OK DEPTH=");
    serial_write_hex(depth);
    serial_puts(" CHECKSUM=");
    serial_write_hex(expected);
    serial_puts("\n");
    result = 0;

cleanup:
    if (result != 0 && queue->outstanding > 0) {
        nvme_quarantine();
        aborted = 1;
    }

    for (uint32_t index = 0; index < NVME_QUEUE_DEPTH; ++index) {
        if (lists[index] != 0) {
            nvme_free_bytes(lists[index], nvme.page_size);
        }
        if (buffers[index] != 0) {
            nvme_free_bytes(buffers[index], nvme.sector_size);
        }
    }

    if (aborted != 0) {
        serial_puts("RBOS_L4_NVME_DEPTH_ABORT_OK\n");
        return -2;
    }

    return result;
}

int nvme_ready(void)
{
    return nvme.ready != 0 && nvme.usable != 0;
}

uint64_t nvme_capacity(void)
{
    return nvme.capacity;
}

uint32_t nvme_sector_size(void)
{
    return nvme.sector_size;
}

uint32_t nvme_page_size(void)
{
    return nvme.page_size;
}

uint32_t nvme_queue_count(void)
{
    return nvme.io_queue_count;
}

uint32_t nvme_namespace_id(void)
{
    return nvme.nsid;
}

uint32_t nvme_namespace_count(void)
{
    return nvme.namespace_count;
}

uint32_t nvme_max_transfer(void)
{
    return nvme.max_transfer;
}

static int nvme_probe_fail(void)
{
    nvme_teardown();
    if (nvme.frames_baseline_valid != 0 &&
        pmm_free_frames() == nvme.frames_baseline) {
        serial_puts("RBOS_L4_NVME_PROBE_CLEANUP_OK\n");
    } else {
        serial_puts("RBOS_L4_NVME_PROBE_CLEANUP_FAIL\n");
    }
    return -1;
}

int nvme_probe(void)
{
    struct pci_device pci;
    struct pci_bar bar;
    volatile uint8_t *regs;
    uint64_t cap;
    uint32_t cc;
    uint32_t aqa;
    uint64_t asq;
    uint64_t acq;
    uint64_t mqes;
    uint64_t dstrd;
    uint64_t max_entries;
    uint32_t mpsmin;
    uint32_t mpsmax;
    uint16_t admin_size;

    nvme.ready = 0;
    nvme.usable = 0;
    nvme.capacity = 0;
    nvme.sector_size = NVME_SECTOR_SIZE;
    nvme.page_size = PMM_PAGE_SIZE;
    nvme.nsid = 0;
    nvme.namespace_count = 0;
    nvme.max_transfer = 0;
    nvme.max_transfer_blocks = 0;
    nvme.cid = 0;
    nvme.doorbell_stride = 0;
    nvme.io_queue_count = 0;
    nvme.io_next = 0;
    nvme.regs = 0;
    nvme.mmio_virt_base = 0;
    nvme.mmio_pages = 0;
    nvme.mmio_mapped = 0;
    nvme.submit_count = 0;
    nvme.io_quarantined = 0;
    nvme.fault_mode = NVME_FAULT_NONE;
    nvme.fault_delete_armed = 0;
    nvme.frames_baseline = pmm_free_frames();
    nvme.frames_baseline_valid = 1;

    if (pci_find_class(NVME_PCI_CLASS, NVME_PCI_SUBCLASS,
                       NVME_PCI_PROG_IF, &pci) != 0) {
        return 1;
    }

    if (pci_enable_device(&pci) != 0) {
        return nvme_probe_fail();
    }
    if (pci_get_bar(&pci, 0, &bar) != 0 || bar.base == 0) {
        return nvme_probe_fail();
    }

    if (nvme_map_registers(bar.base, (uint32_t)bar.size, &regs) != 0) {
        return nvme_probe_fail();
    }
    nvme.frames_baseline = pmm_free_frames();

    nvme.pci = pci;
    nvme.regs = regs;
    cap = nvme_read64(NVME_REG_CAP);
    mqes = cap & NVME_CAP_MQES_MASK;
    dstrd = (cap >> NVME_CAP_DSTRD_SHIFT) & NVME_CAP_DSTRD_MASK;
    max_entries = mqes + 1u;

    if (max_entries < 2u) {
        return nvme_probe_fail();
    }

    nvme.cap = cap;
    nvme.doorbell_stride = (uint32_t)dstrd;

    mpsmin = (uint32_t)((cap >> NVME_CAP_MPSMIN_SHIFT) &
                        NVME_CAP_MPSMIN_MASK);
    mpsmax = (uint32_t)((cap >> NVME_CAP_MPSMAX_SHIFT) &
                        NVME_CAP_MPSMAX_MASK);
    if (mpsmin > mpsmax || mpsmin > (NVME_MAX_PAGE_SHIFT -
                                     NVME_MIN_PAGE_SHIFT)) {
        return nvme_probe_fail();
    }
    nvme.page_size = 1u << (NVME_MIN_PAGE_SHIFT + mpsmin);

    cc = nvme_read32(NVME_REG_CC);
    cc &= ~NVME_CC_ENABLE;
    nvme_write32(NVME_REG_CC, cc);
    if (nvme_wait_ready(0) != 0) {
        return nvme_probe_fail();
    }

    admin_size = (uint16_t)(max_entries < NVME_ADMIN_QUEUE_SIZE
                                ? max_entries
                                : NVME_ADMIN_QUEUE_SIZE);
    if (nvme_queue_init(&nvme.admin, 0, admin_size) != 0) {
        return nvme_probe_fail();
    }

    aqa = (uint32_t)(admin_size - 1u) |
          ((uint32_t)(admin_size - 1u) << 16);
    asq = nvme.admin.sq_phys;
    acq = nvme.admin.cq_phys;

    nvme_write32(NVME_REG_AQA, aqa);
    nvme_write64(NVME_REG_ASQ, asq);
    nvme_write64(NVME_REG_ACQ, acq);

    cc = NVME_CC_ENABLE |
         ((uint32_t)mpsmin << NVME_CC_MPS_SHIFT) |
         (6u << NVME_CC_IOSQES_SHIFT) |
         (4u << NVME_CC_IOCQES_SHIFT);
    nvme_write32(NVME_REG_CC, cc);
    if (nvme_wait_ready(NVME_CSTS_READY) != 0) {
        return nvme_probe_fail();
    }

    nvme.ready = 1;
    return 0;
}

static uint32_t nvme_page_size_for_mps(uint32_t mps)
{
    return 1u << (NVME_MIN_PAGE_SHIFT + mps);
}

static uint64_t nvme_max_bytes_for_mdts(uint8_t mdts, uint32_t page_size)
{
    uint64_t max_pages;
    uint64_t max_bytes;
    uint64_t prp_cap;

    if (mdts == 0u) {
        max_pages = (uint64_t)NVME_MAX_PRP_PAGES + 1ULL;
    } else if (mdts >= 20u) {
        max_pages = 1ULL << 20;
    } else {
        max_pages = 1ULL << mdts;
    }

    max_bytes = max_pages * (uint64_t)page_size;
    prp_cap = ((uint64_t)NVME_MAX_PRP_PAGES + 1ULL) * (uint64_t)page_size;
    if (max_bytes > prp_cap) {
        max_bytes = prp_cap;
    }
    if (max_bytes > 0xFFFFFFFFULL) {
        max_bytes = 0xFFFFFFFFULL;
    }

    return max_bytes;
}

static int nvme_parse_lba_format(const uint8_t *namespace_data,
                                 uint32_t *out_sector)
{
    uint8_t nlbaf;
    uint8_t flbas;
    uint32_t format_index;
    uint32_t encoded;
    uint32_t lbads;

    if (namespace_data == 0 || out_sector == 0) {
        return -1;
    }

    nlbaf = namespace_data[25];
    flbas = namespace_data[26];
    format_index = flbas & 0x0Fu;
    if (format_index > nlbaf) {
        return -1;
    }

    encoded = nvme_read_le32(namespace_data + 128u + format_index * 4u);
    lbads = (encoded >> 16) & 0xFFu;
    if (lbads < 9u || lbads > 16u) {
        return -1;
    }

    *out_sector = 1u << lbads;
    return 0;
}

static int nvme_selftest_limits(void)
{
    uint32_t page_size = nvme.page_size;
    uint64_t prp_cap =
        ((uint64_t)NVME_MAX_PRP_PAGES + 1ULL) * (uint64_t)page_size;
    uint64_t actual_mps =
        (nvme.cap >> NVME_CAP_MPSMIN_SHIFT) & NVME_CAP_MPSMIN_MASK;

    if (prp_cap > 0xFFFFFFFFULL) {
        prp_cap = 0xFFFFFFFFULL;
    }

    if (nvme_page_size_for_mps(0u) != 4096u ||
        nvme_page_size_for_mps(1u) != 8192u ||
        nvme_page_size_for_mps(2u) != 16384u ||
        nvme_page_size_for_mps(3u) != 32768u ||
        nvme_page_size_for_mps(4u) != 65536u ||
        page_size != nvme_page_size_for_mps((uint32_t)actual_mps)) {
        return -1;
    }

    if (nvme_max_bytes_for_mdts(0u, page_size) != prp_cap ||
        nvme_max_bytes_for_mdts(20u, page_size) != prp_cap) {
        return -1;
    }
    if (nvme_max_bytes_for_mdts(1u, page_size) !=
        ((uint64_t)page_size * 2ULL)) {
        return -1;
    }
    if (page_size == 4096u) {
        if (nvme_max_bytes_for_mdts(0u, page_size) != 0x201000ULL ||
            nvme_max_bytes_for_mdts(7u, page_size) != 0x80000ULL) {
            return -1;
        }
    } else if (nvme_max_bytes_for_mdts(7u, page_size) !=
               ((uint64_t)page_size * 128ULL)) {
        return -1;
    }

    serial_puts("RBOS_L4_NVME_LIMITS_OK MPSMIN=");
    serial_write_hex(actual_mps);
    serial_puts(" PAGE_SIZE=");
    serial_write_hex(page_size);
    serial_puts(" MDTS_ZERO=");
    serial_write_hex(nvme_max_bytes_for_mdts(0u, page_size));
    serial_puts("\n");
    return 0;
}

static int nvme_selftest_lba_formats(void)
{
    static const uint8_t accepted[] = {9u, 10u, 11u, 12u, 13u, 14u, 15u, 16u};
    uint8_t data[256];
    uint32_t sector = 0;

    for (uint32_t index = 0; index < sizeof(accepted); ++index) {
        memset(data, 0, sizeof(data));
        data[25] = 0u;
        data[26] = 0u;
        data[128u + 2u] = accepted[index];
        if (nvme_parse_lba_format(data, &sector) != 0 ||
            sector != (1u << accepted[index])) {
            return -1;
        }
    }

    memset(data, 0, sizeof(data));
    data[26] = 1u;
    if (nvme_parse_lba_format(data, &sector) == 0) {
        return -1;
    }

    memset(data, 0, sizeof(data));
    data[26] = 0u;
    data[128u + 2u] = 6u;
    if (nvme_parse_lba_format(data, &sector) == 0) {
        return -1;
    }
    data[128u + 2u] = 17u;
    if (nvme_parse_lba_format(data, &sector) == 0) {
        return -1;
    }

    memset(data, 0, sizeof(data));
    data[25] = 1u;
    data[26] = 1u;
    data[128u + 4u + 2u] = 12u;
    if (nvme_parse_lba_format(data, &sector) != 0 || sector != 4096u) {
        return -1;
    }

    serial_puts("RBOS_L4_NVME_LBAFMT_OK\n");
    return 0;
}

static int nvme_selftest_nlb_limits(void)
{
    if (nvme_nlb_count_valid(0u) != 0 ||
        nvme_nlb_count_valid(65535u) == 0 ||
        nvme_nlb_count_valid(65536u) == 0 ||
        nvme_nlb_count_valid(65537u) != 0 ||
        nvme_nlb_count_valid(0xFFFFFFFFFFFFFFFFULL) != 0) {
        return -1;
    }

    if (nvme_clamp_transfer_blocks(65535u) != 65535u ||
        nvme_clamp_transfer_blocks(65536u) != 65536u ||
        nvme_clamp_transfer_blocks(65537u) != 65536u ||
        nvme_clamp_transfer_blocks(0xFFFFFFFFFFFFFFFFULL) != 65536u) {
        return -1;
    }

    serial_puts("RBOS_L4_NVME_NLB_OK\n");
    return 0;
}

static int nvme_selftest_prp_fragmentation(void)
{
    uint32_t page_size = nvme.page_size;
    uint32_t sector_size = nvme.sector_size;
    uint64_t bytes = (uint64_t)NVME_PRP_TEST_PAGES * page_size;
    uint64_t pool[NVME_PRP_TEST_POOL];
    uint64_t frames[NVME_PRP_TEST_PAGES];
    uint64_t compare_phys = 0;
    uint8_t *compare;
    uint8_t *window = (uint8_t *)(uintptr_t)NVME_PRP_TEST_VA;
    uint32_t blocks;
    uint32_t mapped = 0;
    uint32_t found = 0;
    int result = -1;

    for (uint32_t index = 0; index < NVME_PRP_TEST_POOL; ++index) {
        pool[index] = 0;
    }
    for (uint32_t index = 0; index < NVME_PRP_TEST_PAGES; ++index) {
        frames[index] = 0;
    }

    if (page_size != PMM_PAGE_SIZE || sector_size > page_size ||
        bytes == 0 || (bytes % sector_size) != 0 ||
        nvme.capacity * (uint64_t)sector_size < bytes) {
        serial_puts("RBOS_L4_NVME_PRP_FRAG_SKIP\n");
        return 0;
    }
    blocks = (uint32_t)(bytes / sector_size);

    for (uint32_t index = 0; index < NVME_PRP_TEST_POOL; ++index) {
        pool[index] = pmm_alloc_frame();
        if (pool[index] == 0) {
            goto cleanup;
        }
    }

    for (uint32_t a = 0; a < NVME_PRP_TEST_POOL && found == 0; ++a) {
        for (uint32_t b = 0; b < NVME_PRP_TEST_POOL && found == 0; ++b) {
            for (uint32_t c = 0; c < NVME_PRP_TEST_POOL; ++c) {
                if (a == b || a == c || b == c) {
                    continue;
                }
                if (pool[a] + PMM_PAGE_SIZE == pool[b] ||
                    pool[b] + PMM_PAGE_SIZE == pool[a] ||
                    pool[b] + PMM_PAGE_SIZE == pool[c] ||
                    pool[c] + PMM_PAGE_SIZE == pool[b] ||
                    pool[a] + PMM_PAGE_SIZE == pool[c] ||
                    pool[c] + PMM_PAGE_SIZE == pool[a]) {
                    continue;
                }
                frames[0] = pool[a];
                frames[1] = pool[b];
                frames[2] = pool[c];
                found = 1;
                break;
            }
        }
    }
    if (found == 0) {
        serial_puts("RBOS_L4_NVME_PRP_FRAG_SKIP\n");
        result = 0;
        goto cleanup;
    }

    compare_phys = nvme_alloc_aligned_bytes((uint32_t)bytes, page_size);
    if (compare_phys == 0) {
        goto cleanup;
    }
    compare = (uint8_t *)(uintptr_t)compare_phys;

    for (uint32_t index = 0; index < NVME_PRP_TEST_PAGES; ++index) {
        if (vmm_map_page(NVME_PRP_TEST_VA + (uint64_t)index * page_size,
                         frames[index], VMM_FLAG_WRITABLE) != 0) {
            goto cleanup;
        }
        mapped++;
    }

    if (nvme_read(0, compare, blocks) != 0 ||
        nvme_read(0, window, blocks) != 0 ||
        memcmp(compare, window, (size_t)bytes) != 0) {
        goto cleanup;
    }

    serial_puts("RBOS_L4_NVME_PRP_FRAG_OK PAGES=");
    serial_write_hex(NVME_PRP_TEST_PAGES);
    serial_puts(" BYTES=");
    serial_write_hex(bytes);
    serial_puts("\n");
    result = 0;

cleanup:
    for (uint32_t index = 0; index < mapped; ++index) {
        (void)vmm_unmap_page(NVME_PRP_TEST_VA +
                             (uint64_t)index * page_size);
    }
    if (compare_phys != 0) {
        nvme_free_bytes(compare_phys, (uint32_t)bytes);
    }
    for (uint32_t index = 0; index < NVME_PRP_TEST_POOL; ++index) {
        if (pool[index] != 0) {
            (void)pmm_free_frame(pool[index]);
        }
    }

    return result;
}

static int nvme_selftest_block_unaligned(uint64_t scratch_lba,
                                         uint32_t scratch_blocks)
{
    uint32_t test_bytes = NVME_BLOCK_TEST_BYTES;
    uint32_t sectors = test_bytes / BLOCK_LOGICAL_SECTOR_SIZE;
    uint64_t sectors_per_device;
    uint64_t logical_capacity;
    uint64_t logical_lba;
    uint8_t *buffer;

    if (nvme.sector_size < BLOCK_LOGICAL_SECTOR_SIZE ||
        (nvme.sector_size % BLOCK_LOGICAL_SECTOR_SIZE) != 0) {
        serial_puts("RBOS_L4_NVME_BLOCK_UNALIGNED_SKIP\n");
        return 0;
    }

    sectors_per_device =
        nvme.sector_size / BLOCK_LOGICAL_SECTOR_SIZE;
    logical_capacity = nvme.capacity * sectors_per_device;
    logical_lba = scratch_lba * sectors_per_device;
    if (logical_lba + sectors > logical_capacity ||
        (uint64_t)scratch_blocks * nvme.sector_size < test_bytes) {
        serial_puts("RBOS_L4_NVME_BLOCK_UNALIGNED_SKIP\n");
        return 0;
    }

    buffer = nvme_block_test_buffer + (PMM_PAGE_SIZE - 64u);
    for (uint32_t index = 0; index < test_bytes; ++index) {
        buffer[index] =
            (uint8_t)((index * 37u + (uint32_t)scratch_lba * 11u + 0x3Cu) &
                      0xFFu);
    }

    /* Use the NVMe-specific block entry points: the generic block layer may
     * prefer a co-present virtio-blk device, which would corrupt that disk. */
    if (block_nvme_write(logical_lba, buffer, sectors) != 0) {
        return -1;
    }

    memset(buffer, 0, test_bytes);
    if (block_nvme_read(logical_lba, buffer, sectors) != 0) {
        return -1;
    }

    for (uint32_t index = 0; index < test_bytes; ++index) {
        uint8_t expected =
            (uint8_t)((index * 37u + (uint32_t)scratch_lba * 11u + 0x3Cu) &
                      0xFFu);

        if (buffer[index] != expected) {
            return -1;
        }
    }

    serial_puts("RBOS_L4_NVME_BLOCK_UNALIGNED_OK BYTES=2000\n");
    return 0;
}

static int nvme_selftest_block_subpage(uint64_t scratch_lba,
                                       uint32_t scratch_blocks)
{
    uint64_t sectors_per_device;
    uint64_t logical_capacity;
    uint64_t logical_lba;
    uint32_t offset = PMM_PAGE_SIZE - BLOCK_LOGICAL_SECTOR_SIZE - 64u;
    uint8_t *buffer = nvme_block_test_buffer + offset;
    uint8_t expected;

    if (nvme.sector_size < BLOCK_LOGICAL_SECTOR_SIZE ||
        (nvme.sector_size % BLOCK_LOGICAL_SECTOR_SIZE) != 0 ||
        scratch_blocks == 0) {
        serial_puts("RBOS_L4_NVME_BLOCK_SUBPAGE_SKIP\n");
        return 0;
    }

    sectors_per_device = nvme.sector_size / BLOCK_LOGICAL_SECTOR_SIZE;
    logical_capacity = nvme.capacity * sectors_per_device;
    logical_lba = scratch_lba * sectors_per_device;
    if (logical_lba + 1u > logical_capacity) {
        serial_puts("RBOS_L4_NVME_BLOCK_SUBPAGE_SKIP\n");
        return 0;
    }

    expected = (uint8_t)((uint32_t)scratch_lba * 13u + 0x96u);
    memset(buffer, expected, BLOCK_LOGICAL_SECTOR_SIZE);
    if (block_nvme_write(logical_lba, buffer, 1) != 0) {
        return -1;
    }

    memset(buffer, 0, BLOCK_LOGICAL_SECTOR_SIZE);
    if (block_nvme_read(logical_lba, buffer, 1) != 0) {
        return -1;
    }

    for (uint32_t index = 0; index < BLOCK_LOGICAL_SECTOR_SIZE; ++index) {
        if (buffer[index] != expected) {
            return -1;
        }
    }

    serial_puts("RBOS_L4_NVME_BLOCK_SUBPAGE_OK BYTES=200\n");
    return 0;
}

static int nvme_selftest_block_cross_sector(uint64_t scratch_lba,
                                            uint32_t scratch_blocks)
{
    uint32_t device_sector = nvme.sector_size;
    uint64_t sectors_per_device;
    uint64_t logical_capacity;
    uint64_t start_lba;
    uint64_t first_device;
    uint64_t last_device;
    uint32_t logical_count;
    uint32_t device_count;
    uint32_t device_bytes;
    uint32_t logical_bytes;
    uint32_t span_offset;
    uint64_t original_phys = 0;
    uint64_t canary_phys = 0;
    uint64_t verify_phys = 0;
    uint64_t span_phys = 0;
    uint64_t result_phys = 0;
    uint8_t *original;
    uint8_t *canary;
    uint8_t *verify;
    uint8_t *span;
    uint8_t *result_buffer;
    int have_original = 0;
    int restore_needed = 0;
    int rc = -1;

    if (device_sector <= BLOCK_LOGICAL_SECTOR_SIZE ||
        (device_sector % BLOCK_LOGICAL_SECTOR_SIZE) != 0 ||
        scratch_blocks < 2u) {
        serial_puts("RBOS_L4_NVME_BLOCK_CROSS_SKIP\n");
        return 0;
    }

    sectors_per_device = device_sector / BLOCK_LOGICAL_SECTOR_SIZE;
    logical_capacity = nvme.capacity * sectors_per_device;
    start_lba = scratch_lba * sectors_per_device + 1u;
    logical_count = (uint32_t)sectors_per_device + 1u;
    if (start_lba >= logical_capacity ||
        (uint64_t)logical_count > logical_capacity - start_lba) {
        serial_puts("RBOS_L4_NVME_BLOCK_CROSS_SKIP\n");
        return 0;
    }

    first_device = start_lba / sectors_per_device;
    last_device = (start_lba + logical_count - 1u) / sectors_per_device;
    if (last_device <= first_device || first_device < scratch_lba ||
        last_device >= scratch_lba + scratch_blocks) {
        serial_puts("RBOS_L4_NVME_BLOCK_CROSS_SKIP\n");
        return 0;
    }

    device_count = (uint32_t)(last_device - first_device + 1u);
    device_bytes = device_count * device_sector;
    logical_bytes = logical_count * BLOCK_LOGICAL_SECTOR_SIZE;
    span_offset = (uint32_t)((start_lba -
                              first_device * sectors_per_device) *
                             BLOCK_LOGICAL_SECTOR_SIZE);

    original_phys = nvme_alloc_aligned_bytes(device_bytes, nvme.page_size);
    canary_phys = nvme_alloc_aligned_bytes(device_bytes, nvme.page_size);
    verify_phys = nvme_alloc_aligned_bytes(device_bytes, nvme.page_size);
    span_phys = nvme_alloc_aligned_bytes(logical_bytes, nvme.page_size);
    result_phys = nvme_alloc_aligned_bytes(logical_bytes, nvme.page_size);
    if (original_phys == 0 || canary_phys == 0 || verify_phys == 0 ||
        span_phys == 0 || result_phys == 0) {
        goto done;
    }

    original = (uint8_t *)(uintptr_t)original_phys;
    canary = (uint8_t *)(uintptr_t)canary_phys;
    verify = (uint8_t *)(uintptr_t)verify_phys;
    span = (uint8_t *)(uintptr_t)span_phys;
    result_buffer = (uint8_t *)(uintptr_t)result_phys;

    if (nvme_read(first_device, original, device_count) != 0) {
        goto done;
    }
    have_original = 1;

    for (uint32_t index = 0; index < device_bytes; ++index) {
        canary[index] =
            (uint8_t)((index * 17u + (uint32_t)scratch_lba * 23u + 0xC7u) &
                      0xFFu);
    }
    if (nvme_write(first_device, canary, device_count) != 0) {
        goto done;
    }
    restore_needed = 1;

    for (uint32_t index = 0; index < logical_bytes; ++index) {
        span[index] =
            (uint8_t)((index * 41u + (uint32_t)start_lba * 5u + 0x71u) &
                      0xFFu);
    }
    if (block_nvme_write(start_lba, span, logical_count) != 0) {
        goto done;
    }

    memset(result_buffer, 0, logical_bytes);
    if (block_nvme_read(start_lba, result_buffer, logical_count) != 0 ||
        memcmp(result_buffer, span, logical_bytes) != 0) {
        goto done;
    }

    if (nvme_read(first_device, verify, device_count) != 0) {
        goto done;
    }
    for (uint32_t index = 0; index < device_bytes; ++index) {
        uint8_t expected;

        if (index >= span_offset && index < span_offset + logical_bytes) {
            expected = span[index - span_offset];
        } else {
            expected = canary[index];
        }
        if (verify[index] != expected) {
            goto done;
        }
    }

    if (nvme_write(first_device, original, device_count) != 0) {
        goto done;
    }
    restore_needed = 0;
    rc = 0;

done:
    if (restore_needed != 0 && have_original != 0) {
        (void)nvme_write(first_device, original, device_count);
    }
    if (original_phys != 0) {
        nvme_free_bytes(original_phys, device_bytes);
    }
    if (canary_phys != 0) {
        nvme_free_bytes(canary_phys, device_bytes);
    }
    if (verify_phys != 0) {
        nvme_free_bytes(verify_phys, device_bytes);
    }
    if (span_phys != 0) {
        nvme_free_bytes(span_phys, logical_bytes);
    }
    if (result_phys != 0) {
        nvme_free_bytes(result_phys, logical_bytes);
    }

    if (rc == 0) {
        serial_puts("RBOS_L4_NVME_BLOCK_CROSS_OK BYTES=");
        serial_write_hex((uint64_t)logical_bytes);
        serial_puts(" SECTOR=");
        serial_write_hex(device_sector);
        serial_puts("\n");
    }
    return rc;
}

static int nvme_identify_prefix(const uint8_t *identify, const char *prefix)
{
    uint32_t index = 0;

    while (prefix[index] != 0) {
        if (identify[4u + index] != (uint8_t)prefix[index]) {
            return 0;
        }
        index++;
    }

    return 1;
}

static void nvme_detect_fault_mode(const uint8_t *identify)
{
    nvme.fault_mode = NVME_FAULT_NONE;
    if (nvme_identify_prefix(identify, "FAULTDEPTH") != 0) {
        nvme.fault_mode = NVME_FAULT_DEPTH;
    } else if (nvme_identify_prefix(identify, "FAULTABORT") != 0) {
        nvme.fault_mode = NVME_FAULT_ABORT;
    } else if (nvme_identify_prefix(identify, "FAULTPROBE") != 0) {
        nvme.fault_mode = NVME_FAULT_PROBE;
    }
}

int nvme_selftest(void)
{
    uint8_t *identify = 0;
    uint8_t *namespace_data = 0;
    uint8_t *write_buffer = 0;
    uint8_t *read_buffer = 0;
    uint8_t *backup_buffer = 0;
    uint64_t identify_phys = 0;
    uint64_t namespace_phys = 0;
    uint64_t write_phys = 0;
    uint64_t read_phys = 0;
    uint64_t backup_phys = 0;
    struct nvme_command command;
    uint32_t result = 0;
    uint64_t nsze = 0;
    uint32_t blocks = 0;
    uint32_t transfer_bytes = 0;
    uint64_t scratch_lba = 0;
    uint32_t checksum_write = 0;
    uint32_t checksum_read = 0;
    uint16_t io_size = 0;
    uint64_t max_entries = 0;
    uint32_t depth = 0;
    uint32_t scratch_blocks = 0;
    uint32_t namespace_count = 0;
    uint8_t mdts = 0;
    uint64_t frames_queue_before = 0;
    uint64_t frames_before = 0;
    uint64_t failure_submit_count = 0;
    int depth_fits = 1;
    int backup_saved = 0;
    int queue_unclean = 0;
    int failure_submit_valid = 0;
    int failure = 0;
    const char *stage = "unknown";
    int status = -1;

    if (nvme.ready == 0) {
        return nvme_fail("not_ready");
    }

    if (nvme_selftest_limits() != 0 || nvme_selftest_lba_formats() != 0 ||
        nvme_selftest_nlb_limits() != 0) {
        stage = "driver_synthetic";
        goto fail;
    }

    identify_phys = nvme_alloc_page();
    namespace_phys = nvme_alloc_page();
    if (identify_phys == 0 || namespace_phys == 0) {
        stage = "allocation";
        goto fail;
    }

    identify = (uint8_t *)(uintptr_t)identify_phys;
    namespace_data = (uint8_t *)(uintptr_t)namespace_phys;

    memset(&command, 0, sizeof(command));
    command.cdw0 = NVME_OP_ADMIN_IDENTIFY;
    command.prp1 = identify_phys;
    command.cdw10 = NVME_IDENTIFY_CONTROLLER;
    if (nvme_admin_command(&command, &result) != 0) {
        stage = "identify_controller";
        goto fail;
    }

    nvme_detect_fault_mode(identify);
    if (nvme.fault_mode == NVME_FAULT_ABORT) {
        if (nvme_selftest_abort_fatal() != 0) {
            stage = "abort_fatal";
            failure = 1;
            goto fail;
        }
        failure_submit_count = nvme.submit_count;
        failure_submit_valid = 1;
        stage = "abort_fatal";
        failure = 1;
        goto fail;
    }
    if (nvme.fault_mode == NVME_FAULT_PROBE) {
        nvme_free_bytes(identify_phys, nvme.page_size);
        identify_phys = 0;
        nvme_free_bytes(namespace_phys, nvme.page_size);
        namespace_phys = 0;
        (void)nvme_probe_fail();
        stage = "probe_fault";
        failure = 1;
        goto fail;
    }

    namespace_count = nvme_read_le32(identify + NVME_IDENTIFY_NN_OFFSET);
    if (namespace_count == 0) {
        stage = "no_namespace";
        goto fail;
    }
    nvme.namespace_count = namespace_count;

    memset(namespace_data, 0, (size_t)PMM_PAGE_SIZE);
    memset(&command, 0, sizeof(command));
    command.cdw0 = NVME_OP_ADMIN_IDENTIFY;
    command.nsid = 0;
    command.prp1 = namespace_phys;
    command.cdw10 = NVME_IDENTIFY_NSID_LIST;
    if (nvme_admin_command(&command, &result) != 0) {
        stage = "identify_namespaces";
        goto fail;
    }

    nvme.nsid = 0;
    for (uint32_t index = 0; index < (PMM_PAGE_SIZE / sizeof(uint32_t));
         ++index) {
        uint32_t candidate =
            nvme_read_le32(namespace_data + index * sizeof(uint32_t));

        if (candidate != 0) {
            nvme.nsid = candidate;
            break;
        }
    }
    if (nvme.nsid == 0) {
        stage = "no_namespace";
        goto fail;
    }

    memset(namespace_data, 0, (size_t)PMM_PAGE_SIZE);
    memset(&command, 0, sizeof(command));
    command.cdw0 = NVME_OP_ADMIN_IDENTIFY;
    command.nsid = nvme.nsid;
    command.prp1 = namespace_phys;
    command.cdw10 = NVME_IDENTIFY_NAMESPACE;
    if (nvme_admin_command(&command, &result) != 0) {
        stage = "identify_namespace";
        goto fail;
    }

    nsze = (uint64_t)nvme_read_le32(namespace_data) |
           ((uint64_t)nvme_read_le32(namespace_data + 4u) << 32);

    if (nvme_parse_lba_format(namespace_data, &nvme.sector_size) != 0) {
        stage = "lba_format";
        goto fail;
    }

    if (nsze == 0) {
        stage = "namespace_empty";
        goto fail;
    }

    nvme.capacity = nsze;

    mdts = identify[NVME_IDENTIFY_MDTS_OFFSET];
    nvme.max_transfer =
        (uint32_t)nvme_max_bytes_for_mdts(mdts, nvme.page_size);
    nvme.max_transfer_blocks = nvme_clamp_transfer_blocks(
        (uint64_t)nvme.max_transfer / nvme.sector_size);
    nvme.max_transfer = (uint32_t)((uint64_t)nvme.max_transfer_blocks *
                                   nvme.sector_size);
    if (nvme.max_transfer_blocks == 0) {
        stage = "mdts";
        goto fail;
    }

    serial_puts("RBOS_L4_NVME_MDTS_OK MDTS=");
    serial_write_hex(mdts);
    serial_puts(" MAX_BYTES=");
    serial_write_hex(nvme.max_transfer);
    serial_puts("\n");

    max_entries = (nvme.cap & NVME_CAP_MQES_MASK) + 1u;
    io_size = (uint16_t)(max_entries < NVME_IO_QUEUE_SIZE
                             ? max_entries
                             : NVME_IO_QUEUE_SIZE);
    frames_queue_before = pmm_free_frames();
    if (io_size < 2u || nvme_create_io_queues(io_size) != 0) {
        stage = "io_queue";
        goto fail;
    }
    {
        uint64_t page_frames = (uint64_t)nvme.page_size / PMM_PAGE_SIZE;
        uint64_t expected_frames =
            (uint64_t)nvme.io_queue_count * 2ULL * page_frames;
        uint64_t frames_after = pmm_free_frames();

        if (frames_queue_before < frames_after ||
            frames_queue_before - frames_after != expected_frames) {
            stage = "queue_frames";
            goto fail;
        }
    }

    serial_puts("RBOS_L4_NVME_QUEUES_OK QUEUES=");
    serial_write_hex(nvme.io_queue_count);
    serial_puts(" QSIZE=");
    serial_write_hex(io_size);
    serial_puts("\n");

    if (nvme_selftest_queue_cleanup() != 0) {
        stage = "queue_cleanup";
        goto fail;
    }

    frames_before = pmm_free_frames();

    depth = NVME_QUEUE_DEPTH;
    if (nvme.io[0].size < depth) {
        depth = nvme.io[0].size;
    }
    if (depth == 0) {
        stage = "queue_depth";
        goto fail;
    }

    blocks = (16u * 1024u) / nvme.sector_size;
    if (blocks == 0) {
        blocks = 1;
    }
    if ((uint64_t)blocks > nsze) {
        blocks = (uint32_t)nsze;
    }
    transfer_bytes = blocks * nvme.sector_size;

    scratch_blocks = blocks + depth;
    if ((uint64_t)scratch_blocks > nsze) {
        depth_fits = 0;
        scratch_blocks = blocks;
    }

    scratch_lba = 0;
    if (nsze > (uint64_t)blocks * 4u) {
        scratch_lba = (nsze / 2u) - ((uint64_t)blocks / 2u);
    }
    if (scratch_lba + scratch_blocks > nsze) {
        scratch_lba = 0;
    }

    write_phys = nvme_alloc_aligned_bytes(transfer_bytes, nvme.page_size);
    read_phys = nvme_alloc_aligned_bytes(transfer_bytes, nvme.page_size);
    backup_phys = nvme_alloc_aligned_bytes(scratch_blocks * nvme.sector_size,
                                           nvme.page_size);
    if (write_phys == 0 || read_phys == 0 || backup_phys == 0) {
        stage = "transfer_buffers";
        goto fail;
    }

    write_buffer = (uint8_t *)(uintptr_t)write_phys;
    read_buffer = (uint8_t *)(uintptr_t)read_phys;
    backup_buffer = (uint8_t *)(uintptr_t)backup_phys;

    for (uint32_t index = 0; index < transfer_bytes; ++index) {
        write_buffer[index] =
            (uint8_t)((index * 29u + (uint32_t)scratch_lba * 7u + 0xA5u) &
                      0xFFu);
        read_buffer[index] = 0;
    }
    checksum_write = nvme_checksum(write_buffer, transfer_bytes);

    if (nvme_read(scratch_lba, backup_buffer, scratch_blocks) != 0) {
        stage = "scratch_backup";
        goto fail;
    }
    backup_saved = 1;

    if (nvme_write(scratch_lba, write_buffer, blocks) != 0) {
        stage = "write";
        failure = 1;
    }
    if (failure == 0 && nvme_read(scratch_lba, read_buffer, blocks) != 0) {
        stage = "read";
        failure = 1;
    }
    if (failure == 0) {
        checksum_read = nvme_checksum(read_buffer, transfer_bytes);
        if (memcmp(write_buffer, read_buffer, transfer_bytes) != 0 ||
            checksum_write != checksum_read) {
            serial_puts("RBOS_L4_NVME_FAIL checksum expected=");
            serial_write_hex(checksum_write);
            serial_puts(" actual=");
            serial_write_hex(checksum_read);
            serial_puts("\n");
            stage = "checksum";
            failure = 1;
        } else {
            serial_puts("RBOS_L4_NVME_READWRITE_OK BLOCKS=");
            serial_write_hex(blocks);
            serial_puts(" LBA=");
            serial_write_hex(scratch_lba);
            serial_puts(" CHECKSUM=");
            serial_write_hex(checksum_read);
            serial_puts("\n");
        }
    }
    if (failure == 0) {
        nvme.usable = 1;
        if (nvme_selftest_block_unaligned(scratch_lba, scratch_blocks) != 0) {
            stage = "block_unaligned";
            failure = 1;
        }
    }
    if (failure == 0) {
        if (nvme_selftest_block_subpage(scratch_lba, scratch_blocks) != 0) {
            stage = "block_subpage";
            failure = 1;
        }
    }
    if (failure == 0) {
        if (nvme_selftest_block_cross_sector(scratch_lba,
                                             scratch_blocks) != 0) {
            stage = "block_cross";
            failure = 1;
        }
    }
    if (failure == 0) {
        uint8_t *straddle =
            (uint8_t *)(uintptr_t)(read_phys + (PMM_PAGE_SIZE - 256u));

        if (nvme_read(scratch_lba, straddle, 1) >= 0 ||
            nvme_write(scratch_lba, straddle, 1) >= 0) {
            stage = "alignment";
            failure = 1;
        } else {
            serial_puts("RBOS_L4_NVME_ALIGN_OK REJECT=1\n");
        }
    }
    if (failure == 0 && depth_fits != 0) {
        int depth_status =
            nvme_queue_depth_test(scratch_lba + blocks, blocks);

        if (depth_status != 0) {
            stage = "queue_depth";
            failure = 1;
            if (depth_status == -2) {
                queue_unclean = 1;
                failure_submit_count = nvme.submit_count;
                failure_submit_valid = 1;
            }
        }
    }

    if (backup_saved != 0) {
        if (queue_unclean != 0 || nvme.io_quarantined != 0) {
            serial_puts("RBOS_L4_NVME_RESTORE_SKIP DIRTY=1\n");
        } else {
            if (nvme_write(scratch_lba, backup_buffer, scratch_blocks) != 0) {
                if (failure == 0) {
                    stage = "scratch_restore";
                }
                failure = 1;
            }
            if (nvme_flush() != 0) {
                if (failure == 0) {
                    stage = "flush";
                }
                failure = 1;
            }
        }
    }

    if (failure != 0) {
        goto fail;
    }
    if (depth_fits == 0) {
        serial_puts("RBOS_L4_NVME_QUEUE_DEPTH_SKIP CAPACITY=");
        serial_write_hex(nsze);
        serial_puts(" BLOCKS=");
        serial_write_hex(blocks);
        serial_puts(" DEPTH=");
        serial_write_hex(depth);
        serial_puts("\n");
    }

    serial_puts("RBOS_L4_NVME_FLUSH_OK\n");

    if (nvme_read(nsze, read_buffer, 1) >= 0 ||
        nvme_read(nsze - 1u, read_buffer, 2) >= 0 ||
        nvme_read(0xFFFFFFFFFFFFFFFFULL, read_buffer, 1) >= 0 ||
        nvme_read(0, read_buffer, 0) >= 0 ||
        nvme_read(0, (void *)0, 1) >= 0 ||
        nvme_write(nsze, write_buffer, 1) >= 0 ||
        nvme_write(nsze - 1u, write_buffer, 2) >= 0 ||
        nvme_write(0, write_buffer, 0) >= 0 ||
        nvme_write(0, (const void *)0, 1) >= 0 ||
        nvme_write(0, (const void *)0, 0) >= 0 ||
        nvme_read(nsze - 1u, read_buffer, 1) != 0 ||
        nvme_flush() != 0) {
        stage = "bounds";
        goto fail;
    }
    serial_puts("RBOS_L4_NVME_BOUNDS_OK\n");

    serial_puts("RBOS_L4_NVME_OK MODEL=");
    nvme_print_field(identify, 24u, 40u);
    serial_puts(" SERIAL=");
    nvme_print_field(identify, 4u, 20u);
    serial_puts(" NSZE=");
    serial_write_hex(nsze);
    serial_puts(" SECTOR=");
    serial_write_hex(nvme.sector_size);
    serial_puts(" LBA0_CHECKSUM=");
    serial_write_hex(checksum_read);
    serial_puts(" VS=");
    serial_write_hex(nvme_read32(NVME_REG_VS));
    serial_puts(" NSID=");
    serial_write_hex(nvme.nsid);
    serial_puts(" NN=");
    serial_write_hex(nvme.namespace_count);
    serial_puts(" QUEUES=");
    serial_write_hex(nvme.io_queue_count);
    serial_puts(" DEPTH=");
    serial_write_hex(depth);
    serial_puts(" MAX_XFER=");
    serial_write_hex(nvme.max_transfer);
    serial_puts("\n");

    status = 0;

fail:
    if (status != 0) {
        (void)nvme_fail(stage);
    }
    if (write_phys != 0) {
        nvme_free_bytes(write_phys, transfer_bytes);
    }
    if (read_phys != 0) {
        nvme_free_bytes(read_phys, transfer_bytes);
    }
    if (backup_phys != 0) {
        nvme_free_bytes(backup_phys, scratch_blocks * nvme.sector_size);
    }

    if (status == 0) {
        if (pmm_free_frames() != frames_before) {
            stage = "frame_leak";
            status = -1;
            (void)nvme_fail(stage);
        } else {
            serial_puts("RBOS_L4_NVME_LEAK_OK\n");
        }
    }
    if (identify_phys != 0) {
        nvme_free_bytes(identify_phys, nvme.page_size);
    }
    if (namespace_phys != 0) {
        nvme_free_bytes(namespace_phys, nvme.page_size);
    }
    if (status == 0) {
        if (nvme_selftest_prp_fragmentation() != 0) {
            stage = "prp_fragmentation";
            status = -1;
            (void)nvme_fail(stage);
        }
    }

    if (status == 0) {
        nvme.usable = 1;
    } else {
        nvme.usable = 0;
        nvme_teardown();
        if (nvme.frames_baseline_valid != 0 &&
            pmm_free_frames() == nvme.frames_baseline) {
            serial_puts("RBOS_L4_NVME_CLEANUP_OK\n");
        } else {
            serial_puts("RBOS_L4_NVME_CLEANUP_FAIL\n");
        }
        if (failure_submit_valid != 0) {
            if (nvme.submit_count == failure_submit_count) {
                serial_puts("RBOS_L4_NVME_NO_POST_FAIL_IO_OK\n");
            } else {
                serial_puts("RBOS_L4_NVME_NO_POST_FAIL_IO_FAIL\n");
            }
        }
    }

    return status;
}
