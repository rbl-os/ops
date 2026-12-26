/* ELF64 exec entry/exit trampoline for the RBOS Layer 6 loader. */

.section .text
.code64

.global elf64_enter
.type elf64_enter, @function
/*
 * int elf64_enter(uint64_t entry, uint64_t initial_rsp)
 *
 * Save the kernel call frame, switch to the freshly constructed process
 * stack, and transfer control to the ELF entry point.  The entry point is
 * expected to terminate through int $ELF64_EXIT_VECTOR.
 */
elf64_enter:
    pushq %rbx
    pushq %rbp
    pushq %r12
    pushq %r13
    pushq %r14
    pushq %r15
    movq %rsp, elf64_saved_rsp(%rip)
    movq %rsi, %rsp
    jmp *%rdi
.size elf64_enter, .-elf64_enter

.global elf64_exit_gate
.type elf64_exit_gate, @function
/*
 * Registered on ELF64_EXIT_VECTOR.  The executed image returns its status
 * in RAX and abandons the interrupt frame; the kernel call frame saved by
 * elf64_enter is reinstated so the loader observes a normal function return.
 */
elf64_exit_gate:
    movq %rax, elf64_exit_status(%rip)
    movq elf64_saved_rsp(%rip), %rsp
    popq %r15
    popq %r14
    popq %r13
    popq %r12
    popq %rbp
    popq %rbx
    movq elf64_exit_status(%rip), %rax
    ret
.size elf64_exit_gate, .-elf64_exit_gate

.section .bss
.align 8
elf64_saved_rsp:
    .quad 0
elf64_exit_status:
    .quad 0
