#include "sysfs.h"

#include "block.h"
#include "heap.h"
#include "kobjfs.h"
#include "memmap.h"
#include "pci.h"
#include "pmm.h"
#include "smp.h"

#define SYSFS_MAX_PCI 48u
#define SYSFS_CPU_FIELDS 7u
#define SYSFS_PCI_FIELDS 9u
#define SYSFS_MEM_FIELDS 7u
#define SYSFS_BLOCK_FIELDS 3u

enum sysfs_cpu_field {
    SYSFS_CPU_ONLINE = 0,
    SYSFS_CPU_APIC_ID,
    SYSFS_CPU_ACTUAL_APIC_ID,
    SYSFS_CPU_APIC_VERSION,
    SYSFS_CPU_BSP,
    SYSFS_CPU_IPI_COUNT,
    SYSFS_CPU_TIMER_TICKS
};

enum sysfs_mem_field {
    SYSFS_MEM_TOTAL_FRAMES = 0,
    SYSFS_MEM_FREE_FRAMES,
    SYSFS_MEM_USED_FRAMES,
    SYSFS_MEM_HEAP_FREE,
    SYSFS_MEM_HEAP_USED,
    SYSFS_MEM_HEAP_PEAK,
    SYSFS_MEM_REGIONS
};

enum sysfs_pci_field {
    SYSFS_PCI_VENDOR = 0,
    SYSFS_PCI_DEVICE,
    SYSFS_PCI_CLASS,
    SYSFS_PCI_SUBCLASS,
    SYSFS_PCI_PROG_IF,
    SYSFS_PCI_REVISION,
    SYSFS_PCI_IRQ,
    SYSFS_PCI_SUBSYSTEM_VENDOR,
    SYSFS_PCI_SUBSYSTEM_DEVICE
};

enum sysfs_block_field {
    SYSFS_BLOCK_CAPACITY = 0,
    SYSFS_BLOCK_SECTOR_SIZE,
    SYSFS_BLOCK_READY
};

struct sysfs_cpu_attr {
    uint32_t cpu;
    uint32_t field;
};

struct sysfs_mem_attr {
    uint32_t field;
};

struct sysfs_pci_attr {
    uint32_t device;
    uint32_t field;
};

struct sysfs_block_attr {
    uint32_t field;
};

static struct pci_device sysfs_pci[SYSFS_MAX_PCI];
static uint32_t sysfs_pci_count;
static struct sysfs_cpu_attr sysfs_cpu_attrs[SMP_MAX_CPUS][SYSFS_CPU_FIELDS];
static struct sysfs_mem_attr sysfs_mem_attrs[SYSFS_MEM_FIELDS];
static struct sysfs_pci_attr sysfs_pci_attrs[SYSFS_MAX_PCI][SYSFS_PCI_FIELDS];
static struct sysfs_block_attr sysfs_block_attrs[SYSFS_BLOCK_FIELDS];

static void make_name(struct kobjfs_buf *buf, char *name, uint32_t capacity)
{
    if (buf->overflow != 0 || buf->length >= capacity) {
        name[0] = '\0';
        return;
    }

    name[buf->length] = '\0';
}

static void make_indexed_name(char *name, uint32_t capacity, const char *prefix,
                              uint64_t value)
{
    struct kobjfs_buf buf;

    kobjfs_buf_init(&buf, name, capacity - 1u);
    kobjfs_buf_puts(&buf, prefix);
    kobjfs_buf_dec(&buf, value);
    make_name(&buf, name, capacity);
}

static void make_pci_name(char *name, uint32_t capacity,
                          const struct pci_device *device)
{
    struct kobjfs_buf buf;

    kobjfs_buf_init(&buf, name, capacity - 1u);
    kobjfs_buf_puts(&buf, "pci");
    kobjfs_buf_hex(&buf, device->bus);
    kobjfs_buf_putc(&buf, ':');
    kobjfs_buf_hex(&buf, device->slot);
    kobjfs_buf_putc(&buf, '.');
    kobjfs_buf_hex(&buf, device->function);
    make_name(&buf, name, capacity);
}

static int render_cpu_attr(void *arg, struct kobjfs_buf *out)
{
    const struct sysfs_cpu_attr *attr = (const struct sysfs_cpu_attr *)arg;
    const struct smp_cpu *cpu;
    uint64_t value = 0;

    if (attr == 0) {
        return -1;
    }

    cpu = smp_get_cpu(attr->cpu);
    switch (attr->field) {
    case SYSFS_CPU_ONLINE:
        value = cpu != 0 ? cpu->online : 0u;
        break;
    case SYSFS_CPU_APIC_ID:
        value = cpu != 0 ? cpu->apic_id : 0u;
        break;
    case SYSFS_CPU_ACTUAL_APIC_ID:
        value = cpu != 0 ? cpu->actual_apic_id : 0u;
        break;
    case SYSFS_CPU_APIC_VERSION:
        value = cpu != 0 ? cpu->apic_version : 0u;
        break;
    case SYSFS_CPU_BSP:
        value = cpu != 0 ? cpu->bsp : 0u;
        break;
    case SYSFS_CPU_IPI_COUNT:
        value = cpu != 0 ? cpu->ipi_count : 0u;
        break;
    case SYSFS_CPU_TIMER_TICKS:
        value = cpu != 0 ? cpu->timer_ticks : 0u;
        break;
    default:
        return -1;
    }

    kobjfs_buf_dec(out, value);
    kobjfs_buf_putc(out, '\n');

    return 0;
}

static int render_mem_attr(void *arg, struct kobjfs_buf *out)
{
    const struct sysfs_mem_attr *attr = (const struct sysfs_mem_attr *)arg;
    const struct memmap_info *memmap;
    uint64_t value = 0;

    if (attr == 0) {
        return -1;
    }

    switch (attr->field) {
    case SYSFS_MEM_TOTAL_FRAMES:
        value = pmm_total_frames();
        break;
    case SYSFS_MEM_FREE_FRAMES:
        value = pmm_free_frames();
        break;
    case SYSFS_MEM_USED_FRAMES:
        value = pmm_used_frames();
        break;
    case SYSFS_MEM_HEAP_FREE:
        value = heap_free_space();
        break;
    case SYSFS_MEM_HEAP_USED:
        value = heap_used_bytes();
        break;
    case SYSFS_MEM_HEAP_PEAK:
        value = heap_peak_bytes();
        break;
    case SYSFS_MEM_REGIONS:
        memmap = memmap_get();
        value = memmap != 0 ? memmap->available_count : 0u;
        break;
    default:
        return -1;
    }

    kobjfs_buf_dec(out, value);
    kobjfs_buf_putc(out, '\n');

    return 0;
}

static int render_pci_attr(void *arg, struct kobjfs_buf *out)
{
    const struct sysfs_pci_attr *attr = (const struct sysfs_pci_attr *)arg;
    const struct pci_device *device;
    uint64_t value = 0;

    if (attr == 0 || attr->device >= sysfs_pci_count) {
        return -1;
    }

    device = &sysfs_pci[attr->device];
    switch (attr->field) {
    case SYSFS_PCI_VENDOR:
        value = device->vendor_id;
        break;
    case SYSFS_PCI_DEVICE:
        value = device->device_id;
        break;
    case SYSFS_PCI_CLASS:
        value = device->class_code;
        break;
    case SYSFS_PCI_SUBCLASS:
        value = device->subclass;
        break;
    case SYSFS_PCI_PROG_IF:
        value = device->prog_if;
        break;
    case SYSFS_PCI_REVISION:
        value = device->revision;
        break;
    case SYSFS_PCI_IRQ:
        value = device->irq_line;
        break;
    case SYSFS_PCI_SUBSYSTEM_VENDOR:
        value = device->subsystem_vendor;
        break;
    case SYSFS_PCI_SUBSYSTEM_DEVICE:
        value = device->subsystem_device;
        break;
    default:
        return -1;
    }

    kobjfs_buf_dec(out, value);
    kobjfs_buf_putc(out, '\n');

    return 0;
}

static int render_pci_count(void *arg, struct kobjfs_buf *out)
{
    (void)arg;

    kobjfs_buf_dec(out, sysfs_pci_count);
    kobjfs_buf_putc(out, '\n');

    return 0;
}

static int render_block_attr(void *arg, struct kobjfs_buf *out)
{
    const struct sysfs_block_attr *attr = (const struct sysfs_block_attr *)arg;
    uint64_t value = 0;

    if (attr == 0) {
        return -1;
    }

    switch (attr->field) {
    case SYSFS_BLOCK_CAPACITY:
        value = block_capacity();
        break;
    case SYSFS_BLOCK_SECTOR_SIZE:
        value = block_device_sector_size();
        break;
    case SYSFS_BLOCK_READY:
        value = block_ready() != 0 ? 1u : 0u;
        break;
    default:
        return -1;
    }

    kobjfs_buf_dec(out, value);
    kobjfs_buf_putc(out, '\n');

    return 0;
}

static int render_block_backend(void *arg, struct kobjfs_buf *out)
{
    (void)arg;

    kobjfs_buf_puts(out, block_ready() != 0 ? block_backend() : "none");
    kobjfs_buf_putc(out, '\n');

    return 0;
}

static int add_cpu_tree(struct vfs_node *root)
{
    static const char *names[SYSFS_CPU_FIELDS] = {
        "online", "apic_id", "actual_apic_id", "apic_version",
        "bsp", "ipi_count", "timer_ticks"
    };
    struct vfs_node *cpu_root = kobjfs_add_dir(root, "cpu");
    uint32_t count = smp_cpu_count();

    if (cpu_root == 0) {
        return -1;
    }
    if (count == 0) {
        count = 1;
    }

    for (uint32_t cpu = 0; cpu < count && cpu < SMP_MAX_CPUS; ++cpu) {
        char name[16];
        struct vfs_node *dir;

        make_indexed_name(name, sizeof(name), "cpu", cpu);
        dir = kobjfs_add_dir(cpu_root, name);
        if (dir == 0) {
            return -1;
        }

        for (uint32_t field = 0; field < SYSFS_CPU_FIELDS; ++field) {
            sysfs_cpu_attrs[cpu][field].cpu = cpu;
            sysfs_cpu_attrs[cpu][field].field = field;
            if (kobjfs_add_file(dir, names[field], render_cpu_attr,
                                &sysfs_cpu_attrs[cpu][field]) == 0) {
                return -1;
            }
        }
    }

    return 0;
}

static int add_memory_tree(struct vfs_node *root)
{
    static const char *names[SYSFS_MEM_FIELDS] = {
        "total_frames", "free_frames", "used_frames",
        "heap_free", "heap_used", "heap_peak", "regions"
    };
    struct vfs_node *dir = kobjfs_add_dir(root, "memory");

    if (dir == 0) {
        return -1;
    }

    for (uint32_t field = 0; field < SYSFS_MEM_FIELDS; ++field) {
        sysfs_mem_attrs[field].field = field;
        if (kobjfs_add_file(dir, names[field], render_mem_attr,
                            &sysfs_mem_attrs[field]) == 0) {
            return -1;
        }
    }

    return 0;
}

static int add_pci_tree(struct vfs_node *root)
{
    static const char *names[SYSFS_PCI_FIELDS] = {
        "vendor", "device", "class", "subclass", "prog_if",
        "revision", "irq", "subsystem_vendor", "subsystem_device"
    };
    struct vfs_node *dir = kobjfs_add_dir(root, "devices");

    if (dir == 0) {
        return -1;
    }

    sysfs_pci_count = (uint32_t)pci_enumerate(sysfs_pci, (int)SYSFS_MAX_PCI);

    if (kobjfs_add_file(dir, "count", render_pci_count, 0) == 0) {
        return -1;
    }

    for (uint32_t index = 0; index < sysfs_pci_count; ++index) {
        char name[32];
        struct vfs_node *device_dir;

        make_pci_name(name, sizeof(name), &sysfs_pci[index]);
        device_dir = kobjfs_add_dir(dir, name);
        if (device_dir == 0) {
            return -1;
        }

        for (uint32_t field = 0; field < SYSFS_PCI_FIELDS; ++field) {
            sysfs_pci_attrs[index][field].device = index;
            sysfs_pci_attrs[index][field].field = field;
            if (kobjfs_add_file(device_dir, names[field], render_pci_attr,
                                &sysfs_pci_attrs[index][field]) == 0) {
                return -1;
            }
        }
    }

    return 0;
}

static int add_block_tree(struct vfs_node *root)
{
    struct vfs_node *block_root = kobjfs_add_dir(root, "block");
    struct vfs_node *device;
    static const char *names[SYSFS_BLOCK_FIELDS] = {
        "capacity", "sector_size", "ready"
    };

    if (block_root == 0) {
        return -1;
    }
    if (block_ready() == 0) {
        return 0;
    }

    device = kobjfs_add_dir(block_root, "rbd0");
    if (device == 0) {
        return -1;
    }

    if (kobjfs_add_file(device, "backend", render_block_backend, 0) == 0) {
        return -1;
    }

    for (uint32_t field = 0; field < SYSFS_BLOCK_FIELDS; ++field) {
        sysfs_block_attrs[field].field = field;
        if (kobjfs_add_file(device, names[field], render_block_attr,
                            &sysfs_block_attrs[field]) == 0) {
            return -1;
        }
    }

    return 0;
}

const struct vfs_ops *sysfs_ops(void)
{
    return kobjfs_file_ops();
}

struct vfs_node *sysfs_create(void)
{
    struct vfs_node *root = kobjfs_create_root();

    if (root == 0) {
        return 0;
    }

    if (add_cpu_tree(root) != 0 ||
        add_memory_tree(root) != 0 ||
        add_pci_tree(root) != 0 ||
        add_block_tree(root) != 0) {
        return 0;
    }

    return root;
}

uint32_t sysfs_pci_device_count(void)
{
    return sysfs_pci_count;
}
