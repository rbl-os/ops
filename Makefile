.PHONY: all sim-test iso run-headless run test-headless test-gdt-tss-headless test-mem-headless test-mmap-demand-headless test-posix-signals-headless test-futex-wait-queues-headless test-sched-headless test-irq-timer-headless test-smp-apic-headless test-virtio-headless test-peripherals-headless test-nvme-headless test-usb-hid-headless test-acpi-headless test-acpi-power-headless test-virtio-snd-headless test-net-tcpip-headless test-procfs-sysfs-headless test-vfs-headless test-userland-headless test-desktop-headless test-elf-loader-headless test-dyn-linker-headless test-vm-guard-pages-headless test-virtio-rng-entropy-headless test-ext2-readonly-headless clean

CC ?= gcc
LD ?= ld
GRUB_MKRESCUE ?= grub-mkrescue
GRUB_MKSTANDALONE ?= grub-mkstandalone
XORRISO ?= $(shell command -v xorriso 2>/dev/null)
MFORMAT ?= $(shell command -v mformat 2>/dev/null)

CFLAGS := -m64 -march=x86-64 -mtune=generic -std=gnu11 -O2 -ffreestanding -fno-pie -fno-pic \
          -fno-stack-protector -fno-builtin -fno-asynchronous-unwind-tables \
          -fno-unwind-tables -mno-red-zone -mgeneral-regs-only -MMD -MP \
          -Wall -Wextra -Werror -Ikernel/arch/x86_64 -Ikernel/mem -Ikernel/sched -Ikernel/drivers -Ikernel/net -Ifs -Iuserland -Idesktop
PAYLOAD_CFLAGS := -m64 -march=x86-64 -mtune=generic -std=gnu11 -O2 -ffreestanding \
          -fno-pie -fno-pic -fno-stack-protector -fno-builtin \
          -fno-asynchronous-unwind-tables -fno-unwind-tables -mno-red-zone \
          -mgeneral-regs-only -mcmodel=large -Wall -Wextra -Werror
DYN_CFLAGS := -m64 -march=x86-64 -mtune=generic -std=gnu11 -O2 -ffreestanding \
          -fno-stack-protector -fno-builtin \
          -fno-asynchronous-unwind-tables -fno-unwind-tables -mno-red-zone \
          -mgeneral-regs-only -Wall -Wextra -Werror
ASFLAGS := -m64 -ffreestanding -fno-pie -fno-pic -c
LDFLAGS := -m elf_x86_64 -nostdlib -s -z noexecstack -T kernel/boot/linker.ld

KERNEL_OBJS := \
	build/kernel/boot/boot.o \
	build/kernel/boot/kernel.o \
	build/kernel/arch/x86_64/gdt.o \
	build/kernel/arch/x86_64/idt.o \
	build/kernel/arch/x86_64/irq_timer.o \
	build/kernel/arch/x86_64/isr.o \
	build/kernel/arch/x86_64/segments.o \
	build/kernel/arch/x86_64/serial.o \
	build/kernel/arch/x86_64/smp.o \
	build/kernel/arch/x86_64/smp_trampoline.o \
	build/kernel/mem/memutil.o \
	build/kernel/mem/memmap.o \
	build/kernel/mem/pmm.o \
	build/kernel/mem/vmm.o \
	build/kernel/mem/heap.o \
	build/kernel/mem/arena.o \
	build/kernel/mem/mem.o \
	build/kernel/mem/mem_selftest.o \
	build/kernel/mem/mmap.o \
	build/kernel/mem/uaccess.o \
	build/kernel/mem/uaccess_probe.o \
	build/kernel/mem/vm_guard.o \
	build/kernel/sched/chase_lev.o \
	build/kernel/sched/sched.o \
	build/kernel/sched/context.o \
	build/kernel/sched/sched_selftest.o \
	build/kernel/sched/signal.o \
	build/kernel/sched/signal_context.o \
	build/kernel/sched/signal_selftest.o \
	build/kernel/sched/futex.o \
	build/kernel/sched/futex_selftest.o \
	build/kernel/drivers/pci.o \
	build/kernel/drivers/entropy.o \
	build/kernel/drivers/virtio.o \
	build/kernel/drivers/virtio_rng.o \
	build/kernel/drivers/virtio_blk.o \
	build/kernel/drivers/block.o \
	build/kernel/drivers/virtio_gpu.o \
	build/kernel/drivers/virtio_net.o \
	build/kernel/drivers/virtio_input.o \
	build/kernel/drivers/virtio_snd.o \
	build/kernel/drivers/acpi.o \
	build/kernel/drivers/nvme.o \
	build/kernel/drivers/usb_hid.o \
	build/kernel/drivers/drivers_selftest.o \
	build/kernel/net/net.o \
	build/kernel/net/net_selftest.o \
	build/kernel/fs/initrd_blob.o \
	build/kernel/fs/vfs.o \
	build/kernel/fs/ramfs.o \
	build/kernel/fs/tmpfs.o \
	build/kernel/fs/devfs.o \
	build/kernel/fs/kobjfs.o \
	build/kernel/fs/procfs.o \
	build/kernel/fs/sysfs.o \
	build/kernel/fs/tarfs.o \
	build/kernel/fs/simplefs.o \
	build/kernel/fs/ext2.o \
	build/kernel/fs/fs_selftest.o \
	build/userland/ulib.o \
	build/userland/elf.o \
	build/userland/elf_exec.o \
	build/userland/elf_selftest.o \
	build/userland/dlinker.o \
	build/userland/dl_trampoline.o \
	build/userland/dynlink_selftest.o \
	build/userland/coreutils.o \
	build/userland/sh.o \
	build/userland/init.o \
	build/desktop/compositor.o \
	build/desktop/terminal.o \
	build/desktop/input.o \
	build/desktop/desktop.o

KERNEL_DEPS := $(KERNEL_OBJS:.o=.d)

all: iso

sim-test:
	for f in sim/tests/*.rb; do rb test "$$f" || exit 1; done

iso: rbos.iso

build/kernel/boot/%.o: kernel/boot/%.S
	@mkdir -p $(dir $@)
	$(CC) $(ASFLAGS) $< -o $@

build/kernel/arch/x86_64/%.o: kernel/arch/x86_64/%.S
	@mkdir -p $(dir $@)
	$(CC) $(ASFLAGS) $< -o $@

build/kernel/boot/%.o: kernel/boot/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/kernel/arch/x86_64/%.o: kernel/arch/x86_64/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/kernel/mem/%.o: kernel/mem/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/kernel/mem/%.o: kernel/mem/%.S
	@mkdir -p $(dir $@)
	$(CC) $(ASFLAGS) $< -o $@

build/kernel/sched/%.o: kernel/sched/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/kernel/sched/%.o: kernel/sched/%.S
	@mkdir -p $(dir $@)
	$(CC) $(ASFLAGS) $< -o $@

build/kernel/drivers/%.o: kernel/drivers/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/kernel/net/%.o: kernel/net/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/userland/elf_payload.o: userland/elf_payload.c
	@mkdir -p $(dir $@)
	$(CC) $(PAYLOAD_CFLAGS) -c $< -o $@

build/userland/elf_payload_start.o: userland/elf_payload_start.S
	@mkdir -p $(dir $@)
	$(CC) $(ASFLAGS) $< -o $@

build/userland/elf_payload.elf: build/userland/elf_payload_start.o build/userland/elf_payload.o userland/elf_payload.ld
	@mkdir -p $(dir $@)
	$(LD) -m elf_x86_64 -nostdlib -z noexecstack -T userland/elf_payload.ld -o $@ build/userland/elf_payload_start.o build/userland/elf_payload.o

build/userland/dyn/libgreet.o: userland/dyn_lib.c
	@mkdir -p $(dir $@)
	$(CC) $(DYN_CFLAGS) -fPIC -c $< -o $@

build/userland/dyn/libgreet.so: build/userland/dyn/libgreet.o
	@mkdir -p $(dir $@)
	$(LD) -m elf_x86_64 -shared -soname libgreet.so -z lazy \
		--hash-style=sysv -o $@ build/userland/dyn/libgreet.o

build/userland/dyn/dl_app.o: userland/dyn_app.c
	@mkdir -p $(dir $@)
	$(CC) $(DYN_CFLAGS) -fPIE -c $< -o $@

build/userland/dyn/dl_app.elf: build/userland/dyn/dl_app.o build/userland/dyn/libgreet.so
	@mkdir -p $(dir $@)
	$(LD) -m elf_x86_64 -pie -e _start -z lazy --hash-style=sysv \
		-o $@ build/userland/dyn/dl_app.o -Lbuild/userland/dyn -lgreet

build/userland/dl_trampoline.o: userland/dl_trampoline.S
	@mkdir -p $(dir $@)
	$(CC) $(ASFLAGS) $< -o $@

build/userland/elf_exec.o: userland/elf_exec.S
	@mkdir -p $(dir $@)
	$(CC) $(ASFLAGS) $< -o $@

build/kernel/fs/initrd_blob.c: tools/mkinitrd.py build/userland/elf_payload.elf build/userland/dyn/libgreet.so build/userland/dyn/dl_app.elf
	@mkdir -p $(dir $@)
	python3 tools/mkinitrd.py $@ bin/hello.elf=build/userland/elf_payload.elf \
		lib/libgreet.so=build/userland/dyn/libgreet.so \
		bin/dl_app.elf=build/userland/dyn/dl_app.elf

build/kernel/fs/initrd_blob.o: build/kernel/fs/initrd_blob.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/kernel/fs/%.o: fs/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/userland/%.o: userland/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

build/desktop/%.o: desktop/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

rbos.bin: $(KERNEL_OBJS) kernel/boot/linker.ld
	$(LD) $(LDFLAGS) -o $@ $(KERNEL_OBJS)

rbos.iso: rbos.bin kernel/boot/grub.cfg tools/mkiso.py
	rm -rf build/iso
	mkdir -p build/iso/boot/grub
	cp rbos.bin build/iso/boot/rbos.bin
	cp kernel/boot/grub.cfg build/iso/boot/grub/grub.cfg
	if [ -n "$(XORRISO)" ] && [ -n "$(MFORMAT)" ] && command -v "$(GRUB_MKRESCUE)" >/dev/null 2>&1; then \
		$(GRUB_MKRESCUE) -o rbos.iso build/iso; \
	else \
		set -eu; \
		command -v "$(GRUB_MKSTANDALONE)" >/dev/null 2>&1 || { echo "error: $(GRUB_MKSTANDALONE) not found" >&2; exit 1; }; \
		mkdir -p build/fallback; \
		rm -f build/fallback/eltorito.img rbos.iso; \
		$(GRUB_MKSTANDALONE) -O i386-pc-eltorito \
			--fonts="" --locales="" --themes="" \
			--install-modules="multiboot2 normal" \
			--modules="multiboot2 normal" \
			-o build/fallback/eltorito.img \
			/boot/grub/grub.cfg=kernel/boot/grub.cfg \
			/boot/rbos.bin=rbos.bin; \
		test -s build/fallback/eltorito.img; \
		python3 tools/mkiso.py build/fallback/eltorito.img rbos.iso; \
	fi

test-headless: iso
	bash tests/headless_qemu/check_boot.sh
	bash tests/headless_qemu/check_gdt_tss.sh
	bash tests/headless_qemu/check_mem.sh
	bash tests/headless_qemu/check_mmap_demand.sh
	bash tests/headless_qemu/check_vm_guard_pages.sh
	bash tests/headless_qemu/check_posix_signals.sh
	bash tests/headless_qemu/check_futex_wait_queues.sh
	bash tests/headless_qemu/check_sched.sh
	bash tests/headless_qemu/check_irq_timer.sh
	bash tests/headless_qemu/check_smp_apic.sh
	bash tests/headless_qemu/check_virtio.sh
	bash tests/headless_qemu/check_peripherals.sh
	bash tests/headless_qemu/check_nvme.sh
	bash tests/headless_qemu/check_usb_hid.sh
	bash tests/headless_qemu/check_acpi.sh
	bash tests/headless_qemu/check_virtio_snd.sh
	bash tests/headless_qemu/check_net_tcpip.sh
	bash tests/headless_qemu/check_procfs_sysfs.sh
	bash tests/headless_qemu/check_vfs.sh
	bash tests/headless_qemu/check_ext2_readonly.sh
	bash tests/headless_qemu/check_userland.sh
	bash tests/headless_qemu/check_elf_loader.sh
	bash tests/headless_qemu/check_dyn_linker.sh
	bash tests/headless_qemu/check_virtio_rng_entropy.sh
	bash tests/headless_qemu/check_desktop.sh

test-vfs-headless: iso
	bash tests/headless_qemu/check_vfs.sh

test-ext2-readonly-headless: iso
	bash tests/headless_qemu/check_ext2_readonly.sh

test-userland-headless: iso
	bash tests/headless_qemu/check_userland.sh

test-desktop-headless: iso
	bash tests/headless_qemu/check_desktop.sh

test-elf-loader-headless: iso
	bash tests/headless_qemu/check_elf_loader.sh

test-vm-guard-pages-headless: iso
	bash tests/headless_qemu/check_vm_guard_pages.sh

test-virtio-rng-entropy-headless: iso
	bash tests/headless_qemu/check_virtio_rng_entropy.sh

test-dyn-linker-headless: iso
	bash tests/headless_qemu/check_dyn_linker.sh

test-virtio-headless: iso
	bash tests/headless_qemu/check_virtio.sh

test-peripherals-headless: iso
	bash tests/headless_qemu/check_peripherals.sh

test-nvme-headless: iso
	bash tests/headless_qemu/check_nvme.sh

test-usb-hid-headless: iso
	bash tests/headless_qemu/check_usb_hid.sh

test-acpi-headless: iso
	bash tests/headless_qemu/check_acpi.sh

test-acpi-power-headless: iso
	bash tests/headless_qemu/check_acpi.sh
	bash tests/headless_qemu/check_acpi_absent.sh

test-virtio-snd-headless: iso
	bash tests/headless_qemu/check_virtio_snd.sh

test-net-tcpip-headless: iso
	bash tests/headless_qemu/check_net_tcpip.sh

test-procfs-sysfs-headless: iso
	bash tests/headless_qemu/check_procfs_sysfs.sh

test-sched-headless: iso
	bash tests/headless_qemu/check_sched.sh

test-irq-timer-headless: iso
	bash tests/headless_qemu/check_irq_timer.sh

test-smp-apic-headless: iso
	bash tests/headless_qemu/check_smp_apic.sh

test-gdt-tss-headless: iso
	bash tests/headless_qemu/check_gdt_tss.sh

test-mem-headless: iso
	bash tests/headless_qemu/check_mem.sh

test-mmap-demand-headless: iso
	bash tests/headless_qemu/check_mmap_demand.sh

test-posix-signals-headless: iso
	bash tests/headless_qemu/check_posix_signals.sh

test-futex-wait-queues-headless: iso
	bash tests/headless_qemu/check_futex_wait_queues.sh

run-headless: iso
	qemu-system-x86_64 -cdrom rbos.iso -serial stdio -display none -no-reboot \
		-device virtio-gpu-pci,id=gpu0 \
		-device virtio-keyboard-pci,id=kbd0 \
		-device virtio-mouse-pci,id=mouse0

run: iso
	qemu-system-x86_64 -cdrom rbos.iso \
		-device virtio-gpu-pci,id=gpu0 \
		-device virtio-keyboard-pci,id=kbd0 \
		-device virtio-mouse-pci,id=mouse0

-include $(KERNEL_DEPS)

clean:
	rm -rf build rbos.iso rbos.bin
