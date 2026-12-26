/* GDT load and code-segment reload helper. */

.section .text
.code64
.global gdt_flush
.type gdt_flush, @function
gdt_flush:
    lgdt (%rdi)
    pushq $0x08
    leaq 1f(%rip), %rax
    pushq %rax
    lretq
1:
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %fs
    movw %ax, %gs
    movw %ax, %ss
    ret
.size gdt_flush, .-gdt_flush

.global tss_flush
.type tss_flush, @function
tss_flush:
    ltr %di
    ret
.size tss_flush, .-tss_flush

.extern gdt_ring3_resume_rsp
.extern gdt_ring3_resume_rip
.extern gdt_ring3_gate_c

.global ring3_gate
.type ring3_gate, @function
ring3_gate:
    cld
    movq %rsp, %rdi
    subq $8, %rsp
    call gdt_ring3_gate_c
    movw $0x10, %ax
    movw %ax, %ss
    movq gdt_ring3_resume_rsp(%rip), %rsp
    movq gdt_ring3_resume_rip(%rip), %rax
    jmp *%rax
.size ring3_gate, .-ring3_gate

.global gdt_ring3_enter
.type gdt_ring3_enter, @function
gdt_ring3_enter:
    movq %rsp, gdt_ring3_resume_rsp(%rip)
    leaq gdt_ring3_resume(%rip), %rax
    movq %rax, gdt_ring3_resume_rip(%rip)
    pushq $0x1B
    pushq %rsi
    pushq $0x2
    pushq $0x23
    pushq %rdi
    iretq
gdt_ring3_resume:
    ret
.size gdt_ring3_enter, .-gdt_ring3_enter
