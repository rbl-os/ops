.section .text
.global dl_resolve_trampoline
.type dl_resolve_trampoline, @function
dl_resolve_trampoline:
    pushq %rax
    pushq %rcx
    pushq %rdx
    pushq %rsi
    pushq %rdi
    pushq %r8
    pushq %r9
    movq 56(%rsp), %rdi
    movq 64(%rsp), %rsi
    call dl_bind_lazy
    movq %rax, 48(%rsp)
    popq %r9
    popq %r8
    popq %rdi
    popq %rsi
    popq %rdx
    popq %rcx
    popq %rax
    addq $16, %rsp
    jmp *%rax
.size dl_resolve_trampoline, .-dl_resolve_trampoline
