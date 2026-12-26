test "kpipe-ringbuf: ring starts empty with clamped capacity"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    expect ring.kind to be "kpipe_ring"
    expect ring.capacity to be 4
    expect SimKpipe.kpipe_ring_count(ring) to be 0
    expect SimKpipe.kpipe_ring_free(ring) to be 4
    expect SimKpipe.kpipe_ring_is_empty(ring) to be yes
    expect SimKpipe.kpipe_ring_is_full(ring) to be no
    expect ring.high_water to be 0
    expect ring.buffer to be [0, 0, 0, 0]
    expect SimKpipe.kpipe_ring_new(0).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new(-3).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_make(2).capacity to be 2
    expect SimKpipe.kpipe_ring_new_default().capacity to be KPIPE_DEFAULT_CAPACITY
end

test "kpipe-ringbuf: ring write read peek and counters"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(8)
    set written to SimKpipe.kpipe_ring_write(ring, [1, 2, 3])
    expect written.ok to be yes
    expect written.written to be 3
    expect written.remaining to be 0
    expect written.reason to be "ok"
    set ring to written.ring
    expect SimKpipe.kpipe_ring_count(ring) to be 3
    expect SimKpipe.kpipe_ring_free(ring) to be 5
    expect ring.high_water to be 3
    expect ring.bytes_written to be 3
    expect ring.writes to be 1

    set peeked to SimKpipe.kpipe_ring_peek(ring, 2)
    expect peeked.data to be [1, 2]
    expect SimKpipe.kpipe_ring_count(peeked.ring) to be 3
    expect SimKpipe.kpipe_ring_to_list(ring) to be [1, 2, 3]

    set read1 to SimKpipe.kpipe_ring_read(ring, 2)
    expect read1.ok to be yes
    expect read1.data to be [1, 2]
    expect read1.count to be 2
    expect read1.remaining to be 1
    set ring to read1.ring
    expect ring.bytes_read to be 2
    expect ring.reads to be 1

    set read2 to SimKpipe.kpipe_ring_read(ring, 5)
    expect read2.data to be [3]
    expect read2.count to be 1
    expect read2.remaining to be 0
    set ring to read2.ring
    expect SimKpipe.kpipe_ring_is_empty(ring) to be yes

    set empty to SimKpipe.kpipe_ring_read(ring, 1)
    expect empty.ok to be no
    expect empty.data to be []
    expect empty.reason to be "empty"
    expect empty.ring.empty_count to be 1
    set zero to SimKpipe.kpipe_ring_read(empty.ring, 0)
    expect zero.ok to be yes
    expect zero.data to be []
    expect zero.count to be 0
end

test "kpipe-ringbuf: ring wraps head and tail while preserving order"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set written to SimKpipe.kpipe_ring_write(ring, [1, 2, 3])
    set ring to written.ring
    set drained to SimKpipe.kpipe_ring_read(ring, 3)
    set ring to drained.ring
    expect ring.head to be 3
    expect ring.tail to be 3
    expect SimKpipe.kpipe_ring_count(ring) to be 0

    set wrapped to SimKpipe.kpipe_ring_write(ring, [4, 5, 6])
    expect wrapped.ok to be yes
    set ring to wrapped.ring
    expect ring.head to be 3
    expect ring.tail to be 2
    expect SimKpipe.kpipe_ring_count(ring) to be 3
    expect SimKpipe.kpipe_ring_to_list(ring) to be [4, 5, 6]
    expect ring.write_wraps to be 1

    set read1 to SimKpipe.kpipe_ring_read(ring, 2)
    expect read1.data to be [4, 5]
    set ring to read1.ring
    expect ring.head to be 1
    expect ring.read_wraps to be 1
    expect SimKpipe.kpipe_ring_to_list(ring) to be [6]
end

test "kpipe-ringbuf: ring partial and full writes preserve existing bytes"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set full to SimKpipe.kpipe_ring_write(ring, [1, 2, 3, 4])
    expect full.ok to be yes
    set ring to full.ring
    expect SimKpipe.kpipe_ring_is_full(ring) to be yes

    set overflow to SimKpipe.kpipe_ring_write(ring, [5, 6])
    expect overflow.ok to be no
    expect overflow.written to be 0
    expect overflow.remaining to be 2
    expect overflow.reason to be "full"
    expect overflow.ring.full_count to be 1
    set ring to overflow.ring
    expect SimKpipe.kpipe_ring_to_list(ring) to be [1, 2, 3, 4]
    expect ring.bytes_written to be 4
    expect ring.writes to be 1

    set drained to SimKpipe.kpipe_ring_read(ring, 3)
    set ring to drained.ring
    set partial to SimKpipe.kpipe_ring_write(ring, [7, 8, 9, 10])
    expect partial.ok to be yes
    expect partial.written to be 3
    expect partial.remaining to be 1
    expect partial.reason to be "partial"
    expect partial.ring.full_count to be 2
    set ring to partial.ring
    expect ring.high_water to be 4
    expect SimKpipe.kpipe_ring_to_list(ring) to be [4, 7, 8, 9]
end

test "kpipe-ringbuf: ring rejects non-byte data without mutating state"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set high to SimKpipe.kpipe_ring_write(ring, [1, 256])
    expect high.ok to be no
    expect high.written to be 0
    expect high.reason to be "bad_byte"
    expect high.ring.count to be 0
    expect high.ring.bytes_written to be 0
    set negative to SimKpipe.kpipe_ring_write(ring, [-1])
    expect negative.ok to be no
    expect negative.reason to be "bad_byte"
    expect negative.ring.count to be 0
end

test "kpipe-ringbuf: ring byte helpers and clearing"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write_byte(ring, 7)
    expect wrote.ok to be yes
    expect wrote.written to be 1
    set read to SimKpipe.kpipe_ring_read_byte(wrote.ring)
    expect read.ok to be yes
    expect read.byte to be 7
    expect SimKpipe.kpipe_ring_count(read.ring) to be 0
    set missing to SimKpipe.kpipe_ring_read_byte(read.ring)
    expect missing.ok to be no
    expect missing.byte to be nothing
    expect missing.reason to be "empty"

    set filled to SimKpipe.kpipe_ring_write(read.ring, [1, 2, 3])
    expect filled.ring.high_water to be 3
    set cleared to SimKpipe.kpipe_ring_clear(filled.ring)
    expect SimKpipe.kpipe_ring_count(cleared) to be 0
    expect cleared.head to be 0
    expect cleared.tail to be 0
    expect cleared.buffer to be [0, 0, 0, 0]
    expect cleared.high_water to be 3
    expect cleared.bytes_written to be 4
end

test "kpipe-ringbuf: anonymous pipe exposes read and write descriptors"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(8)
    expect pipe.kind to be "kpipe"
    expect SimKpipe.kpipe_capacity(pipe) to be 8
    expect pipe.read_fd to be 0
    expect pipe.write_fd to be 1
    expect SimKpipe.kpipe_read_open(pipe) to be yes
    expect SimKpipe.kpipe_write_open(pipe) to be yes
    expect SimKpipe.kpipe_is_closed(pipe) to be no
    expect SimKpipe.kpipe_buffered(pipe) to be 0
    expect SimKpipe.kpipe_free(pipe) to be 8
    expect SimKpipe.kpipe_is_empty(pipe) to be yes
    expect SimKpipe.kpipe_is_full(pipe) to be no
    expect SimKpipe.kpipe_read_waiters(pipe) to be 0
    expect SimKpipe.kpipe_write_waiters(pipe) to be 0
    expect SimKpipe.kpipe_make(3).capacity to be 3
    expect SimKpipe.kpipe_new(0).capacity to be KPIPE_DEFAULT_CAPACITY
end

test "kpipe-ringbuf: pipe write and read round trip bytes"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(8)
    set written to SimKpipe.kpipe_write(pipe, [10, 20, 30])
    expect written.ok to be yes
    expect written.written to be 3
    expect written.remaining to be 0
    expect written.reason to be "ok"
    expect written.signal to be 0
    expect written.blocked to be no
    set pipe to written.pipe
    expect SimKpipe.kpipe_buffered(pipe) to be 3
    expect pipe.bytes_written to be 3
    expect pipe.writes to be 1
    expect pipe.atomic_writes to be 1
    set stats to SimKpipe.kpipe_stats(pipe)
    expect stats.buffered to be 3
    expect stats.atomic_writes to be 1
    expect stats.high_water to be 3

    set read1 to SimKpipe.kpipe_read(pipe, 2)
    expect read1.ok to be yes
    expect read1.data to be [10, 20]
    expect read1.count to be 2
    expect read1.remaining to be 1
    expect read1.eof to be no
    set pipe to read1.pipe
    expect pipe.reads to be 1
    expect pipe.bytes_read to be 2

    set read2 to SimKpipe.kpipe_read(pipe, 8)
    expect read2.data to be [30]
    expect read2.count to be 1
    expect read2.remaining to be 0
    set pipe to read2.pipe
    expect SimKpipe.kpipe_buffered(pipe) to be 0
    expect pipe.bytes_read to be 3
end

test "kpipe-ringbuf: small writes are atomic and large writes can be partial"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    expect filled.ok to be yes
    set pipe to filled.pipe

    set blocked to SimKpipe.kpipe_write(pipe, [5])
    expect blocked.ok to be no
    expect blocked.written to be 0
    expect blocked.remaining to be 1
    expect blocked.reason to be "would_block"
    expect blocked.blocked to be yes
    expect blocked.pipe.blocked_writes to be 1
    expect blocked.pipe.buffer.count to be 4

    set again to SimKpipe.kpipe_write_nonblock(pipe, [5])
    expect again.ok to be no
    expect again.reason to be "would_block"

    set drained to SimKpipe.kpipe_read(pipe, 3)
    set pipe to drained.pipe
    set big to []
    set i to 0
    while i < KPIPE_BUF + 1
        set big to push(big, 9)
        set i to i + 1
    end
    set partial to SimKpipe.kpipe_write(pipe, big)
    expect partial.ok to be yes
    expect partial.written to be 3
    expect partial.remaining to be KPIPE_BUF + 1 - 3
    expect partial.pipe.partial_writes to be 1
end

test "kpipe-ringbuf: blocking read parks a waiter until a write delivers bytes"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set waiting to SimKpipe.kpipe_read_block(pipe, 2, 7)
    expect waiting.ok to be no
    expect waiting.blocked to be yes
    expect waiting.reason to be "would_block"
    expect waiting.tid to be 7
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 1
    expect pipe.blocked_reads to be 1
    expect SimKpipe.kpipe_completion_count(pipe) to be 0

    set written to SimKpipe.kpipe_write(pipe, [1, 2])
    expect written.ok to be yes
    set pipe to written.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 0
    expect SimKpipe.kpipe_buffered(pipe) to be 0
    expect pipe.woken_readers to be 1
    expect SimKpipe.kpipe_completion_count(pipe) to be 1

    set taken to SimKpipe.kpipe_take_completion(pipe, 7)
    expect taken.ok to be yes
    expect taken.completion.tid to be 7
    expect taken.completion.kind to be READ_END
    expect taken.completion.data to be [1, 2]
    expect taken.completion.count to be 2
    expect taken.completion.eof to be no
    expect taken.pipe.bytes_read to be 2
    set missing to SimKpipe.kpipe_take_completion(taken.pipe, 7)
    expect missing.ok to be no
    expect missing.reason to be "no_result"
end

test "kpipe-ringbuf: blocked readers wake in FIFO order across writes"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(8)
    set first to SimKpipe.kpipe_read_block(pipe, 2, 1)
    set second to SimKpipe.kpipe_read_block(first.pipe, 2, 2)
    expect SimKpipe.kpipe_read_waiters(second.pipe) to be 2
    set pipe to second.pipe

    set written to SimKpipe.kpipe_write(pipe, [1, 2, 3])
    set pipe to written.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 0
    expect SimKpipe.kpipe_completion_count(pipe) to be 2
    expect SimKpipe.kpipe_buffered(pipe) to be 0

    set more to SimKpipe.kpipe_write(pipe, [4])
    set pipe to more.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 0
    expect SimKpipe.kpipe_completion_count(pipe) to be 2
    expect SimKpipe.kpipe_buffered(pipe) to be 1

    set got1 to SimKpipe.kpipe_take_completion(pipe, 1)
    expect got1.completion.data to be [1, 2]
    set got2 to SimKpipe.kpipe_take_completion(got1.pipe, 2)
    expect got2.completion.data to be [3]
    expect got2.completion.count to be 1
end

test "kpipe-ringbuf: blocking write resumes when a read frees ring space"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set pipe to filled.pipe
    set waiting to SimKpipe.kpipe_write_block(pipe, [9, 8], 5)
    expect waiting.ok to be no
    expect waiting.blocked to be yes
    expect waiting.tid to be 5
    expect waiting.remaining to be 2
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1
    expect pipe.blocked_writes to be 1

    set read1 to SimKpipe.kpipe_read(pipe, 2)
    expect read1.data to be [1, 2]
    set pipe to read1.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 0
    expect pipe.woken_writers to be 1
    expect SimKpipe.kpipe_completion_count(pipe) to be 1
    expect SimKpipe.kpipe_buffered(pipe) to be 4

    set taken to SimKpipe.kpipe_take_completion(pipe, 5)
    expect taken.ok to be yes
    expect taken.completion.kind to be WRITE_END
    expect taken.completion.written to be 2
    expect taken.completion.remaining to be 0
    set drain to SimKpipe.kpipe_read(taken.pipe, 4)
    expect drain.data to be [3, 4, 9, 8]
end

test "kpipe-ringbuf: closing the write end drains buffered data then reports eof"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set written to SimKpipe.kpipe_write(pipe, [5, 6])
    set closed to SimKpipe.kpipe_close_write(written.pipe)
    expect closed.ok to be yes
    expect closed.endpoint to be WRITE_END
    expect SimKpipe.kpipe_write_open(closed.pipe) to be no
    expect SimKpipe.kpipe_is_closed(closed.pipe) to be no

    set read1 to SimKpipe.kpipe_read(closed.pipe, 1)
    expect read1.ok to be yes
    expect read1.data to be [5]
    expect read1.eof to be no
    set read2 to SimKpipe.kpipe_read(read1.pipe, 4)
    expect read2.data to be [6]
    expect read2.eof to be no
    set eof to SimKpipe.kpipe_read(read2.pipe, 4)
    expect eof.ok to be yes
    expect eof.data to be []
    expect eof.eof to be yes
    expect eof.reason to be "eof"
    expect eof.pipe.eofs to be 1
    set again to SimKpipe.kpipe_read(eof.pipe, 4)
    expect again.eof to be yes
    expect again.pipe.eofs to be 2
end

test "kpipe-ringbuf: closing write end wakes parked readers with eof"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set waiting to SimKpipe.kpipe_read_block(pipe, 3, 11)
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 1
    set closed to SimKpipe.kpipe_close_write(pipe)
    expect closed.ok to be yes
    set pipe to closed.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 0
    expect SimKpipe.kpipe_completion_count(pipe) to be 1
    set taken to SimKpipe.kpipe_take_completion(pipe, 11)
    expect taken.ok to be yes
    expect taken.completion.kind to be READ_END
    expect taken.completion.eof to be yes
    expect taken.completion.reason to be "eof"
    expect taken.completion.data to be []
end

test "kpipe-ringbuf: closing the read end raises SIGPIPE on writes"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set written to SimKpipe.kpipe_write(pipe, [1, 2])
    set closed to SimKpipe.kpipe_close_read(written.pipe)
    expect closed.ok to be yes
    expect closed.endpoint to be READ_END
    expect SimKpipe.kpipe_read_open(closed.pipe) to be no

    set broken to SimKpipe.kpipe_write(closed.pipe, [3])
    expect broken.ok to be no
    expect broken.written to be 0
    expect broken.reason to be "broken_pipe"
    expect broken.signal to be SIGPIPE
    expect broken.pipe.epipes to be 1
    expect broken.pipe.sigpipe_pending to be 1

    set read_bad to SimKpipe.kpipe_read(closed.pipe, 1)
    expect read_bad.ok to be no
    expect read_bad.reason to be "bad_fd"

    set write_closed to SimKpipe.kpipe_close_write(closed.pipe)
    expect write_closed.ok to be yes
    expect write_closed.pipe.closed to be yes
    set after to SimKpipe.kpipe_write(write_closed.pipe, [4])
    expect after.ok to be no
    expect after.reason to be "bad_fd"
    set read_after to SimKpipe.kpipe_read(write_closed.pipe, 1)
    expect read_after.ok to be no
    expect read_after.reason to be "bad_fd"

    set again to SimKpipe.kpipe_close_read(write_closed.pipe)
    expect again.ok to be no
    expect again.reason to be "already_closed"
end

test "kpipe-ringbuf: closing the read end wakes parked writers with broken pipe"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set waiting to SimKpipe.kpipe_write_block(filled.pipe, [5], 9)
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1
    set closed to SimKpipe.kpipe_close_read(pipe)
    set pipe to closed.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 0
    expect pipe.epipes to be 1
    expect pipe.sigpipe_pending to be 1
    set taken to SimKpipe.kpipe_take_completion(pipe, 9)
    expect taken.ok to be yes
    expect taken.completion.kind to be WRITE_END
    expect taken.completion.ok to be no
    expect taken.completion.reason to be "broken_pipe"
    expect taken.completion.signal to be SIGPIPE
end

test "kpipe-ringbuf: pipe table allocates descriptor pairs and rejects overflow"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    expect SimKpipe.kpipe_table_count(table) to be 0
    expect table.next_fd to be 0
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect opened.ok to be yes
    expect opened.read_fd to be 0
    expect opened.write_fd to be 1
    expect opened.reason to be "ok"
    set table to opened.table
    expect SimKpipe.kpipe_table_count(table) to be 1
    expect table.created to be 1
    expect table.next_fd to be 2

    set read_end to SimKpipe.kpipe_table_lookup(table, 0)
    expect read_end.ok to be yes
    expect read_end.endpoint to be READ_END
    expect read_end.index to be 0
    set write_end to SimKpipe.kpipe_table_lookup(table, 1)
    expect write_end.ok to be yes
    expect write_end.endpoint to be WRITE_END
    expect SimKpipe.kpipe_table_lookup(table, 99).reason to be "bad_fd"

    set second to SimKpipe.kpipe_table_open(table, 4)
    expect second.ok to be yes
    expect second.read_fd to be 2
    expect second.write_fd to be 3
    set full to SimKpipe.kpipe_table_open(second.table, 4)
    expect full.ok to be no
    expect full.reason to be "table_full"
    expect full.read_fd to be KPIPE_FD_INVALID
    set stats to SimKpipe.kpipe_table_stats(second.table)
    expect stats.pipes to be 2
    expect stats.created to be 2
    expect stats.next_fd to be 4
end

test "kpipe-ringbuf: pipe table routes reads writes and end closures"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(4)
    set opened to SimKpipe.kpipe_table_open(table, 8)
    set table to opened.table

    set written to SimKpipe.kpipe_table_write(table, opened.write_fd, [1, 2, 3])
    expect written.ok to be yes
    expect written.written to be 3
    expect written.signal to be 0
    set table to written.table
    set read1 to SimKpipe.kpipe_table_read(table, opened.read_fd, 2)
    expect read1.ok to be yes
    expect read1.data to be [1, 2]
    expect read1.eof to be no
    set table to read1.table

    set wrong_write to SimKpipe.kpipe_table_write(table, opened.read_fd, [4])
    expect wrong_write.ok to be no
    expect wrong_write.reason to be "wrong_end"
    set wrong_read to SimKpipe.kpipe_table_read(table, opened.write_fd, 1)
    expect wrong_read.ok to be no
    expect wrong_read.reason to be "wrong_end"
    set bad to SimKpipe.kpipe_table_write(table, 99, [4])
    expect bad.ok to be no
    expect bad.reason to be "bad_fd"

    set closed_read to SimKpipe.kpipe_table_close(table, opened.read_fd)
    expect closed_read.ok to be yes
    expect closed_read.endpoint to be READ_END
    expect closed_read.closed_now to be no
    set table to closed_read.table
    expect SimKpipe.kpipe_table_lookup(table, opened.read_fd).reason to be "bad_fd"

    set broken to SimKpipe.kpipe_table_write(table, opened.write_fd, [5])
    expect broken.ok to be no
    expect broken.reason to be "broken_pipe"
    expect broken.signal to be SIGPIPE
    set table to broken.table
    expect SimKpipe.kpipe_table_stats(table).sigpipes to be 1

    set closed_write to SimKpipe.kpipe_table_close(table, opened.write_fd)
    expect closed_write.ok to be yes
    expect closed_write.endpoint to be WRITE_END
    expect closed_write.closed_now to be yes
    set table to closed_write.table
    expect SimKpipe.kpipe_table_stats(table).closed to be 1
    expect SimKpipe.kpipe_table_close(table, opened.write_fd).reason to be "bad_fd"
end

test "kpipe-ringbuf: pipe table blocking read and write completions flow through fds"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set table to opened.table
    set waiting to SimKpipe.kpipe_table_read_block(table, opened.read_fd, 2, 3)
    expect waiting.blocked to be yes
    expect SimKpipe.kpipe_read_waiters(waiting.pipe) to be 1
    set table to waiting.table
    set written to SimKpipe.kpipe_table_write(table, opened.write_fd, [7, 8])
    set table to written.table
    set taken to SimKpipe.kpipe_table_take_completion(table, opened.read_fd, 3)
    expect taken.ok to be yes
    expect taken.completion.data to be [7, 8]
    set table to taken.table

    set filled to SimKpipe.kpipe_table_write(table, opened.write_fd, [1, 2, 3, 4])
    set table to filled.table
    set blocked_write to SimKpipe.kpipe_table_write_block(table, opened.write_fd, [5], 4)
    expect blocked_write.blocked to be yes
    expect SimKpipe.kpipe_write_waiters(blocked_write.pipe) to be 1
    set table to blocked_write.table
    set drained to SimKpipe.kpipe_table_read(table, opened.read_fd, 2)
    set table to drained.table
    set writer_done to SimKpipe.kpipe_table_take_completion(table, opened.write_fd, 4)
    expect writer_done.ok to be yes
    expect writer_done.completion.kind to be WRITE_END
    expect writer_done.completion.written to be 1
end

test "kpipe-ringbuf: long stream through a small ring preserves bytes across wraps"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(7)
    set i to 0
    while i < 50
        set expected to i mod 256
        set written to SimKpipe.kpipe_write(pipe, [expected])
        expect written.ok to be yes
        expect written.written to be 1
        set pipe to written.pipe
        set read to SimKpipe.kpipe_read(pipe, 1)
        expect read.ok to be yes
        expect read.count to be 1
        expect read.data[0] to be expected
        set pipe to read.pipe
        set i to i + 1
    end
    expect SimKpipe.kpipe_buffered(pipe) to be 0
    expect pipe.bytes_written to be 50
    expect pipe.bytes_read to be 50
    expect pipe.writes to be 50
    expect pipe.reads to be 50
    expect pipe.buffer.write_wraps > 0 to be yes
    expect pipe.buffer.read_wraps > 0 to be yes
end

test "kpipe-ringbuf: pipe rejects non-byte payloads without mutating state"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set high to SimKpipe.kpipe_write(pipe, [1, 256])
    expect high.ok to be no
    expect high.reason to be "bad_byte"
    expect high.pipe.buffer.count to be 0
    expect high.pipe.bytes_written to be 0
    set negative to SimKpipe.kpipe_write(pipe, [-1])
    expect negative.ok to be no
    expect negative.reason to be "bad_byte"
    expect negative.pipe.buffer.count to be 0
end

test "kpipe-ringbuf: capacity rejects non-integers and caps huge requests"
    import SimKpipe
    expect SimKpipe.kpipe_ring_new(2.5).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new(nothing).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new("8").capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new(1000000000).capacity to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kpipe_new(2.5).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_new(nothing).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_new(1000000000).capacity to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kpipe_table_new(1000000000).capacity to be KPIPE_MAX_PIPES
    expect SimKpipe.kpipe_table_new(2.5).capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect SimKpipe.kpipe_table_new(nothing).capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
end

test "kpipe-ringbuf: payload validation rejects non-lists and non-integer bytes"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set nilwrite to SimKpipe.kpipe_ring_write(ring, nothing)
    expect nilwrite.ok to be no
    expect nilwrite.reason to be "bad_data"
    expect nilwrite.remaining to be 0
    expect nilwrite.ring.count to be 0
    set textwrite to SimKpipe.kpipe_ring_write(ring, "abc")
    expect textwrite.ok to be no
    expect textwrite.reason to be "bad_data"
    set fracwrite to SimKpipe.kpipe_ring_write(ring, [1.5])
    expect fracwrite.ok to be no
    expect fracwrite.reason to be "bad_byte"
    expect fracwrite.ring.count to be 0
    expect fracwrite.ring.bytes_written to be 0

    set pipe to SimKpipe.kpipe_new(4)
    set badwrite to SimKpipe.kpipe_write(pipe, nothing)
    expect badwrite.ok to be no
    expect badwrite.reason to be "bad_data"
    expect badwrite.written to be 0
    expect badwrite.pipe.buffer.count to be 0
    set badbytes to SimKpipe.kpipe_write(pipe, [1, 2.5])
    expect badbytes.ok to be no
    expect badbytes.reason to be "bad_byte"
    expect badbytes.pipe.buffer.count to be 0
end

test "kpipe-ringbuf: read and peek counts are sanitized to integers"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set written to SimKpipe.kpipe_ring_write(ring, [1, 2, 3])
    set ring to written.ring
    set frac to SimKpipe.kpipe_ring_read(ring, 1.5)
    expect frac.ok to be yes
    expect frac.count to be 0
    expect frac.remaining to be 3
    expect SimKpipe.kpipe_ring_count(frac.ring) to be 3
    set nilread to SimKpipe.kpipe_ring_read(frac.ring, nothing)
    expect nilread.count to be 0
    expect SimKpipe.kpipe_ring_count(nilread.ring) to be 3
    set peeked to SimKpipe.kpipe_ring_peek(nilread.ring, 2.5)
    expect peeked.count to be 0
    expect peeked.data to be []

    set pipe to SimKpipe.kpipe_new(4)
    set wrote to SimKpipe.kpipe_write(pipe, [4, 5])
    set piperead to SimKpipe.kpipe_read(wrote.pipe, 1.5)
    expect piperead.ok to be yes
    expect piperead.count to be 0
    expect piperead.remaining to be 2
    expect SimKpipe.kpipe_buffered(piperead.pipe) to be 2
end

test "kpipe-ringbuf: waiter and completion queues are bounded"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set i to 0
    while i < KPIPE_MAX_WAITERS
        set waiting to SimKpipe.kpipe_read_block(pipe, 1, i)
        expect waiting.blocked to be yes
        set pipe to waiting.pipe
        set i to i + 1
    end
    expect SimKpipe.kpipe_read_waiters(pipe) to be KPIPE_MAX_WAITERS
    set over to SimKpipe.kpipe_read_block(pipe, 1, 9999)
    expect over.ok to be no
    expect over.blocked to be no
    expect over.reason to be "resource_limit"
    expect SimKpipe.kpipe_read_waiters(over.pipe) to be KPIPE_MAX_WAITERS
    expect over.pipe.blocked_reads to be KPIPE_MAX_WAITERS

    set wpipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(wpipe, [1, 2, 3, 4])
    set wpipe to filled.pipe
    set j to 0
    while j < KPIPE_MAX_WAITERS
        set blocked to SimKpipe.kpipe_write_block(wpipe, [7], 20000 + j)
        expect blocked.blocked to be yes
        set wpipe to blocked.pipe
        set j to j + 1
    end
    expect SimKpipe.kpipe_write_waiters(wpipe) to be KPIPE_MAX_WAITERS
    set wover to SimKpipe.kpipe_write_block(wpipe, [7], 99999)
    expect wover.ok to be no
    expect wover.blocked to be no
    expect wover.reason to be "resource_limit"
    expect SimKpipe.kpipe_write_waiters(wover.pipe) to be KPIPE_MAX_WAITERS

    set pipe to over.pipe
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS + 3
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: 30000 + c,
            kind: READ_END,
            ok: yes,
            data: [],
            count: 0,
            remaining: 0,
            eof: no,
            reason: "ok"
        })
        set c to c + 1
    end
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS
    expect pipe.completions_dropped to be 3
end

test "kpipe-ringbuf: table reclaims closed pipes and recycles descriptors"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(1)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect opened.ok to be yes
    set table to opened.table
    set read_closed to SimKpipe.kpipe_table_close(table, opened.read_fd)
    expect read_closed.pipe.closed to be no
    set table to read_closed.table
    expect SimKpipe.kpipe_table_count(table) to be 1
    set write_closed to SimKpipe.kpipe_table_close(table, opened.write_fd)
    expect write_closed.closed_now to be yes
    set table to write_closed.table
    expect SimKpipe.kpipe_table_count(table) to be 0
    expect SimKpipe.kpipe_table_stats(table).closed to be 1
    set reopened to SimKpipe.kpipe_table_open(table, 4)
    expect reopened.ok to be yes
    expect reopened.read_fd to be opened.read_fd
    expect reopened.write_fd to be opened.write_fd
    set table to reopened.table
    expect SimKpipe.kpipe_table_count(table) to be 1
    expect table.next_fd to be 2

    set exhausted to SimKpipe.kpipe_table_new(1)
    set exhausted.next_fd to KPIPE_FD_MAX
    set denied to SimKpipe.kpipe_table_open(exhausted, 4)
    expect denied.ok to be no
    expect denied.reason to be "fd_exhausted"
    expect SimKpipe.kpipe_table_count(denied.table) to be 0
end

test "kpipe-ringbuf: zero-progress large writes do not count as partial"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set pipe to filled.pipe
    set big to []
    set i to 0
    while i < KPIPE_BUF + 1
        set big to push(big, 9)
        set i to i + 1
    end
    set blocked to SimKpipe.kpipe_write(pipe, big)
    expect blocked.ok to be no
    expect blocked.written to be 0
    expect blocked.remaining to be KPIPE_BUF + 1
    expect blocked.reason to be "would_block"
    expect blocked.pipe.partial_writes to be 0
    expect blocked.pipe.blocked_writes to be 1
end

test "kpipe-ringbuf: read remaining reflects writers serviced during the call"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set pipe to filled.pipe
    set waiting to SimKpipe.kpipe_write_block(pipe, [9], 5)
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1
    set read to SimKpipe.kpipe_read(pipe, 2)
    expect read.data to be [1, 2]
    expect read.remaining to be 3
    expect SimKpipe.kpipe_buffered(read.pipe) to be 3
    expect SimKpipe.kpipe_write_waiters(read.pipe) to be 0
end

test "kpipe-ringbuf: zero-length reader completions do not count as reads"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set written to SimKpipe.kpipe_write(pipe, [1, 2])
    set pipe to written.pipe
    set pipe.read_waiters to [{tid: 77, count: 0}]
    set before to pipe.reads
    set pipe to SimKpipe.kpipe_service_readers(pipe)
    expect pipe.reads to be before
    expect SimKpipe.kpipe_read_waiters(pipe) to be 0
    expect SimKpipe.kpipe_completion_count(pipe) to be 1
    expect SimKpipe.kpipe_buffered(pipe) to be 2
end

test "kpipe-ringbuf: bad payloads are rejected before endpoint state on writes"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set closed to SimKpipe.kpipe_close_write(pipe)
    set pipe to closed.pipe
    set bad to SimKpipe.kpipe_write(pipe, nothing)
    expect bad.ok to be no
    expect bad.reason to be "bad_data"
    expect bad.written to be 0
    set bad2 to SimKpipe.kpipe_write(pipe, [1.5])
    expect bad2.ok to be no
    expect bad2.reason to be "bad_byte"
end

test "kpipe-ringbuf: table write paths validate bad payloads and wrong-end blocks"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set table to opened.table

    set bad to SimKpipe.kpipe_table_write(table, opened.write_fd, nothing)
    expect bad.ok to be no
    expect bad.reason to be "bad_data"
    expect bad.written to be 0
    set table to bad.table

    set badb to SimKpipe.kpipe_table_write_block(table, opened.write_fd, [300], 9)
    expect badb.ok to be no
    expect badb.reason to be "bad_byte"
    expect badb.blocked to be no
    set table to badb.table

    set wrong to SimKpipe.kpipe_table_write_block(table, opened.read_fd, [1], 9)
    expect wrong.ok to be no
    expect wrong.reason to be "wrong_end"
    set wrongr to SimKpipe.kpipe_table_read_block(table, opened.write_fd, 1, 9)
    expect wrongr.ok to be no
    expect wrongr.reason to be "wrong_end"
end

test "kpipe-ringbuf: empty payload and negative or nil counts are safe"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set empty to SimKpipe.kpipe_ring_write(ring, [])
    expect empty.ok to be yes
    expect empty.written to be 0
    expect empty.reason to be "ok"
    expect SimKpipe.kpipe_ring_count(empty.ring) to be 0

    set pipe to SimKpipe.kpipe_new(4)
    set wrote to SimKpipe.kpipe_write(pipe, [])
    expect wrote.ok to be yes
    expect wrote.written to be 0
    expect wrote.reason to be "ok"
    set pipe to wrote.pipe
    set neg to SimKpipe.kpipe_read(pipe, -5)
    expect neg.ok to be yes
    expect neg.count to be 0
    expect neg.reason to be "ok"
    set nblock to SimKpipe.kpipe_read_block(neg.pipe, nothing, 77)
    expect nblock.ok to be yes
    expect nblock.count to be 0
    expect nblock.blocked to be no
end

test "kpipe-ringbuf: take completion and double-close on missing fds are clean errors"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set table to opened.table
    set missing to SimKpipe.kpipe_table_take_completion(table, opened.read_fd, 999)
    expect missing.ok to be no
    expect missing.reason to be "no_result"
    set table to missing.table
    set badfd to SimKpipe.kpipe_table_take_completion(table, 99, 1)
    expect badfd.ok to be no
    expect badfd.reason to be "bad_fd"

    set c1 to SimKpipe.kpipe_table_close(table, opened.read_fd)
    set table to c1.table
    set c2 to SimKpipe.kpipe_table_close(table, opened.read_fd)
    expect c2.ok to be no
    expect c2.reason to be "bad_fd"
end

test "kpipe-ringbuf: blocking writes in the capacity-plus-one to KPIPE_BUF band make progress"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [10, 11, 12, 13])
    set pipe to filled.pipe
    set waiting to SimKpipe.kpipe_write_block(pipe, [1, 2, 3, 4, 5], 21)
    expect waiting.blocked to be yes
    expect waiting.remaining to be 5
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1

    set read1 to SimKpipe.kpipe_read(pipe, 4)
    expect read1.data to be [10, 11, 12, 13]
    set pipe to read1.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1
    expect SimKpipe.kpipe_buffered(pipe) to be 4

    set read2 to SimKpipe.kpipe_read(pipe, 4)
    expect read2.data to be [1, 2, 3, 4]
    set pipe to read2.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 0
    expect SimKpipe.kpipe_buffered(pipe) to be 1
    set taken to SimKpipe.kpipe_take_completion(pipe, 21)
    expect taken.ok to be yes
    expect taken.completion.written to be 5
    expect taken.completion.remaining to be 0
    set tail to SimKpipe.kpipe_read(taken.pipe, 4)
    expect tail.data to be [5]

    set band to SimKpipe.kpipe_new(4)
    set fill to SimKpipe.kpipe_write(band, [1, 2, 3, 4])
    set band to fill.pipe
    set big to []
    set i to 0
    while i < KPIPE_BUF
        set big to push(big, 7)
        set i to i + 1
    end
    set queued to SimKpipe.kpipe_write_block(band, big, 22)
    expect queued.blocked to be yes
    expect queued.remaining to be KPIPE_BUF
    set band to queued.pipe
    set guard to 0
    while SimKpipe.kpipe_write_waiters(band) > 0 and guard < KPIPE_BUF * 2
        set drain to SimKpipe.kpipe_read(band, 4)
        expect drain.ok to be yes
        set band to drain.pipe
        set guard to guard + 1
    end
    expect SimKpipe.kpipe_write_waiters(band) to be 0
    set done to SimKpipe.kpipe_take_completion(band, 22)
    expect done.ok to be yes
    expect done.completion.written to be KPIPE_BUF
    expect done.completion.remaining to be 0
end

test "kpipe-ringbuf: full-capacity ring writes batch slots without losing order"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(KPIPE_MAX_CAPACITY)
    set data to []
    set i to 0
    while i < KPIPE_MAX_CAPACITY
        set data to push(data, i mod 256)
        set i to i + 1
    end
    set written to SimKpipe.kpipe_ring_write(ring, data)
    expect written.ok to be yes
    expect written.written to be KPIPE_MAX_CAPACITY
    expect written.remaining to be 0
    expect SimKpipe.kpipe_ring_count(written.ring) to be KPIPE_MAX_CAPACITY
    set peeked to SimKpipe.kpipe_ring_peek(written.ring, 4)
    expect peeked.data to be [0, 1, 2, 3]
    set read to SimKpipe.kpipe_ring_read(written.ring, KPIPE_MAX_CAPACITY)
    expect read.ok to be yes
    expect read.count to be KPIPE_MAX_CAPACITY
    expect read.data[0] to be 0
    expect read.data[KPIPE_MAX_CAPACITY - 1] to be 255
    expect SimKpipe.kpipe_ring_count(read.ring) to be 0
end

test "kpipe-ringbuf: payload validation covers only the writable prefix"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set first to SimKpipe.kpipe_ring_write(ring, [1, 2])
    set ring to first.ring
    set second to SimKpipe.kpipe_ring_write(ring, [3, 4, 300, 9])
    expect second.ok to be yes
    expect second.written to be 2
    expect second.remaining to be 2
    expect second.reason to be "partial"
    expect SimKpipe.kpipe_ring_to_list(second.ring) to be [1, 2, 3, 4]

    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2])
    set pipe to filled.pipe
    set partial to SimKpipe.kpipe_write(pipe, [3, 4, 300, 9, 10])
    expect partial.ok to be yes
    expect partial.written to be 2
    expect partial.remaining to be 3
    expect partial.reason to be "partial"
    expect partial.pipe.buffer.count to be 4

    set bad to SimKpipe.kpipe_ring_write(SimKpipe.kpipe_ring_new(4), [1, 256, 3])
    expect bad.ok to be no
    expect bad.reason to be "bad_byte"
    expect bad.written to be 0
end

test "kpipe-ringbuf: completion overflow backpressures readers instead of dropping results"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: 1000 + c,
            kind: READ_END,
            ok: yes,
            data: [],
            count: 0,
            remaining: 0,
            eof: no,
            reason: "ok"
        })
        set c to c + 1
    end
    set waiting to SimKpipe.kpipe_read_block(pipe, 2, 55)
    expect waiting.blocked to be yes
    set pipe to waiting.pipe
    set written to SimKpipe.kpipe_write(pipe, [1, 2])
    set pipe to written.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 1
    expect SimKpipe.kpipe_buffered(pipe) to be 2
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS
    expect pipe.completions_dropped to be 0

    set taken to SimKpipe.kpipe_take_completion(pipe, 1000)
    expect taken.ok to be yes
    set pipe to taken.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 0
    expect SimKpipe.kpipe_buffered(pipe) to be 0
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS
    set got to SimKpipe.kpipe_take_completion(pipe, 55)
    expect got.ok to be yes
    expect got.completion.data to be [1, 2]
end

test "kpipe-ringbuf: completion overflow backpressures writers instead of losing wakeups"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: 2000 + c,
            kind: WRITE_END,
            ok: yes,
            written: 0,
            remaining: 0,
            reason: "ok",
            signal: 0
        })
        set c to c + 1
    end
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set pipe to filled.pipe
    set waiting to SimKpipe.kpipe_write_block(pipe, [9], 77)
    expect waiting.blocked to be yes
    set pipe to waiting.pipe
    set read1 to SimKpipe.kpipe_read(pipe, 2)
    expect read1.data to be [1, 2]
    set pipe to read1.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1
    expect SimKpipe.kpipe_buffered(pipe) to be 2
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS

    set taken to SimKpipe.kpipe_take_completion(pipe, 2000)
    expect taken.ok to be yes
    set pipe to taken.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 0
    expect SimKpipe.kpipe_buffered(pipe) to be 3
    set got to SimKpipe.kpipe_take_completion(pipe, 77)
    expect got.ok to be yes
    expect got.completion.written to be 1
    expect got.completion.remaining to be 0
end

test "kpipe-ringbuf: completion queue rejects new entries without evicting old results"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: 3000 + c,
            kind: READ_END,
            ok: yes,
            data: [],
            count: 0,
            remaining: 0,
            eof: no,
            reason: "ok"
        })
        set c to c + 1
    end
    set pipe to SimKpipe.kpipe_add_completion(pipe, {
        tid: 9999,
        kind: READ_END,
        ok: yes,
        data: [],
        count: 0,
        remaining: 0,
        eof: no,
        reason: "ok"
    })
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS
    expect pipe.completions_dropped to be 1
    set oldest to SimKpipe.kpipe_take_completion(pipe, 3000)
    expect oldest.ok to be yes
    expect SimKpipe.kpipe_take_completion(oldest.pipe, 9999).ok to be no
end

test "kpipe-ringbuf: descriptor allocation never advances next_fd out of range"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set table.next_fd to KPIPE_FD_MAX - 1
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect opened.ok to be yes
    expect opened.read_fd to be KPIPE_FD_MAX - 1
    expect opened.write_fd to be KPIPE_FD_MAX
    expect opened.table.next_fd to be KPIPE_FD_MAX

    set one to SimKpipe.kpipe_table_new(2)
    set one.next_fd to KPIPE_FD_MAX
    set one.free_fds to [7]
    set denied to SimKpipe.kpipe_table_open(one, 4)
    expect denied.ok to be no
    expect denied.reason to be "fd_exhausted"
end


test "kpipe-ringbuf: chunked rings preserve order across wrap and short final chunks"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(KPIPE_BUF + 1)
    set first to []
    set i to 0
    while i < 3000
        set first to push(first, i mod 256)
        set i to i + 1
    end
    set written to SimKpipe.kpipe_ring_write(ring, first)
    expect written.ok to be yes
    expect written.written to be 3000
    set drained to SimKpipe.kpipe_ring_read(written.ring, 2500)
    expect drained.data[0] to be 0
    expect drained.data[2499] to be 2499 mod 256
    set ring to drained.ring
    set second to []
    set j to 0
    while j < 3000
        set second to push(second, j mod 256)
        set j to j + 1
    end
    set wrapped to SimKpipe.kpipe_ring_write(ring, second)
    expect wrapped.ok to be yes
    expect wrapped.written to be 3000
    expect SimKpipe.kpipe_ring_count(wrapped.ring) to be 3500
    set all to SimKpipe.kpipe_ring_read(wrapped.ring, 3500)
    expect all.count to be 3500
    expect all.data[0] to be 2500 mod 256
    expect all.data[499] to be 2999 mod 256
    expect all.data[500] to be 0
    expect all.data[3499] to be 2999 mod 256
    expect SimKpipe.kpipe_ring_count(all.ring) to be 0

    set cleared to SimKpipe.kpipe_ring_clear(wrapped.ring)
    expect SimKpipe.kpipe_ring_count(cleared) to be 0
    set after to SimKpipe.kpipe_ring_write(cleared, [9, 8, 7])
    expect after.ok to be yes
    expect SimKpipe.kpipe_ring_to_list(after.ring) to be [9, 8, 7]
end
