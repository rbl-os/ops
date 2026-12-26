module SimCpu
    constant LIMB_BASE to 65536
    constant LIMB_MASK to 65535
    constant OP_NOP to 0
    constant OP_HALT to 1
    constant OP_MOV to 2
    constant OP_LI to 3
    constant OP_ADD to 4
    constant OP_SUB to 5
    constant OP_AND to 6
    constant OP_OR to 7
    constant OP_XOR to 8
    constant OP_SHL to 9
    constant OP_SHR to 10
    constant OP_SAR to 11
    constant OP_MUL to 12
    constant OP_DIV to 13
    constant OP_REM to 14
    constant OP_ADDI to 15
    constant OP_ANDI to 16
    constant OP_ORI to 17
    constant OP_XORI to 18
    constant OP_SHLI to 19
    constant OP_SHRI to 20
    constant OP_SARI to 21
    constant OP_LW to 22
    constant OP_LB to 23
    constant OP_LH to 24
    constant OP_SW to 25
    constant OP_SB to 26
    constant OP_SH to 27
    constant OP_JMP to 28
    constant OP_JEQ to 29
    constant OP_JNE to 30
    constant OP_JLT to 31
    constant OP_JLE to 32
    constant OP_JGT to 33
    constant OP_JGE to 34
    constant OP_CALL to 35
    constant OP_RET to 36
    constant OP_TRAP to 37
    constant OP_TRAPRET to 38
    constant OP_ECALL to 39
    constant OP_RCAUSE to 40
    constant OP_REPC to 41
    constant OP_BREAK to 42
    constant OP_LIU to 43
    constant OP_LUI to 44
    constant TRAP_NONE to 0
    constant TRAP_ILLEGAL to 1
    constant TRAP_DIVZERO to 2
    constant TRAP_MEMFAULT to 3
    constant TRAP_BREAKPOINT to 4
    constant TRAP_SYSCALL to 5
    constant TRAP_SOFTWARE to 6
    constant TRAP_VECTOR to 256
    constant MEM_LIMIT to 1048576
    constant MMIO_UART_BASE to 1016
    constant MMIO_UART_SIZE to 8
    constant REG_RA to 15
    constant REG_SP to 14

    to list_set(v62_items, v62_index, v62_value)
        set v62_out to []
        set v62_i to 0
        for each v62_item in v62_items
            if v62_i is v62_index then
                set v62_out to push(v62_out, v62_value)
            else
                set v62_out to push(v62_out, v62_item)
            end
            set v62_i to v62_i + 1
        end
        give back v62_out
    end

    to u64_zero()
        give back [0, 0, 0, 0]
    end

    to u64_one()
        give back [1, 0, 0, 0]
    end

    to u64_all_ones()
        give back [65535, 65535, 65535, 65535]
    end

    to u64_add_detail(v157_a, v157_b)
        set v157_out to [0, 0, 0, 0]
        set v157_carry to 0
        for each v157_i from 0 to 3
            set v157_total to v157_a[v157_i] + v157_b[v157_i] + v157_carry
            set v157_out to list_set(v157_out, v157_i, v157_total mod LIMB_BASE)
            set v157_carry to floor(v157_total / LIMB_BASE)
        end
        give back {value: v157_out, carry: v157_carry}
    end

    to u64_add(v168_a, v168_b)
        give back u64_add_detail(v168_a, v168_b).value
    end

    to u64_bitwise(v237_a, v237_b, v237_kind)
        set v237_out to [0, 0, 0, 0]
        for each v237_i from 0 to 3
            set v237_x to v237_a[v237_i]
            set v237_y to v237_b[v237_i]
            set v237_value to 0
            set v237_place to 1
            repeat 16 times
                set v237_ax to v237_x mod 2
                set v237_by to v237_y mod 2
                set v237_take to no
                if v237_kind is "and" then
                    if v237_ax is 1 and v237_by is 1 then
                        set v237_take to yes
                    end
                else if v237_kind is "or" then
                    if v237_ax is 1 or v237_by is 1 then
                        set v237_take to yes
                    end
                else
                    if v237_ax != v237_by then
                        set v237_take to yes
                    end
                end
                if v237_take is yes then
                    set v237_value to v237_value + v237_place
                end
                set v237_x to floor(v237_x / 2)
                set v237_y to floor(v237_y / 2)
                set v237_place to v237_place * 2
            end
            set v237_out to list_set(v237_out, v237_i, v237_value)
        end
        give back v237_out
    end

    to u64_xor(v281_a, v281_b)
        give back u64_bitwise(v281_a, v281_b, "xor")
    end

    to u64_not(v285_a)
        give back u64_xor(v285_a, u64_all_ones())
    end

    to u64_neg(v192_a)
        give back u64_add(u64_not(v192_a), u64_one())
    end

    to u64_from_number(v88_n)
        set v88_value to v88_n
        set v88_negative to no
        if v88_value < 0 then
            set v88_negative to yes
            set v88_value to -v88_value
        end
        set v88_out to [0, 0, 0, 0]
        for each v88_i from 0 to 3
            set v88_out to list_set(v88_out, v88_i, v88_value mod LIMB_BASE)
            set v88_value to floor(v88_value / LIMB_BASE)
        end
        if v88_negative is yes then
            give back u64_neg(v88_out)
        end
        give back v88_out
    end

    to u64_to_number(v106_a)
        give back v106_a[0] + v106_a[1] * 65536 + v106_a[2] * 4294967296 + v106_a[3] * 281474976710656
    end

    to u64_from_parts(v110_hi, v110_lo)
        set v110_out to [0, 0, 0, 0]
        set v110_out to list_set(v110_out, 0, v110_lo mod LIMB_BASE)
        set v110_out to list_set(v110_out, 1, floor(v110_lo / LIMB_BASE) mod LIMB_BASE)
        set v110_out to list_set(v110_out, 2, v110_hi mod LIMB_BASE)
        set v110_out to list_set(v110_out, 3, floor(v110_hi / LIMB_BASE) mod LIMB_BASE)
        give back v110_out
    end

    to u64_from_bytes(v119_items_)
        set v119_out to [0, 0, 0, 0]
        for each v119_i from 0 to 3
            set v119_lo to v119_items_[v119_i * 2]
            set v119_hi to v119_items_[v119_i * 2 + 1]
            set v119_out to list_set(v119_out, v119_i, v119_lo + v119_hi * 256)
        end
        give back v119_out
    end

    to u64_to_bytes(v129_a)
        set v129_out to []
        for each v129_i from 0 to 3
            set v129_out to push(v129_out, v129_a[v129_i] mod 256)
            set v129_out to push(v129_out, floor(v129_a[v129_i] / 256) mod 256)
        end
        give back v129_out
    end

    to u64_from_hex(v138_text_)
        set v138_s to lowercase(v138_text_)
        if starts_with(v138_s, "0x") then
            set v138_s to text.slice(v138_s, 2, length(v138_s) - 2)
        end
        if length(v138_s) > 16 then
            give back 1 / 0
        end
        set v138_pad to 16 - length(v138_s)
        repeat v138_pad times
            set v138_s to "0" + v138_s
        end
        give back u64_from_bytes(reverse(hex_decode(v138_s)))
    end

    to u64_to_hex(v153_a)
        give back "0x" + hex_encode(reverse(u64_to_bytes(v153_a)))
    end

    to u64_sub_detail(v172_a, v172_b)
        set v172_out to [0, 0, 0, 0]
        set v172_borrow to 0
        for each v172_i from 0 to 3
            set v172_diff to v172_a[v172_i] - v172_b[v172_i] - v172_borrow
            if v172_diff < 0 then
                set v172_diff to v172_diff + LIMB_BASE
                set v172_borrow to 1
            else
                set v172_borrow to 0
            end
            set v172_out to list_set(v172_out, v172_i, v172_diff)
        end
        give back {value: v172_out, borrow: v172_borrow}
    end

    to u64_sub(v188_a, v188_b)
        give back u64_sub_detail(v188_a, v188_b).value
    end

    to u64_mul(v196_a, v196_b)
        set v196_product to [0, 0, 0, 0, 0, 0, 0, 0]
        for each v196_i from 0 to 3
            for each v196_j from 0 to 3
                set v196_k to v196_i + v196_j
                set v196_product to list_set(v196_product, v196_k, v196_product[v196_k] + v196_a[v196_i] * v196_b[v196_j])
            end
        end
        set v196_carry to 0
        for each v196_k from 0 to 7
            set v196_total to v196_product[v196_k] + v196_carry
            set v196_product to list_set(v196_product, v196_k, v196_total mod LIMB_BASE)
            set v196_carry to floor(v196_total / LIMB_BASE)
        end
        give back [v196_product[0], v196_product[1], v196_product[2], v196_product[3]]
    end

    to u64_bit(v213_a, v213_index)
        set v213_limb_index to floor(v213_index / 16)
        set v213_bit_index to v213_index mod 16
        set v213_place to 1
        repeat v213_bit_index times
            set v213_place to v213_place * 2
        end
        give back floor(v213_a[v213_limb_index] / v213_place) mod 2
    end

    to u64_set_bit(v223_a, v223_index)
        set v223_limb_index to floor(v223_index / 16)
        set v223_bit_index to v223_index mod 16
        set v223_place to 1
        repeat v223_bit_index times
            set v223_place to v223_place * 2
        end
        set v223_limb to v223_a[v223_limb_index]
        if u64_bit(v223_a, v223_index) is 0 then
            set v223_limb to v223_limb + v223_place
        end
        give back list_set(v223_a, v223_limb_index, v223_limb)
    end

    to u64_and(v273_a, v273_b)
        give back u64_bitwise(v273_a, v273_b, "and")
    end

    to u64_or(v277_a, v277_b)
        give back u64_bitwise(v277_a, v277_b, "or")
    end

    to u64_shl1(v289_a)
        set v289_out to [0, 0, 0, 0]
        set v289_carry to 0
        for each v289_i from 0 to 3
            set v289_total to v289_a[v289_i] * 2 + v289_carry
            set v289_out to list_set(v289_out, v289_i, v289_total mod LIMB_BASE)
            set v289_carry to floor(v289_total / LIMB_BASE)
        end
        give back v289_out
    end

    to u64_shr1(v300_a)
        set v300_out to [0, 0, 0, 0]
        set v300_borrow to 0
        for each v300_i from 3 to 0 by -1
            set v300_total to v300_a[v300_i] + v300_borrow * LIMB_BASE
            set v300_out to list_set(v300_out, v300_i, floor(v300_total / 2))
            set v300_borrow to v300_total mod 2
        end
        give back v300_out
    end

    to u64_shl(v311_a, v311_n)
        if v311_n <= 0 then
            give back v311_a
        end
        if v311_n >= 64 then
            give back u64_zero()
        end
        set v311_out to v311_a
        repeat v311_n times
            set v311_out to u64_shl1(v311_out)
        end
        give back v311_out
    end

    to u64_shr(v325_a, v325_n)
        if v325_n <= 0 then
            give back v325_a
        end
        if v325_n >= 64 then
            give back u64_zero()
        end
        set v325_out to v325_a
        repeat v325_n times
            set v325_out to u64_shr1(v325_out)
        end
        give back v325_out
    end

    to u64_is_neg(v361_a)
        if v361_a[3] >= 32768 then
            give back yes
        end
        give back no
    end

    to u64_sar(v339_a, v339_n)
        if v339_n <= 0 then
            give back v339_a
        end
        if u64_is_neg(v339_a) is no then
            give back u64_shr(v339_a, v339_n)
        end
        if v339_n >= 64 then
            give back u64_all_ones()
        end
        set v339_out to u64_shr(v339_a, v339_n)
        set v339_mask to u64_shl(u64_all_ones(), 64 - v339_n)
        give back u64_or(v339_out, v339_mask)
    end

    to u64_is_zero(v354_a)
        if v354_a[0] is 0 and v354_a[1] is 0 and v354_a[2] is 0 and v354_a[3] is 0 then
            give back yes
        end
        give back no
    end

    to u64_ucmp(v368_a, v368_b)
        for each v368_i from 3 to 0 by -1
            if v368_a[v368_i] < v368_b[v368_i] then
                give back -1
            end
            if v368_a[v368_i] > v368_b[v368_i] then
                give back 1
            end
        end
        give back 0
    end

    to u64_scmp(v380_a, v380_b)
        set v380_a_neg to u64_is_neg(v380_a)
        set v380_b_neg to u64_is_neg(v380_b)
        if v380_a_neg is v380_b_neg then
            give back u64_ucmp(v380_a, v380_b)
        end
        if v380_a_neg is yes then
            give back -1
        end
        give back 1
    end

    to u64_divmod(v392_a, v392_b)
        if u64_is_zero(v392_b) is yes then
            give back 1 / 0
        end
        set v392_quotient to u64_zero()
        set v392_remainder to u64_zero()
        for each v392_i from 63 to 0 by -1
            set v392_remainder to u64_shl1(v392_remainder)
            if u64_bit(v392_a, v392_i) is 1 then
                set v392_remainder to u64_or(v392_remainder, u64_one())
            end
            if u64_ucmp(v392_remainder, v392_b) >= 0 then
                set v392_remainder to u64_sub(v392_remainder, v392_b)
                set v392_quotient to u64_set_bit(v392_quotient, v392_i)
            end
        end
        give back {quotient: v392_quotient, remainder: v392_remainder}
    end

    to u64_sdivmod(v411_a, v411_b)
        set v411_a_neg to u64_is_neg(v411_a)
        set v411_b_neg to u64_is_neg(v411_b)
        set v411_aa to v411_a
        set v411_bb to v411_b
        if v411_a_neg is yes then
            set v411_aa to u64_neg(v411_a)
        end
        if v411_b_neg is yes then
            set v411_bb to u64_neg(v411_b)
        end
        set v411_qr to u64_divmod(v411_aa, v411_bb)
        set v411_quotient to v411_qr.quotient
        set v411_remainder to v411_qr.remainder
        if v411_a_neg != v411_b_neg then
            set v411_quotient to u64_neg(v411_quotient)
        end
        if v411_a_neg is yes then
            set v411_remainder to u64_neg(v411_remainder)
        end
        give back {quotient: v411_quotient, remainder: v411_remainder}
    end

    to u64_div(v434_a, v434_b)
        give back u64_sdivmod(v434_a, v434_b).quotient
    end

    to u64_rem(v438_a, v438_b)
        give back u64_sdivmod(v438_a, v438_b).remainder
    end

    to decode(v442_word)
        set v442_opcode to floor(v442_word / 16777216) mod 256
        set v442_rd to floor(v442_word / 1048576) mod 16
        set v442_rs1 to floor(v442_word / 65536) mod 16
        set v442_rs2 to floor(v442_word / 4096) mod 16
        set v442_imm_u to v442_word mod 4096
        set v442_imm to v442_imm_u
        if v442_imm_u >= 2048 then
            set v442_imm to v442_imm_u - 4096
        end
        give back {opcode: v442_opcode, rd: v442_rd, rs1: v442_rs1, rs2: v442_rs2, imm: v442_imm, imm_u: v442_imm_u}
    end

    to ins_r(v455_op, v455_rd, v455_rs1, v455_rs2)
        give back v455_op * 16777216 + v455_rd * 1048576 + v455_rs1 * 65536 + v455_rs2 * 4096
    end

    to ins_i(v459_op, v459_rd, v459_rs1, v459_imm)
        set v459_bits to v459_imm mod 4096
        if v459_bits < 0 then
            set v459_bits to v459_bits + 4096
        end
        give back v459_op * 16777216 + v459_rd * 1048576 + v459_rs1 * 65536 + v459_bits
    end

    to ins_b(v467_op, v467_rs1, v467_rs2, v467_offset)
        set v467_bits to v467_offset mod 4096
        if v467_bits < 0 then
            set v467_bits to v467_bits + 4096
        end
        give back v467_op * 16777216 + v467_rs1 * 65536 + v467_rs2 * 4096 + v467_bits
    end

    to asm_nop()
        give back ins_r(OP_NOP, 0, 0, 0)
    end

    to asm_halt()
        give back ins_r(OP_HALT, 0, 0, 0)
    end

    to asm_mov(v483_rd, v483_rs1)
        give back ins_r(OP_MOV, v483_rd, v483_rs1, 0)
    end

    to asm_li(v487_rd, v487_imm)
        give back ins_i(OP_LI, v487_rd, 0, v487_imm)
    end

    to asm_liu(v491_rd, v491_imm)
        give back ins_i(OP_LIU, v491_rd, 0, v491_imm)
    end

    to asm_lui(v495_rd, v495_imm)
        give back ins_i(OP_LUI, v495_rd, 0, v495_imm)
    end

    to asm_add(v499_rd, v499_rs1, v499_rs2)
        give back ins_r(OP_ADD, v499_rd, v499_rs1, v499_rs2)
    end

    to asm_sub(v503_rd, v503_rs1, v503_rs2)
        give back ins_r(OP_SUB, v503_rd, v503_rs1, v503_rs2)
    end

    to asm_and(v507_rd, v507_rs1, v507_rs2)
        give back ins_r(OP_AND, v507_rd, v507_rs1, v507_rs2)
    end

    to asm_or(v511_rd, v511_rs1, v511_rs2)
        give back ins_r(OP_OR, v511_rd, v511_rs1, v511_rs2)
    end

    to asm_xor(v515_rd, v515_rs1, v515_rs2)
        give back ins_r(OP_XOR, v515_rd, v515_rs1, v515_rs2)
    end

    to asm_shl(v519_rd, v519_rs1, v519_rs2)
        give back ins_r(OP_SHL, v519_rd, v519_rs1, v519_rs2)
    end

    to asm_shr(v523_rd, v523_rs1, v523_rs2)
        give back ins_r(OP_SHR, v523_rd, v523_rs1, v523_rs2)
    end

    to asm_sar(v527_rd, v527_rs1, v527_rs2)
        give back ins_r(OP_SAR, v527_rd, v527_rs1, v527_rs2)
    end

    to asm_mul(v531_rd, v531_rs1, v531_rs2)
        give back ins_r(OP_MUL, v531_rd, v531_rs1, v531_rs2)
    end

    to asm_div(v535_rd, v535_rs1, v535_rs2)
        give back ins_r(OP_DIV, v535_rd, v535_rs1, v535_rs2)
    end

    to asm_rem(v539_rd, v539_rs1, v539_rs2)
        give back ins_r(OP_REM, v539_rd, v539_rs1, v539_rs2)
    end

    to asm_addi(v543_rd, v543_rs1, v543_imm)
        give back ins_i(OP_ADDI, v543_rd, v543_rs1, v543_imm)
    end

    to asm_andi(v547_rd, v547_rs1, v547_imm)
        give back ins_i(OP_ANDI, v547_rd, v547_rs1, v547_imm)
    end

    to asm_ori(v551_rd, v551_rs1, v551_imm)
        give back ins_i(OP_ORI, v551_rd, v551_rs1, v551_imm)
    end

    to asm_xori(v555_rd, v555_rs1, v555_imm)
        give back ins_i(OP_XORI, v555_rd, v555_rs1, v555_imm)
    end

    to asm_shli(v559_rd, v559_rs1, v559_imm)
        give back ins_i(OP_SHLI, v559_rd, v559_rs1, v559_imm)
    end

    to asm_shri(v563_rd, v563_rs1, v563_imm)
        give back ins_i(OP_SHRI, v563_rd, v563_rs1, v563_imm)
    end

    to asm_sari(v567_rd, v567_rs1, v567_imm)
        give back ins_i(OP_SARI, v567_rd, v567_rs1, v567_imm)
    end

    to asm_lw(v571_rd, v571_base, v571_offset)
        give back ins_i(OP_LW, v571_rd, v571_base, v571_offset)
    end

    to asm_lb(v575_rd, v575_base, v575_offset)
        give back ins_i(OP_LB, v575_rd, v575_base, v575_offset)
    end

    to asm_lh(v579_rd, v579_base, v579_offset)
        give back ins_i(OP_LH, v579_rd, v579_base, v579_offset)
    end

    to asm_sw(v583_rs2, v583_base, v583_offset)
        give back ins_i(OP_SW, 0, v583_base, v583_offset) + v583_rs2 * 4096
    end

    to asm_sb(v587_rs2, v587_base, v587_offset)
        give back ins_i(OP_SB, 0, v587_base, v587_offset) + v587_rs2 * 4096
    end

    to asm_sh(v591_rs2, v591_base, v591_offset)
        give back ins_i(OP_SH, 0, v591_base, v591_offset) + v591_rs2 * 4096
    end

    to asm_jmp(v595_offset)
        give back ins_b(OP_JMP, 0, 0, v595_offset)
    end

    to asm_jeq(v599_rs1, v599_rs2, v599_offset)
        give back ins_b(OP_JEQ, v599_rs1, v599_rs2, v599_offset)
    end

    to asm_jne(v603_rs1, v603_rs2, v603_offset)
        give back ins_b(OP_JNE, v603_rs1, v603_rs2, v603_offset)
    end

    to asm_jlt(v607_rs1, v607_rs2, v607_offset)
        give back ins_b(OP_JLT, v607_rs1, v607_rs2, v607_offset)
    end

    to asm_jle(v611_rs1, v611_rs2, v611_offset)
        give back ins_b(OP_JLE, v611_rs1, v611_rs2, v611_offset)
    end

    to asm_jgt(v615_rs1, v615_rs2, v615_offset)
        give back ins_b(OP_JGT, v615_rs1, v615_rs2, v615_offset)
    end

    to asm_jge(v619_rs1, v619_rs2, v619_offset)
        give back ins_b(OP_JGE, v619_rs1, v619_rs2, v619_offset)
    end

    to asm_call(v623_offset)
        give back ins_b(OP_CALL, 0, 0, v623_offset) + REG_RA * 1048576
    end

    to asm_ret()
        give back ins_r(OP_RET, 0, REG_RA, 0)
    end

    to asm_trap(v631_cause)
        give back ins_i(OP_TRAP, 0, 0, v631_cause)
    end

    to asm_trapret()
        give back ins_r(OP_TRAPRET, 0, 0, 0)
    end

    to asm_ecall()
        give back ins_r(OP_ECALL, 0, 0, 0)
    end

    to asm_break()
        give back ins_r(OP_BREAK, 0, 0, 0)
    end

    to asm_rcause(v647_rd)
        give back ins_r(OP_RCAUSE, v647_rd, 0, 0)
    end

    to asm_repc(v651_rd)
        give back ins_r(OP_REPC, v651_rd, 0, 0)
    end

    to mem_read_byte(v655_mem, v655_addr)
        set v655_i to length(v655_mem) - 1
        while v655_i >= 0
            set v655_entry to v655_mem[v655_i]
            if v655_entry.addr is v655_addr then
                give back v655_entry.value
            end
            set v655_i to v655_i - 1
        end
        give back 0
    end

    to mem_write_byte(v667_mem, v667_addr, v667_value)
        set v667_byte to floor(v667_value) mod 256
        set v667_out to []
        set v667_replaced to no
        for each v667_entry in v667_mem
            if v667_entry.addr is v667_addr then
                set v667_out to push(v667_out, {addr: v667_addr, value: v667_byte})
                set v667_replaced to yes
            else
                set v667_out to push(v667_out, v667_entry)
            end
        end
        if v667_replaced is no then
            set v667_out to push(v667_out, {addr: v667_addr, value: v667_byte})
        end
        give back v667_out
    end

    to mem_read_u32(v685_mem, v685_addr)
        set v685_value to 0
        set v685_place to 1
        for each v685_i from 0 to 3
            set v685_value to v685_value + mem_read_byte(v685_mem, v685_addr + v685_i) * v685_place
            set v685_place to v685_place * 256
        end
        give back v685_value
    end

    to mem_write_u32(v695_mem, v695_addr, v695_value)
        set v695_out to v695_mem
        set v695_remaining to v695_value
        for each v695_i from 0 to 3
            set v695_out to mem_write_byte(v695_out, v695_addr + v695_i, v695_remaining mod 256)
            set v695_remaining to floor(v695_remaining / 256)
        end
        give back v695_out
    end

    to mem_read_u64(v705_mem, v705_addr)
        set v705_bytes to []
        for each v705_i from 0 to 7
            set v705_bytes to push(v705_bytes, mem_read_byte(v705_mem, v705_addr + v705_i))
        end
        give back u64_from_bytes(v705_bytes)
    end

    to mem_write_u64(v713_mem, v713_addr, v713_value)
        set v713_out to v713_mem
        set v713_bytes to u64_to_bytes(v713_value)
        for each v713_i from 0 to 7
            set v713_out to mem_write_byte(v713_out, v713_addr + v713_i, v713_bytes[v713_i])
        end
        give back v713_out
    end

    to uart_new()
        give back {base: MMIO_UART_BASE, out: [], rx: [], rx_index: 0, regs: [0, 0, 0, 0, 0, 0, 0, 0], writes: 0}
    end

    to uart_status(v726_uart)
        set v726_status to 96
        if v726_uart.rx_index < length(v726_uart.rx) then
            set v726_status to v726_status + 1
        end
        give back v726_status
    end

    to uart_write_byte(v734_uart, v734_value)
        set v734_uart.out to push(v734_uart.out, floor(v734_value) mod 256)
        set v734_uart.writes to v734_uart.writes + 1
        give back v734_uart
    end

    to uart_write_text(v740_uart, v740_text_)
        set v740_bytes to bytes_from_text(v740_text_)
        for each v740_b in v740_bytes
            set v740_uart to uart_write_byte(v740_uart, v740_b)
        end
        give back v740_uart
    end

    to uart_read_byte(v748_uart)
        set v748_value to 0
        if v748_uart.rx_index < length(v748_uart.rx) then
            set v748_value to v748_uart.rx[v748_uart.rx_index]
            set v748_uart.rx_index to v748_uart.rx_index + 1
        end
        give back {value: v748_value, uart: v748_uart}
    end

    to uart_push_input(v757_uart, v757_text_)
        set v757_bytes to bytes_from_text(v757_text_)
        for each v757_b in v757_bytes
            set v757_uart.rx to push(v757_uart.rx, v757_b)
        end
        give back v757_uart
    end

    to is_uart_addr(v765_addr)
        if v765_addr >= MMIO_UART_BASE and v765_addr < MMIO_UART_BASE + MMIO_UART_SIZE then
            give back yes
        end
        give back no
    end

    to new_cpu()
        set v772_regs to []
        repeat 16 times
            set v772_regs to push(v772_regs, u64_zero())
        end
        give back {
            regs: v772_regs,
            pc: 0,
            flags: {zero: yes, carry: no, negative: no, overflow: no},
            halted: no,
            cycles: 0,
            ir: 0,
            mem: [],
            uart: uart_new(),
            trap_active: no,
            trap_cause: TRAP_NONE,
            trap_epc: 0,
            trap_count: 0,
            trap_vector: TRAP_VECTOR
        }
    end

    to make_cpu()
        give back new_cpu()
    end

    to cpu_set_reg(v798_cpu, v798_index, v798_limbs)
        set v798_cpu.regs to list_set(v798_cpu.regs, v798_index, v798_limbs)
        give back v798_cpu
    end

    to cpu_set_number(v803_cpu, v803_index, v803_n)
        set v803_cpu.regs to list_set(v803_cpu.regs, v803_index, u64_from_number(v803_n))
        give back v803_cpu
    end

    to cpu_reg(v808_cpu, v808_index)
        give back v808_cpu.regs[v808_index]
    end

    to cpu_reg_number(v812_cpu, v812_index)
        give back u64_to_number(v812_cpu.regs[v812_index])
    end

    to cpu_get_reg(v816_cpu, v816_index)
        give back v816_cpu.regs[v816_index]
    end

    to cpu_get_number(v820_cpu, v820_index)
        give back u64_to_number(v820_cpu.regs[v820_index])
    end

    to cpu_set_pc(v824_cpu, v824_pc)
        set v824_cpu.pc to v824_pc
        give back v824_cpu
    end

    to cpu_write_reg(v829_cpu, v829_index, v829_limbs)
        set v829_cpu.regs to list_set(v829_cpu.regs, v829_index, v829_limbs)
        set v829_cpu.flags to {zero: u64_is_zero(v829_limbs), carry: no, negative: u64_is_neg(v829_limbs), overflow: no}
        give back v829_cpu
    end

    to cpu_set_flags(v835_cpu, v835_result, v835_carry, v835_overflow)
        set v835_cpu.flags to {zero: u64_is_zero(v835_result), carry: v835_carry, negative: u64_is_neg(v835_result), overflow: v835_overflow}
        give back v835_cpu
    end

    to cpu_load_word(v840_cpu, v840_addr, v840_word)
        set v840_cpu.mem to mem_write_u32(v840_cpu.mem, v840_addr, v840_word)
        give back v840_cpu
    end

    to cpu_load_program(v845_cpu, v845_words, v845_base)
        set v845_cpu.pc to v845_base
        set v845_addr to v845_base
        for each v845_word in v845_words
            set v845_cpu.mem to mem_write_u32(v845_cpu.mem, v845_addr, v845_word)
            set v845_addr to v845_addr + 4
        end
        give back v845_cpu
    end

    to cpu_take_trap(v855_cpu, v855_cause, v855_epc)
        set v855_cpu.trap_active to yes
        set v855_cpu.trap_cause to v855_cause
        set v855_cpu.trap_epc to v855_epc
        set v855_cpu.trap_count to v855_cpu.trap_count + 1
        set v855_cpu.pc to v855_cpu.trap_vector
        give back v855_cpu
    end

    to cpu_load(v864_cpu, v864_addr, v864_size, v864_here)
        if v864_addr < 0 or v864_addr >= MEM_LIMIT then
            give back {cpu: cpu_take_trap(v864_cpu, TRAP_MEMFAULT, v864_here), fault: yes}
        end
        if is_uart_addr(v864_addr) is yes then
            set v864_offset to v864_addr - MMIO_UART_BASE
            if v864_offset is 5 then
                give back {cpu: v864_cpu, value: u64_from_number(uart_status(v864_cpu.uart)), fault: no}
            end
            if v864_offset is 0 then
                set v864_read to uart_read_byte(v864_cpu.uart)
                set v864_cpu.uart to v864_read.uart
                give back {cpu: v864_cpu, value: u64_from_number(v864_read.value), fault: no}
            end
            give back {cpu: v864_cpu, value: u64_from_number(v864_cpu.uart.regs[v864_offset]), fault: no}
        end
        if v864_size is 1 then
            give back {cpu: v864_cpu, value: u64_from_number(mem_read_byte(v864_cpu.mem, v864_addr)), fault: no}
        end
        if v864_size is 2 then
            set v864_value to mem_read_byte(v864_cpu.mem, v864_addr) + mem_read_byte(v864_cpu.mem, v864_addr + 1) * 256
            give back {cpu: v864_cpu, value: u64_from_number(v864_value), fault: no}
        end
        give back {cpu: v864_cpu, value: mem_read_u64(v864_cpu.mem, v864_addr), fault: no}
    end

    to cpu_store(v890_cpu, v890_addr, v890_size, v890_value, v890_here)
        if v890_addr < 0 or v890_addr >= MEM_LIMIT then
            give back {cpu: cpu_take_trap(v890_cpu, TRAP_MEMFAULT, v890_here), fault: yes}
        end
        if is_uart_addr(v890_addr) is yes then
            set v890_offset to v890_addr - MMIO_UART_BASE
            if v890_offset is 0 then
                set v890_cpu.uart to uart_write_byte(v890_cpu.uart, u64_to_number(v890_value) mod 256)
            else
                set v890_uart to v890_cpu.uart
                set v890_uart.regs to list_set(v890_uart.regs, v890_offset, u64_to_number(v890_value) mod 256)
                set v890_cpu.uart to v890_uart
            end
            give back {cpu: v890_cpu, fault: no}
        end
        if v890_size is 1 then
            set v890_cpu.mem to mem_write_byte(v890_cpu.mem, v890_addr, u64_to_number(v890_value) mod 256)
        else if v890_size is 2 then
            set v890_low to u64_to_number(v890_value) mod 65536
            set v890_cpu.mem to mem_write_byte(v890_cpu.mem, v890_addr, v890_low mod 256)
            set v890_cpu.mem to mem_write_byte(v890_cpu.mem, v890_addr + 1, floor(v890_low / 256) mod 256)
        else
            set v890_cpu.mem to mem_write_u64(v890_cpu.mem, v890_addr, v890_value)
        end
        give back {cpu: v890_cpu, fault: no}
    end

    to cpu_execute(v917_cpu, v917_d)
        set v917_op to v917_d.opcode
        set v917_here to v917_cpu.pc
        set v917_cpu.pc to v917_here + 4
        if v917_op is OP_HALT then
            set v917_cpu.halted to yes
            set v917_cpu.pc to v917_here
            give back v917_cpu
        end
        if v917_op is OP_NOP then
            give back v917_cpu
        end
        if v917_op is OP_MOV then
            give back cpu_write_reg(v917_cpu, v917_d.rd, v917_cpu.regs[v917_d.rs1])
        end
        if v917_op is OP_LI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_from_number(v917_d.imm))
        end
        if v917_op is OP_LIU then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_from_number(v917_d.imm_u))
        end
        if v917_op is OP_LUI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_from_number(v917_d.imm_u * 65536))
        end
        if v917_op is OP_ADD then
            set v917_a to v917_cpu.regs[v917_d.rs1]
            set v917_b to v917_cpu.regs[v917_d.rs2]
            set v917_detail to u64_add_detail(v917_a, v917_b)
            set v917_result to v917_detail.value
            set v917_overflow to no
            if u64_is_neg(v917_a) is u64_is_neg(v917_b) then
                if u64_is_neg(v917_result) != u64_is_neg(v917_a) then
                    set v917_overflow to yes
                end
            end
            set v917_carry to no
            if v917_detail.carry > 0 then
                set v917_carry to yes
            end
            set v917_cpu.regs to list_set(v917_cpu.regs, v917_d.rd, v917_result)
            give back cpu_set_flags(v917_cpu, v917_result, v917_carry, v917_overflow)
        end
        if v917_op is OP_ADDI then
            set v917_a to v917_cpu.regs[v917_d.rs1]
            set v917_b to u64_from_number(v917_d.imm)
            set v917_detail to u64_add_detail(v917_a, v917_b)
            set v917_result to v917_detail.value
            set v917_overflow to no
            if u64_is_neg(v917_a) is u64_is_neg(v917_b) then
                if u64_is_neg(v917_result) != u64_is_neg(v917_a) then
                    set v917_overflow to yes
                end
            end
            set v917_carry to no
            if v917_detail.carry > 0 then
                set v917_carry to yes
            end
            set v917_cpu.regs to list_set(v917_cpu.regs, v917_d.rd, v917_result)
            give back cpu_set_flags(v917_cpu, v917_result, v917_carry, v917_overflow)
        end
        if v917_op is OP_SUB then
            set v917_a to v917_cpu.regs[v917_d.rs1]
            set v917_b to v917_cpu.regs[v917_d.rs2]
            set v917_detail to u64_sub_detail(v917_a, v917_b)
            set v917_result to v917_detail.value
            set v917_overflow to no
            if u64_is_neg(v917_a) != u64_is_neg(v917_b) then
                if u64_is_neg(v917_result) != u64_is_neg(v917_a) then
                    set v917_overflow to yes
                end
            end
            set v917_borrow to no
            if v917_detail.borrow > 0 then
                set v917_borrow to yes
            end
            set v917_cpu.regs to list_set(v917_cpu.regs, v917_d.rd, v917_result)
            give back cpu_set_flags(v917_cpu, v917_result, v917_borrow, v917_overflow)
        end
        if v917_op is OP_AND then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_and(v917_cpu.regs[v917_d.rs1], v917_cpu.regs[v917_d.rs2]))
        end
        if v917_op is OP_ANDI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_and(v917_cpu.regs[v917_d.rs1], u64_from_number(v917_d.imm)))
        end
        if v917_op is OP_OR then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_or(v917_cpu.regs[v917_d.rs1], v917_cpu.regs[v917_d.rs2]))
        end
        if v917_op is OP_ORI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_or(v917_cpu.regs[v917_d.rs1], u64_from_number(v917_d.imm)))
        end
        if v917_op is OP_XOR then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_xor(v917_cpu.regs[v917_d.rs1], v917_cpu.regs[v917_d.rs2]))
        end
        if v917_op is OP_XORI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_xor(v917_cpu.regs[v917_d.rs1], u64_from_number(v917_d.imm)))
        end
        if v917_op is OP_SHL then
            set v917_amount to u64_to_number(v917_cpu.regs[v917_d.rs2]) mod 64
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_shl(v917_cpu.regs[v917_d.rs1], v917_amount))
        end
        if v917_op is OP_SHLI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_shl(v917_cpu.regs[v917_d.rs1], v917_d.imm_u mod 64))
        end
        if v917_op is OP_SHR then
            set v917_amount to u64_to_number(v917_cpu.regs[v917_d.rs2]) mod 64
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_shr(v917_cpu.regs[v917_d.rs1], v917_amount))
        end
        if v917_op is OP_SHRI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_shr(v917_cpu.regs[v917_d.rs1], v917_d.imm_u mod 64))
        end
        if v917_op is OP_SAR then
            set v917_amount to u64_to_number(v917_cpu.regs[v917_d.rs2]) mod 64
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_sar(v917_cpu.regs[v917_d.rs1], v917_amount))
        end
        if v917_op is OP_SARI then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_sar(v917_cpu.regs[v917_d.rs1], v917_d.imm_u mod 64))
        end
        if v917_op is OP_MUL then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_mul(v917_cpu.regs[v917_d.rs1], v917_cpu.regs[v917_d.rs2]))
        end
        if v917_op is OP_DIV then
            if u64_is_zero(v917_cpu.regs[v917_d.rs2]) is yes then
                give back cpu_take_trap(v917_cpu, TRAP_DIVZERO, v917_here)
            end
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_div(v917_cpu.regs[v917_d.rs1], v917_cpu.regs[v917_d.rs2]))
        end
        if v917_op is OP_REM then
            if u64_is_zero(v917_cpu.regs[v917_d.rs2]) is yes then
                give back cpu_take_trap(v917_cpu, TRAP_DIVZERO, v917_here)
            end
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_rem(v917_cpu.regs[v917_d.rs1], v917_cpu.regs[v917_d.rs2]))
        end
        if v917_op is OP_LW or v917_op is OP_LB or v917_op is OP_LH then
            set v917_addr to u64_to_number(v917_cpu.regs[v917_d.rs1]) + v917_d.imm
            set v917_size to 8
            if v917_op is OP_LB then
                set v917_size to 1
            else if v917_op is OP_LH then
                set v917_size to 2
            end
            set v917_loaded to cpu_load(v917_cpu, v917_addr, v917_size, v917_here)
            if v917_loaded.fault is yes then
                give back v917_loaded.cpu
            end
            give back cpu_write_reg(v917_loaded.cpu, v917_d.rd, v917_loaded.value)
        end
        if v917_op is OP_SW or v917_op is OP_SB or v917_op is OP_SH then
            set v917_addr to u64_to_number(v917_cpu.regs[v917_d.rs1]) + v917_d.imm
            set v917_size to 8
            if v917_op is OP_SB then
                set v917_size to 1
            else if v917_op is OP_SH then
                set v917_size to 2
            end
            set v917_stored to cpu_store(v917_cpu, v917_addr, v917_size, v917_cpu.regs[v917_d.rs2], v917_here)
            give back v917_stored.cpu
        end
        if v917_op is OP_JMP then
            set v917_cpu.pc to v917_here + v917_d.imm * 4
            give back v917_cpu
        end
        if v917_op is OP_JEQ or v917_op is OP_JNE or v917_op is OP_JLT or v917_op is OP_JLE or v917_op is OP_JGT or v917_op is OP_JGE then
            set v917_a to v917_cpu.regs[v917_d.rs1]
            set v917_b to v917_cpu.regs[v917_d.rs2]
            set v917_take to no
            set v917_cmp to u64_scmp(v917_a, v917_b)
            if v917_op is OP_JEQ and v917_cmp is 0 then
                set v917_take to yes
            else if v917_op is OP_JNE and v917_cmp != 0 then
                set v917_take to yes
            else if v917_op is OP_JLT and v917_cmp < 0 then
                set v917_take to yes
            else if v917_op is OP_JLE and v917_cmp <= 0 then
                set v917_take to yes
            else if v917_op is OP_JGT and v917_cmp > 0 then
                set v917_take to yes
            else if v917_op is OP_JGE and v917_cmp >= 0 then
                set v917_take to yes
            end
            if v917_take is yes then
                set v917_cpu.pc to v917_here + v917_d.imm * 4
            end
            give back v917_cpu
        end
        if v917_op is OP_CALL then
            set v917_cpu.regs to list_set(v917_cpu.regs, v917_d.rd, u64_from_number(v917_here + 4))
            set v917_cpu.pc to v917_here + v917_d.imm * 4
            give back v917_cpu
        end
        if v917_op is OP_RET then
            set v917_cpu.pc to u64_to_number(v917_cpu.regs[v917_d.rs1])
            give back v917_cpu
        end
        if v917_op is OP_TRAP then
            give back cpu_take_trap(v917_cpu, v917_d.imm_u, v917_here + 4)
        end
        if v917_op is OP_ECALL then
            give back cpu_take_trap(v917_cpu, TRAP_SYSCALL, v917_here + 4)
        end
        if v917_op is OP_BREAK then
            give back cpu_take_trap(v917_cpu, TRAP_BREAKPOINT, v917_here + 4)
        end
        if v917_op is OP_TRAPRET then
            set v917_target to v917_cpu.trap_epc
            set v917_cpu.trap_active to no
            set v917_cpu.pc to v917_target
            give back v917_cpu
        end
        if v917_op is OP_RCAUSE then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_from_number(v917_cpu.trap_cause))
        end
        if v917_op is OP_REPC then
            give back cpu_write_reg(v917_cpu, v917_d.rd, u64_from_number(v917_cpu.trap_epc))
        end
        give back cpu_take_trap(v917_cpu, TRAP_ILLEGAL, v917_here)
    end

    to cpu_step(v1134_cpu)
        if v1134_cpu.halted is yes then
            give back v1134_cpu
        end
        set v1134_word to mem_read_u32(v1134_cpu.mem, v1134_cpu.pc)
        set v1134_d to decode(v1134_word)
        set v1134_cpu.ir to v1134_word
        set v1134_cpu to cpu_execute(v1134_cpu, v1134_d)
        set v1134_cpu.cycles to v1134_cpu.cycles + 1
        give back v1134_cpu
    end

    to cpu_run(v1146_cpu, v1146_limit)
        set v1146_steps to 0
        while v1146_cpu.halted is no and v1146_steps < v1146_limit
            set v1146_cpu to cpu_step(v1146_cpu)
            set v1146_steps to v1146_steps + 1
        end
        give back v1146_cpu
    end

    to cpu_run_to_halt(v1155_cpu)
        give back cpu_run(v1155_cpu, 10000)
    end

    to cpu_uart_output(v1159_cpu)
        give back bytes_text(v1159_cpu.uart.out)
    end

    to cpu_trap_pending(v1163_cpu)
        give back v1163_cpu.trap_active
    end


    export all
end
