test "cpu: new state is deterministic"
    import SimCpu
    set cpu to SimCpu.new_cpu()
    expect cpu.pc to be 0
    expect cpu.halted to be no
    expect cpu.cycles to be 0
    expect length(cpu.regs) to be 16
    expect cpu.regs[0] to be [0, 0, 0, 0]
    expect cpu.regs[15] to be [0, 0, 0, 0]
    expect cpu.trap_active to be no
    expect cpu.trap_cause to be TRAP_NONE
    expect cpu.trap_vector to be TRAP_VECTOR
    expect cpu.mem to be []
    expect cpu.uart.out to be []
    expect cpu.uart.writes to be 0
    expect SimCpu.make_cpu().pc to be 0
end

test "cpu: limb arithmetic wraps and reports carry and borrow"
    import SimCpu
    set max to SimCpu.u64_from_hex("0xffffffffffffffff")
    set sum to SimCpu.u64_add_detail(max, SimCpu.u64_one())
    expect sum.value to be [0, 0, 0, 0]
    expect sum.carry to be 1
    set diff to SimCpu.u64_sub_detail(SimCpu.u64_zero(), SimCpu.u64_one())
    expect diff.value to be [65535, 65535, 65535, 65535]
    expect diff.borrow to be 1
    expect SimCpu.u64_neg(SimCpu.u64_one()) to be max
    expect SimCpu.u64_not(SimCpu.u64_zero()) to be max
    expect SimCpu.u64_to_number(SimCpu.u64_mul(SimCpu.u64_from_number(123456789), SimCpu.u64_from_number(1000003))) to be 123457159370367
end

test "cpu: unsigned and signed comparison cover high limbs"
    import SimCpu
    set high to SimCpu.u64_from_hex("0x1000000000000000")
    set below to SimCpu.u64_from_hex("0x0fffffffffffffff")
    expect SimCpu.u64_ucmp(high, below) to be 1
    expect SimCpu.u64_ucmp(below, high) to be -1
    expect SimCpu.u64_ucmp(high, high) to be 0
    expect SimCpu.u64_scmp(SimCpu.u64_from_number(-1), SimCpu.u64_from_number(1)) to be -1
    expect SimCpu.u64_scmp(SimCpu.u64_from_number(1), SimCpu.u64_from_number(-1)) to be 1
    expect SimCpu.u64_scmp(SimCpu.u64_from_number(-2), SimCpu.u64_from_number(-1)) to be -1
end

test "cpu: shifts are bounded to 64 bits"
    import SimCpu
    set one to SimCpu.u64_from_number(1)
    set top to SimCpu.u64_from_hex("0x8000000000000000")
    expect SimCpu.u64_shl(one, 63) to be top
    expect SimCpu.u64_shr(top, 63) to be one
    expect SimCpu.u64_shl(one, 64) to be SimCpu.u64_zero()
    expect SimCpu.u64_shr(top, 64) to be SimCpu.u64_zero()
    expect SimCpu.u64_shl(one, 0) to be one
    expect SimCpu.u64_sar(SimCpu.u64_from_number(-8), 2) to be SimCpu.u64_from_number(-2)
    expect SimCpu.u64_sar(SimCpu.u64_from_number(-1), 4) to be SimCpu.u64_from_hex("0xffffffffffffffff")
end

test "cpu: signed division and remainder truncate toward zero"
    import SimCpu
    expect SimCpu.u64_to_number(SimCpu.u64_div(SimCpu.u64_from_number(100), SimCpu.u64_from_number(7))) to be 14
    expect SimCpu.u64_to_number(SimCpu.u64_rem(SimCpu.u64_from_number(100), SimCpu.u64_from_number(7))) to be 2
    expect SimCpu.u64_div(SimCpu.u64_from_number(-100), SimCpu.u64_from_number(7)) to be SimCpu.u64_from_number(-14)
    expect SimCpu.u64_rem(SimCpu.u64_from_number(-100), SimCpu.u64_from_number(7)) to be SimCpu.u64_from_number(-2)
    expect SimCpu.u64_div(SimCpu.u64_from_number(100), SimCpu.u64_from_number(-7)) to be SimCpu.u64_from_number(-14)
    expect SimCpu.u64_rem(SimCpu.u64_from_number(100), SimCpu.u64_from_number(-7)) to be SimCpu.u64_from_number(2)
end

test "cpu: hex and byte conversion round trips"
    import SimCpu
    set value to SimCpu.u64_from_hex("0xDEADBEEFCAFEBABE")
    expect SimCpu.u64_to_hex(value) to be "0xdeadbeefcafebabe"
    expect SimCpu.u64_from_bytes(SimCpu.u64_to_bytes(value)) to be value
    expect SimCpu.u64_from_hex("1") to be SimCpu.u64_from_number(1)
    expect SimCpu.u64_to_bytes(SimCpu.u64_from_number(4660)) to be [52, 18, 0, 0, 0, 0, 0, 0]
end

test "cpu: decoder and assembler round trip fields"
    import SimCpu
    set addWord to SimCpu.asm_add(2, 3, 4)
    set d to SimCpu.decode(addWord)
    expect d.opcode to be OP_ADD
    expect d.rd to be 2
    expect d.rs1 to be 3
    expect d.rs2 to be 4
    set neg to SimCpu.decode(SimCpu.asm_addi(1, 2, -1))
    expect neg.opcode to be OP_ADDI
    expect neg.imm to be -1
    expect neg.imm_u to be 4095
    set branch to SimCpu.decode(SimCpu.asm_jne(5, 6, -3))
    expect branch.opcode to be OP_JNE
    expect branch.rs1 to be 5
    expect branch.rs2 to be 6
    expect branch.imm to be -3
end

test "cpu: fetch and arithmetic instructions execute"
    import SimCpu
    set cpu to SimCpu.new_cpu()
    set words to [
        SimCpu.asm_li(0, 5),
        SimCpu.asm_li(1, 6),
        SimCpu.asm_add(2, 0, 1),
        SimCpu.asm_sub(3, 1, 0),
        SimCpu.asm_mul(4, 0, 1),
        SimCpu.asm_div(5, 1, 0),
        SimCpu.asm_rem(6, 1, 0),
        SimCpu.asm_halt()
    ]
    set cpu to SimCpu.cpu_load_program(cpu, words, 0)
    expect cpu.pc to be 0
    set cpu to SimCpu.cpu_run_to_halt(cpu)
    expect cpu.halted to be yes
    expect cpu.cycles to be 8
    expect SimCpu.cpu_get_number(cpu, 2) to be 11
    expect SimCpu.cpu_get_number(cpu, 3) to be 1
    expect SimCpu.cpu_get_number(cpu, 4) to be 30
    expect SimCpu.cpu_get_number(cpu, 5) to be 1
    expect SimCpu.cpu_get_number(cpu, 6) to be 1
    expect cpu.flags.zero to be no
end

test "cpu: arithmetic flags cover zero carry and overflow"
    import SimCpu
    set cpu to SimCpu.new_cpu()
    set cpu to SimCpu.cpu_set_reg(cpu, 0, SimCpu.u64_from_number(-1))
    set cpu to SimCpu.cpu_set_reg(cpu, 1, SimCpu.u64_from_number(1))
    set cpu to SimCpu.cpu_load_program(cpu, [SimCpu.asm_add(2, 0, 1), SimCpu.asm_halt()], 0)
    set cpu to SimCpu.cpu_step(cpu)
    expect SimCpu.cpu_get_number(cpu, 2) to be 0
    expect cpu.flags.zero to be yes
    expect cpu.flags.carry to be yes
    expect cpu.flags.negative to be no

    set cpu2 to SimCpu.new_cpu()
    set cpu2 to SimCpu.cpu_set_reg(cpu2, 0, SimCpu.u64_from_hex("0x7fffffffffffffff"))
    set cpu2 to SimCpu.cpu_set_reg(cpu2, 1, SimCpu.u64_from_number(1))
    set cpu2 to SimCpu.cpu_load_program(cpu2, [SimCpu.asm_add(2, 0, 1), SimCpu.asm_halt()], 0)
    set cpu2 to SimCpu.cpu_step(cpu2)
    expect cpu2.flags.zero to be no
    expect cpu2.flags.negative to be yes
    expect cpu2.flags.overflow to be yes
end

test "cpu: bitwise and immediate instructions execute"
    import SimCpu
    set cpu to SimCpu.new_cpu()
    set words to [
        SimCpu.asm_liu(0, 3855),
        SimCpu.asm_liu(1, 4080),
        SimCpu.asm_and(2, 0, 1),
        SimCpu.asm_or(3, 0, 1),
        SimCpu.asm_xor(4, 0, 1),
        SimCpu.asm_andi(5, 0, 255),
        SimCpu.asm_ori(6, 0, 240),
        SimCpu.asm_xori(7, 0, 255),
        SimCpu.asm_shli(8, 1, 4),
        SimCpu.asm_shri(9, 1, 4),
        SimCpu.asm_halt()
    ]
    set cpu to SimCpu.cpu_load_program(cpu, words, 0)
    set cpu to SimCpu.cpu_run_to_halt(cpu)
    expect SimCpu.cpu_get_number(cpu, 2) to be 3840
    expect SimCpu.cpu_get_number(cpu, 3) to be 4095
    expect SimCpu.cpu_get_number(cpu, 4) to be 255
    expect SimCpu.cpu_get_number(cpu, 5) to be 15
    expect SimCpu.cpu_get_number(cpu, 6) to be 4095
    expect SimCpu.cpu_get_number(cpu, 7) to be 4080
    expect SimCpu.cpu_get_number(cpu, 8) to be 65280
    expect SimCpu.cpu_get_number(cpu, 9) to be 255
end

test "cpu: move upper immediate and shift instructions execute"
    import SimCpu
    set words to [
        SimCpu.asm_nop(),
        SimCpu.asm_liu(0, 3823),
        SimCpu.asm_mov(1, 0),
        SimCpu.asm_lui(2, 1),
        SimCpu.asm_sari(3, 0, 4),
        SimCpu.asm_li(4, -16),
        SimCpu.asm_sari(5, 4, 2),
        SimCpu.asm_li(6, -8),
        SimCpu.asm_li(7, 2),
        SimCpu.asm_sar(8, 6, 7),
        SimCpu.asm_li(9, 1),
        SimCpu.asm_li(10, 8),
        SimCpu.asm_shl(11, 9, 10),
        SimCpu.asm_shr(12, 11, 10),
        SimCpu.asm_jmp(1),
        SimCpu.asm_li(13, 0),
        SimCpu.asm_li(13, 1),
        SimCpu.asm_halt()
    ]
    set cpu to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), words, 0))
    expect SimCpu.cpu_get_number(cpu, 1) to be 3823
    expect SimCpu.cpu_get_number(cpu, 2) to be 65536
    expect SimCpu.cpu_get_number(cpu, 3) to be 238
    expect SimCpu.cpu_get_reg(cpu, 5) to be SimCpu.u64_from_number(-4)
    expect SimCpu.cpu_get_reg(cpu, 8) to be SimCpu.u64_from_number(-2)
    expect SimCpu.cpu_get_number(cpu, 11) to be 256
    expect SimCpu.cpu_get_number(cpu, 12) to be 1
    expect SimCpu.cpu_get_number(cpu, 13) to be 1
end

test "cpu: memory load and store honor little endian widths"
    import SimCpu
    set cpu to SimCpu.new_cpu()
    set cpu to SimCpu.cpu_load_word(cpu, 1024, 287454020)
    set loaded to SimCpu.cpu_load(cpu, 1024, 1, 0)
    expect SimCpu.u64_to_number(loaded.value) to be 68
    set loaded16 to SimCpu.cpu_load(cpu, 1024, 2, 0)
    expect SimCpu.u64_to_number(loaded16.value) to be 13124
    set loaded64 to SimCpu.cpu_load(cpu, 1024, 8, 0)
    expect SimCpu.u64_to_number(loaded64.value) to be 287454020

    set prog to [
        SimCpu.asm_liu(0, 291),
        SimCpu.asm_li(1, 1024),
        SimCpu.asm_sw(0, 1, 0),
        SimCpu.asm_lw(2, 1, 0),
        SimCpu.asm_sb(0, 1, 8),
        SimCpu.asm_lb(3, 1, 8),
        SimCpu.asm_sh(0, 1, 12),
        SimCpu.asm_lh(4, 1, 12),
        SimCpu.asm_halt()
    ]
    set cpu2 to SimCpu.cpu_load_program(SimCpu.new_cpu(), prog, 0)
    set cpu2 to SimCpu.cpu_run_to_halt(cpu2)
    expect SimCpu.cpu_get_number(cpu2, 2) to be 291
    expect SimCpu.cpu_get_number(cpu2, 3) to be 35
    expect SimCpu.cpu_get_number(cpu2, 4) to be 291
end

test "cpu: branches implement every signed comparison"
    import SimCpu
    set eq to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(0, 7), SimCpu.asm_li(1, 7), SimCpu.asm_jeq(0, 1, 2), SimCpu.asm_li(2, 0), SimCpu.asm_li(2, 1), SimCpu.asm_halt()], 0))
    expect SimCpu.cpu_get_number(eq, 2) to be 1
    set ne to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(0, 7), SimCpu.asm_li(1, 8), SimCpu.asm_jne(0, 1, 2), SimCpu.asm_li(2, 0), SimCpu.asm_li(2, 1), SimCpu.asm_halt()], 0))
    expect SimCpu.cpu_get_number(ne, 2) to be 1
    set lt to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(0, -1), SimCpu.asm_li(1, 0), SimCpu.asm_jlt(0, 1, 2), SimCpu.asm_li(2, 0), SimCpu.asm_li(2, 1), SimCpu.asm_halt()], 0))
    expect SimCpu.cpu_get_number(lt, 2) to be 1
    set le to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(0, 5), SimCpu.asm_li(1, 5), SimCpu.asm_jle(0, 1, 2), SimCpu.asm_li(2, 0), SimCpu.asm_li(2, 1), SimCpu.asm_halt()], 0))
    expect SimCpu.cpu_get_number(le, 2) to be 1
    set gt to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(0, 1), SimCpu.asm_li(1, 0), SimCpu.asm_jgt(0, 1, 2), SimCpu.asm_li(2, 0), SimCpu.asm_li(2, 1), SimCpu.asm_halt()], 0))
    expect SimCpu.cpu_get_number(gt, 2) to be 1
    set ge to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(0, 5), SimCpu.asm_li(1, 5), SimCpu.asm_jge(0, 1, 2), SimCpu.asm_li(2, 0), SimCpu.asm_li(2, 1), SimCpu.asm_halt()], 0))
    expect SimCpu.cpu_get_number(ge, 2) to be 1
end

test "cpu: loop branch accumulates a range"
    import SimCpu
    set words to [
        SimCpu.asm_li(0, 0),
        SimCpu.asm_li(1, 1),
        SimCpu.asm_li(2, 6),
        SimCpu.asm_add(0, 0, 1),
        SimCpu.asm_addi(1, 1, 1),
        SimCpu.asm_jlt(1, 2, -2),
        SimCpu.asm_halt()
    ]
    set cpu to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), words, 0))
    expect SimCpu.cpu_get_number(cpu, 0) to be 15
    expect cpu.halted to be yes
end

test "cpu: call writes return address and ret resumes"
    import SimCpu
    set words to [
        SimCpu.asm_li(0, 0),
        SimCpu.asm_call(3),
        SimCpu.asm_li(0, 99),
        SimCpu.asm_halt(),
        SimCpu.asm_li(1, 7),
        SimCpu.asm_ret()
    ]
    set cpu to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), words, 0))
    expect SimCpu.cpu_get_number(cpu, 1) to be 7
    expect SimCpu.cpu_get_number(cpu, 0) to be 99
    expect SimCpu.cpu_get_number(cpu, REG_RA) to be 8
end

test "cpu: syscall trap handler records cause and returns"
    import SimCpu
    set cpu to SimCpu.new_cpu()
    set main to [SimCpu.asm_ecall(), SimCpu.asm_li(2, 42), SimCpu.asm_halt()]
    set handler to [SimCpu.asm_rcause(0), SimCpu.asm_repc(1), SimCpu.asm_trapret()]
    set cpu to SimCpu.cpu_load_program(cpu, main, 0)
    set cpu to SimCpu.cpu_load_program(cpu, handler, TRAP_VECTOR)
    set cpu to SimCpu.cpu_run_to_halt(cpu)
    expect SimCpu.cpu_get_number(cpu, 0) to be TRAP_SYSCALL
    expect SimCpu.cpu_get_number(cpu, 1) to be 4
    expect SimCpu.cpu_get_number(cpu, 2) to be 42
    expect cpu.trap_count to be 1
    expect cpu.trap_active to be no
end

test "cpu: illegal breakpoint and software traps set cause"
    import SimCpu
    set cpu to SimCpu.cpu_load_program(SimCpu.new_cpu(), [255 * 16777216, SimCpu.asm_halt()], 0)
    set cpu to SimCpu.cpu_run(cpu, 1)
    expect cpu.trap_active to be yes
    expect cpu.trap_cause to be TRAP_ILLEGAL
    expect cpu.trap_epc to be 0
    expect cpu.pc to be TRAP_VECTOR

    set brk to SimCpu.cpu_run(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_break(), SimCpu.asm_halt()], 0), 1)
    expect brk.trap_cause to be TRAP_BREAKPOINT
    expect brk.trap_epc to be 4

    set soft to SimCpu.cpu_run(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_trap(9), SimCpu.asm_halt()], 0), 1)
    expect soft.trap_cause to be 9
    expect soft.trap_epc to be 4
end

test "cpu: divide by zero and memory faults trap without corrupting pc"
    import SimCpu
    set divzero to SimCpu.cpu_run(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(0, 10), SimCpu.asm_li(1, 0), SimCpu.asm_div(2, 0, 1), SimCpu.asm_halt()], 0), 3)
    expect divzero.trap_active to be yes
    expect divzero.trap_cause to be TRAP_DIVZERO
    expect divzero.trap_epc to be 8
    expect divzero.pc to be TRAP_VECTOR
    expect SimCpu.cpu_get_number(divzero, 2) to be 0

    set fault to SimCpu.cpu_run(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_li(1, -1), SimCpu.asm_lw(0, 1, 0), SimCpu.asm_halt()], 0), 2)
    expect fault.trap_active to be yes
    expect fault.trap_cause to be TRAP_MEMFAULT
    expect fault.trap_epc to be 4
    expect fault.pc to be TRAP_VECTOR
end

test "cpu: UART MMIO writes output and reports status"
    import SimCpu
    set words to [
        SimCpu.asm_li(1, 1016),
        SimCpu.asm_li(0, 72),
        SimCpu.asm_sb(0, 1, 0),
        SimCpu.asm_li(0, 105),
        SimCpu.asm_sb(0, 1, 0),
        SimCpu.asm_li(0, 10),
        SimCpu.asm_sb(0, 1, 0),
        SimCpu.asm_lw(2, 1, 5),
        SimCpu.asm_halt()
    ]
    set cpu to SimCpu.cpu_run_to_halt(SimCpu.cpu_load_program(SimCpu.new_cpu(), words, 0))
    expect SimCpu.cpu_uart_output(cpu) to be "Hi\n"
    expect cpu.uart.writes to be 3
    expect SimCpu.cpu_get_number(cpu, 2) to be 96
end

test "cpu: UART input and text helpers are bounded"
    import SimCpu
    set uart to SimCpu.uart_new()
    set uart to SimCpu.uart_write_text(uart, "AB")
    expect bytes_text(uart.out) to be "AB"
    set uart to SimCpu.uart_push_input(uart, "xy")
    expect SimCpu.uart_status(uart) to be 97
    set readOne to SimCpu.uart_read_byte(uart)
    expect readOne.value to be 120
    expect readOne.uart.rx_index to be 1
    set readTwo to SimCpu.uart_read_byte(readOne.uart)
    expect readTwo.value to be 121
    set empty to SimCpu.uart_read_byte(readTwo.uart)
    expect empty.value to be 0
    expect SimCpu.uart_status(empty.uart) to be 96
end

test "cpu: halted cpus stop advancing cycles"
    import SimCpu
    set halted to SimCpu.cpu_run(SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_halt()], 0), 1)
    expect halted.halted to be yes
    expect halted.cycles to be 1
    expect halted.pc to be 0
    set again to SimCpu.cpu_run(halted, 5)
    expect again.cycles to be 1
    set spinning to SimCpu.cpu_load_program(SimCpu.new_cpu(), [SimCpu.asm_jmp(-1), SimCpu.asm_halt()], 0)
    set spinning to SimCpu.cpu_run(spinning, 3)
    expect spinning.halted to be no
    expect spinning.cycles to be 3
end
