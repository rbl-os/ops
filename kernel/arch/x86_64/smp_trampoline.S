
.set SMP_TRAMP_BASE, 0x8000
.set SMP_TRAMP_DATA, 0x7000

.section .text
.code16
.global smp_trampoline_start
smp_trampoline_start:
    cli
    xorw %ax, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %ss

    .byte 0x0F, 0x01, 0x16
    .word (SMP_TRAMP_BASE + (smp_tramp_gdtr - smp_trampoline_start))

    movl %cr0, %eax
    orl $0x00000001, %eax
    movl %eax, %cr0

    .byte 0x66, 0xEA
    .long (SMP_TRAMP_BASE + (smp_tramp_pm32 - smp_trampoline_start))
    .word 0x08

.code32
smp_tramp_pm32:
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %fs
    movw %ax, %gs
    movw %ax, %ss

    movl %cr4, %eax
    orl $0x00000020, %eax
    movl %eax, %cr4

    movl $SMP_TRAMP_DATA, %ebx
    movl 0(%ebx), %eax
    movl %eax, %cr3

    movl $0xC0000080, %ecx
    rdmsr
    orl $0x00000100, %eax
    wrmsr

    movl %cr0, %eax
    orl $0x80000001, %eax
    movl %eax, %cr0

    .byte 0xEA
    .long (SMP_TRAMP_BASE + (smp_tramp_lm64 - smp_trampoline_start))
    .word 0x18

.code64
smp_tramp_lm64:
    movw $0x20, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %fs
    movw %ax, %gs
    movw %ax, %ss

    movl $SMP_TRAMP_DATA, %ebx
    movq 8(%rbx), %rsp
    movq 16(%rbx), %rdi
    movq 24(%rbx), %rax
    call *%rax

1:
    cli
    hlt
    jmp 1b

.align 8
smp_tramp_gdt:
    .quad 0x0000000000000000
    .quad 0x00CF9A000000FFFF
    .quad 0x00CF92000000FFFF
    .quad 0x00AF9A000000FFFF
    .quad 0x00CF92000000FFFF
smp_tramp_gdtr:
    .word (smp_tramp_gdtr - smp_tramp_gdt - 1)
    .long (SMP_TRAMP_BASE + (smp_tramp_gdt - smp_trampoline_start))

.global smp_trampoline_end
smp_trampoline_end:
