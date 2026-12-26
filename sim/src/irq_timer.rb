module SimIrqTimer
    constant PIC_MASTER_BASE to 32
    constant PIC_SLAVE_BASE to 40
    constant PIC_IRQ_COUNT to 16
    constant PIC_EOI to 32
    constant PIC_MASTER_CMD to 32
    constant PIC_MASTER_DATA to 33
    constant PIC_SLAVE_CMD to 160
    constant PIC_SLAVE_DATA to 161
    constant PIT_BASE_HZ to 1193182
    constant DEFAULT_TIMER_HZ to 100
    constant NS_PER_SECOND to 1000000000
    constant LAPIC_BASE to 4276092928
    constant IOAPIC_BASE to 4273995776
    constant IOAPIC_PINS to 24
    constant APIC_SPURIOUS_VECTOR to 255
    constant APIC_TIMER_VECTOR to 32
    constant APIC_TIMER_DIVIDER to 16
    constant IDT_IRQ_BASE to 32

    to clamp_byte(v1_value)
        set v1_out to v1_value
        if v1_out < 0 then
            set v1_out to 0
        end
        if v1_out > 255 then
            set v1_out to 255
        end
        give back v1_out
    end

    to clamp_positive(v2_value, v2_fallback)
        if v2_value <= 0 then
            give back v2_fallback
        end
        give back v2_value
    end

    to bit_place(v3_index)
        set v3_place to 1
        repeat v3_index times
            set v3_place to v3_place * 2
        end
        give back v3_place
    end

    to bit_value(v4_mask, v4_index)
        set v4_place to bit_place(v4_index)
        give back floor(v4_mask / v4_place) mod 2
    end

    to mask_with_bit(v5_mask, v5_index, v5_set)
        set v5_place to bit_place(v5_index)
        set v5_bit to bit_value(v5_mask, v5_index)
        if v5_set is yes then
            if v5_bit is 0 then
                give back v5_mask + v5_place
            end
        else
            if v5_bit is 1 then
                give back v5_mask - v5_place
            end
        end
        give back v5_mask
    end

    to list_set(v6_items, v6_index, v6_value)
        set v6_out to []
        set v6_i to 0
        for each v6_item in v6_items
            if v6_i is v6_index then
                set v6_out to push(v6_out, v6_value)
            else
                set v6_out to push(v6_out, v6_item)
            end
            set v6_i to v6_i + 1
        end
        give back v6_out
    end

    to pic_chip_new(v7_base)
        give back {
            base: v7_base,
            imr: 255,
            icw: [0, 0, 0, 0],
            initialized: no,
            eois: 0,
            writes: 0
        }
    end

    to pic_new_with(v8_master_base, v8_slave_base)
        give back {
            kind: "pic",
            master_base: v8_master_base,
            slave_base: v8_slave_base,
            master: pic_chip_new(v8_master_base),
            slave: pic_chip_new(v8_slave_base),
            initialized: no,
            remapped: no,
            eois: 0,
            writes: 0,
            mask_writes: 0
        }
    end

    to pic_new()
        give back pic_new_with(PIC_MASTER_BASE, PIC_SLAVE_BASE)
    end

    to new_pic()
        give back pic_new()
    end

    to make_pic()
        give back pic_new()
    end

    to pic_irq_chip(v9_irq)
        if v9_irq >= 8 then
            give back 1
        end
        give back 0
    end

    to pic_chip_of(v10_pic, v10_irq)
        if v10_irq >= 8 then
            give back v10_pic.slave
        end
        give back v10_pic.master
    end

    to pic_with_chip(v11_pic, v11_irq, v11_chip)
        if v11_irq >= 8 then
            set v11_pic.slave to v11_chip
        else
            set v11_pic.master to v11_chip
        end
        give back v11_pic
    end

    to pic_vector(v12_pic, v12_irq)
        if v12_irq < 0 or v12_irq >= PIC_IRQ_COUNT then
            give back -1
        end
        if v12_irq >= 8 then
            give back v12_pic.slave_base + v12_irq - 8
        end
        give back v12_pic.master_base + v12_irq
    end

    to pic_irq_vector(v13_pic, v13_irq)
        give back pic_vector(v13_pic, v13_irq)
    end

    to pic_init(v14_pic)
        set v14_master to v14_pic.master
        set v14_master_icw to [17, v14_pic.master_base, 4, 1]
        set v14_master.icw to v14_master_icw
        set v14_master.imr to 255
        set v14_master.initialized to yes
        set v14_master.writes to v14_master.writes + 4
        set v14_slave to v14_pic.slave
        set v14_slave_icw to [17, v14_pic.slave_base, 2, 1]
        set v14_slave.icw to v14_slave_icw
        set v14_slave.imr to 255
        set v14_slave.initialized to yes
        set v14_slave.writes to v14_slave.writes + 4
        set v14_pic.master to v14_master
        set v14_pic.slave to v14_slave
        set v14_pic.initialized to yes
        set v14_pic.remapped to yes
        set v14_pic.writes to v14_pic.writes + 8
        give back v14_pic
    end

    to pic_remap(v15_pic)
        set v15_pic.master_base to PIC_MASTER_BASE
        set v15_pic.slave_base to PIC_SLAVE_BASE
        set v15_master to v15_pic.master
        set v15_master.base to PIC_MASTER_BASE
        set v15_slave to v15_pic.slave
        set v15_slave.base to PIC_SLAVE_BASE
        set v15_pic.master to v15_master
        set v15_pic.slave to v15_slave
        give back pic_init(v15_pic)
    end

    to pic_remap_to(v16_pic, v16_master_base, v16_slave_base)
        set v16_pic.master_base to v16_master_base
        set v16_pic.slave_base to v16_slave_base
        set v16_master to v16_pic.master
        set v16_master.base to v16_master_base
        set v16_slave to v16_pic.slave
        set v16_slave.base to v16_slave_base
        set v16_pic.master to v16_master
        set v16_pic.slave to v16_slave
        give back pic_init(v16_pic)
    end

    to pic_set_mask_bit(v17_pic, v17_irq, v17_masked)
        if v17_irq < 0 or v17_irq >= PIC_IRQ_COUNT then
            give back v17_pic
        end
        set v17_chip_irq to v17_irq
        if v17_irq >= 8 then
            set v17_chip_irq to v17_irq - 8
        end
        set v17_chip to pic_chip_of(v17_pic, v17_irq)
        set v17_chip.imr to mask_with_bit(v17_chip.imr, v17_chip_irq, v17_masked)
        set v17_chip.writes to v17_chip.writes + 1
        set v17_pic to pic_with_chip(v17_pic, v17_irq, v17_chip)
        set v17_pic.mask_writes to v17_pic.mask_writes + 1
        give back v17_pic
    end

    to pic_set_mask(v18_pic, v18_irq)
        give back pic_set_mask_bit(v18_pic, v18_irq, yes)
    end

    to pic_mask(v19_pic, v19_irq)
        give back pic_set_mask_bit(v19_pic, v19_irq, yes)
    end

    to pic_unmask(v20_pic, v20_irq)
        give back pic_set_mask_bit(v20_pic, v20_irq, no)
    end

    to pic_clear_mask(v21_pic, v21_irq)
        give back pic_set_mask_bit(v21_pic, v21_irq, no)
    end

    to pic_is_masked(v22_pic, v22_irq)
        if v22_irq < 0 or v22_irq >= PIC_IRQ_COUNT then
            give back yes
        end
        set v22_chip_irq to v22_irq
        if v22_irq >= 8 then
            set v22_chip_irq to v22_irq - 8
        end
        set v22_chip to pic_chip_of(v22_pic, v22_irq)
        if bit_value(v22_chip.imr, v22_chip_irq) is 1 then
            give back yes
        end
        give back no
    end

    to pic_mask_all(v23_pic)
        set v23_master to v23_pic.master
        set v23_master.imr to 255
        set v23_slave to v23_pic.slave
        set v23_slave.imr to 255
        set v23_pic.master to v23_master
        set v23_pic.slave to v23_slave
        set v23_pic.mask_writes to v23_pic.mask_writes + 2
        give back v23_pic
    end

    to pic_eoi(v24_pic, v24_irq)
        if v24_irq < 0 or v24_irq >= PIC_IRQ_COUNT then
            give back v24_pic
        end
        set v24_master to v24_pic.master
        set v24_master.eois to v24_master.eois + 1
        if v24_irq >= 8 then
            set v24_slave to v24_pic.slave
            set v24_slave.eois to v24_slave.eois + 1
            set v24_pic.slave to v24_slave
        end
        set v24_pic.master to v24_master
        set v24_pic.eois to v24_pic.eois + 1
        give back v24_pic
    end

    to pic_stats(v25_pic)
        give back {
            kind: v25_pic.kind,
            master_base: v25_pic.master_base,
            slave_base: v25_pic.slave_base,
            master_cmd: PIC_MASTER_CMD,
            master_data: PIC_MASTER_DATA,
            slave_cmd: PIC_SLAVE_CMD,
            slave_data: PIC_SLAVE_DATA,
            eoi_command: PIC_EOI,
            initialized: v25_pic.initialized,
            remapped: v25_pic.remapped,
            master_imr: v25_pic.master.imr,
            slave_imr: v25_pic.slave.imr,
            eois: v25_pic.eois,
            writes: v25_pic.writes,
            mask_writes: v25_pic.mask_writes
        }
    end

    to ioapic_entry_new(v26_pin)
        give back {
            pin: v26_pin,
            vector: IDT_IRQ_BASE + v26_pin,
            dest: 0,
            masked: yes,
            trigger: 0,
            polarity: 0,
            delivery: 0
        }
    end

    to ioapic_entries_new(v27_pin_count)
        set v27_entries to []
        set v27_i to 0
        while v27_i < v27_pin_count
            set v27_entries to push(v27_entries, ioapic_entry_new(v27_i))
            set v27_i to v27_i + 1
        end
        give back v27_entries
    end

    to ioapic_new_with(v28_pin_count)
        set v28_pins to clamp_positive(v28_pin_count, IOAPIC_PINS)
        give back {
            kind: "ioapic",
            base: IOAPIC_BASE,
            id: 0,
            version: 32,
            pin_count: v28_pins,
            entries: ioapic_entries_new(v28_pins),
            writes: 0,
            routes: 0
        }
    end

    to ioapic_new()
        give back ioapic_new_with(IOAPIC_PINS)
    end

    to new_ioapic()
        give back ioapic_new()
    end

    to make_ioapic()
        give back ioapic_new()
    end

    to ioapic_entry(v29_ioapic, v29_irq)
        if v29_irq < 0 or v29_irq >= v29_ioapic.pin_count then
            give back nothing
        end
        give back v29_ioapic.entries[v29_irq]
    end

    to ioapic_route(v30_ioapic, v30_irq, v30_vector, v30_dest)
        if v30_irq < 0 or v30_irq >= v30_ioapic.pin_count then
            give back v30_ioapic
        end
        set v30_entry to v30_ioapic.entries[v30_irq]
        set v30_entry.vector to v30_vector
        set v30_entry.dest to v30_dest
        set v30_entry.masked to no
        set v30_ioapic.entries to list_set(v30_ioapic.entries, v30_irq, v30_entry)
        set v30_ioapic.writes to v30_ioapic.writes + 1
        set v30_ioapic.routes to v30_ioapic.routes + 1
        give back v30_ioapic
    end

    to ioapic_set_mask(v31_ioapic, v31_irq, v31_masked)
        if v31_irq < 0 or v31_irq >= v31_ioapic.pin_count then
            give back v31_ioapic
        end
        set v31_entry to v31_ioapic.entries[v31_irq]
        set v31_entry.masked to v31_masked
        set v31_ioapic.entries to list_set(v31_ioapic.entries, v31_irq, v31_entry)
        set v31_ioapic.writes to v31_ioapic.writes + 1
        give back v31_ioapic
    end

    to ioapic_mask(v32_ioapic, v32_irq)
        give back ioapic_set_mask(v32_ioapic, v32_irq, yes)
    end

    to ioapic_unmask(v33_ioapic, v33_irq)
        give back ioapic_set_mask(v33_ioapic, v33_irq, no)
    end

    to ioapic_deliver(v34_ioapic, v34_irq)
        set v34_entry to ioapic_entry(v34_ioapic, v34_irq)
        if v34_entry is nothing then
            give back {ok: no, ioapic: v34_ioapic, irq: v34_irq, vector: -1, reason: "bad_pin"}
        end
        if v34_entry.masked is yes then
            give back {ok: no, ioapic: v34_ioapic, irq: v34_irq, vector: v34_entry.vector, reason: "masked"}
        end
        give back {
            ok: yes,
            ioapic: v34_ioapic,
            irq: v34_irq,
            vector: v34_entry.vector,
            dest: v34_entry.dest,
            reason: "ok"
        }
    end

    to ioapic_stats(v35_ioapic)
        set v35_masked to 0
        for each v35_entry in v35_ioapic.entries
            if v35_entry.masked is yes then
                set v35_masked to v35_masked + 1
            end
        end
        give back {
            base: v35_ioapic.base,
            id: v35_ioapic.id,
            version: v35_ioapic.version,
            pins: v35_ioapic.pin_count,
            masked: v35_masked,
            writes: v35_ioapic.writes,
            routes: v35_ioapic.routes
        }
    end

    to apic_timer_new()
        give back {
            running: no,
            mode: "oneshot",
            vector: APIC_TIMER_VECTOR,
            initial: 0,
            current: 0,
            divider: APIC_TIMER_DIVIDER,
            periodic: no,
            fires: 0,
            reloads: 0,
            last_vector: -1
        }
    end

    to apic_new_with(v36_base, v36_ioapic_base)
        set v36_ioapic to ioapic_new()
        set v36_ioapic.base to v36_ioapic_base
        give back {
            kind: "apic",
            base: v36_base,
            ioapic_base: v36_ioapic_base,
            ioapic: v36_ioapic,
            id: 0,
            version: 20,
            enabled: no,
            tpr: 0,
            svr: 255,
            spurious_vector: APIC_SPURIOUS_VECTOR,
            eoi_count: 0,
            writes: 0,
            ipis: 0,
            timer: apic_timer_new()
        }
    end

    to apic_new()
        give back apic_new_with(LAPIC_BASE, IOAPIC_BASE)
    end

    to new_apic()
        give back apic_new()
    end

    to make_apic()
        give back apic_new()
    end

    to apic_enable(v37_apic)
        set v37_apic.enabled to yes
        set v37_apic.svr to 511
        set v37_apic.tpr to 0
        set v37_apic.writes to v37_apic.writes + 3
        give back v37_apic
    end

    to apic_disable(v38_apic)
        set v38_apic.enabled to no
        set v38_apic.svr to 255
        set v38_apic.writes to v38_apic.writes + 1
        give back v38_apic
    end

    to apic_set_id(v39_apic, v39_id)
        set v39_apic.id to v39_id
        set v39_apic.writes to v39_apic.writes + 1
        give back v39_apic
    end

    to apic_set_timer(v40_apic, v40_vector, v40_initial, v40_divider, v40_periodic)
        set v40_initial_count to clamp_positive(v40_initial, 1)
        set v40_div to clamp_positive(v40_divider, APIC_TIMER_DIVIDER)
        set v40_timer to v40_apic.timer
        set v40_timer.vector to v40_vector
        set v40_timer.initial to v40_initial_count
        set v40_timer.current to v40_initial_count
        set v40_timer.divider to v40_div
        set v40_timer.periodic to v40_periodic
        set v40_timer.running to yes
        if v40_periodic is yes then
            set v40_timer.mode to "periodic"
        else
            set v40_timer.mode to "oneshot"
        end
        set v40_apic.timer to v40_timer
        set v40_apic.writes to v40_apic.writes + 4
        give back v40_apic
    end

    to apic_timer_start(v41_apic, v41_vector, v41_initial)
        give back apic_set_timer(v41_apic, v41_vector, v41_initial, APIC_TIMER_DIVIDER, yes)
    end

    to apic_timer_start_periodic(v42_apic, v42_vector, v42_initial)
        give back apic_set_timer(v42_apic, v42_vector, v42_initial, APIC_TIMER_DIVIDER, yes)
    end

    to apic_timer_start_oneshot(v43_apic, v43_vector, v43_initial)
        give back apic_set_timer(v43_apic, v43_vector, v43_initial, APIC_TIMER_DIVIDER, no)
    end

    to apic_timer_stop(v44_apic)
        set v44_timer to v44_apic.timer
        set v44_timer.running to no
        set v44_apic.timer to v44_timer
        set v44_apic.writes to v44_apic.writes + 1
        give back v44_apic
    end

    to apic_timer_tick(v45_apic)
        set v45_timer to v45_apic.timer
        if v45_timer.running is no then
            give back {apic: v45_apic, fired: no, vector: -1, fires: v45_timer.fires}
        end
        if v45_timer.current > 0 then
            set v45_timer.current to v45_timer.current - 1
        end
        if v45_timer.current > 0 then
            set v45_apic.timer to v45_timer
            give back {apic: v45_apic, fired: no, vector: -1, fires: v45_timer.fires}
        end
        set v45_timer.fires to v45_timer.fires + 1
        set v45_timer.last_vector to v45_timer.vector
        if v45_timer.periodic is yes then
            set v45_timer.current to v45_timer.initial
            set v45_timer.reloads to v45_timer.reloads + 1
        else
            set v45_timer.running to no
            set v45_timer.current to 0
        end
        set v45_apic.timer to v45_timer
        give back {apic: v45_apic, fired: yes, vector: v45_timer.vector, fires: v45_timer.fires}
    end

    to apic_timer_advance(v46_apic, v46_cycles)
        set v46_remaining to v46_cycles
        set v46_fired to 0
        set v46_events to []
        set v46_apic to v46_apic
        while v46_remaining > 0
            set v46_result to apic_timer_tick(v46_apic)
            set v46_apic to v46_result.apic
            if v46_result.fired is yes then
                set v46_fired to v46_fired + 1
                set v46_events to push(v46_events, v46_result.vector)
            end
            set v46_remaining to v46_remaining - 1
        end
        give back {
            apic: v46_apic,
            fired: v46_fired,
            vector: v46_apic.timer.last_vector,
            events: v46_events,
            fires: v46_apic.timer.fires
        }
    end

    to apic_eoi(v47_apic)
        set v47_apic.eoi_count to v47_apic.eoi_count + 1
        set v47_apic.writes to v47_apic.writes + 1
        give back v47_apic
    end

    to apic_stats(v48_apic)
        give back {
            base: v48_apic.base,
            ioapic_base: v48_apic.ioapic_base,
            id: v48_apic.id,
            version: v48_apic.version,
            enabled: v48_apic.enabled,
            tpr: v48_apic.tpr,
            svr: v48_apic.svr,
            spurious_vector: v48_apic.spurious_vector,
            eois: v48_apic.eoi_count,
            writes: v48_apic.writes,
            timer_running: v48_apic.timer.running,
            timer_mode: v48_apic.timer.mode,
            timer_vector: v48_apic.timer.vector,
            timer_initial: v48_apic.timer.initial,
            timer_current: v48_apic.timer.current,
            timer_fires: v48_apic.timer.fires
        }
    end

    to timer_period_ns_for(v62_hz)
        set v62_rate to clamp_positive(v62_hz, DEFAULT_TIMER_HZ)
        give back floor(NS_PER_SECOND / v62_rate)
    end

    to timer_divisor_for(v63_hz)
        set v63_rate to clamp_positive(v63_hz, DEFAULT_TIMER_HZ)
        set v63_divisor to floor((PIT_BASE_HZ + floor(v63_rate / 2)) / v63_rate)
        if v63_divisor < 1 then
            set v63_divisor to 1
        end
        if v63_divisor > 65535 then
            set v63_divisor to 65535
        end
        give back v63_divisor
    end

    to timer_new(v64_hz)
        set v64_rate to clamp_positive(v64_hz, DEFAULT_TIMER_HZ)
        give back {
            kind: "pit",
            base_hz: PIT_BASE_HZ,
            hz: v64_rate,
            divisor: timer_divisor_for(v64_rate),
            mode: "rate",
            channel: 0,
            running: no,
            periodic: yes,
            ns_per_tick: timer_period_ns_for(v64_rate),
            elapsed_ns: 0,
            ticks: 0,
            fires: 0,
            last_fire: -1,
            last_irq: -1,
            irq: 0,
            writes: 0,
            events: []
        }
    end

    to new_timer(v65_hz)
        give back timer_new(v65_hz)
    end

    to make_timer(v66_hz)
        give back timer_new(v66_hz)
    end

    to timer_new_default()
        give back timer_new(DEFAULT_TIMER_HZ)
    end

    to timer_set_frequency(v67_timer, v67_hz)
        set v67_rate to clamp_positive(v67_hz, DEFAULT_TIMER_HZ)
        set v67_timer.hz to v67_rate
        set v67_timer.divisor to timer_divisor_for(v67_rate)
        set v67_timer.ns_per_tick to timer_period_ns_for(v67_rate)
        set v67_timer.elapsed_ns to 0
        set v67_timer.ticks to 0
        set v67_timer.fires to 0
        set v67_timer.last_fire to -1
        set v67_timer.events to []
        set v67_timer.writes to v67_timer.writes + 2
        give back v67_timer
    end

    to timer_start(v68_timer)
        set v68_timer.running to yes
        set v68_timer.writes to v68_timer.writes + 1
        give back v68_timer
    end

    to timer_stop(v69_timer)
        set v69_timer.running to no
        set v69_timer.writes to v69_timer.writes + 1
        give back v69_timer
    end

    to timer_start_periodic(v70_timer)
        set v70_timer.periodic to yes
        set v70_timer.mode to "rate"
        give back timer_start(v70_timer)
    end

    to timer_start_oneshot(v71_timer)
        set v71_timer.periodic to no
        set v71_timer.mode to "oneshot"
        give back timer_start(v71_timer)
    end

    to timer_period_ns(v72_timer)
        give back v72_timer.ns_per_tick
    end

    to timer_advance(v73_timer, v73_ns)
        if v73_ns < 0 then
            give back {ok: no, timer: v73_timer, fires: 0, ticks: v73_timer.ticks, irq: v73_timer.irq, reason: "bad_ns"}
        end
        if v73_timer.running is no or v73_timer.ns_per_tick <= 0 then
            give back {ok: yes, timer: v73_timer, fires: 0, ticks: v73_timer.ticks, irq: v73_timer.irq, reason: "stopped"}
        end
        set v73_timer.elapsed_ns to v73_timer.elapsed_ns + v73_ns
        set v73_due to floor(v73_timer.elapsed_ns / v73_timer.ns_per_tick)
        set v73_fires to v73_due - v73_timer.ticks
        if v73_fires < 0 then
            set v73_fires to 0
        end
        if v73_timer.periodic is no then
            if v73_timer.ticks > 0 then
                set v73_fires to 0
            else
                if v73_due > 0 then
                    set v73_fires to 1
                end
            end
            if v73_fires > 0 then
                set v73_timer.ticks to 1
                set v73_timer.running to no
            end
        else
            set v73_timer.ticks to v73_due
        end
        if v73_fires > 0 then
            set v73_timer.fires to v73_timer.fires + v73_fires
            set v73_timer.last_fire to v73_timer.ticks
            set v73_timer.last_irq to v73_timer.irq
            set v73_i to 0
            while v73_i < v73_fires
                set v73_timer.events to push(v73_timer.events, {tick: v73_timer.ticks - v73_fires + v73_i + 1, irq: v73_timer.irq})
                set v73_i to v73_i + 1
            end
        end
        give back {
            ok: yes,
            timer: v73_timer,
            fires: v73_fires,
            ticks: v73_timer.ticks,
            irq: v73_timer.irq,
            reason: "ok"
        }
    end

    to timer_tick(v74_timer)
        give back timer_advance(v74_timer, timer_period_ns(v74_timer))
    end

    to timer_ticks(v75_timer)
        give back v75_timer.ticks
    end

    to timer_stats(v76_timer)
        give back {
            kind: v76_timer.kind,
            hz: v76_timer.hz,
            divisor: v76_timer.divisor,
            ns_per_tick: v76_timer.ns_per_tick,
            running: v76_timer.running,
            periodic: v76_timer.periodic,
            ticks: v76_timer.ticks,
            fires: v76_timer.fires,
            last_fire: v76_timer.last_fire,
            irq: v76_timer.irq,
            writes: v76_timer.writes
        }
    end

    to handler_new(v49_irq, v49_vector)
        give back {
            irq: v49_irq,
            vector: v49_vector,
            name: "",
            present: no,
            count: 0
        }
    end

    to handler_table(v50_pic)
        set v50_handlers to []
        set v50_irq to 0
        while v50_irq < PIC_IRQ_COUNT
            set v50_handlers to push(v50_handlers, handler_new(v50_irq, pic_vector(v50_pic, v50_irq)))
            set v50_irq to v50_irq + 1
        end
        give back v50_handlers
    end

    to irq_controller_new()
        set v51_pic to pic_remap(pic_new())
        give back {
            kind: "irq",
            mode: "pic",
            pic: v51_pic,
            apic: apic_new(),
            handlers: handler_table(v51_pic),
            dispatched: 0,
            dropped: 0,
            eois: 0,
            spurious: 0,
            timer_irq: 0,
            timer: timer_new(DEFAULT_TIMER_HZ)
        }
    end

    to irq_new()
        give back irq_controller_new()
    end

    to new_irq()
        give back irq_controller_new()
    end

    to irq_controller()
        give back irq_controller_new()
    end

    to new_controller()
        give back irq_controller_new()
    end

    to irq_set_mode(v52_controller, v52_mode)
        if v52_mode is "apic" then
            set v52_controller.mode to "apic"
            set v52_controller.apic to apic_enable(v52_controller.apic)
        else if v52_mode is "pic" then
            set v52_controller.mode to "pic"
        else
            give back {ok: no, controller: v52_controller, mode: v52_controller.mode, reason: "bad_mode"}
        end
        give back {ok: yes, controller: v52_controller, mode: v52_controller.mode, reason: "ok"}
    end

    to irq_vector(v53_controller, v53_irq)
        if v53_irq < 0 or v53_irq >= PIC_IRQ_COUNT then
            give back -1
        end
        if v53_controller.mode is "apic" then
            set v53_entry to ioapic_entry(v53_controller.apic.ioapic, v53_irq)
            if v53_entry is nothing then
                give back -1
            end
            give back v53_entry.vector
        end
        give back pic_vector(v53_controller.pic, v53_irq)
    end

    to irq_register(v54_controller, v54_irq, v54_name)
        if v54_irq < 0 or v54_irq >= PIC_IRQ_COUNT then
            give back {ok: no, controller: v54_controller, irq: v54_irq, vector: -1, reason: "bad_irq"}
        end
        set v54_handler to v54_controller.handlers[v54_irq]
        set v54_handler.name to v54_name
        set v54_handler.present to yes
        set v54_handler.vector to irq_vector(v54_controller, v54_irq)
        set v54_controller.handlers to list_set(v54_controller.handlers, v54_irq, v54_handler)
        give back {
            ok: yes,
            controller: v54_controller,
            irq: v54_irq,
            vector: v54_handler.vector,
            name: v54_name,
            reason: "ok"
        }
    end

    to irq_register_handler(v55_controller, v55_irq, v55_name)
        give back irq_register(v55_controller, v55_irq, v55_name)
    end

    to irq_unregister(v56_controller, v56_irq)
        if v56_irq < 0 or v56_irq >= PIC_IRQ_COUNT then
            give back {ok: no, controller: v56_controller, irq: v56_irq, reason: "bad_irq"}
        end
        set v56_handler to v56_controller.handlers[v56_irq]
        set v56_handler.name to ""
        set v56_handler.present to no
        set v56_controller.handlers to list_set(v56_controller.handlers, v56_irq, v56_handler)
        give back {ok: yes, controller: v56_controller, irq: v56_irq, reason: "ok"}
    end

    to irq_route(v57_controller, v57_irq, v57_vector, v57_dest)
        if v57_irq < 0 or v57_irq >= PIC_IRQ_COUNT then
            give back {ok: no, controller: v57_controller, irq: v57_irq, vector: -1, reason: "bad_irq"}
        end
        if v57_controller.mode is "apic" then
            set v57_vector_to_use to v57_vector
            if v57_vector_to_use < 0 then
                set v57_vector_to_use to IDT_IRQ_BASE + v57_irq
            end
            set v57_apic to v57_controller.apic
            set v57_apic.ioapic to ioapic_route(v57_apic.ioapic, v57_irq, v57_vector_to_use, v57_dest)
            set v57_controller.apic to v57_apic
            set v57_handler to v57_controller.handlers[v57_irq]
            set v57_handler.vector to v57_vector_to_use
            set v57_controller.handlers to list_set(v57_controller.handlers, v57_irq, v57_handler)
            give back {ok: yes, controller: v57_controller, irq: v57_irq, vector: v57_vector_to_use, dest: v57_dest, reason: "ok"}
        end
        set v57_pic_vector to pic_vector(v57_controller.pic, v57_irq)
        set v57_controller.pic to pic_unmask(v57_controller.pic, v57_irq)
        set v57_handler to v57_controller.handlers[v57_irq]
        set v57_handler.vector to v57_pic_vector
        set v57_controller.handlers to list_set(v57_controller.handlers, v57_irq, v57_handler)
        give back {ok: yes, controller: v57_controller, irq: v57_irq, vector: v57_pic_vector, dest: 0, reason: "ok"}
    end

    to irq_raise(v58_controller, v58_irq)
        if v58_irq < 0 or v58_irq >= PIC_IRQ_COUNT then
            set v58_controller.dropped to v58_controller.dropped + 1
            give back {ok: no, controller: v58_controller, irq: v58_irq, vector: -1, handler: "", reason: "bad_irq"}
        end
        if v58_controller.mode is "apic" then
            set v58_deliver to ioapic_deliver(v58_controller.apic.ioapic, v58_irq)
            set v58_apic to v58_controller.apic
            set v58_apic.ioapic to v58_deliver.ioapic
            set v58_controller.apic to v58_apic
            if v58_deliver.ok is no then
                set v58_controller.dropped to v58_controller.dropped + 1
                give back {
                    ok: no,
                    controller: v58_controller,
                    irq: v58_irq,
                    vector: v58_deliver.vector,
                    handler: "",
                    reason: v58_deliver.reason
                }
            end
            set v58_vector to v58_deliver.vector
        else
            if pic_is_masked(v58_controller.pic, v58_irq) is yes then
                set v58_controller.dropped to v58_controller.dropped + 1
                give back {
                    ok: no,
                    controller: v58_controller,
                    irq: v58_irq,
                    vector: pic_vector(v58_controller.pic, v58_irq),
                    handler: "",
                    reason: "masked"
                }
            end
            set v58_vector to pic_vector(v58_controller.pic, v58_irq)
        end
        set v58_handler to v58_controller.handlers[v58_irq]
        set v58_handler.count to v58_handler.count + 1
        set v58_handler.vector to v58_vector
        set v58_controller.handlers to list_set(v58_controller.handlers, v58_irq, v58_handler)
        set v58_controller.dispatched to v58_controller.dispatched + 1
        give back {
            ok: yes,
            controller: v58_controller,
            irq: v58_irq,
            vector: v58_vector,
            handler: v58_handler.name,
            present: v58_handler.present,
            reason: "ok"
        }
    end

    to irq_dispatch(v59_controller, v59_irq)
        give back irq_raise(v59_controller, v59_irq)
    end

    to irq_complete(v60_controller, v60_irq)
        if v60_irq < 0 or v60_irq >= PIC_IRQ_COUNT then
            give back {ok: no, controller: v60_controller, irq: v60_irq, reason: "bad_irq"}
        end
        if v60_controller.mode is "apic" then
            set v60_controller.apic to apic_eoi(v60_controller.apic)
        else
            set v60_controller.pic to pic_eoi(v60_controller.pic, v60_irq)
        end
        set v60_controller.eois to v60_controller.eois + 1
        give back {ok: yes, controller: v60_controller, irq: v60_irq, reason: "ok"}
    end

    to irq_eoi(v61_controller, v61_irq)
        give back irq_complete(v61_controller, v61_irq)
    end

    to irq_timer_new(v77_hz)
        set v77_controller to irq_controller_new()
        set v77_controller.timer to timer_new(v77_hz)
        set v77_timer to v77_controller.timer
        set v77_timer.irq to v77_controller.timer_irq
        set v77_controller.timer to timer_start(v77_timer)
        set v77_controller.pic to pic_unmask(v77_controller.pic, v77_controller.timer_irq)
        set v77_registered to irq_register(v77_controller, v77_controller.timer_irq, "timer")
        set v77_controller to v77_registered.controller
        set v77_controller.pic to pic_unmask(v77_controller.pic, 2)
        give back v77_controller
    end

    to irq_timer_advance(v78_controller, v78_ns)
        set v78_timer_result to timer_advance(v78_controller.timer, v78_ns)
        set v78_controller.timer to v78_timer_result.timer
        set v78_events to []
        set v78_i to 0
        while v78_i < v78_timer_result.fires
            set v78_raise to irq_raise(v78_controller, v78_controller.timer_irq)
            set v78_controller to v78_raise.controller
            set v78_events to push(v78_events, {
                ok: v78_raise.ok,
                irq: v78_raise.irq,
                vector: v78_raise.vector,
                handler: v78_raise.handler,
                reason: v78_raise.reason
            })
            set v78_i to v78_i + 1
        end
        give back {
            ok: v78_timer_result.ok,
            controller: v78_controller,
            timer: v78_controller.timer,
            fires: v78_timer_result.fires,
            ticks: v78_timer_result.ticks,
            events: v78_events,
            reason: v78_timer_result.reason
        }
    end

    to timer_controller_tick(v79_controller, v79_count)
        set v79_total to 0
        set v79_i to 0
        while v79_i < v79_count
            set v79_result to irq_timer_advance(v79_controller, timer_period_ns(v79_controller.timer))
            set v79_controller to v79_result.controller
            set v79_total to v79_total + v79_result.fires
            set v79_i to v79_i + 1
        end
        give back {
            ok: yes,
            controller: v79_controller,
            fires: v79_total,
            ticks: v79_controller.timer.ticks,
            reason: "ok"
        }
    end

    to irq_timer_stats(v80_controller)
        give back {
            mode: v80_controller.mode,
            dispatched: v80_controller.dispatched,
            dropped: v80_controller.dropped,
            eois: v80_controller.eois,
            timer_irq: v80_controller.timer_irq,
            timer: timer_stats(v80_controller.timer),
            pic: pic_stats(v80_controller.pic),
            apic: apic_stats(v80_controller.apic)
        }
    end

    to irq_stats(v81_controller)
        give back irq_timer_stats(v81_controller)
    end
end
