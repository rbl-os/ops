test "pit-hpet-clock: HPET defaults expose a high-resolution monotonic time base"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    expect hpet.kind to be "hpet"
    expect HPET_BASE to be 4275044352
    expect hpet.base to be 4275044352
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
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
    expect tiny.clock.selections to be 1
    expect selected.clock.selections to be 2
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
    expect fast.period_ns to be 838
    set fast to SimPitHpetClock.pit_start(fast)
    set advanced to SimPitHpetClock.pit_advance_ns(fast, 838)
    expect advanced.ok to be yes
    expect advanced.ticks to be 1
    expect advanced.nanoseconds to be 838
    expect SimPitHpetClock.pit_now_s(advanced.pit) to be 0

    set ticker to SimPitHpetClock.tick_source_new(NS_PER_SECOND * 4)
    expect ticker.period_ns to be 838
    set ticker to SimPitHpetClock.tick_source_start(ticker)
    set ticked to SimPitHpetClock.tick_source_advance(ticker, 1676)
    expect ticked.ok to be yes
    expect ticked.due to be 2
    expect SimPitHpetClock.tick_source_now_us(ticked.source) to be 1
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

test "pit-hpet-clock: alarm queues are capped and fired entries remain marked until acked"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set i to 0
    while i < MAX_ALARMS
        set hpet.alarms to push(hpet.alarms, {at: 1000000 + i, fired: no, id: i})
        set i to i + 1
    end
    set hpet.next_alarm_id to MAX_ALARMS
    expect SimPitHpetClock.hpet_pending_alarms(hpet) to be MAX_ALARMS
    set full to SimPitHpetClock.hpet_set_alarm(hpet, 2000000)
    expect full.ok to be no
    expect full.reason to be "full"
    expect length(full.hpet.alarms) to be MAX_ALARMS
    set fired to SimPitHpetClock.hpet_advance_ns(hpet, 1000000 + MAX_ALARMS)
    expect fired.fires to be MAX_ALARMS
    expect fired.hpet.alarm_hits to be MAX_ALARMS
    expect length(fired.hpet.alarms) to be MAX_ALARMS
    expect fired.hpet.alarms[0].fired to be yes
    expect fired.hpet.alarms[MAX_ALARMS - 1].fired to be yes
    expect SimPitHpetClock.hpet_pending_alarms(fired.hpet) to be 0
    expect SimPitHpetClock.hpet_set_alarm(fired.hpet, SimPitHpetClock.hpet_now_ns(fired.hpet)).reason to be "full"
    set acked to SimPitHpetClock.hpet_ack_alarm(fired.hpet, 0)
    expect acked.ok to be yes
    expect length(acked.hpet.alarms) to be MAX_ALARMS - 1
    set rearmed to SimPitHpetClock.hpet_set_alarm(acked.hpet, SimPitHpetClock.hpet_now_ns(acked.hpet))
    expect rearmed.ok to be yes
    expect rearmed.index to be MAX_ALARMS
    expect rearmed.id to be MAX_ALARMS
    expect SimPitHpetClock.hpet_pending_alarms(rearmed.hpet) to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p to 0
    while p < MAX_ALARMS
        set pit.alarms to push(pit.alarms, {at: 100000000 + p, fired: no, id: p})
        set p to p + 1
    end
    set pit.next_alarm_id to MAX_ALARMS
    expect SimPitHpetClock.pit_set_alarm(pit, 200000000).reason to be "full"
    set pit_fired to SimPitHpetClock.pit_advance_ns(pit, 100000000 + MAX_ALARMS)
    expect pit_fired.pit.alarm_hits to be MAX_ALARMS
    expect length(pit_fired.pit.alarms) to be MAX_ALARMS
    expect SimPitHpetClock.pit_ack_alarm(pit_fired.pit, 0).ok to be yes

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set c to 0
    while c < MAX_ALARMS
        set clock.alarms to push(clock.alarms, {at: 1000000 + c, fired: no, id: c})
        set c to c + 1
    end
    set clock.next_alarm_id to MAX_ALARMS
    expect SimPitHpetClock.clock_set_alarm(clock, 2000000).reason to be "full"
    set cfired to SimPitHpetClock.clock_advance_ns(clock, 1000000 + MAX_ALARMS)
    expect cfired.fires to be MAX_ALARMS
    expect length(cfired.clock.alarms) to be MAX_ALARMS
    expect SimPitHpetClock.clock_ack_alarm(cfired.clock, 0).ok to be yes
end

test "pit-hpet-clock: clock_tick advances by the selected source period"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

    set custom to SimPitHpetClock.clock_new_with("hpet")
    set custom.hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(2500000, HPET_COUNTER_SPAN))
    set sub to SimPitHpetClock.clock_tick(custom)
    expect sub.nanoseconds to be 2
    expect sub.ticks to be 0
    expect SimPitHpetClock.clock_ticks(sub.clock) to be 0
end

test "pit-hpet-clock: switching source rebases a lagging clock to keep time monotonic"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

    set clock to SimPitHpetClock.clock_new_with("hpet")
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set cu to SimPitHpetClock.clock_advance_ns(clock, MAX_ADVANCE_NS * 2)
    expect cu.ok to be no
    expect cu.reason to be "too_large"
    expect SimPitHpetClock.clock_now_ns(cu.clock) to be 0
    set capped to SimPitHpetClock.clock_new_with("hpet")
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

    set sub to SimPitHpetClock.clock_new_with("hpet")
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

    set advanced to SimPitHpetClock.clock_advance_ns(SimPitHpetClock.clock_new_with("hpet"), 25)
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set near_cap to MAX_ELAPSED_FS - 500000
    set clock_hpet to clock.hpet
    set clock_hpet.elapsed_fs to near_cap
    set clock.hpet to clock_hpet
    set before_ns to floor(near_cap / FS_PER_NS)
    set result to SimPitHpetClock.clock_advance_ns(clock, 1)
    expect result.ok to be yes
    expect result.nanoseconds to be before_ns + 1
    expect result.clock.hpet.epochs to be 1
    expect result.clock.hpet.elapsed_fs > 0 to be yes
    expect result.clock.hpet.elapsed_fs < 10000000 to be yes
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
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
    expect switched.clock.selections to be 2
    expect switched.rebased_ns to be 1
    expect switched.clock.hpet.epochs to be 1
    expect switched.clock.hpet.elapsed_fs > 0 to be yes
    expect switched.clock.hpet.elapsed_fs < 10000000 to be yes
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
    set hpet_clock to SimPitHpetClock.clock_new_with("hpet")
    expect hpet_clock.source to be "hpet"
    expect hpet_clock.selections to be 1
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

    set clock to SimPitHpetClock.clock_new_with("hpet")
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

test "pit-hpet-clock: inactive saturated PIT does not poison active HPET advances"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock_pit to clock.pit
    set clock_pit.elapsed_ns to MAX_ELAPSED_NS
    set clock.pit to clock_pit
    set hpet_before to clock.hpet.elapsed_fs
    set ticks_before to clock.hpet.total_ticks
    set advances_before to clock.hpet.advances
    set advanced to SimPitHpetClock.clock_advance_ns(clock, MAX_ADVANCE_NS)
    expect advanced.ok to be yes
    expect advanced.reason to be "ok"
    expect advanced.nanoseconds to be MAX_ADVANCE_NS
    expect advanced.clock.hpet.elapsed_fs to be MAX_ADVANCE_FS
    expect advanced.clock.hpet.total_ticks > ticks_before to be yes
    expect advanced.clock.hpet.advances to be advances_before + 1
    expect advanced.clock.pit.elapsed_ns to be MAX_ELAPSED_NS
    expect advanced.clock.pit.advances to be 0
    expect advanced.clock.advances to be 1
    expect SimPitHpetClock.clock_now_ns(advanced.clock) to be MAX_ADVANCE_NS
    set rolled to SimPitHpetClock.clock_advance_ns(advanced.clock, 1)
    expect rolled.ok to be yes
    expect rolled.nanoseconds to be MAX_ADVANCE_NS + 1
    expect rolled.clock.hpet.advances >= advances_before + 2 to be yes
    expect rolled.clock.pit.epochs to be 1
    expect rolled.clock.pit.elapsed_ns to be 1
    expect SimPitHpetClock.clock_is_valid(rolled.clock) to be yes
    set direct_clock to SimPitHpetClock.clock_new_with("hpet")
    set direct_pit to direct_clock.pit
    set direct_pit.elapsed_ns to MAX_ELAPSED_NS
    set direct_clock.pit to direct_pit
    set direct_rolled to SimPitHpetClock.clock_advance_ns(direct_clock, 1)
    expect direct_rolled.ok to be yes
    expect direct_rolled.clock.pit.epochs to be 1
    expect direct_rolled.clock.pit.elapsed_ns to be 1
    expect direct_rolled.clock.hpet.elapsed_fs to be FS_PER_NS

    set pit_clock to SimPitHpetClock.clock_new_with("pit")
    set pit_clock_hpet to pit_clock.hpet
    set pit_clock_hpet.elapsed_fs to MAX_ELAPSED_FS
    set pit_clock.hpet to pit_clock_hpet
    set pit_advances_before to pit_clock.hpet.advances
    set pit_active to SimPitHpetClock.clock_advance_ns(pit_clock, MAX_ADVANCE_NS)
    expect pit_active.ok to be yes
    expect pit_active.reason to be "ok"
    expect pit_active.nanoseconds to be MAX_ADVANCE_NS
    expect pit_active.clock.pit.elapsed_ns to be MAX_ADVANCE_NS
    expect pit_active.clock.hpet.elapsed_fs to be MAX_ELAPSED_FS
    expect pit_active.clock.hpet.advances to be pit_advances_before
    expect pit_active.clock.advances to be 1
    expect SimPitHpetClock.clock_now_ns(pit_active.clock) to be MAX_ADVANCE_NS
    set pit_rolled to SimPitHpetClock.clock_advance_ns(pit_active.clock, 1)
    expect pit_rolled.ok to be yes
    expect pit_rolled.nanoseconds to be MAX_ADVANCE_NS + 1
    expect pit_rolled.clock.pit.elapsed_ns to be MAX_ADVANCE_NS + 1
    expect pit_rolled.clock.hpet.epochs to be 1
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.alarms to push([], {at: 20, fired: yes})
    set clock_fired to SimPitHpetClock.clock_advance_ns(clock, 20)
    expect clock_fired.fires to be 0
    expect clock_fired.clock.alarm_hits to be 0
    expect SimPitHpetClock.clock_pending_alarms(clock_fired.clock) to be 0
end

test "pit-hpet-clock: alarm deadlines share the unified clock horizon"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_over to SimPitHpetClock.hpet_set_alarm(hpet, MAX_TIMELINE_NS * 2)
    expect hpet_over.ok to be no
    expect hpet_over.reason to be "too_large"
    expect SimPitHpetClock.hpet_pending_alarms(hpet_over.hpet) to be 0
    set hpet_edge to SimPitHpetClock.hpet_set_alarm(hpet, MAX_ELAPSED_NS + 1)
    expect hpet_edge.ok to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_over to SimPitHpetClock.pit_set_alarm(pit, MAX_TIMELINE_NS * 2)
    expect pit_over.ok to be no
    expect pit_over.reason to be "too_large"
    expect SimPitHpetClock.pit_pending_alarms(pit_over.pit) to be 0
    set pit_after_epoch to SimPitHpetClock.pit_set_alarm(pit, MAX_ELAPSED_NS + 1)
    expect pit_after_epoch.ok to be yes

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock_over to SimPitHpetClock.clock_set_alarm(clock, MAX_TIMELINE_NS * 2)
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
    expect SimPitHpetClock.hpet_set_alarm(hpet, huge).reason to be "too_large"
    expect SimPitHpetClock.hpet_new_with(huge, 8).period_fs to be DEFAULT_HPET_PERIOD_FS

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_advance_ns(pit, huge).reason to be "bad_ns"
    expect SimPitHpetClock.pit_set_alarm(pit, huge).reason to be "too_large"
    expect SimPitHpetClock.pit_new(huge).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.tick_source_new(huge).hz to be DEFAULT_TICK_HZ

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    expect SimPitHpetClock.tick_source_advance(source, huge).reason to be "bad_ns"

    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_advance_ns(clock, huge).reason to be "bad_ns"
    expect SimPitHpetClock.clock_set_alarm(clock, huge).reason to be "too_large"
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

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock_hpet to clock.hpet
    set clock_hpet.period_fs to MAX_PERIOD_FS * 2
    set clock.hpet to clock_hpet
    set clock_ticked to SimPitHpetClock.clock_tick(clock)
    expect clock_ticked.ok to be yes
    expect clock_ticked.clock.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
end

test "pit-hpet-clock: HPET period changes keep remainder-exact tick accounting without rewind"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(DEFAULT_HPET_PERIOD_FS, 8))
    set first to SimPitHpetClock.hpet_advance_ns(hpet, 100)
    expect first.ok to be yes
    expect first.ticks to be 10
    expect first.hpet.tick_remainder_fs to be 0
    expect first.hpet.counter to be 2
    expect first.hpet.wraps to be 1

    set slow to first.hpet
    set slow.period_fs to 100000000
    set second to SimPitHpetClock.hpet_advance_ns(slow, 100)
    expect second.ok to be yes
    expect second.ticks to be 11
    expect second.hpet.total_ticks to be 11
    expect second.hpet.tick_remainder_fs to be 0
    expect second.nanoseconds to be 200

    set fast_again to second.hpet
    set fast_again.period_fs to DEFAULT_HPET_PERIOD_FS
    set third to SimPitHpetClock.hpet_advance_ns(fast_again, 1)
    expect third.ok to be yes
    expect third.ticks to be 11
    expect third.hpet.tick_remainder_fs to be FS_PER_NS
    expect third.ticks >= second.ticks to be yes
    expect third.hpet.total_ticks to be 11
end

test "pit-hpet-clock: large source skew is rebased in bounded chunks"
    import SimPitHpetClock
    set big to 2500000000000
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

    set pit_clock to SimPitHpetClock.clock_new_with("hpet")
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

    set skew to SimPitHpetClock.clock_new_with("hpet")
    set skew.last_now_ns to big
    set advanced to SimPitHpetClock.clock_advance_ns(skew, 7)
    expect advanced.ok to be yes
    expect advanced.nanoseconds to be big + 7
    expect advanced.clock.hpet.elapsed_fs to be (big + 7) * FS_PER_NS
end

test "pit-hpet-clock: chunked advances are transactional on genuine mid-loop failure"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.epochs to MAX_EPOCHS
    set hpet.elapsed_fs to MAX_ELAPSED_FS - 1500000000000000000
    set hpet_snapshot_fs to hpet.elapsed_fs
    set hpet_failed to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ADVANCE_NS * 2)
    expect hpet_failed.ok to be no
    expect hpet_failed.reason to be "too_large"
    expect hpet_failed.hpet.elapsed_fs to be hpet_snapshot_fs
    expect hpet_failed.hpet.epochs to be MAX_EPOCHS
    expect hpet_failed.hpet.advances to be 0
    expect hpet.elapsed_fs to be hpet_snapshot_fs
    expect hpet.epochs to be MAX_EPOCHS
    set hpet_first to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ADVANCE_NS)
    expect hpet_first.ok to be yes
    expect hpet_first.hpet.elapsed_fs to be hpet_snapshot_fs + (MAX_ADVANCE_NS * FS_PER_NS)
    expect hpet_first.hpet.advances to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.epochs to MAX_EPOCHS
    set pit.elapsed_ns to 7500000000000
    set pit_before_elapsed to pit.elapsed_ns
    set pit_before_ticks to pit.ticks
    set pit_failed to SimPitHpetClock.pit_advance_ns_chunked(pit, MAX_ADVANCE_NS * 2)
    expect pit_failed.ok to be no
    expect pit_failed.reason to be "too_large"
    expect pit_failed.pit.elapsed_ns to be pit_before_elapsed
    expect pit_failed.pit.epochs to be MAX_EPOCHS
    expect pit_failed.pit.ticks to be pit_before_ticks
    expect pit_failed.ticks to be pit_before_ticks
    expect pit.elapsed_ns to be pit_before_elapsed
    expect pit.epochs to be MAX_EPOCHS
    set pit_first to SimPitHpetClock.pit_advance_ns_chunked(pit, MAX_ADVANCE_NS)
    expect pit_first.ok to be yes
    expect pit_first.pit.elapsed_ns to be 8500000000000
    expect pit_first.pit.epochs to be MAX_EPOCHS
    expect pit_first.ticks to be 900000850000

    set fresh_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set full_hpet to SimPitHpetClock.hpet_advance_ns_chunked(fresh_hpet, MAX_ELAPSED_NS)
    expect full_hpet.ok to be yes
    expect full_hpet.hpet.elapsed_fs to be MAX_ELAPSED_NS * FS_PER_NS
    expect full_hpet.ticks to be floor(MAX_ELAPSED_NS / 10)
    expect full_hpet.nanoseconds to be MAX_ELAPSED_NS
    expect SimPitHpetClock.hpet_is_valid(full_hpet.hpet) to be yes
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

test "pit-hpet-clock: PIT period fields are normalized from validated hz"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set first to SimPitHpetClock.pit_advance_ns(pit, 100000000)
    expect first.ticks to be 10
    set slow to first.pit
    set slow.period_ns to 1000000000
    expect SimPitHpetClock.pit_is_valid(slow) to be no
    set second to SimPitHpetClock.pit_advance_ns(slow, 0)
    expect second.ok to be yes
    expect second.pit.period_ns to be 10000000
    expect second.ticks to be 10
    expect SimPitHpetClock.pit_is_valid(second.pit) to be yes
end

test "pit-hpet-clock: tick source period fields are normalized from validated hz"
    import SimPitHpetClock
    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set first to SimPitHpetClock.tick_source_advance(source, 100000000)
    expect first.ticks to be 10
    set slow to first.source
    set slow.period_ns to 1000000000
    expect SimPitHpetClock.tick_source_is_valid(slow) to be no
    set second to SimPitHpetClock.tick_source_advance(slow, 0)
    expect second.ok to be yes
    expect second.source.period_ns to be 10000000
    expect second.ticks to be 10
    expect SimPitHpetClock.tick_source_is_valid(second.source) to be yes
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

test "pit-hpet-clock: fired alarms keep stable indices and explicit ack frees slots"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set a0 to SimPitHpetClock.hpet_set_alarm(hpet, 100)
    set a1 to SimPitHpetClock.hpet_set_alarm(a0.hpet, 200)
    expect a0.index to be 0
    expect a1.index to be 1
    set fired to SimPitHpetClock.hpet_advance_ns(a1.hpet, 150)
    expect fired.fires to be 1
    expect length(fired.hpet.alarms) to be 2
    expect fired.hpet.alarms[0].fired to be yes
    expect fired.hpet.alarms[1].fired to be no
    set a2 to SimPitHpetClock.hpet_set_alarm(fired.hpet, 300)
    expect a2.ok to be yes
    expect a2.index to be 2
    expect fired.hpet.alarms[0].fired to be yes
    expect SimPitHpetClock.hpet_ack_alarm(a2.hpet, 1).reason to be "not_fired"
    set acked to SimPitHpetClock.hpet_ack_alarm(a2.hpet, 0)
    expect acked.ok to be yes
    expect length(acked.hpet.alarms) to be 2
    expect acked.hpet.alarms[0].at to be 200
    expect length(a2.hpet.alarms) to be 3

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p0 to SimPitHpetClock.pit_set_alarm(pit, 10000000)
    set p1 to SimPitHpetClock.pit_set_alarm(p0.pit, 20000000)
    set pcan to SimPitHpetClock.pit_cancel_alarm(p1.pit, 1)
    expect pcan.ok to be yes
    expect length(pcan.pit.alarms) to be 1
    expect pcan.pit.writes to be 4

    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect clock.writes to be 0
    set clock_armed to SimPitHpetClock.clock_set_alarm(clock, 1000000000)
    expect clock_armed.ok to be yes
    expect clock_armed.clock.writes to be 1
end

test "pit-hpet-clock: NaN, infinity-like and huge numeric inputs are rejected transactionally"
    import SimPitHpetClock
    set huge to 1e308
    set neg_huge to 0 - 1e308
    set over_max to MAX_ELAPSED_FS * 2
    set under_min to 0 - (MAX_ELAPSED_FS * 2)
    expect huge > MAX_ELAPSED_FS to be yes
    expect neg_huge < -MAX_ELAPSED_FS to be yes
    expect over_max > MAX_ELAPSED_FS to be yes
    expect under_min < -MAX_ELAPSED_FS to be yes

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_ns(hpet, huge).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns(hpet, neg_huge).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns(hpet, over_max).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns(hpet, under_min).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_fs(hpet, huge).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_fs(hpet, neg_huge).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_fs(hpet, under_min).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_set_alarm(hpet, huge).reason to be "too_large"
    expect SimPitHpetClock.hpet_set_alarm(hpet, neg_huge).reason to be "bad_at"
    expect SimPitHpetClock.hpet_set_alarm(hpet, over_max).reason to be "too_large"
    expect SimPitHpetClock.hpet_set_alarm(hpet, under_min).reason to be "bad_at"
    expect length(hpet.alarms) to be 0
    expect hpet.elapsed_fs to be 0
    expect hpet.writes to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_advance_ns(pit, huge).reason to be "bad_ns"
    expect SimPitHpetClock.pit_advance_ns(pit, neg_huge).reason to be "bad_ns"
    expect SimPitHpetClock.pit_set_alarm(pit, huge).reason to be "too_large"
    expect SimPitHpetClock.pit_set_alarm(pit, neg_huge).reason to be "bad_at"
    expect length(pit.alarms) to be 0

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    expect SimPitHpetClock.tick_source_advance(source, huge).reason to be "bad_ns"
    expect SimPitHpetClock.tick_source_advance(source, neg_huge).reason to be "bad_ns"
    expect source.elapsed_ns to be 0

    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_advance_ns(clock, huge).reason to be "bad_ns"
    expect SimPitHpetClock.clock_advance_ns(clock, neg_huge).reason to be "bad_ns"
    expect SimPitHpetClock.clock_set_alarm(clock, huge).reason to be "too_large"
    expect SimPitHpetClock.clock_set_alarm(clock, neg_huge).reason to be "bad_at"
    expect SimPitHpetClock.clock_now_ns(clock) to be 0
    expect clock.advances to be 0
end

test "pit-hpet-clock: -0 and exact-boundary advances remain coherent"
    import SimPitHpetClock
    set neg_zero to 0 - 0
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set z to SimPitHpetClock.hpet_advance_ns(hpet, neg_zero)
    expect z.ok to be yes
    expect z.nanoseconds to be 0
    set edge to SimPitHpetClock.hpet_advance_ns(hpet, MAX_ADVANCE_NS)
    expect edge.ok to be yes
    expect edge.hpet.elapsed_fs to be MAX_ADVANCE_FS
    set over to SimPitHpetClock.hpet_advance_ns(hpet, MAX_ADVANCE_NS + 1)
    expect over.ok to be no
    expect over.reason to be "too_large"
    expect over.hpet.elapsed_fs to be 0
    expect SimPitHpetClock.hpet_is_valid(edge.hpet) to be yes
end

test "pit-hpet-clock: alarm and state inputs are immutable across operations and copies"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set first to SimPitHpetClock.hpet_set_alarm(hpet, 100)
    set second to SimPitHpetClock.hpet_set_alarm(first.hpet, 200)
    expect length(hpet.alarms) to be 0
    expect length(first.hpet.alarms) to be 1
    expect length(second.hpet.alarms) to be 2
    set second_alarm to second.hpet.alarms[1]
    set second_alarm.at to 999
    expect second.hpet.alarms[1].at to be 200
    set fired to SimPitHpetClock.hpet_advance_ns(second.hpet, 100)
    expect length(second.hpet.alarms) to be 2
    expect second.hpet.alarms[0].fired to be no
    expect fired.hpet.alarms[0].fired to be yes
    expect fired.hpet.alarms[1].fired to be no
    set acked to SimPitHpetClock.hpet_ack_alarm(fired.hpet, 0)
    expect length(fired.hpet.alarms) to be 2
    expect length(acked.hpet.alarms) to be 1
    expect acked.hpet.alarms[0].at to be 200

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(1000))
    set armed to SimPitHpetClock.pit_set_alarm(pit, 1000000)
    set pit_copy to SimPitHpetClock.pit_copy(armed.pit)
    expect pit_copy.alarms[0].at to be 1000000
    set pit_alarm to pit_copy.alarms[0]
    set pit_alarm.at to 123
    expect armed.pit.alarms[0].at to be 1000000
    expect SimPitHpetClock.pit_cancel_alarm(armed.pit, 0).ok to be yes
    expect length(armed.pit.alarms) to be 1
end

test "pit-hpet-clock: ack and cancel validate source, index and alarm state"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_ack_alarm(nothing, 0).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_ack_alarm(hpet, nothing).reason to be "bad_index"
    expect SimPitHpetClock.hpet_ack_alarm(hpet, -1).reason to be "bad_index"
    expect SimPitHpetClock.hpet_ack_alarm(hpet, 0).reason to be "bad_index"
    set armed to SimPitHpetClock.hpet_set_alarm(hpet, 10)
    expect SimPitHpetClock.hpet_ack_alarm(armed.hpet, 0).reason to be "not_fired"
    set fired to SimPitHpetClock.hpet_advance_ns(armed.hpet, 10)
    expect SimPitHpetClock.hpet_cancel_alarm(fired.hpet, 0).reason to be "already_fired"
    expect SimPitHpetClock.hpet_ack_alarm(fired.hpet, 0).ok to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_ack_alarm(nothing, 0).reason to be "bad_pit"
    expect SimPitHpetClock.pit_cancel_alarm(pit, 0).reason to be "bad_index"
    set parm to SimPitHpetClock.pit_set_alarm(pit, 10000000)
    set cancelled to SimPitHpetClock.pit_cancel_alarm(parm.pit, 0)
    expect cancelled.ok to be yes
    expect SimPitHpetClock.pit_cancel_alarm(cancelled.pit, 0).reason to be "bad_index"

    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_ack_alarm(nothing, 0).reason to be "bad_clock"
    set carm to SimPitHpetClock.clock_set_alarm(clock, 10)
    set cfired to SimPitHpetClock.clock_advance_ns(carm.clock, 10)
    expect SimPitHpetClock.clock_cancel_alarm(cfired.clock, 0).reason to be "already_fired"
    expect SimPitHpetClock.clock_ack_alarm(cfired.clock, 0).ok to be yes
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

test "pit-hpet-clock: hpet_fire_alarms marks due entries fired and keeps future deadlines"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.elapsed_fs to 30 * FS_PER_NS
    set hpet.alarms to [{at: 10, fired: no}, {at: 25, fired: no}, {at: 40, fired: no}, {at: 5, fired: yes}]
    set fired to SimPitHpetClock.hpet_fire_alarms(hpet)
    expect fired.alarm_hits to be 2
    expect fired.last_alarm to be 25
    expect length(fired.alarms) to be 4
    expect fired.alarms[0].fired to be yes
    expect fired.alarms[1].fired to be yes
    expect fired.alarms[2].at to be 40
    expect fired.alarms[2].fired to be no
    expect fired.alarms[3].fired to be yes
    expect SimPitHpetClock.hpet_pending_alarms(fired) to be 1
    expect length(hpet.alarms) to be 4
    expect hpet.alarms[0].fired to be no

    set again to SimPitHpetClock.hpet_fire_alarms(fired)
    expect again.alarm_hits to be 2
    expect again.last_alarm to be 25

    set idle to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set idle.alarms to [{at: 50, fired: no}]
    set idle_fired to SimPitHpetClock.hpet_fire_alarms(idle)
    expect idle_fired.alarm_hits to be 0
    expect idle_fired.last_alarm to be -1
end

test "pit-hpet-clock: pit_fire_alarms handles exact deadlines and retains fired entries"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.elapsed_ns to 20000000
    set pit.alarms to [{at: 10000000, fired: no}, {at: 20000000, fired: no}, {at: 20000001, fired: no}, {at: 5000000, fired: yes}]
    set fired to SimPitHpetClock.pit_fire_alarms(pit)
    expect fired.alarm_hits to be 2
    expect fired.last_alarm to be 20000000
    expect length(fired.alarms) to be 4
    expect fired.alarms[0].fired to be yes
    expect fired.alarms[1].fired to be yes
    expect fired.alarms[2].at to be 20000001
    expect fired.alarms[2].fired to be no
    expect SimPitHpetClock.pit_pending_alarms(fired) to be 1

    set idle to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set idle.alarms to [{at: 1, fired: no}]
    set idle_fired to SimPitHpetClock.pit_fire_alarms(idle)
    expect idle_fired.alarm_hits to be 0
    expect idle_fired.last_alarm to be -1
end

test "pit-hpet-clock: constructor aliases build independent fresh sources"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    expect hpet.kind to be "hpet"
    expect hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect hpet.running to be no
    set hpet_peer to SimPitHpetClock.hpet_new()
    set hpet.running to yes
    set hpet.period_fs to 123
    expect hpet_peer.running to be no
    expect hpet_peer.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect hpet_peer.kind to be "hpet"
    set pit to SimPitHpetClock.pit_new(1000)
    expect pit.kind to be "pit"
    expect pit.hz to be 1000
    expect pit.period_ns to be 1000000
    expect pit.running to be no
    set pit_peer to SimPitHpetClock.pit_new(1000)
    set pit.running to yes
    set pit.hz to 50
    expect pit_peer.running to be no
    expect pit_peer.hz to be 1000
    expect pit_peer.period_ns to be 1000000
    set source to SimPitHpetClock.tick_source_new(1000)
    expect source.kind to be "tick_source"
    expect source.hz to be 1000
    expect source.period_ns to be 1000000
    expect source.running to be no
    set source_peer to SimPitHpetClock.tick_source_new(1000)
    set source.running to yes
    set source.hz to 50
    expect source_peer.running to be no
    expect source_peer.hz to be 1000
    expect source_peer.period_ns to be 1000000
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
    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_effective_source(clock) to be "hpet"
    set clock.hpet to SimPitHpetClock.hpet_stop(clock.hpet)
    expect SimPitHpetClock.clock_effective_source(clock) to be "pit"
    set clock.pit to SimPitHpetClock.pit_stop(clock.pit)
    expect SimPitHpetClock.clock_effective_source(clock) to be "none"

    set pit_clock to SimPitHpetClock.clock_new_with("pit")
    expect SimPitHpetClock.clock_effective_source(pit_clock) to be "pit"
    set pit_clock.pit to SimPitHpetClock.pit_stop(pit_clock.pit)
    expect SimPitHpetClock.clock_effective_source(pit_clock) to be "hpet"
    set pit_clock.hpet to SimPitHpetClock.hpet_stop(pit_clock.hpet)
    expect SimPitHpetClock.clock_effective_source(pit_clock) to be "none"

    set odd to SimPitHpetClock.clock_new_with("hpet")
    set odd.source to "bogus"
    set odd.hpet to SimPitHpetClock.hpet_stop(odd.hpet)
    expect SimPitHpetClock.clock_effective_source(odd) to be "pit"
end

test "pit-hpet-clock: clock_peak_now_ns is read-only and never rewinds past the last reading"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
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

test "pit-hpet-clock: clock_fire_alarms marks due alarms fired and retains stale entries"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set hpet to SimPitHpetClock.hpet_advance_ns(clock.hpet, 20)
    set clock.hpet to hpet.hpet
    set clock.last_now_ns to 20
    set clock.alarms to [{at: 5, fired: yes}, {at: 10, fired: no}, {at: 20, fired: no}, {at: 21, fired: no}]
    set fired to SimPitHpetClock.clock_fire_alarms(clock)
    expect fired.alarm_hits to be 2
    expect fired.last_alarm to be 20
    expect length(fired.alarms) to be 4
    expect fired.alarms[0].fired to be yes
    expect fired.alarms[1].fired to be yes
    expect fired.alarms[2].fired to be yes
    expect fired.alarms[3].at to be 21
    expect fired.alarms[3].fired to be no
    expect fired.last_now_ns to be 20

    set idle to SimPitHpetClock.clock_new_with("hpet")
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

test "pit-hpet-clock: flags and malformed record fields are rejected by public validators"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    set hpet.running to "yes"
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    set hpet.running to 1
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    set pit to SimPitHpetClock.pit_new(100)
    set pit.fires to -1
    expect SimPitHpetClock.pit_is_valid(pit) to be no
    set source to SimPitHpetClock.tick_source_new(100)
    set source.ticks to -1
    expect SimPitHpetClock.tick_source_is_valid(source) to be no
    expect SimPitHpetClock.hpet_is_valid(nothing) to be no
    expect SimPitHpetClock.pit_is_valid("pit") to be no
    expect SimPitHpetClock.tick_source_is_valid(5) to be no
    expect SimPitHpetClock.clock_is_valid("clock") to be no
end

test "pit-hpet-clock: all state validators reject malformed records and fields"
    import SimPitHpetClock
    expect SimPitHpetClock.hpet_is_valid(SimPitHpetClock.hpet_new()) to be yes
    expect SimPitHpetClock.hpet_is_valid(nothing) to be no
    expect SimPitHpetClock.hpet_is_valid([]) to be no
    set bad_hpet to SimPitHpetClock.hpet_new()
    set bad_hpet.period_fs to "wide"
    expect SimPitHpetClock.hpet_is_valid(bad_hpet) to be no
    set bad_hpet to SimPitHpetClock.hpet_new()
    set bad_hpet.running to "yes"
    expect SimPitHpetClock.hpet_is_valid(bad_hpet) to be no
    set bad_hpet to SimPitHpetClock.hpet_new()
    set bad_hpet.alarms to "none"
    expect SimPitHpetClock.hpet_is_valid(bad_hpet) to be no

    expect SimPitHpetClock.pit_is_valid(SimPitHpetClock.pit_new(100)) to be yes
    expect SimPitHpetClock.pit_is_valid(5) to be no
    set bad_pit to SimPitHpetClock.pit_new(100)
    set bad_pit.kind to "clock"
    expect SimPitHpetClock.pit_is_valid(bad_pit) to be no
    set bad_pit to SimPitHpetClock.pit_new(100)
    set bad_pit.alarms to nothing
    expect SimPitHpetClock.pit_is_valid(bad_pit) to be no

    expect SimPitHpetClock.tick_source_is_valid(SimPitHpetClock.tick_source_new(100)) to be yes
    expect SimPitHpetClock.tick_source_is_valid(nothing) to be no
    set bad_source to SimPitHpetClock.tick_source_new(100)
    set bad_source.period_ns to nothing
    expect SimPitHpetClock.tick_source_is_valid(bad_source) to be no
    set bad_source to SimPitHpetClock.tick_source_new(100)
    set bad_source.running to "no"
    expect SimPitHpetClock.tick_source_is_valid(bad_source) to be no

    expect SimPitHpetClock.clock_is_valid(SimPitHpetClock.clock_new_with("hpet")) to be yes
    expect SimPitHpetClock.clock_is_valid("clock") to be no
    set bad_clock to SimPitHpetClock.clock_new_with("hpet")
    set bad_clock.source to 5
    expect SimPitHpetClock.clock_is_valid(bad_clock) to be no
    set bad_clock to SimPitHpetClock.clock_new_with("hpet")
    set bad_clock.pit to nothing
    expect SimPitHpetClock.clock_is_valid(bad_clock) to be no
end

test "pit-hpet-clock: rollover horizon rejects multi-window advances transactionally"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.elapsed_ns to MAX_ELAPSED_NS
    set over to SimPitHpetClock.pit_advance_ns(pit, MAX_ADVANCE_NS)
    expect over.ok to be no
    expect over.reason to be "too_large"
    expect over.pit.elapsed_ns to be MAX_ELAPSED_NS
    expect over.pit.epochs to be 0
    expect over.pit.advances to be 0
    set rolled to SimPitHpetClock.pit_advance_ns(pit, 1)
    expect rolled.ok to be yes
    expect rolled.pit.epochs to be 1
    expect rolled.pit.elapsed_ns to be 1
    expect rolled.nanoseconds to be MAX_ELAPSED_NS + 1
    set chunk_over to SimPitHpetClock.pit_advance_ns_chunked(pit, MAX_ADVANCE_NS)
    expect chunk_over.ok to be no
    expect chunk_over.reason to be "too_large"
    expect chunk_over.pit.epochs to be 0
    expect chunk_over.pit.elapsed_ns to be MAX_ELAPSED_NS

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_at_cap to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ELAPSED_NS)
    expect hpet_at_cap.ok to be yes
    expect hpet_at_cap.hpet.elapsed_fs to be MAX_ELAPSED_FS
    expect hpet_at_cap.hpet.epochs to be 0
    expect hpet_at_cap.nanoseconds to be MAX_ELAPSED_NS
    set hpet_roll to SimPitHpetClock.hpet_advance_ns(hpet_at_cap.hpet, 1)
    expect hpet_roll.ok to be yes
    expect hpet_roll.hpet.epochs to be 1
    expect hpet_roll.hpet.elapsed_fs > 0 to be yes
    expect hpet_roll.hpet.elapsed_fs < 10000000 to be yes
    expect hpet_roll.nanoseconds to be MAX_ELAPSED_NS + 1

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set source.elapsed_ns to MAX_ELAPSED_NS
    set source_over to SimPitHpetClock.tick_source_advance(source, MAX_ADVANCE_NS)
    expect source_over.ok to be no
    expect source_over.reason to be "too_large"
    expect source_over.source.elapsed_ns to be MAX_ELAPSED_NS
    set source_roll to SimPitHpetClock.tick_source_advance(source, 1)
    expect source_roll.ok to be yes
    expect source_roll.source.epochs to be 1
    expect source_roll.source.elapsed_ns to be 1
    expect source_roll.nanoseconds to be MAX_ELAPSED_NS + 1
end

test "pit-hpet-clock: full fired alarm queues require ack or cancel before rearming"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p to 0
    while p < MAX_ALARMS
        set pit.alarms to push(pit.alarms, {at: 1000000000 + p, fired: yes, id: p})
        set p to p + 1
    end
    expect SimPitHpetClock.pit_set_alarm(pit, 1000000000).reason to be "full"
    set pit_acked to SimPitHpetClock.pit_ack_alarm(pit, 0)
    expect pit_acked.ok to be yes
    set pit_armed to SimPitHpetClock.pit_set_alarm(pit_acked.pit, 1000000000)
    expect pit_armed.ok to be yes
    expect pit_armed.index to be MAX_ALARMS
    expect pit_armed.id to be MAX_ALARMS
    expect length(pit_armed.pit.alarms) to be MAX_ALARMS

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set c to 0
    while c < MAX_ALARMS
        set clock.alarms to push(clock.alarms, {at: 1000000000 + c, fired: yes, id: c})
        set c to c + 1
    end
    expect SimPitHpetClock.clock_set_alarm(clock, 1000000000).reason to be "full"
    set clock_acked to SimPitHpetClock.clock_ack_alarm(clock, 0)
    expect clock_acked.ok to be yes
    set clock_armed to SimPitHpetClock.clock_set_alarm(clock_acked.clock, 1000000000)
    expect clock_armed.ok to be yes
    expect clock_armed.index to be MAX_ALARMS
    expect clock_armed.id to be MAX_ALARMS
    expect clock_armed.clock.writes to be 2
    set past_clock to clock_armed.clock
    set past_clock.last_now_ns to 1000000000
    expect SimPitHpetClock.clock_set_alarm(past_clock, 999999999).reason to be "in_past"
end

test "pit-hpet-clock: malformed validators and alias constructors stay edge-safe"
    import SimPitHpetClock
    set alias_hpet to SimPitHpetClock.hpet_new()
    set alias_hpet.running to yes
    expect SimPitHpetClock.hpet_is_valid(alias_hpet) to be yes
    set alias_pit to SimPitHpetClock.pit_new(0)
    expect alias_pit.hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.pit_is_valid(alias_pit) to be yes
    set alias_source to SimPitHpetClock.tick_source_new(-5)
    expect alias_source.hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.tick_source_is_valid(alias_source) to be yes
    set empty_hpet to SimPitHpetClock.hpet_new()
    set empty_hpet.running to yes
    expect SimPitHpetClock.hpet_is_valid(empty_hpet) to be yes
    expect SimPitHpetClock.clock_is_valid(SimPitHpetClock.clock_new_with("pit")) to be yes
end

test "pit-hpet-clock: malformed alarm entries are rejected safely everywhere"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set bad to hpet
    set bad.alarms to [nothing]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    expect SimPitHpetClock.hpet_advance_ns(bad, 10).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_set_alarm(bad, 10).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_pending_alarms(bad) to be 0
    set bad.alarms to [{at: 5}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    expect SimPitHpetClock.hpet_fire_alarms(bad).kind to be "hpet"
    set bad.alarms to [{at: "5", fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    set bad.alarms to [{at: -1, fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    set bad.alarms to [{at: 1.5, fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    set bad.alarms to [{at: MAX_TIMELINE_NS * 2, fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    set bad.alarms to [{at: 5, fired: "no"}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    set bad.alarms to ["garbage", {at: 5, fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    set bad.alarms to [{at: 5, fired: no}, 7]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    expect SimPitHpetClock.hpet_advance_fs(bad, 5).reason to be "bad_hpet"

    set bad_pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set bad_pit.alarms to [nothing]
    expect SimPitHpetClock.pit_is_valid(bad_pit) to be no
    expect SimPitHpetClock.pit_advance_ns(bad_pit, 10).reason to be "bad_pit"
    expect SimPitHpetClock.pit_set_alarm(bad_pit, 10).reason to be "bad_pit"
    expect SimPitHpetClock.pit_pending_alarms(bad_pit) to be 0

    set bad_clock to SimPitHpetClock.clock_new_with("hpet")
    set bad_clock.alarms to [{at: 5}]
    expect SimPitHpetClock.clock_is_valid(bad_clock) to be no
    expect SimPitHpetClock.clock_advance_ns(bad_clock, 10).reason to be "bad_clock"
    expect SimPitHpetClock.clock_set_alarm(bad_clock, 10).reason to be "bad_clock"
    expect SimPitHpetClock.clock_pending_alarms(bad_clock) to be 0
end

test "pit-hpet-clock: oversized alarm lists are rejected before scanning"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set i to 0
    while i <= MAX_ALARMS
        set hpet.alarms to push(hpet.alarms, {at: 1000000 + i, fired: yes})
        set i to i + 1
    end
    expect length(hpet.alarms) to be MAX_ALARMS + 1
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    expect SimPitHpetClock.hpet_set_alarm(hpet, 5000000).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_pending_alarms(hpet) to be 0
    expect SimPitHpetClock.hpet_stats(hpet).reason to be "bad_hpet"

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p to 0
    while p <= MAX_ALARMS
        set pit.alarms to push(pit.alarms, {at: 1000000 + p, fired: yes})
        set p to p + 1
    end
    expect SimPitHpetClock.pit_is_valid(pit) to be no
    expect SimPitHpetClock.pit_advance_ns(pit, 10).reason to be "bad_pit"

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set c to 0
    while c <= MAX_ALARMS
        set clock.alarms to push(clock.alarms, {at: 1000000 + c, fired: yes})
        set c to c + 1
    end
    expect SimPitHpetClock.clock_is_valid(clock) to be no
    expect SimPitHpetClock.clock_advance_ns(clock, 10).reason to be "bad_clock"
end

test "pit-hpet-clock: negative injected timing fields are rejected and repairable"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    set hpet.elapsed_fs to -1
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    expect SimPitHpetClock.hpet_now_ns(hpet) to be 0
    expect SimPitHpetClock.hpet_read(hpet).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_ns(hpet, 10).reason to be "bad_hpet"
    set repaired to SimPitHpetClock.hpet_sync(hpet)
    expect repaired.elapsed_fs to be 0
    expect SimPitHpetClock.hpet_is_valid(repaired) to be yes
    expect SimPitHpetClock.hpet_now_ns(repaired) to be 0

    set neg_epochs to SimPitHpetClock.hpet_new()
    set neg_epochs.epochs to -1
    expect SimPitHpetClock.hpet_is_valid(neg_epochs) to be no
    set repaired_epochs to SimPitHpetClock.hpet_sync(neg_epochs)
    expect repaired_epochs.epochs to be 0
    expect SimPitHpetClock.hpet_is_valid(repaired_epochs) to be yes

    set neg_base to SimPitHpetClock.hpet_new()
    set neg_base.tick_base to -100
    expect SimPitHpetClock.hpet_is_valid(neg_base) to be no
    expect SimPitHpetClock.hpet_sync(neg_base).tick_base to be 0

    set neg_reads to SimPitHpetClock.hpet_new()
    set neg_reads.reads to -3
    expect SimPitHpetClock.hpet_is_valid(neg_reads) to be no

    set pit to SimPitHpetClock.pit_new(100)
    set pit.elapsed_ns to -5
    expect SimPitHpetClock.pit_is_valid(pit) to be no
    expect SimPitHpetClock.pit_now_ns(pit) to be 0
    expect SimPitHpetClock.pit_read(pit).reason to be "bad_pit"
    expect SimPitHpetClock.pit_advance_ns(pit, 10).reason to be "bad_pit"
    expect SimPitHpetClock.pit_stats(pit).reason to be "bad_pit"
    set pit.epochs to -1
    expect SimPitHpetClock.pit_is_valid(pit) to be no

    set source to SimPitHpetClock.tick_source_new(100)
    set source.elapsed_ns to -5
    expect SimPitHpetClock.tick_source_is_valid(source) to be no
    expect SimPitHpetClock.tick_source_now_ns(source) to be 0
    expect SimPitHpetClock.tick_source_read(source).reason to be "bad_source"
    expect SimPitHpetClock.tick_source_advance(source, 10).reason to be "bad_source"
    expect SimPitHpetClock.tick_source_stats(source).reason to be "bad_source"

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.last_now_ns to -1
    expect SimPitHpetClock.clock_is_valid(clock) to be no
    expect SimPitHpetClock.clock_advance_ns(clock, 10).reason to be "bad_clock"
    set clock.last_now_ns to 0
    set clock.tick_remainder_fs to -1
    expect SimPitHpetClock.clock_is_valid(clock) to be no
end

test "pit-hpet-clock: counters saturate at the bound instead of bricking state"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.writes to MAX_ELAPSED_FS
    set started to SimPitHpetClock.hpet_start(hpet)
    expect started.writes to be MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(started) to be yes
    set read_hpet to SimPitHpetClock.hpet_read(started)
    set rh_state to read_hpet.hpet
    set rh_state.reads to MAX_ELAPSED_FS
    set read_again to SimPitHpetClock.hpet_read(rh_state)
    expect read_again.hpet.reads to be MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(read_again.hpet) to be yes
    set adv_hpet to SimPitHpetClock.hpet_advance_ns(read_again.hpet, 10)
    set ah_state to adv_hpet.hpet
    set ah_state.advances to MAX_ELAPSED_FS
    set adv_again to SimPitHpetClock.hpet_advance_ns(ah_state, 10)
    expect adv_again.ok to be yes
    expect adv_again.hpet.advances to be MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(adv_again.hpet) to be yes
    set reset_hpet to SimPitHpetClock.hpet_reset(adv_again.hpet)
    expect reset_hpet.writes to be MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(reset_hpet) to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.writes to MAX_ELAPSED_FS
    set pit_again to SimPitHpetClock.pit_start(pit)
    expect pit_again.writes to be MAX_ELAPSED_FS
    expect SimPitHpetClock.pit_is_valid(pit_again) to be yes
    set pit_adv1 to SimPitHpetClock.pit_advance_ns(pit_again, 10)
    set pa_state to pit_adv1.pit
    set pa_state.advances to MAX_ELAPSED_FS
    set pit_adv2 to SimPitHpetClock.pit_advance_ns(pa_state, 10)
    expect pit_adv2.ok to be yes
    expect pit_adv2.pit.advances to be MAX_ELAPSED_FS
    expect SimPitHpetClock.pit_is_valid(pit_adv2.pit) to be yes
end

test "pit-hpet-clock: PIT and tick source counters saturate at the bound"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_state to pit
    set pit_state.advances to MAX_ELAPSED_FS
    set pit_state.fires to MAX_ELAPSED_FS
    set pit_adv to SimPitHpetClock.pit_advance_ns(pit_state, 10000000)
    expect pit_adv.ok to be yes
    expect pit_adv.pit.advances to be MAX_ELAPSED_FS
    expect pit_adv.pit.fires to be MAX_ELAPSED_FS
    expect SimPitHpetClock.pit_is_valid(pit_adv.pit) to be yes
    set pit_read to SimPitHpetClock.pit_read(pit_adv.pit)
    set pit_rstate to pit_read.pit
    set pit_rstate.reads to MAX_ELAPSED_FS
    set pit_r2 to SimPitHpetClock.pit_read(pit_rstate)
    expect pit_r2.pit.reads to be MAX_ELAPSED_FS
    expect SimPitHpetClock.pit_is_valid(pit_r2.pit) to be yes

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set s_adv to SimPitHpetClock.tick_source_advance(source, 10000000)
    set s_state to s_adv.source
    set s_state.advances to MAX_ELAPSED_FS
    set s_state.fires to MAX_ELAPSED_FS
    set s_adv2 to SimPitHpetClock.tick_source_advance(s_state, 10000000)
    expect s_adv2.ok to be yes
    expect s_adv2.source.advances to be MAX_ELAPSED_FS
    expect s_adv2.source.fires to be MAX_ELAPSED_FS
    expect SimPitHpetClock.tick_source_is_valid(s_adv2.source) to be yes
    set s_read to SimPitHpetClock.tick_source_read(s_adv2.source)
    set s_rstate to s_read.source
    set s_rstate.reads to MAX_ELAPSED_FS
    set s_read2 to SimPitHpetClock.tick_source_read(s_rstate)
    expect s_read2.source.reads to be MAX_ELAPSED_FS
    expect SimPitHpetClock.tick_source_is_valid(s_read2.source) to be yes

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set c_state to clock
    set c_state.advances to MAX_ELAPSED_FS
    set c_adv to SimPitHpetClock.clock_advance_ns(c_state, 10)
    expect c_adv.ok to be yes
    expect c_adv.clock.advances to be MAX_ELAPSED_FS
    expect SimPitHpetClock.clock_is_valid(c_adv.clock) to be yes
    set c_read to SimPitHpetClock.clock_read(c_adv.clock)
    set c_rstate to c_read.clock
    set c_rstate.reads to MAX_ELAPSED_FS
    set c_read2 to SimPitHpetClock.clock_read(c_rstate)
    expect c_read2.clock.reads to be MAX_ELAPSED_FS
    expect SimPitHpetClock.clock_is_valid(c_read2.clock) to be yes
end

test "pit-hpet-clock: period_fs=1 saturation returns too_large without bricking state"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(1, HPET_COUNTER_SPAN))
    set at_cap to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ELAPSED_NS)
    expect at_cap.ok to be yes
    expect at_cap.hpet.elapsed_fs to be MAX_ELAPSED_FS
    expect at_cap.hpet.total_ticks to be MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(at_cap.hpet) to be yes
    set rolled to SimPitHpetClock.hpet_advance_ns(at_cap.hpet, 1)
    expect rolled.ok to be no
    expect rolled.reason to be "too_large"
    expect rolled.hpet.epochs to be 0
    expect rolled.hpet.elapsed_fs to be MAX_ELAPSED_FS
    expect rolled.hpet.total_ticks to be MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(rolled.hpet) to be yes
    set read to SimPitHpetClock.hpet_read(rolled.hpet)
    expect read.ok to be yes
    expect SimPitHpetClock.hpet_is_valid(read.hpet) to be yes
    set again to SimPitHpetClock.hpet_advance_ns(read.hpet, 10)
    expect again.ok to be no
    expect again.reason to be "too_large"
    expect SimPitHpetClock.hpet_is_valid(again.hpet) to be yes
end

test "pit-hpet-clock: sub-10000 fs rollover boundary is transactional and monotonic"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(1, HPET_COUNTER_SPAN))
    set near to MAX_ELAPSED_FS - 5000
    set hpet.elapsed_fs to near
    set before to SimPitHpetClock.hpet_now_ns(hpet)
    set over to SimPitHpetClock.hpet_advance_fs(hpet, 6000)
    expect over.ok to be no
    expect over.reason to be "too_large"
    expect over.hpet.elapsed_fs to be near
    expect over.hpet.epochs to be 0
    expect SimPitHpetClock.hpet_is_valid(over.hpet) to be yes
    set under to SimPitHpetClock.hpet_advance_fs(hpet, 4000)
    expect under.ok to be yes
    expect under.ticks >= near to be yes
    expect under.ticks <= MAX_ELAPSED_FS to be yes
    expect under.nanoseconds >= before to be yes
    expect under.hpet.elapsed_fs >= near to be yes
    expect SimPitHpetClock.hpet_is_valid(under.hpet) to be yes
    expect SimPitHpetClock.hpet_advance_fs(under.hpet, 0).hpet.total_ticks to be under.hpet.total_ticks
end

test "pit-hpet-clock: clock rollover across the epoch boundary is consistent"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set shifted to clock
    set shifted.last_now_ns to MAX_ELAPSED_NS - 5
    set advanced to SimPitHpetClock.clock_advance_ns(shifted, 10)
    expect advanced.ok to be yes
    expect advanced.nanoseconds to be MAX_ELAPSED_NS + 5
    expect advanced.clock.last_now_ns to be MAX_ELAPSED_NS + 5
    expect advanced.clock.hpet.epochs to be 1
    expect advanced.clock.pit.epochs to be 1
    expect SimPitHpetClock.clock_is_valid(advanced.clock) to be yes

    set capped to SimPitHpetClock.clock_new_with("hpet")
    set capped.last_now_ns to MAX_ELAPSED_FS
    set over to SimPitHpetClock.clock_advance_ns(capped, 1)
    expect over.ok to be no
    expect over.reason to be "too_large"
    expect over.clock.last_now_ns to be MAX_ELAPSED_FS
    expect SimPitHpetClock.clock_is_valid(over.clock) to be yes
end

test "pit-hpet-clock: chunked advances report stopped sources without fake progress"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    set h_stopped to SimPitHpetClock.hpet_advance_ns_chunked(hpet, 1000000)
    expect h_stopped.ok to be yes
    expect h_stopped.reason to be "stopped"
    expect h_stopped.hpet.elapsed_fs to be 0
    expect h_stopped.fires to be 0

    set pit to SimPitHpetClock.pit_new(100)
    set p_stopped to SimPitHpetClock.pit_advance_ns_chunked(pit, 1000000)
    expect p_stopped.ok to be yes
    expect p_stopped.reason to be "stopped"
    expect p_stopped.pit.elapsed_ns to be 0
    expect p_stopped.fires to be 0
end

test "pit-hpet-clock: raw read helpers repair zero periods to match stats"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    set hpet.period_fs to 0
    expect SimPitHpetClock.hpet_read(hpet).period_fs to be DEFAULT_HPET_PERIOD_FS
    expect SimPitHpetClock.hpet_stats(hpet).period_fs to be DEFAULT_HPET_PERIOD_FS

    set pit to SimPitHpetClock.pit_new(100)
    set pit.period_ns to 0
    expect SimPitHpetClock.pit_read(pit).period_ns to be 10000000
    expect SimPitHpetClock.pit_stats(pit).period_ns to be 10000000

    set source to SimPitHpetClock.tick_source_new(100)
    set source.period_ns to 0
    expect SimPitHpetClock.tick_source_period_ns(source) to be 10000000
    expect SimPitHpetClock.tick_source_stats(source).period_ns to be 10000000
end

test "pit-hpet-clock: malformed alarm records are rejected and remain immutable"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set bad to hpet
    set bad.alarms to [{at: 1.5, fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    expect SimPitHpetClock.hpet_advance_ns(bad, 1).reason to be "bad_hpet"
    set bad.alarms to [{at: 5, fired: yes}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be yes
    expect SimPitHpetClock.hpet_pending_alarms(bad) to be 0
    set bad.alarms to [{at: 5, fired: no}, {at: 10, fired: no}]
    set fired to SimPitHpetClock.hpet_advance_ns(bad, 5)
    expect fired.fires to be 1
    expect fired.hpet.alarms[0].fired to be yes
    expect fired.hpet.alarms[1].fired to be no
end

test "pit-hpet-clock: out-of-range numeric inputs keep source records valid"
    import SimPitHpetClock
    set over_max to MAX_ELAPSED_FS * 2
    set under_min to 0 - (MAX_ELAPSED_FS * 2)
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_ns(hpet, over_max).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns(hpet, under_min).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns(hpet, 1.5).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_fs(hpet, over_max).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_fs(hpet, under_min).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_set_alarm(hpet, over_max).reason to be "too_large"
    expect SimPitHpetClock.hpet_set_alarm(hpet, under_min).reason to be "bad_at"
    expect SimPitHpetClock.hpet_set_alarm(hpet, -1).reason to be "in_past"
    expect SimPitHpetClock.hpet_is_valid(hpet) to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_advance_ns(pit, over_max).reason to be "bad_ns"
    expect SimPitHpetClock.pit_advance_ns(pit, under_min).reason to be "bad_ns"
    expect SimPitHpetClock.pit_set_alarm(pit, under_min).reason to be "bad_at"
    expect SimPitHpetClock.pit_is_valid(pit) to be yes

    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_advance_ns(clock, under_min).reason to be "bad_ns"
    expect SimPitHpetClock.clock_advance_ns(clock, over_max).reason to be "bad_ns"
    expect SimPitHpetClock.clock_set_alarm(clock, under_min).reason to be "bad_at"
    expect SimPitHpetClock.clock_is_valid(clock) to be yes
    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    expect SimPitHpetClock.tick_source_advance(source, under_min).reason to be "bad_ns"
    expect SimPitHpetClock.tick_source_advance(source, over_max).reason to be "bad_ns"
    expect SimPitHpetClock.tick_source_is_valid(source) to be yes
end

test "pit-hpet-clock: MAX_EPOCHS saturation returns too_large transactionally"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.epochs to MAX_EPOCHS - 1
    set hpet.elapsed_fs to MAX_ELAPSED_FS
    set before_hpet to SimPitHpetClock.hpet_now_ns(hpet)
    set rolled_hpet to SimPitHpetClock.hpet_advance_ns(hpet, 10)
    expect rolled_hpet.ok to be yes
    expect rolled_hpet.hpet.epochs to be MAX_EPOCHS
    expect rolled_hpet.ticks to be rolled_hpet.hpet.total_ticks
    expect rolled_hpet.nanoseconds to be SimPitHpetClock.hpet_now_ns(rolled_hpet.hpet)
    expect SimPitHpetClock.hpet_now_ns(rolled_hpet.hpet) >= before_hpet to be yes
    set maxed_hpet to rolled_hpet.hpet
    set maxed_hpet.elapsed_fs to MAX_ELAPSED_FS
    set again_hpet to SimPitHpetClock.hpet_advance_ns(maxed_hpet, 10)
    expect again_hpet.ok to be no
    expect again_hpet.reason to be "too_large"
    expect again_hpet.hpet.epochs to be MAX_EPOCHS
    expect again_hpet.hpet.elapsed_fs to be MAX_ELAPSED_FS
    expect again_hpet.hpet.total_ticks to be maxed_hpet.total_ticks
    expect again_hpet.ticks to be again_hpet.hpet.total_ticks
    expect again_hpet.nanoseconds to be SimPitHpetClock.hpet_now_ns(again_hpet.hpet)
    expect SimPitHpetClock.hpet_now_ns(again_hpet.hpet) >= SimPitHpetClock.hpet_now_ns(rolled_hpet.hpet) to be yes
    expect SimPitHpetClock.hpet_is_valid(again_hpet.hpet) to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.epochs to MAX_EPOCHS
    set pit.elapsed_ns to MAX_ELAPSED_NS
    set before_pit to SimPitHpetClock.pit_now_ns(pit)
    set rolled_pit to SimPitHpetClock.pit_advance_ns(pit, 10)
    expect rolled_pit.ok to be no
    expect rolled_pit.reason to be "too_large"
    expect rolled_pit.pit.epochs to be MAX_EPOCHS
    expect rolled_pit.pit.elapsed_ns to be MAX_ELAPSED_NS
    expect rolled_pit.ticks to be rolled_pit.pit.ticks
    expect rolled_pit.nanoseconds to be SimPitHpetClock.pit_now_ns(rolled_pit.pit)
    expect SimPitHpetClock.pit_now_ns(rolled_pit.pit) >= before_pit to be yes
    expect SimPitHpetClock.pit_is_valid(rolled_pit.pit) to be yes

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set source.epochs to MAX_EPOCHS
    set source.elapsed_ns to MAX_ELAPSED_NS
    set before_source to SimPitHpetClock.tick_source_now_ns(source)
    set rolled_source to SimPitHpetClock.tick_source_advance(source, 10)
    expect rolled_source.ok to be no
    expect rolled_source.reason to be "too_large"
    expect rolled_source.source.epochs to be MAX_EPOCHS
    expect rolled_source.source.elapsed_ns to be MAX_ELAPSED_NS
    expect rolled_source.ticks to be rolled_source.source.ticks
    expect rolled_source.nanoseconds to be SimPitHpetClock.tick_source_now_ns(rolled_source.source)
    expect SimPitHpetClock.tick_source_now_ns(rolled_source.source) >= before_source to be yes
    expect SimPitHpetClock.tick_source_is_valid(rolled_source.source) to be yes
end

test "pit-hpet-clock: alarms arm and fire after crossing the per-epoch ceiling"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_at_cap to SimPitHpetClock.hpet_advance_ns_chunked(hpet, MAX_ELAPSED_NS)
    set hpet_after to SimPitHpetClock.hpet_advance_ns(hpet_at_cap.hpet, 1)
    expect hpet_after.hpet.epochs to be 1
    set hpet_armed to SimPitHpetClock.hpet_set_alarm(hpet_after.hpet, MAX_ELAPSED_NS + 100)
    expect hpet_armed.ok to be yes
    set hpet_fired to SimPitHpetClock.hpet_advance_ns(hpet_armed.hpet, 99)
    expect hpet_fired.fires to be 1
    expect hpet_fired.hpet.alarm_hits to be 1
    expect hpet_fired.hpet.last_alarm to be MAX_ELAPSED_NS + 100

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_at_cap to SimPitHpetClock.pit_advance_ns_chunked(pit, MAX_ELAPSED_NS)
    set pit_after to SimPitHpetClock.pit_advance_ns(pit_at_cap.pit, 1)
    expect pit_after.pit.epochs to be 1
    set pit_armed to SimPitHpetClock.pit_set_alarm(pit_after.pit, MAX_ELAPSED_NS + 100)
    expect pit_armed.ok to be yes
    set pit_fired to SimPitHpetClock.pit_advance_ns(pit_armed.pit, 99)
    expect pit_fired.pit.alarm_hits to be 1
    expect pit_fired.pit.last_alarm to be MAX_ELAPSED_NS + 100

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock_hpet to clock.hpet
    set clock_hpet.epochs to 1
    set clock_hpet.elapsed_fs to 100 * FS_PER_NS
    set clock.hpet to clock_hpet
    set clock_pit to clock.pit
    set clock_pit.epochs to 1
    set clock_pit.elapsed_ns to 100
    set clock.pit to clock_pit
    expect SimPitHpetClock.clock_now_ns(clock) to be MAX_ELAPSED_NS + 100
    set clock_armed to SimPitHpetClock.clock_set_alarm(clock, MAX_ELAPSED_NS + 200)
    expect clock_armed.ok to be yes
    set clock_fired to SimPitHpetClock.clock_advance_ns(clock_armed.clock, 100)
    expect clock_fired.ok to be yes
    expect clock_fired.fires to be 1
    expect clock_fired.clock.alarm_hits to be 1
    expect clock_fired.clock.last_alarm to be MAX_ELAPSED_NS + 200
end

test "pit-hpet-clock: saturated alarm and tick counters still report real events"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.alarm_hits to MAX_ELAPSED_FS
    set hpet_armed to SimPitHpetClock.hpet_set_alarm(hpet, 10)
    set hpet_fired to SimPitHpetClock.hpet_advance_ns(hpet_armed.hpet, 10)
    expect hpet_fired.ok to be yes
    expect hpet_fired.fires to be 1
    expect hpet_fired.hpet.alarm_hits to be MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(hpet_fired.hpet) to be yes

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.alarm_hits to MAX_ELAPSED_FS
    set clock_armed to SimPitHpetClock.clock_set_alarm(clock, 10)
    set clock_fired to SimPitHpetClock.clock_advance_ns(clock_armed.clock, 10)
    expect clock_fired.ok to be yes
    expect clock_fired.fires to be 1
    expect clock_fired.clock.alarm_hits to be MAX_ELAPSED_FS
    expect SimPitHpetClock.clock_is_valid(clock_fired.clock) to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.epochs to 1
    set pit.tick_base to MAX_ELAPSED_FS
    set pit.ticks to MAX_ELAPSED_FS
    set pit_adv to SimPitHpetClock.pit_advance_ns(pit, 10000000)
    expect pit_adv.ok to be no
    expect pit_adv.reason to be "too_large"
    expect pit_adv.pit.ticks to be MAX_ELAPSED_FS
    expect pit_adv.pit.ticks >= pit.ticks to be yes
    expect SimPitHpetClock.pit_is_valid(pit_adv.pit) to be yes

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set source.epochs to 1
    set source.tick_base to MAX_ELAPSED_FS
    set source.ticks to MAX_ELAPSED_FS
    set source_adv to SimPitHpetClock.tick_source_advance(source, 10000000)
    expect source_adv.ok to be no
    expect source_adv.reason to be "too_large"
    expect source_adv.source.ticks to be MAX_ELAPSED_FS
    expect source_adv.source.ticks >= source.ticks to be yes
    expect SimPitHpetClock.tick_source_is_valid(source_adv.source) to be yes
end

test "pit-hpet-clock: tick remainders and large rebases are validated and normalized"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.tick_remainder_fs to MAX_ELAPSED_FS
    expect SimPitHpetClock.clock_is_valid(clock) to be no
    expect SimPitHpetClock.clock_tick(clock).reason to be "bad_clock"
    expect SimPitHpetClock.clock_advance_ns(clock, 1).reason to be "bad_clock"
    set clock.tick_remainder_fs to FS_PER_NS
    expect SimPitHpetClock.clock_is_valid(clock) to be no
    set clock.tick_remainder_fs to FS_PER_NS - 1
    expect SimPitHpetClock.clock_is_valid(clock) to be yes

    set big_clock to SimPitHpetClock.clock_new_with("hpet")
    set big_hpet to big_clock.hpet
    set big_hpet.epochs to 2
    set big_hpet.elapsed_fs to 7 * FS_PER_NS
    set big_clock.hpet to big_hpet
    set big to MAX_ELAPSED_NS * 2 + 7
    expect SimPitHpetClock.clock_now_ns(big_clock) to be big
    set switched to SimPitHpetClock.clock_set_source(big_clock, "pit")
    expect switched.ok to be yes
    expect switched.reason to be "ok"
    expect switched.rebased_ns to be big
    expect switched.clock.pit.epochs to be 2
    expect switched.clock.pit.elapsed_ns to be 7
    expect SimPitHpetClock.clock_now_ns(switched.clock) to be big
    expect SimPitHpetClock.clock_is_valid(switched.clock) to be yes

    set huge_clock to SimPitHpetClock.clock_new_with("hpet")
    set huge_hpet to huge_clock.hpet
    set huge_hpet.epochs to MAX_EPOCHS
    set huge_clock.hpet to huge_hpet
    expect SimPitHpetClock.clock_now_ns(huge_clock) to be MAX_TIMELINE_NS
    set huge_switch to SimPitHpetClock.clock_set_source(huge_clock, "pit")
    expect huge_switch.ok to be yes
    expect huge_switch.rebased_ns to be MAX_TIMELINE_NS
    expect huge_switch.clock.pit.epochs to be MAX_EPOCHS
    expect SimPitHpetClock.clock_now_ns(huge_switch.clock) to be MAX_TIMELINE_NS
    expect SimPitHpetClock.clock_is_valid(huge_switch.clock) to be yes
end

test "pit-hpet-clock: copies deep-copy alarms and reject malformed input"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_armed to SimPitHpetClock.hpet_set_alarm(hpet, 100000000)
    set hpet_copied to SimPitHpetClock.hpet_copy(hpet_armed.hpet)
    set copied_alarm to hpet_copied.alarms[0]
    set copied_alarm.at to 999999999
    expect hpet_armed.hpet.alarms[0].at to be 100000000
    expect length(hpet_copied.alarms) to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_armed to SimPitHpetClock.pit_set_alarm(pit, 10000000)
    set pit_copied to SimPitHpetClock.pit_copy(pit_armed.pit)
    set copied_pit_alarm to pit_copied.alarms[0]
    set copied_pit_alarm.at to 99999999
    expect pit_armed.pit.alarms[0].at to be 10000000

    expect SimPitHpetClock.hpet_copy(nothing) to be nothing
    expect SimPitHpetClock.pit_copy(nothing) to be nothing
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock_armed to SimPitHpetClock.clock_set_alarm(clock, 500)
    expect length(clock.alarms) to be 0
    expect length(clock_armed.clock.alarms) to be 1
    set sequence to SimPitHpetClock.clock_advance_ns(clock_armed.clock, 100)
    expect length(sequence.clock.alarms) to be 1
    expect length(clock_armed.clock.alarms) to be 1
end

test "pit-hpet-clock: malformed counters repair through public sync without aliasing"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    set hpet.total_ticks to -5
    set hpet.elapsed_fs to 1.5
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    set synced to SimPitHpetClock.hpet_sync(hpet)
    expect synced.elapsed_fs to be 0
    expect synced.total_ticks to be 0
    expect SimPitHpetClock.hpet_is_valid(synced) to be yes
    expect hpet.elapsed_fs to be 1.5
end

test "pit-hpet-clock: malformed receivers are rejected by public APIs before dereference"
    import SimPitHpetClock
    expect SimPitHpetClock.hpet_now_ns(nothing) to be 0
    expect SimPitHpetClock.hpet_advance_ns(5, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_set_alarm({}, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.pit_now_ns(5) to be 0
    expect SimPitHpetClock.pit_advance_ns(5, 1).reason to be "bad_pit"
    expect SimPitHpetClock.pit_set_alarm({}, 1).reason to be "bad_pit"
    expect SimPitHpetClock.tick_source_read(5).reason to be "bad_source"
    expect SimPitHpetClock.clock_advance_ns(5, 1).reason to be "bad_clock"
    expect SimPitHpetClock.clock_set_source(5, "pit").reason to be "bad_clock"
    expect SimPitHpetClock.clock_ack_alarm(5, 0).reason to be "bad_clock"
end

test "pit-hpet-clock: clock_reset is immutable and leaves the source clock untouched"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set armed to SimPitHpetClock.clock_set_alarm(clock, 500)
    set advanced to SimPitHpetClock.clock_advance_ns(armed.clock, 100)
    expect advanced.ok to be yes
    set source_advances to advanced.clock.advances
    set source_now to advanced.clock.last_now_ns
    set source_hpet_fs to advanced.clock.hpet.elapsed_fs
    expect source_advances to be 1
    expect source_now to be 100

    set reset to SimPitHpetClock.clock_reset(advanced.clock)
    expect advanced.clock.advances to be source_advances
    expect advanced.clock.last_now_ns to be source_now
    expect advanced.clock.hpet.elapsed_fs to be source_hpet_fs
    expect length(advanced.clock.alarms) to be 1

    expect reset.advances to be 0
    expect reset.last_now_ns to be 0
    expect reset.hpet.elapsed_fs to be 0
    expect reset.pit.elapsed_ns to be 0
    expect length(reset.alarms) to be 0
    expect SimPitHpetClock.clock_is_valid(reset) to be yes
    expect SimPitHpetClock.clock_now_ns(reset) to be 0

    set reset_alarm to SimPitHpetClock.clock_set_alarm(reset, 10)
    expect length(reset_alarm.clock.alarms) to be 1
    expect length(reset.alarms) to be 0
    expect SimPitHpetClock.clock_reset(nothing) to be nothing
    expect SimPitHpetClock.clock_reset(5) to be 5
end

test "pit-hpet-clock: zero-length chunked advances are no-ops with isolated results"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_zero to SimPitHpetClock.hpet_advance_ns_chunked(hpet, 0)
    expect hpet_zero.ok to be yes
    expect hpet_zero.reason to be "ok"
    expect hpet_zero.fires to be 0
    expect hpet_zero.ticks to be 0
    expect hpet_zero.nanoseconds to be 0
    expect hpet_zero.hpet.elapsed_fs to be 0
    expect hpet_zero.hpet.advances to be 0
    set hpet_zero_hpet to hpet_zero.hpet
    set hpet_zero_hpet.elapsed_fs to 999999
    expect hpet.elapsed_fs to be 0
    expect hpet.advances to be 0

    set stopped_hpet to SimPitHpetClock.hpet_new()
    set stopped_zero to SimPitHpetClock.hpet_advance_ns_chunked(stopped_hpet, 0)
    expect stopped_zero.ok to be yes
    expect stopped_zero.reason to be "stopped"
    set stopped_copy to stopped_zero.hpet
    set stopped_copy.elapsed_fs to 123456
    expect stopped_hpet.elapsed_fs to be 0

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_zero to SimPitHpetClock.pit_advance_ns_chunked(pit, 0)
    expect pit_zero.ok to be yes
    expect pit_zero.reason to be "ok"
    expect pit_zero.ticks to be 0
    expect pit_zero.nanoseconds to be 0
    expect pit_zero.pit.elapsed_ns to be 0
    set pit_zero_pit to pit_zero.pit
    set pit_zero_pit.elapsed_ns to 777
    expect pit.elapsed_ns to be 0

    set stopped_pit to SimPitHpetClock.pit_new(100)
    set stopped_pit_zero to SimPitHpetClock.pit_advance_ns_chunked(stopped_pit, 0)
    expect stopped_pit_zero.reason to be "stopped"
    set stopped_pit_copy to stopped_pit_zero.pit
    set stopped_pit_copy.elapsed_ns to 321
    expect stopped_pit.elapsed_ns to be 0

    expect SimPitHpetClock.hpet_advance_ns_chunked(nothing, 0).ok to be no
    expect SimPitHpetClock.hpet_advance_ns_chunked(nothing, 0).reason to be "bad_hpet"
    expect SimPitHpetClock.pit_advance_ns_chunked(nothing, 0).ok to be no
    expect SimPitHpetClock.pit_advance_ns_chunked(nothing, 0).reason to be "bad_pit"
    expect SimPitHpetClock.hpet_advance_ns_chunked(hpet, -1).reason to be "bad_ns"
    expect SimPitHpetClock.pit_advance_ns_chunked(pit, -1).reason to be "bad_ns"
end

test "pit-hpet-clock: alarm reads yield detached copies and deep copies stay isolated"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set armed to SimPitHpetClock.hpet_set_alarm(hpet, 100000000)
    set original to armed.hpet
    set detached to original.alarms[0]
    set detached.at to 424242
    expect detached.at to be 424242
    expect original.alarms[0].at to be 100000000

    set copied to SimPitHpetClock.hpet_copy(original)
    expect copied.alarms[0].at to be 100000000
    set copied_alarm to copied.alarms[0]
    set copied_alarm.at to 777777
    expect copied_alarm.at to be 777777
    expect copied.alarms[0].at to be 100000000
    expect original.alarms[0].at to be 100000000

    set appended to SimPitHpetClock.hpet_set_alarm(copied, 999999999)
    expect length(appended.hpet.alarms) to be 2
    expect length(copied.alarms) to be 1
    expect length(original.alarms) to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_armed to SimPitHpetClock.pit_set_alarm(pit, 10000000)
    set pit_original to pit_armed.pit
    set pit_copied to SimPitHpetClock.pit_copy(pit_original)
    set pit_copied_alarm to pit_copied.alarms[0]
    set pit_copied_alarm.at to 555555
    expect pit_copied_alarm.at to be 555555
    expect pit_copied.alarms[0].at to be 10000000
    expect pit_original.alarms[0].at to be 10000000
    set pit_appended to SimPitHpetClock.pit_set_alarm(pit_copied, 20000000)
    expect length(pit_appended.pit.alarms) to be 2
    expect length(pit_original.alarms) to be 1
end

test "pit-hpet-clock: fractional tick remainders and epoch jumps preserve carries exactly"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set half to SimPitHpetClock.hpet_advance_ns(hpet, 5)
    expect half.ok to be yes
    expect half.ticks to be 0
    expect half.hpet.elapsed_fs to be 5000000
    expect half.nanoseconds to be 5
    set whole to SimPitHpetClock.hpet_advance_ns(half.hpet, 5)
    expect whole.ticks to be 1
    expect whole.hpet.elapsed_fs to be 10000000
    expect whole.hpet.counter to be 1
    expect whole.nanoseconds to be 10

    set near_cap to MAX_ELAPSED_FS - 1000000
    set capped to SimPitHpetClock.hpet_copy(hpet)
    set capped.elapsed_fs to near_cap
    set at_cap to SimPitHpetClock.hpet_advance_ns(capped, 1)
    expect at_cap.ok to be yes
    expect at_cap.hpet.elapsed_fs to be MAX_ELAPSED_FS
    expect at_cap.hpet.epochs to be 0
    set carry_fs to 4096
    set carried to SimPitHpetClock.hpet_advance_fs(at_cap.hpet, carry_fs)
    expect carried.ok to be yes
    expect carried.hpet.epochs to be 1
    expect carried.hpet.elapsed_fs to be carry_fs
    expect carried.nanoseconds to be MAX_ELAPSED_NS

    set jump_base to SimPitHpetClock.hpet_copy(hpet)
    set jump_base.elapsed_fs to MAX_ELAPSED_FS - 3500000
    set jumped to SimPitHpetClock.hpet_advance_ns_unbounded(jump_base, MAX_ELAPSED_NS + 2)
    expect jumped.ok to be yes
    expect jumped.hpet.epochs to be 1
    expect jumped.nanoseconds to be (MAX_ELAPSED_NS * 2) - 2
    expect jumped.nanoseconds to be SimPitHpetClock.hpet_now_ns(jumped.hpet)
    expect jumped.hpet.elapsed_fs < MAX_ELAPSED_FS to be yes
    expect jumped.hpet.elapsed_fs > MAX_ELAPSED_FS - 10000000 to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_half to SimPitHpetClock.pit_advance_ns(pit, 5000000)
    expect pit_half.ticks to be 0
    expect pit_half.nanoseconds to be 5000000
    set pit_whole to SimPitHpetClock.pit_advance_ns(pit_half.pit, 5000000)
    expect pit_whole.ticks to be 1
    expect pit_whole.pit.elapsed_ns to be 10000000
    expect pit_whole.nanoseconds to be 10000000
end

test "pit-hpet-clock: clock horizon boundary rejects overflow without mutating the source"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.last_now_ns to MAX_TIMELINE_NS - 2048
    set source_now to clock.last_now_ns
    set at_horizon to SimPitHpetClock.clock_advance_ns(clock, 2048)
    expect at_horizon.ok to be yes
    expect at_horizon.clock.last_now_ns to be MAX_TIMELINE_NS
    expect SimPitHpetClock.clock_now_ns(at_horizon.clock) to be MAX_TIMELINE_NS
    expect clock.last_now_ns to be source_now
    expect clock.advances to be 0

    set over to SimPitHpetClock.clock_advance_ns(at_horizon.clock, 1)
    expect over.ok to be no
    expect over.reason to be "too_large"
    expect over.clock.last_now_ns to be MAX_TIMELINE_NS
    expect at_horizon.clock.last_now_ns to be MAX_TIMELINE_NS

    set near to SimPitHpetClock.clock_new_with("hpet")
    set near.last_now_ns to MAX_TIMELINE_NS - 1024
    set exact to SimPitHpetClock.clock_advance_ns(near, 1024)
    expect exact.ok to be yes
    expect exact.clock.last_now_ns to be MAX_TIMELINE_NS
    set past to SimPitHpetClock.clock_advance_ns(near, 2048)
    expect past.ok to be no
    expect past.reason to be "too_large"
    expect near.last_now_ns to be MAX_TIMELINE_NS - 1024
    expect near.advances to be 0
end

test "pit-hpet-clock: public copies isolate state and malformed periods are repaired"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set armed to SimPitHpetClock.hpet_set_alarm(hpet, 100)
    set hpet_cloned to SimPitHpetClock.hpet_copy(armed.hpet)
    expect hpet_cloned.total_ticks to be armed.hpet.total_ticks
    expect length(hpet_cloned.alarms) to be 1
    expect hpet_cloned.alarms[0].at to be 100
    set hpet_cloned.period_fs to 123
    expect armed.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_adv to SimPitHpetClock.pit_advance_ns(pit, 25000000)
    set pit_cloned to SimPitHpetClock.pit_copy(pit_adv.pit)
    expect pit_cloned.ticks to be pit_adv.pit.ticks
    expect pit_cloned.elapsed_ns to be pit_adv.pit.elapsed_ns
    set pit_cloned.period_ns to 1
    expect pit_adv.pit.period_ns to be 10000000

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock_armed to SimPitHpetClock.clock_set_alarm(clock, 500)
    set clock_adv to SimPitHpetClock.clock_advance_ns(clock_armed.clock, 100)
    set clock_cloned to SimPitHpetClock.clock_reset(clock_adv.clock)
    expect clock_adv.clock.last_now_ns to be 100
    expect length(clock_adv.clock.alarms) to be 1
    expect length(clock_cloned.alarms) to be 0

    set bad_hpet to SimPitHpetClock.hpet_new()
    set bad_hpet.period_fs to 0
    set bad_hpet.tick_capacity to 0
    set repaired_hpet to SimPitHpetClock.hpet_sync(bad_hpet)
    expect repaired_hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect repaired_hpet.tick_capacity to be HPET_COUNTER_SPAN
    set over_hpet to SimPitHpetClock.hpet_new()
    set over_hpet.period_fs to MAX_PERIOD_FS * 4
    set over_hpet.tick_capacity to MAX_TICK_CAPACITY * 4
    set repaired_over to SimPitHpetClock.hpet_sync(over_hpet)
    expect repaired_over.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect repaired_over.tick_capacity to be HPET_COUNTER_SPAN

    set bad_pit to SimPitHpetClock.pit_new(1000)
    set bad_pit.period_ns to 0
    expect SimPitHpetClock.pit_is_valid(bad_pit) to be no
    set repaired_pit to SimPitHpetClock.pit_start(bad_pit)
    expect repaired_pit.period_ns to be 1000000
    set bad_source to SimPitHpetClock.tick_source_new(1000)
    set bad_source.period_ns to 0
    expect SimPitHpetClock.tick_source_is_valid(bad_source) to be no
    set repaired_source to SimPitHpetClock.tick_source_start(bad_source)
    expect repaired_source.period_ns to be 1000000
end

test "pit-hpet-clock: unbounded PIT advance validates and rolls epoch boundaries"
    import SimPitHpetClock
    expect SimPitHpetClock.pit_advance_ns_unbounded(nothing, 1).ok to be no
    expect SimPitHpetClock.pit_advance_ns_unbounded(nothing, 1).reason to be "bad_pit"
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_advance_ns_unbounded(pit, nothing).reason to be "bad_ns"
    expect SimPitHpetClock.pit_advance_ns_unbounded(pit, "5").reason to be "bad_ns"
    expect SimPitHpetClock.pit_advance_ns_unbounded(pit, -1).reason to be "bad_ns"
    set huge to SimPitHpetClock.pit_advance_ns_unbounded(pit, MAX_TIMELINE_NS + 2048)
    expect huge.ok to be no
    expect huge.reason to be "bad_ns"
    expect huge.pit.elapsed_ns to be 0

    set stopped_pit to SimPitHpetClock.pit_new(100)
    set stopped_result to SimPitHpetClock.pit_advance_ns_unbounded(stopped_pit, MAX_ELAPSED_NS + 5)
    expect stopped_result.ok to be yes
    expect stopped_result.reason to be "stopped"
    expect stopped_result.pit.elapsed_ns to be 0

    set rolled to SimPitHpetClock.pit_advance_ns_unbounded(pit, MAX_ELAPSED_NS + 5)
    expect rolled.ok to be yes
    expect rolled.reason to be "ok"
    expect rolled.pit.epochs to be 1
    expect rolled.pit.elapsed_ns to be 5
    expect rolled.nanoseconds to be MAX_ELAPSED_NS + 5
    expect rolled.ticks > 0 to be yes
    expect SimPitHpetClock.pit_is_valid(rolled.pit) to be yes
    expect pit.elapsed_ns to be 0
end

test "pit-hpet-clock: clock validator rejects unknown sources and malformed nested records"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_is_valid(clock) to be yes
    expect SimPitHpetClock.clock_is_valid(nothing) to be no
    expect SimPitHpetClock.clock_is_valid(5) to be no
    set bad_source to SimPitHpetClock.clock_new_with("hpet")
    set bad_source.source to "tsc"
    expect SimPitHpetClock.clock_is_valid(bad_source) to be no
    expect SimPitHpetClock.clock_set_source(bad_source, "pit").reason to be "bad_clock"
    set broken to SimPitHpetClock.clock_new_with("hpet")
    set broken_pit to SimPitHpetClock.pit_new(100)
    set broken_pit.running to "yes"
    set broken.pit to broken_pit
    expect SimPitHpetClock.clock_is_valid(broken) to be no
    expect SimPitHpetClock.clock_now_ns(broken) to be 0
end

test "pit-hpet-clock: unbounded HPET advance validates inputs, stops and spans epochs"
    import SimPitHpetClock
    expect SimPitHpetClock.hpet_advance_ns_unbounded(nothing, 1).ok to be no
    expect SimPitHpetClock.hpet_advance_ns_unbounded(nothing, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_ns_unbounded(5, 1).reason to be "bad_hpet"
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(DEFAULT_HPET_PERIOD_FS, 8))
    expect SimPitHpetClock.hpet_advance_ns_unbounded(hpet, nothing).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns_unbounded(hpet, "5").reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns_unbounded(hpet, -1).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns_unbounded(hpet, MAX_TIMELINE_NS + 2048).reason to be "bad_ns"
    expect hpet.elapsed_fs to be 0

    set stopped to SimPitHpetClock.hpet_new()
    set stopped_result to SimPitHpetClock.hpet_advance_ns_unbounded(stopped, MAX_ELAPSED_NS + 25)
    expect stopped_result.ok to be yes
    expect stopped_result.reason to be "stopped"
    expect stopped_result.hpet.elapsed_fs to be 0
    expect stopped_result.hpet.epochs to be 0

    set jumped to SimPitHpetClock.hpet_advance_ns_unbounded(hpet, MAX_ELAPSED_NS + 25)
    expect jumped.ok to be yes
    expect jumped.reason to be "ok"
    expect jumped.hpet.epochs to be 1
    expect jumped.nanoseconds to be MAX_ELAPSED_NS + 25
    expect jumped.ticks > hpet.total_ticks to be yes
    expect SimPitHpetClock.hpet_is_valid(jumped.hpet) to be yes
    expect hpet.elapsed_fs to be 0
end

test "pit-hpet-clock: HPET cancel removes pending alarms and validates indices"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set a0 to SimPitHpetClock.hpet_set_alarm(hpet, 100)
    set a1 to SimPitHpetClock.hpet_set_alarm(a0.hpet, 200)
    set cancelled to SimPitHpetClock.hpet_cancel_alarm(a1.hpet, 0)
    expect cancelled.ok to be yes
    expect cancelled.index to be 0
    expect length(cancelled.hpet.alarms) to be 1
    expect length(a1.hpet.alarms) to be 2
    expect cancelled.hpet.alarms[0].at to be 200
    expect SimPitHpetClock.hpet_cancel_alarm(cancelled.hpet, 0).reason to be "bad_index"
    expect SimPitHpetClock.hpet_cancel_alarm(cancelled.hpet, -1).reason to be "bad_index"
    expect SimPitHpetClock.hpet_cancel_alarm(cancelled.hpet, nothing).reason to be "bad_index"
    set fired to SimPitHpetClock.hpet_advance_ns(cancelled.hpet, 200)
    expect fired.fires to be 1
    expect fired.hpet.last_alarm to be 200
end

test "pit-hpet-clock: live clock reads and alias accessors reject malformed receivers"
    import SimPitHpetClock
    expect SimPitHpetClock.clock_live_now_ns(nothing) to be 0
    expect SimPitHpetClock.clock_live_now_ns(5) to be 0
    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_live_now_ns(clock) to be 0
    set stepped to SimPitHpetClock.clock_advance_ns(clock, 123)
    expect SimPitHpetClock.clock_live_now_ns(stepped.clock) to be 123
    set pit_clock to SimPitHpetClock.clock_new_with("pit")
    expect SimPitHpetClock.clock_live_now_ns(pit_clock) to be 0
    set pit_stepped to SimPitHpetClock.clock_advance_ns(pit_clock, 7)
    expect SimPitHpetClock.clock_live_now_ns(pit_stepped.clock) to be 7
    expect SimPitHpetClock.hpet_now_s(nothing) to be 0
    expect SimPitHpetClock.pit_now_s(nothing) to be 0
    expect SimPitHpetClock.clock_now_us(nothing) to be 0
    expect SimPitHpetClock.clock_now_s(nothing) to be 0
    expect SimPitHpetClock.clock_seconds(nothing) to be 0
end

test "pit-hpet-clock: PIT and tick-source reject hz above PIT_BASE_HZ"
    import SimPitHpetClock
    set clamped to SimPitHpetClock.pit_new(PIT_BASE_HZ + 500000)
    expect clamped.hz to be PIT_BASE_HZ
    expect clamped.base_hz to be PIT_BASE_HZ
    expect clamped.period_ns to be 838
    expect SimPitHpetClock.pit_is_valid(clamped) to be yes

    set bad_pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set bad_pit.hz to PIT_BASE_HZ + 1
    expect SimPitHpetClock.pit_is_valid(bad_pit) to be no
    expect SimPitHpetClock.pit_advance_ns(bad_pit, 1).reason to be "bad_pit"

    set bad_source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set bad_source.hz to PIT_BASE_HZ + 1
    expect SimPitHpetClock.tick_source_is_valid(bad_source) to be no
    expect SimPitHpetClock.tick_source_advance(bad_source, 1).reason to be "bad_source"

    set clamped_source to SimPitHpetClock.tick_source_new(NS_PER_SECOND * 10)
    expect clamped_source.hz to be PIT_BASE_HZ
    expect clamped_source.period_ns to be 838
    expect SimPitHpetClock.tick_source_is_valid(clamped_source) to be yes
end

test "pit-hpet-clock: period changes do not retroactively reinterpret counted ticks"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set first to SimPitHpetClock.hpet_advance_ns(hpet, 25)
    expect first.ok to be yes
    expect first.ticks to be 2
    expect first.hpet.tick_remainder_fs to be 5000000

    set slow to first.hpet
    set slow.period_fs to 7000000
    set synced to SimPitHpetClock.hpet_advance_fs(slow, 0)
    expect synced.ok to be yes
    expect synced.hpet.period_fs to be 7000000
    expect synced.ticks to be 2
    expect synced.hpet.tick_remainder_fs to be 5000000

    set second to SimPitHpetClock.hpet_advance_ns(synced.hpet, 2)
    expect second.ok to be yes
    expect second.ticks to be 3
    expect second.hpet.tick_remainder_fs to be 0
    expect second.nanoseconds to be 27
end

test "pit-hpet-clock: one-femtosecond HPET period counts every femtosecond exactly"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(1, HPET_COUNTER_SPAN))
    expect hpet.period_fs to be 1
    expect SimPitHpetClock.hpet_period_ns(hpet) to be 1
    set one to SimPitHpetClock.hpet_advance_fs(hpet, 1)
    expect one.ok to be yes
    expect one.ticks to be 1
    expect one.hpet.tick_remainder_fs to be 0
    expect one.hpet.counter to be 1
    set two to SimPitHpetClock.hpet_advance_fs(one.hpet, 2)
    expect two.ok to be yes
    expect two.ticks to be 3
    expect two.hpet.tick_remainder_fs to be 0
    expect two.nanoseconds to be 0
    expect SimPitHpetClock.hpet_is_valid(two.hpet) to be yes
end

test "pit-hpet-clock: stale alarm indices cannot ack or cancel the wrong generation"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set a0 to SimPitHpetClock.hpet_set_alarm(hpet, 100)
    set a1 to SimPitHpetClock.hpet_set_alarm(a0.hpet, 200)
    expect a0.id to be 0
    expect a1.id to be 1
    set fired to SimPitHpetClock.hpet_advance_ns(a1.hpet, 150)
    expect fired.fires to be 1
    set acked to SimPitHpetClock.hpet_ack_alarm(fired.hpet, a0.id)
    expect acked.ok to be yes
    expect length(acked.hpet.alarms) to be 1
    expect acked.hpet.alarms[0].at to be 200
    expect acked.hpet.alarms[0].id to be 1
    set stale_cancel to SimPitHpetClock.hpet_cancel_alarm(acked.hpet, 0)
    expect stale_cancel.ok to be no
    expect stale_cancel.reason to be "bad_index"
    expect length(stale_cancel.hpet.alarms) to be 1
    expect stale_cancel.hpet.alarms[0].at to be 200
    set fired2 to SimPitHpetClock.hpet_advance_ns(acked.hpet, 100)
    expect fired2.fires to be 1
    set stale_ack to SimPitHpetClock.hpet_ack_alarm(fired2.hpet, 0)
    expect stale_ack.ok to be no
    expect stale_ack.reason to be "bad_index"
    expect length(stale_ack.hpet.alarms) to be 1
    expect stale_ack.hpet.alarms[0].fired to be yes
    set real_ack to SimPitHpetClock.hpet_ack_alarm(fired2.hpet, a1.id)
    expect real_ack.ok to be yes
    expect length(real_ack.hpet.alarms) to be 0

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p0 to SimPitHpetClock.pit_set_alarm(pit, 10000000)
    set p1 to SimPitHpetClock.pit_set_alarm(p0.pit, 20000000)
    set pcancel to SimPitHpetClock.pit_cancel_alarm(p1.pit, p0.id)
    expect pcancel.ok to be yes
    expect length(pcancel.pit.alarms) to be 1
    expect SimPitHpetClock.pit_cancel_alarm(pcancel.pit, 0).reason to be "bad_index"
    expect SimPitHpetClock.pit_cancel_alarm(pcancel.pit, p1.id).ok to be yes
end

test "pit-hpet-clock: alarm deadlines cover the full unified timeline horizon"
    import SimPitHpetClock
    set over_safe to MAX_SAFE_INT + 2048
    set over to MAX_TIMELINE_NS + 2048
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_set_alarm(hpet, MAX_SAFE_INT).ok to be yes
    expect SimPitHpetClock.hpet_set_alarm(hpet, over_safe).ok to be yes
    expect SimPitHpetClock.hpet_set_alarm(hpet, MAX_TIMELINE_NS).ok to be yes
    expect SimPitHpetClock.hpet_set_alarm(hpet, over).ok to be no
    expect SimPitHpetClock.hpet_set_alarm(hpet, over).reason to be "too_large"
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    expect SimPitHpetClock.pit_set_alarm(pit, MAX_SAFE_INT).ok to be yes
    expect SimPitHpetClock.pit_set_alarm(pit, over_safe).ok to be yes
    expect SimPitHpetClock.pit_set_alarm(pit, MAX_TIMELINE_NS).ok to be yes
    expect SimPitHpetClock.pit_set_alarm(pit, over).ok to be no
    expect SimPitHpetClock.pit_set_alarm(pit, over).reason to be "too_large"
    set clock to SimPitHpetClock.clock_new_with("hpet")
    expect SimPitHpetClock.clock_set_alarm(clock, MAX_SAFE_INT).ok to be yes
    expect SimPitHpetClock.clock_set_alarm(clock, over_safe).ok to be yes
    expect SimPitHpetClock.clock_set_alarm(clock, MAX_TIMELINE_NS).ok to be yes
    expect SimPitHpetClock.clock_set_alarm(clock, over).ok to be no
    expect SimPitHpetClock.clock_set_alarm(clock, over).reason to be "too_large"
    set bad to SimPitHpetClock.hpet_new()
    set bad.alarms to [{at: MAX_TIMELINE_NS, fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be yes
    set bad.alarms to [{at: over, fired: no}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
    set bad.alarms to [{at: MAX_TIMELINE_NS, fired: no, id: MAX_SAFE_INT - 1}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be yes
    set bad.alarms to [{at: MAX_TIMELINE_NS, fired: no, id: MAX_SAFE_INT}]
    expect SimPitHpetClock.hpet_is_valid(bad) to be no
end

test "pit-hpet-clock: alarms remain schedulable after simulated time passes MAX_SAFE_INT"
    import SimPitHpetClock
    set far_ns to MAX_SAFE_INT + 4096
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_far to SimPitHpetClock.hpet_advance_ns_unbounded(hpet, far_ns)
    expect hpet_far.ok to be yes
    expect hpet_far.nanoseconds > MAX_SAFE_INT to be yes
    set hpet_alarm to SimPitHpetClock.hpet_set_alarm(hpet_far.hpet, hpet_far.nanoseconds + 1000000000)
    expect hpet_alarm.ok to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_far to SimPitHpetClock.pit_advance_ns_unbounded(pit, far_ns)
    expect pit_far.ok to be yes
    expect pit_far.nanoseconds > MAX_SAFE_INT to be yes
    set pit_alarm to SimPitHpetClock.pit_set_alarm(pit_far.pit, pit_far.nanoseconds + 1000000000)
    expect pit_alarm.ok to be yes

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.last_now_ns to far_ns
    set clock_alarm to SimPitHpetClock.clock_set_alarm(clock, far_ns + 1000000000)
    expect clock_alarm.ok to be yes
end

test "pit-hpet-clock: near-horizon rounding cannot report ok with zero progress"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set near to MAX_TIMELINE_NS - 1024
    set sum_split to SimPitHpetClock.split_add(SimPitHpetClock.split_from_count(near), SimPitHpetClock.split_from_count(1))
    expect SimPitHpetClock.split_to_num_checked(sum_split).ok to be no
    set clock.last_now_ns to near
    set before_advances to clock.advances
    set stuck to SimPitHpetClock.clock_advance_ns(clock, 1)
    expect stuck.ok to be no
    expect stuck.reason to be "too_large"
    expect stuck.clock.last_now_ns to be near
    expect stuck.clock.advances to be before_advances
    expect clock.last_now_ns to be near
    set exact to SimPitHpetClock.clock_advance_ns(clock, 1024)
    expect exact.ok to be yes
    expect exact.clock.last_now_ns to be MAX_TIMELINE_NS
    expect SimPitHpetClock.clock_now_ns(exact.clock) to be MAX_TIMELINE_NS
end

test "pit-hpet-clock: malformed receivers and arguments fuzz to typed failures"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set bad_args to [nothing, yes, no, "bad", [], {}, -1, 1.5, 1e308, 0 - 1e308, MAX_TIMELINE_NS + 2048]
    for each bad in bad_args
        expect SimPitHpetClock.hpet_advance_ns(hpet, bad).ok to be no
        expect SimPitHpetClock.hpet_advance_fs(hpet, bad).ok to be no
        expect SimPitHpetClock.hpet_set_alarm(hpet, bad).ok to be no
        expect SimPitHpetClock.hpet_ack_alarm(hpet, bad).ok to be no
        expect SimPitHpetClock.hpet_cancel_alarm(hpet, bad).ok to be no
        expect SimPitHpetClock.pit_advance_ns(pit, bad).ok to be no
        expect SimPitHpetClock.pit_set_alarm(pit, bad).ok to be no
        expect SimPitHpetClock.pit_ack_alarm(pit, bad).ok to be no
        expect SimPitHpetClock.pit_cancel_alarm(pit, bad).ok to be no
        expect SimPitHpetClock.clock_advance_ns(clock, bad).ok to be no
        expect SimPitHpetClock.clock_set_alarm(clock, bad).ok to be no
        expect SimPitHpetClock.clock_ack_alarm(clock, bad).ok to be no
        expect SimPitHpetClock.clock_cancel_alarm(clock, bad).ok to be no
        expect SimPitHpetClock.tick_source_advance(source, bad).ok to be no
    end
    expect SimPitHpetClock.hpet_is_valid(hpet) to be yes
    expect SimPitHpetClock.pit_is_valid(pit) to be yes
    expect SimPitHpetClock.clock_is_valid(clock) to be yes
    expect SimPitHpetClock.tick_source_is_valid(source) to be yes
    set bad_receivers to [nothing, 5, "x", [], {}, {kind: "hpet"}]
    for each bad_rec in bad_receivers
        expect SimPitHpetClock.hpet_advance_ns(bad_rec, 1).ok to be no
        expect SimPitHpetClock.hpet_set_alarm(bad_rec, 1).ok to be no
        expect SimPitHpetClock.hpet_stats(bad_rec).ok to be no
        expect SimPitHpetClock.hpet_read(bad_rec).ok to be no
        expect SimPitHpetClock.pit_advance_ns(bad_rec, 1).ok to be no
        expect SimPitHpetClock.pit_stats(bad_rec).ok to be no
        expect SimPitHpetClock.clock_advance_ns(bad_rec, 1).ok to be no
        expect SimPitHpetClock.clock_stats(bad_rec).ok to be no
        expect SimPitHpetClock.clock_tick(bad_rec).ok to be no
        expect SimPitHpetClock.tick_source_advance(bad_rec, 1).ok to be no
        expect SimPitHpetClock.tick_source_stats(bad_rec).ok to be no
        expect SimPitHpetClock.hpet_pending_alarms(bad_rec) to be 0
        expect SimPitHpetClock.pit_pending_alarms(bad_rec) to be 0
        expect SimPitHpetClock.clock_pending_alarms(bad_rec) to be 0
    end
end

test "pit-hpet-clock: randomized advances stay valid, monotonic and remainder-bounded"
    import SimPitHpetClock
    set seed to 424242
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set previous_ns to SimPitHpetClock.clock_now_ns(clock)
    set previous_ticks to SimPitHpetClock.clock_ticks(clock)
    set periods to [1, 7, 1000000, 10000000, 123456789, 999999937]
    set step to 0
    while step < 200
        set seed to (seed * 1103515245 + 12345) mod 2147483648
        set delta to (seed mod 997) + 1
        if (step mod 11) is 0 then
            set chosen to (seed mod 6)
            set changed to clock.hpet
            set changed.period_fs to periods[chosen]
            set clock.hpet to changed
            set now_before to SimPitHpetClock.clock_now_ns(clock)
            set ticks_before to clock.hpet.total_ticks
            expect clock.hpet.period_fs to be periods[chosen]
            expect clock.hpet.tick_remainder_fs >= 0 to be yes
            expect clock.hpet.total_ticks to be ticks_before
            expect SimPitHpetClock.clock_now_ns(clock) to be now_before
        end
        if (step mod 13) is 0 then
            set now_here to SimPitHpetClock.clock_now_ns(clock)
            set armed to SimPitHpetClock.clock_set_alarm(clock, now_here + delta)
            expect armed.ok to be yes
            set clock to armed.clock
        end
        set adv to SimPitHpetClock.clock_advance_ns(clock, delta)
        expect adv.ok to be yes
        set clock to adv.clock
        set now_after to SimPitHpetClock.clock_now_ns(clock)
        set ticks_after to SimPitHpetClock.clock_ticks(clock)
        expect now_after >= previous_ns to be yes
        expect now_after > previous_ns to be yes
        expect ticks_after >= previous_ticks to be yes
        expect clock.hpet.tick_remainder_fs >= 0 to be yes
        expect clock.hpet.tick_remainder_fs < clock.hpet.period_fs to be yes
        expect clock.pit.tick_remainder_ns >= 0 to be yes
        expect clock.pit.tick_remainder_ns < clock.pit.period_ns to be yes
        expect SimPitHpetClock.clock_is_valid(clock) to be yes
        expect SimPitHpetClock.hpet_is_valid(clock.hpet) to be yes
        expect SimPitHpetClock.pit_is_valid(clock.pit) to be yes
        set previous_ns to now_after
        set previous_ticks to ticks_after
        set step to step + 1
    end
    set stats to SimPitHpetClock.clock_stats(clock)
    expect stats.advances to be 200
    expect stats.nanoseconds to be previous_ns
end

test "pit-hpet-clock: alarm generations survive firing, acknowledgement and cancellation"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set h0 to SimPitHpetClock.hpet_set_alarm(hpet, 50)
    set h1 to SimPitHpetClock.hpet_set_alarm(h0.hpet, 100)
    set hfired to SimPitHpetClock.hpet_advance_ns(h1.hpet, 50)
    expect hfired.fires to be 1
    expect hfired.hpet.alarms[0].id to be h0.id
    expect hfired.hpet.alarms[1].id to be h1.id
    set hacked to SimPitHpetClock.hpet_ack_alarm(hfired.hpet, h0.id)
    expect hacked.ok to be yes
    expect hacked.hpet.alarms[0].id to be h1.id
    expect SimPitHpetClock.hpet_ack_alarm(hacked.hpet, h0.id).reason to be "bad_index"
    expect SimPitHpetClock.hpet_cancel_alarm(hacked.hpet, h1.id).ok to be yes

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p0 to SimPitHpetClock.pit_set_alarm(pit, 10000000)
    set p1 to SimPitHpetClock.pit_set_alarm(p0.pit, 20000000)
    set pfire to SimPitHpetClock.pit_advance_ns(p1.pit, 10000000)
    expect pfire.pit.alarms[0].id to be p0.id
    expect pfire.pit.alarms[1].id to be p1.id
    set packed to SimPitHpetClock.pit_ack_alarm(pfire.pit, p0.id)
    expect packed.ok to be yes
    expect SimPitHpetClock.pit_ack_alarm(packed.pit, p0.id).reason to be "bad_index"

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set c0 to SimPitHpetClock.clock_set_alarm(clock, 25)
    set c1 to SimPitHpetClock.clock_set_alarm(c0.clock, 75)
    set cfired to SimPitHpetClock.clock_advance_ns(c1.clock, 25)
    expect cfired.clock.alarms[0].id to be c0.id
    expect cfired.clock.alarms[1].id to be c1.id
    set cacked to SimPitHpetClock.clock_ack_alarm(cfired.clock, c0.id)
    expect cacked.ok to be yes
    expect cacked.clock.alarms[0].id to be c1.id
    expect SimPitHpetClock.clock_cancel_alarm(cacked.clock, c0.id).reason to be "bad_index"
    expect SimPitHpetClock.clock_cancel_alarm(cacked.clock, c1.id).ok to be yes
end

test "pit-hpet-clock: HPET accepts exact large femtosecond deltas up to the advance bound"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set large_fs to MAX_SAFE_INT + 2048
    set large to SimPitHpetClock.hpet_advance_fs(hpet, large_fs)
    expect large.ok to be yes
    expect large.reason to be "ok"
    expect large.hpet.elapsed_fs to be large_fs
    set frac to SimPitHpetClock.hpet_advance_fs(hpet, 1.5)
    expect frac.ok to be no
    expect frac.reason to be "bad_fs"
    expect frac.hpet.elapsed_fs to be 0

    set max_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(1000000000, HPET_COUNTER_SPAN))
    set max_adv to SimPitHpetClock.hpet_advance_fs_raw(max_hpet, MAX_ADVANCE_FS)
    expect max_adv.ok to be yes
    expect max_adv.hpet.elapsed_fs to be MAX_ADVANCE_FS
    expect max_adv.ticks to be MAX_ADVANCE_FS / 1000000000
    set huge to SimPitHpetClock.hpet_advance_fs(max_adv.hpet, MAX_ADVANCE_FS * 2)
    expect huge.ok to be no
    expect huge.reason to be "too_large"
    expect huge.hpet.elapsed_fs to be MAX_ADVANCE_FS

    set ns_advance to SimPitHpetClock.hpet_advance_ns(hpet, 10000000000)
    expect ns_advance.ok to be yes
    expect ns_advance.nanoseconds to be 10000000000
    expect ns_advance.ticks to be 1000000000
    expect SimPitHpetClock.hpet_now_ns(ns_advance.hpet) to be 10000000000
end

test "pit-hpet-clock: constructor aliases and lenient validation cover malformed boundaries"
    import SimPitHpetClock
    set alias_hpet to SimPitHpetClock.new_hpet()
    expect alias_hpet.kind to be "hpet"
    expect alias_hpet.running to be no
    expect SimPitHpetClock.hpet_is_valid(alias_hpet) to be yes
    set alias_copy to SimPitHpetClock.new_hpet()
    set alias_copy.period_fs to 2500000
    expect alias_hpet.period_fs to be DEFAULT_HPET_PERIOD_FS

    expect SimPitHpetClock.new_pit(nothing).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.new_pit(-5).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.new_pit(NS_PER_SECOND).hz to be PIT_BASE_HZ
    expect SimPitHpetClock.new_tick_source("fast").period_ns to be 10000000
    expect SimPitHpetClock.new_tick_source(1).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.new_tick_source(1).period_ns to be 10000000
    expect SimPitHpetClock.new_tick_source(18).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.new_tick_source(19).hz to be 19
    expect SimPitHpetClock.new_tick_source(19).period_ns to be 52631578
    expect SimPitHpetClock.new_tick_source(floor(PIT_BASE_HZ / PIT_MAX_DIVISOR)).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.new_pit(1).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.new_pit(1).divisor to be 11932
    expect SimPitHpetClock.new_pit(18).hz to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.new_pit(19).hz to be 19
    expect SimPitHpetClock.new_pit(19).divisor to be 62799
    expect SimPitHpetClock.new_pit(19).period_ns to be 52631578
    expect SimPitHpetClock.new_pit(floor(PIT_BASE_HZ / PIT_MAX_DIVISOR)).hz to be DEFAULT_TICK_HZ

    set clock to SimPitHpetClock.clock_new()
    expect clock.kind to be "clock"
    expect clock.source to be "hpet"
    expect clock.hpet.running to be yes
    expect clock.pit.running to be yes
    expect SimPitHpetClock.clock_is_valid(clock) to be yes
    expect SimPitHpetClock.clock_is_valid_lenient(clock) to be yes
    set loose to clock
    set loose.source to "tsc"
    expect SimPitHpetClock.clock_is_valid(loose) to be no
    expect SimPitHpetClock.clock_is_valid_lenient(loose) to be yes
    set broken to clock
    set broken_pit to broken.pit
    set broken_pit.running to "yes"
    set broken.pit to broken_pit
    expect SimPitHpetClock.clock_is_valid_lenient(broken) to be no
    expect SimPitHpetClock.clock_is_valid_lenient(nothing) to be no

    set raw_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_fs_raw(nothing, 1).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_fs_raw(raw_hpet, -1).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_fs_raw(raw_hpet, nothing).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_fs_raw(raw_hpet, MAX_ADVANCE_FS * 2).reason to be "too_large"
    set raw_ok to SimPitHpetClock.hpet_advance_fs_raw(raw_hpet, 10000000)
    expect raw_ok.ok to be yes
    expect raw_ok.hpet.elapsed_fs to be 10000000
end

test "pit-hpet-clock: numeric guard and count helpers reject malformed boundaries"
    import SimPitHpetClock
    expect SimPitHpetClock.is_integer_value(0) to be yes
    expect SimPitHpetClock.is_integer_value(1.5) to be no
    expect SimPitHpetClock.is_integer_value(nothing) to be no
    expect SimPitHpetClock.is_integer_value("5") to be no
    expect MAX_SAFE_INT to be 9007199254740991
    expect SimPitHpetClock.is_safe_integer(MAX_SAFE_INT) to be yes
    expect SimPitHpetClock.is_safe_integer(MAX_SAFE_INT + 1) to be no
    expect SimPitHpetClock.is_safe_integer(MAX_SAFE_INT + 2048) to be no
    expect SimPitHpetClock.is_safe_integer(1.5) to be no
    expect SimPitHpetClock.is_safe_alarm_id(0) to be yes
    expect SimPitHpetClock.is_safe_alarm_id(-1) to be no
    expect SimPitHpetClock.is_safe_alarm_id(MAX_SAFE_INT - 1) to be yes
    expect SimPitHpetClock.is_safe_alarm_id(MAX_SAFE_INT) to be no
    expect SimPitHpetClock.is_next_alarm_id_value(MAX_SAFE_INT) to be yes
    expect SimPitHpetClock.is_next_alarm_id_value(-1) to be no
    expect SimPitHpetClock.is_flag_value(yes) to be yes
    expect SimPitHpetClock.is_flag_value(no) to be yes
    expect SimPitHpetClock.is_flag_value("yes") to be no
    expect SimPitHpetClock.is_flag_value(nothing) to be no
    expect SimPitHpetClock.is_count_value(0) to be yes
    expect SimPitHpetClock.is_count_value(-1) to be no
    expect SimPitHpetClock.is_count_value(1.5) to be no
    expect SimPitHpetClock.safe_count(7) to be 7
    expect SimPitHpetClock.safe_count(-7) to be 0
    expect SimPitHpetClock.safe_count(1.5) to be 0
    expect SimPitHpetClock.safe_count(nothing) to be 0
    expect SimPitHpetClock.clamp_epochs(3) to be 3
    expect SimPitHpetClock.clamp_epochs(-3) to be 0
    expect SimPitHpetClock.clamp_epochs(MAX_EPOCHS + 100) to be MAX_EPOCHS
    expect SimPitHpetClock.sat_add(MAX_ELAPSED_FS - 1, 10) to be MAX_ELAPSED_FS
    expect SimPitHpetClock.sat_add(5, nothing) to be 5
    expect SimPitHpetClock.sat_mul_add(10, 5, 2) to be 20
    expect SimPitHpetClock.sat_mul_add(10, 0, 2) to be 10
    expect SimPitHpetClock.sat_mul_add(1, MAX_ELAPSED_FS, 2) to be MAX_ELAPSED_FS
end

test "pit-hpet-clock: split and big integer helpers reject malformed limbs and caps"
    import SimPitHpetClock
    set bad_split to SimPitHpetClock.split_from_count(-1)
    expect bad_split.hi to be 0
    expect bad_split.lo to be 0
    set sfc to SimPitHpetClock.split_from_count(SPLIT_BASE + 7)
    expect sfc.hi to be 1
    expect sfc.lo to be 7
    set sa to SimPitHpetClock.split_add({hi: 0, lo: SPLIT_BASE - 1}, {hi: 0, lo: 1})
    expect sa.hi to be 1
    expect sa.lo to be 0
    set ss to SimPitHpetClock.split_sub({hi: 1, lo: 0}, {hi: 0, lo: 1})
    expect ss.hi to be 0
    expect ss.lo to be SPLIT_BASE - 1
    expect SimPitHpetClock.split_cmp({hi: 1, lo: 0}, {hi: 0, lo: SPLIT_BASE - 1}) to be 1
    expect SimPitHpetClock.split_cmp({hi: 0, lo: 1}, {hi: 0, lo: 2}) to be -1
    expect SimPitHpetClock.split_cmp({hi: 0, lo: 2}, {hi: 0, lo: 2}) to be 0
    expect SimPitHpetClock.split_to_num({hi: 0, lo: 5}) to be 5
    expect SimPitHpetClock.split_to_num(nothing) to be 0
    expect SimPitHpetClock.split_to_num_checked({hi: 0, lo: 5}).ok to be yes
    expect SimPitHpetClock.split_to_num_checked({hi: 0, lo: 5}).value to be 5
    expect SimPitHpetClock.split_to_num_checked({hi: 0, lo: SPLIT_BASE}).ok to be no
    expect SimPitHpetClock.split_to_num_checked({hi: 0, lo: -1}).ok to be no
    set stb to SimPitHpetClock.split_to_big({hi: 1, lo: 2})
    expect stb.l0 to be 2
    expect stb.l1 to be 1
    set zero_stb to SimPitHpetClock.split_to_big({hi: -1, lo: 0})
    expect zero_stb.l1 to be 0
    set ba to SimPitHpetClock.big_add({l0: SPLIT_BASE - 1, l1: 0, l2: 0, l3: 0}, {l0: 1, l1: 0, l2: 0, l3: 0})
    expect ba.l0 to be 0
    expect ba.l1 to be 1
    expect SimPitHpetClock.big_cmp({l0: 0, l1: 1, l2: 0, l3: 0}, {l0: SPLIT_BASE - 1, l1: 0, l2: 0, l3: 0}) to be 1
    expect SimPitHpetClock.big_cmp({l0: 0, l1: 0, l2: 0, l3: 0}, {l0: 0, l1: 0, l2: 0, l3: 0}) to be 0
    set bm to SimPitHpetClock.big_mul_small({l0: 1, l1: 0, l2: 0, l3: 0}, SPLIT_BASE)
    expect bm.l0 to be 0
    expect bm.l1 to be 1
    set bad_bm to SimPitHpetClock.big_mul_small({l0: 1, l1: 0, l2: 0, l3: 0}, -1)
    expect bad_bm.l0 to be 0
    set bs to SimPitHpetClock.big_sub({l0: 0, l1: 1, l2: 0, l3: 0}, {l0: 1, l1: 0, l2: 0, l3: 0})
    expect bs.l0 to be SPLIT_BASE - 1
    expect bs.l1 to be 0
    set bsd_overflow to SimPitHpetClock.big_shift_digit({l0: 1, l1: 2, l2: 3, l3: 4}, 5)
    expect bsd_overflow.l0 to be SPLIT_BASE - 1
    expect bsd_overflow.l3 to be SPLIT_BASE - 1
    set bsd to SimPitHpetClock.big_shift_digit({l0: 1, l1: 2, l2: 3, l3: 0}, 5)
    expect bsd.l0 to be 5
    expect bsd.l1 to be 1
    expect bsd.l2 to be 2
    expect bsd.l3 to be 3
    set bts to SimPitHpetClock.big_to_split({l0: 2, l1: 1, l2: 0, l3: 0})
    expect bts.hi to be 1
    expect bts.lo to be 2
    expect SimPitHpetClock.big_to_num({l0: 2, l1: 1, l2: 0, l3: 0}) to be SPLIT_BASE + 2
    expect SimPitHpetClock.big_to_num(nothing) to be 0
    expect SimPitHpetClock.big_to_num_checked({l0: 2, l1: 0, l2: 0, l3: 0}).ok to be yes
    expect SimPitHpetClock.big_to_num_checked({l0: SPLIT_BASE, l1: 0, l2: 0, l3: 0}).ok to be no
    expect SimPitHpetClock.big_to_num_checked({l0: 0, l1: 0, l2: 0, l3: 1}).ok to be no
    set bd to SimPitHpetClock.big_divmod_count({l0: 10, l1: 0, l2: 0, l3: 0}, 3, MAX_ELAPSED_FS)
    expect bd.q to be 3
    expect bd.r to be 1
    expect bd.qok to be yes
    expect SimPitHpetClock.big_divmod_count({l0: 10, l1: 0, l2: 0, l3: 0}, 0, MAX_ELAPSED_FS).qok to be no
    expect SimPitHpetClock.big_divmod_count({l0: -1, l1: 0, l2: 0, l3: 0}, 3, MAX_ELAPSED_FS).qok to be no
    set bdc to SimPitHpetClock.big_divmod_count({l0: 10, l1: 0, l2: 0, l3: 0}, 3, 2)
    expect bdc.capped to be yes
    expect bdc.q to be 2
    set cd to SimPitHpetClock.count_divmod(10, 3, MAX_ELAPSED_FS)
    expect cd.q to be 3
    expect cd.r to be 1
    expect SimPitHpetClock.count_divmod(10, 0, MAX_ELAPSED_FS).qok to be no
    set sd to SimPitHpetClock.split_divmod(SimPitHpetClock.split_from_count(100), 7, 100)
    expect sd.q to be 14
    expect sd.r to be 2
    expect SimPitHpetClock.split_divmod({hi: 0, lo: 1}, 0, 100).qok to be no
    expect SimPitHpetClock.split_divmod(nothing, 7, 100).qok to be no
    expect SimPitHpetClock.exact_add_capped(5, 7, 10) to be 10
    expect SimPitHpetClock.exact_add_capped(2, 3, 10) to be 5
    expect SimPitHpetClock.exact_sub_capped(10, 3, 20) to be 7
    expect SimPitHpetClock.exact_sub_capped(3, 10, 20) to be 0
    expect SimPitHpetClock.exact_sub_capped(100, 3, 10) to be 10
    expect SimPitHpetClock.exact_diff(10, 3) to be 7
    expect SimPitHpetClock.exact_diff(3, 10) to be 0
    expect SimPitHpetClock.exact_diff(nothing, 3) to be 0
    expect SimPitHpetClock.timeline_ns_from_epochs(1, 5) to be MAX_ELAPSED_NS + 5
    expect SimPitHpetClock.timeline_ns_from_epochs(MAX_EPOCHS, 1) to be MAX_TIMELINE_NS
    expect SimPitHpetClock.timeline_ns_from_epochs(-1, -5) to be 0
    set elapsed_hpet to SimPitHpetClock.hpet_new()
    set elapsed_hpet.elapsed_fs to 2500000
    expect SimPitHpetClock.hpet_elapsed_ns(elapsed_hpet) to be 2
    expect SimPitHpetClock.hpet_elapsed_ns(nothing) to be 0
    expect SimPitHpetClock.absolute_ticks(1, 5, 100, 10, 1000) to be 10
    expect SimPitHpetClock.absolute_ticks(1, 5, 100, 0, 1000) to be 0
    expect SimPitHpetClock.absolute_ticks(1, 5, 100, 10, 5) to be 5
end

test "pit-hpet-clock: alarm structure helpers reject malformed entries and flags"
    import SimPitHpetClock
    expect SimPitHpetClock.is_alarm_index_value(-1) to be yes
    expect SimPitHpetClock.is_alarm_index_value(-2) to be no
    expect SimPitHpetClock.is_alarm_index_value(1.5) to be no
    expect SimPitHpetClock.is_alarm_index_value(nothing) to be no
    expect SimPitHpetClock.is_alarm_entry({at: 5, fired: no}) to be yes
    expect SimPitHpetClock.is_alarm_entry({at: 5, fired: yes, id: 1}) to be yes
    expect SimPitHpetClock.is_alarm_entry({at: 5, fired: "no"}) to be no
    expect SimPitHpetClock.is_alarm_entry({at: 5, fired: no, id: -1}) to be no
    expect SimPitHpetClock.is_alarm_entry({at: -1, fired: no}) to be no
    expect SimPitHpetClock.is_alarm_entry(nothing) to be no
    expect SimPitHpetClock.is_alarm_list([]) to be yes
    expect SimPitHpetClock.is_alarm_list([{at: 1, fired: no}]) to be yes
    expect SimPitHpetClock.is_alarm_list([{at: 1, fired: "no"}]) to be no
    expect SimPitHpetClock.is_alarm_list("bad") to be no
    set huge_alarms to []
    set ai to 0
    while ai <= MAX_ALARMS
        set huge_alarms to push(huge_alarms, {at: ai, fired: no})
        set ai to ai + 1
    end
    expect SimPitHpetClock.is_alarm_list(huge_alarms) to be no
    set with_id to SimPitHpetClock.alarm_with_state({at: 5, fired: no, id: 7}, yes)
    expect with_id.fired to be yes
    expect with_id.id to be 7
    set no_id to SimPitHpetClock.alarm_with_state({at: 6, fired: yes}, no)
    expect no_id.fired to be no
    expect SimPitHpetClock.alarm_with_state(5, yes) to be 5
    set mixed to [{at: 1, fired: no}, {at: 2, fired: yes}]
    set pending to SimPitHpetClock.pending_alarm_list(mixed)
    expect length(pending) to be 1
    expect pending[0].at to be 1
    expect length(SimPitHpetClock.pending_alarm_list("bad")) to be 0
    set copied to SimPitHpetClock.copy_alarm_list(mixed)
    expect length(copied) to be 2
    expect copied[1].fired to be yes
    expect length(SimPitHpetClock.copy_alarm_list("bad")) to be 0
    expect SimPitHpetClock.due_alarm_count([{at: 5, fired: no}, {at: 5, fired: yes}, {at: 10, fired: no}], 5) to be 1
    expect SimPitHpetClock.due_alarm_count("bad", 5) to be 0
    expect SimPitHpetClock.due_alarm_count([{at: 5, fired: no}], nothing) to be 0
end

test "pit-hpet-clock: fallback, repair and clone helpers isolate malformed state"
    import SimPitHpetClock
    expect SimPitHpetClock.safe_positive(5, 9) to be 5
    expect SimPitHpetClock.safe_positive(0, 9) to be 9
    expect SimPitHpetClock.safe_positive(-1, 9) to be 9
    expect SimPitHpetClock.safe_positive(1.5, 9) to be 9
    expect SimPitHpetClock.safe_positive(nothing, 9) to be 9
    expect SimPitHpetClock.clamp_positive(7, 9) to be 7
    expect SimPitHpetClock.clamp_positive(0, 9) to be 9
    expect SimPitHpetClock.clamp_bounded(5, 9, 10) to be 5
    expect SimPitHpetClock.clamp_bounded(11, 9, 10) to be 9
    expect SimPitHpetClock.clamp_bounded("wide", 9, 10) to be 9
    expect SimPitHpetClock.pit_rate_for(1000) to be 1000
    expect SimPitHpetClock.pit_rate_for(0) to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.pit_rate_for(PIT_BASE_HZ + 100) to be PIT_BASE_HZ
    expect SimPitHpetClock.pit_divisor_for(1000) to be 1193
    expect SimPitHpetClock.pit_divisor_for(1) to be 0
    expect SimPitHpetClock.pit_divisor_for(18) to be 0
    expect SimPitHpetClock.pit_divisor_for(19) to be 62799
    expect SimPitHpetClock.pit_divisor_for(PIT_BASE_HZ) to be 1
    expect SimPitHpetClock.pit_period_ns_for(1000) to be 1000000
    expect SimPitHpetClock.pit_period_ns_for(0) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(1) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(18) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(19) to be 52631578
    expect SimPitHpetClock.pit_period_ns_for(PIT_BASE_HZ) to be 838
    expect SimPitHpetClock.repair_count(5, 10) to be 5
    expect SimPitHpetClock.repair_count(15, 10) to be 10
    expect SimPitHpetClock.repair_count(-1, 10) to be 0
    expect SimPitHpetClock.repair_count(1.5, 10) to be 0
    expect SimPitHpetClock.repair_count(nothing, 10) to be 0
    set cloned_alarms to SimPitHpetClock.clone_alarm_values([{at: 1, fired: no, id: 3}])
    expect length(cloned_alarms) to be 1
    expect cloned_alarms[0].id to be 3
    expect SimPitHpetClock.clone_alarm_values("bad") to be "bad"
    set extra_field_alarm to {at: 1, fired: no, id: 3, extra: "keep"}
    set cloned_extra to SimPitHpetClock.clone_alarm_values([extra_field_alarm])
    expect length(cloned_extra) to be 1
    expect cloned_extra[0].extra to be "keep"
    set malformed_alarm to {at: "bad", fired: no, id: -2}
    set cloned_malformed to SimPitHpetClock.clone_alarm_values([malformed_alarm])
    expect cloned_malformed[0].at to be "bad"
    expect cloned_malformed[0].id to be -2
    set huge_list to []
    set hli to 0
    while hli <= MAX_ALARMS
        set huge_list to push(huge_list, {at: hli, fired: no})
        set hli to hli + 1
    end
    set cloned_huge to SimPitHpetClock.clone_alarm_values(huge_list)
    expect length(cloned_huge) to be MAX_ALARMS + 1
    set repaired_alarms to SimPitHpetClock.repair_alarm_list([{at: 1, fired: "no"}, {at: "bad", fired: no}, {at: 2, fired: yes, id: 4}])
    expect length(repaired_alarms) to be 2
    expect repaired_alarms[0].fired to be no
    expect repaired_alarms[1].id to be 4
    expect length(SimPitHpetClock.repair_alarm_list("bad")) to be 0
    expect SimPitHpetClock.next_alarm_id_for(3, [{at: 1, fired: no, id: 4}]) to be 5
    expect SimPitHpetClock.next_alarm_id_for(nothing, nothing) to be 0
    expect SimPitHpetClock.next_alarm_id_for(-1, []) to be 0
    set indexed to [{at: 1, fired: no, id: 5}, {at: 2, fired: no, id: 9}]
    expect SimPitHpetClock.alarm_slot_for(indexed, 9) to be 1
    expect SimPitHpetClock.alarm_slot_for(indexed, 0) to be -1
    expect SimPitHpetClock.alarm_slot_for("bad", 0) to be -1
    expect SimPitHpetClock.alarm_slot_for([{at: 1, fired: no}], 0) to be -1
    set without to SimPitHpetClock.alarm_without(indexed, 0)
    expect length(without) to be 1
    expect without[0].id to be 9
    expect length(SimPitHpetClock.alarm_without(indexed, nothing)) to be 2
    expect length(SimPitHpetClock.alarm_without("bad", 0)) to be 0
    expect SimPitHpetClock.hpet_clone(nothing) to be nothing
    expect SimPitHpetClock.hpet_clone(SimPitHpetClock.hpet_new()).kind to be "hpet"
    expect SimPitHpetClock.pit_clone(5) to be 5
    expect SimPitHpetClock.pit_clone(SimPitHpetClock.pit_new(100)).hz to be 100
    expect SimPitHpetClock.tick_source_clone("x") to be "x"
    expect SimPitHpetClock.tick_source_clone(SimPitHpetClock.tick_source_new(100)).hz to be 100
    expect SimPitHpetClock.clock_clone(nothing) to be nothing
    expect SimPitHpetClock.clock_clone(SimPitHpetClock.clock_new()).kind to be "clock"
    expect SimPitHpetClock.hpet_prepare(nothing) to be nothing
    set bad_hpet to SimPitHpetClock.hpet_new()
    set bad_hpet.period_fs to 0
    set bad_hpet.tick_capacity to 0
    set prepared_hpet to SimPitHpetClock.hpet_prepare(bad_hpet)
    expect prepared_hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect prepared_hpet.tick_capacity to be HPET_COUNTER_SPAN
    expect SimPitHpetClock.pit_prepare(5) to be 5
    set bad_pit to SimPitHpetClock.pit_new(100)
    set bad_pit.period_ns to 0
    expect SimPitHpetClock.pit_prepare(bad_pit).period_ns to be 10000000
    expect SimPitHpetClock.tick_source_prepare(nothing) to be nothing
    set bad_source to SimPitHpetClock.tick_source_new(100)
    set bad_source.period_ns to 0
    expect SimPitHpetClock.tick_source_prepare(bad_source).period_ns to be 10000000
end

test "pit-hpet-clock: core validator and internal advance paths handle typed failures"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new()
    expect SimPitHpetClock.clock_core_valid(clock, yes) to be yes
    expect SimPitHpetClock.clock_core_valid(nothing, yes) to be no
    set loose_clock to clock
    set loose_clock.source to "tsc"
    expect SimPitHpetClock.clock_core_valid(loose_clock, yes) to be no
    expect SimPitHpetClock.clock_core_valid(loose_clock, no) to be yes

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_fs_value(nothing, 1, no).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_fs_value(hpet, -1, no).reason to be "bad_fs"
    set bad_alarm_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set bad_alarm_hpet.alarms to "bad"
    expect SimPitHpetClock.hpet_advance_fs_value(bad_alarm_hpet, 1, no).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_fs_value(hpet, 1, yes).ok to be yes
    expect SimPitHpetClock.hpet_advance_fs_value(hpet, MAX_ELAPSED_FS, no).reason to be "too_large"

    set work to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_fs_checked(hpet, work, {l0: -1, l1: 0, l2: 0, l3: 0}, no).reason to be "bad_fs"
    expect SimPitHpetClock.hpet_advance_fs_checked(hpet, SimPitHpetClock.hpet_new(), {l0: 0, l1: 0, l2: 0, l3: 0}, no).reason to be "stopped"
    set over_big to SimPitHpetClock.split_to_big(SimPitHpetClock.split_from_count(MAX_ELAPSED_FS))
    expect SimPitHpetClock.hpet_advance_fs_checked(hpet, work, over_big, no).reason to be "too_large"
    set ok_fs to SimPitHpetClock.hpet_advance_fs_checked(hpet, work, {l0: 10000000, l1: 0, l2: 0, l3: 0}, no)
    expect ok_fs.ok to be yes
    expect ok_fs.hpet.elapsed_fs to be 10000000

    expect SimPitHpetClock.hpet_advance_ns_impl(nothing, 1, no).reason to be "bad_hpet"
    expect SimPitHpetClock.hpet_advance_ns_impl(hpet, -1, no).reason to be "bad_ns"
    expect SimPitHpetClock.hpet_advance_ns_impl(hpet, 1, no).ok to be yes
    expect SimPitHpetClock.hpet_advance_ns_impl(SimPitHpetClock.hpet_new(), 1, no).reason to be "stopped"
    expect SimPitHpetClock.hpet_advance_ns_impl(hpet, MAX_ELAPSED_NS, yes).ok to be yes
end

test "pit-hpet-clock: time projections and tick accessors handle boundary values and stopped sources"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_new()
    set hpet.period_fs to 0
    expect SimPitHpetClock.hpet_period_fs(hpet) to be DEFAULT_HPET_PERIOD_FS
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(2500000, HPET_COUNTER_SPAN))
    set ticked to SimPitHpetClock.hpet_advance_ns(hpet, 1000000000)
    expect ticked.ticks to be 400000000
    expect SimPitHpetClock.hpet_counter(ticked.hpet) to be 400000000
    expect SimPitHpetClock.hpet_now_us(ticked.hpet) to be 1000000
    expect SimPitHpetClock.hpet_now_ms(ticked.hpet) to be 1000
    expect SimPitHpetClock.hpet_seconds(ticked.hpet) to be 1
    expect SimPitHpetClock.hpet_now_s(ticked.hpet) to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(1000))
    set pit_adv to SimPitHpetClock.pit_advance_ns(pit, 999999)
    expect pit_adv.nanoseconds to be 999999
    expect SimPitHpetClock.pit_now_us(pit_adv.pit) to be 999
    expect SimPitHpetClock.pit_now_ms(pit_adv.pit) to be 0
    expect SimPitHpetClock.pit_seconds(pit_adv.pit) to be 0
    expect SimPitHpetClock.pit_now_s(pit_adv.pit) to be 0
    expect SimPitHpetClock.pit_ticks(pit_adv.pit) to be 0
    set pit_sec to SimPitHpetClock.pit_advance_ns(pit_adv.pit, 1000000000 - 999999)
    expect SimPitHpetClock.pit_seconds(pit_sec.pit) to be 1
    expect SimPitHpetClock.pit_ticks(pit_sec.pit) to be 1000

    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(1000))
    set stopped_tick to SimPitHpetClock.tick_source_tick(SimPitHpetClock.tick_source_stop(source))
    expect stopped_tick.ok to be yes
    expect stopped_tick.reason to be "stopped"
    expect stopped_tick.ticks to be 0
    set sec_tick to SimPitHpetClock.tick_source_advance(source, 1000000000)
    expect SimPitHpetClock.tick_source_ticks(sec_tick.source) to be 1000
    expect SimPitHpetClock.tick_source_now_us(sec_tick.source) to be 1000000
    expect SimPitHpetClock.tick_source_now_ms(sec_tick.source) to be 1000
    expect SimPitHpetClock.tick_source_now_s(sec_tick.source) to be 1
    set bad_ticks to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(1000))
    set bad_ticks.ticks to -1
    expect SimPitHpetClock.tick_source_ticks(bad_ticks) to be 0

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock_adv to SimPitHpetClock.clock_advance_ns(clock, 1500000000)
    expect SimPitHpetClock.clock_now_us(clock_adv.clock) to be 1500000
    expect SimPitHpetClock.clock_now_ms(clock_adv.clock) to be 1500
    expect SimPitHpetClock.clock_now_s(clock_adv.clock) to be 1
    expect SimPitHpetClock.clock_seconds(clock_adv.clock) to be 1
    expect SimPitHpetClock.clock_source_now_ns(clock_adv.clock) to be 1500000000
    set clock_pit to SimPitHpetClock.clock_new_with("pit")
    set clock_pit.hpet to SimPitHpetClock.hpet_stop(clock_pit.hpet)
    set clock_pit.pit to SimPitHpetClock.pit_stop(clock_pit.pit)
    expect SimPitHpetClock.clock_source_now_ns(clock_pit) to be 0
    expect SimPitHpetClock.clock_now_ms(clock_pit) to be 0
end

test "pit-hpet-clock: PIT unbounded advances preserve fractional tick remainders across epochs"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set half to SimPitHpetClock.pit_advance_ns(pit, 5000000)
    expect half.ok to be yes
    expect half.ticks to be 0
    expect half.pit.tick_remainder_ns to be 5000000
    set jumped to SimPitHpetClock.pit_advance_ns_unbounded(half.pit, MAX_ELAPSED_NS + 5)
    expect jumped.ok to be yes
    expect jumped.pit.epochs to be 1
    expect jumped.pit.elapsed_ns to be 5000005
    expect jumped.ticks to be 900000
    expect jumped.pit.ticks to be 900000
    expect jumped.pit.tick_remainder_ns to be 5000005
    expect jumped.nanoseconds to be MAX_ELAPSED_NS + 5000005
    expect SimPitHpetClock.pit_is_valid(jumped.pit) to be yes
    set completed to SimPitHpetClock.pit_advance_ns(jumped.pit, 4999995)
    expect completed.ok to be yes
    expect completed.ticks to be 900001
    expect completed.pit.tick_remainder_ns to be 0
end

test "pit-hpet-clock: alarm repair drops negative deadlines and allocates unique safe ids"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.alarms to [{at: -5, fired: no}, {at: 100, fired: no}, {at: 200, fired: yes, id: 7}, {at: 300, fired: no, id: 7}]
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    set synced to SimPitHpetClock.hpet_sync(hpet)
    expect length(synced.alarms) to be 3
    expect synced.alarms[0].at to be 100
    expect synced.alarms[0].id to be 0
    expect synced.alarms[0].fired to be no
    expect synced.alarms[1].id to be 7
    expect synced.alarms[2].id to be 1
    expect SimPitHpetClock.is_alarm_list(synced.alarms) to be yes
    expect SimPitHpetClock.hpet_is_valid(synced) to be yes
    set acked to SimPitHpetClock.hpet_ack_alarm(synced, 7)
    expect acked.ok to be yes
    expect acked.index to be 7
    expect acked.id to be 7
    expect length(acked.hpet.alarms) to be 2

    set repaired to SimPitHpetClock.repair_alarm_list([{at: -1, fired: no}, {at: 10, fired: no}, {at: 20, fired: yes, id: -4}, {at: 30, fired: no, id: 2}, {at: 40, fired: no, id: 2}])
    expect length(repaired) to be 4
    expect repaired[0].id to be 0
    expect repaired[1].id to be 1
    expect repaired[2].id to be 2
    expect repaired[3].id to be 3
    expect SimPitHpetClock.is_alarm_list(repaired) to be yes

    set idless to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set idless.alarms to [{at: 50, fired: no}]
    set prepared to SimPitHpetClock.hpet_prepare(idless)
    expect length(prepared.alarms) to be 1
    expect prepared.alarms[0].id to be 0
    expect SimPitHpetClock.hpet_is_valid(prepared) to be yes
    set advanced to SimPitHpetClock.hpet_advance_ns(idless, 50)
    expect advanced.ok to be yes
    expect advanced.fires to be 1
    expect advanced.hpet.alarms[0].fired to be yes
    expect advanced.hpet.alarms[0].id to be 0
    set removed to SimPitHpetClock.hpet_ack_alarm(advanced.hpet, 0)
    expect removed.ok to be yes
    expect length(removed.hpet.alarms) to be 0
end

test "pit-hpet-clock: id helpers and malformed clones stay bounded and type-safe"
    import SimPitHpetClock
    expect SimPitHpetClock.alarm_id_used("bad", 0) to be no
    expect SimPitHpetClock.alarm_id_used([0, 1], 1) to be yes
    expect SimPitHpetClock.alarm_id_used([0, "bad"], 0) to be no
    expect SimPitHpetClock.alarm_id_used([0, 0 - 1], 0) to be no
    expect SimPitHpetClock.allocate_alarm_id("bad") to be -1
    expect SimPitHpetClock.allocate_alarm_id(nothing) to be -1
    expect SimPitHpetClock.allocate_alarm_id([0, "bad"]) to be -1
    expect SimPitHpetClock.allocate_alarm_id([0, 0 - 1]) to be -1
    expect SimPitHpetClock.allocate_alarm_id([]) to be 0
    expect SimPitHpetClock.allocate_alarm_id([0, 2]) to be 1
    set used_ids to []
    set uid to 0
    while uid < MAX_ALARMS
        set used_ids to push(used_ids, uid)
        set uid to uid + 1
    end
    expect SimPitHpetClock.allocate_alarm_id(used_ids) to be MAX_ALARMS
    set oversized_used to push(used_ids, MAX_ALARMS)
    expect SimPitHpetClock.allocate_alarm_id(oversized_used) to be -1
    expect SimPitHpetClock.alarm_id_used(oversized_used, 0) to be no

    set malformed_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set malformed_hpet.alarms to "corrupt"
    set bad_advance to SimPitHpetClock.hpet_advance_ns(malformed_hpet, 10)
    expect bad_advance.ok to be no
    expect bad_advance.reason to be "bad_hpet"
    expect bad_advance.hpet.alarms to be "corrupt"
    set cloned_bad_hpet to SimPitHpetClock.hpet_clone(malformed_hpet)
    expect cloned_bad_hpet.alarms to be "corrupt"
    set malformed_pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set malformed_pit.alarms to nothing
    set cloned_bad_pit to SimPitHpetClock.pit_clone(malformed_pit)
    expect cloned_bad_pit.alarms to be nothing
    set malformed_clock to SimPitHpetClock.clock_new_with("hpet")
    set malformed_clock.alarms to {}
    set bad_read to SimPitHpetClock.clock_read(malformed_clock)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_clock"
    expect bad_read.clock.alarms to be {}
end

test "pit-hpet-clock: clone_alarm_values preserves deeply nested input on clone rejection"
    import SimPitHpetClock
    set deep to []
    set di to 0
    while di < 72
        set deep to [deep]
        set di to di + 1
    end
    set checked_deep to SimPitHpetClock.clone_alarm_values_checked(deep)
    expect checked_deep.ok to be no
    expect length(checked_deep.vals) to be 1
    expect checked_deep.vals[0] is deep[0] to be yes
    set cloned_deep to SimPitHpetClock.clone_alarm_values(deep)
    expect length(cloned_deep) to be 1
end

test "pit-hpet-clock: chunked advances repair malformed periods before advancing"
    import SimPitHpetClock
    set bad_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set bad_hpet.period_fs to 0
    set bad_hpet.tick_capacity to 0
    expect SimPitHpetClock.hpet_is_valid(bad_hpet) to be no
    set repaired_hpet to SimPitHpetClock.hpet_advance_ns_chunked(bad_hpet, 100)
    expect repaired_hpet.ok to be yes
    expect repaired_hpet.reason to be "ok"
    expect repaired_hpet.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect repaired_hpet.hpet.tick_capacity to be HPET_COUNTER_SPAN
    expect repaired_hpet.hpet.elapsed_fs to be 100 * FS_PER_NS
    expect repaired_hpet.ticks to be 10
    expect SimPitHpetClock.hpet_is_valid(repaired_hpet.hpet) to be yes
    expect bad_hpet.period_fs to be 0
    expect bad_hpet.tick_capacity to be 0

    set bad_alarm_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set bad_alarm_hpet.alarms to [{at: -1, fired: no}]
    set failed_hpet to SimPitHpetClock.hpet_advance_ns_chunked(bad_alarm_hpet, 10)
    expect failed_hpet.ok to be no
    expect failed_hpet.reason to be "bad_hpet"
    expect failed_hpet.hpet.elapsed_fs to be 0
    expect length(failed_hpet.hpet.alarms) to be 1
    expect bad_alarm_hpet.elapsed_fs to be 0

    set bad_pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set bad_pit.period_ns to 0
    expect SimPitHpetClock.pit_is_valid(bad_pit) to be no
    set repaired_pit to SimPitHpetClock.pit_advance_ns_chunked(bad_pit, 20000000)
    expect repaired_pit.ok to be yes
    expect repaired_pit.reason to be "ok"
    expect repaired_pit.pit.period_ns to be 10000000
    expect repaired_pit.pit.elapsed_ns to be 20000000
    expect repaired_pit.ticks to be 2
    expect SimPitHpetClock.pit_is_valid(repaired_pit.pit) to be yes
    expect bad_pit.period_ns to be 0
end

test "pit-hpet-clock: clock read and control APIs repair nested period-zero sources"
    import SimPitHpetClock
    set bad_clock to SimPitHpetClock.clock_new_with("hpet")
    set broken_hpet to bad_clock.hpet
    set broken_hpet.period_fs to 0
    set broken_hpet.tick_capacity to 0
    set bad_clock.hpet to broken_hpet
    set broken_pit to bad_clock.pit
    set broken_pit.period_ns to 0
    set bad_clock.pit to broken_pit
    expect SimPitHpetClock.clock_is_valid(bad_clock) to be no
    set read to SimPitHpetClock.clock_read(bad_clock)
    expect read.ok to be yes
    expect read.clock.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect read.clock.hpet.tick_capacity to be HPET_COUNTER_SPAN
    expect read.clock.pit.period_ns to be 10000000
    expect read.clock.reads to be 1
    expect read.reason to be "ok"
    expect bad_clock.hpet.period_fs to be 0
    expect bad_clock.pit.period_ns to be 0
    set stats to SimPitHpetClock.clock_stats(bad_clock)
    expect stats.kind to be "clock"
    expect stats.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect stats.pit.period_ns to be 10000000
    expect stats.ticks to be 0
    expect SimPitHpetClock.clock_pending_alarms(bad_clock) to be 0
    set picked to SimPitHpetClock.clock_set_source(bad_clock, "pit")
    expect picked.ok to be yes
    expect picked.clock.source to be "pit"
    expect picked.clock.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    expect picked.clock.pit.period_ns to be 10000000
    expect SimPitHpetClock.clock_best_source(bad_clock) to be "hpet"
    expect SimPitHpetClock.clock_ticks(bad_clock) to be 0

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set armed to SimPitHpetClock.clock_set_alarm(clock, 100)
    expect armed.ok to be yes
    set armed_hpet to armed.clock.hpet
    set armed_hpet.period_fs to 0
    set armed_clock to armed.clock
    set armed_clock.hpet to armed_hpet
    set cancelled to SimPitHpetClock.clock_cancel_alarm(armed_clock, 0)
    expect cancelled.ok to be yes
    expect length(cancelled.clock.alarms) to be 0
    expect cancelled.clock.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
    set fired to SimPitHpetClock.clock_advance_ns(armed_clock, 100)
    expect fired.ok to be yes
    expect fired.fires to be 1
    set fired_clock to SimPitHpetClock.clock_clone(fired.clock)
    set fired_hpet to fired_clock.hpet
    set fired_hpet.period_fs to 0
    set fired_clock.hpet to fired_hpet
    set fired_id to fired_clock.alarms[0].id
    set acked to SimPitHpetClock.clock_ack_alarm(fired_clock, fired_id)
    expect acked.ok to be yes
    expect length(acked.clock.alarms) to be 0
    expect acked.clock.hpet.period_fs to be DEFAULT_HPET_PERIOD_FS
end

test "pit-hpet-clock: large count_divmod divisions stay exact beyond product rounding"
    import SimPitHpetClock
    set cd to SimPitHpetClock.count_divmod(MAX_ELAPSED_FS, 1801, MAX_ELAPSED_FS)
    expect cd.capped to be no
    expect cd.qok to be yes
    expect cd.rok to be yes
    expect cd.q to be 4997223764575235
    expect cd.r to be 1765
    expect cd.qs.hi to be 74464436
    expect cd.qs.lo to be 56214531
    set sd to SimPitHpetClock.split_divmod(SimPitHpetClock.split_from_count(MAX_ELAPSED_FS), 1801, MAX_ELAPSED_FS)
    expect sd.q to be 4997223764575235
    expect sd.r to be 1765
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new_with(DEFAULT_HPET_PERIOD_FS, 1801))
    set hpet.total_ticks to MAX_ELAPSED_FS
    set hpet.tick_remainder_fs to 0
    set hpet.accounted_fs to hpet.elapsed_fs
    set hpet.accounted_epochs to hpet.epochs
    set synced to SimPitHpetClock.hpet_sync(hpet)
    expect synced.wraps to be 4997223764575235
    expect synced.counter to be 1765
    expect SimPitHpetClock.hpet_is_valid(synced) to be yes
end


test "pit-hpet-clock: alarm handles stay stable after deletion and rearming"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set h0 to SimPitHpetClock.hpet_set_alarm(hpet, 100)
    set h1 to SimPitHpetClock.hpet_set_alarm(h0.hpet, 200)
    expect h0.id to be 0
    expect h1.id to be 1
    set removed to SimPitHpetClock.hpet_cancel_alarm(h1.hpet, h0.id)
    expect removed.ok to be yes
    expect length(removed.hpet.alarms) to be 1
    set h2 to SimPitHpetClock.hpet_set_alarm(removed.hpet, 300)
    expect h2.ok to be yes
    expect h2.id to be 2
    expect h2.index to be 2
    expect h2.hpet.alarms[0].id to be 1
    expect h2.hpet.alarms[1].id to be 2
    set old_target to SimPitHpetClock.hpet_cancel_alarm(h2.hpet, h1.id)
    expect old_target.ok to be yes
    expect old_target.index to be 1
    expect old_target.id to be 1
    expect length(old_target.hpet.alarms) to be 1
    expect old_target.hpet.alarms[0].id to be 2
    set new_target to SimPitHpetClock.hpet_cancel_alarm(old_target.hpet, h2.id)
    expect new_target.ok to be yes
    expect new_target.index to be 2
    expect new_target.id to be 2
    expect length(new_target.hpet.alarms) to be 0

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set p0 to SimPitHpetClock.pit_set_alarm(pit, 10000000)
    set p1 to SimPitHpetClock.pit_set_alarm(p0.pit, 20000000)
    set pre to SimPitHpetClock.pit_cancel_alarm(p1.pit, p0.id)
    set p2 to SimPitHpetClock.pit_set_alarm(pre.pit, 30000000)
    expect p2.id to be 2
    expect p2.index to be 2
    set pc1 to SimPitHpetClock.pit_cancel_alarm(p2.pit, p1.id)
    expect pc1.index to be 1
    expect pc1.id to be 1
    expect length(pc1.pit.alarms) to be 1
    expect pc1.pit.alarms[0].id to be 2
    expect SimPitHpetClock.pit_cancel_alarm(pc1.pit, p2.id).ok to be yes

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set c0 to SimPitHpetClock.clock_set_alarm(clock, 25)
    set c1 to SimPitHpetClock.clock_set_alarm(c0.clock, 75)
    set cfired to SimPitHpetClock.clock_advance_ns(c1.clock, 25)
    set cacked to SimPitHpetClock.clock_ack_alarm(cfired.clock, c0.id)
    set c2 to SimPitHpetClock.clock_set_alarm(cacked.clock, 125)
    expect c2.id to be 2
    expect c2.index to be 2
    set cc1 to SimPitHpetClock.clock_cancel_alarm(c2.clock, c1.id)
    expect cc1.ok to be yes
    expect cc1.index to be 1
    expect cc1.id to be 1
    expect length(cc1.clock.alarms) to be 1
    expect cc1.clock.alarms[0].id to be 2
    expect SimPitHpetClock.clock_cancel_alarm(cc1.clock, c2.id).ok to be yes
end

test "pit-hpet-clock: alarm preparation preserves existing identities and rejects duplicates"
    import SimPitHpetClock
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.alarms to [{at: 10, fired: no, id: 1}, {at: 20, fired: no, id: 1}]
    set dup_read to SimPitHpetClock.hpet_read(hpet)
    expect dup_read.ok to be no
    expect dup_read.reason to be "bad_hpet"
    expect dup_read.hpet.alarms[0].id to be 1
    expect dup_read.hpet.alarms[1].id to be 1
    expect hpet.alarms[1].id to be 1

    set mixed to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set mixed.alarms to [{at: 10, fired: no, id: 4}, {at: 20, fired: no, id: 4}, {at: 30, fired: no}]
    set mixed_prepared to SimPitHpetClock.hpet_prepare(mixed)
    expect length(mixed_prepared.alarms) to be 3
    expect mixed_prepared.alarms[0].id to be 4
    expect mixed_prepared.alarms[1].id to be 4
    expect mixed_prepared.alarms[2].id to be nothing
    expect SimPitHpetClock.hpet_is_valid(mixed_prepared) to be no
    expect SimPitHpetClock.hpet_ack_alarm(mixed, 4).ok to be no

    set partial to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set partial.alarms to [{at: 10, fired: no, id: 5}, {at: 20, fired: no}]
    set partial_prepared to SimPitHpetClock.hpet_prepare(partial)
    expect partial_prepared.alarms[0].id to be 5
    expect partial_prepared.alarms[1].id to be 0
    expect SimPitHpetClock.hpet_is_valid(partial_prepared) to be yes
    expect SimPitHpetClock.hpet_pending_alarms(partial) to be 2
end

test "pit-hpet-clock: exact high-range clock advances reject non-representable rounding"
    import SimPitHpetClock
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set near to MAX_TIMELINE_NS - 1024
    set clock.last_now_ns to near
    set rounded to SimPitHpetClock.clock_advance_ns(clock, 500)
    expect rounded.ok to be no
    expect rounded.reason to be "too_large"
    expect rounded.clock.last_now_ns to be near
    expect rounded.clock.advances to be 0
    expect clock.last_now_ns to be near
    set exact to SimPitHpetClock.clock_advance_ns(clock, 1024)
    expect exact.ok to be yes
    expect exact.clock.last_now_ns to be MAX_TIMELINE_NS
    expect SimPitHpetClock.clock_now_ns(exact.clock) to be MAX_TIMELINE_NS
end

test "pit-hpet-clock: big integer helpers saturate overflow and reject malformed limbs"
    import SimPitHpetClock
    set zero to SimPitHpetClock.big_zero()
    set bad_add to SimPitHpetClock.big_add({l0: SPLIT_BASE, l1: 0, l2: 0, l3: 0}, zero)
    expect bad_add.l0 to be 0
    expect SimPitHpetClock.big_add({l0: 0, l1: 0, l2: 0, l3: SPLIT_BASE - 1}, {l0: 0, l1: 0, l2: 0, l3: 1}).l3 to be SPLIT_BASE - 1
    expect SimPitHpetClock.big_mul_limb({l0: SPLIT_BASE - 1, l1: 0, l2: 0, l3: SPLIT_BASE - 1}, 2).l3 to be SPLIT_BASE - 1
    expect SimPitHpetClock.big_mul_limb({l0: 1, l1: 0, l2: 0, l3: 0}, SPLIT_BASE).l0 to be 0
    expect SimPitHpetClock.big_mul_limb({l0: -1, l1: 0, l2: 0, l3: 0}, 2).l0 to be 0
    expect SimPitHpetClock.big_mul_small({l0: SPLIT_BASE, l1: 0, l2: 0, l3: 0}, 2).l0 to be 0
    expect SimPitHpetClock.big_mul_small({l0: 1, l1: 0, l2: 0, l3: SPLIT_BASE - 1}, MAX_ELAPSED_FS).l3 to be SPLIT_BASE - 1
    expect SimPitHpetClock.big_shift_digit({l0: 1, l1: 2, l2: 3, l3: 0}, SPLIT_BASE).l0 to be 0
    expect SimPitHpetClock.big_to_split({l0: 1, l1: 2, l2: 0, l3: SPLIT_BASE}).hi to be 0
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    expect SimPitHpetClock.hpet_advance_fs_checked(hpet, hpet, {l0: SPLIT_BASE, l1: 0, l2: 0, l3: 0}, no).reason to be "bad_fs"
end

test "pit-hpet-clock: uncovered big and horizon helpers reject malformed and saturate boundary inputs"
    import SimPitHpetClock
    expect SimPitHpetClock.is_big_limb(-1) to be no
    expect SimPitHpetClock.is_big_limb(SPLIT_BASE) to be no
    expect SimPitHpetClock.is_big_limb(SPLIT_BASE - 1) to be yes
    expect SimPitHpetClock.is_big_record("bad") to be no
    expect SimPitHpetClock.is_big_record({l0: SPLIT_BASE, l1: 0, l2: 0, l3: 0}) to be no
    expect SimPitHpetClock.is_big_record(SimPitHpetClock.big_zero()) to be yes
    set sat to SimPitHpetClock.big_saturated()
    expect sat.l0 to be SPLIT_BASE - 1
    expect sat.l3 to be SPLIT_BASE - 1

    expect SimPitHpetClock.split_to_num_rounded("bad") to be 0
    expect SimPitHpetClock.split_to_num_rounded({hi: -1, lo: 0}) to be 0
    expect SimPitHpetClock.split_to_num_rounded({hi: 900000000000000, lo: 0}) to be MAX_ELAPSED_FS
    expect SimPitHpetClock.split_to_num_rounded({hi: 0, lo: 7}) to be 7
    expect SimPitHpetClock.big_to_num_rounded("bad") to be 0
    expect SimPitHpetClock.big_to_num_rounded(SimPitHpetClock.big_saturated()) to be MAX_ELAPSED_FS
    expect SimPitHpetClock.big_to_num_rounded({l0: 3, l1: 0, l2: 0, l3: 0}) to be 3

    expect SimPitHpetClock.ns_horizon_exceeded("bad", 1) to be no
    expect SimPitHpetClock.ns_horizon_exceeded(0, "bad") to be no
    expect SimPitHpetClock.ns_horizon_exceeded(MAX_ELAPSED_NS, MAX_ADVANCE_NS) to be yes
    expect SimPitHpetClock.ns_horizon_exceeded(1, 1) to be no
    expect SimPitHpetClock.fs_horizon_exceeded(SimPitHpetClock.big_zero(), SimPitHpetClock.big_zero()) to be no
    set elapsed_big to SimPitHpetClock.split_to_big(SimPitHpetClock.split_from_count(MAX_ELAPSED_FS))
    set advance_big to SimPitHpetClock.split_to_big(SimPitHpetClock.split_from_count(MAX_ADVANCE_FS))
    expect SimPitHpetClock.fs_horizon_exceeded(elapsed_big, advance_big) to be yes
    expect SimPitHpetClock.fs_horizon_exceeded("bad", "bad") to be no
end

test "pit-hpet-clock: uncovered validation and repair helpers reject boundary values"
    import SimPitHpetClock
    expect SimPitHpetClock.is_alarm_time_value("bad") to be no
    expect SimPitHpetClock.is_alarm_time_value(-1) to be no
    expect SimPitHpetClock.is_alarm_time_value(0) to be yes
    expect SimPitHpetClock.is_alarm_time_value(MAX_SAFE_INT - 1) to be yes
    expect SimPitHpetClock.is_alarm_time_value(MAX_SAFE_INT) to be yes
    expect SimPitHpetClock.is_alarm_time_value(MAX_SAFE_INT + 1) to be yes
    expect SimPitHpetClock.is_alarm_time_value(MAX_ELAPSED_FS) to be yes
    expect SimPitHpetClock.is_alarm_time_value(MAX_TIMELINE_NS) to be yes
    expect SimPitHpetClock.is_alarm_time_value(MAX_TIMELINE_NS + 2048) to be no
    expect SimPitHpetClock.is_alarm_time_value(MAX_ELAPSED_FS * 2) to be no
    expect SimPitHpetClock.is_raw_time_value(0) to be yes
    expect SimPitHpetClock.is_raw_time_value(MAX_ELAPSED_FS) to be yes
    expect SimPitHpetClock.is_raw_time_value(MAX_ELAPSED_FS + 2048) to be no
    expect SimPitHpetClock.is_raw_time_value(1e308) to be no
    expect SimPitHpetClock.is_raw_time_value(-1) to be no
    expect SimPitHpetClock.is_raw_time_value(1.5) to be no
    expect SimPitHpetClock.is_raw_time_value(nothing) to be no
    expect SimPitHpetClock.repair_remainder_value(-5, 10) to be 0
    expect SimPitHpetClock.repair_remainder_value(10, 10) to be 0
    expect SimPitHpetClock.repair_remainder_value(5, 0) to be 0
    expect SimPitHpetClock.repair_remainder_value(5, 10) to be 5
    expect SimPitHpetClock.repair_next_alarm_id_value(-1) to be 0
    expect SimPitHpetClock.repair_next_alarm_id_value(MAX_SAFE_INT + 1) to be 0
    expect SimPitHpetClock.repair_next_alarm_id_value(42) to be 42
    expect SimPitHpetClock.is_clone_budget(-1) to be no
    expect SimPitHpetClock.is_clone_budget(MAX_ALARM_CLONE_NODES + 1) to be no
    expect SimPitHpetClock.is_clone_budget(0) to be yes
    expect SimPitHpetClock.has_only_alarm_fields("bad") to be no
    expect SimPitHpetClock.has_only_alarm_fields({at: 1, fired: no, extra: 1}) to be no
    expect SimPitHpetClock.has_only_alarm_fields({at: 1, fired: no, id: 0}) to be yes
end

test "pit-hpet-clock: clone budget depth helpers stop on invalid budgets and non-list input"
    import SimPitHpetClock
    set d0 to SimPitHpetClock.clone_alarm_values_d0("bad", -1)
    expect d0.vals to be "bad"
    expect d0.budget to be 0
    set d1 to SimPitHpetClock.clone_alarm_values_d1([], -1)
    expect d1.budget to be 0
    set d2 to SimPitHpetClock.clone_alarm_values_d2([], -1)
    expect d2.budget to be 0
    set d3 to SimPitHpetClock.clone_alarm_values_d3([], -1)
    expect d3.budget to be 0
    set d4 to SimPitHpetClock.clone_alarm_values_d4([], -1)
    expect d4.budget to be 0
    set d5 to SimPitHpetClock.clone_alarm_values_d5([], -1)
    expect d5.budget to be 0
    set d6 to SimPitHpetClock.clone_alarm_values_d6([], -1)
    expect d6.budget to be 0
    set d7 to SimPitHpetClock.clone_alarm_values_d7([], -1)
    expect d7.budget to be 0
    set d8 to SimPitHpetClock.clone_alarm_values_d8([], -1)
    expect d8.budget to be 0
    set zero_slice to SimPitHpetClock.clone_alarm_values_d0([{at: 1, fired: no, id: 0}], 0)
    expect length(zero_slice.vals) to be 0
    expect zero_slice.budget to be 0
    set nonlist_slice to SimPitHpetClock.clone_alarm_values_d8("bad", 1)
    expect nonlist_slice.vals to be "bad"
    expect nonlist_slice.budget to be 1
end

test "pit-hpet-clock: uncovered id normalization helpers preserve malformed entries and repair duplicates"
    import SimPitHpetClock
    expect SimPitHpetClock.is_alarm_id_used_list("bad") to be no
    expect SimPitHpetClock.is_alarm_id_used_list([0, -1]) to be no
    expect SimPitHpetClock.is_alarm_id_used_list([0, 0]) to be yes
    expect SimPitHpetClock.normalize_alarm_ids("bad") to be "bad"
    set oversized to []
    set oi to 0
    while oi <= MAX_ALARMS
        set oversized to push(oversized, {at: oi, fired: no, id: 0})
        set oi to oi + 1
    end
    expect length(SimPitHpetClock.normalize_alarm_ids(oversized)) to be MAX_ALARMS + 1
    set normalized to SimPitHpetClock.normalize_alarm_ids([{at: 10, fired: no, id: 2}, {at: 20, fired: yes, id: 2}, "loose"])
    expect length(normalized) to be 3
    expect normalized[0].id to be 2
    expect normalized[1].id to be 0
    expect normalized[2] to be "loose"
    expect SimPitHpetClock.assign_missing_alarm_ids("bad") to be "bad"
    set invalid_assign to SimPitHpetClock.assign_missing_alarm_ids([{at: -1, fired: no, id: 0}])
    expect invalid_assign[0].at to be -1
    set assigned to SimPitHpetClock.assign_missing_alarm_ids([{at: 5, fired: no}, {at: 6, fired: yes, id: 3}])
    expect assigned[0].id to be 0
    expect assigned[1].id to be 3
    expect assigned[1].fired to be yes
end

test "pit-hpet-clock: clock preparation and source resolution reject malformed clocks and fall back"
    import SimPitHpetClock
    expect SimPitHpetClock.clock_prepare_for_read(nothing) to be nothing
    set clock to SimPitHpetClock.clock_new_with("pit")
    set clock.hpet to SimPitHpetClock.hpet_stop(clock.hpet)
    set clock.pit to SimPitHpetClock.pit_stop(clock.pit)
    expect SimPitHpetClock.clock_resolved_source(clock) to be "none"
    expect SimPitHpetClock.clock_resolved_source("bad") to be "none"
    set clock.pit to SimPitHpetClock.pit_start(clock.pit)
    expect SimPitHpetClock.clock_resolved_source(clock) to be "pit"
    set clock.pit to SimPitHpetClock.pit_stop(clock.pit)
    set clock.hpet to SimPitHpetClock.hpet_start(clock.hpet)
    expect SimPitHpetClock.clock_resolved_source(clock) to be "hpet"
    set needs_id to SimPitHpetClock.clock_new_with("hpet")
    set needs_id.alarms to [{at: 10, fired: no}]
    set prepared to SimPitHpetClock.clock_prepare_for_read(needs_id)
    expect prepared.alarms[0].id to be 0
    expect needs_id.alarms[0].id to be nothing
end

test "pit-hpet-clock: split and big arithmetic helpers reject malformed operands and borrow exactly"
    import SimPitHpetClock
    set borrowed to SimPitHpetClock.split_sub({hi: 3, lo: 5}, {hi: 1, lo: 10})
    expect borrowed.hi to be 1
    expect borrowed.lo to be SPLIT_BASE - 5
    set restored to SimPitHpetClock.split_add(borrowed, {hi: 1, lo: 10})
    expect SimPitHpetClock.split_cmp(restored, {hi: 3, lo: 5}) to be 0

    expect SimPitHpetClock.big_cmp("bad", SimPitHpetClock.big_zero()) to be 0
    expect SimPitHpetClock.big_cmp(SimPitHpetClock.big_zero(), nothing) to be 0
    expect SimPitHpetClock.big_cmp(nothing, nothing) to be 0
    expect SimPitHpetClock.big_cmp({l0: 0, l1: 0, l2: 0, l3: 1}, SimPitHpetClock.big_zero()) to be 1
    expect SimPitHpetClock.big_cmp(SimPitHpetClock.big_zero(), {l0: 0, l1: 0, l2: 0, l3: 1}) to be -1
    expect SimPitHpetClock.big_sub("bad", SimPitHpetClock.big_zero()) to be SimPitHpetClock.big_zero()
    expect SimPitHpetClock.big_sub(SimPitHpetClock.big_zero(), "bad") to be SimPitHpetClock.big_zero()
    expect SimPitHpetClock.big_sub(SimPitHpetClock.big_zero(), {l0: 1, l1: 0, l2: 0, l3: 0}) to be SimPitHpetClock.big_zero()
    set diff to SimPitHpetClock.big_sub({l0: 0, l1: 1, l2: 0, l3: 0}, {l0: 1, l1: 0, l2: 0, l3: 0})
    expect SimPitHpetClock.big_add(diff, {l0: 1, l1: 0, l2: 0, l3: 0}) to be {l0: 0, l1: 1, l2: 0, l3: 0}
    expect SimPitHpetClock.big_mul_limb("bad", 2) to be SimPitHpetClock.big_zero()
    expect SimPitHpetClock.big_mul_limb(SimPitHpetClock.big_saturated(), SPLIT_BASE - 1) to be SimPitHpetClock.big_saturated()
    expect SimPitHpetClock.split_to_num_rounded({hi: 0, lo: -1}) to be 0
    expect SimPitHpetClock.split_to_num_rounded(nothing) to be 0
end

test "pit-hpet-clock: saturated and exact arithmetic helpers reject bad operands and cap products"
    import SimPitHpetClock
    expect SimPitHpetClock.sat_mul_add("bad", 2, 3) to be 0
    expect SimPitHpetClock.sat_mul_add(5, "bad", 3) to be 5
    expect SimPitHpetClock.sat_mul_add(5, 2, "bad") to be 5
    expect SimPitHpetClock.sat_mul_add(5, -2, 3) to be 5
    expect SimPitHpetClock.sat_mul_add(5, 2, -3) to be 5
    expect SimPitHpetClock.sat_mul_add(MAX_ELAPSED_FS, 2, 2) to be MAX_ELAPSED_FS
    expect SimPitHpetClock.sat_mul_add(MAX_ELAPSED_FS - 2, 1, 10) to be MAX_ELAPSED_FS
    expect SimPitHpetClock.exact_add_capped("bad", 5, 10) to be 0
    expect SimPitHpetClock.exact_add_capped(5, "bad", 10) to be 5
    expect SimPitHpetClock.exact_add_capped(2, 3, "bad") to be 0
    expect SimPitHpetClock.exact_add_capped(2, 3, 0) to be 0
    expect SimPitHpetClock.exact_add_capped(-1, 5, 10) to be 0
    expect SimPitHpetClock.exact_add_capped(MAX_ELAPSED_FS, 1, MAX_ELAPSED_FS) to be MAX_ELAPSED_FS
end

test "pit-hpet-clock: timeline and absolute tick projections clamp malformed and extreme inputs"
    import SimPitHpetClock
    expect SimPitHpetClock.timeline_ns_from_epochs("bad", "bad") to be 0
    expect SimPitHpetClock.timeline_ns_from_epochs(1, MAX_ELAPSED_NS * 2) to be MAX_ELAPSED_NS * 2
    expect SimPitHpetClock.timeline_ns_from_epochs(MAX_EPOCHS, MAX_ELAPSED_NS) to be MAX_TIMELINE_NS
    expect SimPitHpetClock.absolute_ticks("bad", 5, 100, 10, 1000) to be 0
    expect SimPitHpetClock.absolute_ticks("bad", 50, 100, 10, 1000) to be 5
    expect SimPitHpetClock.absolute_ticks(1, "bad", 100, 10, 1000) to be 10
    expect SimPitHpetClock.absolute_ticks(1, 5, "bad", 10, 1000) to be 0
    expect SimPitHpetClock.absolute_ticks(1, 5, 100, "bad", 1000) to be 0
    expect SimPitHpetClock.absolute_ticks(1, 5, 100, -1, 1000) to be 0
    expect SimPitHpetClock.absolute_ticks(1, 5, 100, 10, "bad") to be 0
    expect SimPitHpetClock.absolute_ticks(MAX_EPOCHS, MAX_ELAPSED_FS, MAX_ELAPSED_FS, 1, 100) to be 100
end

test "pit-hpet-clock: pending alarm and remainder repair helpers reject malformed and boundary values"
    import SimPitHpetClock
    expect SimPitHpetClock.repair_remainder_value("bad", 10) to be 0
    expect SimPitHpetClock.repair_remainder_value(5, -1) to be 0
    expect SimPitHpetClock.repair_remainder_value(5, 5) to be 0
    expect SimPitHpetClock.repair_remainder_value(6, 5) to be 0
    expect SimPitHpetClock.repair_remainder_value(MAX_ELAPSED_FS, MAX_ELAPSED_FS) to be 0
    expect SimPitHpetClock.pending_alarm_list("bad") to be []
    expect SimPitHpetClock.pending_alarm_list([]) to be []
    set entries to [{at: 5, fired: yes, id: 1}, {at: 6, fired: no, id: 2}]
    set pending to SimPitHpetClock.pending_alarm_list(entries)
    expect length(pending) to be 1
    expect pending[0].at to be 6
    expect pending[0].id to be 2
    expect pending[0].fired to be no
    expect entries[0].fired to be yes
end

test "pit-hpet-clock: positive clamps and PIT rate helpers reject malformed and extreme rates"
    import SimPitHpetClock
    expect SimPitHpetClock.clamp_positive("bad", 100) to be 100
    expect SimPitHpetClock.clamp_positive(0, 100) to be 100
    expect SimPitHpetClock.clamp_positive(-5, 100) to be 100
    expect SimPitHpetClock.clamp_positive(7, 100) to be 7
    expect SimPitHpetClock.clamp_bounded("bad", 100, 500) to be 100
    expect SimPitHpetClock.clamp_bounded(0, 100, 500) to be 100
    expect SimPitHpetClock.clamp_bounded(501, 100, 500) to be 100
    expect SimPitHpetClock.clamp_bounded(500, 100, 500) to be 500
    expect SimPitHpetClock.pit_rate_for("bad") to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.pit_rate_for(0) to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.pit_rate_for(-10) to be DEFAULT_TICK_HZ
    expect SimPitHpetClock.pit_rate_for(PIT_BASE_HZ * 2) to be PIT_BASE_HZ
    expect SimPitHpetClock.pit_divisor_for("bad") to be 11932
    expect SimPitHpetClock.pit_divisor_for(0) to be 11932
    expect SimPitHpetClock.pit_divisor_for(1) to be 0
    expect SimPitHpetClock.pit_divisor_for(18) to be 0
    expect SimPitHpetClock.pit_divisor_for(19) to be 62799
    expect SimPitHpetClock.pit_divisor_for(PIT_BASE_HZ * 2) to be 1
    expect SimPitHpetClock.pit_period_ns_for("bad") to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(0) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(1) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(18) to be 10000000
    expect SimPitHpetClock.pit_period_ns_for(19) to be 52631578
    expect SimPitHpetClock.pit_period_ns_for(PIT_BASE_HZ) to be 838
    expect SimPitHpetClock.pit_period_ns_for(PIT_BASE_HZ * 2) to be 838
end

test "pit-hpet-clock: clone depth helpers isolate nested lists and stop at the budget"
    import SimPitHpetClock
    set bad_list to [{at: 1, fired: no, id: 0}]
    set o1 to SimPitHpetClock.clone_alarm_values_d1("bad", 2)
    expect o1.vals to be "bad"
    expect o1.budget to be 2
    set o2 to SimPitHpetClock.clone_alarm_values_d2(bad_list, 1)
    expect length(o2.vals) to be 1
    expect o2.budget to be 0
    expect o2.vals[0].at to be 1
    expect o2.vals[0].id to be 0
    set o3 to SimPitHpetClock.clone_alarm_values_d3("bad", 2)
    expect o3.vals to be "bad"
    expect o3.budget to be 2
    set o4 to SimPitHpetClock.clone_alarm_values_d4(bad_list, 1)
    expect length(o4.vals) to be 1
    expect o4.budget to be 0
    set o5 to SimPitHpetClock.clone_alarm_values_d5("bad", 2)
    expect o5.vals to be "bad"
    expect o5.budget to be 2
    set o6 to SimPitHpetClock.clone_alarm_values_d6(bad_list, 1)
    expect length(o6.vals) to be 1
    expect o6.budget to be 0
    set o7 to SimPitHpetClock.clone_alarm_values_d7("bad", 2)
    expect o7.vals to be "bad"
    expect o7.budget to be 2
    set o8 to SimPitHpetClock.clone_alarm_values_d8(bad_list, 1)
    expect length(o8.vals) to be 1
    expect o8.budget to be 0
end

test "pit-hpet-clock: tick source alias constructor validates rates and returns independent state"
    import SimPitHpetClock
    set bad_rate to SimPitHpetClock.new_tick_source("bad")
    expect bad_rate.hz to be DEFAULT_TICK_HZ
    expect bad_rate.period_ns to be 10000000
    expect bad_rate.running to be no
    expect SimPitHpetClock.tick_source_is_valid(bad_rate) to be yes
    set zero_rate to SimPitHpetClock.new_tick_source(0)
    expect zero_rate.hz to be DEFAULT_TICK_HZ
    set fast_rate to SimPitHpetClock.new_tick_source(PIT_BASE_HZ * 2)
    expect fast_rate.hz to be PIT_BASE_HZ
    expect fast_rate.period_ns to be 838
    set left to SimPitHpetClock.new_tick_source(100)
    set right to SimPitHpetClock.new_tick_source(100)
    set started_left to SimPitHpetClock.tick_source_start(left)
    expect started_left.running to be yes
    expect right.running to be no
end

test "pit-hpet-clock: failed advances derive metrics from the returned snapshot"
    import SimPitHpetClock
    set bad_hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set bad_hpet.period_fs to 0
    set bad_hpet.elapsed_fs to 30 * FS_PER_NS
    set bad_ns to SimPitHpetClock.hpet_advance_ns(bad_hpet, -1)
    expect bad_ns.ok to be no
    expect bad_ns.reason to be "bad_ns"
    expect bad_ns.ticks to be bad_ns.hpet.total_ticks
    expect bad_ns.nanoseconds to be SimPitHpetClock.hpet_now_ns(bad_ns.hpet)
    set big_ns to SimPitHpetClock.hpet_advance_ns(bad_hpet, MAX_ADVANCE_NS * 2)
    expect big_ns.reason to be "too_large"
    expect big_ns.ticks to be big_ns.hpet.total_ticks
    expect big_ns.nanoseconds to be SimPitHpetClock.hpet_now_ns(big_ns.hpet)
    set bad_fs to SimPitHpetClock.hpet_advance_fs(bad_hpet, -1)
    expect bad_fs.reason to be "bad_fs"
    expect bad_fs.ticks to be bad_fs.hpet.total_ticks
    expect bad_fs.nanoseconds to be SimPitHpetClock.hpet_now_ns(bad_fs.hpet)
    set big_fs to SimPitHpetClock.hpet_advance_fs(bad_hpet, MAX_ADVANCE_FS * 2)
    expect big_fs.reason to be "too_large"
    expect big_fs.ticks to be big_fs.hpet.total_ticks
    expect big_fs.nanoseconds to be SimPitHpetClock.hpet_now_ns(big_fs.hpet)

    set chunk_ns to SimPitHpetClock.hpet_advance_ns_chunked(bad_hpet, -1)
    expect chunk_ns.reason to be "bad_ns"
    expect chunk_ns.ticks to be chunk_ns.hpet.total_ticks
    expect chunk_ns.nanoseconds to be SimPitHpetClock.hpet_now_ns(chunk_ns.hpet)
    set chunk_big to SimPitHpetClock.hpet_advance_ns_chunked(bad_hpet, MAX_ELAPSED_NS + 1)
    expect chunk_big.reason to be "too_large"
    expect chunk_big.ticks to be chunk_big.hpet.total_ticks
    expect chunk_big.nanoseconds to be SimPitHpetClock.hpet_now_ns(chunk_big.hpet)
    set unbounded_ns to SimPitHpetClock.hpet_advance_ns_unbounded(bad_hpet, -1)
    expect unbounded_ns.reason to be "bad_ns"
    expect unbounded_ns.ticks to be unbounded_ns.hpet.total_ticks
    expect unbounded_ns.nanoseconds to be SimPitHpetClock.hpet_now_ns(unbounded_ns.hpet)
    set unbounded_big to SimPitHpetClock.hpet_advance_ns_unbounded(bad_hpet, MAX_TIMELINE_NS + 1)
    expect unbounded_big.reason to be "too_large"
    expect unbounded_big.ticks to be unbounded_big.hpet.total_ticks
    expect unbounded_big.nanoseconds to be SimPitHpetClock.hpet_now_ns(unbounded_big.hpet)

    set bad_pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set bad_pit.period_ns to 0
    set bad_pit.elapsed_ns to 778
    set pit_bad to SimPitHpetClock.pit_advance_ns(bad_pit, -1)
    expect pit_bad.reason to be "bad_ns"
    expect pit_bad.ticks to be pit_bad.pit.ticks
    expect pit_bad.nanoseconds to be SimPitHpetClock.pit_now_ns(pit_bad.pit)
    set pit_chunk to SimPitHpetClock.pit_advance_ns_chunked(bad_pit, -1)
    expect pit_chunk.reason to be "bad_ns"
    expect pit_chunk.ticks to be pit_chunk.pit.ticks
    expect pit_chunk.nanoseconds to be SimPitHpetClock.pit_now_ns(pit_chunk.pit)
    set pit_unbounded to SimPitHpetClock.pit_advance_ns_unbounded(bad_pit, -1)
    expect pit_unbounded.reason to be "bad_ns"
    expect pit_unbounded.ticks to be pit_unbounded.pit.ticks
    expect pit_unbounded.nanoseconds to be SimPitHpetClock.pit_now_ns(pit_unbounded.pit)

    set bad_source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set bad_source.period_ns to 0
    set bad_source.elapsed_ns to 778
    set source_bad to SimPitHpetClock.tick_source_advance(bad_source, -1)
    expect source_bad.reason to be "bad_ns"
    expect source_bad.ticks to be source_bad.source.ticks
    expect source_bad.nanoseconds to be SimPitHpetClock.tick_source_now_ns(source_bad.source)

    set bad_clock to SimPitHpetClock.clock_new_with("hpet")
    set bc_hpet to SimPitHpetClock.hpet_stop(bad_clock.hpet)
    set bc_hpet.elapsed_fs to 30 * FS_PER_NS
    set bad_clock.hpet to bc_hpet
    set bc_pit to SimPitHpetClock.pit_stop(bad_clock.pit)
    set bc_pit.period_ns to 0
    set bad_clock.pit to bc_pit
    expect SimPitHpetClock.clock_is_valid(bad_clock) to be no
    set clock_stopped to SimPitHpetClock.clock_advance_ns(bad_clock, 10)
    expect clock_stopped.reason to be "stopped"
    expect clock_stopped.ticks to be SimPitHpetClock.clock_ticks(clock_stopped.clock)
    expect clock_stopped.nanoseconds to be SimPitHpetClock.clock_peak_now_ns(clock_stopped.clock)
end

test "pit-hpet-clock: oversized alarm clone results are detached and node-bounded"
    import SimPitHpetClock
    set huge to []
    set hi to 0
    while hi <= MAX_ALARMS
        set huge to push(huge, {at: hi, fired: no, id: hi})
        set hi to hi + 1
    end
    expect length(huge) to be MAX_ALARMS + 1
    set cloned to SimPitHpetClock.clone_alarm_values(huge)
    expect length(cloned) to be MAX_ALARMS + 1
    set cloned_head to cloned[0]
    set cloned_head.at to 999999
    expect cloned_head.at to be 999999
    expect huge[0].at to be 0
    expect cloned[0].at to be 0
    set normalized_huge to SimPitHpetClock.normalize_alarm_ids(huge)
    expect length(normalized_huge) to be MAX_ALARMS + 1
    set normalized_head to normalized_huge[0]
    set normalized_head.fired to yes
    expect normalized_head.fired to be yes
    expect huge[0].fired to be no
    expect normalized_huge[0].fired to be no
    set assigned_huge to SimPitHpetClock.assign_missing_alarm_ids(huge)
    expect length(assigned_huge) to be MAX_ALARMS + 1
    set assigned_head to assigned_huge[0]
    set assigned_head.at to 123456
    expect assigned_head.at to be 123456
    expect huge[0].at to be 0
    expect assigned_huge[0].at to be 0

    set massive to []
    set mi to 0
    while mi < MAX_ALARM_CLONE_NODES + 5
        set massive to push(massive, {at: mi, fired: no, id: 0})
        set mi to mi + 1
    end
    set bounded_checked to SimPitHpetClock.clone_alarm_values_checked(massive)
    expect bounded_checked.ok to be no
    expect length(bounded_checked.vals) to be MAX_ALARM_CLONE_NODES + 5
    set bounded to SimPitHpetClock.clone_alarm_values(massive)
    expect length(bounded) to be MAX_ALARM_CLONE_NODES + 5
    expect bounded[0].at to be 0

    set deep to []
    set di to 0
    while di < 12
        set deep to [deep]
        set di to di + 1
    end
    set original_depth to 0
    set original_cursor to deep
    while is_list(original_cursor) is yes
        if length(original_cursor) is 0 then
            break
        end
        set original_cursor to original_cursor[0]
        set original_depth to original_depth + 1
    end
    expect original_depth to be 12
    set deep_checked to SimPitHpetClock.clone_alarm_values_checked(deep)
    expect deep_checked.ok to be no
    expect length(deep_checked.vals) to be 1
    set deep_clone to SimPitHpetClock.clone_alarm_values(deep)
    expect length(deep_clone) to be 1
end

test "pit-hpet-clock: unbounded advances carry large residuals across the horizon cap"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.epochs to 1
    set pit.elapsed_ns to MAX_ELAPSED_NS - 1000
    set pit_before_epochs to pit.epochs
    set pit_before_elapsed to pit.elapsed_ns
    set pit_jumped to SimPitHpetClock.pit_advance_ns_unbounded(pit, MAX_ELAPSED_NS + (MAX_ELAPSED_NS - 1))
    expect pit_jumped.ok to be yes
    expect pit_jumped.reason to be "ok"
    expect pit_jumped.pit.epochs to be 3
    expect pit_jumped.pit.elapsed_ns to be MAX_ELAPSED_NS - 1001
    expect pit_jumped.nanoseconds to be (MAX_ELAPSED_NS * 4) - 1001
    expect SimPitHpetClock.pit_now_ns(pit_jumped.pit) to be (MAX_ELAPSED_NS * 4) - 1001
    expect pit_jumped.ticks to be 3599999
    expect SimPitHpetClock.pit_is_valid(pit_jumped.pit) to be yes
    expect pit.epochs to be pit_before_epochs
    expect pit.elapsed_ns to be pit_before_elapsed

    set pit_edge to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit_edge.epochs to MAX_EPOCHS - 2
    set pit_edge.elapsed_ns to MAX_ELAPSED_NS - 5
    set pit_edge_jumped to SimPitHpetClock.pit_advance_ns_unbounded(pit_edge, MAX_ELAPSED_NS + 5)
    expect pit_edge_jumped.ok to be yes
    expect pit_edge_jumped.pit.epochs to be MAX_EPOCHS
    expect pit_edge_jumped.pit.elapsed_ns to be 0
    expect pit_edge_jumped.nanoseconds to be MAX_TIMELINE_NS
    expect SimPitHpetClock.pit_now_ns(pit_edge_jumped.pit) to be MAX_TIMELINE_NS
    set pit_edge_over to SimPitHpetClock.pit_advance_ns_unbounded(pit_edge_jumped.pit, 1)
    expect pit_edge_over.ok to be no
    expect pit_edge_over.reason to be "too_large"

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.epochs to 1
    set hpet.elapsed_fs to MAX_ELAPSED_FS - 3500000
    set hpet_before_epochs to hpet.epochs
    set hpet_before_elapsed to hpet.elapsed_fs
    set hpet_jumped to SimPitHpetClock.hpet_advance_ns_unbounded(hpet, MAX_ELAPSED_NS + (MAX_ELAPSED_NS - 1))
    expect hpet_jumped.ok to be yes
    expect hpet_jumped.reason to be "ok"
    expect hpet_jumped.hpet.epochs to be 3
    expect hpet_jumped.hpet.elapsed_fs to be MAX_ELAPSED_FS - 4500000
    expect hpet_jumped.nanoseconds to be (MAX_ELAPSED_NS * 4) - 5
    expect SimPitHpetClock.hpet_now_ns(hpet_jumped.hpet) to be (MAX_ELAPSED_NS * 4) - 5
    expect hpet_jumped.ticks to be 3599999999999
    expect SimPitHpetClock.hpet_is_valid(hpet_jumped.hpet) to be yes
    expect hpet.epochs to be hpet_before_epochs
    expect hpet.elapsed_fs to be hpet_before_elapsed

    set hpet_edge to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet_edge.epochs to MAX_EPOCHS - 2
    set hpet_edge.elapsed_fs to MAX_ELAPSED_FS - 16000000
    set hpet_edge_jumped to SimPitHpetClock.hpet_advance_ns_unbounded(hpet_edge, MAX_ELAPSED_NS + 16)
    expect hpet_edge_jumped.ok to be yes
    expect hpet_edge_jumped.hpet.epochs to be MAX_EPOCHS
    expect hpet_edge_jumped.hpet.elapsed_fs to be 0
    expect hpet_edge_jumped.nanoseconds to be MAX_TIMELINE_NS
    expect SimPitHpetClock.hpet_now_ns(hpet_edge_jumped.hpet) to be MAX_TIMELINE_NS
    set hpet_edge_over to SimPitHpetClock.hpet_advance_ns_unbounded(hpet_edge_jumped.hpet, 1)
    expect hpet_edge_over.ok to be no
    expect hpet_edge_over.reason to be "too_large"
end

test "pit-hpet-clock: cloned extra alarm fields detach from original records"
    import SimPitHpetClock
    set original to {at: 5, fired: no, id: 2, extra: "keep"}
    set cloned_list to SimPitHpetClock.clone_alarm_values([original])
    expect length(cloned_list) to be 1
    set cloned_head to cloned_list[0]
    set cloned_head.extra to "changed"
    expect cloned_head.extra to be "changed"
    expect original.extra to be "keep"
    expect cloned_head.at to be 5
    expect cloned_head.id to be 2
    expect cloned_head.fired to be no
end

test "pit-hpet-clock: extra-key alarm clones detach nested values and preserve bounded keys"
    import SimPitHpetClock
    set inner_record to {foo: "bar"}
    set inner_list_record to {baz: "qux"}
    set original to {at: 5, fired: no, id: 2, extra: [inner_list_record], extra_rec: inner_record}
    set cloned_list to SimPitHpetClock.clone_alarm_values([original])
    expect length(cloned_list) to be 1
    set cloned_head to cloned_list[0]
    expect cloned_head.extra_rec.foo to be "bar"
    expect cloned_head.extra[0].baz to be "qux"
    set cloned_extra to cloned_head.extra
    set cloned_inner to cloned_extra[0]
    set cloned_inner.baz to "changed"
    set cloned_rec to cloned_head.extra_rec
    set cloned_rec.foo to "changed"
    expect original.extra[0].baz to be "qux"
    expect original.extra_rec.foo to be "bar"
    expect cloned_inner.baz to be "changed"
    expect cloned_rec.foo to be "changed"

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.alarms to [original]
    set hpet_cloned to SimPitHpetClock.hpet_clone(hpet)
    set hc_head to hpet_cloned.alarms[0]
    set hc_extra to hc_head.extra
    set hc_inner to hc_extra[0]
    set hc_inner.baz to "hpet_changed"
    expect hpet.alarms[0].extra[0].baz to be "qux"
    expect hc_inner.baz to be "hpet_changed"

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.alarms to [original]
    set pit_cloned to SimPitHpetClock.pit_clone(pit)
    set pc_head to pit_cloned.alarms[0]
    set pc_rec to pc_head.extra_rec
    set pc_rec.foo to "pit_changed"
    expect pit.alarms[0].extra_rec.foo to be "bar"
    expect pc_rec.foo to be "pit_changed"

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.alarms to [original]
    set clock_cloned to SimPitHpetClock.clock_clone(clock)
    set cc_head to clock_cloned.alarms[0]
    set cc_rec to cc_head.extra_rec
    set cc_rec.foo to "clock_changed"
    expect clock.alarms[0].extra_rec.foo to be "bar"
    expect cc_rec.foo to be "clock_changed"

    set wide to {at: 9, fired: no, id: 7, x0: 0, x1: 1, x2: 2, x3: 3, x4: 4, x5: 5, x6: 6, x7: 7, x8: 8, x9: 9, x10: 10, x11: 11, x12: 12, x13: 13, x14: 14, x15: 15}
    set wide_clone to SimPitHpetClock.clone_alarm_values([wide])
    expect wide_clone[0].x0 to be 0
    expect wide_clone[0].x15 to be 15
    set wide_head to wide_clone[0]
    set wide_head.x15 to 999
    expect wide.x15 to be 15
    expect SimPitHpetClock.has_only_alarm_fields(wide) to be no
end

test "pit-hpet-clock: malformed caps, big operands and oversized repair lists stay bounded"
    import SimPitHpetClock
    expect SimPitHpetClock.exact_sub_capped(10, 3, "bad") to be 0
    expect SimPitHpetClock.exact_sub_capped(10, 3, nothing) to be 0
    expect SimPitHpetClock.exact_sub_capped(10, 3, -1) to be 0
    expect SimPitHpetClock.exact_sub_capped(10, 3, 1.5) to be 0
    expect SimPitHpetClock.exact_sub_capped("bad", 3, 10) to be 0
    expect SimPitHpetClock.exact_sub_capped(10, "bad", 10) to be 0
    expect SimPitHpetClock.exact_sub_capped(10, 3, 0) to be 0
    expect SimPitHpetClock.exact_sub_capped(10, 3, MAX_ELAPSED_FS) to be 7
    expect SimPitHpetClock.exact_sub_capped(MAX_ELAPSED_FS, 1, MAX_ELAPSED_FS) to be MAX_ELAPSED_FS - 1
    expect SimPitHpetClock.fs_horizon_exceeded({l0: 1, l1: 0, l2: 0, l3: 0, extra: 1}, SimPitHpetClock.big_zero()) to be no
    expect SimPitHpetClock.fs_horizon_exceeded({l0: SPLIT_BASE, l1: 0, l2: 0, l3: 0}, SimPitHpetClock.big_zero()) to be no
    expect SimPitHpetClock.fs_horizon_exceeded(SimPitHpetClock.big_zero(), "bad") to be no
    set huge_repair to []
    set ri to 0
    while ri <= MAX_ALARMS
        set huge_repair to push(huge_repair, "bad")
        set ri to ri + 1
    end
    expect length(huge_repair) to be MAX_ALARMS + 1
    expect length(SimPitHpetClock.repair_alarm_list(huge_repair)) to be 0
    set mixed_repair to [{at: "bad", fired: no}, {at: 3, fired: "no", id: 4}, {at: 4, fired: no, id: 4}]
    set repaired_mixed to SimPitHpetClock.repair_alarm_list(mixed_repair)
    expect length(repaired_mixed) to be 2
    expect repaired_mixed[0].fired to be no
    expect repaired_mixed[0].id to be 4
    expect repaired_mixed[1].id to be 0
end

test "pit-hpet-clock: alarm IDs reconcile the safe boundary without emitting unsafe IDs"
    import SimPitHpetClock
    expect SimPitHpetClock.next_alarm_id_for(MAX_SAFE_INT - 1, []) to be MAX_SAFE_INT - 1
    expect SimPitHpetClock.next_alarm_id_for(MAX_SAFE_INT, []) to be 0
    expect SimPitHpetClock.next_alarm_id_for(MAX_SAFE_INT - 1, [{at: 1, fired: no, id: MAX_SAFE_INT - 1}]) to be 0
    expect SimPitHpetClock.is_safe_alarm_id(SimPitHpetClock.next_alarm_id_for(MAX_SAFE_INT, [])) to be yes
    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.next_alarm_id to MAX_SAFE_INT - 1
    set first to SimPitHpetClock.hpet_set_alarm(hpet, 10)
    expect first.ok to be yes
    expect first.id to be MAX_SAFE_INT - 1
    expect first.hpet.next_alarm_id to be MAX_SAFE_INT
    set second to SimPitHpetClock.hpet_set_alarm(first.hpet, 20)
    expect second.ok to be yes
    expect SimPitHpetClock.is_safe_alarm_id(second.id) to be yes
    expect second.id to be 0
end

test "pit-hpet-clock: saturated invalid state never rewinds reads to zero"
    import SimPitHpetClock
    set saturated to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set saturated.epochs to MAX_EPOCHS
    set saturated.elapsed_fs to MAX_ELAPSED_FS
    set saturated.total_ticks to MAX_ELAPSED_FS
    set saturated.tick_base to MAX_ELAPSED_FS
    expect SimPitHpetClock.hpet_is_valid(saturated) to be no
    expect SimPitHpetClock.hpet_now_ns(saturated) to be MAX_TIMELINE_NS
    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.hpet to saturated
    set clock.last_now_ns to MAX_TIMELINE_NS
    expect SimPitHpetClock.clock_is_valid(clock) to be no
    expect SimPitHpetClock.clock_now_ns(clock) to be MAX_TIMELINE_NS
    expect SimPitHpetClock.clock_peak_now_ns(clock) to be MAX_TIMELINE_NS
    set source to SimPitHpetClock.tick_source_start(SimPitHpetClock.tick_source_new(100))
    set source.epochs to MAX_EPOCHS
    set source.elapsed_ns to MAX_ELAPSED_NS
    set source.ticks to MAX_ELAPSED_FS
    set source.tick_base to MAX_ELAPSED_FS
    expect SimPitHpetClock.tick_source_now_ns(source) to be MAX_TIMELINE_NS
    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.epochs to MAX_EPOCHS
    set pit.elapsed_ns to MAX_ELAPSED_NS
    set pit.ticks to MAX_ELAPSED_FS
    set pit.tick_base to MAX_ELAPSED_FS
    expect SimPitHpetClock.pit_now_ns(pit) to be MAX_TIMELINE_NS
    set malformed_period to SimPitHpetClock.hpet_new()
    set malformed_period.base to 0
    expect SimPitHpetClock.hpet_period_ns(malformed_period) to be 0
    expect SimPitHpetClock.hpet_period_fs(malformed_period) to be 0
    expect SimPitHpetClock.hpet_period_fs(nothing) to be DEFAULT_HPET_PERIOD_FS
end

test "pit-hpet-clock: clone rejection preserves malformed alarm lists transactionally"
    import SimPitHpetClock
    set nested to 0
    set depth to 0
    while depth < 72
        set nested to [nested]
        set depth to depth + 1
    end
    set deep_alarm to {at: 5, fired: no, id: 1, extra: nested}
    set alarms to [deep_alarm]
    set checked to SimPitHpetClock.clone_alarm_values_checked(alarms)
    expect checked.ok to be no
    expect length(checked.vals) to be 1
    expect checked.vals[0].at to be 5

    set hpet to SimPitHpetClock.hpet_start(SimPitHpetClock.hpet_new())
    set hpet.alarms to alarms
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    set hpet_read to SimPitHpetClock.hpet_read(hpet)
    expect hpet_read.ok to be no
    expect hpet_read.reason to be "bad_hpet"
    expect length(hpet_read.hpet.alarms) to be 1
    expect hpet_read.hpet.alarms[0].at to be 5
    expect length(hpet_read.hpet.alarms[0].extra) to be 1
    set hpet_advance to SimPitHpetClock.hpet_advance_ns(hpet, 1)
    expect hpet_advance.ok to be no
    expect length(hpet_advance.hpet.alarms) to be 1
    set hpet_prepared to SimPitHpetClock.hpet_prepare(hpet)
    expect length(hpet_prepared.alarms) to be 1

    set pit to SimPitHpetClock.pit_start(SimPitHpetClock.pit_new(100))
    set pit.alarms to alarms
    set pit_read to SimPitHpetClock.pit_read(pit)
    expect pit_read.ok to be no
    expect length(pit_read.pit.alarms) to be 1
    set pit_advance to SimPitHpetClock.pit_advance_ns(pit, 1)
    expect pit_advance.ok to be no
    expect length(pit_advance.pit.alarms) to be 1

    set clock to SimPitHpetClock.clock_new_with("hpet")
    set clock.alarms to alarms
    set clock_read to SimPitHpetClock.clock_read(clock)
    expect clock_read.ok to be no
    expect length(clock_read.clock.alarms) to be 1
    set clock_advance to SimPitHpetClock.clock_advance_ns(clock, 1)
    expect clock_advance.ok to be no
    expect length(clock_advance.clock.alarms) to be 1
end

test "pit-hpet-clock: epochs zero forbids nonzero tick bases and base sync repairs HPET"
    import SimPitHpetClock
    set pit to SimPitHpetClock.pit_new(100)
    set pit.ticks to 1
    set pit.tick_base to 1
    set pit.epochs to 0
    expect SimPitHpetClock.pit_is_valid(pit) to be no
    set pit.tick_base to 0
    expect SimPitHpetClock.pit_is_valid(pit) to be yes

    set source to SimPitHpetClock.tick_source_new(100)
    set source.ticks to 1
    set source.tick_base to 1
    set source.epochs to 0
    expect SimPitHpetClock.tick_source_is_valid(source) to be no
    set source.tick_base to 0
    expect SimPitHpetClock.tick_source_is_valid(source) to be yes

    set hpet to SimPitHpetClock.hpet_new()
    set hpet.base to 0
    expect SimPitHpetClock.hpet_is_valid(hpet) to be no
    set synced to SimPitHpetClock.hpet_sync(hpet)
    expect synced.base to be 4275044352
    expect SimPitHpetClock.hpet_is_valid(synced) to be yes
end
