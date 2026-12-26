module SimPitHpetClock
    constant PIT_BASE_HZ to 1193182
    constant PIT_MAX_DIVISOR to 65535
    constant DEFAULT_TICK_HZ to 100
    constant NS_PER_SECOND to 1000000000
    constant FS_PER_NS to 1000000
    constant FS_PER_SECOND to 1000000000000000
    constant HPET_BASE to 4275044352
    constant DEFAULT_HPET_PERIOD_FS to 10000000
    constant HPET_COUNTER_SPAN to 4294967296
    constant HPET_TIMER_COUNT to 8
    constant MAX_ALARMS to 256
    constant MAX_ADVANCE_NS to 1000000000000
    constant MAX_ADVANCE_FS to 1000000000000000000
    constant MAX_ELAPSED_NS to 9000000000000
    constant MAX_ELAPSED_FS to 9000000000000000000
    constant MAX_PERIOD_FS to 1000000000000000000
    constant MAX_TICK_CAPACITY to 9000000000000000000
    constant MAX_EPOCHS to 1000000
    constant MAX_TIMELINE_NS to 9000000000000000000
    constant MAX_SAFE_INT to 9007199254740991
    constant SPLIT_BASE to 67108864
    constant SAFE_ADVANCE_NS to 9007199254
    constant MAX_ALARM_CLONE_DEPTH to 8
    constant MAX_ALARM_CLONE_NODES to 2048
    constant MAX_ALARM_CLONE_KEYS to 256
    constant MAX_ALARM_EXTRA_CLONE_DEPTH to 64

    to is_integer_value(chk_value)
        if is_number(chk_value) is no then
            give back no
        end
        if chk_value is not chk_value then
            give back no
        end
        if chk_value > MAX_ELAPSED_FS then
            give back no
        end
        if chk_value < -MAX_ELAPSED_FS then
            give back no
        end
        if floor(chk_value) is not chk_value then
            give back no
        end
        give back yes
    end

    to is_safe_integer(chk_value)
        if is_integer_value(chk_value) is no then
            give back no
        end
        if chk_value > MAX_SAFE_INT then
            give back no
        end
        if chk_value < -MAX_SAFE_INT then
            give back no
        end
        give back yes
    end

    to is_safe_alarm_id(chk_value)
        if is_safe_integer(chk_value) is no then
            give back no
        end
        if chk_value < 0 then
            give back no
        end
        if chk_value >= MAX_SAFE_INT then
            give back no
        end
        give back yes
    end

    to is_next_alarm_id_value(chk_value)
        if is_safe_integer(chk_value) is no then
            give back no
        end
        if chk_value < 0 then
            give back no
        end
        give back yes
    end

    to is_flag_value(chk_value)
        if chk_value is yes then
            give back yes
        end
        if chk_value is no then
            give back yes
        end
        give back no
    end

    to is_count_value(chk_value)
        if is_integer_value(chk_value) is no then
            give back no
        end
        if chk_value < 0 then
            give back no
        end
        give back yes
    end

    to is_safe_count_value(chk_value)
        if is_safe_integer(chk_value) is no then
            give back no
        end
        if chk_value < 0 then
            give back no
        end
        give back yes
    end

    to safe_count(chk_value)
        if is_count_value(chk_value) is no then
            give back 0
        end
        if chk_value <= 0 then
            give back 0
        end
        give back chk_value
    end

    to clamp_epochs(chk_value)
        set v_epochs to safe_count(chk_value)
        if v_epochs > MAX_EPOCHS then
            give back MAX_EPOCHS
        end
        give back v_epochs
    end

    to sat_add(chk_value, chk_delta)
        set v_sat to safe_count(chk_value)
        if is_count_value(chk_delta) is no then
            give back v_sat
        end
        set v_sum to v_sat + chk_delta
        if v_sum > MAX_ELAPSED_FS then
            give back MAX_ELAPSED_FS
        end
        give back v_sum
    end

    to split_from_count(chk_value)
        if is_count_value(chk_value) is no then
            give back {hi: 0, lo: 0}
        end
        set sfc_hi to floor(chk_value / SPLIT_BASE)
        set sfc_lo to chk_value - (sfc_hi * SPLIT_BASE)
        if sfc_lo < 0 then
            set sfc_hi to sfc_hi - 1
            set sfc_lo to sfc_lo + SPLIT_BASE
        end
        if sfc_lo >= SPLIT_BASE then
            set sfc_carry to floor(sfc_lo / SPLIT_BASE)
            set sfc_hi to sfc_hi + sfc_carry
            set sfc_lo to sfc_lo - (sfc_carry * SPLIT_BASE)
        end
        give back {hi: sfc_hi, lo: sfc_lo}
    end

    to split_add(chk_a, chk_b)
        set sa_lo to chk_a.lo + chk_b.lo
        set sa_hi to chk_a.hi + chk_b.hi
        if sa_lo >= SPLIT_BASE then
            set sa_carry to floor(sa_lo / SPLIT_BASE)
            set sa_hi to sa_hi + sa_carry
            set sa_lo to sa_lo - (sa_carry * SPLIT_BASE)
        end
        give back {hi: sa_hi, lo: sa_lo}
    end

    to split_sub(chk_a, chk_b)
        set ss_lo to chk_a.lo - chk_b.lo
        set ss_hi to chk_a.hi - chk_b.hi
        if ss_lo < 0 then
            set ss_lo to ss_lo + SPLIT_BASE
            set ss_hi to ss_hi - 1
        end
        give back {hi: ss_hi, lo: ss_lo}
    end

    to split_cmp(chk_a, chk_b)
        if chk_a.hi > chk_b.hi then
            give back 1
        end
        if chk_a.hi < chk_b.hi then
            give back -1
        end
        if chk_a.lo > chk_b.lo then
            give back 1
        end
        if chk_a.lo < chk_b.lo then
            give back -1
        end
        give back 0
    end

    to split_to_big(chk_a)
        if chk_a.hi < 0 then
            give back {l0: 0, l1: 0, l2: 0, l3: 0}
        end
        set stb_l0 to chk_a.lo
        set stb_l1 to chk_a.hi mod SPLIT_BASE
        set stb_l2 to floor(chk_a.hi / SPLIT_BASE)
        give back {l0: stb_l0, l1: stb_l1, l2: stb_l2, l3: 0}
    end

    to is_big_limb(chk_value)
        if is_count_value(chk_value) is no then
            give back no
        end
        if chk_value >= SPLIT_BASE then
            give back no
        end
        give back yes
    end

    to is_big_record(chk_big)
        if is_record(chk_big) is no then
            give back no
        end
        if length(keys(chk_big)) > 4 then
            give back no
        end
        if is_big_limb(chk_big.l0) is no then
            give back no
        end
        if is_big_limb(chk_big.l1) is no then
            give back no
        end
        if is_big_limb(chk_big.l2) is no then
            give back no
        end
        if is_big_limb(chk_big.l3) is no then
            give back no
        end
        give back yes
    end

    to big_zero()
        give back {l0: 0, l1: 0, l2: 0, l3: 0}
    end

    to big_saturated()
        give back {l0: SPLIT_BASE - 1, l1: SPLIT_BASE - 1, l2: SPLIT_BASE - 1, l3: SPLIT_BASE - 1}
    end

    to big_add(chk_a, chk_b)
        if is_big_record(chk_a) is no then
            give back big_zero()
        end
        if is_big_record(chk_b) is no then
            give back big_zero()
        end
        set ba_t0 to chk_a.l0 + chk_b.l0
        set ba_c0 to floor(ba_t0 / SPLIT_BASE)
        set ba_l0 to ba_t0 - (ba_c0 * SPLIT_BASE)
        set ba_t1 to chk_a.l1 + chk_b.l1 + ba_c0
        set ba_c1 to floor(ba_t1 / SPLIT_BASE)
        set ba_l1 to ba_t1 - (ba_c1 * SPLIT_BASE)
        set ba_t2 to chk_a.l2 + chk_b.l2 + ba_c1
        set ba_c2 to floor(ba_t2 / SPLIT_BASE)
        set ba_l2 to ba_t2 - (ba_c2 * SPLIT_BASE)
        set ba_t3 to chk_a.l3 + chk_b.l3 + ba_c2
        set ba_c3 to floor(ba_t3 / SPLIT_BASE)
        set ba_l3 to ba_t3 - (ba_c3 * SPLIT_BASE)
        if ba_c3 > 0 then
            give back big_saturated()
        end
        give back {l0: ba_l0, l1: ba_l1, l2: ba_l2, l3: ba_l3}
    end

    to big_cmp(chk_a, chk_b)
        if is_big_record(chk_a) is no then
            give back 0
        end
        if is_big_record(chk_b) is no then
            give back 0
        end
        if chk_a.l3 > chk_b.l3 then
            give back 1
        end
        if chk_a.l3 < chk_b.l3 then
            give back -1
        end
        if chk_a.l2 > chk_b.l2 then
            give back 1
        end
        if chk_a.l2 < chk_b.l2 then
            give back -1
        end
        if chk_a.l1 > chk_b.l1 then
            give back 1
        end
        if chk_a.l1 < chk_b.l1 then
            give back -1
        end
        if chk_a.l0 > chk_b.l0 then
            give back 1
        end
        if chk_a.l0 < chk_b.l0 then
            give back -1
        end
        give back 0
    end

    to big_mul_limb(chk_big, chk_limb)
        if is_big_record(chk_big) is no then
            give back big_zero()
        end
        if is_big_limb(chk_limb) is no then
            give back big_zero()
        end
        set bml_t0 to chk_big.l0 * chk_limb
        set bml_c0 to floor(bml_t0 / SPLIT_BASE)
        set bml_l0 to bml_t0 - (bml_c0 * SPLIT_BASE)
        set bml_t1 to chk_big.l1 * chk_limb + bml_c0
        set bml_c1 to floor(bml_t1 / SPLIT_BASE)
        set bml_l1 to bml_t1 - (bml_c1 * SPLIT_BASE)
        set bml_t2 to chk_big.l2 * chk_limb + bml_c1
        set bml_c2 to floor(bml_t2 / SPLIT_BASE)
        set bml_l2 to bml_t2 - (bml_c2 * SPLIT_BASE)
        set bml_t3 to chk_big.l3 * chk_limb + bml_c2
        set bml_c3 to floor(bml_t3 / SPLIT_BASE)
        set bml_l3 to bml_t3 - (bml_c3 * SPLIT_BASE)
        if bml_c3 > 0 then
            give back big_saturated()
        end
        give back {l0: bml_l0, l1: bml_l1, l2: bml_l2, l3: bml_l3}
    end

    to big_mul_small(chk_big, chk_value)
        if is_big_record(chk_big) is no then
            give back big_zero()
        end
        if is_count_value(chk_value) is no then
            give back big_zero()
        end
        if chk_value <= 0 then
            give back big_zero()
        end
        set bms_val_split to split_from_count(chk_value)
        set bms_d0 to bms_val_split.lo
        set bms_hi_rem to bms_val_split.hi - (floor(bms_val_split.hi / SPLIT_BASE) * SPLIT_BASE)
        set bms_d1 to bms_hi_rem
        set bms_d2 to floor(bms_val_split.hi / SPLIT_BASE)
        if bms_d2 >= SPLIT_BASE then
            give back big_saturated()
        end
        set bms_p0 to big_mul_limb(chk_big, bms_d0)
        set bms_p1 to big_mul_limb(chk_big, bms_d1)
        set bms_p2 to big_mul_limb(chk_big, bms_d2)
        if bms_p1.l3 > 0 then
            give back big_saturated()
        end
        if bms_p2.l2 > 0 then
            give back big_saturated()
        end
        if bms_p2.l3 > 0 then
            give back big_saturated()
        end
        set bms_s1 to {l0: 0, l1: bms_p1.l0, l2: bms_p1.l1, l3: bms_p1.l2}
        set bms_s2 to {l0: 0, l1: 0, l2: bms_p2.l0, l3: bms_p2.l1}
        give back big_add(big_add(bms_p0, bms_s1), bms_s2)
    end

    to big_sub(chk_a, chk_b)
        if is_big_record(chk_a) is no then
            give back big_zero()
        end
        if is_big_record(chk_b) is no then
            give back big_zero()
        end
        if big_cmp(chk_a, chk_b) < 0 then
            give back big_zero()
        end
        set bs_t0 to chk_a.l0 - chk_b.l0
        if bs_t0 < 0 then
            set bs_t0 to bs_t0 + SPLIT_BASE
            set bs_b0 to 1
        else
            set bs_b0 to 0
        end
        set bs_t1 to chk_a.l1 - chk_b.l1 - bs_b0
        if bs_t1 < 0 then
            set bs_t1 to bs_t1 + SPLIT_BASE
            set bs_b1 to 1
        else
            set bs_b1 to 0
        end
        set bs_t2 to chk_a.l2 - chk_b.l2 - bs_b1
        if bs_t2 < 0 then
            set bs_t2 to bs_t2 + SPLIT_BASE
            set bs_b2 to 1
        else
            set bs_b2 to 0
        end
        set bs_t3 to chk_a.l3 - chk_b.l3 - bs_b2
        give back {l0: bs_t0, l1: bs_t1, l2: bs_t2, l3: bs_t3}
    end

    to split_to_num_checked(chk_a)
        if is_record(chk_a) is no then
            give back {ok: no, value: 0}
        end
        if is_count_value(chk_a.hi) is no then
            give back {ok: no, value: 0}
        end
        if is_count_value(chk_a.lo) is no then
            give back {ok: no, value: 0}
        end
        if chk_a.lo >= SPLIT_BASE then
            give back {ok: no, value: 0}
        end
        if chk_a.hi > floor(MAX_ELAPSED_FS / SPLIT_BASE) then
            give back {ok: no, value: 0}
        end
        set stnc_orig_big to split_to_big(chk_a)
        if big_cmp(stnc_orig_big, split_to_big(split_from_count(MAX_ELAPSED_FS))) > 0 then
            give back {ok: no, value: 0}
        end
        set stnc_value to (chk_a.hi * SPLIT_BASE) + chk_a.lo
        if is_number(stnc_value) is no then
            give back {ok: no, value: 0}
        end
        if stnc_value is not stnc_value then
            give back {ok: no, value: 0}
        end
        if stnc_value > MAX_ELAPSED_FS then
            give back {ok: no, value: 0}
        end
        set stnc_round_big to split_to_big(split_from_count(stnc_value))
        set stnc_cmp to big_cmp(stnc_orig_big, stnc_round_big)
        if stnc_cmp is not 0 then
            give back {ok: no, value: 0}
        end
        give back {ok: yes, value: stnc_value}
    end

    to split_to_num(chk_a)
        set stn_checked to split_to_num_checked(chk_a)
        if stn_checked.ok is yes then
            give back stn_checked.value
        end
        give back 0
    end

    to split_to_num_rounded(chk_a)
        if is_record(chk_a) is no then
            give back 0
        end
        if is_count_value(chk_a.hi) is no then
            give back 0
        end
        if is_count_value(chk_a.lo) is no then
            give back 0
        end
        set stnr_value to (chk_a.hi * SPLIT_BASE) + chk_a.lo
        if is_number(stnr_value) is no then
            give back 0
        end
        if stnr_value is not stnr_value then
            give back 0
        end
        if stnr_value <= 0 then
            give back 0
        end
        if stnr_value > MAX_ELAPSED_FS then
            give back MAX_ELAPSED_FS
        end
        give back stnr_value
    end

    to big_shift_digit(chk_big, chk_digit)
        if is_big_record(chk_big) is no then
            give back big_zero()
        end
        if is_big_limb(chk_digit) is no then
            give back big_zero()
        end
        if chk_big.l3 > 0 then
            give back big_saturated()
        end
        give back {
            l0: chk_digit,
            l1: chk_big.l0,
            l2: chk_big.l1,
            l3: chk_big.l2
        }
    end

    to big_to_split(chk_big)
        if is_big_record(chk_big) is no then
            give back {hi: 0, lo: 0}
        end
        if chk_big.l3 > 0 then
            give back {hi: 0, lo: 0}
        end
        set bts_hi to chk_big.l1 + (chk_big.l2 * SPLIT_BASE)
        give back {hi: bts_hi, lo: chk_big.l0}
    end

    to big_to_num(chk_big)
        give back split_to_num(big_to_split(chk_big))
    end

    to big_to_num_checked(chk_big)
        if is_record(chk_big) is no then
            give back {ok: no, value: 0}
        end
        if is_count_value(chk_big.l0) is no then
            give back {ok: no, value: 0}
        end
        if is_count_value(chk_big.l1) is no then
            give back {ok: no, value: 0}
        end
        if is_count_value(chk_big.l2) is no then
            give back {ok: no, value: 0}
        end
        if is_count_value(chk_big.l3) is no then
            give back {ok: no, value: 0}
        end
        if chk_big.l0 >= SPLIT_BASE then
            give back {ok: no, value: 0}
        end
        if chk_big.l1 >= SPLIT_BASE then
            give back {ok: no, value: 0}
        end
        if chk_big.l2 >= SPLIT_BASE then
            give back {ok: no, value: 0}
        end
        if chk_big.l3 >= SPLIT_BASE then
            give back {ok: no, value: 0}
        end
        if chk_big.l3 is not 0 then
            give back {ok: no, value: 0}
        end
        give back split_to_num_checked(big_to_split(chk_big))
    end

    to big_to_num_rounded(chk_big)
        if is_big_record(chk_big) is no then
            give back 0
        end
        if chk_big.l3 > 0 then
            give back MAX_ELAPSED_FS
        end
        give back split_to_num_rounded(big_to_split(chk_big))
    end

    to big_divmod_count(chk_big, chk_divisor, chk_cap)
        if is_record(chk_big) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_divisor) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_divisor <= 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_cap) is no then
            set chk_cap to MAX_ELAPSED_FS
        end
        if is_count_value(chk_big.l0) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_big.l1) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_big.l2) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_big.l3) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l0 >= SPLIT_BASE then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l1 >= SPLIT_BASE then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l2 >= SPLIT_BASE then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l3 >= SPLIT_BASE then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l0 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l1 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l2 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l3 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l3 is 0 then
            if chk_big.l2 <= 1 then
                set bdc_fast to (chk_big.l2 * (SPLIT_BASE * SPLIT_BASE)) + (chk_big.l1 * SPLIT_BASE) + chk_big.l0
                if bdc_fast <= MAX_SAFE_INT then
                    set bdc_fq to floor(bdc_fast / chk_divisor)
                    set bdc_fr to bdc_fast - (bdc_fq * chk_divisor)
                    if bdc_fr < 0 then
                        set bdc_fq to bdc_fq - 1
                        set bdc_fr to bdc_fr + chk_divisor
                    end
                    if bdc_fr >= chk_divisor then
                        set bdc_fq to bdc_fq + 1
                        set bdc_fr to bdc_fr - chk_divisor
                    end
                    if bdc_fq > chk_cap then
                        set bdc_fcap to split_to_num_checked(split_from_count(chk_cap))
                        give back {q: chk_cap, qs: split_from_count(chk_cap), qok: bdc_fcap.ok, capped: yes, r: 0, rs: {hi: 0, lo: 0}, rok: yes}
                    end
                    set bdc_fqs to split_from_count(bdc_fq)
                    set bdc_frs to split_from_count(bdc_fr)
                    set bdc_fqok to split_to_num_checked(bdc_fqs)
                    set bdc_frok to split_to_num_checked(bdc_frs)
                    set bdc_fqval to 0
                    if bdc_fqok.ok is yes then
                        set bdc_fqval to bdc_fqok.value
                    end
                    set bdc_frval to 0
                    if bdc_frok.ok is yes then
                        set bdc_frval to bdc_frok.value
                    end
                    give back {
                        q: bdc_fqval,
                        qs: bdc_fqs,
                        qok: bdc_fqok.ok,
                        capped: no,
                        r: bdc_frval,
                        rs: bdc_frs,
                        rok: bdc_frok.ok
                    }
                end
            end
        end
        if chk_big.l0 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l1 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l2 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_big.l3 < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        set bdc_div to split_to_big(split_from_count(chk_divisor))
        set bdc_rem to {l0: 0, l1: 0, l2: 0, l3: 0}
        set bdc_quo to {l0: 0, l1: 0, l2: 0, l3: 0}
        set bdc_limbs to [chk_big.l3, chk_big.l2, chk_big.l1, chk_big.l0]
        for each bdc_limb in bdc_limbs
            set bdc_rem to big_shift_digit(bdc_rem, bdc_limb)
            set bdc_lo to 0
            set bdc_hi to SPLIT_BASE - 1
            while bdc_lo < bdc_hi
                set bdc_mid to floor((bdc_lo + bdc_hi + 1) / 2)
                set bdc_prod to big_mul_small(bdc_div, bdc_mid)
                if big_cmp(bdc_prod, bdc_rem) <= 0 then
                    set bdc_lo to bdc_mid
                else
                    set bdc_hi to bdc_mid - 1
                end
            end
            if bdc_lo > 0 then
                set bdc_prod to big_mul_small(bdc_div, bdc_lo)
                set bdc_rem to big_sub(bdc_rem, bdc_prod)
            end
            set bdc_quo to big_shift_digit(bdc_quo, bdc_lo)
        end
        set bdc_capbig to split_to_big(split_from_count(chk_cap))
        if big_cmp(bdc_quo, bdc_capbig) > 0 then
            set bdc_cap_checked to split_to_num_checked(split_from_count(chk_cap))
            give back {q: chk_cap, qs: split_from_count(chk_cap), qok: bdc_cap_checked.ok, capped: yes, r: 0, rs: {hi: 0, lo: 0}, rok: yes}
        end
        set bdc_qs to big_to_split(bdc_quo)
        set bdc_rs to big_to_split(bdc_rem)
        set bdc_q_checked to split_to_num_checked(bdc_qs)
        set bdc_r_checked to split_to_num_checked(bdc_rs)
        set bdc_q_val to 0
        if bdc_q_checked.ok is yes then
            set bdc_q_val to bdc_q_checked.value
        end
        set bdc_r_val to 0
        if bdc_r_checked.ok is yes then
            set bdc_r_val to bdc_r_checked.value
        end
        give back {
            q: bdc_q_val,
            qs: bdc_qs,
            qok: bdc_q_checked.ok,
            capped: no,
            r: bdc_r_val,
            rs: bdc_rs,
            rok: bdc_r_checked.ok
        }
    end

    to split_divmod(chk_a, chk_divisor, chk_maxq)
        if is_record(chk_a) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_a.hi) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_a.lo) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_a.lo >= SPLIT_BASE then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_divisor) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_divisor <= 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_a.hi < 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_maxq) is no then
            set chk_maxq to 0
        end
        if chk_divisor <= SPLIT_BASE then
            set sd_qhi to floor(chk_a.hi / chk_divisor)
            set sd_rhi to chk_a.hi - (sd_qhi * chk_divisor)
            set sd_part to (sd_rhi * SPLIT_BASE) + chk_a.lo
            set sd_qlo to floor(sd_part / chk_divisor)
            set sd_rem to sd_part - (sd_qlo * chk_divisor)
            set sd_qsplit to {hi: sd_qhi, lo: sd_qlo}
            if split_cmp(sd_qsplit, split_from_count(chk_maxq)) > 0 then
                set sd_cap_checked to split_to_num_checked(split_from_count(chk_maxq))
                give back {q: chk_maxq, qs: split_from_count(chk_maxq), qok: sd_cap_checked.ok, capped: yes, r: 0, rs: {hi: 0, lo: 0}, rok: yes}
            end
            set sd_rs to split_from_count(sd_rem)
            set sd_q_checked to split_to_num_checked(sd_qsplit)
            set sd_r_checked to split_to_num_checked(sd_rs)
            set sd_q_val to 0
            if sd_q_checked.ok is yes then
                set sd_q_val to sd_q_checked.value
            end
            set sd_r_val to 0
            if sd_r_checked.ok is yes then
                set sd_r_val to sd_r_checked.value
            end
            give back {
                q: sd_q_val,
                qs: sd_qsplit,
                qok: sd_q_checked.ok,
                capped: no,
                r: sd_r_val,
                rs: sd_rs,
                rok: sd_r_checked.ok
            }
        end
        set sd_big to split_to_big(chk_a)
        give back big_divmod_count(sd_big, chk_divisor, chk_maxq)
    end

    to sat_mul_add(chk_base, chk_unit, chk_count)
        if is_count_value(chk_base) is no then
            give back 0
        end
        set v_base to chk_base
        if is_count_value(chk_unit) is no then
            give back v_base
        end
        if is_count_value(chk_count) is no then
            give back v_base
        end
        if chk_unit <= 0 then
            give back v_base
        end
        if chk_count <= 0 then
            give back v_base
        end
        if v_base >= MAX_ELAPSED_FS then
            give back MAX_ELAPSED_FS
        end
        set sma_max_split to split_from_count(MAX_ELAPSED_FS)
        set sma_base_split to split_from_count(v_base)
        set sma_room_split to split_sub(sma_max_split, sma_base_split)
        set sma_div to split_divmod(sma_room_split, chk_unit, MAX_ELAPSED_FS)
        if sma_div.capped is yes then
            give back MAX_ELAPSED_FS
        end
        if split_cmp(split_from_count(chk_count), sma_div.qs) > 0 then
            give back MAX_ELAPSED_FS
        end
        set sma_prod_big to big_mul_small(split_to_big(split_from_count(chk_unit)), chk_count)
        set sma_sum_big to big_add(split_to_big(sma_base_split), sma_prod_big)
        if big_cmp(sma_sum_big, split_to_big(sma_max_split)) > 0 then
            give back MAX_ELAPSED_FS
        end
        set sma_checked to big_to_num_checked(sma_sum_big)
        if sma_checked.ok is yes then
            give back sma_checked.value
        end
        set sma_split to big_to_split(sma_sum_big)
        set sma_num to split_to_num_checked(sma_split)
        if sma_num.ok is yes then
            give back sma_num.value
        end
        give back MAX_ELAPSED_FS
    end

    to count_divmod(chk_value, chk_divisor, chk_cap)
        if is_count_value(chk_value) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_divisor) is no then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if chk_divisor <= 0 then
            give back {q: 0, qs: {hi: 0, lo: 0}, qok: no, capped: no, r: 0, rs: {hi: 0, lo: 0}, rok: no}
        end
        if is_count_value(chk_cap) is no then
            set chk_cap to MAX_ELAPSED_FS
        end
        give back split_divmod(split_from_count(chk_value), chk_divisor, chk_cap)
    end

    to exact_add_capped(chk_a, chk_b, chk_cap)
        if is_count_value(chk_a) is no then
            give back 0
        end
        if is_count_value(chk_b) is no then
            give back chk_a
        end
        if is_count_value(chk_cap) is no then
            give back 0
        end
        set eac_a to split_add(split_from_count(chk_a), split_from_count(chk_b))
        set eac_cap_split to split_from_count(chk_cap)
        if split_cmp(eac_a, eac_cap_split) > 0 then
            give back chk_cap
        end
        set eac_checked to split_to_num_checked(eac_a)
        if eac_checked.ok is no then
            give back chk_cap
        end
        give back eac_checked.value
    end

    to exact_sub_capped(chk_a, chk_b, chk_cap)
        if is_count_value(chk_a) is no then
            give back 0
        end
        if is_count_value(chk_b) is no then
            give back 0
        end
        if is_count_value(chk_cap) is no then
            give back 0
        end
        if chk_a <= chk_b then
            give back 0
        end
        set esc_a to split_from_count(chk_a)
        set esc_b to split_from_count(chk_b)
        set esc_d to split_sub(esc_a, esc_b)
        if split_cmp(esc_d, split_from_count(chk_cap)) > 0 then
            give back chk_cap
        end
        set esc_checked to split_to_num_checked(esc_d)
        if esc_checked.ok is no then
            give back chk_cap
        end
        give back esc_checked.value
    end

    to exact_diff(chk_a, chk_b)
        if is_count_value(chk_a) is no then
            give back 0
        end
        if is_count_value(chk_b) is no then
            give back 0
        end
        set ed_a to split_from_count(chk_a)
        set ed_b to split_from_count(chk_b)
        if split_cmp(ed_a, ed_b) <= 0 then
            give back 0
        end
        set ed_checked to split_to_num_checked(split_sub(ed_a, ed_b))
        if ed_checked.ok is no then
            give back 0
        end
        give back ed_checked.value
    end

    to timeline_ns_from_epochs(chk_epochs, chk_elapsed_ns)
        set tne_epochs to clamp_epochs(chk_epochs)
        set tne_elapsed to safe_count(chk_elapsed_ns)
        if tne_elapsed > MAX_ELAPSED_NS then
            set tne_elapsed to MAX_ELAPSED_NS
        end
        set tne_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_NS)), tne_epochs), split_to_big(split_from_count(tne_elapsed)))
        if big_cmp(tne_big, split_to_big(split_from_count(MAX_TIMELINE_NS))) > 0 then
            give back MAX_TIMELINE_NS
        end
        set tne_checked to big_to_num_checked(tne_big)
        if tne_checked.ok is yes then
            give back tne_checked.value
        end
        give back MAX_TIMELINE_NS
    end

    to is_raw_time_value(chk_value)
        if is_number(chk_value) is no then
            give back no
        end
        if chk_value is not chk_value then
            give back no
        end
        if chk_value < 0 then
            give back no
        end
        if chk_value > MAX_ELAPSED_FS then
            give back no
        end
        if floor(chk_value) is not chk_value then
            give back no
        end
        give back yes
    end

    to hpet_elapsed_ns(chk_hpet)
        if is_record(chk_hpet) is no then
            give back 0
        end
        if is_raw_time_value(chk_hpet.elapsed_fs) is no then
            give back 0
        end
        set hen_elapsed to chk_hpet.elapsed_fs
        if hen_elapsed > MAX_ELAPSED_FS then
            set hen_elapsed to MAX_ELAPSED_FS
        end
        set hen_div to split_divmod(split_from_count(hen_elapsed), FS_PER_NS, MAX_ELAPSED_NS)
        give back hen_div.q
    end

    to absolute_ticks(chk_epochs, chk_elapsed, chk_max_unit, chk_period, chk_cap)
        if is_count_value(chk_max_unit) is no then
            give back 0
        end
        if is_count_value(chk_period) is no then
            give back 0
        end
        if chk_period <= 0 then
            give back 0
        end
        if is_count_value(chk_cap) is no then
            give back 0
        end
        set at_raw_epochs to chk_epochs
        if is_count_value(at_raw_epochs) is no then
            set at_raw_epochs to 0
        end
        set at_epochs to clamp_epochs(at_raw_epochs)
        set at_elapsed to safe_count(chk_elapsed)
        if at_elapsed > chk_max_unit then
            set at_elapsed to chk_max_unit
        end
        set at_epoch_big to split_to_big(split_from_count(chk_max_unit))
        set at_big to big_mul_small(at_epoch_big, at_epochs)
        set at_big to big_add(at_big, split_to_big(split_from_count(at_elapsed)))
        set at_div to big_divmod_count(at_big, chk_period, chk_cap)
        set at_checked to split_to_num_checked(at_div.qs)
        if at_checked.ok is yes then
            give back at_checked.value
        end
        give back 0
    end

    to ns_horizon_exceeded(chk_elapsed, chk_ns)
        if is_count_value(chk_elapsed) is no then
            give back no
        end
        if is_count_value(chk_ns) is no then
            give back no
        end
        set nhe_sum to split_add(split_from_count(chk_elapsed), split_from_count(chk_ns))
        set nhe_cap to split_from_count(MAX_ELAPSED_NS + MAX_ADVANCE_NS)
        if split_cmp(nhe_sum, nhe_cap) >= 0 then
            give back yes
        end
        give back no
    end

    to fs_horizon_exceeded(chk_elapsed_big, chk_fs_big)
        if is_big_record(chk_elapsed_big) is no then
            give back no
        end
        if is_big_record(chk_fs_big) is no then
            give back no
        end
        set fhe_total to big_add(chk_elapsed_big, chk_fs_big)
        set fhe_cap to big_add(split_to_big(split_from_count(MAX_ELAPSED_FS)), split_to_big(split_from_count(MAX_ADVANCE_FS)))
        if big_cmp(fhe_total, fhe_cap) >= 0 then
            give back yes
        end
        give back no
    end

    to is_alarm_time_value(chk_value)
        if is_raw_time_value(chk_value) is no then
            give back no
        end
        if chk_value > MAX_TIMELINE_NS then
            give back no
        end
        give back yes
    end

    to repair_remainder_value(chk_value, chk_limit)
        if is_count_value(chk_value) is no then
            give back 0
        end
        if chk_limit <= 0 then
            give back 0
        end
        if chk_value >= chk_limit then
            give back 0
        end
        give back chk_value
    end

    to repair_next_alarm_id_value(chk_value)
        if is_next_alarm_id_value(chk_value) is yes then
            give back chk_value
        end
        give back 0
    end

    to has_only_alarm_fields(chk_alarm)
        if is_record(chk_alarm) is no then
            give back no
        end
        set hoaf_keys to keys(chk_alarm)
        if length(hoaf_keys) > 3 then
            give back no
        end
        for each hoaf_key in hoaf_keys
            if hoaf_key is not "at" then
                if hoaf_key is not "fired" then
                    if hoaf_key is not "id" then
                        give back no
                    end
                end
            end
        end
        give back yes
    end

    to is_alarm_index_value(chk_value)
        if is_safe_integer(chk_value) is no then
            give back no
        end
        if chk_value < -1 then
            give back no
        end
        give back yes
    end

    to is_alarm_entry(chk_alarm)
        if is_record(chk_alarm) is no then
            give back no
        end
        if has_only_alarm_fields(chk_alarm) is no then
            give back no
        end
        if is_alarm_time_value(chk_alarm.at) is no then
            give back no
        end
        if chk_alarm.at < 0 then
            give back no
        end
        if is_flag_value(chk_alarm.fired) is no then
            give back no
        end
        if chk_alarm.id is not nothing then
            if is_safe_alarm_id(chk_alarm.id) is no then
                give back no
            end
        end
        give back yes
    end

    to is_alarm_list(chk_alarms)
        if is_list(chk_alarms) is no then
            give back no
        end
        if length(chk_alarms) > MAX_ALARMS then
            give back no
        end
        set ial_seen to []
        set ial_ascending to yes
        set ial_last to -1
        for each chk_alarm in chk_alarms
            if is_alarm_entry(chk_alarm) is no then
                give back no
            end
            if is_safe_alarm_id(chk_alarm.id) is yes then
                if chk_alarm.id <= ial_last then
                    set ial_ascending to no
                end
                set ial_last to chk_alarm.id
                set ial_seen to push(ial_seen, chk_alarm.id)
            end
        end
        if ial_ascending is yes then
            give back yes
        end
        set ial_i to 0
        while ial_i < length(ial_seen)
            set ial_j to ial_i + 1
            while ial_j < length(ial_seen)
                if ial_seen[ial_i] is ial_seen[ial_j] then
                    give back no
                end
                set ial_j to ial_j + 1
            end
            set ial_i to ial_i + 1
        end
        give back yes
    end

    to alarm_with_state(chk_alarm, chk_fired)
        if is_record(chk_alarm) is no then
            give back chk_alarm
        end
        if is_safe_alarm_id(chk_alarm.id) is yes then
            give back {at: chk_alarm.at, fired: chk_fired, id: chk_alarm.id}
        end
        give back {at: chk_alarm.at, fired: chk_fired}
    end

    to pending_alarm_list(chk_alarms)
        if is_alarm_list(chk_alarms) is no then
            give back []
        end
        set v_pending to []
        for each chk_alarm in chk_alarms
            if chk_alarm.fired is not yes then
                set v_pending to push(v_pending, alarm_with_state(chk_alarm, no))
            end
        end
        give back v_pending
    end

    to copy_alarm_list(chk_alarms)
        if is_alarm_list(chk_alarms) is no then
            give back []
        end
        set v_copied to []
        for each chk_alarm in chk_alarms
            set v_copied to push(v_copied, alarm_with_state(chk_alarm, chk_alarm.fired))
        end
        give back v_copied
    end

    to due_alarm_count(chk_alarms, chk_now)
        if is_alarm_list(chk_alarms) is no then
            give back 0
        end
        if is_count_value(chk_now) is no then
            give back 0
        end
        set v_due to 0
        for each chk_alarm in chk_alarms
            if chk_alarm.fired is not yes then
                if chk_alarm.at <= chk_now then
                    set v_due to v_due + 1
                end
            end
        end
        give back v_due
    end

    to safe_positive(chk_value, chk_fallback)
        if is_integer_value(chk_value) is no then
            give back chk_fallback
        end
        if chk_value <= 0 then
            give back chk_fallback
        end
        give back chk_value
    end

    to clamp_positive(v1_value, v1_fallback)
        give back safe_positive(v1_value, v1_fallback)
    end

    to clamp_bounded(v89_value, v89_fallback, v89_max)
        set v89_result to safe_positive(v89_value, v89_fallback)
        if v89_result > v89_max then
            give back v89_fallback
        end
        give back v89_result
    end

    to pit_rate_for(chk_hz)
        set prf_rate to clamp_positive(chk_hz, DEFAULT_TICK_HZ)
        if prf_rate > PIT_BASE_HZ then
            set prf_rate to PIT_BASE_HZ
        end
        give back prf_rate
    end

    to pit_divisor_for(v26_hz)
        set v26_rate to pit_rate_for(v26_hz)
        set v26_divisor to floor((PIT_BASE_HZ + floor(v26_rate / 2)) / v26_rate)
        if v26_divisor < 1 then
            set v26_divisor to 1
        end
        if v26_divisor > PIT_MAX_DIVISOR then
            give back 0
        end
        give back v26_divisor
    end

    to pit_period_ns_for(v27_hz)
        set v27_rate to pit_rate_for(v27_hz)
        if pit_divisor_for(v27_rate) <= 0 then
            set v27_rate to DEFAULT_TICK_HZ
        end
        set v27_period to floor(NS_PER_SECOND / v27_rate)
        if v27_period < 1 then
            set v27_period to 1
        end
        give back v27_period
    end

    to repair_count(chk_value, chk_max)
        if is_number(chk_value) is no then
            give back 0
        end
        if chk_value is not chk_value then
            give back 0
        end
        if chk_value > MAX_ELAPSED_FS then
            give back 0
        end
        if chk_value < -MAX_ELAPSED_FS then
            give back 0
        end
        if floor(chk_value) is not chk_value then
            give back 0
        end
        if chk_value <= 0 then
            give back 0
        end
        set rc_max to safe_count(chk_max)
        if chk_value > rc_max then
            give back rc_max
        end
        give back chk_value
    end

    to is_clone_budget(chk_budget)
        if is_count_value(chk_budget) is no then
            give back no
        end
        if chk_budget > MAX_ALARM_CLONE_NODES then
            give back no
        end
        give back yes
    end

    to clone_alarm_basic(chk_alarm)
        if is_record(chk_alarm) is no then
            give back chk_alarm
        end
        if chk_alarm.id is not nothing then
            give back {at: chk_alarm.at, fired: chk_alarm.fired, id: chk_alarm.id}
        end
        give back {at: chk_alarm.at, fired: chk_alarm.fired}
    end

    to clone_extra_value(chk_value, chk_depth, chk_budget)
        if is_list(chk_value) is no then
            if is_record(chk_value) is no then
                if is_clone_budget(chk_budget) is yes then
                    give back {value: chk_value, budget: chk_budget, rejected: no}
                end
                give back {value: chk_value, budget: 0, rejected: yes}
            end
        end
        if chk_depth <= 0 then
            give back {value: chk_value, budget: 0, rejected: yes}
        end
        if is_clone_budget(chk_budget) is no then
            give back {value: chk_value, budget: 0, rejected: yes}
        end
        if chk_budget <= 0 then
            give back {value: chk_value, budget: 0, rejected: yes}
        end
        set cev_left to chk_budget - 1
        if is_list(chk_value) is yes then
            if length(chk_value) > MAX_ALARM_CLONE_NODES then
                give back {value: [], budget: 0, rejected: yes}
            end
            if length(chk_value) > cev_left then
                give back {value: [], budget: 0, rejected: yes}
            end
            set cev_out to []
            for each cev_item in chk_value
                if cev_left <= 0 then
                    give back {value: cev_out, budget: 0, rejected: yes}
                end
                set cev_left to cev_left - 1
                set cev_child to clone_extra_value(cev_item, chk_depth - 1, cev_left)
                set cev_left to cev_child.budget
                set cev_out to push(cev_out, cev_child.value)
                if cev_child.rejected is yes then
                    give back {value: cev_out, budget: cev_left, rejected: yes}
                end
            end
            give back {value: cev_out, budget: cev_left, rejected: no}
        end
        set cev_keys to keys(chk_value)
        if length(cev_keys) > MAX_ALARM_CLONE_KEYS then
            give back {value: clone_alarm_basic(chk_value), budget: 0, rejected: yes}
        end
        if length(cev_keys) > cev_left then
            give back {value: clone_alarm_basic(chk_value), budget: 0, rejected: yes}
        end
        set cev_vals to values(chk_value)
        set cev_new_vals to []
        set cev_i to 0
        while cev_i < length(cev_vals)
            if cev_left <= 0 then
                give back {value: clone_alarm_basic(chk_value), budget: 0, rejected: yes}
            end
            set cev_left to cev_left - 1
            set cev_child to clone_extra_value(cev_vals[cev_i], chk_depth - 1, cev_left)
            set cev_left to cev_child.budget
            set cev_new_vals to push(cev_new_vals, cev_child.value)
            if cev_child.rejected is yes then
                give back {value: clone_alarm_basic(chk_value), budget: cev_left, rejected: yes}
            end
            set cev_i to cev_i + 1
        end
        give back {value: collections_namedtuple(cev_keys, cev_new_vals), budget: cev_left, rejected: no}
    end

    to clone_record_extra(chk_record, chk_depth, chk_budget)
        if is_record(chk_record) is no then
            give back {value: chk_record, budget: chk_budget, rejected: no}
        end
        if chk_depth <= 0 then
            give back {value: clone_alarm_basic(chk_record), budget: 0, rejected: yes}
        end
        if is_clone_budget(chk_budget) is no then
            give back {value: clone_alarm_basic(chk_record), budget: 0, rejected: yes}
        end
        set cre_keys to keys(chk_record)
        if length(cre_keys) > MAX_ALARM_CLONE_KEYS then
            give back {value: clone_alarm_basic(chk_record), budget: 0, rejected: yes}
        end
        set cre_vals to values(chk_record)
        set cre_nested to no
        for each cre_scan in cre_vals
            if is_list(cre_scan) is yes then
                set cre_nested to yes
            end
            if is_record(cre_scan) is yes then
                set cre_nested to yes
            end
        end
        if cre_nested is no then
            give back {value: collections_namedtuple(cre_keys, cre_vals), budget: chk_budget, rejected: no}
        end
        set cre_out to []
        set cre_left to chk_budget
        set cre_i to 0
        while cre_i < length(cre_vals)
            set cre_child to clone_extra_value(cre_vals[cre_i], chk_depth - 1, cre_left)
            set cre_left to cre_child.budget
            set cre_out to push(cre_out, cre_child.value)
            if cre_child.rejected is yes then
                give back {value: clone_alarm_basic(chk_record), budget: cre_left, rejected: yes}
            end
            set cre_i to cre_i + 1
        end
        give back {value: collections_namedtuple(cre_keys, cre_out), budget: cre_left, rejected: no}
    end

    to clone_alarm_values_d0(ca0_alarms, ca0_budget)
        if is_clone_budget(ca0_budget) is no then
            give back {vals: ca0_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca0_alarms) is no then
            give back {vals: ca0_alarms, budget: ca0_budget, rejected: no}
        end
        set ca0_out to []
        set ca0_left to ca0_budget
        for each ca0_alarm in ca0_alarms
            if ca0_left <= 0 then
                give back {vals: ca0_out, budget: 0, rejected: yes}
            end
            set ca0_left to ca0_left - 1
            if is_record(ca0_alarm) is yes then
                set ca0_record to clone_record_extra(ca0_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca0_left)
                set ca0_left to ca0_record.budget
                set ca0_out to push(ca0_out, ca0_record.value)
                if ca0_record.rejected is yes then
                    give back {vals: ca0_out, budget: ca0_left, rejected: yes}
                end
            else
                if is_list(ca0_alarm) is yes then
                    set ca0_child to clone_alarm_values_d1(ca0_alarm, ca0_left)
                    set ca0_left to ca0_child.budget
                    set ca0_out to push(ca0_out, ca0_child.vals)
                    if ca0_child.rejected is yes then
                        give back {vals: ca0_out, budget: ca0_child.budget, rejected: yes}
                    end
                else
                    set ca0_out to push(ca0_out, ca0_alarm)
                end
            end
        end
        give back {vals: ca0_out, budget: ca0_left, rejected: no}
    end

    to clone_alarm_values_d1(ca1_alarms, ca1_budget)
        if is_clone_budget(ca1_budget) is no then
            give back {vals: ca1_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca1_alarms) is no then
            give back {vals: ca1_alarms, budget: ca1_budget, rejected: no}
        end
        set ca1_out to []
        set ca1_left to ca1_budget
        for each ca1_alarm in ca1_alarms
            if ca1_left <= 0 then
                give back {vals: ca1_out, budget: 0, rejected: yes}
            end
            set ca1_left to ca1_left - 1
            if is_record(ca1_alarm) is yes then
                set ca1_record to clone_record_extra(ca1_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca1_left)
                set ca1_left to ca1_record.budget
                set ca1_out to push(ca1_out, ca1_record.value)
                if ca1_record.rejected is yes then
                    give back {vals: ca1_out, budget: ca1_left, rejected: yes}
                end
            else
                if is_list(ca1_alarm) is yes then
                    set ca1_child to clone_alarm_values_d2(ca1_alarm, ca1_left)
                    set ca1_left to ca1_child.budget
                    set ca1_out to push(ca1_out, ca1_child.vals)
                    if ca1_child.rejected is yes then
                        give back {vals: ca1_out, budget: ca1_child.budget, rejected: yes}
                    end
                else
                    set ca1_out to push(ca1_out, ca1_alarm)
                end
            end
        end
        give back {vals: ca1_out, budget: ca1_left, rejected: no}
    end

    to clone_alarm_values_d2(ca2_alarms, ca2_budget)
        if is_clone_budget(ca2_budget) is no then
            give back {vals: ca2_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca2_alarms) is no then
            give back {vals: ca2_alarms, budget: ca2_budget, rejected: no}
        end
        set ca2_out to []
        set ca2_left to ca2_budget
        for each ca2_alarm in ca2_alarms
            if ca2_left <= 0 then
                give back {vals: ca2_out, budget: 0, rejected: yes}
            end
            set ca2_left to ca2_left - 1
            if is_record(ca2_alarm) is yes then
                set ca2_record to clone_record_extra(ca2_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca2_left)
                set ca2_left to ca2_record.budget
                set ca2_out to push(ca2_out, ca2_record.value)
                if ca2_record.rejected is yes then
                    give back {vals: ca2_out, budget: ca2_left, rejected: yes}
                end
            else
                if is_list(ca2_alarm) is yes then
                    set ca2_child to clone_alarm_values_d3(ca2_alarm, ca2_left)
                    set ca2_left to ca2_child.budget
                    set ca2_out to push(ca2_out, ca2_child.vals)
                    if ca2_child.rejected is yes then
                        give back {vals: ca2_out, budget: ca2_child.budget, rejected: yes}
                    end
                else
                    set ca2_out to push(ca2_out, ca2_alarm)
                end
            end
        end
        give back {vals: ca2_out, budget: ca2_left, rejected: no}
    end

    to clone_alarm_values_d3(ca3_alarms, ca3_budget)
        if is_clone_budget(ca3_budget) is no then
            give back {vals: ca3_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca3_alarms) is no then
            give back {vals: ca3_alarms, budget: ca3_budget, rejected: no}
        end
        set ca3_out to []
        set ca3_left to ca3_budget
        for each ca3_alarm in ca3_alarms
            if ca3_left <= 0 then
                give back {vals: ca3_out, budget: 0, rejected: yes}
            end
            set ca3_left to ca3_left - 1
            if is_record(ca3_alarm) is yes then
                set ca3_record to clone_record_extra(ca3_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca3_left)
                set ca3_left to ca3_record.budget
                set ca3_out to push(ca3_out, ca3_record.value)
                if ca3_record.rejected is yes then
                    give back {vals: ca3_out, budget: ca3_left, rejected: yes}
                end
            else
                if is_list(ca3_alarm) is yes then
                    set ca3_child to clone_alarm_values_d4(ca3_alarm, ca3_left)
                    set ca3_left to ca3_child.budget
                    set ca3_out to push(ca3_out, ca3_child.vals)
                    if ca3_child.rejected is yes then
                        give back {vals: ca3_out, budget: ca3_child.budget, rejected: yes}
                    end
                else
                    set ca3_out to push(ca3_out, ca3_alarm)
                end
            end
        end
        give back {vals: ca3_out, budget: ca3_left, rejected: no}
    end

    to clone_alarm_values_d4(ca4_alarms, ca4_budget)
        if is_clone_budget(ca4_budget) is no then
            give back {vals: ca4_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca4_alarms) is no then
            give back {vals: ca4_alarms, budget: ca4_budget, rejected: no}
        end
        set ca4_out to []
        set ca4_left to ca4_budget
        for each ca4_alarm in ca4_alarms
            if ca4_left <= 0 then
                give back {vals: ca4_out, budget: 0, rejected: yes}
            end
            set ca4_left to ca4_left - 1
            if is_record(ca4_alarm) is yes then
                set ca4_record to clone_record_extra(ca4_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca4_left)
                set ca4_left to ca4_record.budget
                set ca4_out to push(ca4_out, ca4_record.value)
                if ca4_record.rejected is yes then
                    give back {vals: ca4_out, budget: ca4_left, rejected: yes}
                end
            else
                if is_list(ca4_alarm) is yes then
                    set ca4_child to clone_alarm_values_d5(ca4_alarm, ca4_left)
                    set ca4_left to ca4_child.budget
                    set ca4_out to push(ca4_out, ca4_child.vals)
                    if ca4_child.rejected is yes then
                        give back {vals: ca4_out, budget: ca4_child.budget, rejected: yes}
                    end
                else
                    set ca4_out to push(ca4_out, ca4_alarm)
                end
            end
        end
        give back {vals: ca4_out, budget: ca4_left, rejected: no}
    end

    to clone_alarm_values_d5(ca5_alarms, ca5_budget)
        if is_clone_budget(ca5_budget) is no then
            give back {vals: ca5_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca5_alarms) is no then
            give back {vals: ca5_alarms, budget: ca5_budget, rejected: no}
        end
        set ca5_out to []
        set ca5_left to ca5_budget
        for each ca5_alarm in ca5_alarms
            if ca5_left <= 0 then
                give back {vals: ca5_out, budget: 0, rejected: yes}
            end
            set ca5_left to ca5_left - 1
            if is_record(ca5_alarm) is yes then
                set ca5_record to clone_record_extra(ca5_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca5_left)
                set ca5_left to ca5_record.budget
                set ca5_out to push(ca5_out, ca5_record.value)
                if ca5_record.rejected is yes then
                    give back {vals: ca5_out, budget: ca5_left, rejected: yes}
                end
            else
                if is_list(ca5_alarm) is yes then
                    set ca5_child to clone_alarm_values_d6(ca5_alarm, ca5_left)
                    set ca5_left to ca5_child.budget
                    set ca5_out to push(ca5_out, ca5_child.vals)
                    if ca5_child.rejected is yes then
                        give back {vals: ca5_out, budget: ca5_child.budget, rejected: yes}
                    end
                else
                    set ca5_out to push(ca5_out, ca5_alarm)
                end
            end
        end
        give back {vals: ca5_out, budget: ca5_left, rejected: no}
    end

    to clone_alarm_values_d6(ca6_alarms, ca6_budget)
        if is_clone_budget(ca6_budget) is no then
            give back {vals: ca6_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca6_alarms) is no then
            give back {vals: ca6_alarms, budget: ca6_budget, rejected: no}
        end
        set ca6_out to []
        set ca6_left to ca6_budget
        for each ca6_alarm in ca6_alarms
            if ca6_left <= 0 then
                give back {vals: ca6_out, budget: 0, rejected: yes}
            end
            set ca6_left to ca6_left - 1
            if is_record(ca6_alarm) is yes then
                set ca6_record to clone_record_extra(ca6_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca6_left)
                set ca6_left to ca6_record.budget
                set ca6_out to push(ca6_out, ca6_record.value)
                if ca6_record.rejected is yes then
                    give back {vals: ca6_out, budget: ca6_left, rejected: yes}
                end
            else
                if is_list(ca6_alarm) is yes then
                    set ca6_child to clone_alarm_values_d7(ca6_alarm, ca6_left)
                    set ca6_left to ca6_child.budget
                    set ca6_out to push(ca6_out, ca6_child.vals)
                    if ca6_child.rejected is yes then
                        give back {vals: ca6_out, budget: ca6_child.budget, rejected: yes}
                    end
                else
                    set ca6_out to push(ca6_out, ca6_alarm)
                end
            end
        end
        give back {vals: ca6_out, budget: ca6_left, rejected: no}
    end

    to clone_alarm_values_d7(ca7_alarms, ca7_budget)
        if is_clone_budget(ca7_budget) is no then
            give back {vals: ca7_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca7_alarms) is no then
            give back {vals: ca7_alarms, budget: ca7_budget, rejected: no}
        end
        set ca7_out to []
        set ca7_left to ca7_budget
        for each ca7_alarm in ca7_alarms
            if ca7_left <= 0 then
                give back {vals: ca7_out, budget: 0, rejected: yes}
            end
            set ca7_left to ca7_left - 1
            if is_record(ca7_alarm) is yes then
                set ca7_record to clone_record_extra(ca7_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca7_left)
                set ca7_left to ca7_record.budget
                set ca7_out to push(ca7_out, ca7_record.value)
                if ca7_record.rejected is yes then
                    give back {vals: ca7_out, budget: ca7_left, rejected: yes}
                end
            else
                if is_list(ca7_alarm) is yes then
                    set ca7_child to clone_alarm_values_d8(ca7_alarm, ca7_left)
                    set ca7_left to ca7_child.budget
                    set ca7_out to push(ca7_out, ca7_child.vals)
                    if ca7_child.rejected is yes then
                        give back {vals: ca7_out, budget: ca7_child.budget, rejected: yes}
                    end
                else
                    set ca7_out to push(ca7_out, ca7_alarm)
                end
            end
        end
        give back {vals: ca7_out, budget: ca7_left, rejected: no}
    end

    to clone_alarm_values_d8(ca8_alarms, ca8_budget)
        if is_clone_budget(ca8_budget) is no then
            give back {vals: ca8_alarms, budget: 0, rejected: yes}
        end
        if is_list(ca8_alarms) is no then
            give back {vals: ca8_alarms, budget: ca8_budget, rejected: no}
        end
        set ca8_out to []
        set ca8_left to ca8_budget
        for each ca8_alarm in ca8_alarms
            if ca8_left <= 0 then
                give back {vals: ca8_out, budget: 0, rejected: yes}
            end
            set ca8_left to ca8_left - 1
            if is_record(ca8_alarm) is yes then
                set ca8_record to clone_record_extra(ca8_alarm, MAX_ALARM_EXTRA_CLONE_DEPTH, ca8_left)
                set ca8_left to ca8_record.budget
                set ca8_out to push(ca8_out, ca8_record.value)
                if ca8_record.rejected is yes then
                    give back {vals: ca8_out, budget: ca8_left, rejected: yes}
                end
            else
                if is_list(ca8_alarm) is yes then
                    give back {vals: ca8_out, budget: ca8_left, rejected: yes}
                else
                    set ca8_out to push(ca8_out, ca8_alarm)
                end
            end
        end
        give back {vals: ca8_out, budget: ca8_left, rejected: no}
    end

    to clone_alarm_values_checked(chk_alarms)
        set cavc_res to clone_alarm_values_d0(chk_alarms, MAX_ALARM_CLONE_NODES)
        if cavc_res.rejected is yes then
            give back {ok: no, vals: chk_alarms}
        end
        give back {ok: yes, vals: cavc_res.vals}
    end

    to clone_alarm_values(chk_alarms)
        set cav_checked to clone_alarm_values_checked(chk_alarms)
        give back cav_checked.vals
    end

    to is_alarm_id_used_list(chk_used)
        if is_list(chk_used) is no then
            give back no
        end
        if length(chk_used) > MAX_ALARMS then
            give back no
        end
        for each iaiul_id in chk_used
            if is_safe_alarm_id(iaiul_id) is no then
                give back no
            end
        end
        give back yes
    end

    to alarm_id_used(chk_used, chk_id)
        if is_alarm_id_used_list(chk_used) is no then
            give back no
        end
        if is_safe_alarm_id(chk_id) is no then
            give back no
        end
        for each aiu_id in chk_used
            if aiu_id is chk_id then
                give back yes
            end
        end
        give back no
    end

    to allocate_alarm_id(chk_used)
        if is_alarm_id_used_list(chk_used) is no then
            give back -1
        end
        set aai_id to 0
        while aai_id <= MAX_ALARMS
            if alarm_id_used(chk_used, aai_id) is no then
                give back aai_id
            end
            set aai_id to aai_id + 1
        end
        give back -1
    end

    to normalize_alarm_ids(chk_alarms)
        if is_list(chk_alarms) is no then
            give back chk_alarms
        end
        if length(chk_alarms) > MAX_ALARMS then
            give back clone_alarm_values(chk_alarms)
        end
        set nai_used to []
        for each nai_probe in chk_alarms
            if is_record(nai_probe) is yes then
                if is_safe_alarm_id(nai_probe.id) is yes then
                    if alarm_id_used(nai_used, nai_probe.id) is no then
                        set nai_used to push(nai_used, nai_probe.id)
                    end
                end
            end
        end
        set nai_emitted to []
        set nai_out to []
        for each nai_alarm in chk_alarms
            if is_record(nai_alarm) is yes then
                set nai_fired to no
                if is_flag_value(nai_alarm.fired) is yes then
                    set nai_fired to nai_alarm.fired
                end
                set nai_keep_id to no
                if is_safe_alarm_id(nai_alarm.id) is yes then
                    if alarm_id_used(nai_emitted, nai_alarm.id) is no then
                        set nai_keep_id to yes
                    end
                end
                if nai_keep_id is yes then
                    set nai_emitted to push(nai_emitted, nai_alarm.id)
                    set nai_out to push(nai_out, {at: nai_alarm.at, fired: nai_fired, id: nai_alarm.id})
                else
                    set nai_new_id to allocate_alarm_id(nai_used)
                    if nai_new_id >= 0 then
                        set nai_used to push(nai_used, nai_new_id)
                        set nai_out to push(nai_out, {at: nai_alarm.at, fired: nai_fired, id: nai_new_id})
                    else
                        set nai_out to push(nai_out, {at: nai_alarm.at, fired: nai_fired})
                    end
                end
            else
                if is_list(nai_alarm) is yes then
                    set nai_out to push(nai_out, clone_alarm_values(nai_alarm))
                else
                    set nai_out to push(nai_out, nai_alarm)
                end
            end
        end
        give back nai_out
    end

    to assign_missing_alarm_ids(chk_alarms)
        if is_list(chk_alarms) is no then
            give back chk_alarms
        end
        if length(chk_alarms) > MAX_ALARMS then
            give back clone_alarm_values(chk_alarms)
        end
        set amai_used to []
        for each amai_probe in chk_alarms
            if is_record(amai_probe) is no then
                give back clone_alarm_values(chk_alarms)
            end
            if is_alarm_time_value(amai_probe.at) is no then
                give back clone_alarm_values(chk_alarms)
            end
            if amai_probe.at < 0 then
                give back clone_alarm_values(chk_alarms)
            end
            if is_flag_value(amai_probe.fired) is no then
                give back clone_alarm_values(chk_alarms)
            end
            if amai_probe.id is not nothing then
                if is_safe_alarm_id(amai_probe.id) is no then
                    give back clone_alarm_values(chk_alarms)
                end
                if alarm_id_used(amai_used, amai_probe.id) is yes then
                    give back clone_alarm_values(chk_alarms)
                end
                set amai_used to push(amai_used, amai_probe.id)
            end
        end
        set amai_out to []
        for each amai_alarm in chk_alarms
            set amai_fired to no
            if amai_alarm.fired is yes then
                set amai_fired to yes
            end
            if is_safe_alarm_id(amai_alarm.id) is yes then
                set amai_out to push(amai_out, {at: amai_alarm.at, fired: amai_fired, id: amai_alarm.id})
            else
                set amai_new_id to allocate_alarm_id(amai_used)
                if amai_new_id < 0 then
                    give back clone_alarm_values(chk_alarms)
                end
                set amai_used to push(amai_used, amai_new_id)
                set amai_out to push(amai_out, {at: amai_alarm.at, fired: amai_fired, id: amai_new_id})
            end
        end
        give back amai_out
    end

    to repair_alarm_list(chk_alarms)
        if is_list(chk_alarms) is no then
            give back []
        end
        if length(chk_alarms) > MAX_ALARMS then
            give back []
        end
        set ral_filtered to []
        for each ral_alarm in chk_alarms
            if length(ral_filtered) >= MAX_ALARMS then
                break
            end
            if is_record(ral_alarm) is yes then
                if is_alarm_time_value(ral_alarm.at) is yes then
                    set ral_filtered to push(ral_filtered, ral_alarm)
                end
            end
        end
        give back normalize_alarm_ids(ral_filtered)
    end

    to next_alarm_id_for(chk_value, chk_alarms)
        set nai_next to 0
        if is_safe_alarm_id(chk_value) is yes then
            set nai_next to chk_value
        end
        if is_list(chk_alarms) is no then
            give back nai_next
        end
        set nai_overflow to no
        set nai_used to []
        set nai_count to 0
        for each nai_alarm in chk_alarms
            if nai_count >= MAX_ALARMS then
                give back 0
            end
            set nai_count to nai_count + 1
            if is_record(nai_alarm) is yes then
                if is_safe_alarm_id(nai_alarm.id) is yes then
                    set nai_used to push(nai_used, nai_alarm.id)
                    if nai_alarm.id >= nai_next then
                        if nai_alarm.id >= MAX_SAFE_INT - 1 then
                            set nai_overflow to yes
                        else
                            set nai_next to nai_alarm.id + 1
                        end
                    end
                end
            end
        end
        if nai_overflow is no then
            if is_safe_alarm_id(nai_next) is yes then
                give back nai_next
            end
        end
        set nai_alloc to allocate_alarm_id(nai_used)
        if nai_alloc < 0 then
            give back 0
        end
        give back nai_alloc
    end

    to alarm_slot_for(chk_alarms, chk_token)
        if is_list(chk_alarms) is no then
            give back -1
        end
        if is_safe_alarm_id(chk_token) is no then
            give back -1
        end
        set asf_i to 0
        for each asf_alarm in chk_alarms
            if is_record(asf_alarm) is yes then
                if is_safe_alarm_id(asf_alarm.id) is yes then
                    if asf_alarm.id is chk_token then
                        give back asf_i
                    end
                end
            end
            set asf_i to asf_i + 1
        end
        give back -1
    end

    to alarm_without(chk_alarms, v_skip)
        if is_alarm_list(chk_alarms) is no then
            give back []
        end
        if is_count_value(v_skip) is no then
            give back clone_alarm_values(chk_alarms)
        end
        set aw_out to []
        set aw_i to 0
        for each aw_alarm in chk_alarms
            if aw_i is not v_skip then
                set aw_out to push(aw_out, alarm_with_state(aw_alarm, aw_alarm.fired))
            end
            set aw_i to aw_i + 1
        end
        give back aw_out
    end

    to hpet_clone(chk_hpet)
        if is_record(chk_hpet) is no then
            give back chk_hpet
        end
        give back {
            kind: chk_hpet.kind,
            base: chk_hpet.base,
            period_fs: chk_hpet.period_fs,
            tick_capacity: chk_hpet.tick_capacity,
            counter: chk_hpet.counter,
            total_ticks: chk_hpet.total_ticks,
            elapsed_fs: chk_hpet.elapsed_fs,
            epochs: chk_hpet.epochs,
            tick_base: chk_hpet.tick_base,
            running: chk_hpet.running,
            wraps: chk_hpet.wraps,
            reads: chk_hpet.reads,
            writes: chk_hpet.writes,
            advances: chk_hpet.advances,
            alarms: clone_alarm_values(chk_hpet.alarms),
            alarm_hits: chk_hpet.alarm_hits,
            last_alarm: chk_hpet.last_alarm,
            timers: chk_hpet.timers,
            tick_remainder_fs: chk_hpet.tick_remainder_fs,
            accounted_fs: chk_hpet.accounted_fs,
            accounted_epochs: chk_hpet.accounted_epochs,
            next_alarm_id: chk_hpet.next_alarm_id
        }
    end

    to pit_clone(chk_pit)
        if is_record(chk_pit) is no then
            give back chk_pit
        end
        give back {
            kind: chk_pit.kind,
            base_hz: chk_pit.base_hz,
            hz: chk_pit.hz,
            divisor: chk_pit.divisor,
            period_ns: chk_pit.period_ns,
            elapsed_ns: chk_pit.elapsed_ns,
            epochs: chk_pit.epochs,
            tick_base: chk_pit.tick_base,
            ticks: chk_pit.ticks,
            fires: chk_pit.fires,
            running: chk_pit.running,
            reads: chk_pit.reads,
            writes: chk_pit.writes,
            advances: chk_pit.advances,
            alarms: clone_alarm_values(chk_pit.alarms),
            alarm_hits: chk_pit.alarm_hits,
            last_alarm: chk_pit.last_alarm,
            tick_remainder_ns: chk_pit.tick_remainder_ns,
            accounted_ns: chk_pit.accounted_ns,
            accounted_epochs: chk_pit.accounted_epochs,
            next_alarm_id: chk_pit.next_alarm_id
        }
    end

    to tick_source_clone(chk_source)
        if is_record(chk_source) is no then
            give back chk_source
        end
        give back {
            kind: chk_source.kind,
            hz: chk_source.hz,
            period_ns: chk_source.period_ns,
            elapsed_ns: chk_source.elapsed_ns,
            epochs: chk_source.epochs,
            tick_base: chk_source.tick_base,
            ticks: chk_source.ticks,
            fires: chk_source.fires,
            running: chk_source.running,
            reads: chk_source.reads,
            advances: chk_source.advances,
            tick_remainder_ns: chk_source.tick_remainder_ns,
            accounted_ns: chk_source.accounted_ns,
            accounted_epochs: chk_source.accounted_epochs
        }
    end

    to clock_clone(chk_clock)
        if is_record(chk_clock) is no then
            give back chk_clock
        end
        give back {
            kind: chk_clock.kind,
            source: chk_clock.source,
            hpet: hpet_clone(chk_clock.hpet),
            pit: pit_clone(chk_clock.pit),
            last_now_ns: chk_clock.last_now_ns,
            tick_remainder_fs: chk_clock.tick_remainder_fs,
            selections: chk_clock.selections,
            advances: chk_clock.advances,
            reads: chk_clock.reads,
            writes: chk_clock.writes,
            alarms: clone_alarm_values(chk_clock.alarms),
            alarm_hits: chk_clock.alarm_hits,
            last_alarm: chk_clock.last_alarm,
            next_alarm_id: chk_clock.next_alarm_id
        }
    end

    to hpet_prepare(chk_hpet)
        if is_record(chk_hpet) is no then
            give back chk_hpet
        end
        set hp_out to hpet_clone(chk_hpet)
        set hp_out.period_fs to clamp_bounded(hp_out.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        set hp_out.tick_capacity to clamp_bounded(hp_out.tick_capacity, HPET_COUNTER_SPAN, MAX_TICK_CAPACITY)
        set hp_out.tick_remainder_fs to repair_remainder_value(hp_out.tick_remainder_fs, hp_out.period_fs)
        set hp_out.accounted_fs to repair_count(hp_out.accounted_fs, MAX_ELAPSED_FS)
        set hp_out.accounted_epochs to clamp_epochs(hp_out.accounted_epochs)
        set hp_out.next_alarm_id to repair_next_alarm_id_value(hp_out.next_alarm_id)
        if is_alarm_list(chk_hpet.alarms) is yes then
            set hp_needs_id to no
            for each hp_alarm in hp_out.alarms
                if hp_alarm.id is nothing then
                    set hp_needs_id to yes
                end
            end
            if hp_needs_id is yes then
                set hp_out.alarms to assign_missing_alarm_ids(hp_out.alarms)
            end
        end
        give back hp_out
    end

    to pit_prepare(chk_pit)
        if is_record(chk_pit) is no then
            give back chk_pit
        end
        set pp_out to pit_clone(chk_pit)
        set pp_out.period_ns to pit_period_ns_for(pp_out.hz)
        set pp_out.tick_remainder_ns to repair_remainder_value(pp_out.tick_remainder_ns, pp_out.period_ns)
        set pp_out.accounted_ns to repair_count(pp_out.accounted_ns, MAX_ELAPSED_NS)
        set pp_out.accounted_epochs to clamp_epochs(pp_out.accounted_epochs)
        set pp_out.next_alarm_id to repair_next_alarm_id_value(pp_out.next_alarm_id)
        if is_alarm_list(chk_pit.alarms) is yes then
            set pp_needs_id to no
            for each pp_alarm in pp_out.alarms
                if pp_alarm.id is nothing then
                    set pp_needs_id to yes
                end
            end
            if pp_needs_id is yes then
                set pp_out.alarms to assign_missing_alarm_ids(pp_out.alarms)
            end
        end
        give back pp_out
    end

    to tick_source_prepare(chk_source)
        if is_record(chk_source) is no then
            give back chk_source
        end
        set tsp_out to tick_source_clone(chk_source)
        set tsp_out.period_ns to pit_period_ns_for(tsp_out.hz)
        set tsp_out.tick_remainder_ns to repair_remainder_value(tsp_out.tick_remainder_ns, tsp_out.period_ns)
        set tsp_out.accounted_ns to repair_count(tsp_out.accounted_ns, MAX_ELAPSED_NS)
        set tsp_out.accounted_epochs to clamp_epochs(tsp_out.accounted_epochs)
        give back tsp_out
    end

    to hpet_is_valid(chk_hpet)
        if is_record(chk_hpet) is no then
            give back no
        end
        if chk_hpet.kind is not "hpet" then
            give back no
        end
        if is_count_value(chk_hpet.base) is no then
            give back no
        end
        if chk_hpet.base is not HPET_BASE then
            give back no
        end
        if is_count_value(chk_hpet.period_fs) is no then
            give back no
        end
        if chk_hpet.period_fs <= 0 then
            give back no
        end
        if chk_hpet.period_fs > MAX_PERIOD_FS then
            give back no
        end
        if is_count_value(chk_hpet.tick_capacity) is no then
            give back no
        end
        if chk_hpet.tick_capacity <= 0 then
            give back no
        end
        if chk_hpet.tick_capacity > MAX_TICK_CAPACITY then
            give back no
        end
        if is_count_value(chk_hpet.tick_remainder_fs) is no then
            give back no
        end
        if chk_hpet.tick_remainder_fs >= chk_hpet.period_fs then
            give back no
        end
        if is_count_value(chk_hpet.accounted_fs) is no then
            give back no
        end
        if is_count_value(chk_hpet.accounted_epochs) is no then
            give back no
        end
        if chk_hpet.accounted_epochs > MAX_EPOCHS then
            give back no
        end
        if is_next_alarm_id_value(chk_hpet.next_alarm_id) is no then
            give back no
        end
        if is_count_value(chk_hpet.timers) is no then
            give back no
        end
        if chk_hpet.timers is not HPET_TIMER_COUNT then
            give back no
        end
        if is_count_value(chk_hpet.counter) is no then
            give back no
        end
        if is_count_value(chk_hpet.total_ticks) is no then
            give back no
        end
        if is_count_value(chk_hpet.elapsed_fs) is no then
            give back no
        end
        if is_count_value(chk_hpet.epochs) is no then
            give back no
        end
        if chk_hpet.epochs > MAX_EPOCHS then
            give back no
        end
        if is_count_value(chk_hpet.tick_base) is no then
            give back no
        end
        if chk_hpet.tick_base > chk_hpet.total_ticks then
            give back no
        end
        if is_flag_value(chk_hpet.running) is no then
            give back no
        end
        if is_count_value(chk_hpet.wraps) is no then
            give back no
        end
        if is_count_value(chk_hpet.reads) is no then
            give back no
        end
        if is_count_value(chk_hpet.writes) is no then
            give back no
        end
        if is_count_value(chk_hpet.advances) is no then
            give back no
        end
        if is_alarm_list(chk_hpet.alarms) is no then
            give back no
        end
        if is_count_value(chk_hpet.alarm_hits) is no then
            give back no
        end
        if is_alarm_index_value(chk_hpet.last_alarm) is no then
            give back no
        end
        if chk_hpet.epochs is 0 then
            if chk_hpet.tick_base is not 0 then
                give back no
            end
        end
        if chk_hpet.tick_base > 0 then
            set hv_base_bound to absolute_ticks(chk_hpet.epochs, 0, MAX_ELAPSED_FS, chk_hpet.period_fs, MAX_ELAPSED_FS)
            if chk_hpet.tick_base > hv_base_bound then
                give back no
            end
        end
        set hv_div to count_divmod(chk_hpet.total_ticks, chk_hpet.tick_capacity, MAX_ELAPSED_FS)
        if chk_hpet.wraps is not hv_div.q then
            give back no
        end
        if chk_hpet.counter is not hv_div.r then
            give back no
        end
        give back yes
    end

    to pit_is_valid(chk_pit)
        if is_record(chk_pit) is no then
            give back no
        end
        if chk_pit.kind is not "pit" then
            give back no
        end
        if is_count_value(chk_pit.base_hz) is no then
            give back no
        end
        if chk_pit.base_hz is not PIT_BASE_HZ then
            give back no
        end
        if is_count_value(chk_pit.hz) is no then
            give back no
        end
        if chk_pit.hz <= 0 then
            give back no
        end
        if chk_pit.hz > PIT_BASE_HZ then
            give back no
        end
        if is_count_value(chk_pit.divisor) is no then
            give back no
        end
        if pit_divisor_for(chk_pit.hz) <= 0 then
            give back no
        end
        if chk_pit.divisor <= 0 then
            give back no
        end
        if chk_pit.divisor > PIT_MAX_DIVISOR then
            give back no
        end
        if chk_pit.divisor is not pit_divisor_for(chk_pit.hz) then
            give back no
        end
        if is_count_value(chk_pit.period_ns) is no then
            give back no
        end
        if chk_pit.period_ns is not pit_period_ns_for(chk_pit.hz) then
            give back no
        end
        if chk_pit.period_ns <= 0 then
            give back no
        end
        if chk_pit.period_ns > MAX_ELAPSED_NS then
            give back no
        end
        if is_count_value(chk_pit.tick_remainder_ns) is no then
            give back no
        end
        if chk_pit.tick_remainder_ns >= chk_pit.period_ns then
            give back no
        end
        if is_count_value(chk_pit.accounted_ns) is no then
            give back no
        end
        if chk_pit.accounted_ns > MAX_ELAPSED_NS then
            give back no
        end
        if is_count_value(chk_pit.accounted_epochs) is no then
            give back no
        end
        if chk_pit.accounted_epochs > MAX_EPOCHS then
            give back no
        end
        if is_next_alarm_id_value(chk_pit.next_alarm_id) is no then
            give back no
        end
        if is_count_value(chk_pit.elapsed_ns) is no then
            give back no
        end
        if chk_pit.elapsed_ns > MAX_ELAPSED_NS then
            give back no
        end
        if is_count_value(chk_pit.epochs) is no then
            give back no
        end
        if chk_pit.epochs > MAX_EPOCHS then
            give back no
        end
        if is_count_value(chk_pit.tick_base) is no then
            give back no
        end
        if is_count_value(chk_pit.ticks) is no then
            give back no
        end
        if chk_pit.tick_base > chk_pit.ticks then
            give back no
        end
        if chk_pit.epochs is 0 then
            if chk_pit.tick_base is not 0 then
                give back no
            end
        end
        if is_count_value(chk_pit.fires) is no then
            give back no
        end
        if is_flag_value(chk_pit.running) is no then
            give back no
        end
        if is_count_value(chk_pit.reads) is no then
            give back no
        end
        if is_count_value(chk_pit.writes) is no then
            give back no
        end
        if is_count_value(chk_pit.advances) is no then
            give back no
        end
        if is_alarm_list(chk_pit.alarms) is no then
            give back no
        end
        if is_count_value(chk_pit.alarm_hits) is no then
            give back no
        end
        if is_alarm_index_value(chk_pit.last_alarm) is no then
            give back no
        end
        if chk_pit.tick_base > 0 then
            if chk_pit.tick_base is not MAX_ELAPSED_FS then
                if chk_pit.epochs > 0 then
                    set pv_base_bound to absolute_ticks(chk_pit.epochs, 0, MAX_ELAPSED_NS, chk_pit.period_ns, MAX_ELAPSED_FS)
                    if chk_pit.tick_base > pv_base_bound then
                        give back no
                    end
                end
            end
        end
        give back yes
    end

    to tick_source_is_valid(chk_source)
        if is_record(chk_source) is no then
            give back no
        end
        if chk_source.kind is not "tick_source" then
            give back no
        end
        if is_count_value(chk_source.hz) is no then
            give back no
        end
        if chk_source.hz <= 0 then
            give back no
        end
        if chk_source.hz > PIT_BASE_HZ then
            give back no
        end
        if is_count_value(chk_source.period_ns) is no then
            give back no
        end
        if chk_source.period_ns is not pit_period_ns_for(chk_source.hz) then
            give back no
        end
        if chk_source.period_ns <= 0 then
            give back no
        end
        if chk_source.period_ns > MAX_ELAPSED_NS then
            give back no
        end
        if is_count_value(chk_source.tick_remainder_ns) is no then
            give back no
        end
        if chk_source.tick_remainder_ns >= chk_source.period_ns then
            give back no
        end
        if is_count_value(chk_source.accounted_ns) is no then
            give back no
        end
        if chk_source.accounted_ns > MAX_ELAPSED_NS then
            give back no
        end
        if is_count_value(chk_source.accounted_epochs) is no then
            give back no
        end
        if chk_source.accounted_epochs > MAX_EPOCHS then
            give back no
        end
        if is_count_value(chk_source.elapsed_ns) is no then
            give back no
        end
        if chk_source.elapsed_ns > MAX_ELAPSED_NS then
            give back no
        end
        if is_count_value(chk_source.epochs) is no then
            give back no
        end
        if chk_source.epochs > MAX_EPOCHS then
            give back no
        end
        if is_count_value(chk_source.tick_base) is no then
            give back no
        end
        if is_count_value(chk_source.ticks) is no then
            give back no
        end
        if chk_source.tick_base > chk_source.ticks then
            give back no
        end
        if chk_source.epochs is 0 then
            if chk_source.tick_base is not 0 then
                give back no
            end
        end
        if is_count_value(chk_source.fires) is no then
            give back no
        end
        if is_flag_value(chk_source.running) is no then
            give back no
        end
        if is_count_value(chk_source.reads) is no then
            give back no
        end
        if is_count_value(chk_source.advances) is no then
            give back no
        end
        if chk_source.tick_base > 0 then
            if chk_source.tick_base is not MAX_ELAPSED_FS then
                if chk_source.epochs > 0 then
                    set tsv_base_bound to absolute_ticks(chk_source.epochs, 0, MAX_ELAPSED_NS, chk_source.period_ns, MAX_ELAPSED_FS)
                    if chk_source.tick_base > tsv_base_bound then
                        give back no
                    end
                end
            end
        end
        give back yes
    end

    to clock_core_valid(chk_clock, chk_strict_source)
        if is_record(chk_clock) is no then
            give back no
        end
        if chk_clock.kind is not "clock" then
            give back no
        end
        if is_text(chk_clock.source) is no then
            give back no
        end
        if chk_strict_source is yes then
            if chk_clock.source is not "hpet" then
                if chk_clock.source is not "pit" then
                    give back no
                end
            end
        end
        if hpet_is_valid(chk_clock.hpet) is no then
            give back no
        end
        if pit_is_valid(chk_clock.pit) is no then
            give back no
        end
        if is_count_value(chk_clock.last_now_ns) is no then
            give back no
        end
        if chk_clock.last_now_ns > MAX_TIMELINE_NS then
            give back no
        end
        if is_count_value(chk_clock.tick_remainder_fs) is no then
            give back no
        end
        if chk_clock.tick_remainder_fs >= FS_PER_NS then
            give back no
        end
        if is_count_value(chk_clock.selections) is no then
            give back no
        end
        if is_count_value(chk_clock.advances) is no then
            give back no
        end
        if is_count_value(chk_clock.reads) is no then
            give back no
        end
        if is_count_value(chk_clock.writes) is no then
            give back no
        end
        if is_alarm_list(chk_clock.alarms) is no then
            give back no
        end
        if is_count_value(chk_clock.alarm_hits) is no then
            give back no
        end
        if is_alarm_index_value(chk_clock.last_alarm) is no then
            give back no
        end
        if is_next_alarm_id_value(chk_clock.next_alarm_id) is no then
            give back no
        end
        give back yes
    end

    to clock_is_valid(chk_clock)
        give back clock_core_valid(chk_clock, yes)
    end

    to clock_is_valid_lenient(chk_clock)
        give back clock_core_valid(chk_clock, no)
    end

    to saturated_epochs(chk_epochs)
        if is_raw_time_value(chk_epochs) is no then
            give back 0
        end
        if chk_epochs > MAX_EPOCHS then
            give back MAX_EPOCHS
        end
        give back chk_epochs
    end

    to saturated_ns(chk_ns)
        if is_raw_time_value(chk_ns) is no then
            give back 0
        end
        if chk_ns > MAX_ELAPSED_NS then
            give back MAX_ELAPSED_NS
        end
        give back chk_ns
    end

    to hpet_now_ns(v15_hpet)
        if is_record(v15_hpet) is no then
            give back 0
        end
        if v15_hpet.kind is not "hpet" then
            give back 0
        end
        if is_raw_time_value(v15_hpet.elapsed_fs) is no then
            give back 0
        end
        if is_raw_time_value(v15_hpet.epochs) is no then
            give back 0
        end
        set v15_epochs to clamp_epochs(v15_hpet.epochs)
        set v15_elapsed to hpet_elapsed_ns(v15_hpet)
        if hpet_is_valid(v15_hpet) is no then
            if v15_epochs >= MAX_EPOCHS then
                give back MAX_TIMELINE_NS
            end
            if v15_elapsed >= MAX_ELAPSED_NS then
                give back MAX_TIMELINE_NS
            end
        end
        give back timeline_ns_from_epochs(v15_epochs, v15_elapsed)
    end

    to pit_now_ns(v34_pit)
        if is_record(v34_pit) is no then
            give back 0
        end
        if v34_pit.kind is not "pit" then
            give back 0
        end
        if is_raw_time_value(v34_pit.elapsed_ns) is no then
            give back 0
        end
        if is_raw_time_value(v34_pit.epochs) is no then
            give back 0
        end
        set v34_epochs to clamp_epochs(v34_pit.epochs)
        set v34_elapsed to safe_count(v34_pit.elapsed_ns)
        if v34_elapsed > MAX_ELAPSED_NS then
            set v34_elapsed to MAX_ELAPSED_NS
        end
        if pit_is_valid(v34_pit) is no then
            if v34_epochs >= MAX_EPOCHS then
                give back MAX_TIMELINE_NS
            end
            if v34_elapsed >= MAX_ELAPSED_NS then
                give back MAX_TIMELINE_NS
            end
        end
        give back timeline_ns_from_epochs(v34_epochs, v34_elapsed)
    end

    to tick_source_now_ns(v65_source)
        if is_record(v65_source) is no then
            give back 0
        end
        if v65_source.kind is not "tick_source" then
            give back 0
        end
        if is_raw_time_value(v65_source.elapsed_ns) is no then
            give back 0
        end
        if is_raw_time_value(v65_source.epochs) is no then
            give back 0
        end
        set v65_epochs to clamp_epochs(v65_source.epochs)
        set v65_elapsed to safe_count(v65_source.elapsed_ns)
        if v65_elapsed > MAX_ELAPSED_NS then
            set v65_elapsed to MAX_ELAPSED_NS
        end
        if tick_source_is_valid(v65_source) is no then
            if v65_epochs >= MAX_EPOCHS then
                give back MAX_TIMELINE_NS
            end
            if v65_elapsed >= MAX_ELAPSED_NS then
                give back MAX_TIMELINE_NS
            end
        end
        give back timeline_ns_from_epochs(v65_epochs, v65_elapsed)
    end

    to hpet_new_with(v3_period_fs, v3_span)
        set v3_period to clamp_bounded(v3_period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        set v3_capacity to clamp_bounded(v3_span, HPET_COUNTER_SPAN, MAX_TICK_CAPACITY)
        give back {
            kind: "hpet",
            base: HPET_BASE,
            period_fs: v3_period,
            tick_capacity: v3_capacity,
            counter: 0,
            total_ticks: 0,
            elapsed_fs: 0,
            epochs: 0,
            tick_base: 0,
            running: no,
            wraps: 0,
            reads: 0,
            writes: 0,
            advances: 0,
            alarms: [],
            alarm_hits: 0,
            last_alarm: -1,
            timers: HPET_TIMER_COUNT,
            tick_remainder_fs: 0,
            accounted_fs: 0,
            accounted_epochs: 0,
            next_alarm_id: 0
        }
    end

    to hpet_new()
        give back hpet_new_with(DEFAULT_HPET_PERIOD_FS, HPET_COUNTER_SPAN)
    end

    to new_hpet()
        give back hpet_new()
    end

    to hpet_period_ns(v6_hpet)
        set v6_work to hpet_prepare(v6_hpet)
        if hpet_is_valid(v6_work) is no then
            give back 0
        end
        set v6_ns to split_divmod(split_from_count(v6_work.period_fs), FS_PER_NS, MAX_ELAPSED_NS).q
        if v6_ns < 1 then
            set v6_ns to 1
        end
        give back v6_ns
    end

    to hpet_period_fs(v7_hpet)
        set v7_work to hpet_prepare(v7_hpet)
        if hpet_is_valid(v7_work) is no then
            if is_record(v7_work) is yes then
                if v7_work.kind is "hpet" then
                    give back 0
                end
            end
            give back DEFAULT_HPET_PERIOD_FS
        end
        give back v7_work.period_fs
    end

    to hpet_base_hz(v8_hpet)
        set v8_work to hpet_prepare(v8_hpet)
        if hpet_is_valid(v8_work) is no then
            give back 0
        end
        give back split_divmod(split_from_count(FS_PER_SECOND), v8_work.period_fs, MAX_ELAPSED_FS).q
    end

    to hpet_sync(v9_hpet)
        if is_record(v9_hpet) is no then
            give back v9_hpet
        end
        if v9_hpet.kind is not "hpet" then
            give back hpet_clone(v9_hpet)
        end
        set v9_out to hpet_clone(v9_hpet)
        set v9_out.base to HPET_BASE
        set v9_out.period_fs to clamp_bounded(v9_out.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        set v9_out.tick_capacity to clamp_bounded(v9_out.tick_capacity, HPET_COUNTER_SPAN, MAX_TICK_CAPACITY)
        set v9_out.timers to HPET_TIMER_COUNT
        if is_flag_value(v9_out.running) is no then
            set v9_out.running to no
        end
        if is_alarm_index_value(v9_out.last_alarm) is no then
            set v9_out.last_alarm to -1
        end
        set v9_out.alarms to repair_alarm_list(v9_out.alarms)
        set v9_out.tick_remainder_fs to repair_remainder_value(v9_out.tick_remainder_fs, v9_out.period_fs)
        set v9_out.accounted_fs to repair_count(v9_out.accounted_fs, MAX_ELAPSED_FS)
        set v9_out.accounted_epochs to clamp_epochs(v9_out.accounted_epochs)
        set v9_out.next_alarm_id to repair_next_alarm_id_value(v9_out.next_alarm_id)
        set v9_out.elapsed_fs to repair_count(v9_out.elapsed_fs, MAX_ELAPSED_FS)
        set v9_out.epochs to repair_count(v9_out.epochs, MAX_EPOCHS)
        set v9_out.reads to repair_count(v9_out.reads, MAX_ELAPSED_FS)
        set v9_out.writes to repair_count(v9_out.writes, MAX_ELAPSED_FS)
        set v9_out.advances to repair_count(v9_out.advances, MAX_ELAPSED_FS)
        set v9_out.alarm_hits to repair_count(v9_out.alarm_hits, MAX_ELAPSED_FS)
        set v9_base_ticks to absolute_ticks(v9_out.epochs, 0, MAX_ELAPSED_FS, v9_out.period_fs, MAX_ELAPSED_FS)
        set v9_out.tick_base to v9_base_ticks
        set v9_previous to repair_count(v9_out.total_ticks, MAX_ELAPSED_FS)
        set v9_accounted to no
        if is_count_value(v9_hpet.total_ticks) is yes then
            if is_count_value(v9_out.accounted_fs) is yes then
                if is_count_value(v9_out.accounted_epochs) is yes then
                    if is_count_value(v9_out.tick_remainder_fs) is yes then
                        if v9_out.accounted_fs is v9_out.elapsed_fs then
                            if v9_out.accounted_epochs is v9_out.epochs then
                                if v9_out.tick_remainder_fs >= 0 then
                                    if v9_out.tick_remainder_fs < v9_out.period_fs then
                                        set v9_accounted to yes
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        if v9_accounted is yes then
            set v9_out.total_ticks to v9_previous
        else
            set v9_total_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_FS)), v9_out.epochs), split_to_big(split_from_count(v9_out.elapsed_fs)))
            set v9_seed_div to big_divmod_count(v9_total_big, v9_out.period_fs, MAX_ELAPSED_FS)
            set v9_ticks to v9_seed_div.q
            if v9_ticks < v9_previous then
                set v9_ticks to v9_previous
            end
            set v9_out.total_ticks to v9_ticks
            set v9_rem_checked to split_to_num_checked(v9_seed_div.rs)
            if v9_rem_checked.ok is yes then
                set v9_out.tick_remainder_fs to v9_rem_checked.value
            else
                set v9_out.tick_remainder_fs to 0
            end
            if v9_out.tick_remainder_fs >= v9_out.period_fs then
                set v9_out.tick_remainder_fs to 0
            end
        end
        set v9_out.accounted_fs to v9_out.elapsed_fs
        set v9_out.accounted_epochs to v9_out.epochs
        set v9_out.next_alarm_id to next_alarm_id_for(v9_out.next_alarm_id, v9_out.alarms)
        set v9_div to count_divmod(v9_out.total_ticks, v9_out.tick_capacity, MAX_ELAPSED_FS)
        set v9_out.wraps to v9_div.q
        set v9_out.counter to v9_div.r
        give back v9_out
    end

    to hpet_start(v10_hpet)
        set v10_original to hpet_clone(v10_hpet)
        set v10_work to hpet_prepare(v10_hpet)
        if hpet_is_valid(v10_work) is no then
            give back v10_original
        end
        set v10_work.running to yes
        set v10_work.writes to sat_add(v10_work.writes, 1)
        give back v10_work
    end

    to hpet_stop(v11_hpet)
        set v11_original to hpet_clone(v11_hpet)
        set v11_work to hpet_prepare(v11_hpet)
        if hpet_is_valid(v11_work) is no then
            give back v11_original
        end
        set v11_work.running to no
        set v11_work.writes to sat_add(v11_work.writes, 1)
        give back v11_work
    end

    to hpet_fire_alarms(v21_hpet)
        set v21_original to hpet_clone(v21_hpet)
        set v21_work to hpet_prepare(v21_hpet)
        if hpet_is_valid(v21_work) is no then
            give back v21_original
        end
        set v21_now to hpet_now_ns(v21_work)
        set v21_out to []
        set v21_hits to 0
        set v21_last to v21_work.last_alarm
        for each v21_alarm in v21_work.alarms
            if v21_alarm.fired is yes then
                set v21_out to push(v21_out, alarm_with_state(v21_alarm, yes))
            else
                if v21_alarm.at <= v21_now then
                    set v21_hits to v21_hits + 1
                    if v21_alarm.at > v21_last then
                        set v21_last to v21_alarm.at
                    end
                    set v21_out to push(v21_out, alarm_with_state(v21_alarm, yes))
                else
                    set v21_out to push(v21_out, alarm_with_state(v21_alarm, no))
                end
            end
        end
        set v21_work.alarms to v21_out
        set v21_work.alarm_hits to sat_add(v21_work.alarm_hits, v21_hits)
        if v21_hits > 0 then
            set v21_work.last_alarm to v21_last
        end
        give back v21_work
    end

    to hpet_advance_fs_checked(v12_original, v12_work, v12_fs_big, v12_allow_large)
        if is_big_record(v12_fs_big) is no then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "bad_fs"
            }
        end
        if big_cmp(v12_fs_big, {l0: 0, l1: 0, l2: 0, l3: 0}) < 0 then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "bad_fs"
            }
        end
        set v12_cap_big to split_to_big(split_from_count(MAX_ELAPSED_FS))
        if v12_allow_large is not yes then
            set v12_cap_big to split_to_big(split_from_count(MAX_ADVANCE_FS))
        end
        if big_cmp(v12_fs_big, v12_cap_big) > 0 then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "too_large"
            }
        end
        if v12_work.running is no then
            give back {
                ok: yes,
                hpet: v12_work,
                fires: 0,
                ticks: v12_work.total_ticks,
                nanoseconds: hpet_now_ns(v12_work),
                reason: "stopped"
            }
        end
        if fs_horizon_exceeded(split_to_big(split_from_count(v12_work.elapsed_fs)), v12_fs_big) is yes then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "too_large"
            }
        end
        set v12_period to v12_work.period_fs
        set v12_cap_fs_split to split_from_count(MAX_ELAPSED_FS)
        set v12_cap_fs_big to split_to_big(v12_cap_fs_split)
        set v12_base_ticks to repair_count(v12_work.total_ticks, MAX_ELAPSED_FS)
        set v12_base_split to split_from_count(v12_base_ticks)
        set v12_remainder_split to {hi: 0, lo: 0}
        set v12_accounted to no
        if is_count_value(v12_work.total_ticks) is yes then
            if is_count_value(v12_work.accounted_fs) is yes then
                if is_count_value(v12_work.accounted_epochs) is yes then
                    if is_count_value(v12_work.tick_remainder_fs) is yes then
                        if v12_work.accounted_fs is v12_work.elapsed_fs then
                            if v12_work.accounted_epochs is v12_work.epochs then
                                if v12_work.tick_remainder_fs >= 0 then
                                    if v12_work.tick_remainder_fs < v12_period then
                                        set v12_accounted to yes
                                        set v12_remainder_split to split_from_count(v12_work.tick_remainder_fs)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        if v12_accounted is no then
            set v12_elapsed_split to split_from_count(v12_work.elapsed_fs)
            set v12_total_big to big_add(big_mul_small(v12_cap_fs_big, v12_work.epochs), split_to_big(v12_elapsed_split))
            set v12_seed_div to big_divmod_count(v12_total_big, v12_period, MAX_ELAPSED_FS)
            if split_cmp(v12_seed_div.qs, v12_base_split) >= 0 then
                set v12_base_split to v12_seed_div.qs
                set v12_remainder_split to v12_seed_div.rs
            end
        end
        set v12_add_big to big_add(split_to_big(v12_remainder_split), v12_fs_big)
        set v12_add_div to big_divmod_count(v12_add_big, v12_period, MAX_ELAPSED_FS)
        if v12_add_div.capped is yes then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "too_large"
            }
        end
        set v12_room_split to split_sub(v12_cap_fs_split, v12_base_split)
        if split_cmp(v12_add_div.qs, v12_room_split) > 0 then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "too_large"
            }
        end
        set v12_ticks_split to split_add(v12_base_split, v12_add_div.qs)
        set v12_ticks to split_to_num_rounded(v12_ticks_split)
        set v12_rem_checked to split_to_num_checked(v12_add_div.rs)
        if v12_rem_checked.ok is no then
            set v12_remainder to split_to_num_rounded(v12_add_div.rs)
        else
            set v12_remainder to v12_rem_checked.value
        end
        if v12_remainder >= v12_period then
            set v12_remainder to 0
        end
        set v12_epochs to v12_work.epochs
        set v12_elapsed_big to split_to_big(split_from_count(v12_work.elapsed_fs))
        set v12_next_big to big_add(v12_elapsed_big, v12_fs_big)
        if big_cmp(v12_next_big, v12_cap_fs_big) > 0 then
            if v12_epochs >= MAX_EPOCHS then
                give back {
                    ok: no,
                    hpet: v12_original,
                    fires: 0,
                    ticks: v12_original.total_ticks,
                    nanoseconds: hpet_now_ns(v12_original),
                    reason: "too_large"
                }
            end
            set v12_next_big to big_sub(v12_next_big, v12_cap_fs_big)
            set v12_epochs to v12_epochs + 1
        end
        set v12_next to big_to_num_rounded(v12_next_big)
        if v12_next > MAX_ELAPSED_FS then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "too_large"
            }
        end
        if big_cmp(v12_fs_big, {l0: 0, l1: 0, l2: 0, l3: 0}) > 0 then
            if v12_epochs is v12_work.epochs then
                if v12_next is v12_work.elapsed_fs then
                    give back {
                        ok: no,
                        hpet: v12_original,
                        fires: 0,
                        ticks: v12_original.total_ticks,
                        nanoseconds: hpet_now_ns(v12_original),
                        reason: "too_large"
                    }
                end
            end
        end
        set v12_work.epochs to v12_epochs
        set v12_work.elapsed_fs to v12_next
        set v12_work.total_ticks to v12_ticks
        set v12_work.tick_remainder_fs to v12_remainder
        set v12_work.accounted_fs to v12_next
        set v12_work.accounted_epochs to v12_epochs
        set v12_work to hpet_sync(v12_work)
        set v12_work.advances to sat_add(v12_work.advances, 1)
        set v12_now to hpet_now_ns(v12_work)
        set v12_fired to due_alarm_count(v12_work.alarms, v12_now)
        set v12_work to hpet_fire_alarms(v12_work)
        give back {
            ok: yes,
            hpet: v12_work,
            fires: v12_fired,
            ticks: v12_work.total_ticks,
            nanoseconds: hpet_now_ns(v12_work),
            reason: "ok"
        }
    end

    to hpet_advance_fs_value(v12_hpet, v12_fs, v12_allow_large)
        if is_record(v12_hpet) is yes then
            if is_alarm_list(v12_hpet.alarms) is no then
                give back {ok: no, hpet: hpet_clone(v12_hpet), fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_hpet"}
            end
        end
        set v12_original to hpet_clone(v12_hpet)
        set v12_work to hpet_prepare(v12_hpet)
        if hpet_is_valid(v12_work) is no then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_hpet"
            }
        end
        if is_count_value(v12_fs) is no then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "bad_fs"
            }
        end
        if v12_fs < 0 then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "bad_fs"
            }
        end
        if v12_allow_large is not yes then
            if v12_fs > MAX_ADVANCE_FS then
                give back {
                    ok: no,
                    hpet: v12_original,
                    fires: 0,
                    ticks: v12_original.total_ticks,
                    nanoseconds: hpet_now_ns(v12_original),
                    reason: "too_large"
                }
            end
        else
            if v12_fs > MAX_ELAPSED_FS then
                give back {
                    ok: no,
                    hpet: v12_original,
                    fires: 0,
                    ticks: v12_original.total_ticks,
                    nanoseconds: hpet_now_ns(v12_original),
                    reason: "too_large"
                }
            end
        end
        set v12_fs_split to split_from_count(v12_fs)
        set v12_fs_checked to split_to_num_checked(v12_fs_split)
        if v12_fs_checked.ok is no then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "bad_fs"
            }
        end
        if v12_fs_checked.value is not v12_fs then
            give back {
                ok: no,
                hpet: v12_original,
                fires: 0,
                ticks: v12_original.total_ticks,
                nanoseconds: hpet_now_ns(v12_original),
                reason: "bad_fs"
            }
        end
        set v12_fs_big to split_to_big(v12_fs_split)
        give back hpet_advance_fs_checked(v12_original, v12_work, v12_fs_big, v12_allow_large)
    end

    to hpet_advance_fs(v12_hpet, v12_fs)
        give back hpet_advance_fs_value(v12_hpet, v12_fs, no)
    end

    to hpet_advance_fs_raw(v12_hpet, v12_fs)
        give back hpet_advance_fs_value(v12_hpet, v12_fs, no)
    end

    to hpet_advance_ns_impl(v13_hpet, v13_ns, v13_allow_large)
        set v13_original to hpet_clone(v13_hpet)
        set v13_work to hpet_prepare(v13_hpet)
        if hpet_is_valid(v13_work) is no then
            give back {
                ok: no,
                hpet: v13_original,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_hpet"
            }
        end
        if is_safe_integer(v13_ns) is no then
            give back {
                ok: no,
                hpet: v13_original,
                fires: 0,
                ticks: v13_original.total_ticks,
                nanoseconds: hpet_now_ns(v13_original),
                reason: "bad_ns"
            }
        end
        if v13_ns < 0 then
            give back {
                ok: no,
                hpet: v13_original,
                fires: 0,
                ticks: v13_original.total_ticks,
                nanoseconds: hpet_now_ns(v13_original),
                reason: "bad_ns"
            }
        end
        if v13_allow_large is not yes then
            if v13_ns > MAX_ADVANCE_NS then
                give back {
                    ok: no,
                    hpet: v13_original,
                    fires: 0,
                    ticks: v13_original.total_ticks,
                    nanoseconds: hpet_now_ns(v13_original),
                    reason: "too_large"
                }
            end
        else
            if v13_ns > MAX_ELAPSED_NS then
                give back {
                    ok: no,
                    hpet: v13_original,
                    fires: 0,
                    ticks: v13_original.total_ticks,
                    nanoseconds: hpet_now_ns(v13_original),
                    reason: "too_large"
                }
            end
        end
        if v13_work.running is no then
            give back {
                ok: yes,
                hpet: v13_work,
                fires: 0,
                ticks: v13_work.total_ticks,
                nanoseconds: hpet_now_ns(v13_work),
                reason: "stopped"
            }
        end
        set v13_ns_big to split_to_big(split_from_count(v13_ns))
        set v13_scaled_big to big_mul_small(v13_ns_big, FS_PER_NS)
        set v13_cap_big to split_to_big(split_from_count(MAX_ELAPSED_FS))
        if v13_allow_large is not yes then
            set v13_cap_big to split_to_big(split_from_count(MAX_ADVANCE_FS))
        end
        if big_cmp(v13_scaled_big, v13_cap_big) > 0 then
            give back {
                ok: no,
                hpet: v13_original,
                fires: 0,
                ticks: v13_original.total_ticks,
                nanoseconds: hpet_now_ns(v13_original),
                reason: "too_large"
            }
        end
        give back hpet_advance_fs_checked(v13_original, v13_work, v13_scaled_big, v13_allow_large)
    end

    to hpet_advance_ns(v13_hpet, v13_ns)
        give back hpet_advance_ns_impl(v13_hpet, v13_ns, no)
    end

    to hpet_tick_once(v14_hpet)
        set v14_original to hpet_clone(v14_hpet)
        set v14_work to hpet_prepare(v14_hpet)
        if hpet_is_valid(v14_work) is no then
            give back {ok: no, hpet: v14_original, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_hpet"}
        end
        if v14_work.running is no then
            give back {
                ok: yes,
                hpet: v14_work,
                fires: 0,
                ticks: v14_work.total_ticks,
                nanoseconds: hpet_now_ns(v14_work),
                reason: "stopped"
            }
        end
        set v14_fs_big to split_to_big(split_from_count(v14_work.period_fs))
        set v14_cap_big to split_to_big(split_from_count(MAX_ELAPSED_FS))
        if big_cmp(v14_fs_big, v14_cap_big) > 0 then
            give back {
                ok: no,
                hpet: v14_original,
                fires: 0,
                ticks: v14_work.total_ticks,
                nanoseconds: hpet_now_ns(v14_work),
                reason: "too_large"
            }
        end
        give back hpet_advance_fs_checked(v14_original, v14_work, v14_fs_big, yes)
    end

    to hpet_now_us(v16_hpet)
        if hpet_is_valid(v16_hpet) is no then
            give back 0
        end
        give back floor(hpet_now_ns(v16_hpet) / 1000)
    end

    to hpet_now_ms(v17_hpet)
        if hpet_is_valid(v17_hpet) is no then
            give back 0
        end
        give back floor(hpet_now_ns(v17_hpet) / 1000000)
    end

    to hpet_seconds(v18_hpet)
        if hpet_is_valid(v18_hpet) is no then
            give back 0
        end
        give back floor(hpet_now_ns(v18_hpet) / NS_PER_SECOND)
    end

    to hpet_now_s(v74_hpet)
        give back hpet_seconds(v74_hpet)
    end

    to hpet_counter(v19_hpet)
        if hpet_is_valid(v19_hpet) is no then
            give back 0
        end
        give back v19_hpet.counter
    end

    to hpet_read(v20_hpet)
        set v20_original to hpet_clone(v20_hpet)
        set v20_work to hpet_prepare(v20_hpet)
        if hpet_is_valid(v20_work) is no then
            give back {
                ok: no,
                hpet: v20_original,
                counter: 0,
                ticks: 0,
                nanoseconds: 0,
                wraps: 0,
                period_fs: DEFAULT_HPET_PERIOD_FS,
                reason: "bad_hpet"
            }
        end
        set v20_work.reads to sat_add(v20_work.reads, 1)
        give back {
            ok: yes,
            hpet: v20_work,
            counter: v20_work.counter,
            ticks: v20_work.total_ticks,
            nanoseconds: hpet_now_ns(v20_work),
            wraps: v20_work.wraps,
            period_fs: v20_work.period_fs,
            reason: "ok"
        }
    end

    to hpet_set_alarm(v22_hpet, v22_at)
        set v22_original to hpet_clone(v22_hpet)
        set v22_work to hpet_prepare(v22_hpet)
        if hpet_is_valid(v22_work) is no then
            give back {ok: no, hpet: v22_original, index: -1, reason: "bad_hpet"}
        end
        if is_number(v22_at) is yes then
            if v22_at is v22_at then
                if v22_at > MAX_TIMELINE_NS then
                    give back {ok: no, hpet: v22_original, index: -1, reason: "too_large"}
                end
                if v22_at < 0 then
                    if is_integer_value(v22_at) is yes then
                        give back {ok: no, hpet: v22_original, index: -1, reason: "in_past"}
                    end
                end
            end
        end
        if is_alarm_time_value(v22_at) is no then
            give back {ok: no, hpet: v22_original, index: -1, reason: "bad_at"}
        end
        set v22_now to hpet_now_ns(v22_work)
        if v22_at < v22_now then
            give back {ok: no, hpet: v22_original, index: -1, reason: "in_past"}
        end
        if length(v22_work.alarms) >= MAX_ALARMS then
            give back {ok: no, hpet: v22_original, index: -1, reason: "full"}
        end
        set v22_id to next_alarm_id_for(v22_work.next_alarm_id, v22_work.alarms)
        if is_safe_alarm_id(v22_id) is no then
            give back {ok: no, hpet: v22_original, index: -1, reason: "full"}
        end
        set v22_work.alarms to push(v22_work.alarms, {at: v22_at, fired: no, id: v22_id})
        set v22_work.next_alarm_id to v22_id + 1
        set v22_work.writes to sat_add(v22_work.writes, 1)
        give back {
            ok: yes,
            hpet: v22_work,
            index: v22_id,
            id: v22_id,
            reason: "ok"
        }
    end

    to hpet_ack_alarm(v94_hpet, v94_index)
        set v94_original to hpet_clone(v94_hpet)
        set v94_work to hpet_prepare(v94_hpet)
        if hpet_is_valid(v94_work) is no then
            give back {ok: no, hpet: v94_original, index: -1, reason: "bad_hpet"}
        end
        set v94_slot to alarm_slot_for(v94_work.alarms, v94_index)
        if v94_slot < 0 then
            give back {ok: no, hpet: v94_original, index: -1, reason: "bad_index"}
        end
        set v94_entry to v94_work.alarms[v94_slot]
        if v94_entry.fired is not yes then
            give back {ok: no, hpet: v94_original, index: -1, reason: "not_fired"}
        end
        set v94_work.alarms to alarm_without(v94_work.alarms, v94_slot)
        set v94_work.writes to sat_add(v94_work.writes, 1)
        give back {ok: yes, hpet: v94_work, index: v94_entry.id, id: v94_entry.id, reason: "ok"}
    end

    to hpet_cancel_alarm(v95_hpet, v95_index)
        set v95_original to hpet_clone(v95_hpet)
        set v95_work to hpet_prepare(v95_hpet)
        if hpet_is_valid(v95_work) is no then
            give back {ok: no, hpet: v95_original, index: -1, reason: "bad_hpet"}
        end
        set v95_slot to alarm_slot_for(v95_work.alarms, v95_index)
        if v95_slot < 0 then
            give back {ok: no, hpet: v95_original, index: -1, reason: "bad_index"}
        end
        set v95_entry to v95_work.alarms[v95_slot]
        if v95_entry.fired is yes then
            give back {ok: no, hpet: v95_original, index: -1, reason: "already_fired"}
        end
        set v95_work.alarms to alarm_without(v95_work.alarms, v95_slot)
        set v95_work.writes to sat_add(v95_work.writes, 1)
        give back {ok: yes, hpet: v95_work, index: v95_entry.id, id: v95_entry.id, reason: "ok"}
    end

    to hpet_pending_alarms(v23_hpet)
        set v23_work to hpet_prepare(v23_hpet)
        if hpet_is_valid(v23_work) is no then
            give back 0
        end
        set v23_count to 0
        for each v23_alarm in v23_work.alarms
            if v23_alarm.fired is not yes then
                set v23_count to v23_count + 1
            end
        end
        give back v23_count
    end

    to hpet_reset(v24_hpet)
        set v24_original to hpet_clone(v24_hpet)
        set v24_work to hpet_prepare(v24_hpet)
        if hpet_is_valid(v24_work) is no then
            give back v24_original
        end
        set v24_work.counter to 0
        set v24_work.total_ticks to 0
        set v24_work.elapsed_fs to 0
        set v24_work.epochs to 0
        set v24_work.tick_base to 0
        set v24_work.wraps to 0
        set v24_work.alarms to []
        set v24_work.alarm_hits to 0
        set v24_work.last_alarm to -1
        set v24_work.reads to 0
        set v24_work.advances to 0
        set v24_work.tick_remainder_fs to 0
        set v24_work.accounted_fs to 0
        set v24_work.accounted_epochs to 0
        set v24_work.next_alarm_id to 0
        set v24_work.writes to sat_add(v24_work.writes, 1)
        give back v24_work
    end

    to hpet_stats(v25_hpet)
        set v25_work to hpet_prepare(v25_hpet)
        if hpet_is_valid(v25_work) is no then
            give back {ok: no, reason: "bad_hpet"}
        end
        set v25_period_ns to split_divmod(split_from_count(v25_work.period_fs), FS_PER_NS, MAX_ELAPSED_NS).q
        if v25_period_ns < 1 then
            set v25_period_ns to 1
        end
        give back {
            kind: v25_work.kind,
            base: v25_work.base,
            period_fs: v25_work.period_fs,
            period_ns: v25_period_ns,
            tick_capacity: v25_work.tick_capacity,
            counter: v25_work.counter,
            total_ticks: v25_work.total_ticks,
            nanoseconds: hpet_now_ns(v25_work),
            running: v25_work.running,
            wraps: v25_work.wraps,
            reads: v25_work.reads,
            advances: v25_work.advances,
            alarms: length(v25_work.alarms),
            pending_alarms: hpet_pending_alarms(v25_work),
            alarm_hits: v25_work.alarm_hits
        }
    end

    to pit_new(v28_hz)
        set v28_rate to pit_rate_for(v28_hz)
        if pit_divisor_for(v28_rate) <= 0 then
            set v28_rate to DEFAULT_TICK_HZ
        end
        give back {
            kind: "pit",
            base_hz: PIT_BASE_HZ,
            hz: v28_rate,
            divisor: pit_divisor_for(v28_rate),
            period_ns: pit_period_ns_for(v28_rate),
            elapsed_ns: 0,
            epochs: 0,
            tick_base: 0,
            ticks: 0,
            fires: 0,
            running: no,
            reads: 0,
            writes: 0,
            advances: 0,
            alarms: [],
            alarm_hits: 0,
            last_alarm: -1,
            tick_remainder_ns: 0,
            accounted_ns: 0,
            accounted_epochs: 0,
            next_alarm_id: 0
        }
    end

    to new_pit(v29_hz)
        give back pit_new(v29_hz)
    end

    to pit_start(v30_pit)
        set v30_original to pit_clone(v30_pit)
        set v30_work to pit_prepare(v30_pit)
        if pit_is_valid(v30_work) is no then
            give back v30_original
        end
        set v30_work.running to yes
        set v30_work.writes to sat_add(v30_work.writes, 1)
        give back v30_work
    end

    to pit_stop(v31_pit)
        set v31_original to pit_clone(v31_pit)
        set v31_work to pit_prepare(v31_pit)
        if pit_is_valid(v31_work) is no then
            give back v31_original
        end
        set v31_work.running to no
        set v31_work.writes to sat_add(v31_work.writes, 1)
        give back v31_work
    end

    to pit_fire_alarms(v39_pit)
        set v39_original to pit_clone(v39_pit)
        set v39_work to pit_prepare(v39_pit)
        if pit_is_valid(v39_work) is no then
            give back v39_original
        end
        set v39_now to pit_now_ns(v39_work)
        set v39_out to []
        set v39_hits to 0
        set v39_last to v39_work.last_alarm
        for each v39_alarm in v39_work.alarms
            if v39_alarm.fired is yes then
                set v39_out to push(v39_out, alarm_with_state(v39_alarm, yes))
            else
                if v39_alarm.at <= v39_now then
                    set v39_hits to v39_hits + 1
                    if v39_alarm.at > v39_last then
                        set v39_last to v39_alarm.at
                    end
                    set v39_out to push(v39_out, alarm_with_state(v39_alarm, yes))
                else
                    set v39_out to push(v39_out, alarm_with_state(v39_alarm, no))
                end
            end
        end
        set v39_work.alarms to v39_out
        set v39_work.alarm_hits to sat_add(v39_work.alarm_hits, v39_hits)
        if v39_hits > 0 then
            set v39_work.last_alarm to v39_last
        end
        give back v39_work
    end

    to pit_advance_ns(v32_pit, v32_ns)
        if is_record(v32_pit) is yes then
            if is_alarm_list(v32_pit.alarms) is no then
                give back {ok: no, pit: pit_clone(v32_pit), fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_pit"}
            end
        end
        set v32_original to pit_clone(v32_pit)
        set v32_work to pit_prepare(v32_pit)
        if pit_is_valid(v32_work) is no then
            give back {
                ok: no,
                pit: v32_original,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_pit"
            }
        end
        if is_safe_integer(v32_ns) is no then
            give back {
                ok: no,
                pit: v32_original,
                fires: 0,
                ticks: v32_original.ticks,
                nanoseconds: pit_now_ns(v32_original),
                reason: "bad_ns"
            }
        end
        if v32_ns < 0 then
            give back {
                ok: no,
                pit: v32_original,
                fires: 0,
                ticks: v32_original.ticks,
                nanoseconds: pit_now_ns(v32_original),
                reason: "bad_ns"
            }
        end
        if v32_ns > MAX_ADVANCE_NS then
            give back {
                ok: no,
                pit: v32_original,
                fires: 0,
                ticks: v32_original.ticks,
                nanoseconds: pit_now_ns(v32_original),
                reason: "too_large"
            }
        end
        if v32_work.running is no then
            give back {
                ok: yes,
                pit: v32_work,
                fires: 0,
                ticks: v32_work.ticks,
                nanoseconds: pit_now_ns(v32_work),
                reason: "stopped"
            }
        end
        if ns_horizon_exceeded(v32_work.elapsed_ns, v32_ns) is yes then
            give back {
                ok: no,
                pit: v32_original,
                fires: 0,
                ticks: v32_original.ticks,
                nanoseconds: pit_now_ns(v32_original),
                reason: "too_large"
            }
        end
        set v32_period to v32_work.period_ns
        set v32_base_ticks to repair_count(v32_work.ticks, MAX_ELAPSED_FS)
        set v32_remainder to 0
        set v32_accounted to no
        if is_count_value(v32_work.ticks) is yes then
            if is_count_value(v32_work.accounted_ns) is yes then
                if is_count_value(v32_work.accounted_epochs) is yes then
                    if is_count_value(v32_work.tick_remainder_ns) is yes then
                        if v32_work.accounted_ns is v32_work.elapsed_ns then
                            if v32_work.accounted_epochs is v32_work.epochs then
                                if v32_work.tick_remainder_ns >= 0 then
                                    if v32_work.tick_remainder_ns < v32_period then
                                        set v32_accounted to yes
                                        set v32_remainder to v32_work.tick_remainder_ns
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        if v32_accounted is no then
            set v32_total_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_NS)), v32_work.epochs), split_to_big(split_from_count(v32_work.elapsed_ns)))
            set v32_seed_div to big_divmod_count(v32_total_big, v32_period, MAX_ELAPSED_FS)
            if split_cmp(v32_seed_div.qs, split_from_count(v32_base_ticks)) >= 0 then
                set v32_q_checked to split_to_num_checked(v32_seed_div.qs)
                if v32_q_checked.ok is no then
                    give back {
                        ok: no,
                        pit: v32_original,
                        fires: 0,
                        ticks: v32_original.ticks,
                        nanoseconds: pit_now_ns(v32_original),
                        reason: "too_large"
                    }
                end
                set v32_r_checked to split_to_num_checked(v32_seed_div.rs)
                if v32_r_checked.ok is no then
                    give back {
                        ok: no,
                        pit: v32_original,
                        fires: 0,
                        ticks: v32_original.ticks,
                        nanoseconds: pit_now_ns(v32_original),
                        reason: "too_large"
                    }
                end
                set v32_base_ticks to v32_q_checked.value
                set v32_remainder to v32_r_checked.value
            end
        end
        set v32_add_div to split_divmod(split_from_count(v32_remainder + v32_ns), v32_period, MAX_ELAPSED_FS)
        if v32_add_div.q > MAX_ELAPSED_FS - v32_base_ticks then
            give back {
                ok: no,
                pit: v32_original,
                fires: 0,
                ticks: v32_original.ticks,
                nanoseconds: pit_now_ns(v32_original),
                reason: "too_large"
            }
        end
        set v32_fires to v32_add_div.q
        set v32_due to v32_base_ticks + v32_fires
        set v32_remainder to v32_add_div.r
        set v32_epochs to v32_work.epochs
        set v32_next to v32_work.elapsed_ns + v32_ns
        if v32_ns > 0 then
            if v32_next > MAX_ELAPSED_NS then
                if v32_epochs >= MAX_EPOCHS then
                    give back {
                        ok: no,
                        pit: v32_original,
                        fires: 0,
                        ticks: v32_original.ticks,
                        nanoseconds: pit_now_ns(v32_original),
                        reason: "too_large"
                    }
                end
                set v32_next to v32_next - MAX_ELAPSED_NS
                set v32_epochs to v32_epochs + 1
            end
            if v32_epochs is v32_work.epochs then
                if v32_next is v32_work.elapsed_ns then
                    give back {
                        ok: no,
                        pit: v32_original,
                        fires: 0,
                        ticks: v32_original.ticks,
                        nanoseconds: pit_now_ns(v32_original),
                        reason: "too_large"
                    }
                end
            end
        end
        set v32_base_ticks to absolute_ticks(v32_epochs, 0, MAX_ELAPSED_NS, v32_period, MAX_ELAPSED_FS)
        if v32_base_ticks > v32_due then
            set v32_base_ticks to v32_due
        end
        set v32_work.epochs to v32_epochs
        set v32_work.elapsed_ns to v32_next
        set v32_work.tick_base to v32_base_ticks
        set v32_work.ticks to v32_due
        set v32_work.tick_remainder_ns to v32_remainder
        set v32_work.accounted_ns to v32_next
        set v32_work.accounted_epochs to v32_epochs
        set v32_work.fires to sat_add(v32_work.fires, v32_fires)
        set v32_work.advances to sat_add(v32_work.advances, 1)
        set v32_work to pit_fire_alarms(v32_work)
        give back {
            ok: yes,
            pit: v32_work,
            fires: v32_fires,
            ticks: v32_work.ticks,
            nanoseconds: pit_now_ns(v32_work),
            reason: "ok"
        }
    end

    to pit_tick(v33_pit)
        set v33_original to pit_clone(v33_pit)
        set v33_work to pit_prepare(v33_pit)
        if pit_is_valid(v33_work) is no then
            give back {ok: no, pit: v33_original, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_pit"}
        end
        give back pit_advance_ns(v33_work, v33_work.period_ns)
    end

    to pit_now_us(v35_pit)
        if pit_is_valid(v35_pit) is no then
            give back 0
        end
        give back floor(pit_now_ns(v35_pit) / 1000)
    end

    to pit_now_ms(v36_pit)
        if pit_is_valid(v36_pit) is no then
            give back 0
        end
        give back floor(pit_now_ns(v36_pit) / 1000000)
    end

    to pit_seconds(v37_pit)
        if pit_is_valid(v37_pit) is no then
            give back 0
        end
        give back floor(pit_now_ns(v37_pit) / NS_PER_SECOND)
    end

    to pit_now_s(v75_pit)
        give back pit_seconds(v75_pit)
    end

    to pit_ticks(v38_pit)
        if pit_is_valid(v38_pit) is no then
            give back 0
        end
        give back v38_pit.ticks
    end

    to pit_set_alarm(v40_pit, v40_at)
        set v40_original to pit_clone(v40_pit)
        set v40_work to pit_prepare(v40_pit)
        if pit_is_valid(v40_work) is no then
            give back {ok: no, pit: v40_original, index: -1, reason: "bad_pit"}
        end
        if is_number(v40_at) is yes then
            if v40_at is v40_at then
                if v40_at > MAX_TIMELINE_NS then
                    give back {ok: no, pit: v40_original, index: -1, reason: "too_large"}
                end
                if v40_at < 0 then
                    if is_integer_value(v40_at) is yes then
                        give back {ok: no, pit: v40_original, index: -1, reason: "in_past"}
                    end
                end
            end
        end
        if is_alarm_time_value(v40_at) is no then
            give back {ok: no, pit: v40_original, index: -1, reason: "bad_at"}
        end
        if v40_at < pit_now_ns(v40_work) then
            give back {ok: no, pit: v40_original, index: -1, reason: "in_past"}
        end
        if length(v40_work.alarms) >= MAX_ALARMS then
            give back {ok: no, pit: v40_original, index: -1, reason: "full"}
        end
        set v40_id to next_alarm_id_for(v40_work.next_alarm_id, v40_work.alarms)
        if is_safe_alarm_id(v40_id) is no then
            give back {ok: no, pit: v40_original, index: -1, reason: "full"}
        end
        set v40_work.alarms to push(v40_work.alarms, {at: v40_at, fired: no, id: v40_id})
        set v40_work.next_alarm_id to v40_id + 1
        set v40_work.writes to sat_add(v40_work.writes, 1)
        give back {
            ok: yes,
            pit: v40_work,
            index: v40_id,
            id: v40_id,
            reason: "ok"
        }
    end

    to pit_ack_alarm(v96_pit, v96_index)
        set v96_original to pit_clone(v96_pit)
        set v96_work to pit_prepare(v96_pit)
        if pit_is_valid(v96_work) is no then
            give back {ok: no, pit: v96_original, index: -1, reason: "bad_pit"}
        end
        set v96_slot to alarm_slot_for(v96_work.alarms, v96_index)
        if v96_slot < 0 then
            give back {ok: no, pit: v96_original, index: -1, reason: "bad_index"}
        end
        set v96_entry to v96_work.alarms[v96_slot]
        if v96_entry.fired is not yes then
            give back {ok: no, pit: v96_original, index: -1, reason: "not_fired"}
        end
        set v96_work.alarms to alarm_without(v96_work.alarms, v96_slot)
        set v96_work.writes to sat_add(v96_work.writes, 1)
        give back {ok: yes, pit: v96_work, index: v96_entry.id, id: v96_entry.id, reason: "ok"}
    end

    to pit_cancel_alarm(v97_pit, v97_index)
        set v97_original to pit_clone(v97_pit)
        set v97_work to pit_prepare(v97_pit)
        if pit_is_valid(v97_work) is no then
            give back {ok: no, pit: v97_original, index: -1, reason: "bad_pit"}
        end
        set v97_slot to alarm_slot_for(v97_work.alarms, v97_index)
        if v97_slot < 0 then
            give back {ok: no, pit: v97_original, index: -1, reason: "bad_index"}
        end
        set v97_entry to v97_work.alarms[v97_slot]
        if v97_entry.fired is yes then
            give back {ok: no, pit: v97_original, index: -1, reason: "already_fired"}
        end
        set v97_work.alarms to alarm_without(v97_work.alarms, v97_slot)
        set v97_work.writes to sat_add(v97_work.writes, 1)
        give back {ok: yes, pit: v97_work, index: v97_entry.id, id: v97_entry.id, reason: "ok"}
    end

    to pit_pending_alarms(v41_pit)
        set v41_work to pit_prepare(v41_pit)
        if pit_is_valid(v41_work) is no then
            give back 0
        end
        set v41_count to 0
        for each v41_alarm in v41_work.alarms
            if v41_alarm.fired is not yes then
                set v41_count to v41_count + 1
            end
        end
        give back v41_count
    end

    to pit_read(v42_pit)
        set v42_original to pit_clone(v42_pit)
        set v42_work to pit_prepare(v42_pit)
        if pit_is_valid(v42_work) is no then
            give back {
                ok: no,
                pit: v42_original,
                ticks: 0,
                nanoseconds: 0,
                period_ns: 0,
                reason: "bad_pit"
            }
        end
        set v42_work.reads to sat_add(v42_work.reads, 1)
        give back {
            ok: yes,
            pit: v42_work,
            ticks: v42_work.ticks,
            nanoseconds: pit_now_ns(v42_work),
            period_ns: v42_work.period_ns,
            reason: "ok"
        }
    end

    to pit_reset(v43_pit)
        set v43_original to pit_clone(v43_pit)
        set v43_work to pit_prepare(v43_pit)
        if pit_is_valid(v43_work) is no then
            give back v43_original
        end
        set v43_work.elapsed_ns to 0
        set v43_work.epochs to 0
        set v43_work.tick_base to 0
        set v43_work.ticks to 0
        set v43_work.fires to 0
        set v43_work.alarms to []
        set v43_work.alarm_hits to 0
        set v43_work.last_alarm to -1
        set v43_work.reads to 0
        set v43_work.advances to 0
        set v43_work.tick_remainder_ns to 0
        set v43_work.accounted_ns to 0
        set v43_work.accounted_epochs to 0
        set v43_work.next_alarm_id to 0
        set v43_work.writes to sat_add(v43_work.writes, 1)
        give back v43_work
    end

    to pit_stats(v44_pit)
        set v44_work to pit_prepare(v44_pit)
        if pit_is_valid(v44_work) is no then
            give back {ok: no, reason: "bad_pit"}
        end
        give back {
            kind: v44_work.kind,
            base_hz: v44_work.base_hz,
            hz: v44_work.hz,
            divisor: v44_work.divisor,
            period_ns: v44_work.period_ns,
            elapsed_ns: pit_now_ns(v44_work),
            ticks: v44_work.ticks,
            fires: v44_work.fires,
            running: v44_work.running,
            reads: v44_work.reads,
            advances: v44_work.advances,
            alarms: length(v44_work.alarms),
            pending_alarms: pit_pending_alarms(v44_work),
            alarm_hits: v44_work.alarm_hits
        }
    end

    to clock_new()
        set v45_hpet to hpet_start(hpet_new())
        set v45_pit to pit_start(pit_new(DEFAULT_TICK_HZ))
        give back {
            kind: "clock",
            source: "hpet",
            hpet: v45_hpet,
            pit: v45_pit,
            last_now_ns: 0,
            tick_remainder_fs: 0,
            selections: 0,
            advances: 0,
            reads: 0,
            writes: 0,
            alarms: [],
            alarm_hits: 0,
            last_alarm: -1,
            next_alarm_id: 0
        }
    end

    to clock_new_with(v46_source)
        set v46_clock to clock_new()
        if is_text(v46_source) is yes then
            if v46_source is "pit" then
                set v46_clock.source to "pit"
                set v46_clock.selections to 1
            else
                if v46_source is "hpet" then
                    set v46_clock.source to "hpet"
                    set v46_clock.selections to 1
                else
                    set v46_clock.source to "hpet"
                    set v46_clock.selections to 0
                end
            end
        end
        give back v46_clock
    end

    to hpet_copy(v81_hpet)
        give back hpet_clone(v81_hpet)
    end

    to pit_copy(v82_pit)
        give back pit_clone(v82_pit)
    end

    to hpet_advance_ns_chunked(v90_hpet, v90_ns)
        set v90_original to hpet_copy(v90_hpet)
        set v90_prepared to hpet_prepare(v90_hpet)
        if hpet_is_valid(v90_prepared) is no then
            give back {ok: no, hpet: v90_original, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_hpet"}
        end
        if is_safe_integer(v90_ns) is no then
            give back {ok: no, hpet: v90_original, fires: 0, ticks: v90_original.total_ticks, nanoseconds: hpet_now_ns(v90_original), reason: "bad_ns"}
        end
        if v90_ns < 0 then
            give back {ok: no, hpet: v90_original, fires: 0, ticks: v90_original.total_ticks, nanoseconds: hpet_now_ns(v90_original), reason: "bad_ns"}
        end
        if v90_ns > MAX_ELAPSED_NS then
            give back {ok: no, hpet: v90_original, fires: 0, ticks: v90_original.total_ticks, nanoseconds: hpet_now_ns(v90_original), reason: "too_large"}
        end
        if v90_prepared.running is no then
            give back {ok: yes, hpet: hpet_copy(v90_prepared), fires: 0, ticks: v90_prepared.total_ticks, nanoseconds: hpet_now_ns(v90_prepared), reason: "stopped"}
        end
        set v90_ns_fs_big to big_mul_small(split_to_big(split_from_count(v90_ns)), FS_PER_NS)
        if fs_horizon_exceeded(split_to_big(split_from_count(v90_prepared.elapsed_fs)), v90_ns_fs_big) is yes then
            give back {ok: no, hpet: v90_original, fires: 0, ticks: v90_original.total_ticks, nanoseconds: hpet_now_ns(v90_original), reason: "too_large"}
        end
        set v90_current to hpet_copy(v90_prepared)
        set v90_remaining to v90_ns
        set v90_fires to 0
        set v90_ticks to v90_current.total_ticks
        set v90_nanoseconds to hpet_now_ns(v90_current)
        set v90_guard to 0
        set v90_max_guard to floor(MAX_ELAPSED_NS / MAX_ADVANCE_NS) + 2
        while v90_remaining > 0
            set v90_guard to v90_guard + 1
            if v90_guard > v90_max_guard then
                give back {ok: no, hpet: v90_original, fires: 0, ticks: v90_original.total_ticks, nanoseconds: hpet_now_ns(v90_original), reason: "too_large"}
            end
            set v90_chunk to v90_remaining
            if v90_chunk > MAX_ADVANCE_NS then
                set v90_chunk to MAX_ADVANCE_NS
            end
            set v90_result to hpet_advance_ns(v90_current, v90_chunk)
            if v90_result.ok is no then
                give back {ok: no, hpet: v90_original, fires: 0, ticks: v90_original.total_ticks, nanoseconds: hpet_now_ns(v90_original), reason: v90_result.reason}
            end
            set v90_current to v90_result.hpet
            set v90_fires to sat_add(v90_fires, v90_result.fires)
            set v90_ticks to v90_result.ticks
            set v90_nanoseconds to v90_result.nanoseconds
            set v90_remaining to v90_remaining - v90_chunk
        end
        give back {ok: yes, hpet: v90_current, fires: v90_fires, ticks: v90_ticks, nanoseconds: v90_nanoseconds, reason: "ok"}
    end

    to pit_advance_ns_chunked(v91_pit, v91_ns)
        set v91_original to pit_copy(v91_pit)
        set v91_prepared to pit_prepare(v91_pit)
        if pit_is_valid(v91_prepared) is no then
            give back {ok: no, pit: v91_original, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_pit"}
        end
        if is_safe_integer(v91_ns) is no then
            give back {ok: no, pit: v91_original, fires: 0, ticks: v91_original.ticks, nanoseconds: pit_now_ns(v91_original), reason: "bad_ns"}
        end
        if v91_ns < 0 then
            give back {ok: no, pit: v91_original, fires: 0, ticks: v91_original.ticks, nanoseconds: pit_now_ns(v91_original), reason: "bad_ns"}
        end
        if v91_ns > MAX_ELAPSED_NS then
            give back {ok: no, pit: v91_original, fires: 0, ticks: v91_original.ticks, nanoseconds: pit_now_ns(v91_original), reason: "too_large"}
        end
        if v91_prepared.running is no then
            give back {ok: yes, pit: pit_copy(v91_prepared), fires: 0, ticks: v91_prepared.ticks, nanoseconds: pit_now_ns(v91_prepared), reason: "stopped"}
        end
        if ns_horizon_exceeded(v91_prepared.elapsed_ns, v91_ns) is yes then
            give back {ok: no, pit: v91_original, fires: 0, ticks: v91_original.ticks, nanoseconds: pit_now_ns(v91_original), reason: "too_large"}
        end
        set v91_current to pit_copy(v91_prepared)
        set v91_remaining to v91_ns
        set v91_fires to 0
        set v91_ticks to v91_current.ticks
        set v91_nanoseconds to pit_now_ns(v91_current)
        set v91_guard to 0
        set v91_max_guard to floor(MAX_ELAPSED_NS / MAX_ADVANCE_NS) + 2
        while v91_remaining > 0
            set v91_guard to v91_guard + 1
            if v91_guard > v91_max_guard then
                give back {ok: no, pit: v91_original, fires: 0, ticks: v91_original.ticks, nanoseconds: pit_now_ns(v91_original), reason: "too_large"}
            end
            set v91_chunk to v91_remaining
            if v91_chunk > MAX_ADVANCE_NS then
                set v91_chunk to MAX_ADVANCE_NS
            end
            set v91_result to pit_advance_ns(v91_current, v91_chunk)
            if v91_result.ok is no then
                give back {ok: no, pit: v91_original, fires: 0, ticks: v91_original.ticks, nanoseconds: pit_now_ns(v91_original), reason: v91_result.reason}
            end
            set v91_current to v91_result.pit
            set v91_fires to sat_add(v91_fires, v91_result.fires)
            set v91_ticks to v91_result.ticks
            set v91_nanoseconds to v91_result.nanoseconds
            set v91_remaining to v91_remaining - v91_chunk
        end
        give back {ok: yes, pit: v91_current, fires: v91_fires, ticks: v91_ticks, nanoseconds: v91_nanoseconds, reason: "ok"}
    end

    to hpet_advance_ns_unbounded(v92_hpet, v92_ns)
        set v92_original to hpet_copy(v92_hpet)
        set v92_prepared to hpet_prepare(v92_hpet)
        if hpet_is_valid(v92_prepared) is no then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_hpet"}
        end
        if is_count_value(v92_ns) is no then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "bad_ns"}
        end
        if v92_ns < 0 then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "bad_ns"}
        end
        if v92_ns > MAX_TIMELINE_NS then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
        end
        if v92_prepared.running is no then
            give back {ok: yes, hpet: hpet_copy(v92_prepared), fires: 0, ticks: v92_prepared.total_ticks, nanoseconds: hpet_now_ns(v92_prepared), reason: "stopped"}
        end
        set v92_current_fs_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_FS)), v92_prepared.epochs), split_to_big(split_from_count(v92_prepared.elapsed_fs)))
        set v92_req_fs_big to big_mul_small(split_to_big(split_from_count(v92_ns)), FS_PER_NS)
        set v92_cap_timeline_big to big_mul_small(split_to_big(split_from_count(MAX_TIMELINE_NS)), FS_PER_NS)
        if big_cmp(big_add(v92_current_fs_big, v92_req_fs_big), v92_cap_timeline_big) > 0 then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
        end
        if v92_ns <= MAX_ELAPSED_NS then
            give back hpet_advance_ns_impl(v92_prepared, v92_ns, yes)
        end
        set v92_qr to big_divmod_count(split_to_big(split_from_count(v92_ns)), MAX_ELAPSED_NS, MAX_EPOCHS)
        set v92_q_checked to split_to_num_checked(v92_qr.qs)
        set v92_r_checked to split_to_num_checked(v92_qr.rs)
        if v92_q_checked.ok is no then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
        end
        if v92_r_checked.ok is no then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
        end
        set v92_q to v92_q_checked.value
        set v92_r to v92_r_checked.value
        set v92_next_epochs to v92_prepared.epochs + v92_q
        if v92_next_epochs > MAX_EPOCHS then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
        end
        set v92_base_elapsed_fs to v92_prepared.elapsed_fs
        set v92_residual_ns to v92_r
        set v92_elapsed_big to split_to_big(split_from_count(v92_prepared.elapsed_fs))
        set v92_residual_fs_big to big_mul_small(split_to_big(split_from_count(v92_r)), FS_PER_NS)
        set v92_sum_fs_big to big_add(v92_elapsed_big, v92_residual_fs_big)
        set v92_cap_fs_big to split_to_big(split_from_count(MAX_ELAPSED_FS))
        if big_cmp(v92_sum_fs_big, v92_cap_fs_big) >= 0 then
            set v92_sum_fs_big to big_sub(v92_sum_fs_big, v92_cap_fs_big)
            set v92_next_epochs to v92_next_epochs + 1
            if v92_next_epochs > MAX_EPOCHS then
                give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
            end
            set v92_elapsed_div to big_divmod_count(v92_sum_fs_big, FS_PER_NS, MAX_ELAPSED_FS)
            set v92_elapsed_q_checked to split_to_num_checked(v92_elapsed_div.qs)
            set v92_elapsed_r_checked to split_to_num_checked(v92_elapsed_div.rs)
            if v92_elapsed_q_checked.ok is no then
                give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
            end
            if v92_elapsed_r_checked.ok is no then
                give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
            end
            set v92_residual_ns to v92_elapsed_q_checked.value
            set v92_base_elapsed_fs to v92_elapsed_r_checked.value
        end
        set v92_current to hpet_copy(v92_prepared)
        set v92_total_fs_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_FS)), v92_next_epochs), split_to_big(split_from_count(v92_base_elapsed_fs)))
        set v92_seed to big_divmod_count(v92_total_fs_big, v92_prepared.period_fs, MAX_ELAPSED_FS)
        set v92_previous to repair_count(v92_prepared.total_ticks, MAX_ELAPSED_FS)
        set v92_ticks_checked to split_to_num_checked(v92_seed.qs)
        set v92_rem_checked to split_to_num_checked(v92_seed.rs)
        if v92_ticks_checked.ok is no then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
        end
        if v92_rem_checked.ok is no then
            give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
        end
        set v92_ticks to v92_ticks_checked.value
        if v92_ticks < v92_previous then
            set v92_ticks to v92_previous
        end
        set v92_base_ticks to absolute_ticks(v92_next_epochs, 0, MAX_ELAPSED_FS, v92_prepared.period_fs, MAX_ELAPSED_FS)
        if v92_base_ticks > v92_ticks then
            set v92_base_ticks to v92_ticks
        end
        set v92_current.epochs to v92_next_epochs
        set v92_current.elapsed_fs to v92_base_elapsed_fs
        set v92_current.total_ticks to v92_ticks
        set v92_current.tick_base to v92_base_ticks
        set v92_current.tick_remainder_fs to v92_rem_checked.value
        if v92_current.tick_remainder_fs >= v92_prepared.period_fs then
            set v92_current.tick_remainder_fs to 0
        end
        set v92_current.accounted_fs to v92_current.elapsed_fs
        set v92_current.accounted_epochs to v92_next_epochs
        set v92_current to hpet_sync(v92_current)
        if v92_residual_ns > 0 then
            set v92_result to hpet_advance_ns_chunked(v92_current, v92_residual_ns)
            if v92_result.ok is no then
                give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: v92_result.reason}
            end
            give back v92_result
        end
        set v92_current.advances to sat_add(v92_current.advances, 1)
        set v92_now to hpet_now_ns(v92_current)
        set v92_fired to due_alarm_count(v92_current.alarms, v92_now)
        set v92_current to hpet_fire_alarms(v92_current)
        give back {ok: yes, hpet: v92_current, fires: v92_fired, ticks: v92_current.total_ticks, nanoseconds: hpet_now_ns(v92_current), reason: "ok"}
    end

    to pit_advance_ns_unbounded(v93_pit, v93_ns)
        set v93_original to pit_copy(v93_pit)
        set v93_prepared to pit_prepare(v93_pit)
        if pit_is_valid(v93_prepared) is no then
            give back {ok: no, pit: v93_original, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_pit"}
        end
        if is_count_value(v93_ns) is no then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "bad_ns"}
        end
        if v93_ns < 0 then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "bad_ns"}
        end
        if v93_ns > MAX_TIMELINE_NS then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
        end
        if v93_prepared.running is no then
            give back {ok: yes, pit: pit_copy(v93_prepared), fires: 0, ticks: v93_prepared.ticks, nanoseconds: pit_now_ns(v93_prepared), reason: "stopped"}
        end
        set v93_current_ns_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_NS)), v93_prepared.epochs), split_to_big(split_from_count(v93_prepared.elapsed_ns)))
        set v93_end_big to big_add(v93_current_ns_big, split_to_big(split_from_count(v93_ns)))
        if big_cmp(v93_end_big, split_to_big(split_from_count(MAX_TIMELINE_NS))) > 0 then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
        end
        if v93_ns <= MAX_ELAPSED_NS then
            give back pit_advance_ns_chunked(v93_prepared, v93_ns)
        end
        set v93_qr to big_divmod_count(split_to_big(split_from_count(v93_ns)), MAX_ELAPSED_NS, MAX_EPOCHS)
        set v93_q_checked to split_to_num_checked(v93_qr.qs)
        set v93_r_checked to split_to_num_checked(v93_qr.rs)
        if v93_q_checked.ok is no then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
        end
        if v93_r_checked.ok is no then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
        end
        set v93_q to v93_q_checked.value
        set v93_r to v93_r_checked.value
        set v93_next_epochs to v93_prepared.epochs + v93_q
        if v93_next_epochs > MAX_EPOCHS then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
        end
        set v93_base_elapsed_ns to v93_prepared.elapsed_ns
        set v93_residual_ns to v93_r
        set v93_elapsed_sum to v93_prepared.elapsed_ns + v93_r
        if v93_elapsed_sum >= MAX_ELAPSED_NS then
            set v93_elapsed_sum to v93_elapsed_sum - MAX_ELAPSED_NS
            set v93_next_epochs to v93_next_epochs + 1
            if v93_next_epochs > MAX_EPOCHS then
                give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
            end
            set v93_base_elapsed_ns to 0
            set v93_residual_ns to v93_elapsed_sum
        end
        set v93_current to pit_copy(v93_prepared)
        set v93_total_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_NS)), v93_next_epochs), split_to_big(split_from_count(v93_base_elapsed_ns)))
        set v93_seed to big_divmod_count(v93_total_big, v93_prepared.period_ns, MAX_ELAPSED_FS)
        set v93_previous to repair_count(v93_prepared.ticks, MAX_ELAPSED_FS)
        set v93_ticks_checked to split_to_num_checked(v93_seed.qs)
        set v93_rem_checked to split_to_num_checked(v93_seed.rs)
        if v93_ticks_checked.ok is no then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
        end
        if v93_rem_checked.ok is no then
            give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
        end
        set v93_ticks to v93_ticks_checked.value
        if v93_ticks < v93_previous then
            set v93_ticks to v93_previous
        end
        set v93_jump_fires to 0
        if v93_ticks > v93_previous then
            set v93_jump_fires to v93_ticks - v93_previous
        end
        set v93_base_ticks to absolute_ticks(v93_next_epochs, 0, MAX_ELAPSED_NS, v93_prepared.period_ns, MAX_ELAPSED_FS)
        if v93_base_ticks > v93_ticks then
            set v93_base_ticks to v93_ticks
        end
        set v93_current.epochs to v93_next_epochs
        set v93_current.elapsed_ns to v93_base_elapsed_ns
        set v93_current.tick_base to v93_base_ticks
        set v93_current.ticks to v93_ticks
        set v93_current.tick_remainder_ns to v93_rem_checked.value
        if v93_current.tick_remainder_ns >= v93_prepared.period_ns then
            set v93_current.tick_remainder_ns to 0
        end
        set v93_current.accounted_ns to v93_current.elapsed_ns
        set v93_current.accounted_epochs to v93_next_epochs
        set v93_current.fires to sat_add(v93_current.fires, v93_jump_fires)
        if v93_residual_ns > 0 then
            set v93_result to pit_advance_ns_chunked(v93_current, v93_residual_ns)
            if v93_result.ok is no then
                give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: v93_result.reason}
            end
            set v93_result.fires to sat_add(v93_result.fires, v93_jump_fires)
            give back v93_result
        end
        set v93_current.advances to sat_add(v93_current.advances, 1)
        set v93_current to pit_fire_alarms(v93_current)
        give back {ok: yes, pit: v93_current, fires: v93_jump_fires, ticks: v93_current.ticks, nanoseconds: pit_now_ns(v93_current), reason: "ok"}
    end

    to clock_prepare_for_read(chk_clock)
        if is_record(chk_clock) is no then
            give back chk_clock
        end
        set cpr_work to clock_clone(chk_clock)
        set cpr_work.hpet to hpet_prepare(cpr_work.hpet)
        set cpr_work.pit to pit_prepare(cpr_work.pit)
        if is_alarm_list(cpr_work.alarms) is yes then
            set cpr_needs_id to no
            for each cpr_alarm in cpr_work.alarms
                if cpr_alarm.id is nothing then
                    set cpr_needs_id to yes
                end
            end
            if cpr_needs_id is yes then
                set cpr_work.alarms to assign_missing_alarm_ids(cpr_work.alarms)
            end
        end
        give back cpr_work
    end

    to clock_resolved_source(chk_clock)
        set crs_checked to clock_prepare_for_read(chk_clock)
        if clock_is_valid_lenient(crs_checked) is no then
            give back "none"
        end
        set chk_clock to crs_checked
        if chk_clock.source is "pit" then
            if chk_clock.pit.running is yes then
                give back "pit"
            end
            if chk_clock.hpet.running is yes then
                give back "hpet"
            end
            give back "none"
        end
        if chk_clock.hpet.running is yes then
            give back "hpet"
        end
        if chk_clock.pit.running is yes then
            give back "pit"
        end
        give back "none"
    end

    to clock_live_now_ns(v85_clock)
        set v85_prepared to clock_prepare_for_read(v85_clock)
        set v85_source to clock_resolved_source(v85_prepared)
        if v85_source is "pit" then
            give back pit_now_ns(v85_prepared.pit)
        end
        if v85_source is "hpet" then
            give back hpet_now_ns(v85_prepared.hpet)
        end
        give back 0
    end

    to clock_effective_source(v83_clock)
        give back clock_resolved_source(v83_clock)
    end

    to clock_source_now_ns(v72_clock)
        set v72_prepared to clock_prepare_for_read(v72_clock)
        if clock_is_valid(v72_prepared) is no then
            set v72_fallback to 0
            if is_record(v72_prepared) is yes then
                if v72_prepared.kind is "clock" then
                    if is_raw_time_value(v72_prepared.last_now_ns) is yes then
                        set v72_fallback to v72_prepared.last_now_ns
                        if v72_fallback > MAX_TIMELINE_NS then
                            set v72_fallback to MAX_TIMELINE_NS
                        end
                    end
                    set v72_hfallback to hpet_now_ns(v72_prepared.hpet)
                    if v72_hfallback > v72_fallback then
                        set v72_fallback to v72_hfallback
                    end
                    set v72_pfallback to pit_now_ns(v72_prepared.pit)
                    if v72_pfallback > v72_fallback then
                        set v72_fallback to v72_pfallback
                    end
                end
            end
            give back v72_fallback
        end
        set v72_peak to clock_live_now_ns(v72_prepared)
        if v72_prepared.last_now_ns > v72_peak then
            set v72_peak to v72_prepared.last_now_ns
        end
        if v72_prepared.source is "pit" then
            set v72_pit_now to pit_now_ns(v72_prepared.pit)
            if v72_pit_now > v72_peak then
                set v72_peak to v72_pit_now
            end
        else
            set v72_hpet_now to hpet_now_ns(v72_prepared.hpet)
            if v72_hpet_now > v72_peak then
                set v72_peak to v72_hpet_now
            end
        end
        give back v72_peak
    end

    to clock_peak_now_ns(v84_clock)
        give back clock_source_now_ns(v84_clock)
    end

    to clock_ticks(v55_clock)
        set v55_prepared to clock_prepare_for_read(v55_clock)
        if clock_is_valid(v55_prepared) is no then
            give back 0
        end
        set v55_source to clock_effective_source(v55_prepared)
        if v55_source is "pit" then
            give back v55_prepared.pit.ticks
        end
        if v55_source is "hpet" then
            give back v55_prepared.hpet.total_ticks
        end
        give back 0
    end

    to clock_set_source(v47_clock, v47_source)
        set v47_snapshot to clock_clone(v47_clock)
        set v47_prepared to clock_prepare_for_read(v47_clock)
        if clock_is_valid(v47_prepared) is no then
            give back {
                ok: no,
                clock: v47_snapshot,
                source: "none",
                rebased_ns: 0,
                reason: "bad_clock"
            }
        end
        if is_text(v47_source) is no then
            give back {
                ok: no,
                clock: v47_snapshot,
                source: v47_prepared.source,
                rebased_ns: 0,
                reason: "bad_source"
            }
        end
        if v47_source is not "hpet" then
            if v47_source is not "pit" then
                give back {
                    ok: no,
                    clock: v47_snapshot,
                    source: v47_prepared.source,
                    rebased_ns: 0,
                    reason: "bad_source"
                }
            end
        end
        set v47_work to clock_clone(v47_prepared)
        set v47_current to clock_source_now_ns(v47_work)
        set v47_rebased to 0
        if v47_source is "hpet" then
            if v47_work.hpet.running is yes then
                set v47_target to hpet_now_ns(v47_work.hpet)
                if v47_target < v47_current then
                    set v47_rebased to v47_current - v47_target
                    set v47_result to hpet_advance_ns_unbounded(v47_work.hpet, v47_rebased)
                    if v47_result.ok is no then
                        give back {
                            ok: no,
                            clock: v47_snapshot,
                            source: v47_prepared.source,
                            rebased_ns: 0,
                            reason: v47_result.reason
                        }
                    end
                    set v47_work.hpet to v47_result.hpet
                end
            end
        else
            if v47_work.pit.running is yes then
                set v47_target to pit_now_ns(v47_work.pit)
                if v47_target < v47_current then
                    set v47_rebased to v47_current - v47_target
                    set v47_result to pit_advance_ns_unbounded(v47_work.pit, v47_rebased)
                    if v47_result.ok is no then
                        give back {
                            ok: no,
                            clock: v47_snapshot,
                            source: v47_prepared.source,
                            rebased_ns: 0,
                            reason: v47_result.reason
                        }
                    end
                    set v47_work.pit to v47_result.pit
                end
            end
        end
        set v47_work.source to v47_source
        set v47_work.selections to sat_add(v47_work.selections, 1)
        set v47_work.last_now_ns to v47_current
        give back {
            ok: yes,
            clock: v47_work,
            source: v47_work.source,
            rebased_ns: v47_rebased,
            reason: "ok"
        }
    end

    to clock_best_source(v48_clock)
        set v48_prepared to clock_prepare_for_read(v48_clock)
        if clock_is_valid(v48_prepared) is no then
            give back "none"
        end
        if v48_prepared.hpet.running is yes then
            give back "hpet"
        end
        if v48_prepared.pit.running is yes then
            give back "pit"
        end
        give back "none"
    end

    to clock_fire_alarms(v70_clock)
        set v70_original to clock_clone(v70_clock)
        set v70_prepared to clock_prepare_for_read(v70_clock)
        if clock_is_valid(v70_prepared) is no then
            give back v70_original
        end
        set v70_work to clock_clone(v70_prepared)
        set v70_now to clock_source_now_ns(v70_work)
        set v70_out to []
        set v70_hits to 0
        set v70_last to v70_work.last_alarm
        for each v70_alarm in v70_work.alarms
            if v70_alarm.fired is yes then
                set v70_out to push(v70_out, alarm_with_state(v70_alarm, yes))
            else
                if v70_alarm.at <= v70_now then
                    set v70_hits to v70_hits + 1
                    if v70_alarm.at > v70_last then
                        set v70_last to v70_alarm.at
                    end
                    set v70_out to push(v70_out, alarm_with_state(v70_alarm, yes))
                else
                    set v70_out to push(v70_out, alarm_with_state(v70_alarm, no))
                end
            end
        end
        set v70_work.alarms to v70_out
        set v70_work.alarm_hits to sat_add(v70_work.alarm_hits, v70_hits)
        if v70_hits > 0 then
            set v70_work.last_alarm to v70_last
        end
        give back v70_work
    end

    to clock_advance_ns(v49_clock, v49_ns)
        set v49_original to clock_clone(v49_clock)
        set v49_prepared to clock_prepare_for_read(v49_clock)
        if clock_is_valid(v49_prepared) is no then
            give back {
                ok: no,
                clock: v49_original,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                source: "none",
                reason: "bad_clock"
            }
        end
        if is_safe_integer(v49_ns) is no then
            give back {
                ok: no,
                clock: v49_original,
                fires: 0,
                ticks: clock_ticks(v49_original),
                nanoseconds: clock_peak_now_ns(v49_original),
                source: v49_original.source,
                reason: "bad_ns"
            }
        end
        if v49_ns < 0 then
            give back {
                ok: no,
                clock: v49_original,
                fires: 0,
                ticks: clock_ticks(v49_original),
                nanoseconds: clock_peak_now_ns(v49_original),
                source: v49_original.source,
                reason: "bad_ns"
            }
        end
        if v49_ns > MAX_ADVANCE_NS then
            give back {
                ok: no,
                clock: v49_original,
                fires: 0,
                ticks: clock_ticks(v49_original),
                nanoseconds: clock_peak_now_ns(v49_original),
                source: v49_original.source,
                reason: "too_large"
            }
        end
        set v49_before to clock_peak_now_ns(v49_prepared)
        if v49_prepared.hpet.running is no then
            if v49_prepared.pit.running is no then
                give back {
                    ok: no,
                    clock: v49_original,
                    fires: 0,
                    ticks: clock_ticks(v49_original),
                    nanoseconds: clock_peak_now_ns(v49_original),
                    source: v49_original.source,
                    reason: "stopped"
                }
            end
        end
        set v49_target to v49_before + v49_ns
        if v49_ns > 0 then
            set v49_before_split to split_from_count(v49_before)
            set v49_ns_split to split_from_count(v49_ns)
            set v49_max_split to split_from_count(MAX_TIMELINE_NS)
            set v49_sum_split to split_add(v49_before_split, v49_ns_split)
            if split_cmp(v49_sum_split, v49_max_split) > 0 then
                give back {
                    ok: no,
                    clock: v49_original,
                    fires: 0,
                    ticks: clock_ticks(v49_original),
                    nanoseconds: clock_peak_now_ns(v49_original),
                    source: v49_original.source,
                    reason: "too_large"
                }
            end
            set v49_sum_checked to split_to_num_checked(v49_sum_split)
            if v49_sum_checked.ok is no then
                give back {
                    ok: no,
                    clock: v49_original,
                    fires: 0,
                    ticks: clock_ticks(v49_original),
                    nanoseconds: clock_peak_now_ns(v49_original),
                    source: v49_original.source,
                    reason: "too_large"
                }
            end
            set v49_target to v49_sum_checked.value
            if v49_target <= v49_before then
                give back {
                    ok: no,
                    clock: v49_original,
                    fires: 0,
                    ticks: clock_ticks(v49_original),
                    nanoseconds: clock_peak_now_ns(v49_original),
                    source: v49_original.source,
                    reason: "too_large"
                }
            end
        end
        if v49_target > MAX_TIMELINE_NS then
            give back {
                ok: no,
                clock: v49_original,
                fires: 0,
                ticks: clock_ticks(v49_original),
                nanoseconds: clock_peak_now_ns(v49_original),
                source: v49_original.source,
                reason: "too_large"
            }
        end
        set v49_work to clock_clone(v49_prepared)
        set v49_work_hpet to hpet_copy(v49_work.hpet)
        set v49_work_pit to pit_copy(v49_work.pit)
        set v49_next_hpet to v49_work_hpet
        set v49_next_pit to v49_work_pit
        set v49_effective to "none"
        if v49_work.source is "pit" then
            if v49_work.pit.running is yes then
                set v49_effective to "pit"
            else
                if v49_work.hpet.running is yes then
                    set v49_effective to "hpet"
                end
            end
        else
            if v49_work.hpet.running is yes then
                set v49_effective to "hpet"
            else
                if v49_work.pit.running is yes then
                    set v49_effective to "pit"
                end
            end
        end
        if v49_effective is "pit" then
            set v49_pit_result to pit_advance_ns(v49_work_pit, v49_ns)
            if v49_pit_result.ok is no then
                give back {
                    ok: no,
                    clock: v49_original,
                    fires: 0,
                    ticks: clock_ticks(v49_original),
                    nanoseconds: clock_peak_now_ns(v49_original),
                    source: v49_original.source,
                    reason: v49_pit_result.reason
                }
            end
            set v49_next_pit to v49_pit_result.pit
            if v49_work_hpet.running is yes then
                set v49_hpet_result to hpet_advance_ns(v49_work_hpet, v49_ns)
                if v49_hpet_result.ok is yes then
                    set v49_next_hpet to v49_hpet_result.hpet
                end
            end
        else
            set v49_hpet_result to hpet_advance_ns(v49_work_hpet, v49_ns)
            if v49_hpet_result.ok is no then
                give back {
                    ok: no,
                    clock: v49_original,
                    fires: 0,
                    ticks: clock_ticks(v49_original),
                    nanoseconds: clock_peak_now_ns(v49_original),
                    source: v49_original.source,
                    reason: v49_hpet_result.reason
                }
            end
            set v49_next_hpet to v49_hpet_result.hpet
            if v49_work_pit.running is yes then
                set v49_pit_result to pit_advance_ns(v49_work_pit, v49_ns)
                if v49_pit_result.ok is yes then
                    set v49_next_pit to v49_pit_result.pit
                end
            end
        end
        set v49_rebase_pit to no
        if v49_next_pit.running is yes then
            if v49_effective is "pit" then
                set v49_rebase_pit to yes
            end
            if v49_target > MAX_ELAPSED_NS then
                set v49_rebase_pit to yes
            end
        end
        set v49_rebase_hpet to no
        if v49_next_hpet.running is yes then
            if v49_effective is "hpet" then
                set v49_rebase_hpet to yes
            end
            if v49_target > MAX_ELAPSED_NS then
                set v49_rebase_hpet to yes
            end
        end
        if v49_rebase_pit is yes then
            set v49_gap to v49_target - pit_now_ns(v49_next_pit)
            if v49_gap > 0 then
                set v49_rebase to pit_advance_ns_unbounded(v49_next_pit, v49_gap)
                if v49_rebase.ok is yes then
                    set v49_next_pit to v49_rebase.pit
                else
                    if v49_effective is "pit" then
                        give back {
                            ok: no,
                            clock: v49_original,
                            fires: 0,
                            ticks: clock_ticks(v49_original),
                            nanoseconds: clock_peak_now_ns(v49_original),
                            source: v49_original.source,
                            reason: v49_rebase.reason
                        }
                    end
                end
            end
        end
        if v49_rebase_hpet is yes then
            set v49_gap to v49_target - hpet_now_ns(v49_next_hpet)
            if v49_gap > 0 then
                set v49_rebase to hpet_advance_ns_unbounded(v49_next_hpet, v49_gap)
                if v49_rebase.ok is yes then
                    set v49_next_hpet to v49_rebase.hpet
                else
                    if v49_effective is "hpet" then
                        give back {
                            ok: no,
                            clock: v49_original,
                            fires: 0,
                            ticks: clock_ticks(v49_original),
                            nanoseconds: clock_peak_now_ns(v49_original),
                            source: v49_original.source,
                            reason: v49_rebase.reason
                        }
                    end
                end
            end
        end
        set v49_work.hpet to v49_next_hpet
        set v49_work.pit to v49_next_pit
        set v49_work.last_now_ns to v49_target
        set v49_work.advances to sat_add(v49_work.advances, 1)
        set v49_ticks to clock_ticks(v49_work)
        set v49_fire_now to clock_source_now_ns(v49_work)
        set v49_fired to due_alarm_count(v49_work.alarms, v49_fire_now)
        set v49_work to clock_fire_alarms(v49_work)
        give back {
            ok: yes,
            clock: v49_work,
            fires: v49_fired,
            ticks: v49_ticks,
            nanoseconds: clock_source_now_ns(v49_work),
            source: v49_work.source,
            reason: "ok"
        }
    end

    to clock_tick(v50_clock)
        set v50_original to clock_clone(v50_clock)
        set v50_work to clock_prepare_for_read(v50_clock)
        if clock_is_valid(v50_work) is no then
            give back {
                ok: no,
                clock: v50_original,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                source: "none",
                reason: "bad_clock"
            }
        end
        set v50_effective to clock_effective_source(v50_work)
        if v50_effective is "hpet" then
            set v50_hpet_period to v50_work.hpet.period_fs
            set v50_remainder to v50_work.tick_remainder_fs
            if v50_remainder >= FS_PER_NS then
                set v50_remainder to 0
            end
            if v50_remainder < 0 then
                set v50_remainder to 0
            end
            set v50_total_split to split_add(split_from_count(v50_hpet_period), split_from_count(v50_remainder))
            set v50_div to split_divmod(v50_total_split, FS_PER_NS, MAX_ELAPSED_NS)
            set v50_period to v50_div.q
            set v50_new_remainder to v50_div.r
            set v50_result to clock_advance_ns(v50_work, v50_period)
            if v50_result.ok is yes then
                set v50_outclock to clock_clone(v50_result.clock)
                set v50_outclock.tick_remainder_fs to v50_new_remainder
                set v50_result.clock to v50_outclock
            end
            give back v50_result
        end
        set v50_period to v50_work.pit.period_ns
        give back clock_advance_ns(v50_work, v50_period)
    end

    to clock_now_ns(v51_clock)
        give back clock_source_now_ns(v51_clock)
    end

    to clock_now_us(v52_clock)
        give back floor(clock_source_now_ns(v52_clock) / 1000)
    end

    to clock_now_ms(v53_clock)
        give back floor(clock_source_now_ns(v53_clock) / 1000000)
    end

    to clock_now_s(v73_clock)
        give back floor(clock_source_now_ns(v73_clock) / NS_PER_SECOND)
    end

    to clock_seconds(v54_clock)
        give back floor(clock_source_now_ns(v54_clock) / NS_PER_SECOND)
    end

    to clock_set_alarm(v56_clock, v56_at)
        set v56_prepared to clock_prepare_for_read(v56_clock)
        if clock_is_valid(v56_prepared) is no then
            give back {ok: no, clock: clock_clone(v56_clock), index: -1, reason: "bad_clock"}
        end
        if is_number(v56_at) is yes then
            if v56_at is v56_at then
                if v56_at > MAX_TIMELINE_NS then
                    give back {ok: no, clock: clock_clone(v56_clock), index: -1, reason: "too_large"}
                end
                if v56_at < 0 then
                    if is_integer_value(v56_at) is yes then
                        give back {ok: no, clock: clock_clone(v56_clock), index: -1, reason: "in_past"}
                    end
                end
            end
        end
        if is_alarm_time_value(v56_at) is no then
            give back {ok: no, clock: clock_clone(v56_clock), index: -1, reason: "bad_at"}
        end
        if v56_at < clock_peak_now_ns(v56_prepared) then
            give back {ok: no, clock: clock_clone(v56_clock), index: -1, reason: "in_past"}
        end
        set v56_work to v56_prepared
        if length(v56_work.alarms) >= MAX_ALARMS then
            give back {ok: no, clock: clock_clone(v56_clock), index: -1, reason: "full"}
        end
        set v56_id to next_alarm_id_for(v56_work.next_alarm_id, v56_work.alarms)
        if is_safe_alarm_id(v56_id) is no then
            give back {ok: no, clock: clock_clone(v56_clock), index: -1, reason: "full"}
        end
        set v56_work.alarms to push(v56_work.alarms, {at: v56_at, fired: no, id: v56_id})
        set v56_work.next_alarm_id to v56_id + 1
        set v56_work.writes to sat_add(v56_work.writes, 1)
        give back {
            ok: yes,
            clock: v56_work,
            index: v56_id,
            id: v56_id,
            reason: "ok"
        }
    end

    to clock_ack_alarm(v98_clock, v98_index)
        set v98_original to clock_clone(v98_clock)
        set v98_prepared to clock_prepare_for_read(v98_clock)
        if clock_is_valid(v98_prepared) is no then
            give back {ok: no, clock: v98_original, index: -1, reason: "bad_clock"}
        end
        set v98_work to clock_clone(v98_prepared)
        set v98_slot to alarm_slot_for(v98_work.alarms, v98_index)
        if v98_slot < 0 then
            give back {ok: no, clock: v98_original, index: -1, reason: "bad_index"}
        end
        set v98_entry to v98_work.alarms[v98_slot]
        if v98_entry.fired is not yes then
            give back {ok: no, clock: v98_original, index: -1, reason: "not_fired"}
        end
        set v98_work.alarms to alarm_without(v98_work.alarms, v98_slot)
        set v98_work.writes to sat_add(v98_work.writes, 1)
        give back {ok: yes, clock: v98_work, index: v98_entry.id, id: v98_entry.id, reason: "ok"}
    end

    to clock_cancel_alarm(v99_clock, v99_index)
        set v99_original to clock_clone(v99_clock)
        set v99_prepared to clock_prepare_for_read(v99_clock)
        if clock_is_valid(v99_prepared) is no then
            give back {ok: no, clock: v99_original, index: -1, reason: "bad_clock"}
        end
        set v99_work to clock_clone(v99_prepared)
        set v99_slot to alarm_slot_for(v99_work.alarms, v99_index)
        if v99_slot < 0 then
            give back {ok: no, clock: v99_original, index: -1, reason: "bad_index"}
        end
        set v99_entry to v99_work.alarms[v99_slot]
        if v99_entry.fired is yes then
            give back {ok: no, clock: v99_original, index: -1, reason: "already_fired"}
        end
        set v99_work.alarms to alarm_without(v99_work.alarms, v99_slot)
        set v99_work.writes to sat_add(v99_work.writes, 1)
        give back {ok: yes, clock: v99_work, index: v99_entry.id, id: v99_entry.id, reason: "ok"}
    end

    to clock_pending_alarms(v57_clock)
        set v57_prepared to clock_prepare_for_read(v57_clock)
        if clock_is_valid(v57_prepared) is no then
            give back 0
        end
        set v57_count to 0
        for each v57_alarm in v57_prepared.alarms
            if v57_alarm.fired is not yes then
                set v57_count to v57_count + 1
            end
        end
        give back v57_count
    end

    to clock_read(v58_clock)
        set v58_original to clock_clone(v58_clock)
        set v58_prepared to clock_prepare_for_read(v58_clock)
        if clock_is_valid(v58_prepared) is no then
            give back {
                ok: no,
                clock: v58_original,
                source: "none",
                ticks: 0,
                nanoseconds: 0,
                reads: 0,
                reason: "bad_clock"
            }
        end
        set v58_work to clock_clone(v58_prepared)
        set v58_work.reads to sat_add(v58_work.reads, 1)
        give back {
            ok: yes,
            clock: v58_work,
            source: v58_work.source,
            ticks: clock_ticks(v58_work),
            nanoseconds: clock_source_now_ns(v58_work),
            reads: v58_work.reads,
            reason: "ok"
        }
    end

    to clock_stats(v59_clock)
        set v59_prepared to clock_prepare_for_read(v59_clock)
        if clock_is_valid(v59_prepared) is no then
            give back {ok: no, reason: "bad_clock"}
        end
        set v59_now to clock_source_now_ns(v59_prepared)
        give back {
            kind: v59_prepared.kind,
            source: v59_prepared.source,
            best_source: clock_best_source(v59_prepared),
            selections: v59_prepared.selections,
            advances: v59_prepared.advances,
            reads: v59_prepared.reads,
            ticks: clock_ticks(v59_prepared),
            nanoseconds: v59_now,
            microseconds: floor(v59_now / 1000),
            milliseconds: floor(v59_now / 1000000),
            alarms: length(v59_prepared.alarms),
            pending_alarms: clock_pending_alarms(v59_prepared),
            alarm_hits: v59_prepared.alarm_hits,
            hpet: hpet_stats(v59_prepared.hpet),
            pit: pit_stats(v59_prepared.pit)
        }
    end

    to tick_source_new(v60_hz)
        set v60_rate to pit_rate_for(v60_hz)
        if pit_divisor_for(v60_rate) <= 0 then
            set v60_rate to DEFAULT_TICK_HZ
        end
        give back {
            kind: "tick_source",
            hz: v60_rate,
            period_ns: pit_period_ns_for(v60_rate),
            elapsed_ns: 0,
            epochs: 0,
            tick_base: 0,
            ticks: 0,
            fires: 0,
            running: no,
            reads: 0,
            advances: 0,
            tick_remainder_ns: 0,
            accounted_ns: 0,
            accounted_epochs: 0
        }
    end

    to new_tick_source(v61_hz)
        give back tick_source_new(v61_hz)
    end

    to tick_source_period_ns(v62_source)
        set v62_work to tick_source_prepare(v62_source)
        if tick_source_is_valid(v62_work) is no then
            give back 0
        end
        give back v62_work.period_ns
    end

    to tick_source_start(v68_source)
        set v68_original to tick_source_clone(v68_source)
        set v68_work to tick_source_prepare(v68_source)
        if tick_source_is_valid(v68_work) is no then
            give back v68_original
        end
        set v68_work.running to yes
        give back v68_work
    end

    to tick_source_stop(v69_source)
        set v69_original to tick_source_clone(v69_source)
        set v69_work to tick_source_prepare(v69_source)
        if tick_source_is_valid(v69_work) is no then
            give back v69_original
        end
        set v69_work.running to no
        give back v69_work
    end

    to tick_source_advance(v63_source, v63_ns)
        set v63_original to tick_source_clone(v63_source)
        set v63_work to tick_source_prepare(v63_source)
        if tick_source_is_valid(v63_work) is no then
            give back {
                ok: no,
                source: v63_original,
                due: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_source"
            }
        end
        if is_safe_integer(v63_ns) is no then
            give back {
                ok: no,
                source: v63_original,
                due: 0,
                ticks: v63_original.ticks,
                nanoseconds: tick_source_now_ns(v63_original),
                reason: "bad_ns"
            }
        end
        if v63_ns < 0 then
            give back {
                ok: no,
                source: v63_original,
                due: 0,
                ticks: v63_original.ticks,
                nanoseconds: tick_source_now_ns(v63_original),
                reason: "bad_ns"
            }
        end
        if v63_ns > MAX_ADVANCE_NS then
            give back {
                ok: no,
                source: v63_original,
                due: 0,
                ticks: v63_original.ticks,
                nanoseconds: tick_source_now_ns(v63_original),
                reason: "too_large"
            }
        end
        if v63_work.running is no then
            give back {
                ok: yes,
                source: v63_work,
                due: 0,
                ticks: v63_work.ticks,
                nanoseconds: tick_source_now_ns(v63_work),
                reason: "stopped"
            }
        end
        if ns_horizon_exceeded(v63_work.elapsed_ns, v63_ns) is yes then
            give back {
                ok: no,
                source: v63_original,
                due: 0,
                ticks: v63_original.ticks,
                nanoseconds: tick_source_now_ns(v63_original),
                reason: "too_large"
            }
        end
        set v63_period to v63_work.period_ns
        set v63_base_ticks to repair_count(v63_work.ticks, MAX_ELAPSED_FS)
        set v63_remainder to 0
        set v63_accounted to no
        if is_count_value(v63_work.ticks) is yes then
            if is_count_value(v63_work.accounted_ns) is yes then
                if is_count_value(v63_work.accounted_epochs) is yes then
                    if is_count_value(v63_work.tick_remainder_ns) is yes then
                        if v63_work.accounted_ns is v63_work.elapsed_ns then
                            if v63_work.accounted_epochs is v63_work.epochs then
                                if v63_work.tick_remainder_ns >= 0 then
                                    if v63_work.tick_remainder_ns < v63_period then
                                        set v63_accounted to yes
                                        set v63_remainder to v63_work.tick_remainder_ns
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        if v63_accounted is no then
            set v63_total_big to big_add(big_mul_small(split_to_big(split_from_count(MAX_ELAPSED_NS)), v63_work.epochs), split_to_big(split_from_count(v63_work.elapsed_ns)))
            set v63_seed_div to big_divmod_count(v63_total_big, v63_period, MAX_ELAPSED_FS)
            if split_cmp(v63_seed_div.qs, split_from_count(v63_base_ticks)) >= 0 then
                set v63_q_checked to split_to_num_checked(v63_seed_div.qs)
                if v63_q_checked.ok is no then
                    give back {
                        ok: no,
                        source: v63_original,
                        due: 0,
                        ticks: v63_original.ticks,
                        nanoseconds: tick_source_now_ns(v63_original),
                        reason: "too_large"
                    }
                end
                set v63_r_checked to split_to_num_checked(v63_seed_div.rs)
                if v63_r_checked.ok is no then
                    give back {
                        ok: no,
                        source: v63_original,
                        due: 0,
                        ticks: v63_original.ticks,
                        nanoseconds: tick_source_now_ns(v63_original),
                        reason: "too_large"
                    }
                end
                set v63_base_ticks to v63_q_checked.value
                set v63_remainder to v63_r_checked.value
            end
        end
        set v63_add_div to split_divmod(split_from_count(v63_remainder + v63_ns), v63_period, MAX_ELAPSED_FS)
        if v63_add_div.q > MAX_ELAPSED_FS - v63_base_ticks then
            give back {
                ok: no,
                source: v63_original,
                due: 0,
                ticks: v63_original.ticks,
                nanoseconds: tick_source_now_ns(v63_original),
                reason: "too_large"
            }
        end
        set v63_due to v63_add_div.q
        set v63_ticks to v63_base_ticks + v63_due
        set v63_remainder to v63_add_div.r
        set v63_epochs to v63_work.epochs
        set v63_next to v63_work.elapsed_ns + v63_ns
        if v63_ns > 0 then
            if v63_next > MAX_ELAPSED_NS then
                if v63_epochs >= MAX_EPOCHS then
                    give back {
                        ok: no,
                        source: v63_original,
                        due: 0,
                        ticks: v63_original.ticks,
                        nanoseconds: tick_source_now_ns(v63_original),
                        reason: "too_large"
                    }
                end
                set v63_next to v63_next - MAX_ELAPSED_NS
                set v63_epochs to v63_epochs + 1
            end
            if v63_epochs is v63_work.epochs then
                if v63_next is v63_work.elapsed_ns then
                    give back {
                        ok: no,
                        source: v63_original,
                        due: 0,
                        ticks: v63_original.ticks,
                        nanoseconds: tick_source_now_ns(v63_original),
                        reason: "too_large"
                    }
                end
            end
        end
        set v63_base_ticks to absolute_ticks(v63_epochs, 0, MAX_ELAPSED_NS, v63_period, MAX_ELAPSED_FS)
        if v63_base_ticks > v63_ticks then
            set v63_base_ticks to v63_ticks
        end
        set v63_work.epochs to v63_epochs
        set v63_work.elapsed_ns to v63_next
        set v63_work.tick_base to v63_base_ticks
        set v63_work.ticks to v63_ticks
        set v63_work.tick_remainder_ns to v63_remainder
        set v63_work.accounted_ns to v63_next
        set v63_work.accounted_epochs to v63_epochs
        set v63_work.fires to sat_add(v63_work.fires, v63_due)
        set v63_work.advances to sat_add(v63_work.advances, 1)
        give back {
            ok: yes,
            source: v63_work,
            due: v63_due,
            ticks: v63_work.ticks,
            nanoseconds: tick_source_now_ns(v63_work),
            reason: "ok"
        }
    end

    to tick_source_tick(v64_source)
        set v64_original to tick_source_clone(v64_source)
        set v64_work to tick_source_prepare(v64_source)
        if tick_source_is_valid(v64_work) is no then
            give back {
                ok: no,
                source: v64_original,
                due: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_source"
            }
        end
        give back tick_source_advance(v64_work, v64_work.period_ns)
    end

    to tick_source_now_us(v76_source)
        give back floor(tick_source_now_ns(v76_source) / 1000)
    end

    to tick_source_now_ms(v77_source)
        give back floor(tick_source_now_ns(v77_source) / 1000000)
    end

    to tick_source_now_s(v78_source)
        give back floor(tick_source_now_ns(v78_source) / NS_PER_SECOND)
    end

    to tick_source_ticks(v66_source)
        set v66_work to tick_source_prepare(v66_source)
        if tick_source_is_valid(v66_work) is no then
            give back 0
        end
        give back v66_work.ticks
    end

    to tick_source_read(v67_source)
        set v67_original to tick_source_clone(v67_source)
        set v67_work to tick_source_prepare(v67_source)
        if tick_source_is_valid(v67_work) is no then
            give back {
                ok: no,
                source: v67_original,
                ticks: 0,
                nanoseconds: 0,
                reads: 0,
                reason: "bad_source"
            }
        end
        set v67_work.reads to sat_add(v67_work.reads, 1)
        give back {
            ok: yes,
            source: v67_work,
            ticks: v67_work.ticks,
            nanoseconds: tick_source_now_ns(v67_work),
            reads: v67_work.reads,
            reason: "ok"
        }
    end

    to tick_source_stats(v71_source)
        set v71_work to tick_source_prepare(v71_source)
        if tick_source_is_valid(v71_work) is no then
            give back {ok: no, reason: "bad_source"}
        end
        give back {
            kind: v71_work.kind,
            hz: v71_work.hz,
            period_ns: v71_work.period_ns,
            elapsed_ns: tick_source_now_ns(v71_work),
            ticks: v71_work.ticks,
            fires: v71_work.fires,
            running: v71_work.running,
            reads: v71_work.reads,
            advances: v71_work.advances
        }
    end

    to tick_source_reset(v79_source)
        set v79_original to tick_source_clone(v79_source)
        set v79_work to tick_source_prepare(v79_source)
        if tick_source_is_valid(v79_work) is no then
            give back v79_original
        end
        set v79_work.elapsed_ns to 0
        set v79_work.epochs to 0
        set v79_work.tick_base to 0
        set v79_work.ticks to 0
        set v79_work.fires to 0
        set v79_work.reads to 0
        set v79_work.advances to 0
        set v79_work.tick_remainder_ns to 0
        set v79_work.accounted_ns to 0
        set v79_work.accounted_epochs to 0
        give back v79_work
    end

    to clock_reset(v80_clock)
        set v80_original to clock_clone(v80_clock)
        set v80_prepared to clock_prepare_for_read(v80_clock)
        if clock_is_valid(v80_prepared) is no then
            give back v80_original
        end
        set v80_work to clock_clone(v80_prepared)
        set v80_work.hpet to hpet_reset(v80_work.hpet)
        set v80_work.pit to pit_reset(v80_work.pit)
        set v80_work.last_now_ns to 0
        set v80_work.tick_remainder_fs to 0
        set v80_work.selections to 0
        set v80_work.advances to 0
        set v80_work.reads to 0
        set v80_work.writes to 0
        set v80_work.alarms to []
        set v80_work.alarm_hits to 0
        set v80_work.last_alarm to -1
        set v80_work.next_alarm_id to 0
        give back v80_work
    end

    export is_integer_value, is_safe_integer, is_safe_alarm_id, is_next_alarm_id_value, is_flag_value, is_count_value, is_safe_count_value, safe_count, clamp_epochs, sat_add, split_from_count, split_add, split_sub, split_cmp, split_to_big, big_add, big_cmp, big_mul_limb, big_mul_small, big_sub, split_to_num_checked, split_to_num, big_shift_digit, big_to_split, big_to_num, big_to_num_checked, big_divmod_count, split_divmod, sat_mul_add, count_divmod, exact_add_capped, exact_sub_capped, exact_diff, timeline_ns_from_epochs, hpet_elapsed_ns, absolute_ticks, ns_horizon_exceeded, fs_horizon_exceeded, is_alarm_time_value, repair_remainder_value, repair_next_alarm_id_value, is_alarm_index_value, is_alarm_entry, is_alarm_list, alarm_with_state, pending_alarm_list, copy_alarm_list, due_alarm_count, safe_positive, clamp_positive, clamp_bounded, pit_rate_for, pit_divisor_for, pit_period_ns_for, repair_count, clone_alarm_values, clone_alarm_values_checked, alarm_id_used, allocate_alarm_id, normalize_alarm_ids, repair_alarm_list, next_alarm_id_for, alarm_slot_for, alarm_without, hpet_clone, pit_clone, tick_source_clone, clock_clone, hpet_prepare, pit_prepare, tick_source_prepare, hpet_is_valid, pit_is_valid, tick_source_is_valid, clock_core_valid, clock_is_valid, clock_is_valid_lenient, hpet_now_ns, pit_now_ns, tick_source_now_ns, hpet_new_with, hpet_new, new_hpet, hpet_period_ns, hpet_period_fs, hpet_base_hz, hpet_sync, hpet_start, hpet_stop, hpet_fire_alarms, hpet_advance_fs_checked, hpet_advance_fs_value, hpet_advance_fs, hpet_advance_fs_raw, hpet_advance_ns_impl, hpet_advance_ns, hpet_tick_once, hpet_now_us, hpet_now_ms, hpet_seconds, hpet_now_s, hpet_counter, hpet_read, hpet_set_alarm, hpet_ack_alarm, hpet_cancel_alarm, hpet_pending_alarms, hpet_reset, hpet_stats, pit_new, new_pit, pit_start, pit_stop, pit_fire_alarms, pit_advance_ns, pit_tick, pit_now_us, pit_now_ms, pit_seconds, pit_now_s, pit_ticks, pit_set_alarm, pit_ack_alarm, pit_cancel_alarm, pit_pending_alarms, pit_read, pit_reset, pit_stats, clock_new, clock_new_with, hpet_copy, pit_copy, hpet_advance_ns_chunked, pit_advance_ns_chunked, hpet_advance_ns_unbounded, pit_advance_ns_unbounded, clock_prepare_for_read, clock_resolved_source, clock_live_now_ns, clock_effective_source, clock_source_now_ns, clock_peak_now_ns, clock_ticks, clock_set_source, clock_best_source, clock_fire_alarms, clock_advance_ns, clock_tick, clock_now_ns, clock_now_us, clock_now_ms, clock_now_s, clock_seconds, clock_set_alarm, clock_ack_alarm, clock_cancel_alarm, clock_pending_alarms, clock_read, clock_stats, tick_source_new, new_tick_source, tick_source_period_ns, tick_source_start, tick_source_stop, tick_source_advance, tick_source_tick, tick_source_now_us, tick_source_now_ms, tick_source_now_s, tick_source_ticks, tick_source_read, tick_source_stats, tick_source_reset, clock_reset
end
