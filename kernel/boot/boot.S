/* Multiboot2 entry and long-mode transition for RBOS Tier 2 Layer 1. */

.set MB2_MAGIC, 0xE85250D6
.set MB2_ARCH, 0
.set MB2_LENGTH, multiboot2_header_end - multiboot2_header_start

.section .multiboot, "a"
.align 8
multiboot2_header_start:
    .long MB2_MAGIC
    .long MB2_ARCH
    .long MB2_LENGTH
    .long -(MB2_MAGIC + MB2_ARCH + MB2_LENGTH)

    /* End tag. */
    .align 8
    .short 0
    .short 0
    .long 8
multiboot2_header_end:

.section .bss
.align 16
boot_magic:
    .long 0
boot_info:
    .long 0

.align 4096
pml4_table:
    .skip 4096
pdpt_table:
    .skip 4096
pd_table:
    .skip 4096

.align 16
stack_bottom:
    .skip 16384
stack_top:

.section .rodata
.align 8
gdt_start:
    .quad 0x0000000000000000
    .quad 0x00AF9A000000FFFF
    .quad 0x00CF92000000FFFF
gdt_end:

.align 8
gdt_pointer:
    .word gdt_end - gdt_start - 1
    .quad gdt_start

.section .text
.code32
.global _start
.type _start, @function
_start:
    cli
    movl $stack_top, %esp
    movl %eax, boot_magic
    movl %ebx, boot_info

    /* Identity-map the first 8 MiB with four 2 MiB pages. */
    movl $pd_table, %eax
    movl $0x00000083, (%eax)
    movl $0x00200083, 8(%eax)
    movl $0x00400083, 16(%eax)
    movl $0x00600083, 24(%eax)

    movl $pdpt_table, %eax
    movl $pd_table, %ebx
    orl $0x00000003, %ebx
    movl %ebx, (%eax)

    movl $pml4_table, %eax
    movl $pdpt_table, %ebx
    orl $0x00000003, %ebx
    movl %ebx, (%eax)

    movl $pml4_table, %eax
    movl %eax, %cr3

    /* Enable PAE. */
    movl %cr4, %eax
    orl $0x00000020, %eax
    movl %eax, %cr4

    /* Enable long mode via EFER.LME and NX via EFER.NXE when supported. */
    movl $0xC0000080, %ecx
    rdmsr
    orl $0x00000100, %eax
    movl %eax, %esi
    movl $0x80000000, %eax
    cpuid
    cmpl $0x80000001, %eax
    jb .Lnxe_skip
    movl $0x80000001, %eax
    cpuid
    btl $20, %edx
    jnc .Lnxe_skip
    orl $0x00000800, %esi
.Lnxe_skip:
    movl %esi, %eax
    movl $0xC0000080, %ecx
    wrmsr

    /* Enable protected mode with paging. */
    movl %cr0, %eax
    orl $0x80000001, %eax
    movl %eax, %cr0

    lgdt gdt_pointer
    ljmp $0x08, $long_mode_entry
.size _start, .-_start

.code64
long_mode_entry:
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %fs
    movw %ax, %gs
    movw %ax, %ss

    movq $stack_top, %rsp
    xorq %rbp, %rbp

    movl boot_magic(%rip), %edi
    movl boot_info(%rip), %esi
    call kernel_main

.global boot_halt
boot_halt:
    cli
1:
    hlt
    jmp 1b
.size boot_halt, .-boot_halt
