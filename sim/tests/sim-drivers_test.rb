test "drivers: descriptor ring starts empty and allocates around the table"
    import SimDrivers
    set ring to SimDrivers.ring_new(4)
    expect ring.kind to be "virtq"
    expect ring.size to be 4
    expect ring.num_free to be 4
    expect ring.next_desc to be 0
    expect ring.avail_idx to be 0
    expect ring.used_idx to be 0
    expect length(ring.descs) to be 4
    expect ring.descs[0].in_use to be no
    expect SimDrivers.ring_size(ring) to be 4
    expect SimDrivers.ring_free_count(ring) to be 4
    expect SimDrivers.ring_full(ring) to be no
    expect SimDrivers.ring_new(0).size to be VIRTQ_SIZE
    expect SimDrivers.new_ring().size to be VIRTQ_SIZE

    set a to SimDrivers.desc_alloc(ring, 4096, 512, 0)
    expect a.ok to be yes
    expect a.index to be 0
    expect a.reason to be "ok"
    set ring to a.ring
    set b to SimDrivers.desc_alloc(ring, 8192, 512, DESC_F_WRITE)
    expect b.index to be 1
    set ring to b.ring
    expect SimDrivers.ring_free_count(ring) to be 2
    expect ring.descs[1].addr to be 8192
    expect ring.descs[1].len to be 512
    expect ring.descs[1].flags to be DESC_F_WRITE
    expect ring.descs[1].in_use to be yes

    set c to SimDrivers.desc_alloc(ring, 1, 1, 0)
    set ring to c.ring
    set d to SimDrivers.desc_alloc(ring, 2, 2, 0)
    set ring to d.ring
    expect SimDrivers.ring_full(ring) to be yes
    set full to SimDrivers.desc_alloc(ring, 3, 3, 0)
    expect full.ok to be no
    expect full.index to be -1
    expect full.reason to be "full"

    set freed to SimDrivers.desc_free(ring, 1)
    expect freed.ok to be yes
    expect freed.index to be 1
    set ring to freed.ring
    expect SimDrivers.ring_free_count(ring) to be 1
    expect ring.descs[1].in_use to be no
    set reused to SimDrivers.desc_alloc(ring, 99, 7, 0)
    expect reused.ok to be yes
    expect reused.index to be 1
    set ring to reused.ring
    expect ring.descs[1].addr to be 99
    expect ring.allocs to be 5
    expect ring.frees to be 1

    set bad to SimDrivers.desc_free(ring, 9)
    expect bad.ok to be no
    expect bad.reason to be "bad_index"
    set twice to SimDrivers.desc_free(ring, 1)
    set twiceRing to twice.ring
    expect twice.ok to be yes
    set again to SimDrivers.desc_free(twiceRing, 1)
    expect again.ok to be no
    expect again.reason to be "not_allocated"
end

test "drivers: descriptor chains link segments and free cleanly"
    import SimDrivers
    set ring to SimDrivers.ring_new(6)
    set segments to [
        {addr: 100, len: 8, flags: 0},
        {addr: 200, len: 16, flags: DESC_F_WRITE},
        {addr: 300, len: 32, flags: DESC_F_WRITE}
    ]
    set chain to SimDrivers.desc_alloc_chain(ring, segments)
    expect chain.ok to be yes
    expect chain.head to be 0
    expect chain.indices to be [0, 1, 2]
    set ring to chain.ring
    expect ring.num_free to be 3
    expect ring.descs[0].next to be 1
    expect ring.descs[0].flags to be DESC_F_NEXT
    expect ring.descs[1].next to be 2
    expect ring.descs[1].flags to be DESC_F_NEXT + DESC_F_WRITE
    expect ring.descs[2].next to be 0
    expect ring.descs[2].flags to be DESC_F_WRITE

    set freed to SimDrivers.desc_free_chain(ring, chain.indices)
    expect freed.ok to be yes
    expect freed.ring.num_free to be 6
    expect freed.ring.frees to be 3
    expect freed.ring.descs[0].in_use to be no
    expect freed.ring.descs[2].in_use to be no
end

test "drivers: avail ring wraps and preserves FIFO order"
    import SimDrivers
    set ring to SimDrivers.ring_new(3)
    set i to 0
    while i < 3
        set pushed to SimDrivers.ring_avail_push(ring, i * 10)
        expect pushed.ok to be yes
        set ring to pushed.ring
        set i to i + 1
    end
    expect ring.avail_idx to be 3
    expect ring.avail_wraps to be 1
    set i to 0
    while i < 3
        set drained to SimDrivers.ring_avail_pop(ring)
        expect drained.ok to be yes
        expect drained.head to be i * 10
        expect drained.index to be i
        set ring to drained.ring
        set i to i + 1
    end
    set i to 3
    while i < 5
        set pushed to SimDrivers.ring_avail_push(ring, i * 10)
        expect pushed.ok to be yes
        set ring to pushed.ring
        set i to i + 1
    end
    expect ring.avail_idx to be 5
    expect ring.last_avail to be 3
    expect ring.avail_wraps to be 1
    expect ring.avail_pushes to be 5
    expect SimDrivers.ring_avail_count(ring) to be 2
    expect SimDrivers.ring_has_avail(ring) to be yes
    expect ring.avail_ring[0] to be 30
    expect ring.avail_ring[1] to be 40
    expect ring.avail_ring[2] to be 20

    set i to 3
    while i < 5
        set popped to SimDrivers.ring_avail_pop(ring)
        expect popped.ok to be yes
        expect popped.head to be i * 10
        expect popped.index to be i
        set ring to popped.ring
        set i to i + 1
    end
    expect ring.last_avail to be 5
    expect SimDrivers.ring_avail_count(ring) to be 0
    expect SimDrivers.ring_has_avail(ring) to be no
    set empty to SimDrivers.ring_avail_pop(ring)
    expect empty.ok to be no
    expect empty.reason to be "empty"
    expect empty.head to be -1
    expect empty.ring.last_avail to be 5
end

test "drivers: avail ring refuses overflow without moving indices"
    import SimDrivers
    set ring to SimDrivers.ring_new(2)
    set first to SimDrivers.ring_avail_push(ring, 7)
    set ring to first.ring
    set second to SimDrivers.ring_avail_push(ring, 8)
    set ring to second.ring
    set full to SimDrivers.ring_avail_push(ring, 9)
    expect full.ok to be no
    expect full.reason to be "full"
    expect full.ring.avail_idx to be 2
    expect full.ring.last_avail to be 0
    expect SimDrivers.ring_avail_count(full.ring) to be 2
end

test "drivers: used ring wraps and reports completions"
    import SimDrivers
    set ring to SimDrivers.ring_new(2)
    set a to SimDrivers.ring_used_push(ring, 4, 512)
    expect a.ok to be yes
    set ring to a.ring
    set b to SimDrivers.ring_used_push(ring, 5, 256)
    set ring to b.ring
    expect ring.used_idx to be 2
    expect ring.used_wraps to be 1
    set full to SimDrivers.ring_used_push(ring, 6, 64)
    expect full.ok to be no
    expect full.reason to be "full"
    expect full.ring.used_idx to be 2
    set ring to full.ring

    set first to SimDrivers.ring_used_pop(ring)
    expect first.ok to be yes
    expect first.id to be 4
    expect first.len to be 512
    expect first.index to be 0
    set ring to first.ring
    set second to SimDrivers.ring_used_pop(ring)
    expect second.id to be 5
    expect second.len to be 256
    set ring to second.ring
    expect SimDrivers.ring_used_count(ring) to be 0
    expect SimDrivers.ring_has_used(ring) to be no
    set empty to SimDrivers.ring_used_pop(ring)
    expect empty.ok to be no
    expect empty.reason to be "empty"
    expect empty.id to be -1

    set c to SimDrivers.ring_used_push(ring, 6, 32)
    set ring to c.ring
    expect ring.used_idx to be 3
    expect ring.used_wraps to be 1
    expect ring.used_ring[0].id to be 6
end

test "drivers: block device reads unwritten sectors as zero"
    import SimDrivers
    set disk to SimDrivers.block_new(4)
    expect disk.kind to be "block"
    expect disk.device_id to be VIRTIO_ID_BLOCK
    expect SimDrivers.block_sector_size(disk) to be SECTOR_SIZE
    expect SimDrivers.block_capacity(disk) to be 4
    expect SimDrivers.block_capacity_bytes(disk) to be 4 * SECTOR_SIZE
    expect length(disk.storage) to be 4
    expect disk.storage[0] to be nothing
    expect disk.queue.size to be VIRTQ_SIZE
    expect SimDrivers.block_new(0).sector_count to be DEFAULT_SECTORS
    expect SimDrivers.new_block(2).sector_count to be 2
    expect SimDrivers.virtio_block_new(3).sector_count to be 3
    expect SimDrivers.block_device_new(5).sector_count to be 5
    expect SimDrivers.block_new_default().sector_count to be DEFAULT_SECTORS

    set read to SimDrivers.block_read(disk, 0)
    expect read.ok to be yes
    expect read.sector to be 0
    expect read.reason to be "ok"
    expect length(read.data) to be SECTOR_SIZE
    expect read.data[0] to be 0
    expect read.data[511] to be 0
    set disk to read.device
    expect disk.reads to be 1
    expect disk.bytes_read to be SECTOR_SIZE
end

test "drivers: block sector write and read round trip preserves bytes"
    import SimDrivers
    set disk to SimDrivers.block_new(4)
    set data to []
    set i to 0
    while i < SECTOR_SIZE
        set data to push(data, i mod 256)
        set i to i + 1
    end
    set write to SimDrivers.block_write(disk, 1, data)
    expect write.ok to be yes
    expect write.written to be SECTOR_SIZE
    expect write.reason to be "ok"
    set disk to write.device
    expect disk.writes to be 1
    expect disk.bytes_written to be SECTOR_SIZE
    expect disk.storage[1] to be data

    set read to SimDrivers.block_read(disk, 1)
    expect read.ok to be yes
    expect read.data to be data
    set disk to read.device
    set blank to SimDrivers.block_read(disk, 0)
    expect blank.data[0] to be 0
    expect blank.data[100] to be 0
    set disk to blank.device
    expect SimDrivers.block_stats(disk).reads to be 2
    expect SimDrivers.block_stats(disk).writes to be 1
end

test "drivers: block rejects invalid sectors lengths and bytes"
    import SimDrivers
    set disk to SimDrivers.block_new(2)
    set low to SimDrivers.block_read(disk, -1)
    expect low.ok to be no
    expect low.reason to be "bad_sector"
    expect low.data to be []
    expect low.device.errors to be 1
    set disk to low.device
    set high to SimDrivers.block_read(disk, 2)
    expect high.ok to be no
    expect high.reason to be "bad_sector"
    set disk to high.device

    set short to SimDrivers.block_write(disk, 0, [1, 2, 3])
    expect short.ok to be no
    expect short.reason to be "bad_length"
    set disk to short.device
    set badByte to SimDrivers.block_write(disk, 0, [256])
    expect badByte.ok to be no
    expect badByte.reason to be "bad_length"

    set zeros to []
    set i to 0
    while i < SECTOR_SIZE
        set zeros to push(zeros, 0)
        set i to i + 1
    end
    set badByte to SimDrivers.block_write(disk, 0, SimDrivers.list_set(zeros, 5, 300))
    expect badByte.ok to be no
    expect badByte.reason to be "bad_byte"
    set disk to badByte.device
    expect disk.errors to be 4
    expect disk.last_reason to be "bad_byte"
end

test "drivers: block multi-sector helpers read and write contiguous data"
    import SimDrivers
    set disk to SimDrivers.block_new(4)
    set data to []
    set i to 0
    while i < SECTOR_SIZE * 2
        set data to push(data, (i + 1) mod 256)
        set i to i + 1
    end
    set write to SimDrivers.block_write_bytes(disk, 1, data)
    expect write.ok to be yes
    expect write.written to be SECTOR_SIZE * 2
    set disk to write.device
    expect disk.writes to be 2

    set read to SimDrivers.block_read_bytes(disk, 1, 2)
    expect read.ok to be yes
    expect read.data to be data
    expect length(read.data) to be SECTOR_SIZE * 2
    set disk to read.device
    expect disk.reads to be 2

    set badCount to SimDrivers.block_read_bytes(disk, 3, 2)
    expect badCount.ok to be no
    expect badCount.reason to be "bad_sector"
    set badLength to SimDrivers.block_write_bytes(disk, 0, [1, 2, 3])
    expect badLength.ok to be no
    expect badLength.reason to be "bad_length"
end

test "drivers: block virtio queue processes sector requests across wraps"
    import SimDrivers
    set disk to SimDrivers.block_new(4)
    set data to []
    set i to 0
    while i < SECTOR_SIZE
        set data to push(data, (i * 3) mod 256)
        set i to i + 1
    end
    set write to SimDrivers.block_submit_write(disk, 2, data)
    expect write.ok to be yes
    expect write.written to be SECTOR_SIZE
    expect write.descriptor to be 0
    expect write.reason to be "ok"
    set disk to write.device
    expect disk.queue.num_free to be VIRTQ_SIZE
    expect disk.queue.avail_pops to be 1
    expect disk.queue.used_pops to be 1

    set i to 0
    while i < VIRTQ_SIZE + 2
        set read to SimDrivers.block_submit_read(disk, 2)
        expect read.ok to be yes
        expect read.data to be data
        set disk to read.device
        set i to i + 1
    end
    expect disk.queue.num_free to be VIRTQ_SIZE
    expect disk.queue.avail_wraps to be 1
    expect disk.queue.used_wraps to be 1
    expect disk.queue.allocs to be VIRTQ_SIZE + 3
    expect disk.queue.frees to be VIRTQ_SIZE + 3
    expect disk.queue.avail_idx to be VIRTQ_SIZE + 3
    expect disk.queue.last_avail to be disk.queue.avail_idx
    expect disk.queue.last_used to be disk.queue.used_idx

    set bad to SimDrivers.block_submit_read(disk, 9)
    expect bad.ok to be no
    expect bad.reason to be "bad_sector"
    expect bad.descriptor to be -1
end

test "drivers: block fill zero and aliases share sector semantics"
    import SimDrivers
    set disk to SimDrivers.block_new(2)
    set fill to SimDrivers.block_fill(disk, 0, 171)
    expect fill.ok to be yes
    set disk to fill.device
    set read to SimDrivers.block_read_sector(disk, 0)
    expect read.data[0] to be 171
    expect read.data[511] to be 171
    set disk to read.device
    set zero to SimDrivers.block_zero(disk, 0)
    set disk to zero.device
    set readZero to SimDrivers.read_sector(disk, 0)
    expect readZero.data[0] to be 0
    expect readZero.data[511] to be 0
    set disk to readZero.device
    set aliased to SimDrivers.virtio_block_read(disk, 1)
    expect aliased.ok to be yes
    set writeAlias to SimDrivers.virtio_block_write(aliased.device, 1, aliased.data)
    expect writeAlias.ok to be yes
    set writeAlias2 to SimDrivers.write_sector(writeAlias.device, 1, aliased.data)
    expect writeAlias2.ok to be yes
end

test "drivers: console writes reads and drains text"
    import SimDrivers
    set con to SimDrivers.console_new()
    expect con.kind to be "console"
    expect con.device_id to be VIRTIO_ID_CONSOLE
    expect SimDrivers.console_has_input(con) to be no
    set written to SimDrivers.console_write(con, "Hi\n")
    expect written.ok to be yes
    expect written.written to be 3
    set con to written.device
    expect SimDrivers.console_output(con) to be "Hi\n"
    expect con.writes to be 3
    expect con.lines to be 1
    expect SimDrivers.console_stats(con).pending_output to be 3

    set drained to SimDrivers.console_drain(con)
    expect drained.text to be "Hi\n"
    expect drained.device.out to be []
    set con to drained.device
    set empty to SimDrivers.console_read(con)
    expect empty.ok to be no
    expect empty.value to be 0
    expect empty.reason to be "empty"
    set con to empty.device

    set pushed to SimDrivers.console_push_input(con, "xy")
    expect pushed.pushed to be 2
    set con to pushed.device
    expect SimDrivers.console_has_input(con) to be yes
    set one to SimDrivers.console_read(con)
    expect one.ok to be yes
    expect one.value to be 120
    set con to one.device
    set two to SimDrivers.console_read(con)
    expect two.value to be 121
    set con to two.device
    expect SimDrivers.console_has_input(con) to be no
    set text to SimDrivers.console_read_text(con, 2)
    expect text.text to be ""
    expect text.device.reads to be 2
    expect SimDrivers.console_stats(text.device).reads to be 2
end

test "drivers: clock ticks advance nanoseconds and fire alarms"
    import SimDrivers
    set clk to SimDrivers.clock_new(1000)
    expect clk.kind to be "clock"
    expect clk.hz to be 1000
    expect clk.ticks to be 0
    expect clk.nanoseconds to be 0
    expect SimDrivers.clock_hz(clk) to be 1000
    expect SimDrivers.clock_new(0).hz to be CLOCK_HZ
    expect SimDrivers.clock_new_default().hz to be CLOCK_HZ
    expect SimDrivers.new_clock().hz to be CLOCK_HZ
    expect SimDrivers.virtio_clock_new(2000).hz to be 2000

    set ticked to SimDrivers.clock_tick(clk, 250)
    expect ticked.ok to be yes
    expect ticked.ticks to be 250
    expect ticked.nanoseconds to be 250000000
    set clk to ticked.device
    set once to SimDrivers.clock_tick_once(clk)
    expect once.ticks to be 251
    expect once.nanoseconds to be 251000000
    set clk to once.device

    set advanced to SimDrivers.clock_advance_ns(clk, 749000000)
    expect advanced.ok to be yes
    expect advanced.nanoseconds to be 1000000000
    expect advanced.ticks to be 1000
    set clk to advanced.device
    expect SimDrivers.clock_now_ns(clk) to be 1000000000
    expect SimDrivers.clock_now_us(clk) to be 1000000
    expect SimDrivers.clock_now_ms(clk) to be 1000
    expect SimDrivers.clock_seconds(clk) to be 1

    set alarm to SimDrivers.clock_set_alarm(clk, 1500000000)
    expect alarm.ok to be yes
    set clk to alarm.device
    expect SimDrivers.clock_pending_alarms(clk) to be 1
    set early to SimDrivers.clock_tick(clk, 100)
    set clk to early.device
    expect clk.alarm_hits to be 0
    expect SimDrivers.clock_pending_alarms(clk) to be 1
    set late to SimDrivers.clock_advance_ns(clk, 400000000)
    set clk to late.device
    expect clk.nanoseconds to be 1500000000
    expect clk.alarm_hits to be 1
    expect clk.last_alarm to be 1500000000
    expect SimDrivers.clock_pending_alarms(clk) to be 0
    set past to SimDrivers.clock_set_alarm(clk, 1)
    expect past.ok to be no
    expect past.reason to be "in_past"
    set bad to SimDrivers.clock_advance_ns(clk, -1)
    expect bad.ok to be no
    expect bad.reason to be "bad_ns"

    set read to SimDrivers.clock_read(clk)
    expect read.ok to be yes
    expect read.ticks to be clk.ticks
    expect read.nanoseconds to be clk.nanoseconds
    set stats to SimDrivers.clock_stats(read.device)
    expect stats.hz to be 1000
    expect stats.alarms to be 1
    expect stats.alarm_hits to be 1
    expect SimDrivers.clock_reset(read.device).nanoseconds to be 0
end

test "drivers: network sends receives frames and enforces mtu"
    import SimDrivers
    set nic to SimDrivers.net_new_default()
    expect nic.kind to be "net"
    expect nic.device_id to be VIRTIO_ID_NET
    expect SimDrivers.net_mac(nic) to be DEFAULT_MAC
    expect SimDrivers.net_mtu(nic) to be DEFAULT_MTU
    expect SimDrivers.net_has_rx(nic) to be no
    expect SimDrivers.net_tx_count(nic) to be 0
    expect SimDrivers.net_rx_count(nic) to be 0
    expect SimDrivers.net_new("").mac to be DEFAULT_MAC
    expect SimDrivers.new_net("aa:bb").mac to be "aa:bb"
    expect SimDrivers.virtio_net_new("cc:dd").mac to be "cc:dd"

    set sent to SimDrivers.net_send(nic, [1, 2, 3])
    expect sent.ok to be yes
    expect sent.length to be 3
    set nic to sent.device
    expect nic.tx_frames to be 1
    expect nic.tx_bytes to be 3
    expect SimDrivers.net_tx_count(nic) to be 1
    expect SimDrivers.net_recv(nic).ok to be no

    set incoming to SimDrivers.net_receive(nic, [4, 5])
    expect incoming.ok to be yes
    set nic to incoming.device
    expect nic.rx_frames to be 1
    expect nic.rx_bytes to be 2
    expect SimDrivers.net_has_rx(nic) to be yes
    expect SimDrivers.net_peek(nic).frame to be [4, 5]
    set received to SimDrivers.net_recv(nic)
    expect received.ok to be yes
    expect received.frame to be [4, 5]
    expect received.length to be 2
    set nic to received.device
    expect SimDrivers.net_has_rx(nic) to be no
    set empty to SimDrivers.net_recv(nic)
    expect empty.ok to be no
    expect empty.reason to be "empty"

    set badByte to SimDrivers.net_send(nic, [256])
    expect badByte.ok to be no
    expect badByte.reason to be "bad_frame"
    set nic to badByte.device
    expect nic.dropped to be 1
    set longFrame to []
    set i to 0
    while i < DEFAULT_MTU + NET_HEADER_SIZE + 1
        set longFrame to push(longFrame, 0)
        set i to i + 1
    end
    set tooBig to SimDrivers.net_send(nic, longFrame)
    expect tooBig.ok to be no
    expect tooBig.reason to be "bad_frame"
    set nic to tooBig.device
    expect nic.dropped to be 2

    set loop to SimDrivers.net_set_loopback(nic, yes)
    set nic to loop.device
    set echoed to SimDrivers.net_send(nic, [9, 8])
    expect echoed.ok to be yes
    set nic to echoed.device
    expect SimDrivers.net_has_rx(nic) to be yes
    set got to SimDrivers.net_recv(nic)
    expect got.frame to be [9, 8]
    set nic to got.device

    set stats to SimDrivers.net_stats(nic)
    expect stats.mac to be DEFAULT_MAC
    expect stats.tx_frames to be 2
    expect stats.rx_frames to be 2
    expect stats.tx_pending to be 2
    expect stats.rx_pending to be 0
    expect stats.loopback to be yes

    set emptyMac to SimDrivers.net_set_mac(nic, "")
    expect emptyMac.ok to be no
    expect emptyMac.reason to be "bad_mac"
    set badMtu to SimDrivers.net_set_mtu(nic, 0)
    expect badMtu.ok to be no
    expect badMtu.reason to be "bad_mtu"
    set mtu to SimDrivers.net_set_mtu(nic, 4)
    expect mtu.ok to be yes
    set tooLarge to SimDrivers.net_send(mtu.device, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    expect tooLarge.ok to be no
end

test "drivers: loopback helper restores direct mode and delivers frame"
    import SimDrivers
    set nic to SimDrivers.net_new("52:54:00:aa:bb:cc")
    set sent to SimDrivers.net_loopback_send(nic, [1, 2, 3, 4])
    expect sent.ok to be yes
    expect sent.device.loopback to be no
    expect SimDrivers.net_rx_count(sent.device) to be 1
    set got to SimDrivers.net_recv(sent.device)
    expect got.frame to be [1, 2, 3, 4]
end

test "drivers: machine integrates block console clock and net devices"
    import SimDrivers
    set machine to SimDrivers.machine_new(2)
    expect machine.block.sector_count to be 2
    expect machine.console.kind to be "console"
    expect machine.clock.hz to be CLOCK_HZ
    expect machine.net.mac to be DEFAULT_MAC
    expect SimDrivers.machine_new_default().block.sector_count to be DEFAULT_SECTORS

    set ticked to SimDrivers.machine_tick(machine, 5)
    expect ticked.ok to be yes
    expect ticked.machine.clock.ticks to be 5
    set machine to ticked.machine
    set con to SimDrivers.console_write(machine.console, "boot\n")
    set machine.console to con.device
    set diskWrite to SimDrivers.block_write(machine.block, 0, SimDrivers.zero_bytes(SECTOR_SIZE))
    set machine.block to diskWrite.device
    set sent to SimDrivers.net_send(machine.net, [7, 7])
    set machine.net to sent.device

    set stats to SimDrivers.machine_stats(machine)
    expect stats.block.sectors to be 2
    expect stats.console.bytes_written to be 5
    expect stats.clock.ticks to be 5
    expect stats.net.tx_frames to be 1
end
