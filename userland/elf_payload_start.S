/* Process entry point for the RBOS ELF64 payload. */

.section .text
.code64

.global _start
.type _start, @function
_start:
    xorq %rbp, %rbp
    movq (%rsp), %rdi
    leaq 8(%rsp), %rsi
    leaq 8(%rsi,%rdi,8), %rdx
    andq $-16, %rsp
    call elf_payload_main
    movl %eax, %eax
    int $0x81
1:
    cli
    hlt
    jmp 1b
.size _start, .-_start
