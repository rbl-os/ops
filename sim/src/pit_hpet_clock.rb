module SimPitHpetClock
    constant PIT_BASE_HZ to 1193182
    constant PIT_MAX_DIVISOR to 65535
    constant DEFAULT_TICK_HZ to 100
    constant NS_PER_SECOND to 1000000000
    constant FS_PER_NS to 1000000
    constant FS_PER_SECOND to 1000000000000000
    constant HPET_BASE to 4272947200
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

    to hpet_is_valid(chk_hpet)
        if is_record(chk_hpet) is no then
            give back no
        end
        if chk_hpet.kind is not "hpet" then
            give back no
        end
        if is_integer_value(chk_hpet.base) is no then
            give back no
        end
        if is_integer_value(chk_hpet.period_fs) is no then
            give back no
        end
        if is_integer_value(chk_hpet.tick_capacity) is no then
            give back no
        end
        if is_integer_value(chk_hpet.counter) is no then
            give back no
        end
        if is_integer_value(chk_hpet.total_ticks) is no then
            give back no
        end
        if is_integer_value(chk_hpet.elapsed_fs) is no then
            give back no
        end
        if is_integer_value(chk_hpet.epochs) is no then
            give back no
        end
        if is_integer_value(chk_hpet.tick_base) is no then
            give back no
        end
        if is_flag_value(chk_hpet.running) is no then
            give back no
        end
        if is_integer_value(chk_hpet.wraps) is no then
            give back no
        end
        if is_integer_value(chk_hpet.reads) is no then
            give back no
        end
        if is_integer_value(chk_hpet.writes) is no then
            give back no
        end
        if is_integer_value(chk_hpet.advances) is no then
            give back no
        end
        if is_list(chk_hpet.alarms) is no then
            give back no
        end
        if is_integer_value(chk_hpet.alarm_hits) is no then
            give back no
        end
        if is_integer_value(chk_hpet.last_alarm) is no then
            give back no
        end
        if is_integer_value(chk_hpet.timers) is no then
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
        if is_integer_value(chk_pit.base_hz) is no then
            give back no
        end
        if is_integer_value(chk_pit.hz) is no then
            give back no
        end
        if is_integer_value(chk_pit.divisor) is no then
            give back no
        end
        if is_integer_value(chk_pit.period_ns) is no then
            give back no
        end
        if is_integer_value(chk_pit.elapsed_ns) is no then
            give back no
        end
        if is_integer_value(chk_pit.epochs) is no then
            give back no
        end
        if is_integer_value(chk_pit.tick_base) is no then
            give back no
        end
        if is_integer_value(chk_pit.ticks) is no then
            give back no
        end
        if is_integer_value(chk_pit.fires) is no then
            give back no
        end
        if is_flag_value(chk_pit.running) is no then
            give back no
        end
        if is_integer_value(chk_pit.reads) is no then
            give back no
        end
        if is_integer_value(chk_pit.writes) is no then
            give back no
        end
        if is_integer_value(chk_pit.advances) is no then
            give back no
        end
        if is_list(chk_pit.alarms) is no then
            give back no
        end
        if is_integer_value(chk_pit.alarm_hits) is no then
            give back no
        end
        if is_integer_value(chk_pit.last_alarm) is no then
            give back no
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
        if is_integer_value(chk_source.hz) is no then
            give back no
        end
        if is_integer_value(chk_source.period_ns) is no then
            give back no
        end
        if is_integer_value(chk_source.elapsed_ns) is no then
            give back no
        end
        if is_integer_value(chk_source.epochs) is no then
            give back no
        end
        if is_integer_value(chk_source.tick_base) is no then
            give back no
        end
        if is_integer_value(chk_source.ticks) is no then
            give back no
        end
        if is_integer_value(chk_source.fires) is no then
            give back no
        end
        if is_flag_value(chk_source.running) is no then
            give back no
        end
        if is_integer_value(chk_source.reads) is no then
            give back no
        end
        if is_integer_value(chk_source.advances) is no then
            give back no
        end
        give back yes
    end

    to clock_is_valid(chk_clock)
        if is_record(chk_clock) is no then
            give back no
        end
        if chk_clock.kind is not "clock" then
            give back no
        end
        if is_text(chk_clock.source) is no then
            give back no
        end
        if hpet_is_valid(chk_clock.hpet) is no then
            give back no
        end
        if pit_is_valid(chk_clock.pit) is no then
            give back no
        end
        if is_integer_value(chk_clock.last_now_ns) is no then
            give back no
        end
        if is_integer_value(chk_clock.tick_remainder_fs) is no then
            give back no
        end
        if is_integer_value(chk_clock.selections) is no then
            give back no
        end
        if is_integer_value(chk_clock.advances) is no then
            give back no
        end
        if is_integer_value(chk_clock.reads) is no then
            give back no
        end
        if is_integer_value(chk_clock.writes) is no then
            give back no
        end
        if is_list(chk_clock.alarms) is no then
            give back no
        end
        if is_integer_value(chk_clock.alarm_hits) is no then
            give back no
        end
        if is_integer_value(chk_clock.last_alarm) is no then
            give back no
        end
        give back yes
    end

    to hpet_now_ns(v15_hpet)
        if hpet_is_valid(v15_hpet) is no then
            give back 0
        end
        set v15_epochs to v15_hpet.epochs
        if is_count_value(v15_epochs) is no then
            set v15_epochs to 0
        end
        give back (v15_epochs * MAX_ELAPSED_NS) + floor(v15_hpet.elapsed_fs / FS_PER_NS)
    end

    to pit_now_ns(v34_pit)
        if pit_is_valid(v34_pit) is no then
            give back 0
        end
        set v34_epochs to v34_pit.epochs
        if is_count_value(v34_epochs) is no then
            set v34_epochs to 0
        end
        give back (v34_epochs * MAX_ELAPSED_NS) + v34_pit.elapsed_ns
    end

    to tick_source_now_ns(v65_source)
        if tick_source_is_valid(v65_source) is no then
            give back 0
        end
        set v65_epochs to v65_source.epochs
        if is_count_value(v65_epochs) is no then
            set v65_epochs to 0
        end
        give back (v65_epochs * MAX_ELAPSED_NS) + v65_source.elapsed_ns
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
            timers: HPET_TIMER_COUNT
        }
    end

    to hpet_new()
        give back hpet_new_with(DEFAULT_HPET_PERIOD_FS, HPET_COUNTER_SPAN)
    end

    to new_hpet()
        give back hpet_new()
    end

    to hpet_period_ns(v6_hpet)
        if hpet_is_valid(v6_hpet) is no then
            give back 0
        end
        set v6_period to clamp_bounded(v6_hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        set v6_ns to floor(v6_period / FS_PER_NS)
        if v6_ns < 1 then
            set v6_ns to 1
        end
        give back v6_ns
    end

    to hpet_period_fs(v7_hpet)
        if hpet_is_valid(v7_hpet) is no then
            give back DEFAULT_HPET_PERIOD_FS
        end
        give back clamp_bounded(v7_hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
    end

    to hpet_base_hz(v8_hpet)
        if hpet_is_valid(v8_hpet) is no then
            give back 0
        end
        set v8_period to clamp_bounded(v8_hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        give back floor(FS_PER_SECOND / v8_period)
    end

    to hpet_sync(v9_hpet)
        if hpet_is_valid(v9_hpet) is no then
            give back v9_hpet
        end
        set v9_period to clamp_bounded(v9_hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        set v9_capacity to clamp_bounded(v9_hpet.tick_capacity, HPET_COUNTER_SPAN, MAX_TICK_CAPACITY)
        set v9_base to v9_hpet.tick_base
        if is_count_value(v9_base) is no then
            set v9_base to 0
        end
        set v9_epochs to v9_hpet.epochs
        if is_count_value(v9_epochs) is no then
            set v9_epochs to 0
        end
        set v9_hpet.period_fs to v9_period
        set v9_hpet.tick_capacity to v9_capacity
        set v9_hpet.tick_base to v9_base
        set v9_hpet.epochs to v9_epochs
        set v9_previous to v9_hpet.total_ticks
        if is_integer_value(v9_previous) is no then
            set v9_previous to 0
        end
        if v9_previous < 0 then
            set v9_previous to 0
        end
        set v9_ticks to v9_base + floor(v9_hpet.elapsed_fs / v9_period)
        if v9_ticks < v9_previous then
            set v9_ticks to v9_previous
        end
        set v9_hpet.total_ticks to v9_ticks
        set v9_hpet.counter to v9_ticks mod v9_capacity
        set v9_hpet.wraps to floor(v9_ticks / v9_capacity)
        give back v9_hpet
    end

    to hpet_start(v10_hpet)
        if hpet_is_valid(v10_hpet) is no then
            give back v10_hpet
        end
        set v10_hpet.running to yes
        set v10_hpet.writes to v10_hpet.writes + 1
        give back v10_hpet
    end

    to hpet_stop(v11_hpet)
        if hpet_is_valid(v11_hpet) is no then
            give back v11_hpet
        end
        set v11_hpet.running to no
        set v11_hpet.writes to v11_hpet.writes + 1
        give back v11_hpet
    end

    to hpet_fire_alarms(v21_hpet)
        if hpet_is_valid(v21_hpet) is no then
            give back v21_hpet
        end
        set v21_now to hpet_now_ns(v21_hpet)
        set v21_out to []
        set v21_hits to 0
        set v21_last to v21_hpet.last_alarm
        for each v21_alarm in v21_hpet.alarms
            if v21_alarm.fired is not yes then
                if v21_alarm.at <= v21_now then
                    set v21_hits to v21_hits + 1
                    if v21_alarm.at > v21_last then
                        set v21_last to v21_alarm.at
                    end
                else
                    set v21_out to push(v21_out, {at: v21_alarm.at, fired: no})
                end
            end
        end
        set v21_hpet.alarms to v21_out
        set v21_hpet.alarm_hits to v21_hpet.alarm_hits + v21_hits
        if v21_hits > 0 then
            set v21_hpet.last_alarm to v21_last
        end
        give back v21_hpet
    end

    to hpet_advance_fs(v12_hpet, v12_fs)
        if hpet_is_valid(v12_hpet) is no then
            give back {
                ok: no,
                hpet: v12_hpet,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_hpet"
            }
        end
        if is_integer_value(v12_fs) is no then
            give back {
                ok: no,
                hpet: v12_hpet,
                fires: 0,
                ticks: v12_hpet.total_ticks,
                nanoseconds: hpet_now_ns(v12_hpet),
                reason: "bad_fs"
            }
        end
        if v12_fs < 0 then
            give back {
                ok: no,
                hpet: v12_hpet,
                fires: 0,
                ticks: v12_hpet.total_ticks,
                nanoseconds: hpet_now_ns(v12_hpet),
                reason: "bad_fs"
            }
        end
        if v12_fs > MAX_ADVANCE_FS then
            give back {
                ok: no,
                hpet: v12_hpet,
                fires: 0,
                ticks: v12_hpet.total_ticks,
                nanoseconds: hpet_now_ns(v12_hpet),
                reason: "too_large"
            }
        end
        if v12_hpet.running is no then
            give back {
                ok: yes,
                hpet: v12_hpet,
                fires: 0,
                ticks: v12_hpet.total_ticks,
                nanoseconds: hpet_now_ns(v12_hpet),
                reason: "stopped"
            }
        end
        set v12_period to clamp_bounded(v12_hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        set v12_epochs to v12_hpet.epochs
        if is_count_value(v12_epochs) is no then
            set v12_epochs to 0
        end
        set v12_base to v12_hpet.tick_base
        if is_count_value(v12_base) is no then
            set v12_base to 0
        end
        set v12_next to v12_hpet.elapsed_fs + v12_fs
        if v12_fs > 0 then
            set v12_room to MAX_ELAPSED_FS - v12_hpet.elapsed_fs
            if v12_fs >= v12_room then
                set v12_next to v12_fs - v12_room
                set v12_next to floor((v12_next + 500) / 1000) * 1000
                set v12_epochs to v12_epochs + 1
                set v12_base to v12_base + floor(MAX_ELAPSED_FS / v12_period)
            end
        end
        set v12_hpet.epochs to v12_epochs
        set v12_hpet.tick_base to v12_base
        set v12_hpet.elapsed_fs to v12_next
        set v12_hpet to hpet_sync(v12_hpet)
        set v12_hpet.advances to v12_hpet.advances + 1
        set v12_before to v12_hpet.alarm_hits
        set v12_hpet to hpet_fire_alarms(v12_hpet)
        set v12_fired to v12_hpet.alarm_hits - v12_before
        give back {
            ok: yes,
            hpet: v12_hpet,
            fires: v12_fired,
            ticks: v12_hpet.total_ticks,
            nanoseconds: hpet_now_ns(v12_hpet),
            reason: "ok"
        }
    end

    to hpet_advance_ns(v13_hpet, v13_ns)
        if hpet_is_valid(v13_hpet) is no then
            give back {
                ok: no,
                hpet: v13_hpet,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_hpet"
            }
        end
        if is_integer_value(v13_ns) is no then
            give back {
                ok: no,
                hpet: v13_hpet,
                fires: 0,
                ticks: v13_hpet.total_ticks,
                nanoseconds: hpet_now_ns(v13_hpet),
                reason: "bad_ns"
            }
        end
        if v13_ns < 0 then
            give back {
                ok: no,
                hpet: v13_hpet,
                fires: 0,
                ticks: v13_hpet.total_ticks,
                nanoseconds: hpet_now_ns(v13_hpet),
                reason: "bad_ns"
            }
        end
        if v13_ns > MAX_ADVANCE_NS then
            give back {
                ok: no,
                hpet: v13_hpet,
                fires: 0,
                ticks: v13_hpet.total_ticks,
                nanoseconds: hpet_now_ns(v13_hpet),
                reason: "too_large"
            }
        end
        give back hpet_advance_fs(v13_hpet, v13_ns * FS_PER_NS)
    end

    to hpet_tick_once(v14_hpet)
        if hpet_is_valid(v14_hpet) is no then
            give back {ok: no, hpet: v14_hpet, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_hpet"}
        end
        set v14_period to clamp_bounded(v14_hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        give back hpet_advance_fs(v14_hpet, v14_period)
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
        if hpet_is_valid(v20_hpet) is no then
            give back {
                ok: no,
                hpet: v20_hpet,
                counter: 0,
                ticks: 0,
                nanoseconds: 0,
                wraps: 0,
                period_fs: DEFAULT_HPET_PERIOD_FS,
                reason: "bad_hpet"
            }
        end
        set v20_hpet.reads to v20_hpet.reads + 1
        give back {
            ok: yes,
            hpet: v20_hpet,
            counter: v20_hpet.counter,
            ticks: v20_hpet.total_ticks,
            nanoseconds: hpet_now_ns(v20_hpet),
            wraps: v20_hpet.wraps,
            period_fs: v20_hpet.period_fs,
            reason: "ok"
        }
    end

    to hpet_set_alarm(v22_hpet, v22_at)
        if hpet_is_valid(v22_hpet) is no then
            give back {ok: no, hpet: v22_hpet, index: -1, reason: "bad_hpet"}
        end
        if is_integer_value(v22_at) is no then
            give back {ok: no, hpet: v22_hpet, index: -1, reason: "bad_at"}
        end
        if v22_at > MAX_ELAPSED_NS then
            give back {ok: no, hpet: v22_hpet, index: -1, reason: "too_large"}
        end
        set v22_now to hpet_now_ns(v22_hpet)
        if v22_at < v22_now then
            give back {ok: no, hpet: v22_hpet, index: -1, reason: "in_past"}
        end
        set v22_kept to []
        for each v22_alarm in v22_hpet.alarms
            if v22_alarm.fired is not yes then
                set v22_kept to push(v22_kept, v22_alarm)
            end
        end
        if length(v22_kept) >= MAX_ALARMS then
            give back {ok: no, hpet: v22_hpet, index: -1, reason: "full"}
        end
        set v22_hpet.alarms to push(v22_hpet.alarms, {at: v22_at, fired: no})
        set v22_hpet.writes to v22_hpet.writes + 1
        give back {
            ok: yes,
            hpet: v22_hpet,
            index: length(v22_hpet.alarms) - 1,
            reason: "ok"
        }
    end

    to hpet_pending_alarms(v23_hpet)
        if hpet_is_valid(v23_hpet) is no then
            give back 0
        end
        set v23_count to 0
        for each v23_alarm in v23_hpet.alarms
            if v23_alarm.fired is not yes then
                set v23_count to v23_count + 1
            end
        end
        give back v23_count
    end

    to hpet_reset(v24_hpet)
        if hpet_is_valid(v24_hpet) is no then
            give back v24_hpet
        end
        set v24_hpet.counter to 0
        set v24_hpet.total_ticks to 0
        set v24_hpet.elapsed_fs to 0
        set v24_hpet.epochs to 0
        set v24_hpet.tick_base to 0
        set v24_hpet.wraps to 0
        set v24_hpet.alarms to []
        set v24_hpet.alarm_hits to 0
        set v24_hpet.last_alarm to -1
        set v24_hpet.reads to 0
        set v24_hpet.advances to 0
        set v24_hpet.writes to v24_hpet.writes + 1
        give back v24_hpet
    end

    to hpet_stats(v25_hpet)
        if hpet_is_valid(v25_hpet) is no then
            give back {ok: no, reason: "bad_hpet"}
        end
        set v25_period to clamp_bounded(v25_hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
        set v25_capacity to clamp_bounded(v25_hpet.tick_capacity, HPET_COUNTER_SPAN, MAX_TICK_CAPACITY)
        set v25_period_ns to floor(v25_period / FS_PER_NS)
        if v25_period_ns < 1 then
            set v25_period_ns to 1
        end
        give back {
            kind: v25_hpet.kind,
            base: v25_hpet.base,
            period_fs: v25_period,
            period_ns: v25_period_ns,
            tick_capacity: v25_capacity,
            counter: v25_hpet.counter,
            total_ticks: v25_hpet.total_ticks,
            nanoseconds: hpet_now_ns(v25_hpet),
            running: v25_hpet.running,
            wraps: v25_hpet.wraps,
            reads: v25_hpet.reads,
            advances: v25_hpet.advances,
            alarms: length(v25_hpet.alarms),
            pending_alarms: hpet_pending_alarms(v25_hpet),
            alarm_hits: v25_hpet.alarm_hits
        }
    end

    to pit_divisor_for(v26_hz)
        set v26_rate to clamp_positive(v26_hz, DEFAULT_TICK_HZ)
        set v26_divisor to floor((PIT_BASE_HZ + floor(v26_rate / 2)) / v26_rate)
        if v26_divisor < 1 then
            set v26_divisor to 1
        end
        if v26_divisor > PIT_MAX_DIVISOR then
            set v26_divisor to PIT_MAX_DIVISOR
        end
        give back v26_divisor
    end

    to pit_period_ns_for(v27_hz)
        set v27_rate to clamp_positive(v27_hz, DEFAULT_TICK_HZ)
        set v27_period to floor(NS_PER_SECOND / v27_rate)
        if v27_period < 1 then
            set v27_period to 1
        end
        give back v27_period
    end

    to pit_new(v28_hz)
        set v28_rate to clamp_positive(v28_hz, DEFAULT_TICK_HZ)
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
            last_alarm: -1
        }
    end

    to new_pit(v29_hz)
        give back pit_new(v29_hz)
    end

    to pit_start(v30_pit)
        if pit_is_valid(v30_pit) is no then
            give back v30_pit
        end
        set v30_pit.running to yes
        set v30_pit.writes to v30_pit.writes + 1
        give back v30_pit
    end

    to pit_stop(v31_pit)
        if pit_is_valid(v31_pit) is no then
            give back v31_pit
        end
        set v31_pit.running to no
        set v31_pit.writes to v31_pit.writes + 1
        give back v31_pit
    end

    to pit_fire_alarms(v39_pit)
        if pit_is_valid(v39_pit) is no then
            give back v39_pit
        end
        set v39_now to pit_now_ns(v39_pit)
        set v39_out to []
        set v39_hits to 0
        set v39_last to v39_pit.last_alarm
        for each v39_alarm in v39_pit.alarms
            if v39_alarm.fired is not yes then
                if v39_alarm.at <= v39_now then
                    set v39_hits to v39_hits + 1
                    if v39_alarm.at > v39_last then
                        set v39_last to v39_alarm.at
                    end
                else
                    set v39_out to push(v39_out, {at: v39_alarm.at, fired: no})
                end
            end
        end
        set v39_pit.alarms to v39_out
        set v39_pit.alarm_hits to v39_pit.alarm_hits + v39_hits
        if v39_hits > 0 then
            set v39_pit.last_alarm to v39_last
        end
        give back v39_pit
    end

    to pit_advance_ns(v32_pit, v32_ns)
        if pit_is_valid(v32_pit) is no then
            give back {
                ok: no,
                pit: v32_pit,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_pit"
            }
        end
        if is_integer_value(v32_ns) is no then
            give back {
                ok: no,
                pit: v32_pit,
                fires: 0,
                ticks: v32_pit.ticks,
                nanoseconds: pit_now_ns(v32_pit),
                reason: "bad_ns"
            }
        end
        if v32_ns < 0 then
            give back {
                ok: no,
                pit: v32_pit,
                fires: 0,
                ticks: v32_pit.ticks,
                nanoseconds: pit_now_ns(v32_pit),
                reason: "bad_ns"
            }
        end
        if v32_ns > MAX_ADVANCE_NS then
            give back {
                ok: no,
                pit: v32_pit,
                fires: 0,
                ticks: v32_pit.ticks,
                nanoseconds: pit_now_ns(v32_pit),
                reason: "too_large"
            }
        end
        if v32_pit.running is no then
            give back {
                ok: yes,
                pit: v32_pit,
                fires: 0,
                ticks: v32_pit.ticks,
                nanoseconds: pit_now_ns(v32_pit),
                reason: "stopped"
            }
        end
        set v32_period to safe_positive(v32_pit.period_ns, pit_period_ns_for(v32_pit.hz))
        set v32_pit.period_ns to v32_period
        set v32_previous to v32_pit.ticks
        if is_integer_value(v32_previous) is no then
            set v32_previous to 0
        end
        if v32_previous < 0 then
            set v32_previous to 0
        end
        set v32_epochs to v32_pit.epochs
        if is_count_value(v32_epochs) is no then
            set v32_epochs to 0
        end
        set v32_base to v32_pit.tick_base
        if is_count_value(v32_base) is no then
            set v32_base to 0
        end
        set v32_next to v32_pit.elapsed_ns + v32_ns
        if v32_ns > 0 then
            if v32_next >= MAX_ELAPSED_NS then
                set v32_next to v32_next - MAX_ELAPSED_NS
                set v32_epochs to v32_epochs + 1
                set v32_base to v32_base + floor(MAX_ELAPSED_NS / v32_period)
            end
        end
        set v32_pit.epochs to v32_epochs
        set v32_pit.tick_base to v32_base
        set v32_pit.elapsed_ns to v32_next
        set v32_due to v32_base + floor(v32_pit.elapsed_ns / v32_period)
        if v32_due < v32_previous then
            set v32_due to v32_previous
        end
        set v32_fires to v32_due - v32_previous
        if v32_fires < 0 then
            set v32_fires to 0
        end
        set v32_pit.ticks to v32_due
        set v32_pit.fires to v32_pit.fires + v32_fires
        set v32_pit.advances to v32_pit.advances + 1
        set v32_pit to pit_fire_alarms(v32_pit)
        give back {
            ok: yes,
            pit: v32_pit,
            fires: v32_fires,
            ticks: v32_pit.ticks,
            nanoseconds: pit_now_ns(v32_pit),
            reason: "ok"
        }
    end

    to pit_tick(v33_pit)
        if pit_is_valid(v33_pit) is no then
            give back {ok: no, pit: v33_pit, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_pit"}
        end
        set v33_period to safe_positive(v33_pit.period_ns, pit_period_ns_for(v33_pit.hz))
        give back pit_advance_ns(v33_pit, v33_period)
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
        if pit_is_valid(v40_pit) is no then
            give back {ok: no, pit: v40_pit, index: -1, reason: "bad_pit"}
        end
        if is_integer_value(v40_at) is no then
            give back {ok: no, pit: v40_pit, index: -1, reason: "bad_at"}
        end
        if v40_at > MAX_ELAPSED_NS then
            give back {ok: no, pit: v40_pit, index: -1, reason: "too_large"}
        end
        if v40_at < pit_now_ns(v40_pit) then
            give back {ok: no, pit: v40_pit, index: -1, reason: "in_past"}
        end
        set v40_kept to []
        for each v40_alarm in v40_pit.alarms
            if v40_alarm.fired is not yes then
                set v40_kept to push(v40_kept, v40_alarm)
            end
        end
        if length(v40_kept) >= MAX_ALARMS then
            give back {ok: no, pit: v40_pit, index: -1, reason: "full"}
        end
        set v40_pit.alarms to push(v40_pit.alarms, {at: v40_at, fired: no})
        set v40_pit.writes to v40_pit.writes + 1
        give back {
            ok: yes,
            pit: v40_pit,
            index: length(v40_pit.alarms) - 1,
            reason: "ok"
        }
    end

    to pit_pending_alarms(v41_pit)
        if pit_is_valid(v41_pit) is no then
            give back 0
        end
        set v41_count to 0
        for each v41_alarm in v41_pit.alarms
            if v41_alarm.fired is not yes then
                set v41_count to v41_count + 1
            end
        end
        give back v41_count
    end

    to pit_read(v42_pit)
        if pit_is_valid(v42_pit) is no then
            give back {
                ok: no,
                pit: v42_pit,
                ticks: 0,
                nanoseconds: 0,
                period_ns: 0,
                reason: "bad_pit"
            }
        end
        set v42_pit.reads to v42_pit.reads + 1
        give back {
            ok: yes,
            pit: v42_pit,
            ticks: v42_pit.ticks,
            nanoseconds: pit_now_ns(v42_pit),
            period_ns: v42_pit.period_ns,
            reason: "ok"
        }
    end

    to pit_reset(v43_pit)
        if pit_is_valid(v43_pit) is no then
            give back v43_pit
        end
        set v43_pit.elapsed_ns to 0
        set v43_pit.epochs to 0
        set v43_pit.tick_base to 0
        set v43_pit.ticks to 0
        set v43_pit.fires to 0
        set v43_pit.alarms to []
        set v43_pit.alarm_hits to 0
        set v43_pit.last_alarm to -1
        set v43_pit.reads to 0
        set v43_pit.advances to 0
        set v43_pit.writes to v43_pit.writes + 1
        give back v43_pit
    end

    to pit_stats(v44_pit)
        if pit_is_valid(v44_pit) is no then
            give back {ok: no, reason: "bad_pit"}
        end
        give back {
            kind: v44_pit.kind,
            base_hz: v44_pit.base_hz,
            hz: v44_pit.hz,
            divisor: v44_pit.divisor,
            period_ns: v44_pit.period_ns,
            elapsed_ns: pit_now_ns(v44_pit),
            ticks: v44_pit.ticks,
            fires: v44_pit.fires,
            running: v44_pit.running,
            reads: v44_pit.reads,
            advances: v44_pit.advances,
            alarms: length(v44_pit.alarms),
            pending_alarms: pit_pending_alarms(v44_pit),
            alarm_hits: v44_pit.alarm_hits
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
            last_alarm: -1
        }
    end

    to clock_new_with(v46_source)
        set v46_clock to clock_new()
        if is_text(v46_source) is yes then
            if v46_source is "pit" then
                set v46_clock.source to "pit"
                set v46_clock.selections to 1
            else
                if v46_source is not "hpet" then
                    set v46_clock.source to "hpet"
                    set v46_clock.selections to 0
                end
            end
        end
        give back v46_clock
    end

    to hpet_copy(v81_hpet)
        if hpet_is_valid(v81_hpet) is no then
            give back v81_hpet
        end
        give back {
            kind: v81_hpet.kind,
            base: v81_hpet.base,
            period_fs: v81_hpet.period_fs,
            tick_capacity: v81_hpet.tick_capacity,
            counter: v81_hpet.counter,
            total_ticks: v81_hpet.total_ticks,
            elapsed_fs: v81_hpet.elapsed_fs,
            epochs: v81_hpet.epochs,
            tick_base: v81_hpet.tick_base,
            running: v81_hpet.running,
            wraps: v81_hpet.wraps,
            reads: v81_hpet.reads,
            writes: v81_hpet.writes,
            advances: v81_hpet.advances,
            alarms: v81_hpet.alarms,
            alarm_hits: v81_hpet.alarm_hits,
            last_alarm: v81_hpet.last_alarm,
            timers: v81_hpet.timers
        }
    end

    to pit_copy(v82_pit)
        if pit_is_valid(v82_pit) is no then
            give back v82_pit
        end
        give back {
            kind: v82_pit.kind,
            base_hz: v82_pit.base_hz,
            hz: v82_pit.hz,
            divisor: v82_pit.divisor,
            period_ns: v82_pit.period_ns,
            elapsed_ns: v82_pit.elapsed_ns,
            epochs: v82_pit.epochs,
            tick_base: v82_pit.tick_base,
            ticks: v82_pit.ticks,
            fires: v82_pit.fires,
            running: v82_pit.running,
            reads: v82_pit.reads,
            writes: v82_pit.writes,
            advances: v82_pit.advances,
            alarms: v82_pit.alarms,
            alarm_hits: v82_pit.alarm_hits,
            last_alarm: v82_pit.last_alarm
        }
    end

    to hpet_advance_ns_chunked(v90_hpet, v90_ns)
        if hpet_is_valid(v90_hpet) is no then
            give back {ok: no, hpet: v90_hpet, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_hpet"}
        end
        if is_integer_value(v90_ns) is no then
            give back {ok: no, hpet: v90_hpet, fires: 0, ticks: v90_hpet.total_ticks, nanoseconds: hpet_now_ns(v90_hpet), reason: "bad_ns"}
        end
        if v90_ns < 0 then
            give back {ok: no, hpet: v90_hpet, fires: 0, ticks: v90_hpet.total_ticks, nanoseconds: hpet_now_ns(v90_hpet), reason: "bad_ns"}
        end
        if v90_ns > MAX_ELAPSED_NS then
            give back {ok: no, hpet: v90_hpet, fires: 0, ticks: v90_hpet.total_ticks, nanoseconds: hpet_now_ns(v90_hpet), reason: "too_large"}
        end
        if v90_ns > MAX_ADVANCE_NS then
            if v90_hpet.elapsed_fs + (v90_ns * FS_PER_NS) > MAX_ELAPSED_FS then
                give back {ok: no, hpet: v90_hpet, fires: 0, ticks: v90_hpet.total_ticks, nanoseconds: hpet_now_ns(v90_hpet), reason: "too_large"}
            end
        end
        set v90_original to hpet_copy(v90_hpet)
        set v90_current to hpet_copy(v90_hpet)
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
            set v90_fires to v90_fires + v90_result.fires
            set v90_ticks to v90_result.ticks
            set v90_nanoseconds to v90_result.nanoseconds
            set v90_remaining to v90_remaining - v90_chunk
        end
        give back {ok: yes, hpet: v90_current, fires: v90_fires, ticks: v90_ticks, nanoseconds: v90_nanoseconds, reason: "ok"}
    end

    to pit_advance_ns_chunked(v91_pit, v91_ns)
        if pit_is_valid(v91_pit) is no then
            give back {ok: no, pit: v91_pit, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_pit"}
        end
        if is_integer_value(v91_ns) is no then
            give back {ok: no, pit: v91_pit, fires: 0, ticks: v91_pit.ticks, nanoseconds: pit_now_ns(v91_pit), reason: "bad_ns"}
        end
        if v91_ns < 0 then
            give back {ok: no, pit: v91_pit, fires: 0, ticks: v91_pit.ticks, nanoseconds: pit_now_ns(v91_pit), reason: "bad_ns"}
        end
        if v91_ns > MAX_ELAPSED_NS then
            give back {ok: no, pit: v91_pit, fires: 0, ticks: v91_pit.ticks, nanoseconds: pit_now_ns(v91_pit), reason: "too_large"}
        end
        if v91_ns > MAX_ADVANCE_NS then
            if v91_pit.elapsed_ns + v91_ns > MAX_ELAPSED_NS then
                give back {ok: no, pit: v91_pit, fires: 0, ticks: v91_pit.ticks, nanoseconds: pit_now_ns(v91_pit), reason: "too_large"}
            end
        end
        set v91_original to pit_copy(v91_pit)
        set v91_current to pit_copy(v91_pit)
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
            set v91_fires to v91_fires + v91_result.fires
            set v91_ticks to v91_result.ticks
            set v91_nanoseconds to v91_result.nanoseconds
            set v91_remaining to v91_remaining - v91_chunk
        end
        give back {ok: yes, pit: v91_current, fires: v91_fires, ticks: v91_ticks, nanoseconds: v91_nanoseconds, reason: "ok"}
    end

    to hpet_rebase_ns(v92_hpet, v92_ns)
        if hpet_is_valid(v92_hpet) is no then
            give back {ok: no, hpet: v92_hpet, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_hpet"}
        end
        if is_integer_value(v92_ns) is no then
            give back {ok: no, hpet: v92_hpet, fires: 0, ticks: v92_hpet.total_ticks, nanoseconds: hpet_now_ns(v92_hpet), reason: "bad_ns"}
        end
        if v92_ns < 0 then
            give back {ok: no, hpet: v92_hpet, fires: 0, ticks: v92_hpet.total_ticks, nanoseconds: hpet_now_ns(v92_hpet), reason: "bad_ns"}
        end
        set v92_original to hpet_copy(v92_hpet)
        set v92_current to hpet_copy(v92_hpet)
        set v92_remaining to v92_ns
        set v92_fires to 0
        set v92_guard to 0
        set v92_max_guard to floor(MAX_ELAPSED_NS / MAX_ADVANCE_NS) + 3
        while v92_remaining > 0
            set v92_guard to v92_guard + 1
            if v92_guard > v92_max_guard then
                give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: "too_large"}
            end
            set v92_chunk to v92_remaining
            if v92_chunk > MAX_ADVANCE_NS then
                set v92_chunk to MAX_ADVANCE_NS
            end
            set v92_result to hpet_advance_ns(v92_current, v92_chunk)
            if v92_result.ok is no then
                give back {ok: no, hpet: v92_original, fires: 0, ticks: v92_original.total_ticks, nanoseconds: hpet_now_ns(v92_original), reason: v92_result.reason}
            end
            set v92_current to v92_result.hpet
            set v92_fires to v92_fires + v92_result.fires
            set v92_remaining to v92_remaining - v92_chunk
        end
        give back {ok: yes, hpet: v92_current, fires: v92_fires, ticks: v92_current.total_ticks, nanoseconds: hpet_now_ns(v92_current), reason: "ok"}
    end

    to pit_rebase_ns(v93_pit, v93_ns)
        if pit_is_valid(v93_pit) is no then
            give back {ok: no, pit: v93_pit, fires: 0, ticks: 0, nanoseconds: 0, reason: "bad_pit"}
        end
        if is_integer_value(v93_ns) is no then
            give back {ok: no, pit: v93_pit, fires: 0, ticks: v93_pit.ticks, nanoseconds: pit_now_ns(v93_pit), reason: "bad_ns"}
        end
        if v93_ns < 0 then
            give back {ok: no, pit: v93_pit, fires: 0, ticks: v93_pit.ticks, nanoseconds: pit_now_ns(v93_pit), reason: "bad_ns"}
        end
        set v93_original to pit_copy(v93_pit)
        set v93_current to pit_copy(v93_pit)
        set v93_remaining to v93_ns
        set v93_fires to 0
        set v93_guard to 0
        set v93_max_guard to floor(MAX_ELAPSED_NS / MAX_ADVANCE_NS) + 3
        while v93_remaining > 0
            set v93_guard to v93_guard + 1
            if v93_guard > v93_max_guard then
                give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: "too_large"}
            end
            set v93_chunk to v93_remaining
            if v93_chunk > MAX_ADVANCE_NS then
                set v93_chunk to MAX_ADVANCE_NS
            end
            set v93_result to pit_advance_ns(v93_current, v93_chunk)
            if v93_result.ok is no then
                give back {ok: no, pit: v93_original, fires: 0, ticks: v93_original.ticks, nanoseconds: pit_now_ns(v93_original), reason: v93_result.reason}
            end
            set v93_current to v93_result.pit
            set v93_fires to v93_fires + v93_result.fires
            set v93_remaining to v93_remaining - v93_chunk
        end
        give back {ok: yes, pit: v93_current, fires: v93_fires, ticks: v93_current.ticks, nanoseconds: pit_now_ns(v93_current), reason: "ok"}
    end

    to clock_effective_source(v83_clock)
        if clock_is_valid(v83_clock) is no then
            give back "none"
        end
        if v83_clock.source is "pit" then
            if v83_clock.pit.running is yes then
                give back "pit"
            end
            if v83_clock.hpet.running is yes then
                give back "hpet"
            end
            give back "pit"
        end
        if v83_clock.hpet.running is yes then
            give back "hpet"
        end
        if v83_clock.pit.running is yes then
            give back "pit"
        end
        give back "hpet"
    end

    to clock_source_now_ns(v72_clock)
        if clock_is_valid(v72_clock) is no then
            give back 0
        end
        set v72_raw to hpet_now_ns(v72_clock.hpet)
        if v72_clock.source is "pit" then
            if v72_clock.pit.running is yes then
                set v72_raw to pit_now_ns(v72_clock.pit)
            else
                if v72_clock.hpet.running is yes then
                    set v72_raw to hpet_now_ns(v72_clock.hpet)
                end
            end
        else
            if v72_clock.hpet.running is no then
                if v72_clock.pit.running is yes then
                    set v72_raw to pit_now_ns(v72_clock.pit)
                end
            end
        end
        set v72_hpet to hpet_now_ns(v72_clock.hpet)
        if v72_hpet > v72_raw then
            set v72_raw to v72_hpet
        end
        set v72_pit to pit_now_ns(v72_clock.pit)
        if v72_pit > v72_raw then
            set v72_raw to v72_pit
        end
        if v72_raw < v72_clock.last_now_ns then
            give back v72_clock.last_now_ns
        end
        set v72_clock.last_now_ns to v72_raw
        give back v72_raw
    end

    to clock_peak_now_ns(v84_clock)
        if clock_is_valid(v84_clock) is no then
            give back 0
        end
        set v84_raw to hpet_now_ns(v84_clock.hpet)
        if v84_clock.source is "pit" then
            if v84_clock.pit.running is yes then
                set v84_raw to pit_now_ns(v84_clock.pit)
            else
                if v84_clock.hpet.running is yes then
                    set v84_raw to hpet_now_ns(v84_clock.hpet)
                end
            end
        else
            if v84_clock.hpet.running is no then
                if v84_clock.pit.running is yes then
                    set v84_raw to pit_now_ns(v84_clock.pit)
                end
            end
        end
        set v84_hpet to hpet_now_ns(v84_clock.hpet)
        if v84_hpet > v84_raw then
            set v84_raw to v84_hpet
        end
        set v84_pit to pit_now_ns(v84_clock.pit)
        if v84_pit > v84_raw then
            set v84_raw to v84_pit
        end
        if v84_raw < v84_clock.last_now_ns then
            give back v84_clock.last_now_ns
        end
        give back v84_raw
    end

    to clock_ticks(v55_clock)
        if clock_is_valid(v55_clock) is no then
            give back 0
        end
        if v55_clock.source is "pit" then
            if v55_clock.pit.running is yes then
                give back v55_clock.pit.ticks
            end
            if v55_clock.hpet.running is yes then
                give back v55_clock.hpet.total_ticks
            end
            give back v55_clock.pit.ticks
        end
        if v55_clock.hpet.running is yes then
            give back v55_clock.hpet.total_ticks
        end
        if v55_clock.pit.running is yes then
            give back v55_clock.pit.ticks
        end
        give back v55_clock.hpet.total_ticks
    end

    to clock_set_source(v47_clock, v47_source)
        if clock_is_valid(v47_clock) is no then
            give back {
                ok: no,
                clock: v47_clock,
                source: "none",
                rebased_ns: 0,
                reason: "bad_clock"
            }
        end
        if is_text(v47_source) is no then
            give back {
                ok: no,
                clock: v47_clock,
                source: v47_clock.source,
                reason: "bad_source"
            }
        end
        if v47_source is not "hpet" then
            if v47_source is not "pit" then
                give back {
                    ok: no,
                    clock: v47_clock,
                    source: v47_clock.source,
                    reason: "bad_source"
                }
            end
        end
        set v47_prev_last to v47_clock.last_now_ns
        set v47_current to clock_source_now_ns(v47_clock)
        set v47_rebased to 0
        if v47_source is "hpet" then
            if v47_clock.hpet.running is yes then
                set v47_target to hpet_now_ns(v47_clock.hpet)
                if v47_target < v47_current then
                    set v47_rebased to v47_current - v47_target
                    set v47_result to hpet_rebase_ns(v47_clock.hpet, v47_rebased)
                    if v47_result.ok is no then
                        set v47_clock.last_now_ns to v47_prev_last
                        give back {
                            ok: no,
                            clock: v47_clock,
                            source: v47_clock.source,
                            rebased_ns: 0,
                            reason: v47_result.reason
                        }
                    end
                    set v47_clock.hpet to v47_result.hpet
                end
            end
        else
            if v47_clock.pit.running is yes then
                set v47_target to pit_now_ns(v47_clock.pit)
                if v47_target < v47_current then
                    set v47_rebased to v47_current - v47_target
                    set v47_result to pit_rebase_ns(v47_clock.pit, v47_rebased)
                    if v47_result.ok is no then
                        set v47_clock.last_now_ns to v47_prev_last
                        give back {
                            ok: no,
                            clock: v47_clock,
                            source: v47_clock.source,
                            rebased_ns: 0,
                            reason: v47_result.reason
                        }
                    end
                    set v47_clock.pit to v47_result.pit
                end
            end
        end
        set v47_clock.source to v47_source
        set v47_clock.selections to v47_clock.selections + 1
        give back {
            ok: yes,
            clock: v47_clock,
            source: v47_clock.source,
            rebased_ns: v47_rebased,
            reason: "ok"
        }
    end

    to clock_best_source(v48_clock)
        if clock_is_valid(v48_clock) is no then
            give back "none"
        end
        if v48_clock.hpet.running is yes then
            give back "hpet"
        end
        if v48_clock.pit.running is yes then
            give back "pit"
        end
        give back "none"
    end

    to clock_fire_alarms(v70_clock)
        if clock_is_valid(v70_clock) is no then
            give back v70_clock
        end
        set v70_now to clock_source_now_ns(v70_clock)
        set v70_out to []
        set v70_hits to 0
        set v70_last to v70_clock.last_alarm
        for each v70_alarm in v70_clock.alarms
            if v70_alarm.fired is not yes then
                if v70_alarm.at <= v70_now then
                    set v70_hits to v70_hits + 1
                    if v70_alarm.at > v70_last then
                        set v70_last to v70_alarm.at
                    end
                else
                    set v70_out to push(v70_out, {at: v70_alarm.at, fired: no})
                end
            end
        end
        set v70_clock.alarms to v70_out
        set v70_clock.alarm_hits to v70_clock.alarm_hits + v70_hits
        if v70_hits > 0 then
            set v70_clock.last_alarm to v70_last
        end
        give back v70_clock
    end

    to clock_advance_ns(v49_clock, v49_ns)
        if clock_is_valid(v49_clock) is no then
            give back {
                ok: no,
                clock: v49_clock,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                source: "none",
                reason: "bad_clock"
            }
        end
        if is_integer_value(v49_ns) is no then
            give back {
                ok: no,
                clock: v49_clock,
                fires: 0,
                ticks: clock_ticks(v49_clock),
                nanoseconds: clock_peak_now_ns(v49_clock),
                source: v49_clock.source,
                reason: "bad_ns"
            }
        end
        if v49_ns < 0 then
            give back {
                ok: no,
                clock: v49_clock,
                fires: 0,
                ticks: clock_ticks(v49_clock),
                nanoseconds: clock_peak_now_ns(v49_clock),
                source: v49_clock.source,
                reason: "bad_ns"
            }
        end
        if v49_ns > MAX_ADVANCE_NS then
            give back {
                ok: no,
                clock: v49_clock,
                fires: 0,
                ticks: clock_ticks(v49_clock),
                nanoseconds: clock_peak_now_ns(v49_clock),
                source: v49_clock.source,
                reason: "too_large"
            }
        end
        set v49_before to clock_peak_now_ns(v49_clock)
        if v49_clock.hpet.running is no then
            if v49_clock.pit.running is no then
                give back {
                    ok: no,
                    clock: v49_clock,
                    fires: 0,
                    ticks: clock_ticks(v49_clock),
                    nanoseconds: v49_before,
                    source: v49_clock.source,
                    reason: "stopped"
                }
            end
        end
        set v49_target to v49_before + v49_ns
        if v49_clock.pit.running is yes then
            if v49_ns > 0 then
                if v49_clock.pit.elapsed_ns + v49_ns > MAX_ELAPSED_NS then
                    give back {
                        ok: no,
                        clock: v49_clock,
                        fires: 0,
                        ticks: clock_ticks(v49_clock),
                        nanoseconds: v49_before,
                        source: v49_clock.source,
                        reason: "too_large"
                    }
                end
            end
        end
        set v49_work_hpet to hpet_copy(v49_clock.hpet)
        set v49_work_pit to pit_copy(v49_clock.pit)
        set v49_hpet_result to hpet_advance_ns(v49_work_hpet, v49_ns)
        if v49_hpet_result.ok is no then
            give back {
                ok: no,
                clock: v49_clock,
                fires: 0,
                ticks: clock_ticks(v49_clock),
                nanoseconds: v49_before,
                source: v49_clock.source,
                reason: v49_hpet_result.reason
            }
        end
        set v49_pit_result to pit_advance_ns(v49_work_pit, v49_ns)
        if v49_pit_result.ok is no then
            give back {
                ok: no,
                clock: v49_clock,
                fires: 0,
                ticks: clock_ticks(v49_clock),
                nanoseconds: v49_before,
                source: v49_clock.source,
                reason: v49_pit_result.reason
            }
        end
        set v49_next_hpet to v49_hpet_result.hpet
        set v49_next_pit to v49_pit_result.pit
        set v49_effective to "none"
        if v49_clock.source is "pit" then
            if v49_next_pit.running is yes then
                set v49_effective to "pit"
            end
        else
            if v49_next_hpet.running is yes then
                set v49_effective to "hpet"
            end
        end
        if v49_effective is "none" then
            if v49_next_hpet.running is yes then
                set v49_effective to "hpet"
            else
                if v49_next_pit.running is yes then
                    set v49_effective to "pit"
                end
            end
        end
        if v49_effective is "pit" then
            set v49_gap to v49_target - pit_now_ns(v49_next_pit)
            if v49_gap > 0 then
                set v49_rebase to pit_rebase_ns(v49_next_pit, v49_gap)
                if v49_rebase.ok is no then
                    give back {
                        ok: no,
                        clock: v49_clock,
                        fires: 0,
                        ticks: clock_ticks(v49_clock),
                        nanoseconds: v49_before,
                        source: v49_clock.source,
                        reason: v49_rebase.reason
                    }
                end
                set v49_next_pit to v49_rebase.pit
            end
        end
        if v49_effective is "hpet" then
            set v49_gap to v49_target - hpet_now_ns(v49_next_hpet)
            if v49_gap > 0 then
                set v49_rebase to hpet_rebase_ns(v49_next_hpet, v49_gap)
                if v49_rebase.ok is no then
                    give back {
                        ok: no,
                        clock: v49_clock,
                        fires: 0,
                        ticks: clock_ticks(v49_clock),
                        nanoseconds: v49_before,
                        source: v49_clock.source,
                        reason: v49_rebase.reason
                    }
                end
                set v49_next_hpet to v49_rebase.hpet
            end
        end
        set v49_clock.hpet to v49_next_hpet
        set v49_clock.pit to v49_next_pit
        set v49_clock.last_now_ns to v49_target
        set v49_clock.advances to v49_clock.advances + 1
        set v49_ticks to clock_ticks(v49_clock)
        set v49_before_hits to v49_clock.alarm_hits
        set v49_clock to clock_fire_alarms(v49_clock)
        give back {
            ok: yes,
            clock: v49_clock,
            fires: v49_clock.alarm_hits - v49_before_hits,
            ticks: v49_ticks,
            nanoseconds: clock_source_now_ns(v49_clock),
            source: v49_clock.source,
            reason: "ok"
        }
    end

    to clock_tick(v50_clock)
        if clock_is_valid(v50_clock) is no then
            give back {
                ok: no,
                clock: v50_clock,
                fires: 0,
                ticks: 0,
                nanoseconds: 0,
                source: "none",
                reason: "bad_clock"
            }
        end
        set v50_effective to clock_effective_source(v50_clock)
        if v50_effective is "hpet" then
            set v50_hpet_period to clamp_bounded(v50_clock.hpet.period_fs, DEFAULT_HPET_PERIOD_FS, MAX_PERIOD_FS)
            set v50_remainder to v50_clock.tick_remainder_fs
            if is_integer_value(v50_remainder) is no then
                set v50_remainder to 0
            end
            if v50_remainder < 0 then
                set v50_remainder to 0
            end
            set v50_total to v50_remainder + v50_hpet_period
            set v50_period to floor(v50_total / FS_PER_NS)
            set v50_new_remainder to v50_total - (v50_period * FS_PER_NS)
            set v50_result to clock_advance_ns(v50_clock, v50_period)
            if v50_result.ok is yes then
                set v50_outclock to v50_result.clock
                set v50_outclock.tick_remainder_fs to v50_new_remainder
                set v50_result.clock to v50_outclock
            end
            give back v50_result
        end
        set v50_period to safe_positive(v50_clock.pit.period_ns, pit_period_ns_for(v50_clock.pit.hz))
        give back clock_advance_ns(v50_clock, v50_period)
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
        if clock_is_valid(v56_clock) is no then
            give back {ok: no, clock: v56_clock, index: -1, reason: "bad_clock"}
        end
        if is_integer_value(v56_at) is no then
            give back {ok: no, clock: v56_clock, index: -1, reason: "bad_at"}
        end
        if v56_at > MAX_ELAPSED_NS then
            give back {ok: no, clock: v56_clock, index: -1, reason: "too_large"}
        end
        if v56_at < clock_peak_now_ns(v56_clock) then
            give back {ok: no, clock: v56_clock, index: -1, reason: "in_past"}
        end
        set v56_kept to []
        for each v56_alarm in v56_clock.alarms
            if v56_alarm.fired is not yes then
                set v56_kept to push(v56_kept, v56_alarm)
            end
        end
        if length(v56_kept) >= MAX_ALARMS then
            give back {ok: no, clock: v56_clock, index: -1, reason: "full"}
        end
        set v56_clock.alarms to push(v56_clock.alarms, {at: v56_at, fired: no})
        set v56_clock.writes to v56_clock.writes + 1
        give back {
            ok: yes,
            clock: v56_clock,
            index: length(v56_clock.alarms) - 1,
            reason: "ok"
        }
    end

    to clock_pending_alarms(v57_clock)
        if clock_is_valid(v57_clock) is no then
            give back 0
        end
        set v57_count to 0
        for each v57_alarm in v57_clock.alarms
            if v57_alarm.fired is not yes then
                set v57_count to v57_count + 1
            end
        end
        give back v57_count
    end

    to clock_read(v58_clock)
        if clock_is_valid(v58_clock) is no then
            give back {
                ok: no,
                clock: v58_clock,
                source: "none",
                ticks: 0,
                nanoseconds: 0,
                reads: 0,
                reason: "bad_clock"
            }
        end
        set v58_clock.reads to v58_clock.reads + 1
        give back {
            ok: yes,
            clock: v58_clock,
            source: v58_clock.source,
            ticks: clock_ticks(v58_clock),
            nanoseconds: clock_source_now_ns(v58_clock),
            reads: v58_clock.reads,
            reason: "ok"
        }
    end

    to clock_stats(v59_clock)
        if clock_is_valid(v59_clock) is no then
            give back {ok: no, reason: "bad_clock"}
        end
        give back {
            kind: v59_clock.kind,
            source: v59_clock.source,
            best_source: clock_best_source(v59_clock),
            selections: v59_clock.selections,
            advances: v59_clock.advances,
            reads: v59_clock.reads,
            ticks: clock_ticks(v59_clock),
            nanoseconds: clock_source_now_ns(v59_clock),
            microseconds: floor(clock_source_now_ns(v59_clock) / 1000),
            milliseconds: floor(clock_source_now_ns(v59_clock) / 1000000),
            alarms: length(v59_clock.alarms),
            pending_alarms: clock_pending_alarms(v59_clock),
            alarm_hits: v59_clock.alarm_hits,
            hpet: hpet_stats(v59_clock.hpet),
            pit: pit_stats(v59_clock.pit)
        }
    end

    to tick_source_new(v60_hz)
        set v60_rate to clamp_positive(v60_hz, DEFAULT_TICK_HZ)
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
            advances: 0
        }
    end

    to new_tick_source(v61_hz)
        give back tick_source_new(v61_hz)
    end

    to tick_source_period_ns(v62_source)
        if tick_source_is_valid(v62_source) is no then
            give back 0
        end
        give back v62_source.period_ns
    end

    to tick_source_start(v68_source)
        if tick_source_is_valid(v68_source) is no then
            give back v68_source
        end
        set v68_source.running to yes
        give back v68_source
    end

    to tick_source_stop(v69_source)
        if tick_source_is_valid(v69_source) is no then
            give back v69_source
        end
        set v69_source.running to no
        give back v69_source
    end

    to tick_source_advance(v63_source, v63_ns)
        if tick_source_is_valid(v63_source) is no then
            give back {
                ok: no,
                source: v63_source,
                due: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_source"
            }
        end
        if is_integer_value(v63_ns) is no then
            give back {
                ok: no,
                source: v63_source,
                due: 0,
                ticks: v63_source.ticks,
                nanoseconds: tick_source_now_ns(v63_source),
                reason: "bad_ns"
            }
        end
        if v63_ns < 0 then
            give back {
                ok: no,
                source: v63_source,
                due: 0,
                ticks: v63_source.ticks,
                nanoseconds: tick_source_now_ns(v63_source),
                reason: "bad_ns"
            }
        end
        if v63_ns > MAX_ADVANCE_NS then
            give back {
                ok: no,
                source: v63_source,
                due: 0,
                ticks: v63_source.ticks,
                nanoseconds: tick_source_now_ns(v63_source),
                reason: "too_large"
            }
        end
        if v63_source.running is no then
            give back {
                ok: yes,
                source: v63_source,
                due: 0,
                ticks: v63_source.ticks,
                nanoseconds: tick_source_now_ns(v63_source),
                reason: "stopped"
            }
        end
        set v63_period to safe_positive(v63_source.period_ns, pit_period_ns_for(v63_source.hz))
        set v63_source.period_ns to v63_period
        set v63_previous to v63_source.ticks
        if is_integer_value(v63_previous) is no then
            set v63_previous to 0
        end
        if v63_previous < 0 then
            set v63_previous to 0
        end
        set v63_epochs to v63_source.epochs
        if is_count_value(v63_epochs) is no then
            set v63_epochs to 0
        end
        set v63_base to v63_source.tick_base
        if is_count_value(v63_base) is no then
            set v63_base to 0
        end
        set v63_next to v63_source.elapsed_ns + v63_ns
        if v63_ns > 0 then
            if v63_next >= MAX_ELAPSED_NS then
                set v63_next to v63_next - MAX_ELAPSED_NS
                set v63_epochs to v63_epochs + 1
                set v63_base to v63_base + floor(MAX_ELAPSED_NS / v63_period)
            end
        end
        set v63_source.epochs to v63_epochs
        set v63_source.tick_base to v63_base
        set v63_source.elapsed_ns to v63_next
        set v63_due_now to v63_base + floor(v63_source.elapsed_ns / v63_period)
        if v63_due_now < v63_previous then
            set v63_due_now to v63_previous
        end
        set v63_due to v63_due_now - v63_previous
        if v63_due < 0 then
            set v63_due to 0
        end
        set v63_source.ticks to v63_due_now
        set v63_source.fires to v63_source.fires + v63_due
        set v63_source.advances to v63_source.advances + 1
        give back {
            ok: yes,
            source: v63_source,
            due: v63_due,
            ticks: v63_source.ticks,
            nanoseconds: tick_source_now_ns(v63_source),
            reason: "ok"
        }
    end

    to tick_source_tick(v64_source)
        if tick_source_is_valid(v64_source) is no then
            give back {
                ok: no,
                source: v64_source,
                due: 0,
                ticks: 0,
                nanoseconds: 0,
                reason: "bad_source"
            }
        end
        set v64_period to safe_positive(v64_source.period_ns, pit_period_ns_for(v64_source.hz))
        give back tick_source_advance(v64_source, v64_period)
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
        if tick_source_is_valid(v66_source) is no then
            give back 0
        end
        give back v66_source.ticks
    end

    to tick_source_read(v67_source)
        if tick_source_is_valid(v67_source) is no then
            give back {
                ok: no,
                source: v67_source,
                ticks: 0,
                nanoseconds: 0,
                reads: 0,
                reason: "bad_source"
            }
        end
        set v67_source.reads to v67_source.reads + 1
        give back {
            ok: yes,
            source: v67_source,
            ticks: v67_source.ticks,
            nanoseconds: tick_source_now_ns(v67_source),
            reads: v67_source.reads,
            reason: "ok"
        }
    end

    to tick_source_stats(v71_source)
        if tick_source_is_valid(v71_source) is no then
            give back {ok: no, reason: "bad_source"}
        end
        set v71_period to safe_positive(v71_source.period_ns, pit_period_ns_for(v71_source.hz))
        give back {
            kind: v71_source.kind,
            hz: v71_source.hz,
            period_ns: v71_period,
            elapsed_ns: tick_source_now_ns(v71_source),
            ticks: v71_source.ticks,
            fires: v71_source.fires,
            running: v71_source.running,
            reads: v71_source.reads,
            advances: v71_source.advances
        }
    end

    to tick_source_reset(v79_source)
        if tick_source_is_valid(v79_source) is no then
            give back v79_source
        end
        set v79_source.elapsed_ns to 0
        set v79_source.epochs to 0
        set v79_source.tick_base to 0
        set v79_source.ticks to 0
        set v79_source.fires to 0
        set v79_source.reads to 0
        set v79_source.advances to 0
        give back v79_source
    end

    to clock_reset(v80_clock)
        if clock_is_valid(v80_clock) is no then
            give back v80_clock
        end
        set v80_clock.hpet to hpet_reset(v80_clock.hpet)
        set v80_clock.pit to pit_reset(v80_clock.pit)
        set v80_clock.last_now_ns to 0
        set v80_clock.tick_remainder_fs to 0
        set v80_clock.selections to 0
        set v80_clock.advances to 0
        set v80_clock.reads to 0
        set v80_clock.writes to 0
        set v80_clock.alarms to []
        set v80_clock.alarm_hits to 0
        set v80_clock.last_alarm to -1
        give back v80_clock
    end

    export all
end
