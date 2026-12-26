/*
 * Real register-context capture/restore for POSIX signal delivery.
 *
 * signal_context_capture() has setjmp()-like semantics: it snapshots the
 * caller's general purpose registers, flags, return address and stack
 * pointer.  signal_context_restore() loads that snapshot back into the real
 * CPU registers and resumes at the captured instruction pointer.  These are
 * used to make signal delivery/sigreturn operate on a genuine execution
 * context instead of a purely simulated struct copy.
 */

.section .text
.code64

.global signal_context_capture
.type signal_context_capture, @function
signal_context_capture:
    /* rdi = struct signal_context * */
    movq %rax, 24(%rdi)
    movq %rbx, 32(%rdi)
    movq %rcx, 40(%rdi)
    movq %rdx, 48(%rdi)
    movq %rsi, 56(%rdi)
    movq %rbp, 72(%rdi)
    movq %r8, 80(%rdi)
    movq %r9, 88(%rdi)
    movq %r10, 96(%rdi)
    movq %r11, 104(%rdi)
    movq %r12, 112(%rdi)
    movq %r13, 120(%rdi)
    movq %r14, 128(%rdi)
    movq %r15, 136(%rdi)

    /* Resume at the instruction after the call to capture. */
    movq (%rsp), %rax
    movq %rax, 0(%rdi)
    leaq 8(%rsp), %rax
    movq %rax, 8(%rdi)

    pushfq
    popq %rax
    movq %rax, 16(%rdi)

    xorl %eax, %eax
    ret
.size signal_context_capture, .-signal_context_capture

.global signal_context_restore
.type signal_context_restore, @function
signal_context_restore:
    /* rdi = const struct signal_context * */
    movq 8(%rdi), %rsp
    movq 0(%rdi), %rax
    pushq %rax                    /* return target on restored stack */
    movq 16(%rdi), %rax
    pushq %rax
    popfq

    movq 24(%rdi), %rax
    movq 32(%rdi), %rbx
    movq 40(%rdi), %rcx
    movq 48(%rdi), %rdx
    movq 56(%rdi), %rsi
    movq 72(%rdi), %rbp
    movq 80(%rdi), %r8
    movq 88(%rdi), %r9
    movq 96(%rdi), %r10
    movq 104(%rdi), %r11
    movq 112(%rdi), %r12
    movq 120(%rdi), %r13
    movq 128(%rdi), %r14
    movq 136(%rdi), %r15
    movq 64(%rdi), %rdi
    ret
.size signal_context_restore, .-signal_context_restore

/*
 * Return address placed on a handler stack.  A handler that returns normally
 * (instead of calling sigreturn itself) lands here and unwinds through the
 * normal sigreturn path.
 */
.global signal_handler_restorer
.type signal_handler_restorer, @function
signal_handler_restorer:
    andq $-16, %rsp
    call signal_handler_restorer_c
1:
    cli
    hlt
    jmp 1b
.size signal_handler_restorer, .-signal_handler_restorer
