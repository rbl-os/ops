test "irq-timer: 8259 PIC remaps master and slave IRQs above the exception vectors"
    import SimIrqTimer
    set pic to SimIrqTimer.pic_new()
    expect pic.kind to be "pic"
    expect pic.master_base to be PIC_MASTER_BASE
    expect pic.slave_base to be PIC_SLAVE_BASE
    expect pic.initialized to be no
    expect pic.remapped to be no
    expect SimIrqTimer.pic_vector(pic, 0) to be 32
    expect SimIrqTimer.pic_vector(pic, 7) to be 39
    expect SimIrqTimer.pic_vector(pic, 8) to be 40
    expect SimIrqTimer.pic_vector(pic, 15) to be 47
    expect SimIrqTimer.pic_vector(pic, -1) to be -1
    expect SimIrqTimer.pic_vector(pic, 16) to be -1

    set pic to SimIrqTimer.pic_remap(pic)
    expect pic.initialized to be yes
    expect pic.remapped to be yes
    expect pic.master.icw to be [17, 32, 4, 1]
    expect pic.slave.icw to be [17, 40, 2, 1]
    expect pic.master.imr to be 255
    expect pic.slave.imr to be 255
    expect pic.writes to be 8

    set custom to SimIrqTimer.pic_remap_to(SimIrqTimer.pic_new(), 48, 56)
    expect SimIrqTimer.pic_vector(custom, 0) to be 48
    expect SimIrqTimer.pic_vector(custom, 9) to be 57
end

test "irq-timer: PIC mask bits and end-of-interrupt handling cover both chips"
    import SimIrqTimer
    set pic to SimIrqTimer.pic_remap(SimIrqTimer.pic_new())
    for each irq from 0 to 15
        expect SimIrqTimer.pic_is_masked(pic, irq) to be yes
    end

    set pic to SimIrqTimer.pic_unmask(pic, 0)
    set pic to SimIrqTimer.pic_unmask(pic, 9)
    expect SimIrqTimer.pic_is_masked(pic, 0) to be no
    expect SimIrqTimer.pic_is_masked(pic, 9) to be no
    expect SimIrqTimer.pic_is_masked(pic, 1) to be yes
    expect pic.master.imr to be 254
    expect pic.slave.imr to be 253

    set pic to SimIrqTimer.pic_mask(pic, 0)
    expect SimIrqTimer.pic_is_masked(pic, 0) to be yes
    set pic to SimIrqTimer.pic_clear_mask(pic, 1)
    expect SimIrqTimer.pic_is_masked(pic, 1) to be no

    set pic to SimIrqTimer.pic_eoi(pic, 9)
    expect pic.eois to be 1
    expect pic.master.eois to be 1
    expect pic.slave.eois to be 1
    set pic to SimIrqTimer.pic_eoi(pic, 3)
    expect pic.eois to be 2
    expect pic.master.eois to be 2
    expect pic.slave.eois to be 1
    set pic to SimIrqTimer.pic_eoi(pic, 99)
    expect pic.eois to be 2

    set pic to SimIrqTimer.pic_mask_all(pic)
    expect pic.master.imr to be 255
    expect pic.slave.imr to be 255
    expect SimIrqTimer.pic_is_masked(pic, 0) to be yes
    expect SimIrqTimer.pic_stats(pic).remapped to be yes
end

test "irq-timer: IO-APIC redirection entries route and mask GSI lines"
    import SimIrqTimer
    set io to SimIrqTimer.ioapic_new()
    expect io.kind to be "ioapic"
    expect io.base to be IOAPIC_BASE
    expect io.pin_count to be IOAPIC_PINS
    expect length(io.entries) to be IOAPIC_PINS
    expect SimIrqTimer.ioapic_entry(io, 0).masked to be yes
    expect SimIrqTimer.ioapic_entry(io, 0).vector to be 32
    expect SimIrqTimer.ioapic_entry(io, 23).vector to be 55
    expect SimIrqTimer.ioapic_entry(io, 24) to be nothing

    set masked to SimIrqTimer.ioapic_deliver(io, 4)
    expect masked.ok to be no
    expect masked.reason to be "masked"
    expect masked.vector to be 36

    set io to SimIrqTimer.ioapic_route(io, 4, 68, 2)
    expect SimIrqTimer.ioapic_entry(io, 4).masked to be no
    expect SimIrqTimer.ioapic_entry(io, 4).vector to be 68
    expect SimIrqTimer.ioapic_entry(io, 4).dest to be 2
    set delivered to SimIrqTimer.ioapic_deliver(io, 4)
    expect delivered.ok to be yes
    expect delivered.vector to be 68
    expect delivered.dest to be 2
    expect io.routes to be 1

    set io to SimIrqTimer.ioapic_mask(io, 4)
    expect SimIrqTimer.ioapic_deliver(io, 4).ok to be no
    set io to SimIrqTimer.ioapic_unmask(io, 4)
    expect SimIrqTimer.ioapic_deliver(io, 4).ok to be yes
    expect SimIrqTimer.ioapic_deliver(io, 99).reason to be "bad_pin"
    expect SimIrqTimer.ioapic_stats(io).pins to be IOAPIC_PINS
end

test "irq-timer: local APIC enables and its timer fires one-shot and periodic ticks"
    import SimIrqTimer
    set apic to SimIrqTimer.apic_new()
    expect apic.kind to be "apic"
    expect apic.base to be LAPIC_BASE
    expect apic.enabled to be no
    expect apic.spurious_vector to be APIC_SPURIOUS_VECTOR
    expect apic.timer.running to be no

    set apic to SimIrqTimer.apic_enable(apic)
    set apic to SimIrqTimer.apic_set_id(apic, 3)
    expect apic.enabled to be yes
    expect apic.svr to be 511
    expect apic.id to be 3

    set apic to SimIrqTimer.apic_set_timer(apic, 33, 3, 1, no)
    expect apic.timer.running to be yes
    expect apic.timer.mode to be "oneshot"
    set early to SimIrqTimer.apic_timer_advance(apic, 2)
    expect early.fired to be 0
    set fired to SimIrqTimer.apic_timer_advance(early.apic, 1)
    expect fired.fired to be 1
    expect fired.vector to be 33
    expect fired.apic.timer.running to be no
    expect fired.apic.timer.fires to be 1
    set idle to SimIrqTimer.apic_timer_advance(fired.apic, 5)
    expect idle.fired to be 0

    set apic to SimIrqTimer.apic_set_timer(apic, 34, 2, 1, yes)
    set burst to SimIrqTimer.apic_timer_advance(apic, 5)
    expect burst.fired to be 2
    expect burst.events to be [34, 34]
    expect burst.apic.timer.fires to be 2
    expect burst.apic.timer.current to be 1
    expect burst.apic.timer.reloads to be 2
    set apic to SimIrqTimer.apic_timer_stop(burst.apic)
    expect apic.timer.running to be no
    set apic to SimIrqTimer.apic_eoi(apic)
    expect apic.eoi_count to be 1
    expect SimIrqTimer.apic_stats(apic).timer_fires to be 2
end

test "irq-timer: controller routes PIC and APIC lines to handlers and tracks EOI"
    import SimIrqTimer
    set ctrl to SimIrqTimer.irq_new()
    expect ctrl.kind to be "irq"
    expect ctrl.mode to be "pic"
    expect ctrl.timer_irq to be 0
    expect length(ctrl.handlers) to be 16

    set reg to SimIrqTimer.irq_register(ctrl, 0, "timer")
    expect reg.ok to be yes
    expect reg.vector to be 32
    set ctrl to reg.controller
    expect ctrl.handlers[0].present to be yes
    expect ctrl.handlers[0].name to be "timer"

    set masked to SimIrqTimer.irq_raise(ctrl, 0)
    expect masked.ok to be no
    expect masked.reason to be "masked"
    expect masked.controller.dropped to be 1
    set ctrl to masked.controller

    set route to SimIrqTimer.irq_route(ctrl, 0, -1, 0)
    expect route.ok to be yes
    expect route.vector to be 32
    set ctrl to route.controller
    expect SimIrqTimer.pic_is_masked(ctrl.pic, 0) to be no

    set raised to SimIrqTimer.irq_raise(ctrl, 0)
    expect raised.ok to be yes
    expect raised.vector to be 32
    expect raised.handler to be "timer"
    expect raised.controller.handlers[0].count to be 1
    expect raised.controller.dispatched to be 1
    set ctrl to raised.controller

    set completed to SimIrqTimer.irq_complete(ctrl, 0)
    expect completed.ok to be yes
    expect completed.controller.eois to be 1
    expect completed.controller.pic.eois to be 1
    set ctrl to completed.controller

    set apic_mode to SimIrqTimer.irq_set_mode(ctrl, "apic")
    expect apic_mode.ok to be yes
    expect apic_mode.controller.mode to be "apic"
    expect apic_mode.controller.apic.enabled to be yes
    set ctrl to apic_mode.controller
    set apic_route to SimIrqTimer.irq_route(ctrl, 3, 67, 1)
    expect apic_route.ok to be yes
    expect apic_route.vector to be 67
    set ctrl to apic_route.controller
    set apic_raise to SimIrqTimer.irq_raise(ctrl, 3)
    expect apic_raise.ok to be yes
    expect apic_raise.vector to be 67
    set ctrl to apic_raise.controller
    expect ctrl.apic.ioapic.entries[3].masked to be no
    expect ctrl.apic.ioapic.entries[3].dest to be 1
    set apic_done to SimIrqTimer.irq_eoi(ctrl, 3)
    expect apic_done.controller.apic.eoi_count to be 1
    expect SimIrqTimer.irq_set_mode(apic_done.controller, "bogus").ok to be no
    expect SimIrqTimer.irq_register(apic_done.controller, 20, "bad").ok to be no
end

test "irq-timer: PIT divisor and periodic timer advance produce deterministic ticks"
    import SimIrqTimer
    set timer to SimIrqTimer.timer_new(100)
    expect timer.kind to be "pit"
    expect timer.base_hz to be PIT_BASE_HZ
    expect timer.hz to be 100
    expect timer.divisor to be 11932
    expect SimIrqTimer.timer_period_ns(timer) to be 10000000
    expect SimIrqTimer.timer_divisor_for(1000) to be 1193
    expect SimIrqTimer.timer_period_ns_for(1000) to be 1000000
    expect timer.running to be no

    set stopped to SimIrqTimer.timer_advance(timer, 50000000)
    expect stopped.fires to be 0
    expect stopped.reason to be "stopped"

    set timer to SimIrqTimer.timer_start(timer)
    expect timer.running to be yes
    set first to SimIrqTimer.timer_advance(timer, 25000000)
    expect first.ok to be yes
    expect first.fires to be 2
    expect first.ticks to be 2
    set timer to first.timer
    expect timer.fires to be 2
    expect timer.last_fire to be 2

    set second to SimIrqTimer.timer_advance(timer, 5000000)
    expect second.fires to be 1
    expect second.ticks to be 3
    set timer to second.timer
    set same to SimIrqTimer.timer_advance(timer, 4999999)
    expect same.fires to be 0
    expect same.ticks to be 3
    set negative to SimIrqTimer.timer_advance(same.timer, -1)
    expect negative.ok to be no
    expect negative.reason to be "bad_ns"

    set timer to SimIrqTimer.timer_set_frequency(same.timer, 1000)
    expect timer.divisor to be 1193
    expect SimIrqTimer.timer_period_ns(timer) to be 1000000
    set fast to SimIrqTimer.timer_advance(timer, 3500000)
    expect fast.fires to be 3
    expect fast.ticks to be 3
    set timer to SimIrqTimer.timer_stop(fast.timer)
    expect timer.running to be no
    expect SimIrqTimer.timer_advance(timer, 10000000).fires to be 0

    set once to SimIrqTimer.timer_start_oneshot(SimIrqTimer.timer_new(1000))
    set onceFired to SimIrqTimer.timer_advance(once, 2500000)
    expect onceFired.fires to be 1
    expect onceFired.timer.running to be no
    expect SimIrqTimer.timer_advance(onceFired.timer, 2500000).fires to be 0
    expect SimIrqTimer.timer_stats(onceFired.timer).hz to be 1000
end

test "irq-timer: periodic timer IRQ reaches the registered handler through the controller"
    import SimIrqTimer
    set machine to SimIrqTimer.irq_timer_new(100)
    expect machine.mode to be "pic"
    expect machine.timer.running to be yes
    expect machine.timer.hz to be 100
    expect machine.handlers[0].name to be "timer"
    expect SimIrqTimer.pic_is_masked(machine.pic, 0) to be no

    set step to SimIrqTimer.irq_timer_advance(machine, 10000000)
    expect step.ok to be yes
    expect step.fires to be 1
    expect step.ticks to be 1
    expect length(step.events) to be 1
    expect step.events[0].ok to be yes
    expect step.events[0].irq to be 0
    expect step.events[0].vector to be 32
    expect step.events[0].handler to be "timer"
    expect step.controller.dispatched to be 1
    expect step.controller.handlers[0].count to be 1
    set machine to step.controller

    set burst to SimIrqTimer.irq_timer_advance(machine, 35000000)
    expect burst.fires to be 3
    expect burst.ticks to be 4
    expect length(burst.events) to be 3
    expect burst.controller.dispatched to be 4
    expect burst.controller.handlers[0].count to be 4
    set machine to burst.controller
    expect SimIrqTimer.timer_ticks(machine.timer) to be 4

    set ticks to SimIrqTimer.timer_controller_tick(machine, 2)
    expect ticks.ok to be yes
    expect ticks.fires to be 2
    expect ticks.ticks to be 6
    expect ticks.controller.handlers[0].count to be 6
    set stats to SimIrqTimer.irq_timer_stats(ticks.controller)
    expect stats.timer.ticks to be 6
    expect stats.timer.fires to be 6
    expect stats.dispatched to be 6
    expect stats.pic.remapped to be yes
end
