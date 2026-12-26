test "pit-hpet-clock: HPET defaults expose a high-resolution monotonic time base"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    expect hpet.kind to be "hpet"
    expect hpet.base to be HPET_BASE
    expect hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect hpet.tick_capacity to be HPET_COUNTER_SPAN
    expect hpet.timers to be HPET_TIMER_COUNT
    expect hpet.total_ticks to be 0
    expect hpet.elapsed_fs to be 0
    expect hpet.running to be no
    expect SimPitHpetClock.hpet_period_ns(hpet) to be 10
    expect SimPitHpetClock.hpet_period_fs(hpet) to be DEFAULT_HPET_PERIOD_FS
    expect SimPitHpetClock.hpet_base_hz(hpet) to be 100000000

    set stopped to SimPitHpetClock.hpet_advance_ns(hpet, 5000000)
    expect stopped.ok to be yes
    expect stopped.reason to be "stopped"
    expect stopped.nanoseconds to be 0
    expect stopped.ticks to be 0

    set started to SimPitHpetClock.hpet_start(hpet)
    expect started.running to be yes
    set ticked to SimPitHpetClock.hpet_tick_once(started)
    expect ticked.ok to be yes
    expect ticked.ticks to be 1
    expect ticked.nanoseconds to be 10
    expect SimPitHpetClock.hpet_counter(ticked.hpet) to be 1
    expect SimPitHpetClock.hpet_stats(ticked.hpet).period_ns to be 10
end

test "pit-hpet-clock: HPET counter wraps while total ticks and nanoseconds stay monotonic"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(DEFAULT_HPET_PERIOD_FS, 8))
    set first to SimPitHpetClock.hpet_advance_ns(hpet, 100)
    expect first.ok to be yes
    expect first.ticks to be 10
    expect first.nanoseconds to be 100
    expect first.hpet.counter to be 2
    expect first.hpet.wraps to be 1

    set read to SimPitHpetClock.hpet_read(first.hpet)
    expect read.ok to be yes
    expect read.counter to be 2
    expect read.ticks to be 10
    expect read.nanoseconds to be 100
    expect read.wraps to be 1
    expect read.period_fs to be DEFAULT_HPET_PERIOD_FS

    set second to SimPitHpetClock.hpet_advance_ns(read.hpet, 30)
    expect second.ticks to be 13
    expect second.nanoseconds to be 130
    expect second.hpet.counter to be 5
    expect second.hpet.wraps to be 1
    expect second.nanoseconds > read.nanoseconds to be yes
    expect second.ticks > read.ticks to be yes

    set third to SimPitHpetClock.hpet_advance_ns(second.hpet, 60)
    expect third.ticks to be 19
    expect third.hpet.counter to be 3
    expect third.hpet.wraps to be 2
    expect SimPitHpetClock.hpet_now_ns(third.hpet) to be 190
end

test "pit-hpet-clock: HPET accumulates sub-nanosecond periods and fires one-shot alarms"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(2500000, HPET_COUNTER_SPAN))
    set one to SimPitHpetClock.hpet_advance_ns(hpet, 1)
    expect one.ticks to be 0
    expect one.nanoseconds to be 1
    set two to SimPitHpetClock.hpet_advance_ns(one.hpet, 1)
    expect two.ticks to be 0
    expect two.nanoseconds to be 2
    set three to SimPitHpetClock.hpet_advance_ns(two.hpet, 1)
    expect three.ticks to be 1
    expect three.nanoseconds to be 3
    expect SimPitHpetClock.hpet_period_ns(three.hpet) to be 2

    set armed to SimPitHpetClock.hpet_set_alarm(three.hpet, 10)
    expect armed.ok to be yes
    expect armed.index to be 0
    expect SimPitHpetClock.hpet_pending_alarms(armed.hpet) to be 1
    set past to SimPitHpetClock.hpet_set_alarm(armed.hpet, 2)
    expect past.ok to be no
    expect past.reason to be "in_past"

    set fired to SimPitHpetClock.hpet_advance_ns(armed.hpet, 7)
    expect fired.nanoseconds to be 10
    expect fired.fires to be 1
    expect fired.hpet.last_alarm to be 10
    expect fired.hpet.alarm_hits to be 1
    expect SimPitHpetClock.hpet_pending_alarms(fired.hpet) to be 0
    set idle to SimPitHpetClock.hpet_advance_ns(fired.hpet, 1)
    expect idle.fires to be 0
    expect idle.hpet.alarm_hits to be 1

    set longer to SimPitHpetClock.hpet_advance_ns(idle.hpet, 2000)
    expect SimPitHpetClock.hpet_now_us(longer.hpet) to be 2
    expect SimPitHpetClock.hpet_now_ms(longer.hpet) to be 0
    expect SimPitHpetClock.hpet_seconds(longer.hpet) to be 0
    set reset to SimPitHpetClock.hpet_reset(longer.hpet)
    expect reset.total_ticks to be 0
    expect reset.elapsed_fs to be 0
    expect reset.alarm_hits to be 0
end

test "pit-hpet-clock: PIT divisor, tick accumulation and alarms stay deterministic"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_new(100)
    expect pit.kind to be "pit"
    expect pit.base_hz to be PIT_BASE_HZ
    expect pit.hz to be 100
    expect pit.divisor to be 11932
    expect pit.period_ns to be 10000000
    expect pit.running to be no
    expect SimPitHpetClock.pit_divisor_for(1000) to be 1193
    expect SimPitHpetClock.pit_period_ns_for(1000) to be 1000000

    set stopped to SimPitHpetClock.pit_advance_ns(pit, 50000000)
    expect stopped.reason to be "stopped"
    expect stopped.ticks to be 0

    set pit to SimPitHpetClock.pit_start(pit)
    set first to SimPitHpetClock.pit_advance_ns(pit, 25000000)
    expect first.ok to be yes
    expect first.fires to be 2
    expect first.ticks to be 2
    expect first.nanoseconds to be 25000000
    set second to SimPitHpetClock.pit_advance_ns(first.pit, 5000000)
    expect second.fires to be 1
    expect second.ticks to be 3
    set same to SimPitHpetClock.pit_advance_ns(second.pit, 4999999)
    expect same.fires to be 0
    expect same.ticks to be 3
    expect same.nanoseconds to be 34999999
    expect SimPitHpetClock.pit_now_us(same.pit) to be 34999
    expect SimPitHpetClock.pit_now_ms(same.pit) to be 34
    expect SimPitHpetClock.pit_seconds(same.pit) to be 0
    expect SimPitHpetClock.pit_ticks(same.pit) to be 3
    expect SimPitHpetClock.pit_advance_ns(same.pit, -1).reason to be "bad_ns"

    set armed to SimPitHpetClock.pit_set_alarm(same.pit, 40000000)
    expect armed.ok to be yes
    set fired to SimPitHpetClock.pit_advance_ns(armed.pit, 5000001)
    expect fired.ticks to be 4
    expect fired.fires to be 1
    expect fired.pit.alarm_hits to be 1
    expect fired.pit.last_alarm to be 40000000
    expect SimPitHpetClock.pit_pending_alarms(fired.pit) to be 0
    expect SimPitHpetClock.pit_set_alarm(fired.pit, 1).ok to be no

    set read to SimPitHpetClock.pit_read(fired.pit)
    expect read.ticks to be 4
    expect read.period_ns to be 10000000
    set stopped_pit to SimPitHpetClock.pit_stop(read.pit)
    expect SimPitHpetClock.pit_advance_ns(stopped_pit, 10000000).fires to be 0
    set reset to SimPitHpetClock.pit_reset(stopped_pit)
    expect reset.ticks to be 0
    expect SimPitHpetClock.pit_stats(SimPitHpetClock.pit_new(1000)).hz to be 1000
end

test "pit-hpet-clock: clock selects a source, advances both time bases and fires alarms"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    expect clock.kind to be "clock"
    expect clock.source to be "hpet"
    expect clock.hpet.running to be yes
    expect clock.pit.running to be yes
    expect SimPitHpetClock.clock_best_source(clock) to be "hpet"
    expect SimPitHpetClock.clock_now_ns(clock) to be 0
    expect SimPitHpetClock.clock_ticks(clock) to be 0

    set tiny to SimPitHpetClock.clock_advance_ns(clock, 7)
    expect tiny.ok to be yes
    expect tiny.nanoseconds to be 7
    expect SimPitHpetClock.clock_now_ns(tiny.clock) to be 7
    expect tiny.clock.pit.elapsed_ns to be 7

    set selected to SimPitHpetClock.clock_set_source(tiny.clock, "pit")
    expect selected.ok to be yes
    expect selected.source to be "pit"
    expect selected.clock.selections to be 1
    set bad to SimPitHpetClock.clock_set_source(selected.clock, "tsc")
    expect bad.ok to be no
    expect bad.reason to be "bad_source"
    set clock to bad.clock

    set armed to SimPitHpetClock.clock_set_alarm(clock, 20000000)
    expect armed.ok to be yes
    expect SimPitHpetClock.clock_pending_alarms(armed.clock) to be 1
    set step to SimPitHpetClock.clock_advance_ns(armed.clock, 9999993)
    expect step.nanoseconds to be 10000000
    expect step.fires to be 0
    expect step.source to be "pit"
    expect step.ticks to be 1
    expect SimPitHpetClock.clock_ticks(step.clock) to be 1

    set hit to SimPitHpetClock.clock_advance_ns(step.clock, 10000000)
    expect hit.nanoseconds to be 20000000
    expect hit.fires to be 1
    expect hit.clock.alarm_hits to be 1
    expect hit.clock.last_alarm to be 20000000
    expect SimPitHpetClock.clock_pending_alarms(hit.clock) to be 0
    expect SimPitHpetClock.clock_now_us(hit.clock) to be 20000
    expect SimPitHpetClock.clock_now_ms(hit.clock) to be 20
    expect SimPitHpetClock.clock_seconds(hit.clock) to be 0
    expect SimPitHpetClock.clock_advance_ns(hit.clock, -5).reason to be "bad_ns"

    set read to SimPitHpetClock.clock_read(hit.clock)
    expect read.reads to be 1
    expect read.nanoseconds to be 20000000
    expect read.ticks to be 2
    set stats to SimPitHpetClock.clock_stats(read.clock)
    expect stats.best_source to be "hpet"
    expect stats.source to be "pit"
    expect stats.nanoseconds to be 20000000
    expect stats.hpet.total_ticks to be 2000000
    expect stats.pit.ticks to be 2

    set paused to SimPitHpetClock.hpet_stop(read.clock.hpet)
    set no_hpet to read.clock
    set no_hpet.hpet to paused
    expect SimPitHpetClock.clock_best_source(no_hpet) to be "pit"
    set via_pit to SimPitHpetClock.clock_new_with("pit")
    expect via_pit.source to be "pit"
    expect via_pit.selections to be 1
end

test "pit-hpet-clock: tick source emits integer tick counts without losing fractional time"
    import SimPitHpetClock
    set source to SimPitHpetClock.tick_source_new(100)
    expect source.kind to be "tick_source"
    expect source.hz to be 100
    expect source.period_ns to be 10000000
    expect source.running to be no
    expect SimPitHpetClock.tick_source_period_ns(source) to be 10000000

    set paused to SimPitHpetClock.tick_source_advance(source, 50000000)
    expect paused.reason to be "stopped"
    expect paused.due to be 0

    set source to SimPitHpetClock.tick_source_start(source)
    set first to SimPitHpetClock.tick_source_advance(source, 25000000)
    expect first.ok to be yes
    expect first.due to be 2
    expect first.ticks to be 2
    expect first.nanoseconds to be 25000000
    set second to SimPitHpetClock.tick_source_advance(first.source, 5000000)
    expect second.due to be 1
    expect second.ticks to be 3
    set same to SimPitHpetClock.tick_source_advance(second.source, 4999999)
    expect same.due to be 0
    expect same.ticks to be 3
    expect same.nanoseconds to be 34999999
    set ticked to SimPitHpetClock.tick_source_tick(same.source)
    expect ticked.due to be 1
    expect ticked.ticks to be 4
    expect ticked.nanoseconds to be 44999999
    expect SimPitHpetClock.tick_source_now_ns(ticked.source) to be 44999999
    expect SimPitHpetClock.tick_source_ticks(ticked.source) to be 4
    expect SimPitHpetClock.tick_source_advance(ticked.source, -1).reason to be "bad_ns"

    set read to SimPitHpetClock.tick_source_read(ticked.source)
    expect read.reads to be 1
    expect read.ticks to be 4
    set stopped to SimPitHpetClock.tick_source_stop(read.source)
    expect SimPitHpetClock.tick_source_advance(stopped, 10000000).due to be 0
    set stats to SimPitHpetClock.tick_source_stats(stopped)
    expect stats.hz to be 100
    expect stats.period_ns to be 10000000
    expect stats.ticks to be 4
    expect stats.fires to be 4
    expect stats.running to be no
    set fast to SimPitHpetClock.tick_source_new(1000)
    expect fast.period_ns to be 1000000
end

test "pit-hpet-clock: extreme rates stay well-defined and reset helpers restore counters"
    import SimPitHpetClock
    set fast to SimPitHpetClock.pit_new(NS_PER_SECOND * 4)
    expect fast.period_ns to be 1
    set fast to SimPitHpetClock.pit_start(fast)
    set advanced to SimPitHpetClock.pit_advance_ns(fast, 10)
    expect advanced.ok to be yes
    expect advanced.ticks to be 10
    expect advanced.nanoseconds to be 10
    expect SimPitHpetClock.pit_now_s(advanced.pit) to be 0

    set ticker to SimPitHpetClock.tick_source_new(NS_PER_SECOND * 4)
    expect ticker.period_ns to be 1
    set ticker to SimPitHpetClock.tick_source_start(ticker)
    set ticked to SimPitHpetClock.tick_source_advance(ticker, 3)
    expect ticked.ok to be yes
    expect ticked.due to be 3
    expect SimPitHpetClock.tick_source_now_us(ticked.source) to be 0
    expect SimPitHpetClock.tick_source_now_ms(ticked.source) to be 0
    expect SimPitHpetClock.tick_source_now_s(ticked.source) to be 0
    set reset to SimPitHpetClock.tick_source_reset(ticked.source)
    expect reset.ticks to be 0
    expect reset.elapsed_ns to be 0
    expect reset.running to be yes
end

test "pit-hpet-clock: clock follows the selected source when the other source is stopped"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("pit")
    expect clock.source to be "pit"
    set clock.hpet to SimPitHpetClock.hpet_stop(clock.hpet)
    set first to SimPitHpetClock.clock_advance_ns(clock, 25000000)
    expect first.ok to be yes
    expect first.nanoseconds to be 25000000
    expect first.ticks to be 2
    expect SimPitHpetClock.clock_now_ns(first.clock) to be 25000000
    expect first.clock.hpet.elapsed_fs to be 0
    expect first.clock.hpet.running to be no
    expect first.clock.pit.running to be yes

    set armed to SimPitHpetClock.clock_set_alarm(first.clock, 30000000)
    expect armed.ok to be yes
    expect SimPitHpetClock.clock_pending_alarms(armed.clock) to be 1
    set hit to SimPitHpetClock.clock_advance_ns(armed.clock, 5000000)
    expect hit.fires to be 1
    expect hit.nanoseconds to be 30000000
    expect hit.clock.last_alarm to be 30000000
    expect hit.clock.alarm_hits to be 1
    expect SimPitHpetClock.clock_now_ms(hit.clock) to be 30
    expect SimPitHpetClock.clock_now_s(hit.clock) to be 0

    set reset to SimPitHpetClock.clock_reset(hit.clock)
    expect reset.alarm_hits to be 0
    expect SimPitHpetClock.clock_now_ns(reset) to be 0
    expect SimPitHpetClock.clock_pending_alarms(reset) to be 0
    expect reset.pit.ticks to be 0
    expect reset.hpet.total_ticks to be 0
end

test "pit-hpet-clock: multiple HPET alarms fire exactly once and keep the latest deadline"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set first to SimPitHpetClock.hpet_set_alarm(hpet, 100)
    expect first.ok to be yes
    set second to SimPitHpetClock.hpet_set_alarm(first.hpet, 50)
    expect second.ok to be yes
    set fired to SimPitHpetClock.hpet_advance_ns(second.hpet, 200)
    expect fired.fires to be 2
    expect fired.hpet.alarm_hits to be 2
    expect fired.hpet.last_alarm to be 100
    expect SimPitHpetClock.hpet_pending_alarms(fired.hpet) to be 0
    expect SimPitHpetClock.hpet_now_s(fired.hpet) to be 0
    set idle to SimPitHpetClock.hpet_advance_ns(fired.hpet, 1)
    expect idle.fires to be 0
    expect idle.hpet.alarm_hits to be 2
end

test "pit-hpet-clock: alarm queues are capped and fired entries are pruned"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set i to 0
    while i < MAX_ALARMS
        set armed to SimPitHpetClock.hpet_set_alarm(hpet, 1000000 + i)
        expect armed.ok to be yes
        set hpet to armed.hpet
        set i to i + 1
    end
    expect SimPitHpetClock.hpet_pending_alarms(hpet) to be MAX_ALARMS
    set full to SimPitHpetClock.hpet_set_alarm(hpet, 2000000)
    expect full.ok to be no
    expect full.reason to be "full"
    expect length(full.hpet.alarms) to be MAX_ALARMS
    set fired to SimPitHpetClock.hpet_advance_ns(hpet, 1000000 + MAX_ALARMS)
    expect fired.fires to be MAX_ALARMS
    expect fired.hpet.alarm_hits to be MAX_ALARMS
    expect fired.hpet.alarms to be []
    expect SimPitHpetClock.hpet_pending_alarms(fired.hpet) to be 0
    set rearmed to SimPitHpetClock.hpet_set_alarm(fired.hpet, SimPitHpetClock.hpet_now_ns(fired.hpet))
    expect rearmed.ok to be yes
    expect SimPitHpetClock.hpet_pending_alarms(rearmed.hpet) to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p to 0
    while p < MAX_ALARMS
        set parm to SimPitHpetClock.pit_set_alarm(pit, 100000000 + p)
        set pit to parm.pit
        set p to p + 1
    end
    expect SimPitHpetClock.pit_set_alarm(pit, 200000000).reason to be "full"
    set pit_fired to SimPitHpetClock.pit_advance_ns(pit, 100000000 + MAX_ALARMS)
    expect pit_fired.pit.alarm_hits to be MAX_ALARMS
    expect pit_fired.pit.alarms to be []

    set clock to SimPitHpetClock.clock_new()
    set c to 0
    while c < MAX_ALARMS
        set carm to SimPitHpetClock.clock_set_alarm(clock, 1000000 + c)
        set clock to carm.clock
        set c to c + 1
    end
    expect SimPitHpetClock.clock_set_alarm(clock, 2000000).reason to be "full"
    set cfired to SimPitHpetClock.clock_advance_ns(clock, 1000000 + MAX_ALARMS)
    expect cfired.fires to be MAX_ALARMS
    expect cfired.clock.alarms to be []
end

test "pit-hpet-clock: clock_tick advances by the selected source period"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set first to SimPitHpetClock.clock_tick(clock)
    expect first.ok to be yes
    expect first.nanoseconds to be 10
    expect first.ticks to be 1
    expect SimPitHpetClock.clock_ticks(first.clock) to be 1
    expect first.clock.pit.ticks to be 0
    expect SimPitHpetClock.clock_stats(first.clock).hpet.period_ns to be 10

    set selected to SimPitHpetClock.clock_set_source(first.clock, "pit")
    expect selected.ok to be yes
    set pit_tick to SimPitHpetClock.clock_tick(selected.clock)
    expect pit_tick.source to be "pit"
    expect pit_tick.nanoseconds to be 10000010
    expect pit_tick.ticks to be 1
    expect SimPitHpetClock.clock_ticks(pit_tick.clock) to be 1
    expect SimPitHpetClock.clock_now_ns(pit_tick.clock) > first.nanoseconds to be yes

    set custom to SimPitHpetClock.clock_new()
    set custom.hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(2500000, HPET_COUNTER_SPAN))
    set sub to SimPitHpetClock.clock_tick(custom)
    expect sub.nanoseconds to be 2
    expect sub.ticks to be 0
    expect SimPitHpetClock.clock_ticks(sub.clock) to be 0
end

test "pit-hpet-clock: switching source rebases a lagging clock to keep time monotonic"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set hpet_advance to SimPitHpetClock.hpet_advance_ns(clock.hpet, 25000000)
    set clock.hpet to hpet_advance.hpet
    set before to SimPitHpetClock.clock_now_ns(clock)
    expect before to be 25000000
    expect clock.pit.elapsed_ns to be 0

    set switched to SimPitHpetClock.clock_set_source(clock, "pit")
    expect switched.ok to be yes
    expect switched.source to be "pit"
    expect switched.rebased_ns to be 25000000
    expect switched.clock.pit.elapsed_ns to be 25000000
    expect SimPitHpetClock.clock_now_ns(switched.clock) to be before
    expect switched.clock.hpet.elapsed_fs to be 25000000000000
    expect switched.clock.pit.ticks to be 2

    set forward to SimPitHpetClock.clock_advance_ns(switched.clock, 10000000)
    expect forward.nanoseconds to be 35000000
    set switched_back to SimPitHpetClock.clock_set_source(forward.clock, "hpet")
    expect switched_back.ok to be yes
    expect switched_back.rebased_ns to be 0
    expect SimPitHpetClock.clock_now_ns(switched_back.clock) to be 35000000
end

test "pit-hpet-clock: malformed numeric inputs are rejected without poisoning state"
    import SimPitHpetClock
    set bad_hpet to SimPitHpetClock.hpet_new_with(nothing, "wide")
    expect bad_hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect bad_hpet.tick_capacity to be HPET_COUNTER_SPAN
    expect SimPitHpetClock.hpet_new_with(1.5, 8).period_fs to be DEFAULT_HPET_PERIOD_FS

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_ns(hpet, nothing).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns(hpet, "5").reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns(hpet, 1.5).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_fs(hpet, nothing).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_fs(hpet, 1.5).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_set_alarm(hpet, nothing).reason to be "bad_at"
    expect SimPitHpetClock.hpet_set_alarm(hpet, "soon").reason to be "bad_at"
    expect SimPitHpetClock.hpet_set_alarm(hpet, 1.5).reason to be "bad_at"
    expect SimPitHpetClock.hpet_pending_alarms(hpet) to be 0

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_advance_ns(pit, nothing).reason to be "bad_ns"
    expect SimPitHpetClock.pit_advance_ns(pit, "5").reason to be "bad_ns"
    expect SimPitHpetClock.pit_set_alarm(pit, nothing).reason to be "bad_at"
    expect SimPitHpetClock.pit_new(nothing).hz to be DEFAULT_TICK_HZ

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    expect SimPitHpetClock.tick_source_advance(source, nothing).reason to be "bad_ns"
    expect SimPitHpetClock.tick_source_advance(source, "5").reason to be "bad_ns"

    set clock to SimPitHpetClock.clock_new()
    set advanced to SimPitHpetClock.clock_advance_ns(clock, 20)
    expect SimPitHpetClock.clock_ticks(advanced.clock) to be 2
    set bad_clock to SimPitHpetClock.clock_advance_ns(advanced.clock, nothing)
    expect bad_clock.ok to be no
    expect bad_clock.reason to be "bad_ns"
    expect bad_clock.ticks to be 2
    expect SimPitHpetClock.clock_advance_ns(advanced.clock, -1).ticks to be 2
    expect SimPitHpetClock.clock_advance_ns(advanced.clock, "5").reason to be "bad_ns"
    expect SimPitHpetClock.clock_set_alarm(advanced.clock, nothing).reason to be "bad_at"
    expect SimPitHpetClock.clock_set_source(advanced.clock, nothing).reason to be "bad_source"
    expect SimPitHpetClock.clock_set_source(advanced.clock, 5).reason to be "bad_source"
end

test "pit-hpet-clock: zeroed fields are repaired before any division"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    set hpet.period_fs to 0
    set hpet.tick_capacity to 0
    expect SimPitHpetClock.hpet_base_hz(hpet) to be 100000000
    expect SimPitHpetClock.hpet_period_ns(hpet) to be 10
    expect SimPitHpetClock.hpet_stats(hpet).tick_capacity to be HPET_COUNTER_SPAN
    set hpet to SimPitHpetClock.hpet_start(hpet)
    set advanced to SimPitHpetClock.hpet_advance_ns(hpet, 10)
    expect advanced.ok to be yes
    expect advanced.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect advanced.hpet.tick_capacity to be HPET_COUNTER_SPAN
    expect advanced.ticks to be 1

    set pit to SimPitHpetClock.pit_new(100)
    set pit.period_ns to 0
    set pit to SimPitHpetClock.pit_start(pit)
    set pit_advanced to SimPitHpetClock.pit_advance_ns(pit, 10000000)
    expect pit_advanced.ok to be yes
    expect pit_advanced.pit.period_ns to be 10000000
    expect pit_advanced.ticks to be 1
    expect SimPitHpetClock.pit_tick(pit_advanced.pit).ticks to be 2

    set source to SimPitHpetClock.tick_source_new(100)
    set source.period_ns to 0
    set source to SimPitHpetClock.tick_source_start(source)
    set ticked to SimPitHpetClock.tick_source_advance(source, 10000000)
    expect ticked.ok to be yes
    expect ticked.source.period_ns to be 10000000
    expect ticked.due to be 1
    expect SimPitHpetClock.tick_source_stats(ticked.source).period_ns to be 10000000
end

test "pit-hpet-clock: stopping the active source never rewinds time and keeps advancing"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set external to SimPitHpetClock.hpet_advance_ns(clock.hpet, 25000000)
    set clock.hpet to external.hpet
    expect SimPitHpetClock.clock_now_ns(clock) to be 25000000
    set clock.hpet to SimPitHpetClock.hpet_stop(clock.hpet)
    expect SimPitHpetClock.clock_now_ns(clock) to be 25000000
    expect SimPitHpetClock.clock_ticks(clock) to be 0

    set advanced to SimPitHpetClock.clock_advance_ns(clock, 5000000)
    expect advanced.ok to be yes
    expect advanced.nanoseconds to be 30000000
    expect advanced.nanoseconds > 25000000 to be yes
    expect advanced.clock.pit.elapsed_ns to be 30000000
    expect SimPitHpetClock.clock_now_ns(advanced.clock) to be 30000000
    expect SimPitHpetClock.clock_ticks(advanced.clock) to be 3
    set stats to SimPitHpetClock.clock_stats(advanced.clock)
    expect stats.nanoseconds to be 30000000
    expect stats.ticks to be 3
    expect stats.pit.ticks to be 3

    set resumed_hpet to SimPitHpetClock.hpet_start(advanced.clock.hpet)
    set resumed_clock to advanced.clock
    set resumed_clock.hpet to resumed_hpet
    set switched to SimPitHpetClock.clock_set_source(resumed_clock, "hpet")
    expect switched.ok to be yes
    expect SimPitHpetClock.clock_now_ns(switched.clock) to be 30000000
    expect SimPitHpetClock.clock_now_ns(switched.clock) < 30000000 to be no
    expect switched.clock.hpet.elapsed_fs to be 30000000000000
end

test "pit-hpet-clock: oversized advances are rejected without mutating state"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hu to SimPitHpetClock.hpet_advance_ns(hpet, MAX_ADVANCE_NS * 2)
    expect hu.ok to be no
    expect hu.reason to be "too_large"
    expect hu.hpet.elapsed_fs to be 0
    set hf to SimPitHpetClock.hpet_advance_fs(hpet, MAX_ADVANCE_FS * 2)
    expect hf.ok to be no
    expect hf.reason to be "too_large"
    expect hf.hpet.elapsed_fs to be 0

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pu to SimPitHpetClock.pit_advance_ns(pit, MAX_ADVANCE_NS * 2)
    expect pu.ok to be no
    expect pu.reason to be "too_large"
    expect pu.pit.elapsed_ns to be 0
    set full_pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set full_pit.elapsed_ns to MAX_ELAPSED_NS
    set rolled_pit to SimPitHpetClock.pit_advance_ns(full_pit, 1)
    expect rolled_pit.ok to be yes
    expect rolled_pit.pit.epochs to be 1
    expect rolled_pit.pit.elapsed_ns to be 1
    expect rolled_pit.nanoseconds to be MAX_ELAPSED_NS + 1
    expect rolled_pit.ticks > full_pit.ticks to be yes

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set tu to SimPitHpetClock.tick_source_advance(source, MAX_ADVANCE_NS * 2)
    expect tu.ok to be no
    expect tu.reason to be "too_large"
    expect tu.source.elapsed_ns to be 0

    set clock to SimPitHpetClock.clock_new()
    set cu to SimPitHpetClock.clock_advance_ns(clock, MAX_ADVANCE_NS * 2)
    expect cu.ok to be no
    expect cu.reason to be "too_large"
    expect SimPitHpetClock.clock_now_ns(cu.clock) to be 0
    set capped to SimPitHpetClock.clock_new()
    set capped.last_now_ns to MAX_ELAPSED_NS
    set rolled_clock to SimPitHpetClock.clock_advance_ns(capped, 1)
    expect rolled_clock.ok to be yes
    expect rolled_clock.nanoseconds to be MAX_ELAPSED_NS + 1
    expect SimPitHpetClock.clock_now_ns(rolled_clock.clock) to be MAX_ELAPSED_NS + 1
end

test "pit-hpet-clock: sub-nanosecond HPET periods clamp and source constructors validate"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new_with(500000, HPET_COUNTER_SPAN)
    expect SimPitHpetClock.hpet_period_ns(hpet) to be 1
    expect SimPitHpetClock.hpet_stats(hpet).period_ns to be 1
    set bad to SimPitHpetClock.clock_new_with("tsc")
    expect bad.source to be "hpet"
    expect bad.selections to be 0
    set empty to SimPitHpetClock.clock_new_with("")
    expect empty.source to be "hpet"
    expect empty.selections to be 0
    set resetable to SimPitHpetClock.clock_new_with("pit")
    expect resetable.source to be "pit"
    expect resetable.selections to be 1
    set reset to SimPitHpetClock.clock_reset(resetable)
    expect reset.selections to be 0
    expect SimPitHpetClock.clock_now_ns(reset) to be 0
end

test "pit-hpet-clock: clock_tick carries sub-nanosecond HPET remainders across ticks"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set clock.hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(2500000, HPET_COUNTER_SPAN))
    set one to SimPitHpetClock.clock_tick(clock)
    expect one.ok to be yes
    expect one.nanoseconds to be 2
    expect one.clock.tick_remainder_fs to be 500000
    set two to SimPitHpetClock.clock_tick(one.clock)
    expect two.nanoseconds to be 5
    expect two.clock.tick_remainder_fs to be 0
    set three to SimPitHpetClock.clock_tick(two.clock)
    expect three.nanoseconds to be 7
    set four to SimPitHpetClock.clock_tick(three.clock)
    expect four.nanoseconds to be 10
    expect SimPitHpetClock.clock_now_ns(four.clock) to be 10
    expect four.clock.hpet.elapsed_fs to be 10000000
    expect SimPitHpetClock.clock_stats(four.clock).hpet.total_ticks to be 4
    expect SimPitHpetClock.clock_tick(four.clock).nanoseconds to be 12

    set sub to SimPitHpetClock.clock_new()
    set sub.hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(500000, HPET_COUNTER_SPAN))
    set zero to SimPitHpetClock.clock_tick(sub)
    expect zero.ok to be yes
    expect zero.nanoseconds to be 0
    expect zero.clock.tick_remainder_fs to be 500000
    set half to SimPitHpetClock.clock_tick(zero.clock)
    expect half.nanoseconds to be 1
    expect half.clock.tick_remainder_fs to be 0
end

test "pit-hpet-clock: advancing with every source stopped is rejected without fake progress"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set clock.hpet to SimPitHpetClock.hpet_stop(clock.hpet)
    set clock.pit to SimPitHpetClock.pit_stop(clock.pit)
    set blocked to SimPitHpetClock.clock_advance_ns(clock, 1000000)
    expect blocked.ok to be no
    expect blocked.reason to be "stopped"
    expect blocked.nanoseconds to be 0
    expect blocked.ticks to be 0
    expect blocked.clock.advances to be 0
    expect blocked.clock.hpet.elapsed_fs to be 0
    expect blocked.clock.pit.elapsed_ns to be 0
    expect blocked.clock.last_now_ns to be 0
    expect SimPitHpetClock.clock_now_ns(blocked.clock) to be 0

    set advanced to SimPitHpetClock.clock_advance_ns(SimPitHpetClock.clock_new(), 25)
    set stopped to advanced.clock
    set stopped.hpet to SimPitHpetClock.hpet_stop(stopped.hpet)
    set stopped.pit to SimPitHpetClock.pit_stop(stopped.pit)
    set blocked_after to SimPitHpetClock.clock_advance_ns(stopped, 5000000)
    expect blocked_after.ok to be no
    expect blocked_after.reason to be "stopped"
    expect SimPitHpetClock.clock_now_ns(blocked_after.clock) to be 25
    expect blocked_after.clock.advances to be 1
    expect blocked_after.clock.hpet.elapsed_fs to be advanced.clock.hpet.elapsed_fs
    expect blocked_after.clock.pit.elapsed_ns to be 25
    set ticked to SimPitHpetClock.clock_tick(stopped)
    expect ticked.ok to be no
    expect ticked.reason to be "stopped"
end

test "pit-hpet-clock: clock rolls HPET fractional caps without committing stale time"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set near_cap to MAX_ELAPSED_FS - 500000
    set clock_hpet to clock.hpet
    set clock_hpet.elapsed_fs to near_cap
    set clock.hpet to clock_hpet
    set before_ns to floor(near_cap / FS_PER_NS)
    set result to SimPitHpetClock.clock_advance_ns(clock, 1)
    expect result.ok to be yes
    expect result.nanoseconds to be before_ns + 1
    expect result.clock.hpet.epochs to be 1
    expect result.clock.hpet.elapsed_fs to be 500000
    expect result.clock.pit.elapsed_ns to be 1
    expect result.clock.advances to be 1
    expect result.clock.last_now_ns to be before_ns + 1
    expect SimPitHpetClock.clock_now_ns(result.clock) to be before_ns + 1

    set zero_ok to SimPitHpetClock.clock_advance_ns(clock, 0)
    expect zero_ok.ok to be yes
    expect zero_ok.clock.hpet.elapsed_fs to be near_cap
    expect zero_ok.clock.hpet.epochs to be 0
end

test "pit-hpet-clock: clock_set_source rolls a saturated rebase and keeps time monotonic"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set clock.source to "pit"
    set clock_pit to clock.pit
    set clock_pit.elapsed_ns to MAX_ELAPSED_NS
    set clock.pit to clock_pit
    set near_cap to MAX_ELAPSED_FS - 500000
    set clock_hpet to clock.hpet
    set clock_hpet.elapsed_fs to near_cap
    set clock.hpet to clock_hpet
    set switched to SimPitHpetClock.clock_set_source(clock, "hpet")
    expect switched.ok to be yes
    expect switched.reason to be "ok"
    expect switched.clock.source to be "hpet"
    expect switched.clock.selections to be 1
    expect switched.rebased_ns to be 1
    expect switched.clock.hpet.epochs to be 1
    expect switched.clock.hpet.elapsed_fs to be 500000
    expect switched.clock.pit.elapsed_ns to be MAX_ELAPSED_NS
    expect SimPitHpetClock.clock_now_ns(switched.clock) to be MAX_ELAPSED_NS
end

test "pit-hpet-clock: clock_new_with validates source selection and tick source lifecycle"
    import SimPitHpetClock
    set defaulted to SimPitHpetClock.clock_new_with("bogus")
    expect defaulted.source to be "hpet"
    expect defaulted.selections to be 0
    expect SimPitHpetClock.clock_best_source(defaulted) to be "hpet"
    set pit_clock to SimPitHpetClock.clock_new_with("pit")
    expect pit_clock.source to be "pit"
    expect pit_clock.selections to be 1
    expect SimPitHpetClock.clock_source_now_ns(pit_clock) to be 0
    set stopped_clock to defaulted
    set stopped_clock.hpet to SimPitHpetClock.hpet_stop(defaulted.hpet)
    set stopped_clock.pit to SimPitHpetClock.pit_stop(defaulted.pit)
    expect SimPitHpetClock.clock_best_source(stopped_clock) to be "none"

    set source to SimPitHpetClock.tick_source_new(1000)
    expect source.kind to be "tick_source"
    expect source.hz to be 1000
    expect source.period_ns to be 1000000
    expect source.running to be no
    set source to SimPitHpetClock.tick_source_start(source)
    set advanced to SimPitHpetClock.tick_source_advance(source, 2500000)
    expect advanced.ok to be yes
    expect advanced.due to be 2
    expect advanced.ticks to be 2
    expect advanced.nanoseconds to be 2500000
    set read to SimPitHpetClock.tick_source_read(advanced.source)
    expect read.reads to be 1
    expect read.ticks to be 2
    set stats to SimPitHpetClock.tick_source_stats(read.source)
    expect stats.period_ns to be 1000000
    expect stats.advances to be 1
    set stopped_source to SimPitHpetClock.tick_source_stop(read.source)
    set blocked to SimPitHpetClock.tick_source_advance(stopped_source, 1000000)
    expect blocked.ok to be yes
    expect blocked.reason to be "stopped"
    expect blocked.ticks to be 2
    set reset_source to SimPitHpetClock.tick_source_reset(blocked.source)
    expect reset_source.elapsed_ns to be 0
    expect reset_source.ticks to be 0
    expect reset_source.advances to be 0
end

test "pit-hpet-clock: read paths and clock reset keep counters coherent"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set advanced to SimPitHpetClock.hpet_advance_ns(hpet, 25)
    expect advanced.hpet.advances to be 1
    set hpet_read to SimPitHpetClock.hpet_read(advanced.hpet)
    expect hpet_read.ok to be yes
    expect hpet_read.hpet.reads to be 1
    expect hpet_read.ticks to be 2
    expect hpet_read.nanoseconds to be 25

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(1000))
    set pit_adv to SimPitHpetClock.pit_advance_ns(pit, 2500000)
    expect pit_adv.ticks to be 2
    set pit_read to SimPitHpetClock.pit_read(pit_adv.pit)
    expect pit_read.pit.reads to be 1
    expect pit_read.period_ns to be 1000000

    set clock to SimPitHpetClock.clock_new()
    set clock_adv to SimPitHpetClock.clock_advance_ns(clock, 15)
    expect clock_adv.ok to be yes
    set clock_read to SimPitHpetClock.clock_read(clock_adv.clock)
    expect clock_read.source to be "hpet"
    expect clock_read.nanoseconds to be 15
    expect clock_read.reads to be 1
    set reset to SimPitHpetClock.clock_reset(clock_read.clock)
    expect reset.last_now_ns to be 0
    expect reset.hpet.elapsed_fs to be 0
    expect reset.pit.elapsed_ns to be 0
    expect length(reset.alarms) to be 0
    expect reset.advances to be 0
    expect reset.reads to be 0
end

test "pit-hpet-clock: failed PIT advance never commits HPET progress"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set clock_pit to clock.pit
    set clock_pit.elapsed_ns to MAX_ELAPSED_NS
    set clock.pit to clock_pit
    set hpet_before to clock.hpet.elapsed_fs
    set ticks_before to clock.hpet.total_ticks
    set advances_before to clock.hpet.advances
    set failed to SimPitHpetClock.clock_advance_ns(clock, 1)
    expect failed.ok to be no
    expect failed.reason to be "too_large"
    expect failed.clock.hpet.elapsed_fs to be hpet_before
    expect failed.clock.hpet.total_ticks to be ticks_before
    expect failed.clock.hpet.advances to be advances_before
    expect failed.clock.pit.elapsed_ns to be MAX_ELAPSED_NS
    expect failed.clock.pit.advances to be 0
    expect failed.clock.advances to be 0
    expect SimPitHpetClock.clock_now_ns(failed.clock) to be MAX_ELAPSED_NS
end

test "pit-hpet-clock: malformed clock and source receivers return typed failures"
    import SimPitHpetClock
    expect SimPitHpetClock.hpet_advance_ns(nothing, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_ns([], 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_fs(nothing, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_set_alarm(nothing, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_set_alarm(5, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.pit_advance_ns(nothing, 1).reason to be "bad_pit"
    expect SimPitHpetClock.pit_advance_ns("pit", 1).reason to be "bad_pit"
    expect SimPitHpetClock.pit_set_alarm(nothing, 1).reason to be "bad_pit"
    expect SimPitHpetClock.clock_advance_ns(nothing, 1).reason to be "bad_clock"
    expect SimPitHpetClock.clock_advance_ns(5, 1).reason to be "bad_clock"
    expect SimPitHpetClock.clock_tick(nothing).reason to be "bad_clock"
    expect SimPitHpetClock.clock_set_source(nothing, "pit").reason to be "bad_clock"
    expect SimPitHpetClock.clock_set_alarm(nothing, 1).reason to be "bad_clock"
    expect SimPitHpetClock.clock_read(nothing).reason to be "bad_clock"
    expect SimPitHpetClock.clock_source_now_ns(nothing) to be 0
    expect SimPitHpetClock.clock_ticks(nothing) to be 0
    expect SimPitHpetClock.clock_now_ns(nothing) to be 0
    expect SimPitHpetClock.clock_stats(nothing).reason to be "bad_clock"
    expect SimPitHpetClock.hpet_now_ns(nothing) to be 0
    expect SimPitHpetClock.hpet_now_us(nothing) to be 0
    expect SimPitHpetClock.hpet_now_ms(nothing) to be 0
    expect SimPitHpetClock.hpet_seconds(nothing) to be 0
    expect SimPitHpetClock.hpet_counter(nothing) to be 0
    expect SimPitHpetClock.hpet_period_ns(nothing) to be 0
    expect SimPitHpetClock.hpet_period_fs(nothing) to be DEFAULT_HPET_PERIOD_FS
    expect SimPitHpetClock.hpet_base_hz(nothing) to be 0
    expect SimPitHpetClock.hpet_stats(nothing).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_read(nothing).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_pending_alarms(nothing) to be 0
    expect SimPitHpetClock.pit_now_ns(nothing) to be 0
    expect SimPitHpetClock.pit_now_us(nothing) to be 0
    expect SimPitHpetClock.pit_now_ms(nothing) to be 0
    expect SimPitHpetClock.pit_seconds(nothing) to be 0
    expect SimPitHpetClock.pit_ticks(nothing) to be 0
    expect SimPitHpetClock.pit_stats(nothing).reason to be "bad_pit"
    expect SimPitHpetClock.pit_read(nothing).reason to be "bad_pit"
    expect SimPitHpetClock.pit_pending_alarms(nothing) to be 0
    expect SimPitHpetClock.tick_source_advance(nothing, 1).reason to be "bad_source"
    expect SimPitHpetClock.tick_source_advance([], 1).reason to be "bad_source"
    expect SimPitHpetClock.tick_source_tick(nothing).reason to be "bad_source"
    expect SimPitHpetClock.tick_source_now_ns(nothing) to be 0
    expect SimPitHpetClock.tick_source_now_us(nothing) to be 0
    expect SimPitHpetClock.tick_source_now_ms(nothing) to be 0
    expect SimPitHpetClock.tick_source_now_s(nothing) to be 0
    expect SimPitHpetClock.tick_source_ticks(nothing) to be 0
    expect SimPitHpetClock.tick_source_period_ns(nothing) to be 0
    expect SimPitHpetClock.tick_source_read(nothing).reason to be "bad_source"
    expect SimPitHpetClock.tick_source_stats(nothing).reason to be "bad_source"
    expect SimPitHpetClock.tick_source_reset(nothing) to be nothing
end

test "pit-hpet-clock: clock_tick follows the running fallback cadence"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set clock.hpet to SimPitHpetClock.hpet_stop(clock.hpet)
    set ticked to SimPitHpetClock.clock_tick(clock)
    expect ticked.ok to be yes
    expect ticked.nanoseconds to be 10000000
    expect ticked.ticks to be 1
    expect ticked.clock.hpet.elapsed_fs to be 0
    expect ticked.clock.pit.elapsed_ns to be 10000000
    expect SimPitHpetClock.clock_ticks(ticked.clock) to be 1

    set pit_clock to SimPitHpetClock.clock_new_with("pit")
    set pit_clock.pit to SimPitHpetClock.pit_stop(pit_clock.pit)
    set fallback to SimPitHpetClock.clock_tick(pit_clock)
    expect fallback.ok to be yes
    expect fallback.nanoseconds to be 10
    expect fallback.ticks to be 1
    expect fallback.clock.pit.elapsed_ns to be 0
    expect fallback.clock.hpet.elapsed_fs to be 10000000
    expect SimPitHpetClock.clock_ticks(fallback.clock) to be 1
end

test "pit-hpet-clock: injected already-fired alarms are pruned without refiring"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.alarms to push([], {at: 100, fired: yes})
    expect SimPitHpetClock.hpet_pending_alarms(hpet) to be 0
    set early to SimPitHpetClock.hpet_advance_ns(hpet, 10)
    expect early.fires to be 0
    expect early.hpet.alarm_hits to be 0
    expect SimPitHpetClock.hpet_pending_alarms(early.hpet) to be 0
    set later to SimPitHpetClock.hpet_advance_ns(early.hpet, 90)
    expect later.fires to be 0
    expect later.hpet.alarm_hits to be 0
    expect SimPitHpetClock.hpet_pending_alarms(later.hpet) to be 0

    set mixed to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set mixed.alarms to push([], {at: 5, fired: yes})
    set mixed.alarms to push(mixed.alarms, {at: 10, fired: no})
    set mixed_fired to SimPitHpetClock.hpet_advance_ns(mixed, 10)
    expect mixed_fired.fires to be 1
    expect mixed_fired.hpet.alarm_hits to be 1
    expect mixed_fired.hpet.last_alarm to be 10
    expect SimPitHpetClock.hpet_pending_alarms(mixed_fired.hpet) to be 0

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.alarms to push([], {at: 10000000, fired: yes})
    set pit_fired to SimPitHpetClock.pit_advance_ns(pit, 10000000)
    expect pit_fired.fires to be 1
    expect pit_fired.pit.alarm_hits to be 0
    expect SimPitHpetClock.pit_pending_alarms(pit_fired.pit) to be 0

    set clock to SimPitHpetClock.clock_new()
    set clock.alarms to push([], {at: 20, fired: yes})
    set clock_fired to SimPitHpetClock.clock_advance_ns(clock, 20)
    expect clock_fired.fires to be 0
    expect clock_fired.clock.alarm_hits to be 0
    expect SimPitHpetClock.clock_pending_alarms(clock_fired.clock) to be 0
end

test "pit-hpet-clock: alarm deadlines are capped at the elapsed-time ceiling"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_over to SimPitHpetClock.hpet_set_alarm(hpet, MAX_ELAPSED_NS + 1)
    expect hpet_over.ok to be no
    expect hpet_over.reason to be "too_large"
    expect SimPitHpetClock.hpet_pending_alarms(hpet_over.hpet) to be 0
    set hpet_edge to SimPitHpetClock.hpet_set_alarm(hpet, MAX_ELAPSED_NS)
    expect hpet_edge.ok to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_over to SimPitHpetClock.pit_set_alarm(pit, MAX_ELAPSED_NS + 1)
    expect pit_over.ok to be no
    expect pit_over.reason to be "too_large"
    expect SimPitHpetClock.pit_pending_alarms(pit_over.pit) to be 0

    set clock to SimPitHpetClock.clock_new()
    set clock_over to SimPitHpetClock.clock_set_alarm(clock, MAX_ELAPSED_NS + 1)
    expect clock_over.ok to be no
    expect clock_over.reason to be "too_large"
    expect SimPitHpetClock.clock_pending_alarms(clock_over.clock) to be 0
    set clock_edge to SimPitHpetClock.clock_set_alarm(clock, MAX_ELAPSED_NS)
    expect clock_edge.ok to be yes
end

test "pit-hpet-clock: oversized finite numerics are rejected without crashing"
    import SimPitHpetClock
    set huge to 1e308
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_ns(hpet, huge).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_fs(hpet, huge).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_ns(hpet, -huge).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_set_alarm(hpet, huge).reason to be "bad_at"
    expect SimPitHpetClock.hpet_new_with(huge, 8).period_fs to be DEFAULT_HPET_PERIOD_FS

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_advance_ns(pit, huge).reason to be "bad_ns"
    expect SimPitHpetClock.pit_set_alarm(pit, huge).reason to be "bad_at"
    expect SimPitHpetClock.pit_new(huge).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.tick_source_new(huge).hz to be DEFAULT_TICK_HZ

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    expect SimPitHpetClock.tick_source_advance(source, huge).reason to be "bad_ns"

    set clock to SimPitHpetClock.clock_new()
    expect SimPitHpetClock.clock_advance_ns(clock, huge).reason to be "bad_ns"
    expect SimPitHpetClock.clock_set_alarm(clock, huge).reason to be "bad_at"
end

test "pit-hpet-clock: HPET construction and repair bound periods and capacities"
    import SimPitHpetClock
    expect SimPitHpetClock.hpet_new_with(MAX_PERIOD_FS * 2, 8).period_fs to be DEFAULT_HPET_PERIOD_FS
    expect SimPitHpetClock.hpet_new_with(DEFAULT_HPET_PERIOD_FS, MAX_TICK_CAPACITY * 2).tick_capacity to be HPET_COUNTER_SPAN
    expect SimPitHpetClock.hpet_new_with(MAX_PERIOD_FS, 8).period_fs to be MAX_PERIOD_FS

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.period_fs to MAX_PERIOD_FS * 2
    set ticked to SimPitHpetClock.hpet_tick_once(hpet)
    expect ticked.ok to be yes
    expect ticked.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect ticked.hpet.elapsed_fs to be DEFAULT_HPET_PERIOD_FS

    set clock to SimPitHpetClock.clock_new()
    set clock_hpet to clock.hpet
    set clock_hpet.period_fs to MAX_PERIOD_FS * 2
    set clock.hpet to clock_hpet
    set clock_ticked to SimPitHpetClock.clock_tick(clock)
    expect clock_ticked.ok to be yes
    expect clock_ticked.clock.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
end

test "pit-hpet-clock: HPET total ticks never rewind when the period grows"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(DEFAULT_HPET_PERIOD_FS, 8))
    set first to SimPitHpetClock.hpet_advance_ns(hpet, 100)
    expect first.ticks to be 10
    expect first.hpet.counter to be 2
    expect first.hpet.wraps to be 1

    set slow to first.hpet
    set slow.period_fs to 100000000
    set second to SimPitHpetClock.hpet_advance_ns(slow, 100)
    expect second.ticks to be 10
    expect second.hpet.total_ticks to be 10
    expect second.hpet.counter to be 2
    expect second.hpet.wraps to be 1
    expect second.nanoseconds to be 200

    set fast_again to second.hpet
    set fast_again.period_fs to DEFAULT_HPET_PERIOD_FS
    set third to SimPitHpetClock.hpet_advance_ns(fast_again, 1)
    expect third.ticks to be 20
    expect third.ticks > second.ticks to be yes
    expect third.hpet.total_ticks to be 20
end

test "pit-hpet-clock: large source skew is rebased in bounded chunks"
    import SimPitHpetClock
    set big to 2500000000000
    set clock to SimPitHpetClock.clock_new()
    set clock_hpet to clock.hpet
    set clock_hpet.elapsed_fs to big * FS_PER_NS
    set clock.hpet to clock_hpet
    expect SimPitHpetClock.clock_now_ns(clock) to be big

    set switched to SimPitHpetClock.clock_set_source(clock, "pit")
    expect switched.ok to be yes
    expect switched.rebased_ns to be big
    expect switched.clock.pit.elapsed_ns to be big
    expect switched.clock.pit.running to be yes
    expect SimPitHpetClock.clock_now_ns(switched.clock) to be big

    set pit_clock to SimPitHpetClock.clock_new()
    set pit_clock.source to "pit"
    set pit_state to pit_clock.pit
    set pit_state.elapsed_ns to big
    set pit_clock.pit to pit_state
    expect SimPitHpetClock.clock_now_ns(pit_clock) to be big
    set switched_back to SimPitHpetClock.clock_set_source(pit_clock, "hpet")
    expect switched_back.ok to be yes
    expect switched_back.rebased_ns to be big
    expect switched_back.clock.hpet.elapsed_fs to be big * FS_PER_NS
    expect SimPitHpetClock.clock_now_ns(switched_back.clock) to be big

    set skew to SimPitHpetClock.clock_new()
    set skew.last_now_ns to big
    set advanced to SimPitHpetClock.clock_advance_ns(skew, 7)
    expect advanced.ok to be yes
    expect advanced.nanoseconds to be big + 7
    expect advanced.clock.hpet.elapsed_fs to be (big + 7) * FS_PER_NS
end

test "pit-hpet-clock: chunked advances are transactional on mid-loop failure"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set seeded to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ADVANCE_NS * 5)
    expect seeded.ok to be yes
    expect seeded.hpet.elapsed_fs to be MAX_ADVANCE_NS * 5 * FS_PER_NS
    set hpet_snapshot to seeded.hpet
    set hpet_ticks to seeded.ticks
    set hpet_failed to SimPitHpetClock.hpet_advance_ns_chunked(hpet_snapshot, MAX_ADVANCE_NS * 5)
    expect hpet_failed.ok to be no
    expect hpet_failed.reason to be "too_large"
    expect hpet_failed.hpet.elapsed_fs to be MAX_ADVANCE_NS * 5 * FS_PER_NS
    expect hpet_failed.hpet.total_ticks to be hpet_ticks
    expect hpet_failed.ticks to be hpet_ticks
    expect hpet_snapshot.elapsed_fs to be MAX_ADVANCE_NS * 5 * FS_PER_NS
    expect hpet_snapshot.total_ticks to be hpet_ticks

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_seeded to SimPitHpetClock.pit_advance_ns_chunked(pit, MAX_ADVANCE_NS * 5)
    expect pit_seeded.ok to be yes
    expect pit_seeded.pit.elapsed_ns to be MAX_ADVANCE_NS * 5
    set pit_snapshot to pit_seeded.pit
    set pit_ticks to pit_seeded.ticks
    set pit_failed to SimPitHpetClock.pit_advance_ns_chunked(pit_snapshot, MAX_ADVANCE_NS * 5)
    expect pit_failed.ok to be no
    expect pit_failed.reason to be "too_large"
    expect pit_failed.pit.elapsed_ns to be MAX_ADVANCE_NS * 5
    expect pit_failed.pit.ticks to be pit_ticks
    expect pit_failed.ticks to be pit_ticks
    expect pit_snapshot.elapsed_ns to be MAX_ADVANCE_NS * 5
    expect pit_snapshot.ticks to be pit_ticks

    expect floor(MAX_ELAPSED_NS / MAX_ADVANCE_NS) + 1 to be 10
end

test "pit-hpet-clock: chunked advances stay bounded for oversized requests"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set huge to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ELAPSED_NS + MAX_ADVANCE_NS)
    expect huge.ok to be no
    expect huge.reason to be "too_large"
    expect huge.hpet.elapsed_fs to be 0
    expect hpet.elapsed_fs to be 0

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set huge_pit to SimPitHpetClock.pit_advance_ns_chunked(pit, MAX_ELAPSED_NS + MAX_ADVANCE_NS)
    expect huge_pit.ok to be no
    expect huge_pit.reason to be "too_large"
    expect huge_pit.pit.elapsed_ns to be 0
    expect pit.elapsed_ns to be 0
end

test "pit-hpet-clock: PIT total ticks never rewind when the period grows"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set first to SimPitHpetClock.pit_advance_ns(pit, 100000000)
    expect first.ticks to be 10
    set slow to first.pit
    set slow.period_ns to 1000000000
    set second to SimPitHpetClock.pit_advance_ns(slow, 0)
    expect second.ok to be yes
    expect second.ticks to be 10
    expect second.pit.ticks to be 10
    expect second.fires to be 0
    set third to SimPitHpetClock.pit_advance_ns(second.pit, 1000000000)
    expect third.ticks to be 10
    expect third.pit.ticks to be 10
    set fast_again to third.pit
    set fast_again.period_ns to 10000000
    set fourth to SimPitHpetClock.pit_advance_ns(fast_again, 1000000)
    expect fourth.ticks > third.ticks to be yes
    expect fourth.pit.ticks to be fourth.ticks
end

test "pit-hpet-clock: tick source total ticks never rewind when the period grows"
    import SimPitHpetClock
    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set first to SimPitHpetClock.tick_source_advance(source, 100000000)
    expect first.ticks to be 10
    set slow to first.source
    set slow.period_ns to 1000000000
    set second to SimPitHpetClock.tick_source_advance(slow, 0)
    expect second.ok to be yes
    expect second.ticks to be 10
    expect second.source.ticks to be 10
    expect second.due to be 0
    set third to SimPitHpetClock.tick_source_advance(second.source, 1000000000)
    expect third.ticks to be 10
    expect third.source.ticks to be 10
    set fast_again to third.source
    set fast_again.period_ns to 10000000
    set fourth to SimPitHpetClock.tick_source_advance(fast_again, 1000000)
    expect fourth.ticks > third.ticks to be yes
    expect fourth.source.ticks to be fourth.ticks
end

test "pit-hpet-clock: malformed mutator receivers pass through without crashing"
    import SimPitHpetClock
    expect SimPitHpetClock.hpet_start(nothing) to be nothing
    expect SimPitHpetClock.hpet_start(5) to be 5
    expect SimPitHpetClock.hpet_stop(nothing) to be nothing
    expect SimPitHpetClock.hpet_stop("hpet") to be "hpet"
    expect SimPitHpetClock.hpet_reset(nothing) to be nothing
    expect SimPitHpetClock.hpet_reset(5) to be 5
    expect SimPitHpetClock.pit_start(nothing) to be nothing
    expect SimPitHpetClock.pit_start(5) to be 5
    expect SimPitHpetClock.pit_stop(nothing) to be nothing
    expect SimPitHpetClock.pit_stop("pit") to be "pit"
    expect SimPitHpetClock.pit_reset(nothing) to be nothing
    expect SimPitHpetClock.pit_reset(5) to be 5
    expect SimPitHpetClock.tick_source_start(nothing) to be nothing
    expect SimPitHpetClock.tick_source_start("source") to be "source"
    expect SimPitHpetClock.tick_source_stop(nothing) to be nothing
    expect SimPitHpetClock.tick_source_stop(5) to be 5
    expect SimPitHpetClock.clock_reset(nothing) to be nothing
    expect SimPitHpetClock.clock_reset(5) to be 5
end

test "pit-hpet-clock: fired alarms do not block rearming and clock writes are counted"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set i to 0
    while i < MAX_ALARMS
        set hpet.alarms to push(hpet.alarms, {at: 1000000000 + i, fired: yes})
        set i to i + 1
    end
    expect length(hpet.alarms) to be MAX_ALARMS
    set armed to SimPitHpetClock.hpet_set_alarm(hpet, 1000000000)
    expect armed.ok to be yes
    expect armed.index to be MAX_ALARMS
    expect SimPitHpetClock.hpet_pending_alarms(armed.hpet) to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p to 0
    while p < MAX_ALARMS
        set pit.alarms to push(pit.alarms, {at: 1000000000 + p, fired: yes})
        set p to p + 1
    end
    set pit_armed to SimPitHpetClock.pit_set_alarm(pit, 1000000000)
    expect pit_armed.ok to be yes
    expect pit_armed.index to be MAX_ALARMS

    set clock to SimPitHpetClock.clock_new()
    expect clock.writes to be 0
    set clock_armed to SimPitHpetClock.clock_set_alarm(clock, 1000000000)
    expect clock_armed.ok to be yes
    expect clock_armed.clock.writes to be 1
end

test "pit-hpet-clock: numeric guard helpers reject non-finite, fractional and out-of-range values"
    import SimPitHpetClock
    expect SimPitHpetClock.is_integer_value(0) to be yes
    expect SimPitHpetClock.is_integer_value(MAX_ELAPSED_FS) to be yes
    expect SimPitHpetClock.is_integer_value(-MAX_ELAPSED_FS) to be yes
    expect SimPitHpetClock.is_integer_value(MAX_ELAPSED_FS * 2) to be no
    expect SimPitHpetClock.is_integer_value(-MAX_ELAPSED_FS * 2) to be no
    expect SimPitHpetClock.is_integer_value(1.5) to be no
    expect SimPitHpetClock.is_integer_value(nothing) to be no
    expect SimPitHpetClock.is_integer_value("5") to be no

    expect SimPitHpetClock.safe_positive(5, 9) to be 5
    expect SimPitHpetClock.safe_positive(0, 9) to be 9
    expect SimPitHpetClock.safe_positive(-1, 9) to be 9
    expect SimPitHpetClock.safe_positive(1.5, 9) to be 9
    expect SimPitHpetClock.safe_positive(nothing, 9) to be 9
    expect SimPitHpetClock.clamp_positive(7, 9) to be 7
    expect SimPitHpetClock.clamp_positive(0, 9) to be 9

    expect SimPitHpetClock.clamp_bounded(5, 9, 10) to be 5
    expect SimPitHpetClock.clamp_bounded(10, 9, 10) to be 10
    expect SimPitHpetClock.clamp_bounded(11, 9, 10) to be 9
    expect SimPitHpetClock.clamp_bounded(0, 9, 10) to be 9
    expect SimPitHpetClock.clamp_bounded("wide", 9, 10) to be 9
end

test "pit-hpet-clock: hpet_sync repairs zero fields and never rewinds total ticks"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new_with(DEFAULT_HPET_PERIOD_FS, 8)
    set hpet.period_fs to 0
    set hpet.tick_capacity to 0
    set hpet.elapsed_fs to 30 * FS_PER_NS
    set hpet.total_ticks to 0
    set synced to SimPitHpetClock.hpet_sync(hpet)
    expect synced.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect synced.tick_capacity to be HPET_COUNTER_SPAN
    expect synced.total_ticks to be 3
    expect synced.counter to be 3
    expect synced.wraps to be 0

    set synced.elapsed_fs to 25 * FS_PER_NS
    set behind to SimPitHpetClock.hpet_sync(synced)
    expect behind.total_ticks to be 3
    expect behind.counter to be 3

    set behind.total_ticks to -5
    set repaired to SimPitHpetClock.hpet_sync(behind)
    expect repaired.total_ticks to be 2
    expect repaired.counter to be 2
    expect repaired.wraps to be 0
end

test "pit-hpet-clock: hpet_fire_alarms only consumes due entries and keeps future deadlines"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.elapsed_fs to 30 * FS_PER_NS
    set hpet.alarms to [{at: 10, fired: no}, {at: 25, fired: no}, {at: 40, fired: no}, {at: 5, fired: yes}]
    set fired to SimPitHpetClock.hpet_fire_alarms(hpet)
    expect fired.alarm_hits to be 2
    expect fired.last_alarm to be 25
    expect length(fired.alarms) to be 1
    expect fired.alarms[0].at to be 40
    expect SimPitHpetClock.hpet_pending_alarms(fired) to be 1

    set again to SimPitHpetClock.hpet_fire_alarms(fired)
    expect again.alarm_hits to be 2
    expect again.last_alarm to be 25

    set idle to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set idle.alarms to [{at: 50, fired: no}]
    set idle_fired to SimPitHpetClock.hpet_fire_alarms(idle)
    expect idle_fired.alarm_hits to be 0
    expect idle_fired.last_alarm to be -1
end

test "pit-hpet-clock: pit_fire_alarms handles exact deadlines and stale fired entries"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.elapsed_ns to 20000000
    set pit.alarms to [{at: 10000000, fired: no}, {at: 20000000, fired: no}, {at: 20000001, fired: no}, {at: 5000000, fired: yes}]
    set fired to SimPitHpetClock.pit_fire_alarms(pit)
    expect fired.alarm_hits to be 2
    expect fired.last_alarm to be 20000000
    expect length(fired.alarms) to be 1
    expect fired.alarms[0].at to be 20000001
    expect SimPitHpetClock.pit_pending_alarms(fired) to be 1

    set idle to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set idle.alarms to [{at: 1, fired: no}]
    set idle_fired to SimPitHpetClock.pit_fire_alarms(idle)
    expect idle_fired.alarm_hits to be 0
    expect idle_fired.last_alarm to be -1
end

test "pit-hpet-clock: constructor aliases build independent fresh sources"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.new_hpet()
    expect hpet.kind to be "hpet"
    expect hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect hpet.running to be no
    set pit to SimPitHpetClock.new_pit(1000)
    expect pit.kind to be "pit"
    expect pit.hz to be 1000
    expect pit.period_ns to be 1000000
    expect pit.running to be no
    set source to SimPitHpetClock.new_tick_source(1000)
    expect source.kind to be "tick_source"
    expect source.hz to be 1000
    expect source.period_ns to be 1000000
    expect source.running to be no
end

test "pit-hpet-clock: copy helpers preserve state without aliasing the original"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set advanced to SimPitHpetClock.hpet_advance_ns(hpet, 25)
    set hpet_copy to SimPitHpetClock.hpet_copy(advanced.hpet)
    expect hpet_copy.elapsed_fs to be advanced.hpet.elapsed_fs
    expect hpet_copy.total_ticks to be advanced.hpet.total_ticks
    expect hpet_copy.advances to be advanced.hpet.advances
    expect hpet_copy.timers to be HPET_TIMER_COUNT
    set hpet_copy.period_fs to DEFAULT_HPET_PERIOD_FS * 2
    expect advanced.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_advanced to SimPitHpetClock.pit_advance_ns(pit, 25000000)
    set pit_copy to SimPitHpetClock.pit_copy(pit_advanced.pit)
    expect pit_copy.elapsed_ns to be pit_advanced.pit.elapsed_ns
    expect pit_copy.ticks to be pit_advanced.pit.ticks
    expect pit_copy.advances to be pit_advanced.pit.advances
    set pit_copy.period_ns to 1000000000
    expect pit_advanced.pit.period_ns to be 10000000
end

test "pit-hpet-clock: clock_effective_source picks the running fallback and tolerates unknown labels"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    expect SimPitHpetClock.clock_effective_source(clock) to be "hpet"
    set clock.hpet to SimPitHpetClock.hpet_stop(clock.hpet)
    expect SimPitHpetClock.clock_effective_source(clock) to be "pit"
    set clock.pit to SimPitHpetClock.pit_stop(clock.pit)
    expect SimPitHpetClock.clock_effective_source(clock) to be "hpet"

    set pit_clock to SimPitHpetClock.clock_new_with("pit")
    expect SimPitHpetClock.clock_effective_source(pit_clock) to be "pit"
    set pit_clock.pit to SimPitHpetClock.pit_stop(pit_clock.pit)
    expect SimPitHpetClock.clock_effective_source(pit_clock) to be "hpet"
    set pit_clock.hpet to SimPitHpetClock.hpet_stop(pit_clock.hpet)
    expect SimPitHpetClock.clock_effective_source(pit_clock) to be "pit"

    set odd to SimPitHpetClock.clock_new()
    set odd.source to "bogus"
    set odd.hpet to SimPitHpetClock.hpet_stop(odd.hpet)
    expect SimPitHpetClock.clock_effective_source(odd) to be "pit"
end

test "pit-hpet-clock: clock_peak_now_ns is read-only and never rewinds past the last reading"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set hpet to SimPitHpetClock.hpet_advance_ns(clock.hpet, 25)
    set clock.hpet to hpet.hpet
    set clock.last_now_ns to 20
    expect SimPitHpetClock.clock_peak_now_ns(clock) to be 25
    expect clock.last_now_ns to be 20
    set clock.last_now_ns to 30
    expect SimPitHpetClock.clock_peak_now_ns(clock) to be 30
    expect clock.last_now_ns to be 30
    expect SimPitHpetClock.clock_peak_now_ns(nothing) to be 0
end

test "pit-hpet-clock: clock_fire_alarms consumes due alarms and prunes stale fired entries"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    set hpet to SimPitHpetClock.hpet_advance_ns(clock.hpet, 20)
    set clock.hpet to hpet.hpet
    set clock.last_now_ns to 20
    set clock.alarms to [{at: 5, fired: yes}, {at: 10, fired: no}, {at: 20, fired: no}, {at: 21, fired: no}]
    set fired to SimPitHpetClock.clock_fire_alarms(clock)
    expect fired.alarm_hits to be 2
    expect fired.last_alarm to be 20
    expect length(fired.alarms) to be 1
    expect fired.alarms[0].at to be 21
    expect fired.last_now_ns to be 20

    set idle to SimPitHpetClock.clock_new()
    set idle.alarms to [{at: 5, fired: no}]
    set idle_fired to SimPitHpetClock.clock_fire_alarms(idle)
    expect idle_fired.alarm_hits to be 0
    expect idle_fired.last_alarm to be -1
    expect SimPitHpetClock.clock_pending_alarms(idle_fired) to be 1
end

test "pit-hpet-clock: malformed receivers are rejected by every exported helper"
    import SimPitHpetClock
    expect SimPitHpetClock.hpet_sync(nothing) to be nothing
    expect SimPitHpetClock.hpet_sync(5) to be 5
    expect SimPitHpetClock.hpet_fire_alarms(nothing) to be nothing
    expect SimPitHpetClock.hpet_fire_alarms("hpet") to be "hpet"
    expect SimPitHpetClock.hpet_tick_once(nothing).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_tick_once(5).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_copy(nothing) to be nothing
    expect SimPitHpetClock.hpet_copy([]) to be []

    expect SimPitHpetClock.pit_fire_alarms(nothing) to be nothing
    expect SimPitHpetClock.pit_fire_alarms(5) to be 5
    expect SimPitHpetClock.pit_tick(nothing).reason to be "bad_pit"
    expect SimPitHpetClock.pit_tick("pit").reason to be "bad_pit"
    expect SimPitHpetClock.pit_copy(nothing) to be nothing
    expect SimPitHpetClock.pit_copy("pit") to be "pit"

    expect SimPitHpetClock.clock_effective_source(nothing) to be "none"
    expect SimPitHpetClock.clock_effective_source(5) to be "none"
    expect SimPitHpetClock.clock_best_source(nothing) to be "none"
    expect SimPitHpetClock.clock_best_source(5) to be "none"
    expect SimPitHpetClock.clock_fire_alarms(nothing) to be nothing
    expect SimPitHpetClock.clock_fire_alarms(5) to be 5
end

test "pit-hpet-clock: structural validators reject malformed records and scalar guards reject bad types"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    expect SimPitHpetClock.hpet_is_valid(hpet) to be yes
    expect SimPitHpetClock.hpet_is_valid(nothing) to be no
    expect SimPitHpetClock.hpet_is_valid([]) to be no
    set broken_hpet to SimPitHpetClock.hpet_new()
    set broken_hpet.kind to "pit"
    expect SimPitHpetClock.hpet_is_valid(broken_hpet) to be no
    set weak_hpet to SimPitHpetClock.hpet_new()
    set weak_hpet.period_fs to "wide"
    expect SimPitHpetClock.hpet_is_valid(weak_hpet) to be no

    set pit to SimPitHpetClock.pit_new(100)
    expect SimPitHpetClock.pit_is_valid(pit) to be yes
    expect SimPitHpetClock.pit_is_valid(nothing) to be no
    set broken_pit to SimPitHpetClock.pit_new(100)
    set broken_pit.ticks to "bad"
    expect SimPitHpetClock.pit_is_valid(broken_pit) to be no
    set weak_pit to SimPitHpetClock.pit_new(100)
    set weak_pit.running to "yes"
    expect SimPitHpetClock.pit_is_valid(weak_pit) to be no

    set source to SimPitHpetClock.tick_source_new(100)
    expect SimPitHpetClock.tick_source_is_valid(source) to be yes
    expect SimPitHpetClock.tick_source_is_valid(nothing) to be no
    set broken_source to SimPitHpetClock.tick_source_new(100)
    set broken_source.period_ns to 1.5
    expect SimPitHpetClock.tick_source_is_valid(broken_source) to be no
    set weak_source to SimPitHpetClock.tick_source_new(100)
    set weak_source.running to nothing
    expect SimPitHpetClock.tick_source_is_valid(weak_source) to be no

    set clock to SimPitHpetClock.clock_new()
    expect SimPitHpetClock.clock_is_valid(clock) to be yes
    expect SimPitHpetClock.clock_is_valid(nothing) to be no
    expect SimPitHpetClock.clock_is_valid(5) to be no
    set broken_clock to SimPitHpetClock.clock_new()
    set broken_clock.source to 5
    expect SimPitHpetClock.clock_is_valid(broken_clock) to be no
    set weak_clock to SimPitHpetClock.clock_new()
    set weak_clock.alarms to "none"
    expect SimPitHpetClock.clock_is_valid(weak_clock) to be no

    expect SimPitHpetClock.is_flag_value(yes) to be yes
    expect SimPitHpetClock.is_flag_value(no) to be yes
    expect SimPitHpetClock.is_flag_value(nothing) to be no
    expect SimPitHpetClock.is_flag_value(1) to be no
    expect SimPitHpetClock.is_count_value(0) to be yes
    expect SimPitHpetClock.is_count_value(MAX_ELAPSED_FS) to be yes
    expect SimPitHpetClock.is_count_value(-1) to be no
    expect SimPitHpetClock.is_count_value(1.5) to be no
    expect SimPitHpetClock.is_count_value(nothing) to be no
end

test "pit-hpet-clock: rebase helpers cross the elapsed cap and reject malformed inputs"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set seeded to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ADVANCE_NS * 8)
    expect seeded.ok to be yes
    set rebased to SimPitHpetClock.hpet_rebase_ns(seeded.hpet, MAX_ADVANCE_NS * 2)
    expect rebased.ok to be yes
    expect rebased.hpet.epochs to be 1
    expect rebased.hpet.elapsed_fs to be MAX_ADVANCE_NS * FS_PER_NS
    expect rebased.nanoseconds to be MAX_ELAPSED_NS + MAX_ADVANCE_NS
    expect SimPitHpetClock.hpet_rebase_ns(nothing, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_rebase_ns(seeded.hpet, nothing).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_rebase_ns(seeded.hpet, -1).reason to be "bad_ns"

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_seeded to SimPitHpetClock.pit_advance_ns_chunked(pit, MAX_ADVANCE_NS * 8)
    expect pit_seeded.ok to be yes
    set pit_rebased to SimPitHpetClock.pit_rebase_ns(pit_seeded.pit, MAX_ADVANCE_NS * 2)
    expect pit_rebased.ok to be yes
    expect pit_rebased.pit.epochs to be 1
    expect pit_rebased.pit.elapsed_ns to be MAX_ADVANCE_NS
    expect pit_rebased.nanoseconds to be MAX_ELAPSED_NS + MAX_ADVANCE_NS
    expect SimPitHpetClock.pit_rebase_ns(nothing, 1).reason to be "bad_pit"
    expect SimPitHpetClock.pit_rebase_ns(pit_seeded.pit, nothing).reason to be "bad_ns"
    expect SimPitHpetClock.pit_rebase_ns(pit_seeded.pit, -1).reason to be "bad_ns"
end

test "pit-hpet-clock: second helpers floor exact boundaries for every time source"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(1000))
    set almost to SimPitHpetClock.pit_advance_ns(pit, NS_PER_SECOND - 1)
    expect SimPitHpetClock.pit_seconds(almost.pit) to be 0
    expect SimPitHpetClock.pit_now_s(almost.pit) to be 0
    set full to SimPitHpetClock.pit_advance_ns(almost.pit, 1)
    expect SimPitHpetClock.pit_seconds(full.pit) to be 1
    expect SimPitHpetClock.pit_now_s(full.pit) to be 1
    expect SimPitHpetClock.pit_now_ms(full.pit) to be 1000
    expect SimPitHpetClock.pit_now_us(full.pit) to be 1000000

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_full to SimPitHpetClock.hpet_advance_ns(hpet, NS_PER_SECOND)
    expect SimPitHpetClock.hpet_seconds(hpet_full.hpet) to be 1
    expect SimPitHpetClock.hpet_now_s(hpet_full.hpet) to be 1
    expect SimPitHpetClock.hpet_now_ms(hpet_full.hpet) to be 1000

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(1000))
    set source_full to SimPitHpetClock.tick_source_advance(source, NS_PER_SECOND)
    expect SimPitHpetClock.tick_source_now_s(source_full.source) to be 1
    expect SimPitHpetClock.tick_source_now_ms(source_full.source) to be 1000
    expect SimPitHpetClock.tick_source_now_us(source_full.source) to be 1000000

    set clock to SimPitHpetClock.clock_new()
    set clock_full to SimPitHpetClock.clock_advance_ns(clock, NS_PER_SECOND)
    expect SimPitHpetClock.clock_now_s(clock_full.clock) to be 1
    expect SimPitHpetClock.clock_seconds(clock_full.clock) to be 1
    expect SimPitHpetClock.clock_now_ms(clock_full.clock) to be 1000
    expect SimPitHpetClock.clock_now_us(clock_full.clock) to be 1000000
end

test "pit-hpet-clock: divisor and period helpers clamp extreme rates"
    import SimPitHpetClock
    expect SimPitHpetClock.pit_divisor_for(0) to be SimPitHpetClock.pit_divisor_for(DEFAULT_TICK_HZ)
    expect SimPitHpetClock.pit_divisor_for(-5) to be SimPitHpetClock.pit_divisor_for(DEFAULT_TICK_HZ)
    expect SimPitHpetClock.pit_divisor_for(1) to be PIT_MAX_DIVISOR
    expect SimPitHpetClock.pit_divisor_for(NS_PER_SECOND * 4) to be 1
    expect SimPitHpetClock.pit_period_ns_for(0) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(-1) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(NS_PER_SECOND * 4) to be 1
    expect SimPitHpetClock.pit_period_ns_for(NS_PER_SECOND) to be 1
end

test "pit-hpet-clock: HPET period helpers bound extreme periods safely"
    import SimPitHpetClock
    set slow to SimPitHpetClock.hpet_new_with(MAX_PERIOD_FS, 8)
    expect slow.period_fs to be MAX_PERIOD_FS
    expect SimPitHpetClock.hpet_period_ns(slow) to be floor(MAX_PERIOD_FS / FS_PER_NS)
    expect SimPitHpetClock.hpet_base_hz(slow) to be floor(FS_PER_SECOND / MAX_PERIOD_FS)
    set fast to SimPitHpetClock.hpet_new_with(1, 8)
    expect fast.period_fs to be 1
    expect SimPitHpetClock.hpet_period_ns(fast) to be 1
    expect SimPitHpetClock.hpet_base_hz(fast) to be FS_PER_SECOND
    expect SimPitHpetClock.hpet_period_fs(nothing) to be DEFAULT_HPET_PERIOD_FS
end

test "pit-hpet-clock: chunked advances reject bad inputs and never fake stopped progress"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set zero to SimPitHpetClock.hpet_advance_ns_chunked(hpet, 0)
    expect zero.ok to be yes
    expect zero.hpet.elapsed_fs to be 0
    expect zero.ticks to be 0
    set stopped to SimPitHpetClock.hpet_advance_ns_chunked(SimPitHpetClock.hpet_new(), 100)
    expect stopped.ok to be yes
    expect stopped.hpet.elapsed_fs to be 0
    expect stopped.ticks to be 0
    expect SimPitHpetClock.hpet_advance_ns_chunked(hpet, "5").reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns_chunked(hpet, -1).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns_chunked(nothing, 1).reason to be "bad_hpet"

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_zero to SimPitHpetClock.pit_advance_ns_chunked(pit, 0)
    expect pit_zero.ok to be yes
    expect pit_zero.pit.elapsed_ns to be 0
    set pit_stopped to SimPitHpetClock.pit_advance_ns_chunked(SimPitHpetClock.pit_new(100), 100)
    expect pit_stopped.ok to be yes
    expect pit_stopped.pit.elapsed_ns to be 0
    expect SimPitHpetClock.pit_advance_ns_chunked(pit, -1).reason to be "bad_ns"
    expect SimPitHpetClock.pit_advance_ns_chunked(5, 1).reason to be "bad_pit"
end
