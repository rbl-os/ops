#include "procfs.h"

#include "heap.h"
#include "irq_timer.h"
#include "kobjfs.h"
#include "memmap.h"
#include "pmm.h"
#include "smp.h"

static int render_cpuinfo(void *arg, struct kobjfs_buf *out)
{
    uint32_t count = smp_cpu_count();

    (void)arg;

    if (count == 0) {
        count = 1;
    }

    kobjfs_buf_puts(out, "cpu_count\t: ");
    kobjfs_buf_dec(out, count);
    kobjfs_buf_putc(out, '\n');

    for (uint32_t index = 0; index < count; ++index) {
        const struct smp_cpu *cpu = smp_get_cpu(index);

        kobjfs_buf_puts(out, "\nprocessor\t: ");
        kobjfs_buf_dec(out, index);
        kobjfs_buf_puts(out, "\nmodel name\t: Redblue Virtual CPU\n");
        kobjfs_buf_puts(out, "apic_id\t\t: ");
        kobjfs_buf_dec(out, cpu != 0 ? cpu->apic_id : 0u);
        kobjfs_buf_puts(out, "\nactual_apic_id\t: ");
        kobjfs_buf_dec(out, cpu != 0 ? cpu->actual_apic_id : 0u);
        kobjfs_buf_puts(out, "\napic_version\t: ");
        kobjfs_buf_dec(out, cpu != 0 ? cpu->apic_version : 0u);
        kobjfs_buf_puts(out, "\nbsp\t\t: ");
        kobjfs_buf_dec(out, cpu != 0 ? cpu->bsp : 0u);
        kobjfs_buf_puts(out, "\nonline\t\t: ");
        kobjfs_buf_dec(out, cpu != 0 ? cpu->online : 0u);
        kobjfs_buf_puts(out, "\nipi_count\t: ");
        kobjfs_buf_dec(out, cpu != 0 ? cpu->ipi_count : 0u);
        kobjfs_buf_puts(out, "\ntimer_ticks\t: ");
        kobjfs_buf_dec(out, cpu != 0 ? cpu->timer_ticks : 0u);
        kobjfs_buf_putc(out, '\n');
    }

    return 0;
}

static int render_meminfo(void *arg, struct kobjfs_buf *out)
{
    const struct memmap_info *memmap = memmap_get();
    uint64_t page_size = PMM_PAGE_SIZE;
    uint64_t total = pmm_total_frames();
    uint64_t free_frames = pmm_free_frames();
    uint64_t used = pmm_used_frames();

    (void)arg;

    kobjfs_buf_puts(out, "MemTotal: ");
    kobjfs_buf_dec(out, total * page_size / 1024u);
    kobjfs_buf_puts(out, " kB\nMemFree: ");
    kobjfs_buf_dec(out, free_frames * page_size / 1024u);
    kobjfs_buf_puts(out, " kB\nMemUsed: ");
    kobjfs_buf_dec(out, used * page_size / 1024u);
    kobjfs_buf_puts(out, " kB\nMemTotalBytes: ");
    kobjfs_buf_dec(out, total * page_size);
    kobjfs_buf_puts(out, "\nPhysTotalFrames: ");
    kobjfs_buf_dec(out, total);
    kobjfs_buf_puts(out, "\nPhysFreeFrames: ");
    kobjfs_buf_dec(out, free_frames);
    kobjfs_buf_puts(out, "\nPhysUsedFrames: ");
    kobjfs_buf_dec(out, used);
    kobjfs_buf_puts(out, "\nMemMapRegions: ");
    kobjfs_buf_dec(out, memmap != 0 ? memmap->available_count : 0u);
    kobjfs_buf_puts(out, "\nHeapFree: ");
    kobjfs_buf_dec(out, heap_free_space());
    kobjfs_buf_puts(out, " bytes\nHeapUsed: ");
    kobjfs_buf_dec(out, heap_used_bytes());
    kobjfs_buf_puts(out, " bytes\nHeapPeak: ");
    kobjfs_buf_dec(out, heap_peak_bytes());
    kobjfs_buf_puts(out, " bytes\n");

    return 0;
}

static int render_uptime(void *arg, struct kobjfs_buf *out)
{
    uint64_t ticks = irq_timer_ticks();
    uint64_t seconds;
    uint64_t millis;

    (void)arg;

    seconds = ticks / IRQ_TIMER_HZ;
    millis = (ticks % IRQ_TIMER_HZ) * (1000u / IRQ_TIMER_HZ);

    kobjfs_buf_dec(out, seconds);
    kobjfs_buf_putc(out, '.');
    if (millis < 100u) {
        kobjfs_buf_putc(out, '0');
    }
    if (millis < 10u) {
        kobjfs_buf_putc(out, '0');
    }
    kobjfs_buf_dec(out, millis);
    kobjfs_buf_puts(out, " seconds\nTicks: ");
    kobjfs_buf_dec(out, ticks);
    kobjfs_buf_puts(out, "\nTickHz: ");
    kobjfs_buf_dec(out, IRQ_TIMER_HZ);
    kobjfs_buf_putc(out, '\n');

    return 0;
}

static int render_version(void *arg, struct kobjfs_buf *out)
{
    (void)arg;

    kobjfs_buf_puts(out, "Redblue Sovereign OS rbos-023 procfs-sysfs\n");
    kobjfs_buf_puts(out, "Kernel object filesystem layer 5\n");

    return 0;
}

const struct vfs_ops *procfs_ops(void)
{
    return kobjfs_file_ops();
}

struct vfs_node *procfs_create(void)
{
    struct vfs_node *root = kobjfs_create_root();

    if (root == 0) {
        return 0;
    }

    if (kobjfs_add_file(root, "cpuinfo", render_cpuinfo, 0) == 0 ||
        kobjfs_add_file(root, "meminfo", render_meminfo, 0) == 0 ||
        kobjfs_add_file(root, "uptime", render_uptime, 0) == 0 ||
        kobjfs_add_file(root, "version", render_version, 0) == 0) {
        return 0;
    }

    return root;
}
