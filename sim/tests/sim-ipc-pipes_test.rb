test "ipc: ring buffer starts empty with clamped capacity"
    import SimIpc
    set ring to SimIpc.ring_new(4)
    expect ring.capacity to be 4
    expect ring.kind to be "pipe_ring"
    expect SimIpc.ring_count(ring) to be 0
    expect SimIpc.ring_free(ring) to be 4
    expect SimIpc.ring_is_empty(ring) to be yes
    expect SimIpc.ring_is_full(ring) to be no
    expect SimIpc.ring_high_water(ring) to be 0
    expect ring.buffer to be [0, 0, 0, 0]
    expect SimIpc.ring_new(0).capacity to be DEFAULT_PIPE_CAPACITY
    expect SimIpc.ring_new(-3).capacity to be DEFAULT_PIPE_CAPACITY
    expect SimIpc.ring_make(2).capacity to be 2
    expect SimIpc.ring_new_default().capacity to be DEFAULT_PIPE_CAPACITY
end

test "ipc: ring buffer write read peek and counters"
    import SimIpc
    set ring to SimIpc.ring_new(8)
    set written to SimIpc.ring_write(ring, [1, 2, 3])
    expect written.ok to be yes
    expect written.written to be 3
    expect written.remaining to be 0
    expect written.reason to be "ok"
    set ring to written.ring
    expect SimIpc.ring_count(ring) to be 3
    expect SimIpc.ring_free(ring) to be 5
    expect SimIpc.ring_high_water(ring) to be 3
    expect ring.bytes_written to be 3
    expect ring.writes to be 1

    set peeked to SimIpc.ring_peek(ring, 2)
    expect peeked.data to be [1, 2]
    expect SimIpc.ring_count(peeked.ring) to be 3
    expect SimIpc.ring_to_list(ring) to be [1, 2, 3]

    set read1 to SimIpc.ring_read(ring, 2)
    expect read1.ok to be yes
    expect read1.data to be [1, 2]
    expect read1.count to be 2
    expect read1.remaining to be 1
    set ring to read1.ring
    expect ring.bytes_read to be 2
    expect ring.reads to be 1

    set read2 to SimIpc.ring_read(ring, 5)
    expect read2.data to be [3]
    expect read2.count to be 1
    expect read2.remaining to be 0
    set ring to read2.ring
    expect SimIpc.ring_is_empty(ring) to be yes

    set empty to SimIpc.ring_read(ring, 1)
    expect empty.ok to be no
    expect empty.data to be []
    expect empty.reason to be "empty"
    expect empty.ring.empty_count to be 1
    set zero to SimIpc.ring_read(empty.ring, 0)
    expect zero.ok to be yes
    expect zero.data to be []
    expect zero.count to be 0
end

test "ipc: ring buffer wraps head and tail while preserving order"
    import SimIpc
    set ring to SimIpc.ring_new(4)
    set written to SimIpc.ring_write(ring, [1, 2, 3])
    set ring to written.ring
    set drained to SimIpc.ring_read(ring, 3)
    set ring to drained.ring
    expect ring.head to be 3
    expect ring.tail to be 3
    expect SimIpc.ring_count(ring) to be 0

    set wrapped to SimIpc.ring_write(ring, [4, 5, 6])
    expect wrapped.ok to be yes
    set ring to wrapped.ring
    expect ring.head to be 3
    expect ring.tail to be 2
    expect SimIpc.ring_count(ring) to be 3
    expect SimIpc.ring_to_list(ring) to be [4, 5, 6]
    expect ring.write_wraps to be 1
    expect SimIpc.ring_contiguous_read(ring) to be [4]

    set read1 to SimIpc.ring_read(ring, 2)
    expect read1.data to be [4, 5]
    set ring to read1.ring
    expect ring.head to be 1
    expect ring.read_wraps to be 1
    expect SimIpc.ring_to_list(ring) to be [6]
    expect SimIpc.ring_contiguous_read(ring) to be [6]
    expect SimIpc.ring_contiguous_write(ring) to be 2
end

test "ipc: ring buffer partial and full writes preserve existing bytes"
    import SimIpc
    set ring to SimIpc.ring_new(4)
    set full to SimIpc.ring_write(ring, [1, 2, 3, 4])
    expect full.ok to be yes
    set ring to full.ring
    expect SimIpc.ring_is_full(ring) to be yes

    set overflow to SimIpc.ring_write(ring, [5, 6])
    expect overflow.ok to be no
    expect overflow.written to be 0
    expect overflow.remaining to be 2
    expect overflow.reason to be "full"
    expect overflow.ring.full_count to be 1
    set ring to overflow.ring
    expect SimIpc.ring_to_list(ring) to be [1, 2, 3, 4]
    expect ring.bytes_written to be 4
    expect ring.writes to be 1

    set drained to SimIpc.ring_read(ring, 3)
    set ring to drained.ring
    set partial to SimIpc.ring_write(ring, [7, 8, 9, 10])
    expect partial.ok to be yes
    expect partial.written to be 3
    expect partial.remaining to be 1
    expect partial.reason to be "partial"
    expect partial.ring.full_count to be 2
    set ring to partial.ring
    expect ring.high_water to be 4
    expect SimIpc.ring_to_list(ring) to be [4, 7, 8, 9]
end

test "ipc: ring buffer rejects non-byte data without mutating state"
    import SimIpc
    set ring to SimIpc.ring_new(4)
    set high to SimIpc.ring_write(ring, [1, 256])
    expect high.ok to be no
    expect high.written to be 0
    expect high.reason to be "bad_byte"
    expect high.ring.count to be 0
    expect high.ring.bytes_written to be 0
    set negative to SimIpc.ring_write(ring, [-1])
    expect negative.ok to be no
    expect negative.reason to be "bad_byte"
    expect negative.ring.count to be 0
end

test "ipc: ring byte helpers and clearing"
    import SimIpc
    set ring to SimIpc.ring_new(4)
    set wrote to SimIpc.ring_write_byte(ring, 7)
    expect wrote.ok to be yes
    expect wrote.written to be 1
    set read to SimIpc.ring_read_byte(wrote.ring)
    expect read.ok to be yes
    expect read.byte to be 7
    expect SimIpc.ring_count(read.ring) to be 0
    set missing to SimIpc.ring_read_byte(read.ring)
    expect missing.ok to be no
    expect missing.byte to be nothing
    expect missing.reason to be "empty"

    set filled to SimIpc.ring_write(read.ring, [1, 2, 3])
    expect filled.ring.high_water to be 3
    set cleared to SimIpc.ring_clear(filled.ring)
    expect SimIpc.ring_count(cleared) to be 0
    expect cleared.head to be 0
    expect cleared.tail to be 0
    expect cleared.buffer to be [0, 0, 0, 0]
    expect cleared.high_water to be 3
    expect cleared.bytes_written to be 4
end

test "ipc: pipe creation exposes read and write ends"
    import SimIpc
    set pipe to SimIpc.pipe_new(8)
    expect pipe.kind to be "pipe"
    expect SimIpc.pipe_capacity(pipe) to be 8
    expect pipe.read_fd to be 0
    expect pipe.write_fd to be 1
    expect SimIpc.pipe_read_open(pipe) to be yes
    expect SimIpc.pipe_write_open(pipe) to be yes
    expect SimIpc.pipe_is_closed(pipe) to be no
    expect SimIpc.pipe_buffered(pipe) to be 0
    expect SimIpc.pipe_free(pipe) to be 8
    expect SimIpc.pipe_is_empty(pipe) to be yes
    expect SimIpc.pipe_is_full(pipe) to be no
    expect SimIpc.pipe_make(3).capacity to be 3
    expect SimIpc.pipe_new(0).capacity to be DEFAULT_PIPE_CAPACITY
end

test "ipc: pipe write and read round trip bytes"
    import SimIpc
    set pipe to SimIpc.pipe_new(8)
    set written to SimIpc.pipe_write(pipe, [10, 20, 30])
    expect written.ok to be yes
    expect written.written to be 3
    expect written.remaining to be 0
    expect written.reason to be "ok"
    expect written.signal to be 0
    expect written.blocked to be no
    set pipe to written.pipe
    expect SimIpc.pipe_buffered(pipe) to be 3
    expect pipe.bytes_written to be 3
    expect pipe.writes to be 1
    expect pipe.atomic_writes to be 1
    set stats to SimIpc.pipe_stats(pipe)
    expect stats.buffered to be 3
    expect stats.atomic_writes to be 1
    expect stats.high_water to be 3

    set read1 to SimIpc.pipe_read(pipe, 2)
    expect read1.ok to be yes
    expect read1.data to be [10, 20]
    expect read1.count to be 2
    expect read1.remaining to be 1
    expect read1.eof to be no
    set pipe to read1.pipe
    expect pipe.reads to be 1
    expect pipe.bytes_read to be 2

    set read2 to SimIpc.pipe_read(pipe, 8)
    expect read2.data to be [30]
    expect read2.count to be 1
    expect read2.remaining to be 0
    set pipe to read2.pipe
    expect SimIpc.pipe_buffered(pipe) to be 0
    expect pipe.bytes_read to be 3
end

test "ipc: small pipe writes are atomic and large writes can be partial"
    import SimIpc
    set pipe to SimIpc.pipe_new(4)
    set filled to SimIpc.pipe_write(pipe, [1, 2, 3, 4])
    expect filled.ok to be yes
    set pipe to filled.pipe

    set blocked to SimIpc.pipe_write(pipe, [5])
    expect blocked.ok to be no
    expect blocked.written to be 0
    expect blocked.remaining to be 1
    expect blocked.reason to be "would_block"
    expect blocked.blocked to be yes
    expect blocked.pipe.blocked_writes to be 1
    expect blocked.pipe.buffer.count to be 4

    set again to SimIpc.pipe_write_nonblock(pipe, [5])
    expect again.ok to be no
    expect again.written to be 0
    expect again.reason to be "again"

    set drained to SimIpc.pipe_read(pipe, 3)
    set pipe to drained.pipe
    set big to []
    set i to 0
    while i < PIPE_BUF + 1
        set big to push(big, 9)
        set i to i + 1
    end
    set partial to SimIpc.pipe_write(pipe, big)
    expect partial.ok to be yes
    expect partial.written to be 3
    expect partial.remaining to be PIPE_BUF + 1 - 3
    expect partial.pipe.partial_writes to be 1
end

test "ipc: nonblocking pipe reads report again until data arrives"
    import SimIpc
    set pipe to SimIpc.pipe_new(4)
    set empty to SimIpc.pipe_read_nonblock(pipe, 2)
    expect empty.ok to be no
    expect empty.data to be []
    expect empty.reason to be "again"
    expect empty.blocked to be no

    set blocked to SimIpc.pipe_read(pipe, 2)
    expect blocked.ok to be no
    expect blocked.reason to be "would_block"
    expect blocked.blocked to be yes
    expect blocked.pipe.blocked_reads to be 1

    set written to SimIpc.pipe_write(pipe, [1, 2])
    set read1 to SimIpc.pipe_read_nonblock(written.pipe, 4)
    expect read1.ok to be yes
    expect read1.data to be [1, 2]
    expect read1.count to be 2
    expect read1.eof to be no
end

test "ipc: closing the write end drains data then reports eof"
    import SimIpc
    set pipe to SimIpc.pipe_new(4)
    set written to SimIpc.pipe_write(pipe, [5, 6])
    set closed to SimIpc.pipe_close_write(written.pipe)
    expect closed.ok to be yes
    expect closed.endpoint to be "write"
    expect SimIpc.pipe_write_open(closed.pipe) to be no
    expect SimIpc.pipe_is_closed(closed.pipe) to be no

    set read1 to SimIpc.pipe_read(closed.pipe, 1)
    expect read1.ok to be yes
    expect read1.data to be [5]
    expect read1.eof to be no
    set read2 to SimIpc.pipe_read(read1.pipe, 4)
    expect read2.data to be [6]
    expect read2.eof to be no
    set eof to SimIpc.pipe_read(read2.pipe, 4)
    expect eof.ok to be yes
    expect eof.data to be []
    expect eof.eof to be yes
    expect eof.reason to be "eof"
    expect eof.pipe.eofs to be 1
    set again to SimIpc.pipe_read(eof.pipe, 4)
    expect again.eof to be yes
    expect again.pipe.eofs to be 2
end

test "ipc: closing the read end raises broken pipe on writes"
    import SimIpc
    set pipe to SimIpc.pipe_new(4)
    set written to SimIpc.pipe_write(pipe, [1, 2])
    set closed to SimIpc.pipe_close_read(written.pipe)
    expect closed.ok to be yes
    expect closed.endpoint to be "read"
    expect SimIpc.pipe_read_open(closed.pipe) to be no

    set broken to SimIpc.pipe_write(closed.pipe, [3])
    expect broken.ok to be no
    expect broken.written to be 0
    expect broken.reason to be "broken_pipe"
    expect broken.signal to be SIGPIPE
    expect broken.pipe.epipes to be 1
    expect broken.pipe.sigpipe_pending to be 1

    set read_bad to SimIpc.pipe_read(closed.pipe, 1)
    expect read_bad.ok to be no
    expect read_bad.reason to be "bad_fd"

    set write_closed to SimIpc.pipe_close_write(closed.pipe)
    expect write_closed.ok to be yes
    expect write_closed.pipe.closed to be yes
    set after to SimIpc.pipe_write(write_closed.pipe, [4])
    expect after.ok to be no
    expect after.reason to be "bad_fd"
    set read_after to SimIpc.pipe_read(write_closed.pipe, 1)
    expect read_after.ok to be no
    expect read_after.reason to be "bad_fd"

    set again to SimIpc.pipe_close_read(write_closed.pipe)
    expect again.ok to be no
    expect again.reason to be "already_closed"
end

test "ipc: read and write helpers validate the selected pipe end"
    import SimIpc
    set pipe to SimIpc.pipe_new(4)
    set wrong_write to SimIpc.pipe_write_to(pipe, pipe.read_fd, [1])
    expect wrong_write.ok to be no
    expect wrong_write.reason to be "wrong_end"
    set wrong_read to SimIpc.pipe_read_from(pipe, pipe.write_fd, 1)
    expect wrong_read.ok to be no
    expect wrong_read.reason to be "wrong_end"
    set bad_write to SimIpc.pipe_write_to(pipe, 99, [1])
    expect bad_write.reason to be "bad_fd"
    set bad_read to SimIpc.pipe_read_from(pipe, 99, 1)
    expect bad_read.reason to be "bad_fd"

    set ok_write to SimIpc.pipe_write_to(pipe, pipe.write_fd, [8])
    expect ok_write.ok to be yes
    set ok_read to SimIpc.pipe_read_from(ok_write.pipe, pipe.read_fd, 1)
    expect ok_read.data to be [8]
end

test "ipc: pipe table allocates fd pairs and rejects table overflow"
    import SimIpc
    set table to SimIpc.pipe_table_new(2)
    expect SimIpc.pipe_table_count(table) to be 0
    expect table.next_fd to be 0
    set opened to SimIpc.pipe_open(table, 4)
    expect opened.ok to be yes
    expect opened.read_fd to be 0
    expect opened.write_fd to be 1
    expect opened.reason to be "ok"
    set table to opened.table
    expect SimIpc.pipe_table_count(table) to be 1
    expect table.created to be 1
    expect table.next_fd to be 2

    set read_end to SimIpc.pipe_table_lookup(table, 0)
    expect read_end.ok to be yes
    expect read_end.endpoint to be "read"
    expect read_end.index to be 0
    set write_end to SimIpc.pipe_table_lookup(table, 1)
    expect write_end.ok to be yes
    expect write_end.endpoint to be "write"
    expect SimIpc.pipe_table_lookup(table, 99).reason to be "bad_fd"

    set second to SimIpc.pipe_open(table, 4)
    expect second.ok to be yes
    expect second.read_fd to be 2
    expect second.write_fd to be 3
    set full to SimIpc.pipe_open(second.table, 4)
    expect full.ok to be no
    expect full.reason to be "table_full"
    expect full.read_fd to be FD_INVALID
    set stats to SimIpc.pipe_table_stats(second.table)
    expect stats.pipes to be 2
    expect stats.created to be 2
    expect stats.next_fd to be 4
end

test "ipc: pipe table routes reads writes and end closures"
    import SimIpc
    set table to SimIpc.pipe_table_new(4)
    set opened to SimIpc.pipe_open(table, 8)
    set table to opened.table

    set written to SimIpc.pipe_table_write(table, opened.write_fd, [1, 2, 3])
    expect written.ok to be yes
    expect written.written to be 3
    expect written.signal to be 0
    set table to written.table
    set read1 to SimIpc.pipe_table_read(table, opened.read_fd, 2)
    expect read1.ok to be yes
    expect read1.data to be [1, 2]
    expect read1.eof to be no
    set table to read1.table

    set wrong_write to SimIpc.pipe_table_write(table, opened.read_fd, [4])
    expect wrong_write.ok to be no
    expect wrong_write.reason to be "wrong_end"
    set wrong_read to SimIpc.pipe_table_read(table, opened.write_fd, 1)
    expect wrong_read.ok to be no
    expect wrong_read.reason to be "wrong_end"
    set bad to SimIpc.pipe_table_write(table, 99, [4])
    expect bad.ok to be no
    expect bad.reason to be "bad_fd"

    set closed_read to SimIpc.pipe_table_close(table, opened.read_fd)
    expect closed_read.ok to be yes
    expect closed_read.endpoint to be "read"
    expect closed_read.closed_now to be no
    set table to closed_read.table
    expect SimIpc.pipe_table_lookup(table, opened.read_fd).reason to be "bad_fd"

    set broken to SimIpc.pipe_table_write(table, opened.write_fd, [5])
    expect broken.ok to be no
    expect broken.reason to be "broken_pipe"
    expect broken.signal to be SIGPIPE
    set table to broken.table
    expect SimIpc.pipe_table_stats(table).sigpipes to be 1

    set closed_write to SimIpc.pipe_table_close(table, opened.write_fd)
    expect closed_write.ok to be yes
    expect closed_write.endpoint to be "write"
    expect closed_write.closed_now to be yes
    set table to closed_write.table
    expect SimIpc.pipe_table_stats(table).closed to be 1
    expect SimIpc.pipe_table_close(table, opened.write_fd).reason to be "bad_fd"
end

test "ipc: signals start with default handlers and complete masks"
    import SimIpc
    set signals to SimIpc.signals_new()
    expect signals.kind to be "signals"
    expect length(signals.handlers) to be NSIG
    expect length(signals.pending) to be NSIG
    expect length(signals.blocked) to be NSIG
    expect signals.pending_count to be 0
    expect signals.deliveries to be 0
    expect signals.terminated to be no
    expect signals.stopped to be no
    expect SimIpc.signal_valid(0) to be no
    expect SimIpc.signal_valid(1) to be yes
    expect SimIpc.signal_valid(NSIG) to be no
    expect SimIpc.signal_handler(signals, SIGPIPE) to be SIG_DFL
    expect SimIpc.signal_handler(signals, SIGCHLD) to be SIG_DFL
    expect SimIpc.signal_catchable(SIGKILL) to be no
    expect SimIpc.signal_catchable(SIGSTOP) to be no
    expect SimIpc.signal_catchable(SIGTERM) to be yes
    expect SimIpc.signal_name(SIGPIPE) to be "SIGPIPE"
    expect SimIpc.signal_name(SIGTERM) to be "SIGTERM"
    expect SimIpc.signal_name(SIGKILL) to be "SIGKILL"
    expect SimIpc.signal_name(30) to be "SIG_UNKNOWN"
    expect SimIpc.signal_default_action(SIGCHLD) to be ACTION_IGNORE
    expect SimIpc.signal_default_action(SIGCONT) to be ACTION_CONTINUE
    expect SimIpc.signal_default_action(SIGSTOP) to be ACTION_STOP
    expect SimIpc.signal_default_action(SIGTSTP) to be ACTION_STOP
    expect SimIpc.signal_default_action(SIGTERM) to be ACTION_TERMINATE
end

test "ipc: signal handlers and blocks validate catchability"
    import SimIpc
    set signals to SimIpc.signals_new()
    set handled to SimIpc.signal_handle(signals, SIGTERM, 7)
    expect handled.ok to be yes
    expect SimIpc.signal_handler(handled.state, SIGTERM) to be 7
    set killed to SimIpc.signal_set(handled.state, SIGKILL, 7)
    expect killed.ok to be no
    expect killed.reason to be "uncatchable"
    expect SimIpc.signal_handler(killed.state, SIGKILL) to be SIG_DFL
    expect SimIpc.signal_set(signals, 0, SIG_IGN).reason to be "bad_signal"
    expect SimIpc.signal_set(signals, SIGTERM, -1).reason to be "bad_action"

    set ignored to SimIpc.signal_ignore(signals, SIGINT)
    expect ignored.ok to be yes
    expect SimIpc.signal_handler(ignored.state, SIGINT) to be SIG_IGN
    set defaulted to SimIpc.signal_default(ignored.state, SIGINT)
    expect SimIpc.signal_handler(defaulted.state, SIGINT) to be SIG_DFL

    set blocked to SimIpc.signal_block(signals, SIGUSR1)
    expect blocked.ok to be yes
    expect SimIpc.signal_is_blocked(blocked.state, SIGUSR1) to be yes
    expect SimIpc.signal_blocked_signals(blocked.state) to be [SIGUSR1]
    set unblocked to SimIpc.signal_unblock(blocked.state, SIGUSR1)
    expect unblocked.ok to be yes
    expect SimIpc.signal_is_blocked(unblocked.state, SIGUSR1) to be no
    expect SimIpc.signal_blocked_signals(unblocked.state) to be []
    expect SimIpc.signal_block(signals, SIGKILL).reason to be "uncatchable"
end

test "ipc: blocked pending signals defer until unblocked"
    import SimIpc
    set signals to SimIpc.signals_new()
    set raised to SimIpc.signal_raise(signals, SIGUSR1)
    expect raised.ok to be yes
    expect SimIpc.signal_is_pending(raised.state, SIGUSR1) to be yes
    expect raised.state.pending_count to be 1
    expect SimIpc.signal_pending_signals(raised.state) to be [SIGUSR1]
    set again to SimIpc.signal_raise(raised.state, SIGUSR1)
    expect again.state.pending_count to be 1
    expect again.state.last_signal to be SIGUSR1

    set blocked to SimIpc.signal_block(again.state, SIGUSR1)
    set deferred to SimIpc.signal_deliver(blocked.state)
    expect SimIpc.signal_is_pending(deferred, SIGUSR1) to be yes
    expect deferred.pending_count to be 1
    expect deferred.deliveries to be 0

    set unblocked to SimIpc.signal_unblock(deferred, SIGUSR1)
    set delivered to SimIpc.signal_deliver(unblocked.state)
    expect SimIpc.signal_is_pending(delivered, SIGUSR1) to be no
    expect delivered.pending_count to be 0
    expect delivered.deliveries to be 1
    expect delivered.default_actions to be 1
    expect delivered.terminated to be yes
    expect delivered.last_signal to be SIGUSR1
    expect delivered.last_action to be "terminated"
end

test "ipc: custom handlers ignore stop continue and kill defaults"
    import SimIpc
    set signals to SimIpc.signals_new()
    set handled to SimIpc.signal_handle(signals, SIGUSR2, 42)
    set raised to SimIpc.signal_raise(handled.state, SIGUSR2)
    set delivered to SimIpc.signal_deliver(raised.state)
    expect delivered.handler_calls to be 1
    expect delivered.deliveries to be 1
    expect delivered.caught to be [SIGUSR2]
    expect delivered.terminated to be no
    expect delivered.last_action to be "handled"

    set ignored to SimIpc.signal_ignore(signals, SIGINT)
    set raised_ignored to SimIpc.signal_raise(ignored.state, SIGINT)
    set delivered_ignored to SimIpc.signal_deliver(raised_ignored.state)
    expect delivered_ignored.ignored to be 1
    expect delivered_ignored.deliveries to be 0
    expect delivered_ignored.pending_count to be 0
    expect delivered_ignored.last_action to be "ignored"

    set child to SimIpc.signal_raise_now(signals, SIGCHLD)
    expect child.state.terminated to be no
    expect child.state.ignored to be 1
    expect child.state.last_action to be "ignored"

    set stopped to SimIpc.signal_raise_now(signals, SIGSTOP)
    expect stopped.state.stopped to be yes
    expect stopped.state.deliveries to be 1
    expect stopped.state.default_actions to be 1
    expect stopped.state.last_action to be "stopped"

    set continued to SimIpc.signal_raise_now(stopped.state, SIGCONT)
    expect continued.state.stopped to be no
    expect continued.state.continued to be 1
    expect continued.state.deliveries to be 2
    expect continued.state.last_action to be "continued"

    set killed to SimIpc.signal_raise_now(continued.state, SIGKILL)
    expect killed.ok to be yes
    expect killed.state.terminated to be yes
    expect killed.state.default_actions to be 2
    expect killed.state.last_signal to be SIGKILL
    expect killed.state.last_action to be "terminated"
end

test "ipc: broken pipe write delivers SIGPIPE to the signal state"
    import SimIpc
    set pipe to SimIpc.pipe_new(4)
    set closed to SimIpc.pipe_close_read(pipe)
    set signals to SimIpc.signals_new()
    set result to SimIpc.pipe_write_signals(closed.pipe, signals, [1])
    expect result.ok to be no
    expect result.reason to be "broken_pipe"
    expect result.signal to be SIGPIPE
    expect result.pipe.epipes to be 1
    expect result.signals.pending_count to be 0
    expect result.signals.deliveries to be 1
    expect result.signals.default_actions to be 1
    expect result.signals.terminated to be yes
    expect result.signals.last_signal to be SIGPIPE

    set caught_pipe to SimIpc.pipe_close_read(SimIpc.pipe_new(4))
    set catching to SimIpc.signal_handle(SimIpc.signals_new(), SIGPIPE, 9)
    set caught to SimIpc.pipe_write_signals(caught_pipe.pipe, catching.state, [2])
    expect caught.ok to be no
    expect caught.signals.handler_calls to be 1
    expect caught.signals.caught to be [SIGPIPE]
    expect caught.signals.terminated to be no
    expect caught.signals.pending_count to be 0
    expect caught.signals.last_action to be "handled"
end

test "ipc: long stream through a small ring preserves bytes across wraps"
    import SimIpc
    set ring to SimIpc.ring_new(7)
    set i to 0
    while i < 50
        set expected to i mod 256
        set written to SimIpc.ring_write(ring, [expected])
        expect written.ok to be yes
        expect written.written to be 1
        set ring to written.ring
        set read to SimIpc.ring_read(ring, 1)
        expect read.ok to be yes
        expect read.count to be 1
        expect read.data[0] to be expected
        set ring to read.ring
        set i to i + 1
    end
    expect SimIpc.ring_count(ring) to be 0
    expect ring.bytes_written to be 50
    expect ring.bytes_read to be 50
    expect ring.writes to be 50
    expect ring.reads to be 50
    expect ring.write_wraps > 0 to be yes
    expect ring.read_wraps > 0 to be yes
end
