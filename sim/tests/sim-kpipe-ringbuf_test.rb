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
    expect SimKpipe.kpipe_ring_new(1e308).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new(0 - 1e308).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new(9007199254740992).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_new(1e308).capacity to be KPIPE_DEFAULT_CAPACITY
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

test "kpipe-ringbuf: invalid read and peek counts fail closed without consuming data"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set written to SimKpipe.kpipe_ring_write(ring, [1, 2, 3])
    set ring to written.ring
    set frac to SimKpipe.kpipe_ring_read(ring, 1.5)
    expect frac.ok to be no
    expect frac.count to be 0
    expect frac.reason to be "bad_count"
    expect frac.remaining to be 3
    expect SimKpipe.kpipe_ring_count(frac.ring) to be 3
    set nilread to SimKpipe.kpipe_ring_read(frac.ring, nothing)
    expect nilread.ok to be no
    expect nilread.count to be 0
    expect nilread.reason to be "bad_count"
    expect SimKpipe.kpipe_ring_count(nilread.ring) to be 3
    set negread to SimKpipe.kpipe_ring_read(nilread.ring, -3)
    expect negread.ok to be no
    expect negread.reason to be "bad_count"
    expect SimKpipe.kpipe_ring_count(negread.ring) to be 3
    set huge to SimKpipe.kpipe_ring_read(negread.ring, 1e308)
    expect huge.ok to be no
    expect huge.reason to be "bad_count"
    expect SimKpipe.kpipe_ring_count(huge.ring) to be 3
    set strread to SimKpipe.kpipe_ring_read(huge.ring, "2")
    expect strread.ok to be no
    expect strread.reason to be "bad_count"
    set peeked to SimKpipe.kpipe_ring_peek(huge.ring, 2.5)
    expect peeked.ok to be no
    expect peeked.count to be 0
    expect peeked.reason to be "bad_count"
    expect peeked.data to be []
    set negpeek to SimKpipe.kpipe_ring_peek(huge.ring, -1)
    expect negpeek.ok to be no
    expect negpeek.reason to be "bad_count"
    expect SimKpipe.kpipe_ring_count(negpeek.ring) to be 3

    set pipe to SimKpipe.kpipe_new(4)
    set wrote to SimKpipe.kpipe_write(pipe, [4, 5])
    set piperead to SimKpipe.kpipe_read(wrote.pipe, 1.5)
    expect piperead.ok to be no
    expect piperead.count to be 0
    expect piperead.reason to be "bad_count"
    expect piperead.remaining to be 0
    expect SimKpipe.kpipe_buffered(piperead.pipe) to be 2
    set nilpipe to SimKpipe.kpipe_read(wrote.pipe, nothing)
    expect nilpipe.ok to be no
    expect nilpipe.reason to be "bad_count"
    expect SimKpipe.kpipe_buffered(nilpipe.pipe) to be 2
    set negpipe to SimKpipe.kpipe_read(wrote.pipe, -2)
    expect negpipe.ok to be no
    expect negpipe.reason to be "bad_count"
    expect SimKpipe.kpipe_buffered(negpipe.pipe) to be 2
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
    set comps to []
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set comps to push(comps, {
            tid: 30000 + c,
            kind: READ_END,
            endpoint: READ_END,
            seq: c,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set c to c + 1
    end
    set pipe.completions to comps
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS
    set dropped_try to 0
    while dropped_try < 3
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: 30000 + c + dropped_try,
            kind: READ_END,
            endpoint: READ_END,
            seq: c + dropped_try,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set dropped_try to dropped_try + 1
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

test "kpipe-ringbuf: endpoint state and broken pipe take precedence over payload validation"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set closed to SimKpipe.kpipe_close_write(pipe)
    set pipe to closed.pipe
    set bad to SimKpipe.kpipe_write(pipe, nothing)
    expect bad.ok to be no
    expect bad.reason to be "bad_fd"
    expect bad.written to be 0
    expect bad.remaining to be 0
    expect bad.signal to be 0
    expect bad.pipe.epipes to be 0
    set bad2 to SimKpipe.kpipe_write(pipe, [1.5])
    expect bad2.ok to be no
    expect bad2.reason to be "bad_fd"
    expect bad2.signal to be 0

    set broken to SimKpipe.kpipe_new(4)
    set read_closed to SimKpipe.kpipe_close_read(broken)
    set bad3 to SimKpipe.kpipe_write(read_closed.pipe, nothing)
    expect bad3.ok to be no
    expect bad3.reason to be "broken_pipe"
    expect bad3.signal to be SIGPIPE
    expect bad3.written to be 0
    expect bad3.pipe.epipes to be 1
    expect bad3.pipe.sigpipe_pending to be 1
    set bad4 to SimKpipe.kpipe_write(read_closed.pipe, [1.5, 300])
    expect bad4.ok to be no
    expect bad4.reason to be "broken_pipe"
    expect bad4.signal to be SIGPIPE
    expect bad4.pipe.epipes to be 1
    expect read_closed.pipe.epipes to be 0

    set open to SimKpipe.kpipe_new(4)
    set bad5 to SimKpipe.kpipe_write(open, nothing)
    expect bad5.ok to be no
    expect bad5.reason to be "bad_data"
    set bad6 to SimKpipe.kpipe_write(open, [1.5])
    expect bad6.ok to be no
    expect bad6.reason to be "bad_byte"
    expect bad6.pipe.epipes to be 0

    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set closed_read to SimKpipe.kpipe_table_close(opened.table, opened.read_fd)
    set tbad to SimKpipe.kpipe_table_write(closed_read.table, opened.write_fd, [1.5])
    expect tbad.ok to be no
    expect tbad.reason to be "broken_pipe"
    expect tbad.signal to be SIGPIPE
    expect tbad.table.sigpipes to be 1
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
    expect neg.ok to be no
    expect neg.count to be 0
    expect neg.reason to be "bad_count"
    expect SimKpipe.kpipe_buffered(neg.pipe) to be 0
    set nblock to SimKpipe.kpipe_read_block(neg.pipe, nothing, 77)
    expect nblock.ok to be no
    expect nblock.count to be 0
    expect nblock.reason to be "bad_count"
    expect nblock.blocked to be no
    expect SimKpipe.kpipe_read_waiters(nblock.pipe) to be 0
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
    set data to map(enumerate(SimKpipe.kp_zero_list(KPIPE_MAX_CAPACITY)), to (entry)
        give back entry[0] mod 256
    end)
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

test "kpipe-ringbuf: payload validation rejects bad bytes anywhere before writing"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set first to SimKpipe.kpipe_ring_write(ring, [1, 2])
    set ring to first.ring
    set second to SimKpipe.kpipe_ring_write(ring, [3, 4, 300, 9])
    expect second.ok to be no
    expect second.written to be 0
    expect second.remaining to be 4
    expect second.reason to be "bad_byte"
    expect SimKpipe.kpipe_ring_to_list(second.ring) to be [1, 2]

    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2])
    set pipe to filled.pipe
    set partial to SimKpipe.kpipe_write(pipe, [3, 4, 300, 9, 10])
    expect partial.ok to be no
    expect partial.written to be 0
    expect partial.remaining to be 5
    expect partial.reason to be "bad_byte"
    expect partial.pipe.buffer.count to be 2

    set bad to SimKpipe.kpipe_ring_write(SimKpipe.kpipe_ring_new(4), [1, 256, 3])
    expect bad.ok to be no
    expect bad.reason to be "bad_byte"
    expect bad.written to be 0

    set fullpipe to SimKpipe.kpipe_new(4)
    set fullfilled to SimKpipe.kpipe_write(fullpipe, [1, 2, 3, 4])
    set fullpipe to fullfilled.pipe
    set fullbad to SimKpipe.kpipe_write(fullpipe, [5, 6, 300, 8])
    expect fullbad.ok to be no
    expect fullbad.reason to be "bad_byte"
    expect fullbad.written to be 0
    expect fullbad.pipe.buffer.count to be 4
    expect SimKpipe.kpipe_ring_to_list(fullbad.pipe.buffer) to be [1, 2, 3, 4]

    set smallpipe to SimKpipe.kpipe_new(4)
    set smallfilled to SimKpipe.kpipe_write(smallpipe, [1, 2])
    set smallpipe to smallfilled.pipe
    set zero_free_bad to SimKpipe.kpipe_write_block(smallpipe, [7, 300, 9], 901)
    expect zero_free_bad.ok to be no
    expect zero_free_bad.reason to be "bad_byte"
    expect zero_free_bad.blocked to be no
    expect SimKpipe.kpipe_write_waiters(zero_free_bad.pipe) to be 0
    set partial_bad to SimKpipe.kpipe_write_block(smallpipe, [7, 8, 300, 9], 902)
    expect partial_bad.ok to be no
    expect partial_bad.reason to be "bad_byte"
    expect partial_bad.written to be 0
    expect SimKpipe.kpipe_write_waiters(partial_bad.pipe) to be 0
    expect partial_bad.pipe.buffer.count to be 2
end

test "kpipe-ringbuf: completion overflow backpressures readers instead of dropping results"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: 1000 + c,
            kind: READ_END,
            endpoint: READ_END,
            seq: c,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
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
            endpoint: WRITE_END,
            seq: c,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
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
            endpoint: READ_END,
            seq: c,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set c to c + 1
    end
    set pipe to SimKpipe.kpipe_add_completion(pipe, {
        tid: 9999,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS
    expect pipe.completions_dropped to be 1
    set oldest to SimKpipe.kpipe_take_completion(pipe, 3000)
    expect oldest.ok to be yes
    expect SimKpipe.kpipe_take_completion(oldest.pipe, 9999).ok to be no
end

test "kpipe-ringbuf: descriptor allocation can use KPIPE_FD_MAX before exhausting"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set table.next_fd to KPIPE_FD_MAX - 1
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect opened.ok to be yes
    expect opened.read_fd to be KPIPE_FD_MAX - 1
    expect opened.write_fd to be KPIPE_FD_MAX
    expect opened.table.next_fd to be KPIPE_FD_MAX + 1
    set denied to SimKpipe.kpipe_table_open(opened.table, 4)
    expect denied.ok to be no
    expect denied.reason to be "fd_exhausted"

    set one to SimKpipe.kpipe_table_new(2)
    set one.next_fd to KPIPE_FD_MAX
    set one.free_fds to [7]
    set allocated to SimKpipe.kpipe_table_open(one, 4)
    expect allocated.ok to be yes
    expect allocated.read_fd to be 7
    expect allocated.write_fd to be KPIPE_FD_MAX
    expect allocated.table.next_fd to be KPIPE_FD_MAX + 1
    expect length(allocated.table.free_fds) to be 0
    set denied_after to SimKpipe.kpipe_table_open(allocated.table, 4)
    expect denied_after.ok to be no
    expect denied_after.reason to be "fd_exhausted"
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

test "kpipe-ringbuf: list helpers handle out-of-range and negative slices"
    import SimKpipe
    expect SimKpipe.kp_list_set([1, 2, 3], 1, 9) to be [1, 9, 3]
    expect SimKpipe.kp_list_set([1, 2], 99, 9) to be [1, 2]
    expect SimKpipe.kp_list_remove_at([1, 2, 2, 3], 2) to be [1, 2, 3]
    expect SimKpipe.kp_list_remove_at([1, 2], 99) to be [1, 2]
    expect SimKpipe.kp_list_remove_at([1, 2], -1) to be [1, 2]
    expect SimKpipe.kp_list_slice_from([1, 2, 3], -4) to be [1, 2, 3]
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 3) to be []
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 99) to be []
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 1) to be [2, 3]
end

test "kpipe-ringbuf: scalar helpers reject malformed integer inputs"
    import SimKpipe
    expect SimKpipe.kp_is_integer(4) to be yes
    expect SimKpipe.kp_is_integer(-1) to be yes
    expect SimKpipe.kp_is_integer(2.5) to be no
    expect SimKpipe.kp_is_integer(nothing) to be no
    expect SimKpipe.kp_is_integer("4") to be no

    expect SimKpipe.kp_clamp_positive(5, 11) to be 5
    expect SimKpipe.kp_clamp_positive(0, 11) to be 11
    expect SimKpipe.kp_clamp_positive(-3, 11) to be 11
    expect SimKpipe.kp_clamp_positive(nothing, 11) to be 11
    expect SimKpipe.kp_clamp_positive(1.5, 11) to be 11

    expect SimKpipe.kp_clamp_capacity(0) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kp_clamp_capacity(10000000) to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kp_clamp_table_capacity(0) to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect SimKpipe.kp_clamp_table_capacity(10000000) to be KPIPE_MAX_PIPES
end

test "kpipe-ringbuf: zero-list and count/data helpers sanitize edge inputs"
    import SimKpipe
    expect SimKpipe.kp_data_len([1, 2, 3]) to be 3
    expect SimKpipe.kp_data_len(nothing) to be 0
    expect SimKpipe.kp_data_len("abc") to be 0
    expect SimKpipe.kp_ensure_count(7) to be 7
    expect SimKpipe.kp_ensure_count(-2) to be 0
    expect SimKpipe.kp_ensure_count(1.5) to be 0
    expect SimKpipe.kp_ensure_count(nothing) to be 0
    expect SimKpipe.kp_zero_list(5) to be [0, 0, 0, 0, 0]
    expect SimKpipe.kp_zero_list(0) to be []
    expect SimKpipe.kp_zero_list(-3) to be []
    expect SimKpipe.kp_zero_list(nothing) to be []
end

test "kpipe-ringbuf: byte validators reject bad ranges and non-integers"
    import SimKpipe
    expect SimKpipe.kp_bytes_valid([0, 255]) to be yes
    expect SimKpipe.kp_bytes_valid([]) to be yes
    expect SimKpipe.kp_bytes_valid([1, 256]) to be no
    expect SimKpipe.kp_bytes_valid([1.5]) to be no
    expect SimKpipe.kp_bytes_valid(nothing) to be no
    expect SimKpipe.kp_bytes_valid_prefix([1, 300], 1) to be yes
    expect SimKpipe.kp_bytes_valid_prefix([1, 2, 300], 10) to be no
    expect SimKpipe.kp_bytes_valid_prefix([1, 300], -1) to be no
    expect SimKpipe.kp_bytes_valid_prefix([1, 300], 1.5) to be no
    expect SimKpipe.kp_bytes_valid_range([1, 2, 300], 0, 2) to be yes
    expect SimKpipe.kp_bytes_valid_range([1, 2, 300], 2, 2) to be no
    expect SimKpipe.kp_bytes_valid_range([1, 2, 300], -5, 2) to be no
    expect SimKpipe.kp_bytes_valid_range([1, 2, 300], 99, 1) to be no
    expect SimKpipe.kp_bytes_valid_range([1, 2, 300], 1.5, 1) to be no
    expect SimKpipe.kp_bytes_valid_range([1, 2, 300], 0, 1.5) to be no
    expect SimKpipe.kp_bytes_valid_range(nothing, 0, 1) to be no
end

test "kpipe-ringbuf: write_at ignores overshoot and writes from sanitized offsets"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    expect SimKpipe.kpipe_ring_capacity(ring) to be 4
    set tailed to SimKpipe.kp_ring_write_at(ring, [1, 2, 3, 4], 2)
    expect tailed.ok to be yes
    expect tailed.written to be 2
    expect tailed.remaining to be 0
    expect SimKpipe.kpipe_ring_to_list(tailed.ring) to be [3, 4]
    set overshoot to SimKpipe.kp_ring_write_at(ring, [1, 2], 99)
    expect overshoot.ok to be no
    expect overshoot.written to be 0
    expect overshoot.reason to be "bad_data"
    expect overshoot.remaining to be 2
    expect SimKpipe.kpipe_ring_to_list(overshoot.ring) to be []
    set negative to SimKpipe.kp_ring_write_at(ring, [7, 8], -3)
    expect negative.ok to be no
    expect negative.written to be 0
    expect negative.reason to be "bad_data"
    expect SimKpipe.kpipe_ring_to_list(negative.ring) to be []
    set fractional to SimKpipe.kp_ring_write_at(ring, [7, 8], 1.5)
    expect fractional.ok to be no
    expect fractional.reason to be "bad_data"
    set full_ring to SimKpipe.kp_ring_write_at(ring, [1, 2, 3, 4], 0)
    set full to SimKpipe.kp_ring_write_at(full_ring.ring, [9, 10], 0)
    expect full.ok to be no
    expect full.reason to be "full"
    expect full.written to be 0
    expect full.remaining to be 2
end

test "kpipe-ringbuf: slot lookup handles chunk boundaries and short final chunks"
    import SimKpipe
    set small to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write(small, [5, 6, 7])
    expect SimKpipe.kp_ring_slot_value(wrote.ring, 0) to be 5
    expect SimKpipe.kp_ring_slot_value(wrote.ring, 2) to be 7

    set chunked to SimKpipe.kpipe_ring_new(KPIPE_BUF + 1)
    set payload to []
    set i to 0
    while i < KPIPE_RING_CHUNK + 1
        set payload to push(payload, i mod 256)
        set i to i + 1
    end
    set written to SimKpipe.kp_ring_write_at(chunked, payload, 0)
    expect written.ok to be yes
    expect written.written to be KPIPE_RING_CHUNK + 1
    expect SimKpipe.kp_ring_slot_value(written.ring, KPIPE_RING_CHUNK - 1) to be (KPIPE_RING_CHUNK - 1) mod 256
    expect SimKpipe.kp_ring_slot_value(written.ring, KPIPE_RING_CHUNK) to be KPIPE_RING_CHUNK mod 256
end

test "kpipe-ringbuf: kpipe_new_with_fds assigns descriptors and sanitizes capacity"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new_with_fds(6, 11, 12)
    expect pipe.kind to be "kpipe"
    expect pipe.capacity to be 6
    expect pipe.read_fd to be 11
    expect pipe.write_fd to be 12
    expect SimKpipe.kpipe_read_open(pipe) to be yes
    expect SimKpipe.kpipe_write_open(pipe) to be yes
    set fallback to SimKpipe.kpipe_new_with_fds(nothing, -1, -2)
    expect fallback.capacity to be KPIPE_DEFAULT_CAPACITY
    expect fallback.read_fd to be 0
    expect fallback.write_fd to be 1
    set fractional to SimKpipe.kpipe_new_with_fds(4, 2.5, 1e308)
    expect fractional.read_fd to be 0
    expect fractional.write_fd to be 1
    set duplicate to SimKpipe.kpipe_new_with_fds(4, 7, 7)
    expect duplicate.read_fd to be 7
    expect duplicate.write_fd is not 7 to be yes
    expect duplicate.write_fd >= 0 to be yes
    expect duplicate.write_fd <= KPIPE_FD_MAX to be yes
    set zero_duplicate to SimKpipe.kpipe_new_with_fds(4, 0, 0)
    expect zero_duplicate.read_fd to be 0
    expect zero_duplicate.write_fd to be 1
end

test "kpipe-ringbuf: completions_full flips at the completion queue limit"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    expect SimKpipe.kp_completions_full(pipe) to be no
    set i to 0
    while i < KPIPE_MAX_COMPLETIONS
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: i,
            kind: READ_END,
            endpoint: READ_END,
            seq: i,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set i to i + 1
    end
    expect SimKpipe.kp_completions_full(pipe) to be yes
    expect pipe.completions_dropped to be 0
end

test "kpipe-ringbuf: service_writers completes empty waiters and rejects bad_byte waiters"
    import SimKpipe
    set empty to SimKpipe.kpipe_new(4)
    set noop to SimKpipe.kpipe_service_writers(empty)
    expect SimKpipe.kpipe_completion_count(noop) to be 0
    expect noop.woken_writers to be 0
    set empty.write_waiters to [{tid: 31, data: [], written: 0, offset: 0}]
    set completed to SimKpipe.kpipe_service_writers(empty)
    expect SimKpipe.kpipe_write_waiters(completed) to be 0
    expect completed.woken_writers to be 1
    expect SimKpipe.kpipe_completion_count(completed) to be 1
    set taken to SimKpipe.kpipe_take_completion(completed, 31)
    expect taken.ok to be yes
    expect taken.completion.kind to be WRITE_END
    expect taken.completion.written to be 0
    expect taken.completion.remaining to be 0

    set bad to SimKpipe.kpipe_new(4)
    set bad.write_waiters to [{tid: 32, data: [1, 300], written: 1, offset: 1}]
    set failed to SimKpipe.kpipe_service_writers(bad)
    expect SimKpipe.kpipe_write_waiters(failed) to be 0
    expect SimKpipe.kpipe_buffered(failed) to be 0
    expect SimKpipe.kpipe_completion_count(failed) to be 1
    expect failed.woken_writers to be 1
    expect failed.last_reason to be "bad_byte"
    set bad_taken to SimKpipe.kpipe_take_completion(failed, 32)
    expect bad_taken.ok to be yes
    expect bad_taken.completion.kind to be WRITE_END
    expect bad_taken.completion.ok to be no
    expect bad_taken.completion.reason to be "bad_byte"
    expect bad_taken.completion.data to be [1, 0]
    expect bad_taken.completion.count to be 2
    expect bad_taken.completion.written to be 1
    expect bad_taken.completion.remaining to be 1
    expect bad_taken.completion.signal to be 0
    expect SimKpipe.kpipe_completion_count(bad_taken.pipe) to be 0
end

test "kpipe-ringbuf: resumed tail of a large queued write is not atomic"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.write_waiters to [{tid: 44, data: [1, 2, 3, 4, 5], written: 3, offset: 3}]
    set resumed to SimKpipe.kpipe_service_writers(pipe)
    expect SimKpipe.kpipe_write_waiters(resumed) to be 0
    expect SimKpipe.kpipe_buffered(resumed) to be 2
    expect resumed.atomic_writes to be 0
    expect SimKpipe.kpipe_ring_to_list(resumed.buffer) to be [4, 5]
    set taken to SimKpipe.kpipe_take_completion(resumed, 44)
    expect taken.ok to be yes
    expect taken.completion.ok to be yes
    expect taken.completion.written to be 5
    expect taken.completion.remaining to be 0
end

test "kpipe-ringbuf: service_closed leaves open pipes alone and wakes both ends when closed"
    import SimKpipe
    set open_pipe to SimKpipe.kpipe_new(4)
    set open_pipe.read_waiters to [{tid: 51, count: 1}]
    set open_pipe.write_waiters to [{tid: 52, data: [1], written: 0, offset: 0}]
    set untouched to SimKpipe.kpipe_service_closed(open_pipe)
    expect SimKpipe.kpipe_read_waiters(untouched) to be 1
    expect SimKpipe.kpipe_write_waiters(untouched) to be 1
    expect SimKpipe.kpipe_completion_count(untouched) to be 0

    set closing to SimKpipe.kpipe_new(4)
    set closing.read_open to no
    set closing.read_waiters to [{tid: 53, count: 2}]
    set closing.write_waiters to [{tid: 54, data: [9, 8], written: 0, offset: 0}]
    set woken to SimKpipe.kpipe_service_closed(closing)
    expect SimKpipe.kpipe_read_waiters(woken) to be 0
    expect SimKpipe.kpipe_write_waiters(woken) to be 0
    expect SimKpipe.kpipe_completion_count(woken) to be 2
    expect woken.epipes to be 1
    expect woken.sigpipe_pending to be 1
    expect woken.closed to be no
    set read_done to SimKpipe.kpipe_take_completion(woken, 53)
    expect read_done.completion.kind to be READ_END
    expect read_done.completion.ok to be no
    expect read_done.completion.reason to be "bad_fd"
    set write_done to SimKpipe.kpipe_take_completion(read_done.pipe, 54)
    expect write_done.completion.kind to be WRITE_END
    expect write_done.completion.ok to be no
    expect write_done.completion.reason to be "broken_pipe"
    expect write_done.completion.signal to be SIGPIPE
end

test "kpipe-ringbuf: service_pending services writers when open and closes when endpoint closed"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.write_waiters to [{tid: 61, data: [7, 8], written: 0, offset: 0}]
    set serviced to SimKpipe.kpipe_service_pending(pipe)
    expect SimKpipe.kpipe_write_waiters(serviced) to be 0
    expect SimKpipe.kpipe_buffered(serviced) to be 2
    set taken to SimKpipe.kpipe_take_completion(serviced, 61)
    expect taken.ok to be yes
    expect taken.completion.written to be 2

    set broken to SimKpipe.kpipe_new(4)
    set broken.read_open to no
    set broken.write_waiters to [{tid: 62, data: [1], written: 0, offset: 0}]
    set closed_result to SimKpipe.kpipe_service_pending(broken)
    expect SimKpipe.kpipe_write_waiters(closed_result) to be 0
    set failed to SimKpipe.kpipe_take_completion(closed_result, 62)
    expect failed.ok to be yes
    expect failed.completion.ok to be no
    expect failed.completion.reason to be "broken_pipe"
end

test "kpipe-ringbuf: read_nonblock reports would_block then eof and bad_fd"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set empty to SimKpipe.kpipe_read_nonblock(pipe, 2)
    expect empty.ok to be no
    expect empty.reason to be "would_block"
    expect empty.blocked to be yes
    expect empty.pipe.blocked_reads to be 1
    set wrote to SimKpipe.kpipe_write(empty.pipe, [4, 5])
    set got to SimKpipe.kpipe_read_nonblock(wrote.pipe, 1)
    expect got.ok to be yes
    expect got.data to be [4]
    expect SimKpipe.kpipe_buffered(got.pipe) to be 1
    set closed to SimKpipe.kpipe_close_write(got.pipe)
    set drain to SimKpipe.kpipe_read_nonblock(closed.pipe, 4)
    expect drain.data to be [5]
    set eof to SimKpipe.kpipe_read_nonblock(drain.pipe, 4)
    expect eof.ok to be yes
    expect eof.eof to be yes
    expect eof.reason to be "eof"
    set closed_read to SimKpipe.kpipe_close_read(eof.pipe)
    set bad to SimKpipe.kpipe_read_nonblock(closed_read.pipe, 1)
    expect bad.ok to be no
    expect bad.reason to be "bad_fd"
end

test "kpipe-ringbuf: ring and pipe mutations leave caller snapshots unchanged"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write(ring, [1, 2, 3])
    expect wrote.ok to be yes
    expect SimKpipe.kpipe_ring_count(ring) to be 0
    expect ring.buffer to be [0, 0, 0, 0]
    expect ring.head to be 0
    expect ring.tail to be 0
    expect ring.bytes_written to be 0
    expect SimKpipe.kpipe_ring_count(wrote.ring) to be 3
    set read1 to SimKpipe.kpipe_ring_read(wrote.ring, 2)
    expect read1.data to be [1, 2]
    expect SimKpipe.kpipe_ring_count(wrote.ring) to be 3
    expect wrote.ring.head to be 0
    expect read1.ring.head to be 2
    expect SimKpipe.kpipe_ring_to_list(wrote.ring) to be [1, 2, 3]

    set full_ring to SimKpipe.kpipe_ring_new(2)
    set filled to SimKpipe.kpipe_ring_write(full_ring, [7, 8])
    set failed_full to SimKpipe.kpipe_ring_write(filled.ring, [9])
    expect failed_full.ok to be no
    expect failed_full.reason to be "full"
    expect filled.ring.full_count to be 0
    expect failed_full.ring.full_count to be 1
    expect SimKpipe.kpipe_ring_to_list(filled.ring) to be [7, 8]
    set cleared to SimKpipe.kpipe_ring_clear(filled.ring)
    expect SimKpipe.kpipe_ring_count(filled.ring) to be 2
    expect SimKpipe.kpipe_ring_count(cleared) to be 0
    set bad_ring_write to SimKpipe.kpipe_ring_write(ring, nothing)
    expect bad_ring_write.reason to be "bad_data"
    expect bad_ring_write.ring.count to be 0
    expect ring.count to be 0

    set pipe to SimKpipe.kpipe_new(4)
    set written to SimKpipe.kpipe_write(pipe, [5, 6])
    expect written.ok to be yes
    expect pipe.buffer.count to be 0
    expect pipe.writes to be 0
    expect pipe.bytes_written to be 0
    set read to SimKpipe.kpipe_read(written.pipe, 1)
    expect read.data to be [5]
    expect written.pipe.buffer.count to be 2
    expect written.pipe.reads to be 0
    expect written.pipe.bytes_read to be 0
    set bad to SimKpipe.kpipe_write(pipe, [1, 300])
    expect bad.reason to be "bad_byte"
    expect pipe.bytes_written to be 0
    expect pipe.buffer.count to be 0
    set broken to SimKpipe.kpipe_close_read(written.pipe)
    set broken_write to SimKpipe.kpipe_write(broken.pipe, [3])
    expect broken_write.ok to be no
    expect broken_write.reason to be "broken_pipe"
    expect broken.pipe.epipes to be 0
    expect broken.pipe.sigpipe_pending to be 0
    expect broken_write.pipe.epipes to be 1

    set full_pipe to SimKpipe.kpipe_new(2)
    set full_filled to SimKpipe.kpipe_write(full_pipe, [1, 2])
    expect full_filled.pipe.last_reason to be "ok"
    set blocked to SimKpipe.kpipe_write(full_filled.pipe, [3])
    expect blocked.reason to be "would_block"
    expect full_filled.pipe.blocked_writes to be 0
    expect full_filled.pipe.last_reason to be "ok"
    expect blocked.pipe.blocked_writes to be 1
end

test "kpipe-ringbuf: table operations leave caller snapshots unchanged"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect SimKpipe.kpipe_table_count(table) to be 0
    expect table.next_fd to be 0
    expect table.created to be 0
    expect SimKpipe.kpipe_table_count(opened.table) to be 1
    expect opened.table.next_fd to be 2
    expect opened.table.created to be 1

    set written to SimKpipe.kpipe_table_write(opened.table, opened.write_fd, [1, 2])
    expect written.ok to be yes
    expect SimKpipe.kpipe_buffered(opened.table.pipes[0]) to be 0
    expect SimKpipe.kpipe_buffered(opened.pipe) to be 0
    expect SimKpipe.kpipe_buffered(written.table.pipes[0]) to be 2

    set closed_read to SimKpipe.kpipe_table_close(written.table, opened.read_fd)
    expect SimKpipe.kpipe_table_count(written.table) to be 1
    expect written.table.pipes[0].read_open to be yes
    expect closed_read.table.pipes[0].read_open to be no
    set closed_write to SimKpipe.kpipe_table_close(closed_read.table, opened.write_fd)
    expect SimKpipe.kpipe_table_count(closed_read.table) to be 1
    expect closed_write.closed_now to be yes
    expect SimKpipe.kpipe_table_count(closed_write.table) to be 0
    expect closed_write.table.free_fds to be [opened.read_fd, opened.write_fd]

    set full_table to SimKpipe.kpipe_table_new(1)
    set first_open to SimKpipe.kpipe_table_open(full_table, 4)
    expect first_open.ok to be yes
    set full_table to first_open.table
    set before_count to SimKpipe.kpipe_table_count(full_table)
    set before_next to full_table.next_fd
    set denied_open to SimKpipe.kpipe_table_open(full_table, 4)
    expect denied_open.ok to be no
    expect denied_open.reason to be "table_full"
    expect denied_open.pipe to be nothing
    expect SimKpipe.kpipe_table_count(denied_open.table) to be before_count
    expect denied_open.table.next_fd to be before_next
    expect SimKpipe.kpipe_table_count(full_table) to be before_count
end

test "kpipe-ringbuf: table results and nested records do not alias internal pipes"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect opened.ok to be yes
    set opened_pipe to opened.pipe
    set opened_pipe.read_open to no
    set opened_pipe.read_fd to 999
    expect opened.table.pipes[0].read_open to be yes
    expect opened.table.pipes[0].read_fd to be opened.read_fd
    expect SimKpipe.kpipe_table_lookup(opened.table, opened.read_fd).ok to be yes
    expect SimKpipe.kpipe_table_count(table) to be 0

    set written to SimKpipe.kpipe_table_write(opened.table, opened.write_fd, [1, 2])
    expect written.ok to be yes
    set written_pipe to written.pipe
    set written_pipe.read_open to no
    set written_buf to written_pipe.buffer
    set written_buf.count to 0
    expect SimKpipe.kpipe_buffered(written.table.pipes[0]) to be 2
    expect written.table.pipes[0].read_open to be yes
    expect SimKpipe.kpipe_table_lookup(written.table, opened.read_fd).ok to be yes

    set table_pipe to written.table.pipes[0]
    set table_buf to table_pipe.buffer
    set table_buf.count to 0
    expect SimKpipe.kpipe_buffered(written.pipe) to be 2
    set closed to SimKpipe.kpipe_table_close(written.table, opened.write_fd)
    expect closed.ok to be yes
    set closed_pipe to closed.pipe
    set closed_pipe.write_open to yes
    expect SimKpipe.kpipe_table_lookup(closed.table, opened.write_fd).reason to be "bad_fd"
end

test "kpipe-ringbuf: malformed tids are rejected on block and completion paths"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set bad_tids to [nothing, [1], {x: 1}, 1e308]
    set i to 0
    while i < length(bad_tids)
        set bad_tid to bad_tids[i]
        set rb to SimKpipe.kpipe_read_block(pipe, 1, bad_tid)
        expect rb.ok to be no
        expect rb.reason to be "bad_tid"
        expect rb.blocked to be no
        expect SimKpipe.kpipe_read_waiters(rb.pipe) to be 0
        set wb to SimKpipe.kpipe_write_block(pipe, [1], bad_tid)
        expect wb.ok to be no
        expect wb.reason to be "bad_tid"
        expect wb.written to be 0
        expect wb.blocked to be no
        expect SimKpipe.kpipe_buffered(wb.pipe) to be 0
        set ac to SimKpipe.kpipe_add_completion(pipe, {
            tid: bad_tid,
            kind: READ_END,
            endpoint: READ_END,
            ok: yes,
            data: [],
            count: 0,
            remaining: 0,
            eof: no,
            reason: "ok"
        })
        expect SimKpipe.kpipe_completion_count(ac) to be 0
        expect ac.completions_dropped to be i + 1
        expect ac.last_reason to be "bad_tid"
        set pipe to ac
        set i to i + 1
    end
    expect SimKpipe.kpipe_take_completion(pipe, nothing).reason to be "no_result"
end

test "kpipe-ringbuf: sequence numbers reject exhaustion before exceeding safe integers"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.next_seq to KPIPE_MAX_SAFE_INTEGER
    set rb to SimKpipe.kpipe_read_block(pipe, 1, 701)
    expect rb.ok to be no
    expect rb.reason to be "resource_limit"
    expect rb.blocked to be no
    expect SimKpipe.kpipe_read_waiters(rb.pipe) to be 0
    expect rb.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER

    set pipe to SimKpipe.kpipe_new(4)
    set pipe.next_seq to KPIPE_MAX_SAFE_INTEGER - 1
    set rb2 to SimKpipe.kpipe_read_block(pipe, 1, 702)
    expect rb2.pipe.read_waiters[0].seq to be KPIPE_MAX_SAFE_INTEGER - 1
    expect rb2.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER
    set rb3 to SimKpipe.kpipe_read_block(rb2.pipe, 1, 703)
    expect rb3.ok to be no
    expect rb3.reason to be "resource_limit"
    expect rb3.blocked to be no
    expect SimKpipe.kpipe_read_waiters(rb3.pipe) to be 1
    expect rb3.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER

    set pipe to rb3.pipe
    set pipe.next_seq to -9
    set rb4 to SimKpipe.kpipe_read_block(pipe, 1, 704)
    expect rb4.ok to be no
    expect rb4.reason to be "bad_pipe"
    expect rb4.blocked to be no
    expect SimKpipe.kpipe_read_waiters(rb4.pipe) to be 0
    expect rb4.pipe.next_seq <= KPIPE_MAX_SAFE_INTEGER to be yes
    set pipe to rb4.pipe
    set pipe.next_seq to 2.5
    set rb5 to SimKpipe.kpipe_read_block(pipe, 1, 705)
    expect rb5.ok to be no
    expect rb5.reason to be "bad_pipe"
    expect rb5.blocked to be no
    expect SimKpipe.kpipe_read_waiters(rb5.pipe) to be 0
    expect rb5.pipe.next_seq <= KPIPE_MAX_SAFE_INTEGER to be yes
end

test "kpipe-ringbuf: aggregate queued write memory is bounded per pipe and table"
    import SimKpipe
    set big to [0]
    set k to 0
    while k < 20
        set big to chain(big, big)
        set k to k + 1
    end
    expect length(big) to be KPIPE_MAX_WAITER_BYTES
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set pipe to filled.pipe
    set q1 to SimKpipe.kpipe_write_block(pipe, big, 301)
    expect q1.blocked to be yes
    expect SimKpipe.kpipe_write_waiters(q1.pipe) to be 1
    set q2 to SimKpipe.kpipe_write_block(q1.pipe, big, 302)
    expect q2.ok to be no
    expect q2.reason to be "resource_limit"
    expect q2.blocked to be no
    expect SimKpipe.kpipe_write_waiters(q2.pipe) to be 1
    expect SimKpipe.kpipe_write_waiters(q2.pipe) to be 1
    expect q2.pipe.write_waiters[0].tid to be 301

    set table to SimKpipe.kpipe_table_new(8)
    set open0 to SimKpipe.kpipe_table_open(table, 4)
    set table to open0.table
    set i to 0
    while i < 4
        if i > 0 then
            set opened to SimKpipe.kpipe_table_open(table, 4)
            expect opened.ok to be yes
            set table to opened.table
        end
        set wfd to table.pipes[i].write_fd
        set fill to SimKpipe.kpipe_table_write(table, wfd, [1, 2, 3, 4])
        set table to fill.table
        set queued to SimKpipe.kpipe_table_write_block(table, wfd, big, 400 + i)
        expect queued.blocked to be yes
        set table to queued.table
        set i to i + 1
    end
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect opened.ok to be no
    expect opened.reason to be "resource_limit"
    expect opened.pipe to be nothing
    expect SimKpipe.kpipe_table_count(opened.table) to be 4
    expect SimKpipe.kpipe_write_waiters(opened.table.pipes[0]) to be 1
    expect SimKpipe.kpipe_write_waiters(opened.table.pipes[3]) to be 1
end

test "kpipe-ringbuf: aggregate completion memory is bounded per pipe and table"
    import SimKpipe
    set payload to SimKpipe.kp_zero_list(KPIPE_MAX_COUNT)
    set pipe to SimKpipe.kpipe_new(4)
    set i to 0
    while i < 16
        set pipe to SimKpipe.kpipe_add_completion(pipe, {
            tid: 600 + i,
            kind: READ_END,
            endpoint: READ_END,
            seq: i,
            ok: yes,
            data: payload,
            count: length(payload),
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set i to i + 1
    end
    expect SimKpipe.kpipe_completion_count(pipe) to be 16
    set over to SimKpipe.kpipe_add_completion(pipe, {
        tid: 699,
        kind: READ_END,
        endpoint: READ_END,
        seq: 99,
        ok: yes,
        data: payload,
        count: length(payload),
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(over) to be 16
    expect over.completions_dropped to be 1
    expect over.last_reason to be "resource_limit"

    set pipes to []
    set j to 0
    while j < 4
        set p to SimKpipe.kpipe_new_with_fds(4, j * 2, j * 2 + 1)
        set c to 0
        while c < 16
            set p to SimKpipe.kpipe_add_completion(p, {
                tid: 700 + j * 100 + c,
                kind: READ_END,
                endpoint: READ_END,
                seq: c,
                ok: yes,
                data: payload,
                count: length(payload),
                written: 0,
                remaining: 0,
                eof: no,
                reason: "ok",
                signal: 0
            })
            set c to c + 1
        end
        set pipes to push(pipes, p)
        set j to j + 1
    end
    set fifth to SimKpipe.kpipe_new_with_fds(4, 8, 9)
    set fifth.read_waiters to [{tid: 888, count: 1, seq: 0}]
    set pipes to push(pipes, fifth)
    set table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: pipes,
        free_fds: [],
        next_fd: 10,
        created: 5,
        closed: 0,
        sigpipes: 0
    }
    set written to SimKpipe.kpipe_table_write(table, 9, [5])
    expect written.ok to be yes
    expect SimKpipe.kpipe_read_waiters(written.table.pipes[4]) to be 1
    expect SimKpipe.kpipe_completion_count(written.table.pipes[4]) to be 0
    expect SimKpipe.kpipe_completion_count(written.table.pipes[0]) to be 16
end

test "kpipe-ringbuf: queued writers are not starved by direct writes"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set pipe to filled.pipe
    set waiting to SimKpipe.kpipe_write_block(pipe, [9, 10], 901)
    expect waiting.blocked to be yes
    set pipe to waiting.pipe
    set read1 to SimKpipe.kpipe_read(pipe, 1)
    expect read1.data to be [1]
    set pipe to read1.pipe
    expect SimKpipe.kpipe_buffered(pipe) to be 3
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1
    set direct to SimKpipe.kpipe_write(pipe, [5])
    expect direct.ok to be no
    expect direct.blocked to be yes
    expect direct.reason to be "would_block"
    expect SimKpipe.kpipe_buffered(direct.pipe) to be 3
    expect SimKpipe.kpipe_write_waiters(direct.pipe) to be 1
    set pipe to direct.pipe
    set read2 to SimKpipe.kpipe_read(pipe, 1)
    expect read2.data to be [2]
    set pipe to read2.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 0
    expect SimKpipe.kpipe_buffered(pipe) to be 4
    set taken to SimKpipe.kpipe_take_completion(pipe, 901)
    expect taken.ok to be yes
    expect taken.completion.written to be 2
    expect taken.completion.remaining to be 0
    set drain to SimKpipe.kpipe_read(taken.pipe, 4)
    expect drain.data to be [3, 4, 9, 10]
end

test "kpipe-ringbuf: malformed descriptor metadata fails closed on open and reap"
    import SimKpipe
    set base to SimKpipe.kpipe_table_new(4)
    set first to SimKpipe.kpipe_table_open(base, 4)
    set base to first.table
    set base.next_fd to 0
    set snapped to SimKpipe.kpipe_table_open(base, 4)
    expect snapped.ok to be yes
    expect snapped.read_fd is not 0 to be yes
    expect snapped.write_fd is not 1 to be yes
    expect snapped.read_fd is not snapped.write_fd to be yes
    expect snapped.read_fd >= 0 to be yes
    expect snapped.write_fd <= KPIPE_FD_MAX to be yes
    expect SimKpipe.kpipe_table_count(base) to be 1

    set messy to SimKpipe.kpipe_table_new(4)
    set m1 to SimKpipe.kpipe_table_open(messy, 4)
    set messy to m1.table
    set messy.free_fds to [0, 1, -1, 1e308, 2.5, 2, 2]
    set messy.next_fd to 2.5
    set repaired to SimKpipe.kpipe_table_open(messy, 4)
    expect repaired.ok to be no
    expect repaired.reason to be "bad_table"
    expect repaired.table to be nothing

    set negative to SimKpipe.kpipe_table_new(2)
    set negative.next_fd to -7
    set neg_open to SimKpipe.kpipe_table_open(negative, 4)
    expect neg_open.ok to be yes
    expect neg_open.read_fd to be 0
    expect neg_open.write_fd to be 1

    set huge to SimKpipe.kpipe_table_new(2)
    set huge.next_fd to 2000000000
    set huge_denied to SimKpipe.kpipe_table_open(huge, 4)
    expect huge_denied.ok to be no
    expect huge_denied.reason to be "fd_exhausted"
    expect SimKpipe.kpipe_table_count(huge_denied.table) to be 0

    set bad_pipe to SimKpipe.kpipe_new_with_fds(4, 2, 3)
    set bad_pipe.read_fd to -1
    set bad_pipe.write_fd to 1e308
    set bad_pipe.read_open to no
    set bad_pipe.write_open to no
    set bad_pipe.closed to yes
    set good_pipe to SimKpipe.kpipe_new_with_fds(4, 8, 9)
    set good_pipe.read_open to no
    set good_pipe.write_open to no
    set good_pipe.closed to yes
    set active_pipe to SimKpipe.kpipe_new_with_fds(4, 0, 1)
    set bad_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [bad_pipe, good_pipe, active_pipe],
        free_fds: [-2, 8, 8, 2.5],
        next_fd: 1e308,
        created: 3,
        closed: 2,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_reap(bad_table) to be nothing
    set reap_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [good_pipe, active_pipe],
        free_fds: [-2, 8, 8, 2.5],
        next_fd: 1e308,
        created: 2,
        closed: 1,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_reap(reap_table) to be nothing
    set valid_reap to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [good_pipe, active_pipe],
        free_fds: [2],
        next_fd: 1e308,
        created: 2,
        closed: 1,
        sigpipes: 0
    }
    set reaped to SimKpipe.kp_table_reap(valid_reap)
    expect is_record(reaped) to be yes
    expect SimKpipe.kpipe_table_count(reaped) to be 1
    expect reaped.free_fds to be [2, 8, 9]
    expect reaped.next_fd to be 0
    expect SimKpipe.kpipe_table_lookup(reaped, 0).ok to be yes
    expect SimKpipe.kpipe_table_lookup(reaped, 8).reason to be "bad_fd"

    set colliding_pipe to SimKpipe.kpipe_new_with_fds(4, 2, 3)
    set colliding_pipe.read_fd to 0
    set colliding_pipe.write_fd to 1
    set colliding_pipe.read_open to no
    set colliding_pipe.write_open to no
    set colliding_pipe.closed to yes
    set collision to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [active_pipe, colliding_pipe],
        free_fds: [],
        next_fd: 0,
        created: 2,
        closed: 1,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_reap(collision) to be nothing
end

test "kpipe-ringbuf: huge scalar counts are rejected or bounded"
    import SimKpipe
    expect SimKpipe.kp_is_integer(1e308) to be no
    expect SimKpipe.kp_is_integer(9007199254740992) to be no
    expect SimKpipe.kp_is_integer(0 - 9007199254740992) to be no
    expect SimKpipe.kp_is_integer(9007199254740991) to be yes
    expect SimKpipe.kp_clamp_positive(1e308, 11) to be 11
    expect SimKpipe.kp_clamp_capacity(1e308) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kp_clamp_capacity(1000000000) to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kp_ensure_count(1e308) to be 0
    expect SimKpipe.kp_ensure_count(1000000000) to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kp_ensure_count(9007199254740991) to be KPIPE_MAX_CAPACITY
    set huge_zeros to SimKpipe.kp_zero_list(1000000000)
    expect length(huge_zeros) to be KPIPE_MAX_CAPACITY
    expect huge_zeros[0] to be 0
    expect huge_zeros[KPIPE_MAX_CAPACITY - 1] to be 0
    expect SimKpipe.kp_zero_list(1e308) to be []
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 1e308) to be []
    expect SimKpipe.kp_bytes_valid_range([1, 2, 3], 1e308, 1e308) to be no
    expect SimKpipe.kp_bytes_valid_prefix([1, 2, 3], 1e308) to be no

    set ring to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write(ring, [1, 2, 3])
    set small_read to SimKpipe.kpipe_ring_read(wrote.ring, 1e308)
    expect small_read.ok to be no
    expect small_read.count to be 0
    expect small_read.reason to be "bad_count"
    expect small_read.remaining to be 3
    set huge_read to SimKpipe.kpipe_ring_read(wrote.ring, 1000000000)
    expect huge_read.count to be 3
    expect huge_read.remaining to be 0
    set peeked to SimKpipe.kpipe_ring_peek(wrote.ring, 1000000000)
    expect peeked.count to be 3
    expect wrote.ring.count to be 3
end

test "kpipe-ringbuf: duplicate tids and completion endpoint or sequence mismatches are rejected"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set waiting to SimKpipe.kpipe_read_block(pipe, 2, 41)
    expect waiting.blocked to be yes
    expect waiting.seq to be 0
    set dup_read to SimKpipe.kpipe_read_block(waiting.pipe, 2, 41)
    expect dup_read.ok to be no
    expect dup_read.blocked to be no
    expect dup_read.reason to be "duplicate_tid"
    expect SimKpipe.kpipe_read_waiters(dup_read.pipe) to be 1
    set dup_write to SimKpipe.kpipe_write_block(waiting.pipe, [1], 41)
    expect dup_write.ok to be no
    expect dup_write.blocked to be no
    expect dup_write.reason to be "duplicate_tid"
    expect SimKpipe.kpipe_write_waiters(dup_write.pipe) to be 0
    expect SimKpipe.kpipe_buffered(dup_write.pipe) to be 0

    set written to SimKpipe.kpipe_write(waiting.pipe, [1, 2])
    set pipe to written.pipe
    expect SimKpipe.kpipe_completion_count(pipe) to be 1
    set before_count to SimKpipe.kpipe_completion_count(pipe)
    set duplicate_completion to SimKpipe.kpipe_add_completion(pipe, {
        tid: 41,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(duplicate_completion) to be before_count
    expect duplicate_completion.completions_dropped to be 1
    expect duplicate_completion.last_reason to be "duplicate_tid"

    set wrong_end to SimKpipe.kpipe_take_completion(pipe, 41, WRITE_END)
    expect wrong_end.ok to be no
    expect wrong_end.reason to be "no_result"
    expect SimKpipe.kpipe_completion_count(wrong_end.pipe) to be 1
    set wrong_seq to SimKpipe.kpipe_take_completion(pipe, 41, READ_END, 99)
    expect wrong_seq.ok to be no
    expect wrong_seq.reason to be "no_result"
    set got to SimKpipe.kpipe_take_completion(pipe, 41, READ_END, 0)
    expect got.ok to be yes
    expect got.completion.kind to be READ_END
    expect got.completion.endpoint to be READ_END
    expect got.completion.seq to be 0
    expect got.completion.data to be [1, 2]

    set reused to SimKpipe.kpipe_read_block(got.pipe, 1, 41)
    expect reused.blocked to be yes
    expect reused.reason to be "would_block"
    set rejected_completion to SimKpipe.kpipe_add_completion(reused.pipe, {
        tid: 41,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(rejected_completion) to be 0
    expect rejected_completion.completions_dropped to be 1

    set manual to SimKpipe.kpipe_add_completion(SimKpipe.kpipe_new(4), {
        tid: 88,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_take_completion(manual, 88).ok to be yes
    expect SimKpipe.kpipe_completion_count(SimKpipe.kpipe_take_completion(manual, 88).pipe) to be 0
end

test "kpipe-ringbuf: blocking writes queue the remainder after partial progress"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pre to SimKpipe.kpipe_write(pipe, [1, 2])
    set waiting to SimKpipe.kpipe_write_block(pre.pipe, [9, 8, 7, 6, 5, 4], 70)
    expect waiting.ok to be no
    expect waiting.blocked to be yes
    expect waiting.written to be 2
    expect waiting.remaining to be 4
    expect waiting.tid to be 70
    expect waiting.seq to be 0
    set wp to waiting.pipe
    expect SimKpipe.kpipe_buffered(wp) to be 4
    expect SimKpipe.kpipe_write_waiters(wp) to be 1
    expect wp.bytes_written to be 4
    expect wp.writes to be 2
    expect wp.partial_writes to be 1

    set drain to SimKpipe.kpipe_read(wp, 4)
    expect drain.data to be [1, 2, 9, 8]
    set wp to drain.pipe
    expect SimKpipe.kpipe_write_waiters(wp) to be 0
    expect SimKpipe.kpipe_buffered(wp) to be 4
    set tail to SimKpipe.kpipe_read(wp, 4)
    expect tail.data to be [7, 6, 5, 4]
    set done to SimKpipe.kpipe_take_completion(tail.pipe, 70)
    expect done.ok to be yes
    expect done.completion.kind to be WRITE_END
    expect done.completion.endpoint to be WRITE_END
    expect done.completion.seq to be 0
    expect done.completion.written to be 6
    expect done.completion.remaining to be 0
end

test "kpipe-ringbuf: closing a table pipe with a full completion queue preserves waiters until drained"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set comps to []
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set comps to push(comps, {
            tid: 1000 + c,
            kind: READ_END,
            endpoint: READ_END,
            seq: c,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set c to c + 1
    end
    set pipe.completions to comps
    set rwait to SimKpipe.kpipe_read_block(pipe, 2, 500)
    expect rwait.blocked to be yes
    set pipe to rwait.pipe
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set pipe to filled.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 1
    expect SimKpipe.kpipe_buffered(pipe) to be 4
    set wwait to SimKpipe.kpipe_write_block(pipe, [9], 600)
    expect wwait.blocked to be yes
    set pipe to wwait.pipe
    expect SimKpipe.kpipe_write_waiters(pipe) to be 1
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS

    set table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [pipe],
        free_fds: [],
        next_fd: 12,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    set closed_read to SimKpipe.kpipe_table_close(table, 10)
    expect closed_read.ok to be yes
    expect closed_read.endpoint to be READ_END
    expect closed_read.closed_now to be no
    expect SimKpipe.kpipe_table_count(closed_read.table) to be 1
    expect closed_read.table.free_fds to be []
    expect SimKpipe.kpipe_read_waiters(closed_read.pipe) to be 1
    expect SimKpipe.kpipe_write_waiters(closed_read.pipe) to be 1

    set closed_write to SimKpipe.kpipe_table_close(closed_read.table, 11)
    expect closed_write.ok to be yes
    expect closed_write.closed_now to be yes
    expect closed_write.pipe.closed to be yes
    expect SimKpipe.kpipe_table_count(closed_write.table) to be 1
    expect closed_write.table.free_fds to be []
    expect SimKpipe.kpipe_read_waiters(closed_write.pipe) to be 1
    expect SimKpipe.kpipe_write_waiters(closed_write.pipe) to be 1

    set t1 to SimKpipe.kpipe_table_take_completion(closed_write.table, 10, 1000)
    expect t1.ok to be yes
    expect t1.completion.tid to be 1000
    expect SimKpipe.kpipe_table_count(t1.table) to be 1
    expect SimKpipe.kpipe_write_waiters(t1.pipe) to be 0
    expect SimKpipe.kpipe_read_waiters(t1.pipe) to be 1
    expect SimKpipe.kpipe_completion_count(t1.pipe) to be KPIPE_MAX_COMPLETIONS

    set t2 to SimKpipe.kpipe_table_take_completion(t1.table, 10, 1001)
    expect t2.ok to be yes
    expect SimKpipe.kpipe_read_waiters(t2.pipe) to be 0
    expect SimKpipe.kpipe_write_waiters(t2.pipe) to be 0
    expect SimKpipe.kpipe_completion_count(t2.pipe) to be KPIPE_MAX_COMPLETIONS

    set t to t2.table
    set guard to 0
    while SimKpipe.kpipe_table_count(t) > 0 and guard < KPIPE_MAX_COMPLETIONS + 5
        set next_comp to t.pipes[0].completions[0]
        set next_fd to 10
        if next_comp.endpoint is WRITE_END then
            set next_fd to 11
        end
        set got to SimKpipe.kpipe_table_take_completion(t, next_fd, next_comp.tid)
        expect got.ok to be yes
        set t to got.table
        set guard to guard + 1
    end
    expect guard to be KPIPE_MAX_COMPLETIONS
    expect SimKpipe.kpipe_table_count(t) to be 0
    expect t.free_fds to be [10, 11]
    expect t.closed to be 1
    set reopened to SimKpipe.kpipe_table_open(t, 4)
    expect reopened.ok to be yes
    expect reopened.read_fd to be 10
    expect reopened.write_fd to be 11
end

test "kpipe-ringbuf: completion binding rejects wrong endpoint through the table"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(1)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set waiting to SimKpipe.kpipe_table_read_block(opened.table, opened.read_fd, 2, 90)
    expect waiting.blocked to be yes
    set written to SimKpipe.kpipe_table_write(waiting.table, opened.write_fd, [4, 5])
    set table to written.table
    set wrong_fd to SimKpipe.kpipe_table_take_completion(table, opened.write_fd, 90)
    expect wrong_fd.ok to be no
    expect wrong_fd.reason to be "no_result"
    expect SimKpipe.kpipe_completion_count(wrong_fd.pipe) to be 1
    set wrong_seq to SimKpipe.kpipe_table_take_completion(table, opened.read_fd, 90, 123)
    expect wrong_seq.ok to be no
    expect wrong_seq.reason to be "no_result"
    set got to SimKpipe.kpipe_table_take_completion(table, opened.read_fd, 90)
    expect got.ok to be yes
    expect got.completion.endpoint to be READ_END
    expect got.completion.data to be [4, 5]
end

test "kpipe-ringbuf: malformed counts and non-finite-like scalar fields stay bounded"
    import SimKpipe
    expect SimKpipe.kp_is_integer(nothing) to be no
    expect SimKpipe.kp_is_integer("12") to be no
    expect SimKpipe.kp_is_integer([1]) to be no
    expect SimKpipe.kp_is_integer(1.5) to be no
    expect SimKpipe.kp_ensure_count(nothing) to be 0
    expect SimKpipe.kp_ensure_count("100") to be 0
    expect SimKpipe.kp_ensure_count([100]) to be 0
    expect SimKpipe.kp_ensure_count(1.5) to be 0
    expect SimKpipe.kp_clamp_positive(1e308, 7) to be 7
    expect SimKpipe.kp_clamp_capacity("4096") to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kp_clamp_table_capacity(1e308) to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect SimKpipe.kp_zero_list(nothing) to be []
    expect SimKpipe.kp_zero_list("4096") to be []
    set malformed_pipe to SimKpipe.kpipe_new(1e308)
    expect malformed_pipe.capacity to be KPIPE_DEFAULT_CAPACITY
    expect length(malformed_pipe.buffer.buffer) to be KPIPE_DEFAULT_CAPACITY
    set malformed_table to SimKpipe.kpipe_table_new(1e308)
    expect malformed_table.capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect SimKpipe.kpipe_read(malformed_pipe, 1e308).count to be 0
end

test "kpipe-ringbuf: malformed completions are rejected without budget bypass"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set cases to [
        "not-a-record",
        {tid: 1, kind: "bogus", data: [], count: 0},
        {tid: 1, kind: READ_END, endpoint: WRITE_END, data: [], count: 0},
        {tid: 1, kind: READ_END, data: "not-list", count: 0},
        {tid: 1, kind: READ_END, data: [1, 300], count: 2},
        {tid: 1, kind: READ_END, data: [1, 2], count: 5},
        {tid: 1, kind: READ_END, data: [], count: -1},
        {tid: 1, kind: READ_END, data: [], count: "zero"},
        {tid: 1, kind: READ_END, data: [], remaining: -1},
        {tid: 1, kind: READ_END, data: [], remaining: "many"},
        {tid: 1, kind: READ_END, data: [], eof: "yes"},
        {tid: 1, kind: READ_END, data: [], signal: -1},
        {tid: 1, kind: READ_END, data: [], signal: "sig"},
        {tid: 1, kind: READ_END, data: [], ok: "yes"},
        {tid: 1, kind: READ_END, data: [], reason: 7},
        {tid: 1, kind: READ_END, data: [], written: -1},
        {tid: 1, kind: READ_END, data: [], seq: "0"}
    ]
    set i to 0
    while i < length(cases)
        set pipe to SimKpipe.kpipe_add_completion(pipe, cases[i])
        set i to i + 1
    end
    expect SimKpipe.kpipe_completion_count(pipe) to be 0
    expect pipe.completions_dropped to be length(cases)
    expect pipe.last_reason to be "bad_completion"

    set budgeted to SimKpipe.kpipe_new(4)
    set budgeted.completion_budget to 2
    set accepted to SimKpipe.kpipe_add_completion(budgeted, {
        tid: 1,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 2],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(accepted) to be 1
    expect accepted.completions[0].endpoint to be READ_END
    expect accepted.completions[0].seq to be 0
    expect accepted.completions[0].remaining to be 0
    expect accepted.completions[0].eof to be no
    expect accepted.completions[0].signal to be 0
    expect accepted.completions[0].written to be 0
    expect accepted.completions[0].reason to be "ok"
    set overflow to SimKpipe.kpipe_add_completion(accepted, {
        tid: 2,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [3],
        count: 1,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(overflow) to be 1
    expect overflow.completions_dropped to be 1
    expect overflow.last_reason to be "resource_limit"
    set malformed to SimKpipe.kpipe_add_completion(overflow, {
        tid: 3,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: "still-not-list",
        count: 1,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(malformed) to be 1
    expect malformed.completions_dropped to be 2
    expect malformed.last_reason to be "bad_data"
    set preloaded to SimKpipe.kpipe_new(4)
    set preloaded.completions to [
        "bad",
        {tid: 9, kind: "bad", data: [], count: 0},
        {tid: 10, kind: READ_END, data: [7], count: 1, remaining: -4, eof: "x", signal: "y"}
    ]
    set cleaned to SimKpipe.kpipe_copy(preloaded)
    expect SimKpipe.kpipe_completion_count(cleaned) to be 0
end

test "kpipe-ringbuf: write_block rejects invalid bytes beyond the writable prefix"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(2)
    set result to SimKpipe.kpipe_write_block(pipe, [1, 2, 300], 5)
    expect result.ok to be no
    expect result.reason to be "bad_byte"
    expect result.written to be 0
    expect result.remaining to be 3
    expect result.blocked to be no
    expect SimKpipe.kpipe_buffered(result.pipe) to be 0
    expect result.pipe.writes to be 0
    expect result.pipe.bytes_written to be 0
    expect result.pipe.blocked_writes to be 0
    expect SimKpipe.kpipe_write_waiters(result.pipe) to be 0
    expect SimKpipe.kpipe_completion_count(result.pipe) to be 0
    expect SimKpipe.kpipe_buffered(pipe) to be 0
    set bad_data to SimKpipe.kpipe_write_block(pipe, "not-bytes", 6)
    expect bad_data.ok to be no
    expect bad_data.reason to be "bad_data"
    expect bad_data.written to be 0
    expect bad_data.remaining to be 0
    expect bad_data.blocked to be no
end

test "kpipe-ringbuf: malformed ring invariants normalize without crashes"
    import SimKpipe
    set ring to {
        kind: "kpipe_ring",
        capacity: 0,
        buffer: [1, "x", 300],
        chunked: yes,
        chunk_size: 0,
        chunks: "bad",
        head: "bad",
        tail: nothing,
        count: -5,
        high_water: "high",
        writes: -1,
        reads: "r",
        bytes_written: -2,
        bytes_read: nothing,
        full_count: -1,
        empty_count: "x",
        read_wraps: -1,
        write_wraps: nothing
    }
    expect SimKpipe.kpipe_ring_capacity(ring) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_count(ring) to be 0
    expect SimKpipe.kpipe_ring_free(ring) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_is_empty(ring) to be yes
    expect SimKpipe.kpipe_ring_is_full(ring) to be no
    expect SimKpipe.kpipe_ring_to_list(ring) to be []
    expect SimKpipe.kp_ring_slot_value(ring, "slot") to be 0
    set peeked to SimKpipe.kpipe_ring_peek(ring, 4)
    expect peeked.ok to be no
    expect peeked.count to be 0
    expect peeked.reason to be "bad_ring"
    set read to SimKpipe.kpipe_ring_read(ring, 4)
    expect read.ok to be no
    expect read.count to be 0
    expect read.reason to be "bad_ring"
    set wrote to SimKpipe.kpipe_ring_write(ring, [7])
    expect wrote.ok to be no
    expect wrote.written to be 0
    expect wrote.reason to be "bad_ring"
    expect SimKpipe.kpipe_ring_clear(ring) to be nothing
    set nil_write to SimKpipe.kpipe_ring_write(nothing, [7])
    expect nil_write.ok to be no
    expect nil_write.written to be 0
    expect nil_write.reason to be "bad_ring"
    expect nil_write.ring to be nothing
    expect SimKpipe.kpipe_ring_read(nothing, 1).reason to be "bad_ring"

    set chunked to SimKpipe.kpipe_ring_new(KPIPE_BUF + 2)
    set chunked.chunks to [[1, 2], "bad"]
    set chunked.head to -4
    set chunked.count to 5
    expect SimKpipe.kp_ring_copy(chunked) to be nothing
    expect SimKpipe.kpipe_ring_write(chunked, [1]).reason to be "bad_ring"
end

test "kpipe-ringbuf: malformed waiter and pipe invariants reject bad entries and normalize safely"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(8)
    set pipe.write_waiters to [
        "bad",
        {tid: "bad", data: [1], written: 0, offset: 0},
        {tid: 70, data: "bad", written: -3, offset: 1e308, count: "many", seq: "bad"},
        {tid: 71, data: [1, 2, 3], written: 99, offset: -5, count: -2, seq: -1},
        {tid: 72, data: [4, 300], written: 1, offset: 0, count: 1, seq: 1}
    ]
    set served to SimKpipe.kpipe_service_writers(pipe)
    expect SimKpipe.kpipe_write_waiters(served) to be 0
    expect SimKpipe.kpipe_buffered(served) to be 0
    expect SimKpipe.kpipe_ring_to_list(served.buffer) to be []
    expect SimKpipe.kpipe_completion_count(served) to be 0

    set valid_pipe to SimKpipe.kpipe_new(8)
    set valid_pipe.write_waiters to [{tid: 73, data: [1, 2, 3], written: 0, offset: 0, count: 3, seq: 0}]
    set valid_served to SimKpipe.kpipe_service_writers(valid_pipe)
    expect SimKpipe.kpipe_write_waiters(valid_served) to be 0
    expect SimKpipe.kpipe_buffered(valid_served) to be 3
    expect SimKpipe.kpipe_completion_count(valid_served) to be 1
    set valid_taken to SimKpipe.kpipe_take_completion(valid_served, 73)
    expect valid_taken.completion.ok to be yes
    expect valid_taken.completion.written to be 3

    set readpipe to SimKpipe.kpipe_new(4)
    set readpipe.read_waiters to [
        "bad",
        {tid: "bad", count: 1},
        {tid: 80, count: 1e308, seq: 1e308}
    ]
    set filled to SimKpipe.kpipe_write(readpipe, [9])
    expect filled.ok to be yes
    expect SimKpipe.kpipe_read_waiters(filled.pipe) to be 0
    expect SimKpipe.kpipe_buffered(filled.pipe) to be 1
    expect SimKpipe.kpipe_completion_count(filled.pipe) to be 0

    set malformed_pipe to {
        kind: "kpipe",
        capacity: 0,
        buffer: "bad",
        read_waiters: "bad",
        write_waiters: "bad",
        completions: "bad",
        queued_budget: -1,
        completion_budget: 1e308
    }
    expect SimKpipe.kpipe_capacity(malformed_pipe) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_buffered(malformed_pipe) to be 0
    expect SimKpipe.kpipe_read_waiters(malformed_pipe) to be 0
    expect SimKpipe.kpipe_write_waiters(malformed_pipe) to be 0
    expect SimKpipe.kpipe_completion_count(malformed_pipe) to be 0
    expect SimKpipe.kpipe_copy(malformed_pipe) to be nothing
    set malformed_probe to SimKpipe.kp_service_readers_owned({read_waiters: nothing})
    expect is_record(malformed_probe) to be yes
    expect malformed_probe.last_reason to be "bad_pipe"
end

test "kpipe-ringbuf: deep nested list copy rejects overflow instead of truncating partially"
    import SimKpipe
    set nested to []
    set i to 0
    while i < 500
        set nested to push([], nested)
        set i to i + 1
    end
    set copied to SimKpipe.kp_list_deep_copy(nested)
    expect is_list(copied) to be yes
    expect copied to be []
    set state to {nodes: 0, truncated: no}
    set rejected to SimKpipe.kp_list_deep_copy_state(nested, 0, state)
    expect rejected to be []

    set exact to 7
    set j to 0
    while j < 20
        set exact to push([], exact)
        set j to j + 1
    end
    set exact_copy to SimKpipe.kp_list_deep_copy(exact)
    expect exact_copy to be exact
    set depth to 0
    set current to exact_copy
    while is_list(current) is yes
        set depth to depth + 1
        set current to current[0]
    end
    expect depth to be 20
    expect current to be 7
    set exact_mutated to SimKpipe.kp_list_set(exact_copy, 0, 99)
    expect exact_mutated[0] to be 99
    expect exact_copy to be exact
    expect exact[0][0] to be exact_copy[0][0]
end

test "kpipe-ringbuf: deep copy handles sibling aliases and node-limit rejection"
    import SimKpipe
    set shared to [1, 2]
    set source to [shared, shared]
    set copied to SimKpipe.kp_list_deep_copy(source)
    expect copied to be [[1, 2], [1, 2]]
    set changed_first to SimKpipe.kp_list_set(copied[0], 0, 9)
    set changed to SimKpipe.kp_list_set(copied, 0, changed_first)
    expect changed to be [[9, 2], [1, 2]]
    expect copied to be [[1, 2], [1, 2]]
    expect shared to be [1, 2]
    expect source to be [[1, 2], [1, 2]]

    set almost to {nodes: KPIPE_MAX_COPY_NODES - 1, truncated: no}
    expect SimKpipe.kp_list_deep_copy_state([1, 2], 0, almost) to be []
    set exact to {nodes: KPIPE_MAX_COPY_NODES - 2, truncated: no}
    expect SimKpipe.kp_list_deep_copy_state([1, 2], 0, exact) to be [1, 2]
    set at_depth_limit to {nodes: 0, truncated: no}
    expect SimKpipe.kp_list_deep_copy_state([[1]], KPIPE_MAX_COPY_DEPTH, at_depth_limit) to be []
    set pre_truncated to {nodes: 0, truncated: yes}
    expect SimKpipe.kp_list_deep_copy_state([1], 0, pre_truncated) to be []
end

test "kpipe-ringbuf: deep copy processes a worst-case 65536-node list linearly"
    import SimKpipe
    set zeros to SimKpipe.kp_zero_list(KPIPE_MAX_COPY_NODES)
    set copied to SimKpipe.kp_list_deep_copy(zeros)
    expect length(copied) to be KPIPE_MAX_COPY_NODES
    expect copied[0] to be 0
    expect copied[KPIPE_MAX_COPY_NODES - 1] to be 0
    set changed to SimKpipe.kp_list_set(copied, 0, 7)
    expect changed[0] to be 7
    expect copied[0] to be 0
    expect zeros[0] to be 0
    set plus_one to chain(zeros, [1])
    expect length(plus_one) to be KPIPE_MAX_COPY_NODES + 1
    expect SimKpipe.kp_list_deep_copy(plus_one) to be []
    set big to SimKpipe.kp_zero_list(32768)
    set aliased to [big, big]
    set state to {nodes: 0, truncated: no}
    expect SimKpipe.kp_list_deep_copy_state(aliased, 0, state) to be []
end

test "kpipe-ringbuf: offsets beyond 65536 are clamped by list length not count cap"
    import SimKpipe
    set zeros to SimKpipe.kp_zero_list(65536)
    set data to chain(zeros, [0, 0, 0, 0, 7, 8, 9])
    expect length(data) to be 65543
    expect SimKpipe.kp_bytes_valid_range(data, 65540, 3) to be yes
    set bad to chain(data, [1])
    expect SimKpipe.kp_bytes_valid_range(bad, 65540, 4) to be yes
    set invalid to chain(data, [300])
    expect SimKpipe.kp_bytes_valid_range(invalid, 65540, 4) to be no
    set ring to SimKpipe.kpipe_ring_new(4)
    set written to SimKpipe.kp_ring_write_at(ring, data, 65540)
    expect written.ok to be yes
    expect written.written to be 3
    expect written.remaining to be 0
    expect SimKpipe.kpipe_ring_to_list(written.ring) to be [7, 8, 9]
end

test "kpipe-ringbuf: malformed tids reject strings, negatives, fractions and booleans"
    import SimKpipe
    set bad_tids to ["1", "-1", -1, 1.5, yes, no, 9007199254740992]
    set i to 0
    while i < length(bad_tids)
        set tid to bad_tids[i]
        expect SimKpipe.kp_is_valid_tid(tid) to be no
        set pipe to SimKpipe.kpipe_new(4)
        set rb to SimKpipe.kpipe_read_block(pipe, 1, tid)
        expect rb.ok to be no
        expect rb.reason to be "bad_tid"
        set wb to SimKpipe.kpipe_write_block(pipe, [1], tid)
        expect wb.ok to be no
        expect wb.reason to be "bad_tid"
        set added to SimKpipe.kpipe_add_completion(pipe, {tid: tid, kind: READ_END, data: [], count: 0})
        expect SimKpipe.kpipe_completion_count(added) to be 0
        expect added.completions_dropped to be 1
        expect added.last_reason to be "bad_tid"
        set i to i + 1
    end
end

test "kpipe-ringbuf: valid fd helper rejects negatives, fractions and overflow"
    import SimKpipe
    expect SimKpipe.kp_is_valid_fd(0) to be yes
    expect SimKpipe.kp_is_valid_fd(KPIPE_FD_MAX) to be yes
    expect SimKpipe.kp_is_valid_fd(-1) to be no
    expect SimKpipe.kp_is_valid_fd(KPIPE_FD_MAX + 1) to be no
    expect SimKpipe.kp_is_valid_fd(1.5) to be no
    expect SimKpipe.kp_is_valid_fd(nothing) to be no
    expect SimKpipe.kp_is_valid_fd("0") to be no
end

test "kpipe-ringbuf: data offset helper rejects negative fractional and out-of-range offsets"
    import SimKpipe
    expect SimKpipe.kp_clamp_data_offset([1, 2, 3], 1) to be 1
    expect SimKpipe.kp_clamp_data_offset([1, 2, 3], -1) to be nothing
    expect SimKpipe.kp_clamp_data_offset([1, 2, 3], 1.5) to be nothing
    expect SimKpipe.kp_clamp_data_offset([1, 2, 3], nothing) to be nothing
    expect SimKpipe.kp_clamp_data_offset([1, 2, 3], 99) to be nothing
    expect SimKpipe.kp_clamp_data_offset([1, 2, 3], 3) to be 3
    expect SimKpipe.kp_clamp_data_offset([], 0) to be 0
    expect SimKpipe.kp_clamp_data_offset(nothing, 0) to be nothing
end

test "kpipe-ringbuf: bytes_valid_chunk rejects out-of-range bytes at chunk edges"
    import SimKpipe
    expect SimKpipe.kp_bytes_valid_chunk([0, 1, 255], 0, 3) to be yes
    expect SimKpipe.kp_bytes_valid_chunk([0, 1, 255], 2, 2) to be yes
    expect SimKpipe.kp_bytes_valid_chunk([0, 300, 255], 1, 2) to be no
    expect SimKpipe.kp_bytes_valid_chunk([0, 1.5, 255], 1, 2) to be no
    expect SimKpipe.kp_bytes_valid_chunk(["x"], 0, 1) to be no
end

test "kpipe-ringbuf: list copy handles non-lists and does not alias"
    import SimKpipe
    expect SimKpipe.kp_list_copy(nothing) to be []
    expect SimKpipe.kp_list_copy("abc") to be []
    set source to [1, 2, 3]
    set copied to SimKpipe.kp_list_copy(source)
    expect copied to be [1, 2, 3]
    set changed to SimKpipe.kp_list_set(copied, 0, 9)
    expect changed to be [9, 2, 3]
    expect source to be [1, 2, 3]
end

test "kpipe-ringbuf: list contains and safe list length handle malformed input"
    import SimKpipe
    expect SimKpipe.kp_list_contains([1, 2, 3], 2) to be yes
    expect SimKpipe.kp_list_contains([1, 2, 3], 4) to be no
    expect SimKpipe.kp_list_contains(nothing, 1) to be no
    expect SimKpipe.kp_list_contains("abc", "a") to be no
    expect SimKpipe.kp_safe_list_len([1, 2]) to be 2
    expect SimKpipe.kp_safe_list_len([]) to be 0
    expect SimKpipe.kp_safe_list_len(nothing) to be 0
    expect SimKpipe.kp_safe_list_len({a: 1}) to be 0
end

test "kpipe-ringbuf: safe scalar helpers fall back on malformed values"
    import SimKpipe
    expect SimKpipe.kp_safe_nonneg(0, 7) to be 0
    expect SimKpipe.kp_safe_nonneg(5, 7) to be 5
    expect SimKpipe.kp_safe_nonneg(-1, 7) to be 7
    expect SimKpipe.kp_safe_nonneg(1.5, 7) to be 7
    expect SimKpipe.kp_safe_nonneg(nothing, 7) to be 7
    expect SimKpipe.kp_safe_bool(yes, no) to be yes
    expect SimKpipe.kp_safe_bool(no, yes) to be no
    expect SimKpipe.kp_safe_bool("yes", no) to be no
    expect SimKpipe.kp_safe_bool(nothing, yes) to be yes
    expect SimKpipe.kp_safe_byte(0) to be 0
    expect SimKpipe.kp_safe_byte(255) to be 255
    expect SimKpipe.kp_safe_byte(42) to be 42
    expect SimKpipe.kp_safe_byte(-1) to be 0
    expect SimKpipe.kp_safe_byte(256) to be 0
    expect SimKpipe.kp_safe_byte(1.5) to be 0
    expect SimKpipe.kp_safe_byte(nothing) to be 0
end

test "kpipe-ringbuf: completion data length tolerates malformed records"
    import SimKpipe
    expect SimKpipe.kp_completion_data_len(nothing) to be 0
    expect SimKpipe.kp_completion_data_len("bad") to be 0
    expect SimKpipe.kp_completion_data_len({tid: 1, data: "bad"}) to be 0
    expect SimKpipe.kp_completion_data_len({tid: 1, data: nothing}) to be 0
    expect SimKpipe.kp_completion_data_len({tid: 1, data: [1, 2, 3]}) to be 3
end

test "kpipe-ringbuf: queued and completion byte accounting ignores malformed entries"
    import SimKpipe
    set pipe to {
        write_waiters: [
            "bad",
            {tid: 1, data: [1, 2, 3]},
            {tid: 2, data: "not-list"},
            {tid: 3, data: [4]}
        ],
        completions: [
            "bad",
            {tid: 4, kind: READ_END, data: [1, 2]},
            {tid: 5, kind: READ_END, data: "bad"},
            {tid: 6, kind: READ_END, data: [3, 4, 5]}
        ]
    }
    expect SimKpipe.kp_pipe_queued_bytes(pipe) to be 4
    expect SimKpipe.kp_pipe_completion_bytes(pipe) to be 5
    expect SimKpipe.kp_pipe_queued_bytes(nothing) to be 0
    expect SimKpipe.kp_pipe_completion_bytes(nothing) to be 0
    expect SimKpipe.kp_pipe_queued_bytes({write_waiters: "bad"}) to be 0
    expect SimKpipe.kp_pipe_completion_bytes({completions: "bad"}) to be 0
end

test "kpipe-ringbuf: pipe budget limits clamp malformed and out-of-range values"
    import SimKpipe
    expect SimKpipe.kp_pipe_queued_limit(nothing) to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect SimKpipe.kp_pipe_queued_limit({queued_budget: -1}) to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect SimKpipe.kp_pipe_queued_limit({queued_budget: KPIPE_MAX_PIPE_QUEUED_BYTES + 1}) to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect SimKpipe.kp_pipe_queued_limit({queued_budget: 1.5}) to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect SimKpipe.kp_pipe_queued_limit({queued_budget: 10}) to be 10
    expect SimKpipe.kp_pipe_completion_limit(nothing) to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect SimKpipe.kp_pipe_completion_limit({completion_budget: -1}) to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect SimKpipe.kp_pipe_completion_limit({completion_budget: KPIPE_MAX_PIPE_COMPLETION_BYTES + 1}) to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect SimKpipe.kp_pipe_completion_limit({completion_budget: "x"}) to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect SimKpipe.kp_pipe_completion_limit({completion_budget: 9}) to be 9
end

test "kpipe-ringbuf: completion fit checks count and byte budget boundaries"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    expect SimKpipe.kp_pipe_completion_fits(pipe, 0) to be yes
    set pipe.completion_budget to 4
    expect SimKpipe.kp_pipe_completion_fits(pipe, 4) to be yes
    expect SimKpipe.kp_pipe_completion_fits(pipe, 5) to be no
    set pipe to SimKpipe.kpipe_add_completion(pipe, {tid: 1, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes, data: [1, 2, 3], count: 3, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0})
    expect SimKpipe.kp_pipe_completion_fits(pipe, 1) to be yes
    expect SimKpipe.kp_pipe_completion_fits(pipe, 2) to be no
    set full to SimKpipe.kpipe_new(4)
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set full.completions to push(full.completions, {tid: c, kind: READ_END, data: [], count: 0})
        set c to c + 1
    end
    expect SimKpipe.kp_pipe_completion_fits(full, 0) to be no
end

test "kpipe-ringbuf: table queued and completion byte totals ignore malformed tables"
    import SimKpipe
    set table to {
        pipes: [
            "bad",
            {write_waiters: [{tid: 1, data: [1, 2]}], completions: [{tid: 2, kind: READ_END, data: [3, 4, 5]}]},
            {write_waiters: [{tid: 3, data: [6, 7, 8]}], completions: []}
        ]
    }
    expect SimKpipe.kp_table_queued_bytes(table) to be 5
    expect SimKpipe.kp_table_completion_bytes(table) to be 3
    expect SimKpipe.kp_table_queued_bytes(nothing) to be 0
    expect SimKpipe.kp_table_completion_bytes(nothing) to be 0
    expect SimKpipe.kp_table_queued_bytes({pipes: "bad"}) to be 0
    expect SimKpipe.kp_table_completion_bytes({pipes: "bad"}) to be 0
end

test "kpipe-ringbuf: deep copy state stops at depth and node limits"
    import SimKpipe
    expect SimKpipe.kp_list_deep_copy_state(nothing, 0, {nodes: 0, truncated: no}) to be []
    set deep to SimKpipe.kp_list_deep_copy_state([1], KPIPE_MAX_COPY_DEPTH + 1, {nodes: 0, truncated: no})
    expect deep to be []
    set capped to SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: KPIPE_MAX_COPY_NODES, truncated: no})
    expect capped to be []
end

test "kpipe-ringbuf: safe ring accessors clamp malformed counts and capacities"
    import SimKpipe
    expect SimKpipe.kp_ring_capacity_safe(nothing) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kp_ring_capacity_safe({capacity: 0}) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kp_ring_capacity_safe({capacity: 7}) to be 7
    expect SimKpipe.kp_ring_count_safe(nothing) to be 0
    expect SimKpipe.kp_ring_count_safe({capacity: 4, count: 99}) to be 4
    expect SimKpipe.kp_ring_count_safe({capacity: 4, count: -1}) to be 0
    expect SimKpipe.kp_ring_count_safe({capacity: 4, count: 1.5}) to be 0
    expect SimKpipe.kp_ring_count_safe({capacity: 4, count: 2}) to be 2
end

test "kpipe-ringbuf: ring normalize fails closed on non-records and corrupt records"
    import SimKpipe
    expect SimKpipe.kp_ring_normalize(nothing) to be nothing
    expect SimKpipe.kp_ring_normalize_full(nothing) to be nothing
    expect SimKpipe.kp_ring_copy(nothing) to be nothing
    expect SimKpipe.kp_ring_normalize({kind: 7, capacity: 4, buffer: "bad", count: 5, high_water: 99, writes: -3, reads: "x"}) to be nothing
    set good to SimKpipe.kpipe_ring_new(4)
    set good.writes to -3
    set good.reads to "x"
    set good.kind to 7
    set repaired to SimKpipe.kp_ring_normalize(good)
    expect repaired.kind to be "kpipe_ring"
    expect repaired.writes to be 0
    expect repaired.reads to be 0
    set missing to {kind: "kpipe_ring", capacity: 4}
    expect SimKpipe.kp_ring_normalize_full(missing) to be nothing
    set bad_head to SimKpipe.kpipe_ring_new(4)
    set bad_head.head to 99
    expect SimKpipe.kp_ring_copy(bad_head) to be nothing
end

test "kpipe-ringbuf: waiter copy rejects malformed entries and preserves canonical fields"
    import SimKpipe
    expect SimKpipe.kp_waiter_copy(nothing) to be nothing
    expect SimKpipe.kp_waiter_copy("bad") to be nothing
    expect SimKpipe.kp_waiter_copy({tid: -1, data: [1]}) to be nothing
    expect SimKpipe.kp_waiter_copy({tid: 5, count: -2, data: [1, 2, 3], offset: 99, seq: -4}) to be nothing
    expect SimKpipe.kp_waiter_copy({tid: 5, count: 2, data: [1, 2, 3], offset: 99, seq: 4}) to be nothing
    set copied to SimKpipe.kp_waiter_copy({tid: 5, count: 2, data: [1, 2, 3], offset: 1, written: 1, seq: 4})
    expect is_record(copied) to be yes
    expect copied.tid to be 5
    expect copied.count to be 2
    expect copied.data to be [1, 2, 3]
    expect copied.offset to be 1
    expect copied.written to be 1
    expect copied.seq to be 4
    expect SimKpipe.kp_waiter_copy({tid: 6, data: "bad", offset: 1}) to be nothing
    expect SimKpipe.kp_waiter_copy({tid: 6, data: [1, 300], offset: 0}) to be nothing
    expect SimKpipe.kp_waiter_copy({tid: 6, data: [1], offset: 0, written: 1}) to be nothing
    set defaulted to SimKpipe.kp_waiter_copy({tid: 7, data: [2], offset: 0, written: 0})
    expect is_record(defaulted) to be yes
    expect defaulted.count to be 0
    expect defaulted.seq to be 0
end

test "kpipe-ringbuf: waiter list copy filters invalid waiters and non-lists"
    import SimKpipe
    expect SimKpipe.kp_waiter_list_copy(nothing) to be []
    set copied to SimKpipe.kp_waiter_list_copy(["bad", {tid: -1}, {tid: 4, data: [1, 2]}, {tid: 9, data: []}])
    expect length(copied) to be 2
    expect copied[0].tid to be 4
    expect copied[1].tid to be 9
end

test "kpipe-ringbuf: completion normalize core rejects bad bytes and copies data"
    import SimKpipe
    set bad to SimKpipe.kp_completion_normalize_core({
        tid: 1,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 300],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }, yes, yes)
    expect bad to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 2, kind: READ_END, data: [1, 2], count: 2}, yes, yes) to be nothing
    set normalized to SimKpipe.kp_completion_normalize_core({
        tid: 2,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 2],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }, yes, yes)
    expect is_record(normalized) to be yes
    expect normalized.endpoint to be READ_END
    expect normalized.seq to be 0
    expect normalized.eof to be no
    expect normalized.data to be [1, 2]
    set source to {
        tid: 3,
        kind: WRITE_END,
        endpoint: WRITE_END,
        seq: 1,
        ok: yes,
        data: [4, 5],
        count: 2,
        written: 2,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }
    set copied to SimKpipe.kp_completion_normalize_core(source, yes, yes)
    expect copied.data to be [4, 5]
    expect source.data to be [4, 5]
end

test "kpipe-ringbuf: completion normalize and copy handle malformed records"
    import SimKpipe
    expect SimKpipe.kp_completion_normalize(nothing) to be nothing
    expect SimKpipe.kp_completion_normalize({tid: -1, kind: READ_END}) to be nothing
    expect SimKpipe.kp_completion_normalize({tid: 1, kind: READ_END, data: [300], count: 1}) to be nothing
    expect SimKpipe.kp_completion_normalize({tid: 2, kind: WRITE_END, data: [7], count: 1, written: 1}) to be nothing
    set normalized to SimKpipe.kp_completion_normalize({
        tid: 2,
        kind: WRITE_END,
        endpoint: WRITE_END,
        seq: 0,
        ok: yes,
        data: [7],
        count: 1,
        written: 1,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect is_record(normalized) to be yes
    expect normalized.kind to be WRITE_END
    expect normalized.endpoint to be WRITE_END
    expect normalized.data to be [7]
    set copied to SimKpipe.kp_completion_copy({
        tid: 3,
        kind: READ_END,
        endpoint: READ_END,
        seq: 4,
        ok: yes,
        data: [8],
        count: 1,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect copied.ok to be yes
    expect copied.seq to be 4
    expect SimKpipe.kp_completion_copy({tid: 4, kind: "bad"}) to be nothing
end

test "kpipe-ringbuf: completion list copy rejects lists with invalid records and handles non-lists"
    import SimKpipe
    expect SimKpipe.kp_completion_list_copy(nothing) to be []
    set good to {
        tid: 2,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1],
        count: 1,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }
    expect SimKpipe.kp_completion_list_copy(["bad", {tid: 1, kind: "bad"}, good]) to be nothing
    expect SimKpipe.kp_completion_list_copy([good, {tid: 3, kind: READ_END, data: [], count: 0}]) to be nothing
    set copied to SimKpipe.kp_completion_list_copy([good])
    expect length(copied) to be 1
    expect copied[0].tid to be 2
    expect copied[0].kind to be READ_END
    expect copied[0].endpoint to be READ_END
end

test "kpipe-ringbuf: tid in use detects waiters and completions and rejects malformed input"
    import SimKpipe
    expect SimKpipe.kp_tid_in_use(nothing, 1) to be no
    expect SimKpipe.kp_tid_in_use(SimKpipe.kpipe_new(4), -1) to be no
    set pipe to SimKpipe.kpipe_new(4)
    expect SimKpipe.kp_tid_in_use(pipe, 7) to be no
    set pipe.read_waiters to [{tid: 7, count: 1}]
    expect SimKpipe.kp_tid_in_use(pipe, 7) to be yes
    set pipe.read_waiters to []
    set pipe.write_waiters to [{tid: 8, data: [1], written: 0, offset: 0}]
    expect SimKpipe.kp_tid_in_use(pipe, 8) to be yes
    set pipe.write_waiters to []
    set pipe.completions to [{tid: 9, kind: READ_END, data: [], count: 0}]
    expect SimKpipe.kp_tid_in_use(pipe, 9) to be yes
end

test "kpipe-ringbuf: table copy treats non-records and malformed pipes safely"
    import SimKpipe
    expect SimKpipe.kp_table_copy(nothing) to be nothing
    expect SimKpipe.kp_table_copy("bad") to be "bad"
    set table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: "bad",
        free_fds: "bad",
        next_fd: 3,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_copy(table) to be nothing
    set table.pipes to []
    set table.free_fds to []
    set pipe to SimKpipe.kpipe_new(4)
    set table.pipes to [pipe]
    set table_copied to SimKpipe.kp_table_copy(table)
    expect is_record(table_copied) to be yes
    set copied_pipe to table_copied.pipes[0]
    set copied_pipe.read_open to no
    expect table.pipes[0].read_open to be yes
    set table_copied.pipes to []
    expect table_copied.pipes to be []
    expect length(table.pipes) to be 1
end

test "kpipe-ringbuf: table normalize rejects malformed descriptors and sanitizes counters and budgets"
    import SimKpipe
    expect SimKpipe.kp_table_normalize(nothing) to be nothing
    set pipe to SimKpipe.kpipe_new_with_fds(4, 2, 3)
    set pipe.queued_budget to 1
    set pipe.completion_budget to 1
    set table to {
        kind: "kpipe_table",
        capacity: 0,
        pipes: [pipe, "bad"],
        free_fds: [-1, 2, 5, 5, 1.5],
        next_fd: 1e308,
        created: -1,
        closed: -2,
        sigpipes: -3
    }
    expect SimKpipe.kp_table_normalize(table) to be nothing
    set bad_pipe_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [pipe],
        free_fds: [],
        next_fd: 4,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize({kind: "kpipe_table", capacity: 4, pipes: "bad", free_fds: []}) to be nothing
    expect SimKpipe.kp_table_normalize({kind: "kpipe_table", capacity: 4, pipes: [pipe], free_fds: "bad"}) to be nothing
    expect SimKpipe.kp_table_normalize({kind: "kpipe_table", capacity: 4, pipes: [pipe, {capacity: 4}], free_fds: []}) to be nothing
    set bad_fds to SimKpipe.kpipe_copy(pipe)
    set bad_fds.read_fd to -1
    set bad_pipe_table.pipes to [bad_fds]
    expect SimKpipe.kp_table_normalize(bad_pipe_table) to be nothing
    set duplicate_fds to SimKpipe.kpipe_new_with_fds(4, 2, 3)
    set duplicate_fds.write_fd to 2
    set bad_pipe_table.pipes to [duplicate_fds]
    expect SimKpipe.kp_table_normalize(bad_pipe_table) to be nothing
    set colliding_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [pipe],
        free_fds: [2],
        next_fd: 4,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(colliding_table) to be nothing
    set duplicate_free to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [pipe],
        free_fds: [5, 5],
        next_fd: 4,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(duplicate_free) to be nothing
    set malformed_free to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [pipe],
        free_fds: [5, "bad"],
        next_fd: 4,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(malformed_free) to be nothing
    set valid_table to {
        kind: "kpipe_table",
        capacity: 0,
        pipes: [pipe],
        free_fds: [5],
        next_fd: 1e308,
        created: -1,
        closed: -2,
        sigpipes: -3
    }
    set normalized to SimKpipe.kp_table_normalize(valid_table)
    expect is_record(normalized) to be yes
    expect normalized.capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect length(normalized.pipes) to be 1
    expect normalized.pipes[0].queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect normalized.pipes[0].completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect normalized.free_fds to be [5]
    expect normalized.next_fd to be 0
    expect normalized.created to be 0
    expect normalized.closed to be 0
    expect normalized.sigpipes to be 0
    set clamped_table to {
        kind: "kpipe_table",
        capacity: 2,
        pipes: [],
        free_fds: [],
        next_fd: KPIPE_FD_MAX + 10,
        created: 0,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(clamped_table).next_fd to be KPIPE_FD_MAX + 1
end

test "kpipe-ringbuf: malformed table completions fail closed and canonical ones stay sealed"
    import SimKpipe
    set bad_completion_pipe to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set bad_completion_pipe.completions to [{
        tid: 31,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 300],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0,
        sealed: yes,
        bytes_ok: yes,
        kp_valid: yes
    }]
    set bad_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [bad_completion_pipe],
        free_fds: [],
        next_fd: 12,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(bad_table) to be nothing
    set bad_taken to SimKpipe.kpipe_table_take_completion(bad_table, 10, 31)
    expect bad_taken.ok to be no
    expect bad_taken.reason to be "bad_table"
    expect bad_taken.completion to be nothing

    set float_completion_pipe to SimKpipe.kpipe_new_with_fds(4, 12, 13)
    set float_completion_pipe.completions to [{
        tid: 32,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 1.5],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }]
    set float_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [float_completion_pipe],
        free_fds: [],
        next_fd: 14,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(float_table) to be nothing
    set float_taken to SimKpipe.kpipe_table_take_completion(float_table, 12, 32)
    expect float_taken.ok to be no
    expect float_taken.reason to be "bad_table"
    expect float_taken.completion to be nothing

    set good_pipe to SimKpipe.kpipe_new_with_fds(4, 14, 15)
    set good_pipe.completions to [{
        tid: 33,
        kind: READ_END,
        endpoint: READ_END,
        seq: 1,
        ok: yes,
        data: [4, 5],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }]
    set good_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [good_pipe],
        free_fds: [],
        next_fd: 16,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    set normalized to SimKpipe.kp_table_normalize(good_table)
    set normalized_comp to normalized.pipes[0].completions[0]
    expect normalized_comp.sealed to be yes
    expect normalized_comp.bytes_ok to be yes
    expect normalized_comp.kp_valid to be yes
    expect normalized_comp.data to be [4, 5]
    set taken to SimKpipe.kpipe_table_take_completion(good_table, 14, 33)
    expect taken.ok to be yes
    expect taken.completion.sealed to be yes
    expect taken.completion.bytes_ok to be yes
    expect taken.completion.kp_valid to be yes
    expect taken.completion.data to be [4, 5]
end

test "kpipe-ringbuf: malformed table waiters are rejected and never bypass queued budgets"
    import SimKpipe
    set waiter_pipe to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set waiter_pipe.read_waiters to [{
        tid: 41,
        count: 2,
        data: [1, 300],
        written: 0,
        offset: 0,
        seq: 0,
        bytes_ok: yes,
        kp_valid: yes
    }]
    set waiter_pipe.write_waiters to [{
        tid: 42,
        count: 2,
        data: [7, 8],
        written: 0,
        offset: 0,
        seq: 1
    }]
    set waiter_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [waiter_pipe],
        free_fds: [],
        next_fd: 12,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    set normalized to SimKpipe.kp_table_normalize(waiter_table)
    expect is_record(normalized) to be yes
    expect SimKpipe.kpipe_read_waiters(normalized.pipes[0]) to be 0
    expect SimKpipe.kpipe_write_waiters(normalized.pipes[0]) to be 1
    expect normalized.pipes[0].write_waiters[0].data to be [7, 8]
    expect SimKpipe.kp_waiter_is_canonical(normalized.pipes[0].write_waiters[0]) to be yes
    expect SimKpipe.kp_pipe_queued_bytes(waiter_pipe) to be 4

    set big to [0]
    set k to 0
    while k < 19
        set big to chain(big, big)
        set k to k + 1
    end
    expect length(big) to be 524288
    set huge_read_pipe to SimKpipe.kpipe_new_with_fds(4, 12, 13)
    set huge_read_pipe.read_waiters to [
        {tid: 51, count: 0, data: big, written: 0, offset: 0, seq: 0},
        {tid: 52, count: 0, data: big, written: 0, offset: 0, seq: 1},
        {tid: 53, count: 0, data: big, written: 0, offset: 0, seq: 2}
    ]
    expect SimKpipe.kp_pipe_queued_bytes(huge_read_pipe) to be KPIPE_MAX_PIPE_QUEUED_BYTES + 524288
    set huge_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [huge_read_pipe],
        free_fds: [],
        next_fd: 14,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(huge_table) to be nothing
    expect SimKpipe.kp_table_refresh_budgets(huge_table) to be nothing
    expect SimKpipe.kpipe_table_take_completion(huge_table, 12, 51).ok to be no
end

test "kpipe-ringbuf: duplicate tids across table waiters completions fail closed"
    import SimKpipe
    set dup_read_write to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set dup_read_write.read_waiters to [{tid: 61, count: 1, data: [], written: 0, offset: 0, seq: 0}]
    set dup_read_write.write_waiters to [{tid: 61, count: 0, data: [1], written: 0, offset: 0, seq: 1}]
    set dup_wc to SimKpipe.kpipe_new_with_fds(4, 12, 13)
    set dup_wc.write_waiters to [{tid: 71, count: 0, data: [1], written: 0, offset: 0, seq: 0}]
    set dup_wc.completions to [{
        tid: 71, kind: READ_END, endpoint: READ_END, seq: 1, ok: yes,
        data: [], count: 0, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0
    }]
    set dup_cc to SimKpipe.kpipe_new_with_fds(4, 14, 15)
    set dup_cc.completions to [
        {tid: 81, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes, data: [], count: 0, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0},
        {tid: 81, kind: READ_END, endpoint: READ_END, seq: 1, ok: yes, data: [], count: 0, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0}
    ]
    set table1 to {kind: "kpipe_table", capacity: 4, pipes: [dup_read_write], free_fds: [], next_fd: 16}
    set table2 to {kind: "kpipe_table", capacity: 4, pipes: [dup_wc], free_fds: [], next_fd: 16}
    set table3 to {kind: "kpipe_table", capacity: 4, pipes: [dup_cc], free_fds: [], next_fd: 16}
    expect SimKpipe.kp_table_normalize(table1) to be nothing
    expect SimKpipe.kp_table_normalize(table2) to be nothing
    expect SimKpipe.kp_table_normalize(table3) to be nothing
    expect SimKpipe.kp_table_refresh_budgets(table1) to be nothing
    expect SimKpipe.kp_table_refresh_budgets(table2) to be nothing
    expect SimKpipe.kp_table_refresh_budgets(table3) to be nothing
end

test "kpipe-ringbuf: table completion budget accepts near cap and rejects aggregate overflow"
    import SimKpipe
    set mb to [0]
    set k to 0
    while k < 20
        set mb to chain(mb, mb)
        set k to k + 1
    end
    expect length(mb) to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    set pipes to []
    set p to 0
    while p < 4
        set pipe to SimKpipe.kpipe_new_with_fds(4, p * 2, p * 2 + 1)
        set pipe.completions to [{
            tid: 900 + p,
            kind: READ_END,
            endpoint: READ_END,
            seq: 0,
            ok: yes,
            data: mb,
            count: KPIPE_MAX_PIPE_COMPLETION_BYTES,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        }]
        set pipes to push(pipes, pipe)
        set p to p + 1
    end
    set full_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: pipes,
        free_fds: [],
        next_fd: 8,
        created: 4,
        closed: 0,
        sigpipes: 0
    }
    set normalized to SimKpipe.kp_table_normalize(full_table)
    expect is_record(normalized) to be yes
    expect SimKpipe.kp_table_completion_bytes(normalized) to be KPIPE_MAX_TABLE_COMPLETION_BYTES
    expect normalized.pipes[0].completion_budget to be 1048576
    expect normalized.pipes[0].completions[0].sealed to be yes
    expect normalized.pipes[0].completions[0].bytes_ok to be yes
    expect normalized.pipes[0].completions[0].kp_valid to be yes

    set extra to SimKpipe.kpipe_new_with_fds(4, 8, 9)
    set extra.completions to [{
        tid: 999, kind: READ_END, endpoint: READ_END, seq: 1, ok: yes,
        data: [1], count: 1, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0
    }]
    set over_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: [pipes[0], pipes[1], pipes[2], pipes[3], extra],
        free_fds: [],
        next_fd: 10,
        created: 5,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(over_table) to be nothing
    expect SimKpipe.kp_table_refresh_budgets(over_table) to be nothing
end

test "kpipe-ringbuf: table used fds collects valid unique descriptors only"
    import SimKpipe
    set table to {
        pipes: [
            "bad",
            {read_fd: -1, write_fd: 4},
            {read_fd: 3, write_fd: 4},
            {read_fd: 3, write_fd: 5}
        ]
    }
    set used to SimKpipe.kp_table_used_fds(table)
    expect used to be [4, 3, 5]
    expect SimKpipe.kp_table_used_fds({pipes: "bad"}) to be []
end

test "kpipe-ringbuf: find available fd skips occupied and reserved and rejects overflow start"
    import SimKpipe
    expect SimKpipe.kp_find_available_fd([0, 1], [2], 0) to be 3
    expect SimKpipe.kp_find_available_fd([], [0], 0) to be 1
    expect SimKpipe.kp_find_available_fd([], [], -5) to be 0
    expect SimKpipe.kp_find_available_fd([], [], "bad") to be 0
    expect SimKpipe.kp_find_available_fd([], [], KPIPE_FD_MAX + 1) to be KPIPE_FD_INVALID
    expect SimKpipe.kp_find_available_fd([], [KPIPE_FD_MAX], KPIPE_FD_MAX) to be KPIPE_FD_INVALID
end

test "kpipe-ringbuf: table prepare pipe subtracts other pipes and clamps budgets"
    import SimKpipe
    set block to SimKpipe.kp_zero_list(KPIPE_MAX_COUNT)
    set big to []
    set k to 0
    while k < 48
        set big to chain(big, block)
        set k to k + 1
    end
    set big to push(big, 0)
    expect length(big) to be KPIPE_MAX_TABLE_QUEUED_BYTES - KPIPE_MAX_PIPE_QUEUED_BYTES + 1
    set other to SimKpipe.kpipe_new_with_fds(4, 0, 1)
    set other.write_waiters to [{tid: 1, data: big, offset: 0}]
    set other.completions to [{tid: 2, kind: READ_END, data: big, count: 1}]
    set target to SimKpipe.kpipe_new_with_fds(4, 2, 3)
    set table to {pipes: [other, target]}
    set prepared to SimKpipe.kp_table_prepare_pipe(table, 1, target)
    expect prepared.queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES - 1
    expect prepared.completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES - 1
    expect target.queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
    set self_prepared to SimKpipe.kp_table_prepare_pipe(table, 0, other)
    expect self_prepared.queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect self_prepared.completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    set small to SimKpipe.kpipe_new_with_fds(4, 4, 5)
    set small.write_waiters to [{tid: 3, data: [1, 2, 3], offset: 0}]
    set small_table to {pipes: [small, target]}
    expect SimKpipe.kp_table_prepare_pipe(small_table, 1, target).queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
end

test "kpipe-ringbuf: public reset pipe budgets rejects live and aliased pipes without mutation"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.queued_budget to 5
    set pipe.completion_budget to 6
    set alias to pipe
    expect SimKpipe.kp_pipe_reset_budgets(pipe) to be nothing
    expect SimKpipe.kp_pipe_reset_budgets(nothing) to be nothing
    expect pipe.queued_budget to be 5
    expect pipe.completion_budget to be 6
    expect alias.queued_budget to be 5
    expect alias.completion_budget to be 6
end

test "kpipe-ringbuf: table reap keeps pipes with queued completions and frees reclaimed fds"
    import SimKpipe
    set ready to SimKpipe.kpipe_new_with_fds(4, 0, 1)
    set ready.read_open to no
    set ready.write_open to no
    set ready.closed to yes
    set pending to SimKpipe.kpipe_new_with_fds(4, 4, 5)
    set pending.read_open to no
    set pending.write_open to no
    set pending.closed to yes
    set pending.completions to [{
        tid: 1,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }]
    set active to SimKpipe.kpipe_new_with_fds(4, 6, 7)
    set table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [ready, pending, active],
        free_fds: [],
        next_fd: 8,
        created: 3,
        closed: 2,
        sigpipes: 0
    }
    set reaped to SimKpipe.kp_table_reap(table)
    expect SimKpipe.kpipe_table_count(reaped) to be 2
    expect reaped.free_fds to be [0, 1]
    expect SimKpipe.kpipe_table_lookup(reaped, 4).reason to be "bad_fd"
    expect SimKpipe.kpipe_table_lookup(reaped, 6).ok to be yes
end

test "kpipe-ringbuf: sequence helper rejects negative non-integer and overflow values"
    import SimKpipe
    expect SimKpipe.kp_seq_next({next_seq: 5}) to be 5
    expect SimKpipe.kp_seq_next({next_seq: 0}) to be 0
    expect SimKpipe.kp_seq_next({next_seq: -1}) to be nothing
    expect SimKpipe.kp_seq_next({next_seq: 1.5}) to be nothing
    expect SimKpipe.kp_seq_next({next_seq: nothing}) to be nothing
    expect SimKpipe.kp_seq_next({next_seq: KPIPE_MAX_SAFE_INTEGER}) to be nothing
    expect SimKpipe.kp_seq_next({next_seq: KPIPE_MAX_SAFE_INTEGER + 1}) to be nothing
    expect SimKpipe.kp_seq_next(nothing) to be nothing
    expect SimKpipe.kp_seq_next({}) to be nothing
end

test "kpipe-ringbuf: table find fd resolves closed endpoints and rejects invalid descriptors"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set closed to SimKpipe.kpipe_table_close(opened.table, opened.read_fd)
    expect SimKpipe.kpipe_table_lookup(closed.table, opened.read_fd).reason to be "bad_fd"
    set found to SimKpipe.kpipe_table_find_fd(closed.table, opened.read_fd)
    expect found.ok to be yes
    expect found.endpoint to be READ_END
    expect found.pipe.read_open to be no
    expect SimKpipe.kpipe_table_find_fd(closed.table, 99).reason to be "bad_fd"
    expect SimKpipe.kpipe_table_find_fd(closed.table, -1).reason to be "bad_fd"
end

test "kpipe-ringbuf: snapshots isolate nested payload and ring chunk lists"
    import SimKpipe
    set full to SimKpipe.kpipe_new(2)
    set filled to SimKpipe.kpipe_write(full, [1, 2])
    set blocked to SimKpipe.kpipe_write_block(filled.pipe, [7, 8, 9], 15)
    expect blocked.blocked to be yes
    set waiter_snap to SimKpipe.kp_waiter_copy(blocked.pipe.write_waiters[0])
    set waiter_snap.data to SimKpipe.kp_list_set(waiter_snap.data, 0, 255)
    expect blocked.pipe.write_waiters[0].data to be [7, 8, 9]
    expect waiter_snap.data to be [255, 8, 9]

    set cpipe to SimKpipe.kpipe_add_completion(SimKpipe.kpipe_new(4), {
        tid: 16,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 2, 3],
        count: 3,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    set completion_snap to SimKpipe.kp_completion_copy(cpipe.completions[0])
    set completion_snap.data to SimKpipe.kp_list_set(completion_snap.data, 1, 99)
    expect cpipe.completions[0].data to be [1, 2, 3]
    expect completion_snap.data to be [1, 99, 3]

    set ring to SimKpipe.kpipe_ring_new(KPIPE_BUF + 2)
    set written to SimKpipe.kpipe_ring_write(ring, [5, 6, 7])
    set ring_snap to SimKpipe.kp_ring_copy(written.ring)
    set tampered_chunk to SimKpipe.kp_list_set(ring_snap.chunks[0], 0, 200)
    set ring_snap.chunks to SimKpipe.kp_list_set(ring_snap.chunks, 0, tampered_chunk)
    set ring_snap.buffer to SimKpipe.kp_list_set(ring_snap.buffer, 0, 201)
    expect written.ring.chunks[0][0] to be 5
    expect ring_snap.chunks[0][0] to be 200
    expect ring_snap.buffer[0] to be 201
end

test "kpipe-ringbuf: duplicate tids are rejected fail closed across copies and service paths"
    import SimKpipe
    set stale_completion to {
        tid: 71, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
        data: [], count: 0, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0
    }
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.write_waiters to [{tid: 71, data: [4, 5], written: 0, offset: 0, seq: 0, count: 2}]
    set pipe.completions to [stale_completion]
    expect SimKpipe.kpipe_copy(pipe) to be nothing
    expect SimKpipe.kpipe_service_writers(pipe) to be nothing

    set dup_waiters to SimKpipe.kpipe_new(4)
    set dup_waiters.write_waiters to [
        {tid: 81, data: [4], written: 0, offset: 0, seq: 0, count: 1},
        {tid: 81, data: [5], written: 0, offset: 0, seq: 0, count: 1}
    ]
    expect SimKpipe.kpipe_copy(dup_waiters) to be nothing
    expect SimKpipe.kpipe_service_writers(dup_waiters) to be nothing

    set dup_completions to SimKpipe.kpipe_new(4)
    set dup_completions.completions to [stale_completion, stale_completion]
    expect SimKpipe.kpipe_copy(dup_completions) to be nothing

    set rpipe to SimKpipe.kpipe_new(4)
    set rfilled to SimKpipe.kpipe_write(rpipe, [8, 9])
    set rpipe to rfilled.pipe
    set rpipe.read_waiters to [{tid: 72, count: 2, seq: 1, data: [], written: 0, offset: 0}]
    set rpipe.completions to [{
        tid: 72, kind: WRITE_END, endpoint: WRITE_END, seq: 0, ok: yes,
        data: [], count: 0, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0
    }]
    expect SimKpipe.kpipe_copy(rpipe) to be nothing
    expect SimKpipe.kpipe_service_readers(rpipe) to be nothing

    set cpipe to SimKpipe.kpipe_new(4)
    set cpipe.read_open to no
    set cpipe.read_waiters to [{tid: 73, count: 1, seq: 0, data: [], written: 0, offset: 0}]
    set cpipe.completions to [{
        tid: 73, kind: WRITE_END, endpoint: WRITE_END, seq: 0, ok: yes,
        data: [], count: 0, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0
    }]
    expect SimKpipe.kpipe_copy(cpipe) to be nothing
    expect SimKpipe.kpipe_service_closed(cpipe) to be nothing
end

test "kpipe-ringbuf: oversized payloads are rejected before byte scanning"
    import SimKpipe
    set huge_base to [0]
    set k to 0
    while k < 20
        set huge_base to chain(huge_base, huge_base)
        set k to k + 1
    end
    set huge to chain(huge_base, [300])
    expect length(huge) to be KPIPE_MAX_WAITER_BYTES + 1
    set pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(pipe, [1, 2, 3, 4])
    set rejected to SimKpipe.kpipe_write_block(filled.pipe, huge, 90)
    expect rejected.ok to be no
    expect rejected.blocked to be no
    expect rejected.written to be 0
    expect rejected.remaining to be KPIPE_MAX_WAITER_BYTES + 1
    expect rejected.reason to be "resource_limit"
    expect SimKpipe.kpipe_write_waiters(rejected.pipe) to be 0

    set cpipe to SimKpipe.kpipe_new(4)
    set cpipe.completion_budget to 8
    set over to SimKpipe.kpipe_add_completion(cpipe, {
        tid: 91,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: chain(SimKpipe.kp_zero_list(9), [300]),
        count: 10,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(over) to be 0
    expect over.completions_dropped to be 1
    expect over.last_reason to be "resource_limit"
end

test "kpipe-ringbuf: counters saturate at the safe integer maximum"
    import SimKpipe
    expect SimKpipe.kp_safe_saturating_add(KPIPE_MAX_SAFE_INTEGER, 1) to be KPIPE_MAX_SAFE_INTEGER
    expect SimKpipe.kp_safe_saturating_add(KPIPE_MAX_SAFE_INTEGER - 2, 5) to be KPIPE_MAX_SAFE_INTEGER
    expect SimKpipe.kp_safe_saturating_add(-5, 3) to be 3
    expect SimKpipe.kp_safe_saturating_add("bad", 4) to be 4

    set ring to SimKpipe.kpipe_ring_new(2)
    set ring.writes to KPIPE_MAX_SAFE_INTEGER
    set ring.reads to KPIPE_MAX_SAFE_INTEGER
    set ring.bytes_written to KPIPE_MAX_SAFE_INTEGER
    set ring.bytes_read to KPIPE_MAX_SAFE_INTEGER
    set ring.full_count to KPIPE_MAX_SAFE_INTEGER
    set ring.empty_count to KPIPE_MAX_SAFE_INTEGER
    set ring.read_wraps to KPIPE_MAX_SAFE_INTEGER
    set ring.write_wraps to KPIPE_MAX_SAFE_INTEGER
    set written to SimKpipe.kpipe_ring_write(ring, [1, 2])
    expect written.ok to be yes
    expect written.ring.writes to be KPIPE_MAX_SAFE_INTEGER
    expect written.ring.bytes_written to be KPIPE_MAX_SAFE_INTEGER
    expect written.ring.full_count to be KPIPE_MAX_SAFE_INTEGER
    expect written.ring.write_wraps to be KPIPE_MAX_SAFE_INTEGER
    set read to SimKpipe.kpipe_ring_read(written.ring, 2)
    expect read.count to be 2
    expect read.ring.reads to be KPIPE_MAX_SAFE_INTEGER
    expect read.ring.bytes_read to be KPIPE_MAX_SAFE_INTEGER
    expect read.ring.read_wraps to be KPIPE_MAX_SAFE_INTEGER
    set empty_read to SimKpipe.kpipe_ring_read(read.ring, 1)
    expect empty_read.count to be 0
    expect empty_read.ring.empty_count to be KPIPE_MAX_SAFE_INTEGER
    set copied to SimKpipe.kp_ring_copy(empty_read.ring)
    expect copied.writes to be KPIPE_MAX_SAFE_INTEGER
    expect copied.bytes_read to be KPIPE_MAX_SAFE_INTEGER
    expect copied.empty_count to be KPIPE_MAX_SAFE_INTEGER

    set pipe to SimKpipe.kpipe_new(4)
    set pipe.writes to KPIPE_MAX_SAFE_INTEGER
    set pipe.reads to KPIPE_MAX_SAFE_INTEGER
    set pipe.bytes_written to KPIPE_MAX_SAFE_INTEGER
    set pipe.bytes_read to KPIPE_MAX_SAFE_INTEGER
    set pipe.atomic_writes to KPIPE_MAX_SAFE_INTEGER
    set pipe.partial_writes to KPIPE_MAX_SAFE_INTEGER
    set pipe.completions_dropped to KPIPE_MAX_SAFE_INTEGER
    set piped_write to SimKpipe.kpipe_write(pipe, [1, 2])
    expect piped_write.pipe.writes to be KPIPE_MAX_SAFE_INTEGER
    expect piped_write.pipe.bytes_written to be KPIPE_MAX_SAFE_INTEGER
    expect piped_write.pipe.atomic_writes to be KPIPE_MAX_SAFE_INTEGER
    set piped_read to SimKpipe.kpipe_read(piped_write.pipe, 2)
    expect piped_read.pipe.reads to be KPIPE_MAX_SAFE_INTEGER
    expect piped_read.pipe.bytes_read to be KPIPE_MAX_SAFE_INTEGER
    set dropped to SimKpipe.kpipe_add_completion(piped_read.pipe, "bad")
    expect dropped.completions_dropped to be KPIPE_MAX_SAFE_INTEGER

    set table to SimKpipe.kpipe_table_new(2)
    set table.created to KPIPE_MAX_SAFE_INTEGER
    set table.closed to KPIPE_MAX_SAFE_INTEGER
    set table.sigpipes to KPIPE_MAX_SAFE_INTEGER
    set opened to SimKpipe.kpipe_table_open(table, 4)
    expect opened.ok to be yes
    expect opened.table.created to be KPIPE_MAX_SAFE_INTEGER
end

test "kpipe-ringbuf: inconsistent completion metadata is rejected"
    import SimKpipe
    set cases to [
        {tid: 1, kind: READ_END, data: [1, 2], count: 1},
        {tid: 1, kind: READ_END, data: [1], count: 1, written: 1},
        {tid: 1, kind: READ_END, data: [], count: 0, remaining: KPIPE_MAX_CAPACITY + 1},
        {tid: 1, kind: READ_END, data: [], count: 0, signal: SIGPIPE},
        {tid: 1, kind: WRITE_END, data: [1, 2], count: 2, written: 3},
        {tid: 1, kind: WRITE_END, data: [], count: 0, written: KPIPE_MAX_WAITER_BYTES + 1},
        {tid: 1, kind: WRITE_END, data: [], count: 0, remaining: KPIPE_MAX_WAITER_BYTES + 1},
        {tid: 1, kind: WRITE_END, data: [], count: 0, signal: 9}
    ]
    set pipe to SimKpipe.kpipe_new(4)
    set i to 0
    while i < length(cases)
        set before to pipe.completions_dropped
        set pipe to SimKpipe.kpipe_add_completion(pipe, cases[i])
        expect pipe.completions_dropped to be before + 1
        expect SimKpipe.kpipe_completion_count(pipe) to be 0
        set i to i + 1
    end
    expect pipe.last_reason to be "bad_completion"

    set accepted to SimKpipe.kpipe_add_completion(SimKpipe.kpipe_new(4), {
        tid: 2,
        kind: WRITE_END,
        endpoint: WRITE_END,
        seq: 0,
        ok: no,
        data: [1, 2],
        count: 2,
        written: 2,
        remaining: 0,
        eof: no,
        reason: "broken_pipe",
        signal: SIGPIPE
    })
    expect SimKpipe.kpipe_completion_count(accepted) to be 1
    expect accepted.completions[0].ok to be no
    expect accepted.completions[0].reason to be "broken_pipe"
    expect accepted.completions[0].signal to be SIGPIPE
    expect accepted.completions[0].written to be 2
    set bounded to SimKpipe.kpipe_add_completion(SimKpipe.kpipe_new(4), {
        tid: 3,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: KPIPE_MAX_CAPACITY,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(bounded) to be 1

    set preloaded to SimKpipe.kpipe_new(4)
    set preloaded.completions to [
        {tid: 10, kind: READ_END, data: [1, 2], count: 1},
        {tid: 11, kind: WRITE_END, data: [1, 2], count: 2, written: 3},
        {tid: 12, kind: READ_END, data: [], count: 0, remaining: KPIPE_MAX_CAPACITY + 1},
        {tid: 13, kind: WRITE_END, data: [], count: 0, signal: 7},
        {tid: 14, kind: READ_END, data: [3], count: 1}
    ]
    expect SimKpipe.kpipe_copy(preloaded) to be nothing
end

test "kpipe-ringbuf: queued readers are not starved by direct reads"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set comps to []
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set comps to push(comps, {
            tid: 1000 + c,
            kind: READ_END,
            endpoint: READ_END,
            seq: c,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set c to c + 1
    end
    set pipe.completions to comps
    expect SimKpipe.kpipe_completion_count(pipe) to be KPIPE_MAX_COMPLETIONS
    set waiting to SimKpipe.kpipe_read_block(pipe, 1, 777)
    expect waiting.ok to be no
    expect waiting.blocked to be yes
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 1
    set filled to SimKpipe.kpipe_write(pipe, [42])
    expect filled.ok to be yes
    expect filled.written to be 1
    expect SimKpipe.kpipe_buffered(filled.pipe) to be 1
    expect SimKpipe.kpipe_read_waiters(filled.pipe) to be 1
    set direct to SimKpipe.kpipe_read(filled.pipe, 1)
    expect direct.ok to be no
    expect direct.blocked to be yes
    expect direct.reason to be "would_block"
    expect direct.data to be []
    expect SimKpipe.kpipe_buffered(direct.pipe) to be 1
    expect SimKpipe.kpipe_read_waiters(direct.pipe) to be 1
    set taken to SimKpipe.kpipe_take_completion(direct.pipe, 1000)
    expect taken.ok to be yes
    set serviced to taken.pipe
    expect SimKpipe.kpipe_buffered(serviced) to be 0
    expect SimKpipe.kpipe_read_waiters(serviced) to be 0
    set got to SimKpipe.kpipe_take_completion(serviced, 777)
    expect got.ok to be yes
    expect got.completion.kind to be READ_END
    expect got.completion.data to be [42]
    expect got.completion.count to be 1
end

test "kpipe-ringbuf: public pipe and table APIs tolerate nil and non-record inputs"
    import SimKpipe
    expect SimKpipe.kpipe_is_empty(nothing) to be yes
    expect SimKpipe.kpipe_is_full(nothing) to be no
    expect SimKpipe.kpipe_is_empty("bad") to be yes
    expect SimKpipe.kpipe_is_full(7) to be no
    set stats to SimKpipe.kpipe_stats(nothing)
    expect stats.buffered to be 0
    expect stats.capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_stats("bad").completions to be 0
    set added to SimKpipe.kpipe_add_completion(nothing, {tid: 1, kind: READ_END, data: [], count: 0})
    expect is_record(added) to be yes
    expect added.completions_dropped to be 1
    expect added.last_reason to be "bad_pipe"
    set wr to SimKpipe.kpipe_write(nothing, [1, 2])
    expect wr.ok to be no
    expect wr.reason to be "bad_pipe"
    expect wr.remaining to be 2
    set rd to SimKpipe.kpipe_read(nothing, 2)
    expect rd.ok to be no
    expect rd.reason to be "bad_pipe"
    expect rd.count to be 0
    set wb to SimKpipe.kpipe_write_block("bad", [3], 5)
    expect wb.ok to be no
    expect wb.reason to be "bad_pipe"
    set rb to SimKpipe.kpipe_read_block("bad", 1, 5)
    expect rb.ok to be no
    expect rb.reason to be "bad_pipe"
    set tc to SimKpipe.kpipe_take_completion(nothing, 1)
    expect tc.ok to be no
    expect tc.reason to be "bad_pipe"
    expect SimKpipe.kpipe_close_read(nothing).ok to be no
    expect SimKpipe.kpipe_close_write(7).reason to be "bad_pipe"
    expect SimKpipe.kpipe_service_readers(nothing) to be nothing
    expect SimKpipe.kpipe_service_writers(nothing) to be nothing
    expect SimKpipe.kpipe_service_closed(nothing) to be nothing
    expect SimKpipe.kp_seq_next(nothing) to be nothing
    expect SimKpipe.kp_pipe_completion_fits(nothing, 0) to be no
    expect SimKpipe.kp_table_prepare_pipe(nothing, 0, nothing) to be nothing

    expect SimKpipe.kpipe_table_lookup(nothing, 0).reason to be "bad_table"
    expect SimKpipe.kpipe_table_find_fd(7, 0).reason to be "bad_table"
    expect SimKpipe.kpipe_table_open(nothing, 4).reason to be "bad_table"
    expect SimKpipe.kpipe_table_write(nothing, 0, [1]).reason to be "bad_table"
    expect SimKpipe.kpipe_table_write_block(nothing, 0, [1], 2).reason to be "bad_table"
    expect SimKpipe.kpipe_table_read(nothing, 0, 1).reason to be "bad_table"
    expect SimKpipe.kpipe_table_read_block(nothing, 0, 1, 2).reason to be "bad_table"
    expect SimKpipe.kpipe_table_close(nothing, 0).reason to be "bad_table"
    expect SimKpipe.kpipe_table_take_completion(nothing, 0, 1).reason to be "bad_table"
    expect SimKpipe.kpipe_table_stats(nothing).pipes to be 0
    expect SimKpipe.kp_table_used_fds(nothing) to be []
    expect SimKpipe.kpipe_table_reap(nothing) to be nothing
end

test "kpipe-ringbuf: ring slot accessor rejects fractional negative and non-finite slots"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write(ring, [10, 20, 30, 40])
    set ring to wrote.ring
    expect SimKpipe.kp_ring_slot_value(ring, 0) to be 10
    expect SimKpipe.kp_ring_slot_value(ring, 3) to be 40
    expect SimKpipe.kp_ring_slot_value(ring, 1.5) to be 0
    expect SimKpipe.kp_ring_slot_value(ring, -1) to be 0
    expect SimKpipe.kp_ring_slot_value(ring, 1e308) to be 0
    expect SimKpipe.kp_ring_slot_value(ring, 0 - 1e308) to be 0
    expect SimKpipe.kp_ring_slot_value(ring, nothing) to be 0
    expect SimKpipe.kp_ring_slot_value(ring, yes) to be 0
    set chunked to SimKpipe.kpipe_ring_new(KPIPE_BUF + 2)
    set chunk_wrote to SimKpipe.kpipe_ring_write(chunked, [7, 8, 9])
    set chunked to chunk_wrote.ring
    expect SimKpipe.kp_ring_slot_value(chunked, 0) to be 7
    expect SimKpipe.kp_ring_slot_value(chunked, 0 - 2) to be 0
    expect SimKpipe.kp_ring_slot_value(chunked, 2.5) to be 0
    expect SimKpipe.kp_ring_slot_value(chunked, 1e308) to be 0
end

test "kpipe-ringbuf: preloaded over-cap waiter completion and table lists fail closed"
    import SimKpipe
    set waiters to []
    set i to 0
    while i < KPIPE_MAX_WAITERS + 20
        set waiters to push(waiters, {
            tid: i,
            count: 1,
            data: [],
            written: 0,
            offset: 0,
            seq: i
        })
        set i to i + 1
    end
    expect SimKpipe.kp_waiter_list_normalize(waiters).ok to be no
    expect length(SimKpipe.kp_waiter_list_normalize(waiters).waiters) to be 0
    expect SimKpipe.kp_waiter_list_copy(waiters) to be nothing
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.read_waiters to waiters
    expect SimKpipe.kpipe_copy(pipe) to be nothing
    expect SimKpipe.kp_table_normalize({
        kind: "kpipe_table",
        capacity: 4,
        pipes: [pipe],
        free_fds: [],
        next_fd: 0,
        created: 1,
        closed: 0,
        sigpipes: 0
    }) to be nothing

    set comps to []
    set i to 0
    while i < KPIPE_MAX_COMPLETIONS + 20
        set comps to push(comps, {
            tid: i,
            kind: READ_END,
            endpoint: READ_END,
            seq: i,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set i to i + 1
    end
    expect SimKpipe.kp_completion_list_copy(comps) to be nothing
    set cpipe to SimKpipe.kpipe_new(4)
    set cpipe.completions to comps
    expect SimKpipe.kpipe_copy(cpipe) to be nothing

    set pipes to []
    set i to 0
    while i < KPIPE_MAX_PIPES + 10
        set pipes to push(pipes, SimKpipe.kpipe_new_with_fds(4, i * 2, i * 2 + 1))
        set i to i + 1
    end
    set table to {
        kind: "kpipe_table",
        capacity: 1000,
        pipes: pipes,
        free_fds: [],
        next_fd: 0,
        created: length(pipes),
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(table) to be nothing
    set small to SimKpipe.kpipe_table_new(4)
    set small.pipes to pipes
    expect SimKpipe.kp_table_normalize(small) to be nothing
    set many_free to SimKpipe.kpipe_table_new(4)
    set fds to []
    set i to 0
    while i < KPIPE_MAX_PIPES * 4
        set fds to push(fds, 1000 + i)
        set i to i + 1
    end
    set many_free.free_fds to fds
    expect SimKpipe.kp_table_normalize(many_free) to be nothing
    set exact_free to SimKpipe.kpipe_table_new(4)
    set exact_fds to []
    set i to 0
    while i < KPIPE_MAX_PIPES * 2
        set exact_fds to push(exact_fds, 1000 + i)
        set i to i + 1
    end
    set exact_free.free_fds to exact_fds
    set free_norm to SimKpipe.kp_table_normalize(exact_free)
    expect length(free_norm.free_fds) to be KPIPE_MAX_PIPES * 2
    expect free_norm.free_fds[0] to be 1000
end

test "kpipe-ringbuf: colliding and self-colliding descriptors fail closed during normalization"
    import SimKpipe
    set first to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set dup_read to SimKpipe.kpipe_new_with_fds(4, 2, 12)
    set dup_read.read_fd to 10
    set dup_write to SimKpipe.kpipe_new_with_fds(4, 13, 3)
    set dup_write.write_fd to 11
    set self_collide to SimKpipe.kpipe_new_with_fds(4, 14, 3)
    set self_collide.write_fd to 14
    set second to SimKpipe.kpipe_new_with_fds(4, 15, 16)
    set dup_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: [first, dup_read],
        free_fds: [],
        next_fd: 17,
        created: 2,
        closed: 0,
        sigpipes: 0
    }
    set dup_write_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: [first, dup_write],
        free_fds: [],
        next_fd: 17,
        created: 2,
        closed: 0,
        sigpipes: 0
    }
    set self_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: [self_collide],
        free_fds: [],
        next_fd: 17,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_normalize(dup_table) to be nothing
    expect SimKpipe.kp_table_normalize(dup_write_table) to be nothing
    expect SimKpipe.kp_table_normalize(self_table) to be nothing
    expect SimKpipe.kp_table_copy(dup_table) to be nothing
    set table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: [first, second],
        free_fds: [],
        next_fd: 17,
        created: 2,
        closed: 0,
        sigpipes: 0
    }
    set normalized to SimKpipe.kp_table_normalize(table)
    expect length(normalized.pipes) to be 2
    expect SimKpipe.kpipe_table_lookup(normalized, 10).ok to be yes
    expect SimKpipe.kpipe_table_lookup(normalized, 10).index to be 0
    expect SimKpipe.kpipe_table_lookup(normalized, 11).ok to be yes
    expect SimKpipe.kpipe_table_lookup(normalized, 15).ok to be yes
    expect SimKpipe.kpipe_table_lookup(normalized, 16).ok to be yes
end

test "kpipe-ringbuf: canonical waiter and completion byte validation rejects malformed data"
    import SimKpipe
    set bad_waiter to {
        tid: 1,
        count: 1,
        data: [1, 300],
        written: 0,
        offset: 0,
        seq: 0
    }
    expect SimKpipe.kp_waiter_is_canonical(bad_waiter) to be no
    set good_waiter to {
        tid: 2,
        count: 2,
        data: [1, 2],
        written: 0,
        offset: 0,
        seq: 0
    }
    expect SimKpipe.kp_waiter_is_canonical(good_waiter) to be yes
    set bad_completion to {
        tid: 3,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 1.5],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }
    expect SimKpipe.kp_completion_is_canonical(bad_completion) to be no
    set good_completion to {
        tid: 4,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 2],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }
    expect SimKpipe.kp_completion_is_canonical(good_completion) to be yes
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.completions to [bad_completion, good_completion]
    expect SimKpipe.kpipe_copy(pipe) to be nothing
    expect SimKpipe.kp_completion_list_copy([bad_completion, good_completion]) to be nothing
    set copied to SimKpipe.kp_completion_list_copy([good_completion])
    expect length(copied) to be 1
    expect copied[0].tid to be 4
end

test "kpipe-ringbuf: randomized ring operations match reference wrap model"
    import SimKpipe
    set cap to 7
    set ring to SimKpipe.kpipe_ring_new(cap)
    set ref to []
    set ref_head to 0
    set ref_tail to 0
    set seed to 12345
    set step to 0
    while step < 400
        set seed to (seed * 48271) mod 2147483647
        set op to seed mod 3
        if op is 0 then
            set n to (seed mod 5) + 1
            set data to []
            set j to 0
            while j < n
                set seed to (seed * 48271) mod 2147483647
                set data to push(data, seed mod 256)
                set j to j + 1
            end
            set free to cap - length(ref)
            set expected_written to n
            if expected_written > free then
                set expected_written to free
            end
            set wrote to SimKpipe.kpipe_ring_write(ring, data)
            expect wrote.written to be expected_written
            expect wrote.remaining to be n - expected_written
            if expected_written is 0 then
                expect wrote.ok to be no
            else
                expect wrote.ok to be yes
                set ref to chain(ref, take(data, expected_written))
                set ref_tail to (ref_tail + expected_written) mod cap
            end
            set ring to wrote.ring
        else
            set want to seed mod 6
            set expected_take to want
            if expected_take > length(ref) then
                set expected_take to length(ref)
            end
            set read to SimKpipe.kpipe_ring_read(ring, want)
            expect read.count to be expected_take
            expect read.data to be take(ref, expected_take)
            expect read.remaining to be length(ref) - expected_take
            if expected_take > 0 then
                set ref to skip(ref, expected_take)
                set ref_head to (ref_head + expected_take) mod cap
            end
            set ring to read.ring
        end
        expect SimKpipe.kpipe_ring_count(ring) to be length(ref)
        expect SimKpipe.kpipe_ring_to_list(ring) to be ref
        expect ring.head to be ref_head
        expect ring.tail to be ref_tail
        if length(ref) > 0 then
            expect SimKpipe.kpipe_ring_peek(ring, length(ref)).data to be ref
        end
        set step to step + 1
    end
end

test "kpipe-ringbuf: sorted membership and bounded fd set helpers sanitize malformed inputs"
    import SimKpipe
    expect SimKpipe.kp_sorted_contains(nothing, 1) to be no
    expect SimKpipe.kp_sorted_contains([], 1) to be no
    expect SimKpipe.kp_sorted_contains([1, 3, 5], 3) to be yes
    expect SimKpipe.kp_sorted_contains([1, 3, 5], 2) to be no
    expect SimKpipe.kp_sorted_contains([1, 3, 5], 6) to be no

    expect SimKpipe.kp_sorted_add([1, 3], 2) to be [1, 2, 3]
    expect SimKpipe.kp_sorted_add([1, 3], 0) to be [0, 1, 3]
    expect SimKpipe.kp_sorted_add([1, 3], 4) to be [1, 3, 4]
    expect SimKpipe.kp_sorted_add([1, 3], 3) to be [1, 3]
    expect SimKpipe.kp_sorted_add(nothing, 2) to be [2]

    expect SimKpipe.kp_fd_set_bounded(nothing, 10) to be []
    expect SimKpipe.kp_fd_set_bounded([3, -1, 3, 2, "bad", 1.5, KPIPE_FD_MAX + 1], 10) to be [2, 3]
    expect SimKpipe.kp_fd_set_bounded([5, 4, 3], 2) to be [4, 5]
    expect SimKpipe.kp_fd_set_bounded([1, 2], 0) to be []
    expect SimKpipe.kp_fd_set_bounded([KPIPE_FD_MAX], 4) to be [KPIPE_FD_MAX]
end

test "kpipe-ringbuf: snapshot duplicate and dedupe helpers handle malformed records"
    import SimKpipe
    expect SimKpipe.kp_snapshot_list_copy(nothing) to be []
    expect SimKpipe.kp_snapshot_list_copy([1, [2, 3]]) to be [1, [2, 3]]
    expect SimKpipe.kp_list_deep_copy(nothing) to be []
    expect SimKpipe.kp_list_deep_copy([1, [2, [3]]]) to be [1, [2, [3]]]

    expect SimKpipe.kp_records_have_duplicate_tids(nothing) to be no
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: 1}]) to be no
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: 1}, {tid: 2}]) to be no
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: 2}, {tid: 1}, {tid: 2}]) to be yes
    expect SimKpipe.kp_records_have_duplicate_tids(["bad"]) to be yes
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: -1}]) to be yes
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: 1.5}]) to be yes
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: "1"}]) to be yes
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: 1}, "bad"]) to be yes
    expect SimKpipe.kp_records_have_duplicate_tids([{tid: 1}, {tid: 2, tag: "x"}]) to be no

    set first to {tid: 1, tag: "a"}
    set second to {tid: 1, tag: "b"}
    set third to {tid: 2, tag: "c"}
    expect SimKpipe.kp_records_dedupe_tids(nothing) to be nothing
    expect SimKpipe.kp_records_dedupe_tids([]) to be []
    expect SimKpipe.kp_records_dedupe_tids([first, "bad", second, third]) to be nothing
    expect SimKpipe.kp_records_dedupe_tids([first, {tid: -1}, third]) to be nothing
    expect SimKpipe.kp_records_dedupe_tids([first, {tag: "missing"}, third]) to be nothing
    expect SimKpipe.kp_records_dedupe_tids([first, second, third]) to be nothing
    set deduped to SimKpipe.kp_records_dedupe_tids([first, third])
    expect length(deduped) to be 2
    expect deduped[0].tag to be "a"
    expect deduped[1].tag to be "c"
end

test "kpipe-ringbuf: tid conflict helper ignores own slot and rejects invalid inputs"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.read_waiters to [{tid: 5}, {tid: 6}]
    set pipe.write_waiters to [{tid: 7}]
    expect SimKpipe.kp_tid_conflicts_waiter(nothing, 5, READ_END, 0) to be no
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, "bad", READ_END, 0) to be no
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, 5, READ_END, 0) to be no
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, 5, READ_END, 1) to be yes
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, 5, WRITE_END, 0) to be yes
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, 6, READ_END, 0) to be yes
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, 7, READ_END, 0) to be yes
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, 9, READ_END, 0) to be no
    set pipe.completions to [{tid: 8}]
    expect SimKpipe.kp_tid_conflicts_waiter(pipe, 8, READ_END, 0) to be yes
end

test "kpipe-ringbuf: table reap ready sanitizes free lists and preserves busy pipes"
    import SimKpipe
    expect SimKpipe.kp_table_reap_ready(nothing) to be nothing
    set malformed to {capacity: 2, pipes: "bad", free_fds: "bad"}
    expect SimKpipe.kp_table_reap_ready(malformed) to be nothing

    set closed to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set closed.read_open to no
    set closed.write_open to no
    set open_pipe to SimKpipe.kpipe_new_with_fds(4, 12, 13)
    set busy to SimKpipe.kpipe_new_with_fds(4, 14, 15)
    set busy.read_open to no
    set busy.write_open to no
    set busy.completions to [{
        tid: 20, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
        data: [], count: 0, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0
    }]
    set table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [closed, open_pipe, busy],
        free_fds: [2],
        next_fd: 16,
        created: 3,
        closed: 1,
        sigpipes: 0
    }
    set reaped to SimKpipe.kp_table_reap_ready(table)
    expect length(reaped.pipes) to be 2
    expect reaped.pipes[0].read_fd to be 12
    expect reaped.pipes[1].read_fd to be 14
    expect reaped.free_fds to be [2, 10, 11]
end

test "kpipe-ringbuf: public helper wrappers and byte accessors reject invalid inputs"
    import SimKpipe
    expect SimKpipe.kp_is_valid_tid(0) to be yes
    expect SimKpipe.kp_is_valid_tid(KPIPE_MAX_SAFE_INTEGER) to be yes
    expect SimKpipe.kp_is_valid_tid(-1) to be no
    expect SimKpipe.kp_is_valid_tid(1.5) to be no
    expect SimKpipe.kp_is_valid_tid("1") to be no
    expect SimKpipe.kp_is_valid_tid(nothing) to be no

    expect SimKpipe.kpipe_ring_make(-5).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_make(KPIPE_MAX_CAPACITY * 4).capacity to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kpipe_make(0).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_make(KPIPE_MAX_CAPACITY * 4).capacity to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kpipe_free(nothing) to be 0
    set full to SimKpipe.kpipe_new(2)
    set filled to SimKpipe.kpipe_write(full, [1, 2])
    expect SimKpipe.kpipe_free(filled.pipe) to be 0

    set ring to SimKpipe.kpipe_ring_new(4)
    set bad_write to SimKpipe.kpipe_ring_write_byte(ring, 256)
    expect bad_write.ok to be no
    expect bad_write.written to be 0
    expect bad_write.reason to be "bad_byte"
    expect SimKpipe.kpipe_ring_count(bad_write.ring) to be 0
    set empty_read to SimKpipe.kpipe_ring_read_byte(ring)
    expect empty_read.ok to be no
    expect empty_read.byte to be nothing
    expect empty_read.reason to be "empty"

    expect SimKpipe.kpipe_write_nonblock(nothing, [1]).reason to be "bad_pipe"
    expect SimKpipe.kpipe_write_nonblock(filled.pipe, [3]).reason to be "would_block"
end

test "kpipe-ringbuf: take completion ready filters mismatches and tolerates malformed queues"
    import SimKpipe
    expect SimKpipe.kpipe_take_completion_ready(nothing, 1, nothing, nothing).reason to be "bad_pipe"
    set pipe to SimKpipe.kpipe_new(4)
    set pipe to SimKpipe.kpipe_add_completion(pipe, {
        tid: 3,
        kind: READ_END,
        endpoint: READ_END,
        seq: 7,
        ok: yes,
        data: [1],
        count: 1,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_take_completion_ready(pipe, "bad", nothing, nothing).reason to be "no_result"
    expect SimKpipe.kpipe_take_completion_ready(pipe, 9, nothing, nothing).reason to be "no_result"
    expect SimKpipe.kpipe_take_completion_ready(pipe, 3, WRITE_END, nothing).reason to be "no_result"
    expect SimKpipe.kpipe_take_completion_ready(pipe, 3, READ_END, 8).reason to be "no_result"
    set taken to SimKpipe.kpipe_take_completion_ready(pipe, 3, READ_END, 7)
    expect taken.ok to be yes
    expect taken.completion.tid to be 3
    expect taken.completion.data to be [1]
    expect SimKpipe.kpipe_completion_count(taken.pipe) to be 0

    set weird to SimKpipe.kpipe_new(4)
    set weird.completions to nothing
    expect SimKpipe.kpipe_take_completion_ready(weird, 3, nothing, nothing).reason to be "no_result"
end

test "kpipe-ringbuf: trust markers never bypass validation and snapshots never alias internals"
    import SimKpipe
    set bad_waiter to {
        tid: -1,
        count: -5,
        data: [1, 300],
        written: 99,
        offset: -4,
        seq: -1,
        bytes_ok: yes,
        kp_valid: yes
    }
    expect SimKpipe.kp_waiter_is_canonical(bad_waiter) to be no
    set bad_waiter_bad_bytes to {
        tid: 5,
        count: 1,
        data: [1, 300],
        written: 0,
        offset: 0,
        seq: 0,
        bytes_ok: yes,
        kp_valid: yes
    }
    expect SimKpipe.kp_waiter_is_canonical(bad_waiter_bad_bytes) to be no
    set bad_completion to {
        tid: 7,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 300],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0,
        bytes_ok: yes,
        kp_valid: yes
    }
    expect SimKpipe.kp_completion_is_canonical(bad_completion) to be no

    set pipe to SimKpipe.kpipe_new(4)
    set pipe.write_waiters to [{
        tid: 41,
        count: 1,
        data: [11, 22],
        written: 0,
        offset: 0,
        seq: 1,
        bytes_ok: yes,
        kp_valid: yes
    }]
    set pipe.read_waiters to [{
        tid: 42,
        count: 1,
        data: [],
        written: 0,
        offset: 0,
        seq: 2,
        bytes_ok: yes,
        kp_valid: yes
    }]
    set pipe.completions to [{
        tid: 43,
        kind: READ_END,
        endpoint: READ_END,
        seq: 3,
        ok: yes,
        data: [33, 44],
        count: 2,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0,
        bytes_ok: yes,
        kp_valid: yes
    }]
    set snap to SimKpipe.kpipe_copy(pipe)
    expect SimKpipe.kpipe_write_waiters(snap) to be 1
    expect SimKpipe.kpipe_read_waiters(snap) to be 1
    expect SimKpipe.kpipe_completion_count(snap) to be 1
    set snap_waiter to snap.write_waiters[0]
    set snap_waiter.data to SimKpipe.kp_list_set(snap_waiter.data, 0, 255)
    set snap.write_waiters to SimKpipe.kp_list_set(snap.write_waiters, 0, snap_waiter)
    set snap_completion to snap.completions[0]
    set snap_completion.data to SimKpipe.kp_list_set(snap_completion.data, 1, 254)
    set snap.completions to SimKpipe.kp_list_set(snap.completions, 0, snap_completion)
    expect pipe.write_waiters[0].data to be [11, 22]
    expect pipe.completions[0].data to be [33, 44]
    expect snap.write_waiters[0].data to be [255, 22]
    expect snap.completions[0].data to be [33, 254]

    set forged to SimKpipe.kpipe_new(4)
    set forged.completions to [bad_completion]
    set cleaned to SimKpipe.kpipe_copy(forged)
    expect SimKpipe.kpipe_completion_count(cleaned) to be 0
end

test "kpipe-ringbuf: poisoned ring buffers and chunks are rejected instead of zero substituted"
    import SimKpipe
    set poisoned to {
        kind: "kpipe_ring",
        capacity: 4,
        buffer: [1, 300, 3, 4],
        chunked: no,
        chunk_size: 256,
        chunks: [],
        head: 0,
        tail: 2,
        count: 2,
        high_water: 2,
        writes: 1,
        reads: 0,
        bytes_written: 2,
        bytes_read: 0,
        full_count: 0,
        empty_count: 0,
        read_wraps: 0,
        write_wraps: 0
    }
    expect SimKpipe.kp_ring_copy(poisoned) to be nothing
    set read to SimKpipe.kpipe_ring_read(poisoned, 2)
    expect read.ok to be no
    expect read.count to be 0
    expect read.data to be []
    expect read.reason to be "bad_ring"

    set nonint to {
        kind: "kpipe_ring",
        capacity: 4,
        buffer: [1, "x", 3, 4],
        chunked: no,
        chunk_size: 256,
        chunks: [],
        head: 0,
        tail: 2,
        count: 2,
        high_water: 2,
        writes: 1,
        reads: 0,
        bytes_written: 2,
        bytes_read: 0,
        full_count: 0,
        empty_count: 0,
        read_wraps: 0,
        write_wraps: 0
    }
    expect SimKpipe.kp_ring_copy(nonint) to be nothing

    set chunked to SimKpipe.kpipe_ring_new(KPIPE_BUF + 2)
    set first_bad to SimKpipe.kp_list_set(chunked.chunks[0], 0, 300)
    set chunked.chunks to SimKpipe.kp_list_set(chunked.chunks, 0, first_bad)
    set chunked.count to 4
    set chunked.tail to 4
    expect SimKpipe.kp_ring_copy(chunked) to be nothing
    expect SimKpipe.kpipe_ring_read(chunked, 4).reason to be "bad_ring"
end

test "kpipe-ringbuf: pipe and ring capacities reconcile in canonical snapshots"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set small_ring to SimKpipe.kpipe_ring_new(2)
    set filled to SimKpipe.kpipe_ring_write(small_ring, [1, 2])
    set pipe.buffer to filled.ring
    set pipe.capacity to 8
    set normalized to SimKpipe.kpipe_copy(pipe)
    expect normalized.capacity to be 2
    expect SimKpipe.kpipe_ring_capacity(normalized.buffer) to be 2
    set partial to SimKpipe.kpipe_write(normalized, [3, 4, 5])
    expect partial.written to be 0
    expect partial.blocked to be yes
    set read to SimKpipe.kpipe_read(normalized, 2)
    expect read.data to be [1, 2]
    set room to SimKpipe.kpipe_copy(pipe)
    set room_ring to SimKpipe.kpipe_ring_new(4)
    set room.buffer to room_ring
    set room.capacity to 1
    set atomic to SimKpipe.kpipe_write(room, [1, 2, 3])
    expect atomic.ok to be yes
    expect atomic.written to be 3
    expect atomic.remaining to be 0
    expect atomic.pipe.atomic_writes to be 1
    expect atomic.pipe.partial_writes to be 0
    expect atomic.pipe.capacity to be 4

    set limited to SimKpipe.kpipe_new(4)
    set tiny_ring to SimKpipe.kpipe_ring_new(2)
    set limited.buffer to tiny_ring
    set limited.capacity to 8
    set split to SimKpipe.kpipe_write(limited, [1, 2, 3])
    expect split.written to be 2
    expect split.remaining to be 1
    expect split.reason to be "partial"
    expect split.pipe.partial_writes to be 1
    expect split.pipe.capacity to be 2
end

test "kpipe-ringbuf: queued readers with buffered data win freed completion slots over writers"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set comps to []
    set c to 0
    while c < KPIPE_MAX_COMPLETIONS
        set comps to push(comps, {
            tid: 5000 + c,
            kind: READ_END,
            endpoint: READ_END,
            seq: c,
            ok: yes,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: "ok",
            signal: 0
        })
        set c to c + 1
    end
    set pipe.completions to comps
    set ring to SimKpipe.kpipe_ring_new(4)
    set filled to SimKpipe.kpipe_ring_write(ring, [7, 8])
    set pipe.buffer to filled.ring
    set pipe.read_waiters to [{
        tid: 900,
        count: 1,
        data: [],
        written: 0,
        offset: 0,
        seq: 10
    }]
    set pipe.write_waiters to [{
        tid: 901,
        data: [9],
        written: 0,
        offset: 0,
        seq: 11
    }]
    set taken to SimKpipe.kpipe_take_completion(pipe, 5000)
    expect taken.ok to be yes
    expect SimKpipe.kpipe_read_waiters(taken.pipe) to be 0
    expect SimKpipe.kpipe_buffered(taken.pipe) to be 1
    expect SimKpipe.kpipe_write_waiters(taken.pipe) to be 1
    expect SimKpipe.kpipe_completion_count(taken.pipe) to be KPIPE_MAX_COMPLETIONS
    set got to SimKpipe.kpipe_take_completion(taken.pipe, 900)
    expect got.ok to be yes
    expect got.completion.kind to be READ_END
    expect got.completion.data to be [7]
    expect got.completion.count to be 1
end

test "kpipe-ringbuf: byte validator fast path rejects mixed types non-integers and huge values beyond 512 elements"
    import SimKpipe
    set base to SimKpipe.kp_zero_list(600)
    expect length(base) to be 600
    expect SimKpipe.kp_bytes_valid(base) to be yes
    set cases to [
        "x",
        yes,
        nothing,
        [1],
        {a: 1},
        1.5,
        -1,
        256,
        1e308,
        0 - 1e308,
        "NaN",
        "Infinity",
        "-Infinity"
    ]
    set i to 0
    while i < length(cases)
        expect SimKpipe.kp_bytes_valid(SimKpipe.kp_list_set(base, 0, cases[i])) to be no
        expect SimKpipe.kp_bytes_valid(SimKpipe.kp_list_set(base, 300, cases[i])) to be no
        expect SimKpipe.kp_bytes_valid(SimKpipe.kp_list_set(base, 599, cases[i])) to be no
        set i to i + 1
    end
    set bad_tail to SimKpipe.kp_list_set(base, 590, 300)
    expect SimKpipe.kp_bytes_valid_prefix(bad_tail, 580) to be yes
    expect SimKpipe.kp_bytes_valid_prefix(bad_tail, 600) to be no
    expect SimKpipe.kp_bytes_valid_range(bad_tail, 580, 20) to be no
end

test "kpipe-ringbuf: table normalize and stats are immutable snapshots"
    import SimKpipe
    set first to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set first.queued_budget to 3
    set first.completion_budget to 4
    set second to SimKpipe.kpipe_new_with_fds(4, 12, 13)
    set table to {
        kind: "kpipe_table_oversized",
        capacity: 0,
        pipes: [first, second],
        free_fds: [5],
        next_fd: 1e308,
        created: -2,
        closed: "bad",
        sigpipes: -1
    }
    set stats to SimKpipe.kpipe_table_stats(table)
    expect stats.capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect stats.pipes to be 2
    expect stats.created to be 0
    expect stats.closed to be 0
    expect stats.sigpipes to be 0
    expect stats.next_fd to be 0
    expect table.kind to be "kpipe_table_oversized"
    expect table.capacity to be 0
    expect length(table.pipes) to be 2
    expect table.pipes[0].queued_budget to be 3
    expect table.pipes[0].completion_budget to be 4
    expect table.free_fds to be [5]
    expect table.next_fd to be 1e308
    expect table.created to be -2
    expect table.closed to be "bad"
    expect table.sigpipes to be -1
    set normalized to SimKpipe.kp_table_normalize(table)
    expect is_record(normalized) to be yes
    expect normalized.kind to be "kpipe_table"
    expect normalized.capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect normalized.free_fds to be [5]
    expect normalized.pipes[0].queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect normalized.pipes[0].completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect normalized.next_fd to be 0
    expect normalized.created to be 0
    expect normalized.closed to be 0
    expect normalized.sigpipes to be 0
    expect table.kind to be "kpipe_table_oversized"
    expect table.capacity to be 0
    expect table.free_fds to be [5]
    expect table.pipes[0].queued_budget to be 3
    expect table.pipes[0].completion_budget to be 4
    set bad_table to SimKpipe.kpipe_copy(table)
    set bad_table.free_fds to [5, -1, 5, "bad"]
    expect SimKpipe.kp_table_normalize(bad_table) to be nothing
    set bad_stats to SimKpipe.kpipe_table_stats(bad_table)
    expect bad_stats.capacity to be 0
    expect bad_stats.pipes to be 0
    expect bad_stats.next_fd to be 0
end

test "kpipe-ringbuf: oversized and unknown reasons and kinds are bounded"
    import SimKpipe
    set long_reason to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    set long_kind to "kkkkkkkkkkkkkkkkk"
    expect length(long_reason) to be KPIPE_MAX_REASON_LEN + 1
    expect length(long_kind) to be KPIPE_MAX_KIND_LEN + 1
    expect SimKpipe.kp_reason_is_known(long_reason, yes) to be no
    expect SimKpipe.kp_reason_is_known("not_allowed", no) to be no
    expect SimKpipe.kp_reason_is_known("bad_byte", no) to be yes
    expect SimKpipe.kp_completion_is_canonical({
        tid: 1,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: long_reason,
        signal: 0
    }) to be no
    set pipe to SimKpipe.kpipe_new(4)
    set pipe to SimKpipe.kpipe_add_completion(pipe, {
        tid: 1,
        kind: READ_END,
        data: [],
        count: 0,
        reason: long_reason
    })
    expect SimKpipe.kpipe_completion_count(pipe) to be 0
    expect pipe.completions_dropped to be 1
    expect pipe.last_reason to be "bad_completion"
    set pipe to SimKpipe.kpipe_add_completion(pipe, {
        tid: 2,
        kind: READ_END,
        data: [],
        count: 0,
        reason: "not_allowed"
    })
    expect SimKpipe.kpipe_completion_count(pipe) to be 0
    expect pipe.completions_dropped to be 2
    expect pipe.last_reason to be "bad_completion"
    set pipe.kind to long_kind
    set pipe.last_reason to long_reason
    set copied to SimKpipe.kpipe_copy(pipe)
    expect copied.kind to be "kpipe"
    expect copied.last_reason to be ""
    set ring to SimKpipe.kpipe_ring_new(4)
    set ring.kind to long_kind
    expect SimKpipe.kp_ring_copy(ring).kind to be "kpipe_ring"
    set table to SimKpipe.kpipe_table_new(4)
    set table.kind to long_kind
    expect SimKpipe.kp_table_normalize(table).kind to be "kpipe_table"
end

test "kpipe-ringbuf: sequence exhaustion never resets to zero or collides with live waiters"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.next_seq to KPIPE_MAX_SAFE_INTEGER - 2
    set rb1 to SimKpipe.kpipe_read_block(pipe, 1, 101)
    expect rb1.pipe.read_waiters[0].seq to be KPIPE_MAX_SAFE_INTEGER - 2
    expect rb1.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER - 1
    set rb2 to SimKpipe.kpipe_read_block(rb1.pipe, 1, 102)
    expect rb2.pipe.read_waiters[1].seq to be KPIPE_MAX_SAFE_INTEGER - 1
    expect rb2.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER
    expect rb2.pipe.read_waiters[0].seq is not rb2.pipe.read_waiters[1].seq to be yes
    set rb3 to SimKpipe.kpipe_read_block(rb2.pipe, 1, 103)
    expect rb3.ok to be no
    expect rb3.blocked to be no
    expect rb3.reason to be "resource_limit"
    expect SimKpipe.kpipe_read_waiters(rb3.pipe) to be 2
    expect rb3.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER

    set filled to SimKpipe.kpipe_write(SimKpipe.kpipe_new(2), [1, 2])
    set write_pipe to filled.pipe
    set write_pipe.next_seq to KPIPE_MAX_SAFE_INTEGER
    set wb to SimKpipe.kpipe_write_block(write_pipe, [3, 4], 104)
    expect wb.ok to be no
    expect wb.blocked to be no
    expect wb.reason to be "resource_limit"
    expect SimKpipe.kpipe_write_waiters(wb.pipe) to be 0
    expect wb.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER
    expect SimKpipe.kpipe_buffered(wb.pipe) to be 2
end

test "kpipe-ringbuf: malformed completion cases report per-case rejection reasons"
    import SimKpipe
    set cases to [
        {payload: "not-a-record", expected: "bad_completion"},
        {payload: {tid: -1, kind: READ_END, data: [], count: 0}, expected: "bad_tid"},
        {payload: {tid: "bad", kind: READ_END, data: [], count: 0}, expected: "bad_tid"},
        {payload: {tid: 1, kind: READ_END, data: "not-a-list", count: 0}, expected: "bad_data"},
        {payload: {tid: 1, kind: "bogus", data: [], count: 0}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, endpoint: WRITE_END, data: [], count: 0}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes, data: [1, 300], count: 2, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0}, expected: "bad_byte"},
        {payload: {tid: 1, kind: READ_END, data: [1, 2], count: 1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], count: -1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], count: "zero"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], remaining: -1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], remaining: "many"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], remaining: KPIPE_MAX_CAPACITY + 1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], eof: "yes"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], signal: -1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], signal: "sig"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], signal: SIGPIPE}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], ok: "yes"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], reason: 7}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], reason: "not_allowed"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], written: -1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [1], count: 1, written: 1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], seq: "0"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [1], count: 1, ok: no, reason: "ok"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], count: 0, ok: yes, reason: "bad_fd"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: WRITE_END, data: [1, 2], count: 2, written: 3}, expected: "bad_completion"},
        {payload: {tid: 1, kind: WRITE_END, data: [], count: 0, written: KPIPE_MAX_WAITER_BYTES + 1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: WRITE_END, data: [], count: 0, remaining: KPIPE_MAX_WAITER_BYTES + 1}, expected: "bad_completion"},
        {payload: {tid: 1, kind: WRITE_END, data: [], count: 0, signal: SIGPIPE}, expected: "bad_completion"},
        {payload: {tid: 1, kind: WRITE_END, data: [], count: 0, ok: no, reason: "broken_pipe", signal: 0}, expected: "bad_completion"},
        {payload: {tid: 1, kind: WRITE_END, data: [], count: 0, eof: yes}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], count: 0, eof: yes}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [], count: 0, eof: yes, ok: yes, reason: "ok"}, expected: "bad_completion"},
        {payload: {tid: 1, kind: READ_END, data: [1], count: 1, eof: yes, ok: yes, reason: "eof"}, expected: "bad_completion"}
    ]
    set pipe to SimKpipe.kpipe_new(4)
    set i to 0
    while i < length(cases)
        set before to pipe.completions_dropped
        set pipe to SimKpipe.kpipe_add_completion(pipe, cases[i].payload)
        expect SimKpipe.kpipe_completion_count(pipe) to be 0
        expect pipe.completions_dropped to be before + 1
        expect pipe.last_reason to be cases[i].expected
        set i to i + 1
    end
end

test "kpipe-ringbuf: completion reason and field validators reject malformed combinations"
    import SimKpipe
    expect SimKpipe.kp_kind_is_valid("kpipe", "kpipe") to be yes
    expect SimKpipe.kp_kind_is_valid("kpipe_table", "kpipe_table") to be yes
    expect SimKpipe.kp_kind_is_valid("kpipe", "kpipe_table") to be no
    expect SimKpipe.kp_kind_is_valid(7, "kpipe") to be no
    expect SimKpipe.kp_kind_is_valid(nothing, "kpipe") to be no
    expect SimKpipe.kp_kind_is_valid("kkkkkkkkkkkkkkkkk", "kkkkkkkkkkkkkkkkk") to be no

    expect SimKpipe.kp_completion_reason_is_valid("ok") to be yes
    expect SimKpipe.kp_completion_reason_is_valid("broken_pipe") to be yes
    expect SimKpipe.kp_completion_reason_is_valid("eof") to be yes
    expect SimKpipe.kp_completion_reason_is_valid("full") to be no
    expect SimKpipe.kp_completion_reason_is_valid("") to be no
    expect SimKpipe.kp_completion_reason_is_valid("not_allowed") to be no
    expect SimKpipe.kp_completion_reason_is_valid(7) to be no

    expect SimKpipe.kp_completion_reason_is_failure("broken_pipe") to be yes
    expect SimKpipe.kp_completion_reason_is_failure("bad_pipe") to be yes
    expect SimKpipe.kp_completion_reason_is_failure("ok") to be no
    expect SimKpipe.kp_completion_reason_is_failure("eof") to be no
    expect SimKpipe.kp_completion_reason_is_failure("not_allowed") to be no

    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, no, "ok", 0, 0, 0, 0, 0) to be yes
    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, yes, "eof", 0, 0, 0, 0, 0) to be yes
    expect SimKpipe.kp_completion_fields_valid(READ_END, no, no, "bad_fd", 0, 0, 0, 0, 0) to be yes
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, yes, no, "ok", 0, 2, 2, 1, 0) to be yes
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, no, no, "broken_pipe", SIGPIPE, 2, 2, 1, 1) to be yes
    expect SimKpipe.kp_completion_fields_valid("bad", yes, no, "ok", 0, 0, 0, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, "yes", no, "ok", 0, 0, 0, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, "no", "ok", 0, 0, 0, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, no, "ok", 0, 2, 1, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, no, "broken_pipe", 0, 0, 0, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, no, "ok", SIGPIPE, 0, 0, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, no, "ok", 0, 0, 0, 1, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, yes, yes, "ok", 0, 0, 0, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(READ_END, no, no, "bad_fd", 0, 1, 1, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, yes, no, "ok", 0, 1, 1, 1, 1) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, yes, no, "ok", 0, 1, 1, 2, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, yes, no, "ok", SIGPIPE, 1, 1, 0, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, no, no, "bad_fd", 0, 1, 1, 0, 1) to be yes
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, yes, yes, "ok", 0, 0, 0, 0, 0) to be no
end

test "kpipe-ringbuf: owned completion helper rejects malformed pipes records and duplicate tids"
    import SimKpipe
    set bad_pipe to SimKpipe.kp_pipe_add_completion_ready(nothing, {tid: 1, kind: READ_END})
    expect bad_pipe.kind to be "kpipe"
    expect bad_pipe.completions_dropped to be 1
    expect bad_pipe.last_reason to be "bad_pipe"
    expect SimKpipe.kpipe_completion_count(bad_pipe) to be 0

    set pipe to SimKpipe.kpipe_new(4)
    set bad_record to SimKpipe.kp_pipe_add_completion_ready(pipe, "bad")
    expect bad_record.completions_dropped to be 1
    expect bad_record.last_reason to be "bad_completion"
    set bad_tid to SimKpipe.kp_pipe_add_completion_ready(bad_record, {
        tid: -4,
        kind: READ_END,
        data: [],
        count: 0
    })
    expect bad_tid.completions_dropped to be 2
    expect bad_tid.last_reason to be "bad_tid"
    set bad_data to SimKpipe.kp_pipe_add_completion_ready(bad_tid, {
        tid: 4,
        kind: READ_END,
        data: "bad",
        count: 0
    })
    expect bad_data.completions_dropped to be 3
    expect bad_data.last_reason to be "bad_data"
    set bad_byte to SimKpipe.kp_pipe_add_completion_ready(bad_data, {
        tid: 4,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [300],
        count: 1,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect bad_byte.completions_dropped to be 4
    expect bad_byte.last_reason to be "bad_byte"
    set added to SimKpipe.kp_pipe_add_completion_ready(bad_byte, {
        tid: 4,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [7],
        count: 1,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(added) to be 1
    set dup to SimKpipe.kp_pipe_add_completion_ready(added, {
        tid: 4,
        kind: READ_END,
        endpoint: READ_END,
        seq: 1,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(dup) to be 1
    expect dup.completions_dropped to be 5
    expect dup.last_reason to be "duplicate_tid"
end

test "kpipe-ringbuf: owned read and write helpers fail closed on malformed pipes and endpoints"
    import SimKpipe
    set bad_write to SimKpipe.kp_pipe_write_owned(nothing, [1, 2])
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_pipe"
    expect bad_write.written to be 0
    expect bad_write.remaining to be 2
    expect bad_write.pipe.last_reason to be "bad_pipe"

    set closed_write to SimKpipe.kpipe_new(4)
    set closed_write.write_open to no
    set write_closed to SimKpipe.kp_pipe_write_owned(closed_write, [1])
    expect write_closed.ok to be no
    expect write_closed.reason to be "bad_fd"
    expect write_closed.written to be 0
    set closed_read to SimKpipe.kpipe_new(4)
    set closed_read.read_open to no
    set broken to SimKpipe.kp_pipe_write_owned(closed_read, [1, 2, 3])
    expect broken.ok to be no
    expect broken.reason to be "broken_pipe"
    expect broken.signal to be SIGPIPE
    expect broken.remaining to be 3
    expect broken.pipe.epipes to be 1
    expect broken.pipe.sigpipe_pending to be 1
    set open_pipe to SimKpipe.kpipe_new(4)
    set bad_data to SimKpipe.kp_pipe_write_owned(open_pipe, nothing)
    expect bad_data.ok to be no
    expect bad_data.reason to be "bad_data"
    expect bad_data.written to be 0
    set good_write to SimKpipe.kp_pipe_write_owned(open_pipe, [4, 5])
    expect good_write.ok to be yes
    expect good_write.written to be 2
    expect SimKpipe.kpipe_buffered(good_write.pipe) to be 2

    set bad_read to SimKpipe.kp_pipe_read_owned(nothing, 2)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_pipe"
    expect bad_read.data to be []
    expect bad_read.count to be 0
    expect bad_read.pipe.last_reason to be "bad_pipe"
    set bad_endpoint to SimKpipe.kpipe_new(4)
    set bad_endpoint.read_open to no
    set read_closed to SimKpipe.kp_pipe_read_owned(bad_endpoint, 2)
    expect read_closed.ok to be no
    expect read_closed.reason to be "bad_fd"
    set zero to SimKpipe.kp_pipe_read_owned(SimKpipe.kpipe_new(4), 0)
    expect zero.ok to be yes
    expect zero.count to be 0
    expect zero.data to be []
    set empty to SimKpipe.kp_pipe_read_owned(SimKpipe.kpipe_new(4), 3)
    expect empty.ok to be no
    expect empty.reason to be "would_block"
    expect empty.blocked to be yes
    expect empty.pipe.blocked_reads to be 1
end

test "kpipe-ringbuf: owned service helpers drain waiters and reject malformed pipes"
    import SimKpipe
    expect SimKpipe.kp_service_readers_owned(nothing) to be nothing
    expect SimKpipe.kp_service_writers_owned(nothing) to be nothing
    expect SimKpipe.kp_service_closed_owned(nothing) to be nothing
    expect SimKpipe.kp_service_pending_owned(nothing) to be nothing

    set waiting_read to SimKpipe.kpipe_read_block(SimKpipe.kpipe_new(4), 2, 71)
    set read_pipe to waiting_read.pipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write(ring, [5, 6, 7])
    set read_pipe.buffer to wrote.ring
    set serviced_read to SimKpipe.kp_service_readers_owned(read_pipe)
    expect SimKpipe.kpipe_read_waiters(serviced_read) to be 0
    expect SimKpipe.kpipe_buffered(serviced_read) to be 1
    expect SimKpipe.kpipe_completion_count(serviced_read) to be 1
    set taken_read to SimKpipe.kpipe_take_completion(serviced_read, 71)
    expect taken_read.ok to be yes
    expect taken_read.completion.data to be [5, 6]
    expect taken_read.completion.count to be 2

    set full_pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(full_pipe, [1, 2, 3, 4])
    set queued to SimKpipe.kpipe_write_block(filled.pipe, [8, 9], 72)
    expect queued.blocked to be yes
    set write_pipe to queued.pipe
    set drain to SimKpipe.kpipe_ring_read(write_pipe.buffer, 2)
    set write_pipe.buffer to drain.ring
    set serviced_write to SimKpipe.kp_service_writers_owned(write_pipe)
    expect SimKpipe.kpipe_write_waiters(serviced_write) to be 0
    expect SimKpipe.kpipe_buffered(serviced_write) to be 4
    expect SimKpipe.kpipe_ring_to_list(serviced_write.buffer) to be [3, 4, 8, 9]
    set taken_write to SimKpipe.kpipe_take_completion(serviced_write, 72)
    expect taken_write.ok to be yes
    expect taken_write.completion.kind to be WRITE_END
    expect taken_write.completion.written to be 2
    expect taken_write.completion.remaining to be 0

    set closed_pipe to SimKpipe.kpipe_new(4)
    set closed_pipe.read_open to no
    set closed_pipe.write_waiters to [{tid: 73, data: [1, 2], written: 0, offset: 0, seq: 0}]
    set serviced_closed to SimKpipe.kp_service_closed_owned(closed_pipe)
    expect SimKpipe.kpipe_write_waiters(serviced_closed) to be 0
    expect serviced_closed.epipes to be 1
    expect serviced_closed.sigpipe_pending to be 1
    set taken_closed to SimKpipe.kpipe_take_completion(serviced_closed, 73)
    expect taken_closed.ok to be yes
    expect taken_closed.completion.ok to be no
    expect taken_closed.completion.reason to be "broken_pipe"
    expect taken_closed.completion.signal to be SIGPIPE

    set idle to SimKpipe.kpipe_new(4)
    set idle_pending to SimKpipe.kp_service_pending_owned(idle)
    expect SimKpipe.kpipe_completion_count(idle_pending) to be 0
    expect SimKpipe.kpipe_write_waiters(idle_pending) to be 0
    set pending_writer to SimKpipe.kpipe_new(4)
    set pending_writer.write_waiters to [{tid: 74, data: [4, 5], written: 0, offset: 0, seq: 0}]
    set pending_done to SimKpipe.kp_service_pending_owned(pending_writer)
    expect SimKpipe.kpipe_write_waiters(pending_done) to be 0
    expect SimKpipe.kpipe_buffered(pending_done) to be 2
    set taken_pending to SimKpipe.kpipe_take_completion(pending_done, 74)
    expect taken_pending.ok to be yes
    expect taken_pending.completion.written to be 2
end

test "kpipe-ringbuf: table reap wrapper tolerates non-records and malformed fields"
    import SimKpipe
    expect SimKpipe.kp_table_reap(nothing) to be nothing
    expect SimKpipe.kp_table_reap("bad") to be "bad"
    set malformed to {capacity: -1, pipes: "bad", free_fds: "bad", next_fd: -2, created: "bad"}
    expect SimKpipe.kp_table_reap(malformed) to be nothing
end

test "kpipe-ringbuf: internal waiter helpers reject malformed entries and preserve reasons"
    import SimKpipe
    expect SimKpipe.kp_trim_last(nothing) to be []
    expect SimKpipe.kp_trim_last([]) to be []
    expect SimKpipe.kp_trim_last([1, 2, 3]) to be [1, 2]
    expect SimKpipe.kp_waiter_copy_structure(nothing) to be nothing
    expect SimKpipe.kp_waiter_copy_structure({tid: -1}) to be nothing
    set normalized to SimKpipe.kp_waiter_list_normalize(["bad", {tid: 4, data: [1, 2]}, {tid: 5, data: [300]}])
    expect normalized.ok to be yes
    expect length(normalized.waiters) to be 1
    expect normalized.waiters[0].tid to be 4
    expect length(normalized.rejected) to be 1
    expect normalized.rejected[0].tid to be 5
    set bad_completion to SimKpipe.kp_waiter_bad_byte_completion({tid: 5, data: [1, 2], offset: 0, written: 0, seq: 1}, WRITE_END)
    expect bad_completion.kind to be WRITE_END
    expect bad_completion.ok to be no
    expect bad_completion.reason to be "bad_byte"
    expect bad_completion.remaining to be 2
end

test "kpipe-ringbuf: internal ring table and copy helpers clamp malformed inputs"
    import SimKpipe
    expect SimKpipe.kp_ring_extract(nothing, 0, 1) to be []
    expect SimKpipe.kp_ring_normalize_full(nothing) to be nothing
    set ring to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write(ring, [1, 2, 3])
    expect SimKpipe.kp_ring_extract(wrote.ring, 2, 2) to be [3, 0]
    set tampered to wrote.ring
    set tampered.head to -1
    expect SimKpipe.kp_ring_clone_sealed(tampered, 4, no) to be nothing
    expect SimKpipe.kp_pipe_copy_core(nothing, 0, 0) to be nothing
    set pipe to SimKpipe.kpipe_new(4)
    set copied to SimKpipe.kp_pipe_copy_core(pipe, 0, 0)
    expect copied.kind to be "kpipe"
    set pipe.write_waiters to [{tid: 1, data: [7], written: 0, offset: 0, count: 1, seq: 0}]
    expect SimKpipe.kp_pipe_copy_core(pipe, 0, 0) to be nothing
    expect SimKpipe.kp_table_lookup_ready(nothing, 1).reason to be "bad_table"
    expect SimKpipe.kp_table_find_ready(nothing, 1).reason to be "bad_table"
    expect SimKpipe.kp_table_refresh_budgets({pipes: "bad"}) to be nothing
end

test "kpipe-ringbuf: table take completion result never aliases stored table pipe"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set table to opened.table
    set waiting to SimKpipe.kpipe_table_read_block(table, opened.read_fd, 2, 77)
    set table to waiting.table
    set written to SimKpipe.kpipe_table_write(table, opened.write_fd, [11, 12])
    set table to written.table
    set taken to SimKpipe.kpipe_table_take_completion(table, opened.read_fd, 77)
    expect taken.ok to be yes
    expect taken.completion.data to be [11, 12]
    expect SimKpipe.kpipe_completion_count(taken.table.pipes[0]) to be 0
    set returned_pipe to taken.pipe
    set returned_pipe.last_reason to "bad_fd"
    set returned_buf to returned_pipe.buffer
    set returned_buf.count to 0
    expect taken.table.pipes[0].last_reason is not "bad_fd" to be yes
    expect SimKpipe.kpipe_buffered(taken.table.pipes[0]) to be 0
    expect SimKpipe.kpipe_completion_count(taken.table.pipes[0]) to be 0
    set stored_pipe to taken.table.pipes[0]
    set stored_pipe.last_reason to "bad_fd"
    set stored_buf to stored_pipe.buffer
    set stored_buf.count to 3
    expect SimKpipe.kpipe_buffered(taken.pipe) to be 0
    set table_again to taken.table
    expect SimKpipe.kpipe_table_lookup(table_again, opened.read_fd).ok to be yes
    set lookup to SimKpipe.kpipe_table_lookup(table_again, opened.read_fd)
    set lookup_pipe to lookup.pipe
    set lookup_pipe.read_open to no
    expect SimKpipe.kpipe_table_lookup(table_again, opened.read_fd).ok to be yes
end

test "kpipe-ringbuf: zero-length write completion metadata invariants are enforced"
    import SimKpipe
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, no, no, "bad_fd", 0, 0, 0, 100, 200) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, no, no, "bad_fd", 0, 0, 0, 0, 200) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, no, no, "bad_fd", 0, 0, 0, 100, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, yes, no, "ok", 0, 0, 0, 1, 0) to be no
    expect SimKpipe.kp_completion_fields_valid(WRITE_END, no, no, "bad_fd", 0, 0, 0, 0, 0) to be yes
    set bad to {
        tid: 501,
        kind: WRITE_END,
        endpoint: WRITE_END,
        seq: 0,
        ok: no,
        data: [],
        count: 0,
        written: 100,
        remaining: 200,
        eof: no,
        reason: "bad_fd",
        signal: 0
    }
    expect SimKpipe.kp_completion_normalize_core(bad, yes, yes) to be nothing
    expect SimKpipe.kp_completion_is_canonical(bad) to be no
    set pipe to SimKpipe.kpipe_add_completion(SimKpipe.kpipe_new(4), bad)
    expect SimKpipe.kpipe_completion_count(pipe) to be 0
    expect pipe.completions_dropped to be 1
    expect pipe.last_reason to be "bad_completion"
    set valid_empty to SimKpipe.kpipe_add_completion(SimKpipe.kpipe_new(4), {
        tid: 502,
        kind: WRITE_END,
        endpoint: WRITE_END,
        seq: 0,
        ok: no,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "bad_fd",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(valid_empty) to be 1
    expect SimKpipe.kp_completion_is_canonical(valid_empty.completions[0]) to be yes
end

test "kpipe-ringbuf: poisoned buffer in chunked ring invalidates queued state"
    import SimKpipe
    set cap to KPIPE_BUF + 2
    set ring to SimKpipe.kpipe_ring_new(cap)
    set poisoned to {
        kind: "kpipe_ring",
        capacity: cap,
        buffer: SimKpipe.kp_list_set(ring.buffer, 1, 300),
        sealed: yes,
        chunked: yes,
        chunk_size: KPIPE_RING_CHUNK,
        chunks: ring.chunks,
        head: 1,
        tail: 6,
        count: 5,
        high_water: 5,
        writes: 1,
        reads: 0,
        bytes_written: 5,
        bytes_read: 0,
        full_count: 0,
        empty_count: 0,
        read_wraps: 0,
        write_wraps: 0
    }
    expect SimKpipe.kp_ring_copy(poisoned) to be nothing
    expect SimKpipe.kpipe_ring_count(poisoned) to be 5
    set read to SimKpipe.kpipe_ring_read(poisoned, 5)
    expect read.count to be 0
    expect read.data to be []
    expect read.reason to be "bad_ring"
end

test "kpipe-ringbuf: table normalize rejects invalid endpoint records without poisoning capacity"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(4)
    set bad_read to SimKpipe.kpipe_new_with_fds(4, 2, 5)
    set bad_read.read_fd to -1
    set bad_write to SimKpipe.kpipe_new_with_fds(4, 6, 3)
    set bad_write.write_fd to 1e308
    set both_bad to SimKpipe.kpipe_new_with_fds(4, 2, 3)
    set both_bad.read_fd to 1e308
    set both_bad.write_fd to -5
    set valid to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set table.pipes to [bad_read, valid, bad_write, both_bad]
    expect SimKpipe.kp_table_normalize(table) to be nothing
    expect SimKpipe.kpipe_table_open(table, 4).reason to be "bad_table"
    set table2 to SimKpipe.kpipe_table_new(2)
    set table2.pipes to [bad_read, bad_write]
    expect SimKpipe.kp_table_normalize(table2) to be nothing
    set clean to SimKpipe.kpipe_table_new(2)
    set clean.pipes to [valid]
    set normalized to SimKpipe.kp_table_normalize(clean)
    expect is_record(normalized) to be yes
    expect SimKpipe.kpipe_table_lookup(normalized, 10).ok to be yes
    set opened to SimKpipe.kpipe_table_open(normalized, 4)
    expect opened.ok to be yes
    expect opened.read_fd is not 10 to be yes
    set full to SimKpipe.kpipe_table_new(2)
    set full.pipes to [SimKpipe.kpipe_new_with_fds(4, 10, 11), SimKpipe.kpipe_new_with_fds(4, 12, 13)]
    expect SimKpipe.kpipe_table_open(full, 4).reason to be "table_full"
    set full.pipes to [bad_read, SimKpipe.kpipe_new_with_fds(4, 10, 11)]
    expect SimKpipe.kpipe_table_open(full, 4).reason to be "bad_table"
end

test "kpipe-ringbuf: chunked ring buffer and chunks stay synchronized"
    import SimKpipe
    set cap to KPIPE_BUF + 300
    set ring to SimKpipe.kpipe_ring_new(cap)
    set payload to []
    set i to 0
    while i < 300
        set payload to push(payload, i mod 256)
        set i to i + 1
    end
    set written to SimKpipe.kpipe_ring_write(ring, payload)
    expect written.ok to be yes
    expect written.ring.buffer[0] to be 0
    expect written.ring.buffer[255] to be 255
    expect written.ring.buffer[256] to be 0
    expect written.ring.buffer[299] to be 43
    expect written.ring.chunks[0][0] to be 0
    expect written.ring.chunks[1][0] to be 0
    set drained to SimKpipe.kpipe_ring_read(written.ring, 280)
    expect drained.data[0] to be 0
    expect drained.data[279] to be 23
    expect drained.ring.buffer[280] to be 24
    set tail_write to SimKpipe.kpipe_ring_write(drained.ring, [9, 8, 7])
    expect tail_write.ok to be yes
    expect SimKpipe.kpipe_ring_to_list(tail_write.ring) to be [24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 9, 8, 7]
    set tampered to SimKpipe.kp_ring_copy(tail_write.ring)
    set tampered.chunks to SimKpipe.kp_list_set(tampered.chunks, 0, SimKpipe.kp_zero_list(KPIPE_RING_CHUNK))
    expect SimKpipe.kp_ring_copy(tampered) to be nothing
    expect SimKpipe.kpipe_ring_write(tampered, [1]).reason to be "bad_ring"
end

test "kpipe-ringbuf: reaping keeps free_fds within normalization bound"
    import SimKpipe
    set table to SimKpipe.kpipe_table_new(KPIPE_MAX_PIPES)
    set pipes to []
    set fds to []
    set i to 0
    while i < KPIPE_MAX_PIPES
        set p to SimKpipe.kpipe_new_with_fds(4, i * 2, i * 2 + 1)
        set p.read_open to no
        set p.write_open to no
        set pipes to push(pipes, p)
        set i to i + 1
    end
    set free_fds to []
    set i to 0
    while i < KPIPE_MAX_PIPES * 2
        set free_fds to push(free_fds, 1000 + i)
        set i to i + 1
    end
    set table.pipes to pipes
    set table.free_fds to free_fds
    set reaped to SimKpipe.kp_table_reap(table)
    expect is_record(reaped) to be yes
    expect length(reaped.free_fds) to be KPIPE_MAX_PIPES * 2
    expect SimKpipe.kp_table_normalize(reaped) is not nothing to be yes
    expect SimKpipe.kp_table_reap_ready(nothing) to be nothing
    set oversized_fds to push(free_fds, 9999)
    set oversized to {capacity: 2, pipes: [], free_fds: oversized_fds}
    expect SimKpipe.kp_table_reap_ready(oversized) to be nothing
end

test "kpipe-ringbuf: directly exported owned helpers reject malformed records"
    import SimKpipe
    set probe to {read_waiters: nothing}
    set readers to SimKpipe.kp_service_readers_owned(probe)
    expect is_record(readers) to be yes
    expect readers.last_reason to be "bad_pipe"
    set writers to SimKpipe.kp_service_writers_owned({write_waiters: nothing})
    expect is_record(writers) to be yes
    expect writers.last_reason to be "bad_pipe"
    set closed to SimKpipe.kp_service_closed_owned({read_waiters: nothing, write_waiters: "bad"})
    expect is_record(closed) to be yes
    expect closed.last_reason to be "bad_pipe"
    set pw to SimKpipe.kp_pipe_write_owned({write_waiters: nothing, buffer: SimKpipe.kpipe_ring_new(4)}, [1])
    expect pw.ok to be no
    expect pw.reason to be "bad_pipe"
    set pr to SimKpipe.kp_pipe_read_owned({read_waiters: nothing, buffer: SimKpipe.kpipe_ring_new(4)}, 1)
    expect pr.ok to be no
    expect pr.reason to be "bad_pipe"
end

test "kpipe-ringbuf: table operations do not alias sibling pipe nested records"
    import SimKpipe
    set pipe_a to SimKpipe.kpipe_new_with_fds(4, 20, 21)
    set pipe_b to SimKpipe.kpipe_new_with_fds(4, 22, 23)
    set pipe_b.write_waiters to [{tid: 900, data: [1, 2], written: 0, offset: 0, seq: 0, count: 2}]
    set table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [pipe_a, pipe_b],
        free_fds: [],
        next_fd: 24,
        created: 2,
        closed: 0,
        sigpipes: 0
    }
    set normalized to SimKpipe.kp_table_normalize(table)
    expect normalized.pipes[1].write_waiters[0].data to be [1, 2]
    expect normalized.pipes[0].buffer.count to be 0
    set normalized_a to normalized.pipes[0]
    set normalized_a_buf to normalized_a.buffer
    set normalized_a_buf.count to 1
    expect table.pipes[0].buffer.count to be 0
    set sibling_waiter to normalized.pipes[1].write_waiters[0]
    set sibling_waiter.written to 1
    expect table.pipes[1].write_waiters[0].written to be 0
    set written to SimKpipe.kpipe_table_write(normalized, 21, [7, 8])
    expect written.ok to be yes
    expect written.written to be 2
    expect SimKpipe.kpipe_buffered(written.pipe) to be 2
    expect written.table.pipes[1].write_waiters[0].data to be [1, 2]
    expect SimKpipe.kpipe_buffered(table.pipes[0]) to be 0
end


test "kpipe-ringbuf: malformed ring coordinates and truncated chunks fail closed"
    import SimKpipe
    set cap to KPIPE_BUF + 2
    set base to SimKpipe.kpipe_ring_new(cap)
    set bad_fields to [
        {name: "head", value: 1.5},
        {name: "head", value: -1},
        {name: "head", value: 1e308},
        {name: "tail", value: cap - 1},
        {name: "tail", value: 1.5},
        {name: "tail", value: -1},
        {name: "tail", value: 1e308},
        {name: "count", value: -1},
        {name: "count", value: 1.5},
        {name: "count", value: 1e308},
        {name: "count", value: cap + 1},
        {name: "chunk_size", value: 0},
        {name: "chunk_size", value: 1.5},
        {name: "chunk_size", value: 1e308}
    ]
    set i to 0
    while i < length(bad_fields)
        set forged to SimKpipe.kp_ring_copy(base)
        set field to bad_fields[i]
        if field.name is "count" then
            set forged.count to field.value
        else if field.name is "head" then
            set forged.head to field.value
        else if field.name is "tail" then
            set forged.tail to field.value
        else
            set forged.chunk_size to field.value
        end
        expect SimKpipe.kp_ring_copy(forged) to be nothing
        set read to SimKpipe.kpipe_ring_read(forged, 1)
        expect read.ok to be no
        expect read.reason to be "bad_ring"
        expect read.count to be 0
        set peeked to SimKpipe.kpipe_ring_peek(forged, 1)
        expect peeked.ok to be no
        expect peeked.reason to be "bad_ring"
        set wrote to SimKpipe.kpipe_ring_write(forged, [7])
        expect wrote.ok to be no
        expect wrote.reason to be "bad_ring"
        expect wrote.written to be 0
        set i to i + 1
    end

    set truncated to SimKpipe.kpipe_ring_new(cap)
    set short_chunk to SimKpipe.kp_list_set(truncated.chunks, 0, take(truncated.chunks[0], 10))
    set truncated.chunks to short_chunk
    expect SimKpipe.kp_ring_copy(truncated) to be nothing
    expect SimKpipe.kpipe_ring_read(truncated, 4).reason to be "bad_ring"
    expect SimKpipe.kpipe_ring_write(truncated, [1, 2]).reason to be "bad_ring"

    set corrupt to SimKpipe.kpipe_ring_new(cap)
    set bad_chunk to SimKpipe.kp_list_set(corrupt.chunks[0], 3, 99.5)
    set corrupt.chunks to SimKpipe.kp_list_set(corrupt.chunks, 0, bad_chunk)
    expect SimKpipe.kpipe_ring_peek(corrupt, 4).reason to be "bad_ring"
    expect SimKpipe.kpipe_ring_write(corrupt, [1, 2]).reason to be "bad_ring"

    set fused to SimKpipe.kp_ring_copy(SimKpipe.kpipe_ring_new(cap))
    set fused.chunk_size to 1
    expect SimKpipe.kp_ring_copy(fused) to be nothing
    expect SimKpipe.kpipe_ring_read(fused, 1).reason to be "bad_ring"
end

test "kpipe-ringbuf: ring extract rejects invalid offsets counts and poisoned state"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(4)
    set written to SimKpipe.kpipe_ring_write(ring, [1, 2, 3, 4])
    set ring to written.ring
    expect SimKpipe.kp_ring_extract(ring, 0, 2) to be [1, 2]
    expect SimKpipe.kp_ring_extract(ring, 2, 3) to be [3, 4, 1]
    expect SimKpipe.kp_ring_extract(ring, 1.5, 2) to be []
    expect SimKpipe.kp_ring_extract(ring, nothing, 2) to be []
    expect SimKpipe.kp_ring_extract(ring, -1, 2) to be []
    expect SimKpipe.kp_ring_extract(ring, 1e308, 2) to be []
    expect SimKpipe.kp_ring_extract(ring, 0, 1.5) to be []
    expect SimKpipe.kp_ring_extract(ring, 0, nothing) to be []
    expect SimKpipe.kp_ring_extract(ring, 0, -1) to be []
    expect SimKpipe.kp_ring_extract(ring, 0, 1e308) to be []
    expect SimKpipe.kp_ring_extract(nothing, 0, 1) to be []

    set cap to KPIPE_BUF + 1
    set chunked to SimKpipe.kpipe_ring_new(cap)
    set payload to []
    set i to 0
    while i < KPIPE_RING_CHUNK + 4
        set payload to push(payload, i mod 256)
        set i to i + 1
    end
    set written_chunked to SimKpipe.kpipe_ring_write(chunked, payload)
    set chunked to written_chunked.ring
    set extracted to SimKpipe.kp_ring_extract(chunked, KPIPE_RING_CHUNK - 2, 6)
    expect length(extracted) to be 6
    expect extracted[0] to be (KPIPE_RING_CHUNK - 2) mod 256
    expect extracted[2] to be 0
    expect extracted[5] to be 3
    set poisoned to SimKpipe.kp_ring_copy(chunked)
    set poisoned.chunks to SimKpipe.kp_list_set(poisoned.chunks, 0, take(poisoned.chunks[0], 4))
    expect SimKpipe.kp_ring_extract(poisoned, 0, 2) to be []
    expect SimKpipe.kp_ring_extract(chunked, KPIPE_RING_CHUNK - 2, 1.5) to be []
    expect SimKpipe.kp_ring_extract(chunked, 0 - 1, 2) to be []
end


test "kpipe-ringbuf: chunked ring honors stored chunk size across wrap and read"
    import SimKpipe
    set cap to KPIPE_BUF + 2
    set base to SimKpipe.kpipe_ring_new(cap)
    set cs to 2048
    set chunks to [
        SimKpipe.kp_zero_list(cs),
        SimKpipe.kp_zero_list(cs),
        SimKpipe.kp_zero_list(cap - cs * 2)
    ]
    set custom to {
        kind: "kpipe_ring",
        capacity: cap,
        buffer: SimKpipe.kp_zero_list(cap),
        sealed: yes,
        chunked: yes,
        chunk_size: cs,
        chunks: chunks,
        head: 0,
        tail: 0,
        count: 0,
        high_water: 0,
        writes: 0,
        reads: 0,
        bytes_written: 0,
        bytes_read: 0,
        full_count: 0,
        empty_count: 0,
        read_wraps: 0,
        write_wraps: 0
    }
    expect is_record(SimKpipe.kp_ring_copy(custom)) to be yes
    set first to []
    set i to 0
    while i < cap - 10
        set first to push(first, i mod 256)
        set i to i + 1
    end
    set wrote to SimKpipe.kpipe_ring_write(custom, first)
    expect wrote.ok to be yes
    expect wrote.written to be cap - 10
    set ring to SimKpipe.kp_ring_copy(wrote.ring)
    set drained to SimKpipe.kpipe_ring_read(ring, cap - 20)
    expect drained.ok to be yes
    expect drained.count to be cap - 20
    set ring to drained.ring
    set tail1 to SimKpipe.kpipe_ring_write(ring, [101, 102, 103, 104, 105, 106, 107, 108, 109, 110])
    expect tail1.ok to be yes
    expect tail1.written to be 10
    expect tail1.ring.tail to be 0
    expect SimKpipe.kp_ring_slot_value(tail1.ring, cap - 1) to be 110
    expect SimKpipe.kp_ring_slot_value(tail1.ring, cap - 2) to be 109
    set wrapped to SimKpipe.kpipe_ring_write(tail1.ring, [201, 202, 203, 204, 205, 206, 207, 208])
    expect wrapped.ok to be yes
    expect wrapped.written to be 8
    expect wrapped.ring.tail to be 8
    expect SimKpipe.kp_ring_slot_value(wrapped.ring, 0) to be 201
    expect SimKpipe.kp_ring_slot_value(wrapped.ring, 7) to be 208
    set round to SimKpipe.kpipe_ring_read(wrapped.ring, 28)
    expect round.ok to be yes
    expect round.count to be 28
    expect round.data[0] to be (cap - 20) mod 256
    expect round.data[9] to be (cap - 11) mod 256
    expect round.data[10] to be 101
    expect round.data[19] to be 110
    expect round.data[20] to be 201
    expect round.data[27] to be 208
end

test "kpipe-ringbuf: ring core and chunk canonical validators reject forged state"
    import SimKpipe
    expect SimKpipe.kp_ring_core_valid(nothing) to be no
    set plain to SimKpipe.kpipe_ring_new(4)
    expect SimKpipe.kp_ring_core_valid(plain) to be yes
    set bad_head to SimKpipe.kp_ring_copy(plain)
    set bad_head.head to 1
    expect SimKpipe.kp_ring_core_valid(bad_head) to be no
    set bad_count to SimKpipe.kp_ring_copy(plain)
    set bad_count.count to 5
    expect SimKpipe.kp_ring_core_valid(bad_count) to be no
    set bad_chunk_size to SimKpipe.kp_ring_copy(plain)
    set bad_chunk_size.chunk_size to 0
    expect SimKpipe.kp_ring_core_valid(bad_chunk_size) to be no
    set bad_buffer to SimKpipe.kp_ring_copy(plain)
    set bad_buffer.buffer to take(plain.buffer, 2)
    expect SimKpipe.kp_ring_core_valid(bad_buffer) to be no
    set bad_chunks to SimKpipe.kp_ring_copy(plain)
    set bad_chunks.chunks to [1]
    expect SimKpipe.kp_ring_core_valid(bad_chunks) to be no
    set wrong_flag to SimKpipe.kp_ring_copy(plain)
    set wrong_flag.chunked to yes
    expect SimKpipe.kp_ring_core_valid(wrong_flag) to be no

    set cap to KPIPE_BUF + 4
    set base to SimKpipe.kpipe_ring_new(cap)
    set wrote to SimKpipe.kpipe_ring_write(base, [1, 2, 3])
    set chunked to wrote.ring
    expect SimKpipe.kp_ring_core_valid(chunked) to be yes
    expect SimKpipe.kp_ring_chunks_canonical(chunked, cap) to be yes
    expect SimKpipe.kp_ring_chunks_canonical(chunked, cap - 1) to be no
    set wrong_size to SimKpipe.kp_ring_copy(chunked)
    set wrong_size.chunk_size to 0
    expect SimKpipe.kp_ring_chunks_canonical(wrong_size, cap) to be no
    set short_chunk to SimKpipe.kp_ring_copy(chunked)
    set short_chunk.chunks to SimKpipe.kp_list_set(short_chunk.chunks, 0, take(short_chunk.chunks[0], 10))
    expect SimKpipe.kp_ring_chunks_canonical(short_chunk, cap) to be no
    expect SimKpipe.kp_ring_core_valid(short_chunk) to be no
    set mismatched to SimKpipe.kp_ring_copy(chunked)
    set bad_chunk to SimKpipe.kp_list_set(mismatched.chunks[0], 0, 9)
    set mismatched.chunks to SimKpipe.kp_list_set(mismatched.chunks, 0, bad_chunk)
    expect SimKpipe.kp_ring_chunks_canonical(mismatched, cap) to be no
    expect SimKpipe.kp_ring_core_valid(mismatched) to be no

    expect SimKpipe.kp_ring_shallow_copy(nothing) to be nothing
    expect SimKpipe.kp_ring_shallow_copy(mismatched) to be nothing
    set copied to SimKpipe.kp_ring_shallow_copy(chunked)
    expect is_record(copied) to be yes
    expect copied.capacity to be cap
    expect copied.count to be 3
    expect copied.kind to be "kpipe_ring"
end

test "kpipe-ringbuf: runtime and service waiter validators reject malformed state"
    import SimKpipe
    expect SimKpipe.kp_pipe_runtime_valid(nothing) to be no
    set pipe to SimKpipe.kpipe_new(4)
    expect SimKpipe.kp_pipe_runtime_valid(pipe) to be yes
    set bad_readers to SimKpipe.kpipe_copy(pipe)
    set bad_readers.read_waiters to "bad"
    expect SimKpipe.kp_pipe_runtime_valid(bad_readers) to be no
    set bad_writers to SimKpipe.kpipe_copy(pipe)
    set bad_writers.write_waiters to nothing
    expect SimKpipe.kp_pipe_runtime_valid(bad_writers) to be no
    set bad_completions to SimKpipe.kpipe_copy(pipe)
    set bad_completions.completions to 7
    expect SimKpipe.kp_pipe_runtime_valid(bad_completions) to be no
    set bad_ring to SimKpipe.kpipe_copy(pipe)
    set bad_ring.buffer to nothing
    expect SimKpipe.kp_pipe_runtime_valid(bad_ring) to be no

    expect SimKpipe.kp_service_waiter_valid(nothing) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: -1}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1.5}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: "bad"}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: -1}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: 2}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: 0, written: 1}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: 0, written: 0, count: -1}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: 0, written: 0, count: KPIPE_MAX_COUNT + 1}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: 0, written: 0, count: 1, seq: -1}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: 0, written: 0, count: 1, seq: 1.5}) to be no
    expect SimKpipe.kp_service_waiter_valid({tid: 1, data: [1], offset: 0, written: 0, count: 1, seq: 0}) to be yes
    expect SimKpipe.kp_service_waiter_valid({tid: 2}) to be yes

    expect SimKpipe.kp_waiter_shallow_copy(nothing) to be nothing
    expect SimKpipe.kp_waiter_shallow_copy({tid: -1}) to be nothing
    expect SimKpipe.kp_waiter_shallow_copy({tid: 1, data: "bad"}) to be nothing
    expect SimKpipe.kp_waiter_shallow_copy({tid: 1, data: [1], offset: 2}) to be nothing
    expect SimKpipe.kp_waiter_shallow_copy({tid: 1, data: [1], offset: 0, written: 1}) to be nothing
    expect SimKpipe.kp_waiter_shallow_copy({tid: 1, data: [1], count: -1}) to be nothing
    expect SimKpipe.kp_waiter_shallow_copy({tid: 1, data: [1], seq: -1}) to be nothing
    set waiter_copy to SimKpipe.kp_waiter_shallow_copy({tid: 7, data: [4, 5]})
    expect is_record(waiter_copy) to be yes
    expect waiter_copy.tid to be 7
    expect waiter_copy.count to be 0
    expect waiter_copy.offset to be 0
    expect waiter_copy.written to be 0
    expect waiter_copy.seq to be 0
    expect waiter_copy.data to be [4, 5]
end

test "kpipe-ringbuf: pipe shallow copy rejects malformed nested state and aliases nothing"
    import SimKpipe
    expect SimKpipe.kp_pipe_shallow_copy(nothing) to be nothing
    set pipe to SimKpipe.kpipe_new(4)
    set copied to SimKpipe.kp_pipe_shallow_copy(pipe)
    expect is_record(copied) to be yes
    expect copied.kind to be "kpipe"
    expect copied.capacity to be 4
    set bad_read to SimKpipe.kpipe_copy(pipe)
    set bad_read.read_waiters to [{tid: -1}]
    expect SimKpipe.kp_pipe_shallow_copy(bad_read) to be nothing
    set bad_write to SimKpipe.kpipe_copy(pipe)
    set bad_write.write_waiters to [{tid: 2, data: [300], offset: 0, written: 0, count: 1, seq: 1}]
    expect SimKpipe.kp_pipe_shallow_copy(bad_write) to be nothing
    set bad_completion to SimKpipe.kpipe_copy(pipe)
    set bad_completion.completions to [{tid: 3}]
    expect SimKpipe.kp_pipe_shallow_copy(bad_completion) to be nothing
    set duplicate_tids to SimKpipe.kpipe_copy(pipe)
    set duplicate_tids.read_waiters to [{tid: 5, data: [], offset: 0, written: 0, count: 1, seq: 0}]
    set duplicate_tids.write_waiters to [{tid: 5, data: [1], offset: 0, written: 0, count: 1, seq: 1}]
    expect SimKpipe.kp_pipe_shallow_copy(duplicate_tids) to be nothing
    set bad_buffer to SimKpipe.kpipe_copy(pipe)
    set bad_buffer.buffer to nothing
    expect SimKpipe.kp_pipe_shallow_copy(bad_buffer) to be nothing
    set waited to SimKpipe.kpipe_copy(pipe)
    set waited.write_waiters to [{tid: 9, data: [1, 2], offset: 0, written: 0, count: 2, seq: 0}]
    set copied_waited to SimKpipe.kp_pipe_shallow_copy(waited)
    expect copied_waited.write_waiters[0].data to be [1, 2]
    expect copied_waited.write_waiters[0].tid to be 9
end

test "kpipe-ringbuf: table budget refresh and canonical reap handle malformed and busy pipes"
    import SimKpipe
    expect SimKpipe.kp_table_refresh_budgets_ready(nothing) to be nothing
    set malformed to {pipes: "bad"}
    expect SimKpipe.kp_table_refresh_budgets_ready(malformed) to be nothing
    set pipe to SimKpipe.kpipe_new(4)
    set table to {pipes: [pipe, "junk"]}
    expect SimKpipe.kp_table_refresh_budgets_ready(table) to be nothing
    set good_pipe to SimKpipe.kpipe_new_with_fds(4, 20, 21)
    set good_pipe.write_waiters to [{tid: 5, data: [1, 2], offset: 0, written: 0, count: 2, seq: 0}]
    set good_pipe.queued_budget to 1
    set good_pipe.completion_budget to 1
    set good_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [good_pipe],
        free_fds: [],
        next_fd: 22,
        created: 1,
        closed: 0,
        sigpipes: 0
    }
    set refreshed to SimKpipe.kp_table_refresh_budgets_ready(good_table)
    expect is_record(refreshed) to be yes
    expect length(refreshed.pipes) to be 1
    expect refreshed.pipes[0].queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect refreshed.pipes[0].completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect good_table.pipes[0].queued_budget to be 1
    set cloned_pipe to refreshed.pipes[0]
    set cloned_waiters to cloned_pipe.write_waiters
    set cloned_waiter to cloned_waiters[0]
    set cloned_waiter.data to [9, 9]
    set cloned_waiter.offset to 1
    set cloned_waiters to SimKpipe.kp_list_set(cloned_waiters, 0, cloned_waiter)
    set cloned_pipe.write_waiters to cloned_waiters
    set refreshed.pipes to SimKpipe.kp_list_set(refreshed.pipes, 0, cloned_pipe)
    expect good_table.pipes[0].write_waiters[0].data to be [1, 2]
    expect good_table.pipes[0].write_waiters[0].offset to be 0

    expect SimKpipe.kp_table_reap_ready_canonical(nothing) to be nothing
    set idle_closed to SimKpipe.kpipe_new_with_fds(4, 100, 101)
    set idle_closed.read_open to no
    set idle_closed.write_open to no
    set busy_closed to SimKpipe.kpipe_new_with_fds(4, 102, 103)
    set busy_closed.read_open to no
    set busy_closed.write_open to no
    set busy_closed.write_waiters to [{tid: 1, data: [1], offset: 0, written: 0, count: 1, seq: 0}]
    set open_reader to SimKpipe.kpipe_new_with_fds(4, 104, 105)
    set open_reader.write_open to no
    set junk_table to {
        pipes: [idle_closed, "junk", busy_closed, open_reader],
        free_fds: []
    }
    expect SimKpipe.kp_table_reap_ready_canonical(junk_table) to be nothing
    set bad_free_table to {
        pipes: [idle_closed, busy_closed, open_reader],
        free_fds: [100, 102, -5, 106, 106]
    }
    expect SimKpipe.kp_table_reap_ready_canonical(bad_free_table) to be nothing
    set dup_free_table to {
        pipes: [idle_closed, busy_closed, open_reader],
        free_fds: [106, 106]
    }
    expect SimKpipe.kp_table_reap_ready_canonical(dup_free_table) to be nothing
    set overlap_free_table to {
        pipes: [idle_closed, busy_closed, open_reader],
        free_fds: [104]
    }
    expect SimKpipe.kp_table_reap_ready_canonical(overlap_free_table) to be nothing
    set dup_endpoint_pipe to SimKpipe.kpipe_new_with_fds(4, 100, 101)
    set dup_endpoint_table to {
        pipes: [idle_closed, dup_endpoint_pipe],
        free_fds: []
    }
    expect SimKpipe.kp_table_reap_ready_canonical(dup_endpoint_table) to be nothing
    set invalid_endpoint_pipe to SimKpipe.kpipe_new_with_fds(4, 100, 101)
    set invalid_endpoint_pipe.write_fd to 1e308
    set invalid_endpoint_table to {
        pipes: [invalid_endpoint_pipe],
        free_fds: []
    }
    expect SimKpipe.kp_table_reap_ready_canonical(invalid_endpoint_table) to be nothing
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: "bad", free_fds: []}) to be nothing
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [], free_fds: "bad"}) to be nothing
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [], free_fds: [1e308]}) to be nothing
    set reap_table to {
        pipes: [idle_closed, busy_closed, open_reader],
        free_fds: [2]
    }
    set reaped to SimKpipe.kp_table_reap_ready_canonical(reap_table)
    expect is_record(reaped) to be yes
    expect length(reaped.pipes) to be 2
    expect reaped.pipes[0].write_fd to be 103
    expect reaped.pipes[1].read_fd to be 104
    expect reaped.free_fds to be [2, 100, 101]
    set empty_canon to SimKpipe.kp_table_reap_ready_canonical({pipes: [], free_fds: []})
    expect length(empty_canon.pipes) to be 0
    expect empty_canon.free_fds to be []
end

test "kpipe-ringbuf: direct blocking helpers enforce failure paths and queue metadata"
    import SimKpipe
    set bad_read to SimKpipe.kp_pipe_read_block_owned(nothing, 2, 1)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_pipe"
    expect bad_read.pipe.last_reason to be "bad_pipe"
    set malformed_read to SimKpipe.kpipe_new(4)
    set malformed_read.read_waiters to "bad"
    expect SimKpipe.kp_pipe_read_block_owned(malformed_read, 1, 1).reason to be "bad_pipe"
    set bad_tid_read to SimKpipe.kp_pipe_read_block_owned(SimKpipe.kpipe_new(4), 1, -1)
    expect bad_tid_read.ok to be no
    expect bad_tid_read.reason to be "bad_tid"
    set dup_pipe to SimKpipe.kpipe_new(4)
    set dup_pipe.read_waiters to [{tid: 5, data: [], offset: 0, written: 0, count: 1, seq: 0}]
    expect SimKpipe.kp_pipe_read_block_owned(dup_pipe, 1, 5).reason to be "duplicate_tid"
    set blocked to SimKpipe.kp_pipe_read_block_owned(SimKpipe.kpipe_new(4), 3, 9)
    expect blocked.ok to be no
    expect blocked.reason to be "would_block"
    expect blocked.blocked to be yes
    expect blocked.tid to be 9
    expect blocked.seq to be 0
    expect SimKpipe.kpipe_read_waiters(blocked.pipe) to be 1
    expect blocked.pipe.read_waiters[0].count to be 3
    expect SimKpipe.kp_pipe_read_block_owned(blocked.pipe, 3, 9).reason to be "duplicate_tid"
    set exhausted to SimKpipe.kpipe_new(4)
    set exhausted.next_seq to KPIPE_MAX_SAFE_INTEGER
    set exhausted_read to SimKpipe.kp_pipe_read_block_owned(exhausted, 2, 10)
    expect exhausted_read.ok to be no
    expect exhausted_read.reason to be "resource_limit"
    expect exhausted_read.blocked to be no
    expect SimKpipe.kpipe_read_waiters(exhausted_read.pipe) to be 0
    expect exhausted_read.pipe.blocked_reads to be 0

    set bad_write to SimKpipe.kp_pipe_write_block_owned(nothing, [1, 2], 1)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_pipe"
    expect bad_write.remaining to be 2
    expect bad_write.pipe.last_reason to be "bad_pipe"
    set malformed_write to SimKpipe.kpipe_new(4)
    set malformed_write.write_waiters to "bad"
    expect SimKpipe.kp_pipe_write_block_owned(malformed_write, [1], 1).reason to be "bad_pipe"
    expect SimKpipe.kp_pipe_write_block_owned(SimKpipe.kpipe_new(4), [1], -1).reason to be "bad_tid"
    set dup_writer to SimKpipe.kpipe_new(4)
    set dup_writer.write_waiters to [{tid: 4, data: [1], offset: 0, written: 0, count: 1, seq: 0}]
    expect SimKpipe.kp_pipe_write_block_owned(dup_writer, [2], 4).reason to be "duplicate_tid"
    set closed_writer to SimKpipe.kpipe_new(4)
    set closed_writer.write_open to no
    set write_closed to SimKpipe.kp_pipe_write_block_owned(closed_writer, [1], 3)
    expect write_closed.ok to be no
    expect write_closed.reason to be "bad_fd"
    expect write_closed.remaining to be 1
    set broken_reader to SimKpipe.kpipe_new(4)
    set broken_reader.read_open to no
    set broken_write to SimKpipe.kp_pipe_write_block_owned(broken_reader, [1, 2], 4)
    expect broken_write.ok to be no
    expect broken_write.reason to be "broken_pipe"
    expect broken_write.signal to be SIGPIPE
    expect broken_write.remaining to be 2
    expect broken_write.pipe.epipes to be 1
    expect SimKpipe.kp_pipe_write_block_owned(SimKpipe.kpipe_new(4), nothing, 5).reason to be "bad_data"
    set bad_byte_write to SimKpipe.kp_pipe_write_block_owned(SimKpipe.kpipe_new(4), [1, 300], 6)
    expect bad_byte_write.reason to be "bad_byte"
    expect bad_byte_write.remaining to be 2
    set overflow_pipe to SimKpipe.kpipe_new(4)
    set partial_write to SimKpipe.kp_pipe_write_block_owned(overflow_pipe, [7, 8, 9, 10, 11, 12], 7)
    expect partial_write.ok to be no
    expect partial_write.reason to be "would_block"
    expect partial_write.blocked to be yes
    expect partial_write.written to be 4
    expect partial_write.remaining to be 2
    expect SimKpipe.kpipe_write_waiters(partial_write.pipe) to be 1
    expect partial_write.pipe.write_waiters[0].offset to be 4
    expect partial_write.pipe.write_waiters[0].written to be 4
    expect length(partial_write.pipe.write_waiters[0].data) to be 6
    set full_pipe to SimKpipe.kpipe_new(4)
    set filled to SimKpipe.kpipe_write(full_pipe, [1, 2, 3, 4])
    set budget_pipe to filled.pipe
    set budget_pipe.queued_budget to 1
    set budget_write to SimKpipe.kp_pipe_write_block_owned(budget_pipe, [5, 6], 8)
    expect budget_write.ok to be no
    expect budget_write.reason to be "resource_limit"
    expect budget_write.blocked to be no
    expect budget_write.remaining to be 2
    expect SimKpipe.kpipe_write_waiters(budget_write.pipe) to be 0
end

test "kpipe-ringbuf: public helpers clamp malformed values and report boundary failures"
    import SimKpipe
    expect SimKpipe.kpipe_ring_new(1e308).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new(0 - 1e308).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new_default().capacity to be KPIPE_DEFAULT_CAPACITY
    set byte_ring to SimKpipe.kpipe_ring_new(1)
    set first_byte to SimKpipe.kpipe_ring_write_byte(byte_ring, 5)
    expect first_byte.ok to be yes
    expect first_byte.written to be 1
    set full_byte to SimKpipe.kpipe_ring_write_byte(first_byte.ring, 6)
    expect full_byte.ok to be no
    expect full_byte.written to be 0
    expect full_byte.remaining to be 1
    expect full_byte.reason to be "full"
    expect SimKpipe.kpipe_ring_count(full_byte.ring) to be 1
    expect SimKpipe.kpipe_ring_read_byte(full_byte.ring).byte to be 5
    set bad_ring_byte to SimKpipe.kpipe_ring_write_byte(nothing, 1)
    expect bad_ring_byte.ok to be no
    expect bad_ring_byte.reason to be "bad_ring"
    set bad_ring_read to SimKpipe.kpipe_ring_read_byte(nothing)
    expect bad_ring_read.ok to be no
    expect bad_ring_read.reason to be "bad_ring"
    expect bad_ring_read.byte to be nothing
    expect SimKpipe.kpipe_ring_to_list(nothing) to be []
    expect SimKpipe.kpipe_ring_clear(nothing) to be nothing
    expect SimKpipe.kpipe_ring_capacity(nothing) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_count(nothing) to be 0
    expect SimKpipe.kpipe_ring_free(nothing) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_is_empty(nothing) to be yes
    expect SimKpipe.kpipe_ring_is_full(nothing) to be no

    expect SimKpipe.kpipe_capacity(nothing) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_capacity({capacity: "bad"}) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_capacity({capacity: 1000000000}) to be KPIPE_MAX_CAPACITY
    expect SimKpipe.kpipe_buffered(nothing) to be 0
    expect SimKpipe.kpipe_buffered({buffer: {capacity: 4, count: 99}}) to be 4
    expect SimKpipe.kpipe_read_open(nothing) to be no
    expect SimKpipe.kpipe_write_open(7) to be no
    expect SimKpipe.kpipe_is_closed(nothing) to be yes
    set open_pipe to SimKpipe.kpipe_new(4)
    expect SimKpipe.kpipe_is_closed(open_pipe) to be no
    set closed_read to SimKpipe.kpipe_close_read(open_pipe)
    expect closed_read.ok to be yes
    expect closed_read.pipe.closed to be no
    set closed_both to SimKpipe.kpipe_close_write(closed_read.pipe)
    expect closed_both.ok to be yes
    expect closed_both.pipe.closed to be yes
    expect SimKpipe.kpipe_is_closed(closed_both.pipe) to be yes
    expect SimKpipe.kpipe_close_read(closed_both.pipe).reason to be "already_closed"
    expect SimKpipe.kpipe_close_write(closed_both.pipe).reason to be "already_closed"
    expect SimKpipe.kpipe_service_pending(nothing) to be nothing
    set idle_service to SimKpipe.kpipe_service_pending(open_pipe)
    expect SimKpipe.kpipe_read_waiters(idle_service) to be 0
    expect SimKpipe.kpipe_write_waiters(idle_service) to be 0
    expect SimKpipe.kpipe_completion_count(idle_service) to be 0
end

test "kpipe-ringbuf: table capacity clamps and close bookkeeping survive edge inputs"
    import SimKpipe
    expect SimKpipe.kpipe_table_new(0).capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect SimKpipe.kpipe_table_new(0 - 4).capacity to be KPIPE_DEFAULT_TABLE_CAPACITY
    expect SimKpipe.kpipe_table_new(1000000000).capacity to be KPIPE_MAX_PIPES
    expect SimKpipe.kpipe_table_count(nothing) to be 0
    expect SimKpipe.kpipe_table_count({pipes: "bad"}) to be 0
    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 2)
    expect opened.ok to be yes
    set closed_read to SimKpipe.kpipe_table_close(opened.table, opened.read_fd)
    expect closed_read.ok to be yes
    expect closed_read.endpoint to be READ_END
    expect closed_read.closed_now to be no
    expect SimKpipe.kpipe_table_count(closed_read.table) to be 1
    expect SimKpipe.kpipe_table_close(closed_read.table, opened.read_fd).reason to be "bad_fd"
    set closed_write to SimKpipe.kpipe_table_close(closed_read.table, opened.write_fd)
    expect closed_write.ok to be yes
    expect closed_write.endpoint to be WRITE_END
    expect closed_write.closed_now to be yes
    expect SimKpipe.kpipe_table_count(closed_write.table) to be 0
    set stats to SimKpipe.kpipe_table_stats(closed_write.table)
    expect stats.capacity to be 2
    expect stats.pipes to be 0
    expect stats.created to be 1
    expect stats.closed to be 1
    expect stats.sigpipes to be 0
end

test "kpipe-ringbuf: add_completion never resets corrupt pipes on copy failure"
    import SimKpipe
    set request to {
        tid: 99,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    }

    set duplicate to SimKpipe.kpipe_new(4)
    set duplicate.write_waiters to [
        {tid: 61, data: [1], written: 0, offset: 0, count: 1, seq: 0},
        {tid: 61, data: [2], written: 0, offset: 0, count: 1, seq: 0}
    ]
    expect SimKpipe.kpipe_add_completion(duplicate, request) to be nothing
    expect length(duplicate.write_waiters) to be 2
    expect duplicate.completions_dropped to be 0
    expect SimKpipe.kpipe_completion_count(duplicate) to be 0
    expect duplicate.last_reason to be ""

    set block to [0]
    set k to 0
    while k < 19
        set block to chain(block, block)
        set k to k + 1
    end
    set oversized to SimKpipe.kpipe_new(4)
    set oversized.write_waiters to [
        {tid: 71, data: block, written: 0, offset: 0, seq: 0},
        {tid: 72, data: block, written: 0, offset: 0, seq: 1},
        {tid: 73, data: block, written: 0, offset: 0, seq: 2}
    ]
    expect SimKpipe.kpipe_copy(oversized) to be nothing
    expect SimKpipe.kpipe_add_completion(oversized, request) to be nothing
    expect length(oversized.write_waiters) to be 3
    expect oversized.completions_dropped to be 0
    expect SimKpipe.kpipe_completion_count(oversized) to be 0

    set corrupt to SimKpipe.kpipe_new(4)
    set corrupt_buffer to SimKpipe.kp_ring_shallow_copy(corrupt.buffer)
    set corrupt_buffer.head to 99
    set corrupt.buffer to corrupt_buffer
    expect SimKpipe.kpipe_add_completion(corrupt, request) to be nothing
    expect corrupt.buffer.head to be 99
    expect corrupt.completions_dropped to be 0
    expect SimKpipe.kpipe_completion_count(corrupt) to be 0
end

test "kpipe-ringbuf: owned paths reject malformed capacity and descriptors"
    import SimKpipe
    set valid to SimKpipe.kpipe_new(4)
    expect SimKpipe.kp_pipe_runtime_valid(valid) to be yes

    set malformed_capacity to SimKpipe.kpipe_new(4)
    set malformed_capacity.capacity to 8
    expect SimKpipe.kp_pipe_runtime_valid(malformed_capacity) to be no
    set malformed_capacity.write_waiters to [{tid: 41, data: [1], written: 0, offset: 0, count: 1, seq: 0}]
    set serviced to SimKpipe.kp_service_writers_owned(malformed_capacity)
    expect serviced.last_reason to be "bad_pipe"
    expect SimKpipe.kpipe_write_waiters(serviced) to be 1
    expect SimKpipe.kpipe_buffered(serviced) to be 0
    expect serviced.capacity to be 8
    set direct_write to SimKpipe.kp_pipe_write_owned(malformed_capacity, [1, 2])
    expect direct_write.ok to be no
    expect direct_write.reason to be "bad_pipe"
    expect direct_write.written to be 0
    expect direct_write.remaining to be 2
    expect SimKpipe.kpipe_buffered(direct_write.pipe) to be 0
    expect direct_write.pipe.capacity to be 8

    set fractional_capacity to SimKpipe.kpipe_new(4)
    set fractional_capacity.capacity to 2.5
    expect SimKpipe.kp_pipe_runtime_valid(fractional_capacity) to be no
    set negative_capacity to SimKpipe.kpipe_new(4)
    set negative_capacity.capacity to -1
    expect SimKpipe.kp_pipe_runtime_valid(negative_capacity) to be no

    set bad_read_fd to SimKpipe.kpipe_new(4)
    set bad_read_fd.read_fd to -1
    expect SimKpipe.kp_pipe_runtime_valid(bad_read_fd) to be no
    set direct_read to SimKpipe.kp_pipe_read_owned(bad_read_fd, 1)
    expect direct_read.ok to be no
    expect direct_read.reason to be "bad_pipe"
    expect direct_read.count to be 0
    expect direct_read.pipe.read_fd to be -1
    set colliding_fds to SimKpipe.kpipe_new(4)
    set colliding_fds.write_fd to 0
    expect SimKpipe.kp_pipe_runtime_valid(colliding_fds) to be no
    set broken_write to SimKpipe.kp_pipe_write_owned(colliding_fds, [1])
    expect broken_write.ok to be no
    expect broken_write.reason to be "bad_pipe"
    expect SimKpipe.kpipe_buffered(broken_write.pipe) to be 0
end

test "kpipe-ringbuf: bad_count failure reason survives copy and normalization"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set bad_read to SimKpipe.kpipe_read(pipe, 1e308)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_count"
    expect bad_read.pipe.last_reason to be "bad_count"
    set copied to SimKpipe.kpipe_copy(bad_read.pipe)
    expect is_record(copied) to be yes
    expect copied.last_reason to be "bad_count"
    set table to SimKpipe.kpipe_table_new(2)
    set table.pipes to [bad_read.pipe]
    set normalized to SimKpipe.kp_table_normalize(table)
    expect is_record(normalized) to be yes
    expect normalized.pipes[0].last_reason to be "bad_count"
    set negative to SimKpipe.kpipe_read(pipe, -1)
    expect negative.reason to be "bad_count"
    expect negative.pipe.last_reason to be "bad_count"
    set negative_copied to SimKpipe.kpipe_copy(negative.pipe)
    expect negative_copied.last_reason to be "bad_count"
    set ring to SimKpipe.kpipe_ring_new(4)
    set wrote to SimKpipe.kpipe_ring_write(ring, [1, 2])
    set ring_read to SimKpipe.kpipe_ring_read(wrote.ring, 1e308)
    expect ring_read.ok to be no
    expect ring_read.reason to be "bad_count"
    expect ring_read.count to be 0
    expect ring_read.remaining to be 2
end

test "kpipe-ringbuf: chunk size invariant and non-default preserved across shallow copies"
    import SimKpipe
    set cap to KPIPE_BUF + 2
    set base to SimKpipe.kpipe_ring_new(cap)
    set forged to SimKpipe.kp_ring_copy(base)
    set forged.chunk_size to cap + 1
    expect SimKpipe.kp_ring_chunks_canonical(forged, cap) to be no
    expect SimKpipe.kp_ring_core_valid(forged) to be no
    expect SimKpipe.kp_ring_copy(forged) to be nothing
    expect SimKpipe.kp_ring_shallow_copy(forged) to be nothing
    expect SimKpipe.kpipe_ring_read(forged, 1).reason to be "bad_ring"
    expect SimKpipe.kpipe_ring_write(forged, [1]).reason to be "bad_ring"

    set same_size to SimKpipe.kp_ring_copy(base)
    set same_size.chunk_size to cap
    set same_size.chunks to [SimKpipe.kp_zero_list(cap)]
    expect SimKpipe.kp_ring_chunks_canonical(same_size, cap) to be yes
    expect SimKpipe.kp_ring_core_valid(same_size) to be yes

    set cs to 1024
    set chunk_count to floor((cap + cs - 1) / cs)
    set chunks to []
    set ci to 0
    while ci < chunk_count
        set clen to cs
        if ci is chunk_count - 1 then
            set clen to cap - ci * cs
        end
        set chunks to push(chunks, SimKpipe.kp_zero_list(clen))
        set ci to ci + 1
    end
    set custom to {
        kind: "kpipe_ring",
        capacity: cap,
        buffer: SimKpipe.kp_zero_list(cap),
        sealed: yes,
        chunked: yes,
        chunk_size: cs,
        chunks: chunks,
        head: 0,
        tail: 0,
        count: 0,
        high_water: 0,
        writes: 0,
        reads: 0,
        bytes_written: 0,
        bytes_read: 0,
        full_count: 0,
        empty_count: 0,
        read_wraps: 0,
        write_wraps: 0
    }
    expect SimKpipe.kp_ring_core_valid(custom) to be yes
    set payload to []
    set pi to 0
    while pi < 1100
        set payload to push(payload, pi mod 256)
        set pi to pi + 1
    end
    set wrote to SimKpipe.kpipe_ring_write(custom, payload)
    expect wrote.ok to be yes
    expect wrote.written to be 1100
    set copied to SimKpipe.kp_ring_shallow_copy(wrote.ring)
    expect is_record(copied) to be yes
    expect copied.chunk_size to be cs
    expect copied.chunks[0] to be wrote.ring.chunks[0]
    set copied.chunks to SimKpipe.kp_list_set(copied.chunks, 0, SimKpipe.kp_zero_list(cs))
    expect wrote.ring.chunks[0][1] to be 1
    set read_orig to SimKpipe.kpipe_ring_read(wrote.ring, 1100)
    expect read_orig.ok to be yes
    expect read_orig.data[1023] to be 255
    expect read_orig.data[1024] to be 0
end

test "kpipe-ringbuf: shallow copy helpers do not alias nested mutable state"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.write_waiters to [{tid: 11, data: [1, 2, 3], written: 0, offset: 0, count: 3, seq: 0}]
    set pipe.completions to [{tid: 12, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes, data: [4, 5], count: 2, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0}]
    set copied to SimKpipe.kp_pipe_shallow_copy(pipe)
    expect is_record(copied) to be yes
    set copied_waiter to copied.write_waiters[0]
    set copied_waiter.written to 1
    expect pipe.write_waiters[0].written to be 0
    set copied_completion to copied.completions[0]
    set copied_completion.data to [9]
    expect pipe.completions[0].data to be [4, 5]
    set copied_buffer to copied.buffer
    set copied_buffer.count to 2
    expect pipe.buffer.count to be 0
    set waiter_only to SimKpipe.kp_waiter_shallow_copy({tid: 21, data: [7], offset: 0, written: 0, count: 1, seq: 0})
    expect is_record(waiter_only) to be yes
    expect waiter_only.data to be [7]

    set bad_open_pipe to SimKpipe.kpipe_new(4)
    set bad_open_pipe.read_open to "yes"
    expect SimKpipe.kp_is_bool(bad_open_pipe.read_open) to be no
    expect SimKpipe.kp_pipe_shallow_copy(bad_open_pipe) to be nothing
    expect SimKpipe.kpipe_copy(bad_open_pipe) to be nothing
    set bad_write_pipe to SimKpipe.kpipe_new(4)
    set bad_write_pipe.write_open to 1
    expect SimKpipe.kp_pipe_shallow_copy(bad_write_pipe) to be nothing
    expect SimKpipe.kpipe_copy(bad_write_pipe) to be nothing
    set bad_closed_pipe to SimKpipe.kpipe_new(4)
    set bad_closed_pipe.closed to "no"
    expect SimKpipe.kp_pipe_shallow_copy(bad_closed_pipe) to be nothing
    expect SimKpipe.kpipe_copy(bad_closed_pipe) to be nothing
end

test "kpipe-ringbuf: runtime validation rejects malformed flags budgets and counters"
    import SimKpipe
    set base to SimKpipe.kpipe_new(4)
    set bad_read_flag to SimKpipe.kpipe_copy(base)
    set bad_read_flag.read_open to "yes"
    expect SimKpipe.kp_pipe_runtime_valid(bad_read_flag) to be no
    set bad_write_flag to SimKpipe.kpipe_copy(base)
    set bad_write_flag.write_open to 0
    expect SimKpipe.kp_pipe_runtime_valid(bad_write_flag) to be no
    set bad_closed_flag to SimKpipe.kpipe_copy(base)
    set bad_closed_flag.closed to "no"
    expect SimKpipe.kp_pipe_runtime_valid(bad_closed_flag) to be no
    set bad_qbudget to SimKpipe.kpipe_copy(base)
    set bad_qbudget.queued_budget to -1
    expect SimKpipe.kp_pipe_runtime_valid(bad_qbudget) to be no
    set huge_qbudget to SimKpipe.kpipe_copy(base)
    set huge_qbudget.queued_budget to KPIPE_MAX_PIPE_QUEUED_BYTES + 1
    expect SimKpipe.kp_pipe_runtime_valid(huge_qbudget) to be no
    set bad_cbudget to SimKpipe.kpipe_copy(base)
    set bad_cbudget.completion_budget to 1.5
    expect SimKpipe.kp_pipe_runtime_valid(bad_cbudget) to be no
    set negative_counter to SimKpipe.kpipe_copy(base)
    set negative_counter.writes to -1
    expect SimKpipe.kp_pipe_runtime_valid(negative_counter) to be no
    set bad_counter to SimKpipe.kpipe_copy(base)
    set bad_counter.bytes_read to "many"
    expect SimKpipe.kp_pipe_runtime_valid(bad_counter) to be no
    set bad_counters to SimKpipe.kpipe_copy(base)
    set bad_counters.sigpipe_pending to 1.5
    expect SimKpipe.kp_pipe_runtime_valid(bad_counters) to be no
    set operation to SimKpipe.kp_pipe_read_owned(bad_read_flag, 1)
    expect operation.ok to be no
    expect operation.reason to be "bad_pipe"
    expect SimKpipe.kpipe_read_open(bad_read_flag) to be no
    expect SimKpipe.kpipe_write_open(bad_write_flag) to be no
    expect SimKpipe.kpipe_is_closed(bad_closed_flag) to be yes
    set completion to SimKpipe.kpipe_add_completion(SimKpipe.kpipe_new(4), {
        tid: 9,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: no,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "bad_ring",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(completion) to be 1
    expect completion.completions[0].ok to be no
    expect completion.completions[0].reason to be "bad_ring"
end

test "kpipe-ringbuf: rejected waiter bytes are accounted once and corrupt service preserves waiters"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set pipe.write_waiters to [
        {tid: 31, data: [1, 2], written: 0, offset: 0, count: 2, seq: 0},
        {tid: 32, data: [1, 300], written: 0, offset: 0, count: 2, seq: 1}
    ]
    set pipe.queued_budget to 4
    set copied to SimKpipe.kpipe_copy(pipe)
    expect is_record(copied) to be yes
    expect SimKpipe.kpipe_write_waiters(copied) to be 1
    expect copied.write_waiters[0].tid to be 31
    expect SimKpipe.kpipe_completion_count(copied) to be 1
    expect copied.completions[0].tid to be 32
    expect copied.completions[0].reason to be "bad_byte"
    expect copied.completions[0].data to be [1, 0]
    expect copied.completions[0].count to be 2
    expect copied.woken_writers to be 1
    expect copied.last_reason to be "bad_byte"
    set pipe.completion_budget to 1
    expect SimKpipe.kpipe_copy(pipe) to be nothing
    set pipe.completion_budget to 2
    expect is_record(SimKpipe.kpipe_copy(pipe)) to be yes
    set pipe.completion_budget to KPIPE_MAX_PIPE_COMPLETION_BYTES
    set pipe.queued_budget to 1
    expect SimKpipe.kpipe_copy(pipe) to be nothing
    set tight to SimKpipe.kpipe_new_with_fds(4, 12, 13)
    set tight.write_waiters to [
        {tid: 33, data: [1, 300], written: 0, offset: 0, count: 2, seq: 0}
    ]
    set tight.queued_budget to 0
    set tight.completion_budget to 2
    set tight_copy to SimKpipe.kpipe_copy(tight)
    expect is_record(tight_copy) to be yes
    expect SimKpipe.kpipe_write_waiters(tight_copy) to be 0
    expect SimKpipe.kpipe_completion_count(tight_copy) to be 1
    set tight.completion_budget to 1
    expect SimKpipe.kpipe_copy(tight) to be nothing

    set waiting to SimKpipe.kpipe_read_block(SimKpipe.kpipe_new(4), 2, 41)
    set corrupt to waiting.pipe
    set corrupt_buffer to SimKpipe.kp_ring_shallow_copy(corrupt.buffer)
    set corrupt_buffer.head to 9
    set corrupt.buffer to corrupt_buffer
    set serviced to SimKpipe.kp_service_readers_owned(corrupt)
    expect SimKpipe.kpipe_read_waiters(serviced) to be 1
    expect SimKpipe.kpipe_completion_count(serviced) to be 0
    expect serviced.last_reason to be "bad_pipe"

    set failed_pipe to SimKpipe.kpipe_new(4)
    set failed_pipe.read_waiters to [{tid: 42, data: [], written: 0, offset: 0, count: 2, seq: 0}]
    set failed_pipe to SimKpipe.kp_pipe_add_completion_ready(failed_pipe, {
        tid: 43,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: no,
        data: [],
        count: 0,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "bad_ring",
        signal: 0
    })
    expect SimKpipe.kpipe_completion_count(failed_pipe) to be 1
    expect SimKpipe.kpipe_read_waiters(failed_pipe) to be 1
    expect failed_pipe.completions[0].ok to be no
    expect failed_pipe.completions[0].reason to be "bad_ring"
end

test "kpipe-ringbuf: closed writer finalization validates written and uses remaining length"
    import SimKpipe
    set stale to SimKpipe.kpipe_new(4)
    set stale.read_open to no
    set stale.write_waiters to [{tid: 81, data: [1, 2, 3], offset: 1, written: 1, count: 3, seq: 0}]
    set stale_done to SimKpipe.kp_service_closed_owned(stale)
    expect SimKpipe.kpipe_write_waiters(stale_done) to be 0
    set stale_taken to SimKpipe.kpipe_take_completion(stale_done, 81)
    expect stale_taken.ok to be yes
    expect stale_taken.completion.kind to be WRITE_END
    expect stale_taken.completion.ok to be no
    expect stale_taken.completion.reason to be "broken_pipe"
    expect stale_taken.completion.signal to be SIGPIPE
    expect stale_taken.completion.count to be 3
    expect stale_taken.completion.written to be 1
    expect stale_taken.completion.remaining to be 2
    expect stale_taken.completion.data to be [1, 2, 3]

    set bad_written to SimKpipe.kpipe_new(4)
    set bad_written.read_open to no
    set bad_written.write_waiters to [{tid: 82, data: [1, 2, 3], offset: 0, written: 99}]
    set rejected to SimKpipe.kp_service_closed_owned(bad_written)
    expect rejected.last_reason to be "bad_pipe"
    expect SimKpipe.kpipe_completion_count(rejected) to be 0
    expect SimKpipe.kpipe_write_waiters(rejected) to be 1

    set bad_offset to SimKpipe.kpipe_new(4)
    set bad_offset.read_open to no
    set bad_offset.write_waiters to [{tid: 83, data: [1, 2], offset: 2, written: 2.5}]
    set rejected_offset to SimKpipe.kp_service_closed_owned(bad_offset)
    expect rejected_offset.last_reason to be "bad_pipe"
    expect SimKpipe.kpipe_completion_count(rejected_offset) to be 0

    set budgeted to SimKpipe.kpipe_new(4)
    set budgeted.read_open to no
    set budgeted.completion_budget to 3
    set budgeted.write_waiters to [{tid: 84, data: [1, 2, 3], offset: 1, written: 1, count: 3, seq: 0}]
    set budgeted_done to SimKpipe.kp_service_closed_owned(budgeted)
    expect SimKpipe.kpipe_write_waiters(budgeted_done) to be 0
    expect SimKpipe.kpipe_completion_count(budgeted_done) to be 1
    set budgeted_taken to SimKpipe.kpipe_take_completion(budgeted_done, 84)
    expect budgeted_taken.completion.remaining to be 2
    expect budgeted_taken.completion.count to be 3
    expect budgeted_taken.completion.written to be 1
    expect budgeted_taken.completion.data to be [1, 2, 3]

    set tight to SimKpipe.kpipe_new(4)
    set tight.read_open to no
    set tight.completion_budget to 2
    set tight.write_waiters to [{tid: 85, data: [1, 2, 3], offset: 1, written: 1, count: 3, seq: 0}]
    set tight_done to SimKpipe.kp_service_closed_owned(tight)
    expect SimKpipe.kpipe_completion_count(tight_done) to be 0
    expect SimKpipe.kpipe_write_waiters(tight_done) to be 1

    set badfd to SimKpipe.kpipe_new(4)
    set badfd.write_open to no
    set badfd.write_waiters to [{tid: 86, data: [5, 6, 7], offset: 2, written: 2, count: 3, seq: 0}]
    set badfd_done to SimKpipe.kp_service_closed_owned(badfd)
    set badfd_taken to SimKpipe.kpipe_take_completion(badfd_done, 86)
    expect badfd_taken.completion.reason to be "bad_fd"
    expect badfd_taken.completion.signal to be 0
    expect badfd_taken.completion.count to be 3
    expect badfd_taken.completion.written to be 2
    expect badfd_taken.completion.remaining to be 1
    expect badfd_taken.completion.data to be [5, 6, 7]
    expect badfd_done.epipes to be 0
    expect badfd_done.sigpipe_pending to be 0
end

test "kpipe-ringbuf: direct ready take rejects malformed completions fail closed"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.completions to [
        "not-a-record",
        {
            tid: 201, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
            data: [300], count: 1, written: 0, remaining: 0, eof: no,
            reason: "ok", signal: 0
        },
        {
            tid: 202, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
            data: [1], count: 2, written: 0, remaining: 0, eof: no,
            reason: "ok", signal: 0
        },
        {
            tid: 203, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
            data: [1, 2], count: 2, written: 0, remaining: 0, eof: no,
            reason: "ok", signal: 0
        }
    ]
    set bad_byte_take to SimKpipe.kpipe_take_completion_ready(pipe, 201, READ_END, 0)
    expect bad_byte_take.ok to be no
    expect bad_byte_take.reason to be "no_result"
    expect bad_byte_take.completion to be nothing
    set bad_count_take to SimKpipe.kpipe_take_completion_ready(pipe, 202, READ_END, 0)
    expect bad_count_take.ok to be no
    expect bad_count_take.reason to be "no_result"
    expect bad_count_take.completion to be nothing
    set good_take to SimKpipe.kpipe_take_completion_ready(pipe, 203, READ_END, 0)
    expect good_take.ok to be yes
    expect good_take.completion.tid to be 203
    expect good_take.completion.data to be [1, 2]
    expect good_take.pipe.completions[0] to be "not-a-record"
end

test "kpipe-ringbuf: table open enforces aggregate queued and completion budgets"
    import SimKpipe
    set mb to [0]
    set k to 0
    while k < 20
        set mb to chain(mb, mb)
        set k to k + 1
    end
    expect length(mb) to be KPIPE_MAX_PIPE_QUEUED_BYTES

    set near_pipes to []
    set p to 0
    while p < 3
        set pipe to SimKpipe.kpipe_new_with_fds(4, p * 2, p * 2 + 1)
        set pipe.write_waiters to [{tid: 400 + p, data: mb, offset: 0, seq: 0}]
        set near_pipes to push(near_pipes, pipe)
        set p to p + 1
    end
    set fourth to SimKpipe.kpipe_new_with_fds(4, 6, 7)
    set fourth.write_waiters to [{
        tid: 403, data: take(mb, KPIPE_MAX_PIPE_QUEUED_BYTES - 100), offset: 0, seq: 0
    }]
    set near_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: push(near_pipes, fourth),
        free_fds: [],
        next_fd: 8,
        created: 4,
        closed: 0,
        sigpipes: 0
    }
    set opened_near to SimKpipe.kpipe_table_open(near_table, 4)
    expect opened_near.ok to be yes
    expect opened_near.pipe.queued_budget to be 100
    expect opened_near.pipe.completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect opened_near.table.pipes[4].queued_budget to be 100

    set exact_pipes to []
    set p to 0
    while p < 4
        set pipe to SimKpipe.kpipe_new_with_fds(4, p * 2, p * 2 + 1)
        set pipe.write_waiters to [{tid: 410 + p, data: mb, offset: 0, seq: 0}]
        set exact_pipes to push(exact_pipes, pipe)
        set p to p + 1
    end
    set exact_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: exact_pipes,
        free_fds: [],
        next_fd: 8,
        created: 4,
        closed: 0,
        sigpipes: 0
    }
    set denied_exact to SimKpipe.kpipe_table_open(exact_table, 4)
    expect denied_exact.ok to be no
    expect denied_exact.reason to be "resource_limit"
    expect denied_exact.pipe to be nothing
    expect SimKpipe.kpipe_table_count(denied_exact.table) to be 4

    set near_c_pipes to []
    set p to 0
    while p < 3
        set pipe to SimKpipe.kpipe_new_with_fds(4, p * 2, p * 2 + 1)
        set pipe.completions to [{
            tid: 500 + p, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
            data: mb, count: KPIPE_MAX_PIPE_COMPLETION_BYTES, written: 0,
            remaining: 0, eof: no, reason: "ok", signal: 0
        }]
        set near_c_pipes to push(near_c_pipes, pipe)
        set p to p + 1
    end
    set short_c to take(mb, KPIPE_MAX_PIPE_COMPLETION_BYTES - 100)
    set fourth_c to SimKpipe.kpipe_new_with_fds(4, 6, 7)
    set fourth_c.completions to [{
        tid: 503, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
        data: short_c, count: length(short_c), written: 0, remaining: 0,
        eof: no, reason: "ok", signal: 0
    }]
    set near_c_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: push(near_c_pipes, fourth_c),
        free_fds: [],
        next_fd: 8,
        created: 4,
        closed: 0,
        sigpipes: 0
    }
    set opened_near_c to SimKpipe.kpipe_table_open(near_c_table, 4)
    expect opened_near_c.ok to be yes
    expect opened_near_c.pipe.completion_budget to be 100
    expect opened_near_c.pipe.queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES

    set exact_c_pipes to []
    set p to 0
    while p < 4
        set pipe to SimKpipe.kpipe_new_with_fds(4, p * 2, p * 2 + 1)
        set pipe.completions to [{
            tid: 510 + p, kind: READ_END, endpoint: READ_END, seq: 0, ok: yes,
            data: mb, count: KPIPE_MAX_PIPE_COMPLETION_BYTES, written: 0,
            remaining: 0, eof: no, reason: "ok", signal: 0
        }]
        set exact_c_pipes to push(exact_c_pipes, pipe)
        set p to p + 1
    end
    set exact_c_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: exact_c_pipes,
        free_fds: [],
        next_fd: 8,
        created: 4,
        closed: 0,
        sigpipes: 0
    }
    set denied_exact_c to SimKpipe.kpipe_table_open(exact_c_table, 4)
    expect denied_exact_c.ok to be no
    expect denied_exact_c.reason to be "resource_limit"
    expect SimKpipe.kpipe_table_count(denied_exact_c.table) to be 4
end

test "kpipe-ringbuf: copy then close converts poisoned waiters to sanitized bad_byte completions"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new_with_fds(4, 10, 11)
    set pipe.read_open to no
    set pipe.write_waiters to [{
        tid: 301, data: [1, 300, 2], written: 1, offset: 1, count: 3, seq: 0
    }]
    set copied to SimKpipe.kpipe_copy(pipe)
    expect is_record(copied) to be yes
    expect SimKpipe.kpipe_write_waiters(copied) to be 0
    expect SimKpipe.kpipe_completion_count(copied) to be 1
    expect copied.completions[0].tid to be 301
    expect copied.completions[0].reason to be "bad_byte"
    expect copied.completions[0].data to be [1, 0, 2]
    expect copied.completions[0].count to be 3
    expect copied.completions[0].written to be 1
    expect copied.completions[0].remaining to be 2
    expect SimKpipe.kp_completion_is_canonical(copied.completions[0]) to be yes
    set closed to SimKpipe.kpipe_service_closed(copied)
    expect is_record(closed) to be yes
    expect SimKpipe.kpipe_write_waiters(closed) to be 0
    expect SimKpipe.kpipe_completion_count(closed) to be 1
    expect closed.epipes to be 0
    set taken to SimKpipe.kpipe_take_completion(closed, 301)
    expect taken.ok to be yes
    expect taken.completion.reason to be "bad_byte"
    expect taken.completion.data to be [1, 0, 2]

    set write_closed to SimKpipe.kpipe_new_with_fds(4, 12, 13)
    set write_closed.write_open to no
    set write_closed.write_waiters to [{
        tid: 302, data: [9, 400], written: 0, offset: 0, count: 2, seq: 1
    }]
    set closed_w to SimKpipe.kpipe_close_read(write_closed)
    expect closed_w.ok to be yes
    expect SimKpipe.kpipe_write_waiters(closed_w.pipe) to be 0
    expect SimKpipe.kpipe_completion_count(closed_w.pipe) to be 1
    set taken_w to SimKpipe.kpipe_take_completion(closed_w.pipe, 302)
    expect taken_w.ok to be yes
    expect taken_w.completion.reason to be "bad_byte"
    expect taken_w.completion.data to be [9, 0]

    set raw to SimKpipe.kpipe_new(4)
    set raw.read_open to no
    set raw.write_waiters to [{tid: 303, data: [5, 300], written: 0, offset: 0}]
    set direct to SimKpipe.kp_service_closed_owned(raw)
    expect direct.last_reason to be "bad_pipe"
    expect SimKpipe.kpipe_write_waiters(direct) to be 1
    expect SimKpipe.kpipe_completion_count(direct) to be 0
end

test "kpipe-ringbuf: close write eof wakeup fits at exact completion byte budget"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.completion_budget to 4
    set pipe to SimKpipe.kpipe_add_completion(pipe, {
        tid: 501,
        kind: READ_END,
        endpoint: READ_END,
        seq: 0,
        ok: yes,
        data: [1, 2, 3, 4],
        count: 4,
        written: 0,
        remaining: 0,
        eof: no,
        reason: "ok",
        signal: 0
    })
    expect SimKpipe.kp_pipe_completion_bytes(pipe) to be 4
    set waiting to SimKpipe.kpipe_read_block(pipe, 2, 502)
    expect waiting.blocked to be yes
    set pipe to waiting.pipe
    expect SimKpipe.kpipe_read_waiters(pipe) to be 1
    set closed to SimKpipe.kpipe_close_write(pipe)
    expect closed.ok to be yes
    set done to closed.pipe
    expect SimKpipe.kpipe_read_waiters(done) to be 0
    expect SimKpipe.kpipe_completion_count(done) to be 2
    set taken to SimKpipe.kpipe_take_completion(done, 502)
    expect taken.ok to be yes
    expect taken.completion.kind to be READ_END
    expect taken.completion.eof to be yes
    expect taken.completion.reason to be "eof"
    expect taken.completion.data to be []

    set zero to SimKpipe.kpipe_new(4)
    set zero.completion_budget to 0
    set zero_wait to SimKpipe.kpipe_read_block(zero, 1, 503)
    set zero_closed to SimKpipe.kpipe_close_write(zero_wait.pipe)
    expect SimKpipe.kpipe_read_waiters(zero_closed.pipe) to be 0
    expect SimKpipe.kpipe_completion_count(zero_closed.pipe) to be 1
    set zero_taken to SimKpipe.kpipe_take_completion(zero_closed.pipe, 503)
    expect zero_taken.completion.eof to be yes
end

test "kpipe-ringbuf: write_block rolls back partial progress on post-write failure"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.next_seq to KPIPE_MAX_SAFE_INTEGER
    set wb to SimKpipe.kpipe_write_block(pipe, [1, 2, 3, 4, 5, 6], 701)
    expect wb.ok to be no
    expect wb.reason to be "resource_limit"
    expect wb.blocked to be no
    expect wb.written to be 0
    expect wb.remaining to be 6
    expect SimKpipe.kpipe_buffered(wb.pipe) to be 0
    expect wb.pipe.buffer.count to be 0
    expect wb.pipe.writes to be 0
    expect wb.pipe.bytes_written to be 0
    expect wb.pipe.partial_writes to be 0
    expect wb.pipe.blocked_writes to be 0
    expect SimKpipe.kpipe_write_waiters(wb.pipe) to be 0
    expect wb.pipe.next_seq to be KPIPE_MAX_SAFE_INTEGER
    set retry_pipe to wb.pipe
    set retry_pipe.next_seq to 0
    set retry to SimKpipe.kpipe_write_block(retry_pipe, [1, 2, 3, 4, 5, 6], 702)
    expect retry.blocked to be yes
    expect retry.ok to be no
    expect retry.written to be 4
    expect SimKpipe.kpipe_buffered(retry.pipe) to be 4
    expect retry.pipe.bytes_written to be 4
end

test "kpipe-ringbuf: rejected writer completion rolls back buffer and counters"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.write_waiters to [{
        tid: 77,
        data: [300, 5],
        written: 1,
        offset: 1,
        count: 2,
        seq: 0,
        bytes_ok: yes,
        kp_valid: yes
    }]
    set serviced to SimKpipe.kp_service_writers_owned(pipe)
    expect SimKpipe.kpipe_write_waiters(serviced) to be 1
    expect serviced.write_waiters[0].tid to be 77
    expect serviced.write_waiters[0].data to be [300, 5]
    expect serviced.write_waiters[0].offset to be 1
    expect SimKpipe.kpipe_completion_count(serviced) to be 0
    expect SimKpipe.kpipe_buffered(serviced) to be 0
    expect serviced.writes to be 0
    expect serviced.bytes_written to be 0
    expect serviced.partial_writes to be 0
    expect serviced.woken_writers to be 0
end

test "kpipe-ringbuf: table helpers enforce pipe and ring capacity ceilings"
    import SimKpipe
    set base to SimKpipe.kpipe_new_with_fds(4, 0, 1)
    set many to []
    set i to 0
    while i < KPIPE_MAX_PIPES + 1
        set many to push(many, base)
        set i to i + 1
    end
    set oversized_list to {
        kind: "kpipe_table",
        capacity: KPIPE_MAX_PIPES,
        pipes: many,
        free_fds: [],
        next_fd: 2,
        created: 0,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_refresh_budgets_ready(oversized_list) to be nothing
    expect SimKpipe.kp_table_refresh_budgets(oversized_list) to be nothing
    expect SimKpipe.kp_table_copy(oversized_list) to be nothing
    expect SimKpipe.kp_table_normalize(oversized_list) to be nothing
    expect SimKpipe.kp_table_ring_capacity_used(oversized_list) to be KPIPE_MAX_TABLE_RING_CAPACITY + 1

    set exact_pipes to []
    set p to 0
    while p < 4
        set exact_pipes to push(exact_pipes, SimKpipe.kpipe_new_with_fds(KPIPE_MAX_CAPACITY, p * 2, p * 2 + 1))
        set p to p + 1
    end
    set exact_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: exact_pipes,
        free_fds: [],
        next_fd: 8,
        created: 4,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_ring_capacity_used(exact_table) to be KPIPE_MAX_TABLE_RING_CAPACITY
    expect is_record(SimKpipe.kp_table_normalize(exact_table)) to be yes
    expect is_record(SimKpipe.kp_table_copy(exact_table)) to be yes
    expect is_record(SimKpipe.kp_table_refresh_budgets(exact_table)) to be yes
    set extra_pipe to SimKpipe.kpipe_new_with_fds(4, 8, 9)
    set over_table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: push(exact_pipes, extra_pipe),
        free_fds: [],
        next_fd: 10,
        created: 5,
        closed: 0,
        sigpipes: 0
    }
    expect SimKpipe.kp_table_ring_capacity_used(over_table) to be KPIPE_MAX_TABLE_RING_CAPACITY + 4
    expect SimKpipe.kp_table_normalize(over_table) to be nothing
    expect SimKpipe.kp_table_copy(over_table) to be nothing
    expect SimKpipe.kp_table_refresh_budgets(over_table) to be nothing
    expect SimKpipe.kp_table_refresh_budgets_ready(over_table) to be nothing
end

test "kpipe-ringbuf: query and service helpers fail closed on malformed endpoints"
    import SimKpipe
    expect SimKpipe.kpipe_ring_capacity(nothing) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_capacity("bad") to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_free(nothing) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_is_empty(nothing) to be yes
    expect SimKpipe.kpipe_ring_is_full(nothing) to be no
    expect SimKpipe.kpipe_ring_clear(nothing) to be nothing
    expect SimKpipe.kpipe_ring_make(nothing).capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_ring_new_default().capacity to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_make(nothing).capacity to be KPIPE_DEFAULT_CAPACITY

    set badbyte to SimKpipe.kpipe_ring_write_byte(SimKpipe.kpipe_ring_new(4), 256)
    expect badbyte.ok to be no
    expect badbyte.reason to be "bad_byte"
    expect badbyte.ring.count to be 0
    set badread to SimKpipe.kpipe_ring_read_byte(SimKpipe.kpipe_ring_new(2))
    expect badread.ok to be no
    expect badread.byte to be nothing
    expect badread.reason to be "empty"

    expect SimKpipe.kpipe_capacity(nothing) to be KPIPE_DEFAULT_CAPACITY
    expect SimKpipe.kpipe_free(nothing) to be 0
    expect SimKpipe.kpipe_is_empty(nothing) to be yes
    expect SimKpipe.kpipe_is_full(nothing) to be no
    expect SimKpipe.kpipe_read_open(nothing) to be no
    expect SimKpipe.kpipe_write_open(nothing) to be no
    expect SimKpipe.kpipe_is_closed(nothing) to be yes
    set stats to SimKpipe.kpipe_stats(nothing)
    expect stats.capacity to be KPIPE_DEFAULT_CAPACITY
    expect stats.buffered to be 0
    expect stats.read_wraps to be 0
    expect stats.write_wraps to be 0
    expect SimKpipe.kpipe_service_pending(nothing) to be nothing
    expect SimKpipe.kpipe_service_readers(nothing) to be nothing
    expect SimKpipe.kpipe_service_writers(nothing) to be nothing
    expect SimKpipe.kpipe_service_closed(nothing) to be nothing

    set nb to SimKpipe.kpipe_write_nonblock(nothing, [1])
    expect nb.ok to be no
    expect nb.reason to be "bad_pipe"
    expect nb.written to be 0
    set nr to SimKpipe.kpipe_read_nonblock(nothing, 1)
    expect nr.ok to be no
    expect nr.reason to be "bad_pipe"
    expect nr.count to be 0

    expect SimKpipe.kpipe_table_reap(nothing) to be nothing
    expect SimKpipe.kpipe_table_find_fd(nothing, -1).reason to be "bad_fd"
    expect SimKpipe.kpipe_table_find_fd(nothing, 1.5).reason to be "bad_fd"
    expect SimKpipe.kpipe_table_find_fd(nothing, 1).reason to be "bad_table"
    set tstats to SimKpipe.kpipe_table_stats(nothing)
    expect tstats.capacity to be 0
    expect tstats.pipes to be 0
end

test "kpipe-ringbuf: forged chunk granularity cannot trigger quadratic chunk updates on max-capacity rings"
    import SimKpipe
    set ring to SimKpipe.kpipe_ring_new(KPIPE_MAX_CAPACITY)
    expect SimKpipe.kp_ring_core_valid(ring) to be yes
    set ring.chunk_size to 1
    expect SimKpipe.kp_ring_chunks_canonical(ring, KPIPE_MAX_CAPACITY) to be no
    expect SimKpipe.kp_ring_core_valid(ring) to be no
    expect SimKpipe.kp_ring_copy(ring) to be nothing
    expect SimKpipe.kp_ring_shallow_copy(ring) to be nothing
    expect SimKpipe.kpipe_ring_write(ring, [1]).reason to be "bad_ring"
    expect SimKpipe.kpipe_ring_read(ring, 1).reason to be "bad_ring"
    expect SimKpipe.kp_ring_extract(ring, 0, 1) to be []
end

test "kpipe-ringbuf: byte validation rejects coercion and hostile element types on every path"
    import SimKpipe
    expect SimKpipe.kp_bytes_valid_chunk([0, 1, 255], 0, 3) to be yes
    expect SimKpipe.kp_bytes_valid_chunk([256], 0, 1) to be no
    expect SimKpipe.kp_bytes_valid_chunk([0, 1.5], 0,2) to be no
    expect SimKpipe.kp_bytes_valid_chunk([0, "NaN"], 0, 2) to be no
    expect SimKpipe.kp_bytes_valid_chunk([0, "é"], 0, 2) to be no
    expect SimKpipe.kp_bytes_valid_chunk([0, 255, "€"], 0, 3) to be no
    expect SimKpipe.kp_bytes_valid([256]) to be no
    expect SimKpipe.kp_bytes_valid([0, 1.5, 255]) to be no
    expect SimKpipe.kp_bytes_valid([0, "NaN", 255]) to be no
    expect SimKpipe.kp_bytes_valid([0, 1, "é"]) to be no
    expect SimKpipe.kpipe_ring_write(SimKpipe.kpipe_ring_new(4), [256]).reason to be "bad_byte"
    expect SimKpipe.kpipe_ring_write(SimKpipe.kpipe_ring_new(4), [1.5]).reason to be "bad_byte"
    expect SimKpipe.kpipe_ring_write(SimKpipe.kpipe_ring_new(4), ["NaN"]).reason to be "bad_byte"
end

test "kpipe-ringbuf: byte window bounds reject negative out-of-range and inverted ranges"
    import SimKpipe
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 100, 200) to be no
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 5, 5) to be no
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 0, 5) to be no
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], -1, 2) to be no
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 0, -1) to be no
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 2, 1) to be no
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 2.5, 3) to be no
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 4, 4) to be yes
    expect SimKpipe.kp_bytes_valid_chunk([1, 2, 3, 4], 2, 2) to be yes
end

test "kpipe-ringbuf: bounded fd set limits total inspected entries for duplicate and invalid inputs"
    import SimKpipe
    expect SimKpipe.kp_fd_set_bounded([7, 7, 7, 9], 3) to be [7]
    expect SimKpipe.kp_fd_set_bounded([-1, -1, -1, 9], 3) to be []
    expect SimKpipe.kp_fd_set_bounded([2, 2, 3, 4], 2) to be [2]
    expect SimKpipe.kp_fd_set_bounded([KPIPE_FD_MAX, KPIPE_FD_MAX, 5], 2) to be [KPIPE_FD_MAX]
    set hostile to []
    set i to 0
    while i < 1000
        set hostile to push(hostile, 7)
        set i to i + 1
    end
    expect SimKpipe.kp_fd_set_bounded(hostile, 4) to be [7]
end

test "kpipe-ringbuf: slice helper rejects NaN and fractional starts without widening the slice"
    import SimKpipe
    expect SimKpipe.kp_list_slice_from([1, 2, 3], "NaN") to be []
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 1.5) to be []
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 1e308) to be []
    expect SimKpipe.kp_list_slice_from([1, 2, 3], -4) to be [1, 2, 3]
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 1) to be [2, 3]
    expect SimKpipe.kp_list_slice_from([1, 2, 3], 3) to be []
end

test "kpipe-ringbuf: canonical reap rejects corrupt nested pipe metadata"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new_with_fds(4, 30, 31)
    set pipe.read_open to no
    set pipe.write_open to no
    set bad_pipe to SimKpipe.kpipe_new_with_fds(4, 32, 33)
    set bad_pipe.read_waiters to "bad"
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [pipe, bad_pipe], free_fds: []}) to be nothing
    set bad_pipe to SimKpipe.kpipe_new_with_fds(4, 32, 33)
    set bad_pipe.write_waiters to "bad"
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [bad_pipe], free_fds: []}) to be nothing
    set bad_pipe to SimKpipe.kpipe_new_with_fds(4, 32, 33)
    set bad_pipe.completions to "bad"
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [bad_pipe], free_fds: []}) to be nothing
    set bad_pipe to SimKpipe.kpipe_new_with_fds(4, 32, 33)
    set bad_pipe.read_open to "yes"
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [bad_pipe], free_fds: []}) to be nothing
    set bad_pipe to SimKpipe.kpipe_new_with_fds(4, 32, 33)
    set bad_pipe.closed to 1
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [bad_pipe], free_fds: []}) to be nothing
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [pipe], free_fds: []}) is not nothing to be yes
    set collision_pipe to SimKpipe.kpipe_new_with_fds(4, 30, 31)
    expect SimKpipe.kp_table_reap_ready_canonical({pipes: [pipe, collision_pipe], free_fds: []}) to be nothing
    expect SimKpipe.kp_table_endpoints_strict({pipes: [pipe, "junk"], free_fds: []}) to be no
    expect SimKpipe.kp_table_endpoints_strict({pipes: [], free_fds: [-1]}) to be no
    expect SimKpipe.kp_table_endpoints_strict({pipes: [], free_fds: [1, 1]}) to be no
    expect SimKpipe.kp_table_endpoints_strict({pipes: [pipe], free_fds: [30]}) to be no
end

test "kpipe-ringbuf: strict range offset and completion extra validation rejects malformed scalars"
    import SimKpipe
    set data to [1, 2, 3, 4]
    expect SimKpipe.kp_bytes_valid_range(data, -1, 1) to be no
    expect SimKpipe.kp_bytes_valid_range(data, 0, -1) to be no
    expect SimKpipe.kp_bytes_valid_range(data, 0, 1.5) to be no
    expect SimKpipe.kp_bytes_valid_range(data, 0, 1e308) to be no
    expect SimKpipe.kp_bytes_valid_range(data, 0, "1") to be no
    expect SimKpipe.kp_bytes_valid_range(data, 1.5, 1) to be no
    expect SimKpipe.kp_bytes_valid_range(data, 1e308, 0) to be no
    expect SimKpipe.kp_bytes_valid_range(data, 5, 0) to be no
    expect SimKpipe.kp_bytes_valid_range(data, 4, 0) to be yes
    expect SimKpipe.kp_bytes_valid_prefix(data, -1) to be no
    expect SimKpipe.kp_bytes_valid_prefix(data, 1.5) to be no
    expect SimKpipe.kp_bytes_valid_prefix(data, 1e308) to be no
    expect SimKpipe.kp_bytes_valid_prefix(data, 4) to be yes
    expect SimKpipe.kp_bytes_valid_prefix(data, 5) to be no

    set ring to SimKpipe.kpipe_ring_new(4)
    expect SimKpipe.kp_ring_write_at(ring, data, -1).reason to be "bad_data"
    expect SimKpipe.kp_ring_write_at(ring, data, 1.5).reason to be "bad_data"
    expect SimKpipe.kp_ring_write_at(ring, data, 1e308).reason to be "bad_data"
    expect SimKpipe.kp_ring_write_at(ring, data, 5).reason to be "bad_data"
    expect SimKpipe.kp_ring_write_at(ring, data, "0").reason to be "bad_data"
    set tail to SimKpipe.kp_ring_write_at(ring, data, 2)
    expect tail.ok to be yes
    expect tail.written to be 2
    expect SimKpipe.kpipe_ring_to_list(tail.ring) to be [3, 4]

    set pipe to SimKpipe.kpipe_new(4)
    expect SimKpipe.kp_pipe_completion_fits(pipe, -1) to be no
    expect SimKpipe.kp_pipe_completion_fits(pipe, 1.5) to be no
    expect SimKpipe.kp_pipe_completion_fits(pipe, 1e308) to be no
    expect SimKpipe.kp_pipe_completion_fits(pipe, "1") to be no
    expect SimKpipe.kp_pipe_completion_fits(pipe, nothing) to be no
    expect SimKpipe.kp_pipe_completion_fits(pipe, KPIPE_MAX_PIPE_COMPLETION_BYTES + 1) to be no
    expect SimKpipe.kp_pipe_completion_fits(pipe, 0) to be yes
end

test "kpipe-ringbuf: budget clone and refresh deep copy nested state in both directions"
    import SimKpipe
    set source to SimKpipe.kpipe_new_with_fds(4, 40, 41)
    set source.read_waiters to [{tid: 1001, count: 2, data: [1, 2], offset: 0, written: 0, seq: 0}]
    set source.write_waiters to [{tid: 1002, count: 2, data: [3, 4], offset: 0, written: 0, seq: 1}]
    set source.completions to [{
        tid: 1003, kind: READ_END, endpoint: READ_END, seq: 2, ok: yes,
        data: [5, 6], count: 2, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0
    }]
    set cloned to SimKpipe.kp_pipe_budget_clone(source, 100, 100)
    expect is_record(cloned) to be yes
    set source_waiter to source.read_waiters[0]
    set source_waiter.data to [9, 9]
    set source.read_waiters to SimKpipe.kp_list_set(source.read_waiters, 0, source_waiter)
    set source_completion to source.completions[0]
    set source_completion.data to [8, 8]
    set source.completions to SimKpipe.kp_list_set(source.completions, 0, source_completion)
    set source_buffer to source.buffer
    set source_buffer.count to 2
    set source.buffer to source_buffer
    expect cloned.read_waiters[0].data to be [1, 2]
    expect cloned.write_waiters[0].data to be [3, 4]
    expect cloned.completions[0].data to be [5, 6]
    expect cloned.buffer.count to be 0
    set clone_waiter to cloned.write_waiters[0]
    set clone_waiter.data to [7, 7]
    set cloned.write_waiters to SimKpipe.kp_list_set(cloned.write_waiters, 0, clone_waiter)
    expect source.write_waiters[0].data to be [3, 4]
    set clone_buffer to cloned.buffer
    set clone_buffer.count to 1
    set cloned.buffer to clone_buffer
    expect source.buffer.count to be 2
    set source_buffer.count to 0
    set source.buffer to source_buffer

    set missing_seq to SimKpipe.kpipe_new(4)
    set missing_seq.next_seq to nothing
    expect SimKpipe.kp_pipe_budget_clone(missing_seq, 10, 10) to be nothing
    expect SimKpipe.kpipe_copy(missing_seq) to be nothing
    set missing_table to {
        kind: "kpipe_table", capacity: 4, pipes: [missing_seq],
        free_fds: [], next_fd: 42, created: 1, closed: 0, sigpipes: 0
    }
    expect SimKpipe.kp_table_refresh_budgets_ready(missing_table) to be nothing
    set bad_table to {
        kind: "kpipe_table", capacity: 4, pipes: [source],
        free_fds: [], next_fd: 42, created: 1, closed: 0, sigpipes: 0
    }
    expect SimKpipe.kp_table_refresh_budgets_ready(bad_table) is not nothing to be yes
end

test "kpipe-ringbuf: missing sequence state fails closed on blocking and copying"
    import SimKpipe
    set pipe to SimKpipe.kpipe_new(4)
    set pipe.next_seq to nothing
    set read_blocked to SimKpipe.kp_pipe_read_block_owned(pipe, 2, 55)
    expect read_blocked.ok to be no
    expect read_blocked.reason to be "resource_limit"
    expect SimKpipe.kpipe_read_waiters(read_blocked.pipe) to be 0
    set write_blocked to SimKpipe.kp_pipe_write_block_owned(pipe, [1, 2], 56)
    expect write_blocked.ok to be no
    expect write_blocked.reason to be "resource_limit"
    expect SimKpipe.kpipe_write_waiters(write_blocked.pipe) to be 0
    expect SimKpipe.kpipe_copy(pipe) to be nothing
end

test "kpipe-ringbuf: completion normalization rejects truncated records"
    import SimKpipe
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END}, yes, yes) to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END, endpoint: READ_END, data: [1]}, yes, yes) to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END, endpoint: READ_END, data: [1], count: 1}, yes, yes) to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: "bogus", endpoint: READ_END, data: [1], count: 1, seq: 0, ok: yes, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0}, yes, yes) to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END, endpoint: WRITE_END, data: [1], count: 1, seq: 0, ok: yes, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0}, yes, yes) to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END, endpoint: READ_END, data: [1], count: 1, seq: 0, ok: yes, written: 0, remaining: 0, eof: yes, reason: "eof", signal: 0}, yes, yes) to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END, endpoint: READ_END, data: [1], count: 1, seq: 0, ok: yes, written: 0, remaining: -1, eof: no, reason: "ok", signal: 0}, yes, yes) to be nothing
    expect SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END, endpoint: READ_END, data: [1], count: 1, seq: 0, ok: yes, written: 1, remaining: 0, eof: no, reason: "ok", signal: 0}, yes, yes) to be nothing
    set valid to SimKpipe.kp_completion_normalize_core({tid: 1, kind: READ_END, endpoint: READ_END, data: [1], count: 1, seq: 0, ok: yes, written: 0, remaining: 0, eof: no, reason: "ok", signal: 0}, yes, yes)
    expect is_record(valid) to be yes
    expect valid.data to be [1]
end

test "kpipe-ringbuf: deep copy mixed nested worst-case stays bounded at the node limit"
    import SimKpipe
    set leaf_block to SimKpipe.kp_zero_list(1023)
    set source to []
    set i to 0
    while i < 64
        set source to push(source, leaf_block)
        set i to i + 1
    end
    set copied to SimKpipe.kp_list_deep_copy(source)
    expect length(copied) to be 64
    expect length(copied[0]) to be 1023
    expect copied[0][0] to be 0
    expect copied[63][1022] to be 0
    set changed to SimKpipe.kp_list_set(copied[0], 0, 7)
    expect changed[0] to be 7
    expect copied[0][0] to be 0
    expect source[0][0] to be 0
    set scalar_plus_one to chain(source, [1])
    expect SimKpipe.kp_list_deep_copy(scalar_plus_one) to be []
    set nested_plus_one to chain(source, [[]])
    expect SimKpipe.kp_list_deep_copy(nested_plus_one) to be []
    set aliased_overflow to [leaf_block, leaf_block, leaf_block]
    expect SimKpipe.kp_list_deep_copy_state(aliased_overflow, 0, {nodes: 65536 - 3070, truncated: no}) to be []
    set exact_prefill to SimKpipe.kp_list_deep_copy_state([1, [2]], 0, {nodes: KPIPE_MAX_COPY_NODES - 3, truncated: no})
    expect exact_prefill to be [1, [2]]
end

test "kpipe-ringbuf: deep copy enforces depth boundaries and malformed state safely"
    import SimKpipe
    set allowed to 7
    set i to 0
    while i < KPIPE_MAX_COPY_DEPTH
        set allowed to push([], allowed)
        set i to i + 1
    end
    expect SimKpipe.kp_list_deep_copy(allowed) to be allowed
    set maxed to push([], allowed)
    expect SimKpipe.kp_list_deep_copy(maxed) to be maxed
    set too_deep to push([], maxed)
    expect SimKpipe.kp_list_deep_copy(too_deep) to be []
    expect SimKpipe.kp_list_deep_copy_state([1], KPIPE_MAX_COPY_DEPTH, {nodes: 0, truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([[1]], KPIPE_MAX_COPY_DEPTH, {nodes: 0, truncated: no}) to be []
    expect SimKpipe.kp_list_deep_copy([[], [[], [1, 2]], []]) to be [[], [[], [1, 2]], []]
    expect SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: "bad", truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: -5, truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: 1.5, truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: "bad", truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: nothing, truncated: "no"}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([1], "bad", {nodes: 0, truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([1], nothing, {nodes: 0, truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state([1], -3, {nodes: 0, truncated: no}) to be [1]
    expect SimKpipe.kp_list_deep_copy_state(nothing, 0, {nodes: 0, truncated: no}) to be []
    expect SimKpipe.kp_list_deep_copy_state([1], 0, nothing) to be []
    expect SimKpipe.kp_list_deep_copy_state([1], KPIPE_MAX_COPY_DEPTH + 1, {nodes: 0, truncated: no}) to be []
    expect SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: KPIPE_MAX_COPY_NODES, truncated: no}) to be []
    expect SimKpipe.kp_list_deep_copy_state([1], 0, {nodes: 0, truncated: yes}) to be []
end

test "kpipe-ringbuf: malformed scalars harden saturating add and pending service"
    import SimKpipe
    expect SimKpipe.kp_safe_saturating_add(5, "bad") to be 5
    expect SimKpipe.kp_safe_saturating_add(5, nothing) to be 5
    expect SimKpipe.kp_safe_saturating_add(5, -3) to be 5
    expect SimKpipe.kp_safe_saturating_add(KPIPE_MAX_SAFE_INTEGER, 1) to be KPIPE_MAX_SAFE_INTEGER
    expect SimKpipe.kp_safe_saturating_add("bad", 3) to be 3
    set pending to {
        kind: "kpipe",
        capacity: 4,
        buffer: SimKpipe.kpipe_ring_new(4),
        read_fd: 10,
        write_fd: 11,
        read_open: yes,
        write_open: yes,
        closed: no,
        read_waiters: "bad",
        write_waiters: nothing,
        completions: [],
        completions_dropped: 0,
        reads: 0,
        writes: 0,
        bytes_read: 0,
        bytes_written: 0,
        eofs: 0,
        epipes: 0,
        blocked_reads: 0,
        blocked_writes: 0,
        woken_readers: 0,
        woken_writers: 0,
        atomic_writes: 0,
        partial_writes: 0,
        sigpipe_pending: 0,
        last_reason: "",
        next_seq: 0,
        queued_budget: KPIPE_MAX_PIPE_QUEUED_BYTES,
        completion_budget: KPIPE_MAX_PIPE_COMPLETION_BYTES
    }
    expect SimKpipe.kpipe_service_pending(pending) to be pending
    set typed to SimKpipe.kpipe_new(4)
    expect SimKpipe.kpipe_service_pending(typed).kind to be "kpipe"
end


test "kpipe-ringbuf: aliased pipe snapshots cannot bypass table budgets after saturation"
    import SimKpipe
    set mb to [0]
    set k to 0
    while k < 20
        set mb to chain(mb, mb)
        set k to k + 1
    end
    expect length(mb) to be KPIPE_MAX_PIPE_QUEUED_BYTES
    set pipes to []
    set i to 0
    while i < 4
        set full to SimKpipe.kpipe_new_with_fds(4, i * 2, i * 2 + 1)
        set full.write_waiters to [{tid: 7001 + i, data: mb, offset: 0, seq: 0}]
        set pipes to push(pipes, full)
        set i to i + 1
    end
    set empty to SimKpipe.kpipe_new_with_fds(4, 8, 9)
    set pipes to push(pipes, empty)
    set table to {
        kind: "kpipe_table",
        capacity: 8,
        pipes: pipes,
        free_fds: [],
        next_fd: 10,
        created: 5,
        closed: 0,
        sigpipes: 0
    }
    set alias to empty
    expect SimKpipe.kp_pipe_reset_budgets(empty) to be nothing
    expect empty.queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect alias.completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    set normalized to SimKpipe.kp_table_normalize(table)
    expect is_record(normalized) to be yes
    expect normalized.pipes[4].queued_budget to be 0
    expect normalized.pipes[4].completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    set written to SimKpipe.kpipe_table_write(normalized, 9, [9])
    expect written.ok to be yes
    expect is_record(written.table) to be yes
    expect written.pipe.queued_budget to be 0
    expect written.pipe.completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect written.table.pipes[4].queued_budget to be 0
    expect written.table.pipes[4].completion_budget to be KPIPE_MAX_PIPE_COMPLETION_BYTES
    expect normalized.pipes[4].queued_budget to be 0
    expect empty.queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
    expect alias.queued_budget to be KPIPE_MAX_PIPE_QUEUED_BYTES
end

test "kpipe-ringbuf: remaining public entry points fail closed on malformed and boundary inputs"
    import SimKpipe
    set first_default to SimKpipe.kpipe_ring_new_default()
    set second_default to SimKpipe.kpipe_ring_new_default()
    set wrote_default to SimKpipe.kpipe_ring_write(first_default, [9])
    expect wrote_default.ok to be yes
    expect SimKpipe.kpipe_ring_count(second_default) to be 0

    set open_pipe to SimKpipe.kpipe_new_with_fds(4, 2, 3)
    set reaped_pipe to SimKpipe.kpipe_new_with_fds(4, 0, 1)
    set reaped_pipe.read_open to no
    set reaped_pipe.write_open to no
    set reaped_pipe.closed to yes
    set reap_table to {
        kind: "kpipe_table",
        capacity: 4,
        pipes: [reaped_pipe, open_pipe],
        free_fds: [],
        next_fd: 4,
        created: 2,
        closed: 1,
        sigpipes: 0
    }
    set reaped to SimKpipe.kpipe_table_reap(reap_table)
    expect is_record(reaped) to be yes
    expect SimKpipe.kpipe_table_count(reaped) to be 1
    expect reaped.pipes[0].read_fd to be 2
    expect reaped.free_fds to be [0, 1]
    expect SimKpipe.kpipe_table_reap({pipes: [], free_fds: [-1]}) to be nothing

    set table to SimKpipe.kpipe_table_new(2)
    set opened to SimKpipe.kpipe_table_open(table, 4)
    set bad_count to SimKpipe.kpipe_table_read(opened.table, opened.read_fd, -1)
    expect bad_count.ok to be no
    expect bad_count.reason to be "bad_count"
    expect bad_count.count to be 0
    expect SimKpipe.kpipe_table_count(bad_count.table) to be 1
    set bad_write to SimKpipe.kpipe_write_nonblock(opened.pipe, [999])
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_byte"
    expect SimKpipe.kpipe_buffered(bad_write.pipe) to be 0
    set not_list to SimKpipe.kpipe_write_nonblock(opened.pipe, "scalar")
    expect not_list.ok to be no
    expect not_list.reason to be "bad_data"
    expect SimKpipe.kpipe_buffered(not_list.pipe) to be 0

    set wrong_write to SimKpipe.kpipe_table_write_block(opened.table, opened.read_fd, [1], 12)
    expect wrong_write.ok to be no
    expect wrong_write.reason to be "wrong_end"
    expect wrong_write.blocked to be no
    set wrong_read to SimKpipe.kpipe_table_read_block(opened.table, opened.write_fd, 1, 13)
    expect wrong_read.ok to be no
    expect wrong_read.reason to be "wrong_end"
    expect wrong_read.blocked to be no
    set no_completion to SimKpipe.kpipe_table_take_completion(opened.table, opened.read_fd, 13, 0)
    expect no_completion.ok to be no
    expect no_completion.reason to be "no_result"
    expect SimKpipe.kpipe_table_count(no_completion.table) to be 1

    set closed_write to SimKpipe.kpipe_table_close(opened.table, opened.write_fd)
    expect closed_write.ok to be yes
    set eof_read to SimKpipe.kpipe_table_read(closed_write.table, opened.read_fd, 1)
    expect eof_read.ok to be yes
    expect eof_read.reason to be "eof"
    expect eof_read.eof to be yes
    expect eof_read.count to be 0
end
