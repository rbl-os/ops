# Redblue Sovereign OS (`rbos`)

The sovereign operating system simulator, kernel, and desktop workspace for the **Redblue** programming language.

## Two-Tier Architecture (`FUTURE_ROADMAP_AND_DEFERRED.md` §§5.2, 11.2, 28.2)
- **Tier 1 (OS Simulator & Microkernel Workbench — Pure Redblue)**:
  CPU emulator, simulated MMU/paging/arenas, TCB preemptive scheduler, VirtIO ring devices, VFS/RAMFS/TarFS/DevFS, and interactive `sh` workspace under `sim/`.
- **Tier 2 (Bare-Metal 6-Layer Kernel & Headless QEMU Pipeline)**:
  1. `kernel/boot/`, `kernel/arch/x86_64/`: Multiboot2 stub, GDT, IDT & COM1 serial console.
  2. `kernel/mem/`: Physical frame allocator, 4KB virtual paging & per-fiber bump arenas.
  3. `kernel/sched/`: Preemptive fiber scheduler, TCB & timer interrupts.
  4. `kernel/drivers/`: VirtIO-Block, Net, Input, GPU, ACPI & NVMe drivers.
  5. `fs/`: VFS, RAMFS, TarFS, DevFS & SimpleFS.
  6. `userland/`, `desktop/`: Sovereign `init`, `sh` & framebuffer window manager.
