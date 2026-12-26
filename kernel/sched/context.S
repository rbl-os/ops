.section .text
.code64

.global sched_switch_context
.type sched_switch_context, @function
sched_switch_context:
    pushq %rbx
    pushq %rbp
    pushq %r12
    pushq %r13
    pushq %r14
    pushq %r15
    movq %rsp, (%rdi)
    movq (%rsi), %rsp
    popq %r15
    popq %r14
    popq %r13
    popq %r12
    popq %rbp
    popq %rbx
    ret
.size sched_switch_context, .-sched_switch_context

.global fiber_entry_trampoline
.type fiber_entry_trampoline, @function
fiber_entry_trampoline:
    sti
    call sched_fiber_entry
1:
    cli
    hlt
    jmp 1b
.size fiber_entry_trampoline, .-fiber_entry_trampoline
