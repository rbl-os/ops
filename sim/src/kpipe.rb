module SimKpipe
    constant KPIPE_DEFAULT_CAPACITY to 4096
    constant KPIPE_BUF to 4096
    constant KPIPE_MAX_PIPES to 64
    constant KPIPE_DEFAULT_TABLE_CAPACITY to 16
    constant KPIPE_MAX_CAPACITY to 65536
    constant KPIPE_RING_CHUNK to 256
    constant KPIPE_MAX_WAITERS to 256
    constant KPIPE_MAX_COMPLETIONS to 256
    constant KPIPE_MAX_WAITER_BYTES to 1048576
    constant KPIPE_FD_MAX to 1073741824
    constant KPIPE_FD_INVALID to -1

    constant READ_END to "read"
    constant WRITE_END to "write"

    constant SIGPIPE to 13

    to kp_list_set(kp001_items, kp001_index, kp001_value)
        set kp001_out to []
        set kp001_i to 0
        for each kp001_item in kp001_items
            if kp001_i is kp001_index then
                set kp001_out to push(kp001_out, kp001_value)
            else
                set kp001_out to push(kp001_out, kp001_item)
            end
            set kp001_i to kp001_i + 1
        end
        give back kp001_out
    end

    to kp_list_remove_at(kp002_items, kp002_index)
        set kp002_out to []
        set kp002_i to 0
        for each kp002_item in kp002_items
            if kp002_i is not kp002_index then
                set kp002_out to push(kp002_out, kp002_item)
            end
            set kp002_i to kp002_i + 1
        end
        give back kp002_out
    end

    to kp_list_slice_from(kp003_items, kp003_start)
        set kp003_out to []
        set kp003_i to kp003_start
        if kp003_i < 0 then
            set kp003_i to 0
        end
        while kp003_i < length(kp003_items)
            set kp003_out to push(kp003_out, kp003_items[kp003_i])
            set kp003_i to kp003_i + 1
        end
        give back kp003_out
    end

    to kp_is_integer(kp004_value)
        if is_number(kp004_value) is no then
            give back no
        end
        if kp004_value is not kp004_value then
            give back no
        end
        if floor(kp004_value) is not kp004_value then
            give back no
        end
        give back yes
    end

    to kp_clamp_positive(kp004_value, kp004_fallback)
        if kp_is_integer(kp004_value) is no then
            give back kp004_fallback
        end
        if kp004_value <= 0 then
            give back kp004_fallback
        end
        give back kp004_value
    end

    to kp_clamp_capacity(kp004_value)
        set kp004_size to kp_clamp_positive(kp004_value, KPIPE_DEFAULT_CAPACITY)
        if kp004_size > KPIPE_MAX_CAPACITY then
            give back KPIPE_MAX_CAPACITY
        end
        give back kp004_size
    end

    to kp_clamp_table_capacity(kp004_value)
        set kp004_size to kp_clamp_positive(kp004_value, KPIPE_DEFAULT_TABLE_CAPACITY)
        if kp004_size > KPIPE_MAX_PIPES then
            give back KPIPE_MAX_PIPES
        end
        give back kp004_size
    end

    to kp_data_len(kp004_data)
        if is_list(kp004_data) is no then
            give back 0
        end
        give back length(kp004_data)
    end

    to kp_ensure_count(kp004_value)
        if kp_is_integer(kp004_value) is no then
            give back 0
        end
        if kp004_value < 0 then
            give back 0
        end
        give back kp004_value
    end

    to kp_zero_list(kp005_count)
        set kp005_remaining to kp_ensure_count(kp005_count)
        set kp005_out to []
        set kp005_block to [0]
        while kp005_remaining > 0
            if kp005_remaining mod 2 is 1 then
                set kp005_out to chain(kp005_out, kp005_block)
            end
            set kp005_remaining to floor(kp005_remaining / 2)
            if kp005_remaining > 0 then
                set kp005_block to chain(kp005_block, kp005_block)
            end
        end
        give back kp005_out
    end

    to kp_bytes_valid(kp006_data)
        if is_list(kp006_data) is no then
            give back no
        end
        give back kp_bytes_valid_prefix(kp006_data, length(kp006_data))
    end

    to kp_bytes_valid_prefix(kp006_data, kp006_count)
        give back kp_bytes_valid_range(kp006_data, 0, kp006_count)
    end

    to kp_bytes_valid_range(kp006_data, kp006_start, kp006_count)
        if is_list(kp006_data) is no then
            give back no
        end
        set kp006_begin to kp_ensure_count(kp006_start)
        if kp006_begin > length(kp006_data) then
            set kp006_begin to length(kp006_data)
        end
        set kp006_limit to kp_ensure_count(kp006_count)
        if kp006_begin + kp006_limit > length(kp006_data) then
            set kp006_limit to length(kp006_data) - kp006_begin
        end
        set kp006_i to 0
        while kp006_i < kp006_limit
            set kp006_byte to kp006_data[kp006_begin + kp006_i]
            if kp_is_integer(kp006_byte) is no then
                give back no
            end
            if kp006_byte < 0 or kp006_byte > 255 then
                give back no
            end
            set kp006_i to kp006_i + 1
        end
        give back yes
    end

    to kpipe_ring_new(kp010_capacity)
        set kp010_size to kp_clamp_capacity(kp010_capacity)
        set kp010_chunked to no
        set kp010_chunks to []
        if kp010_size > KPIPE_BUF then
            set kp010_chunked to yes
            set kp010_chunk_count to floor((kp010_size + KPIPE_RING_CHUNK - 1) / KPIPE_RING_CHUNK)
            set kp010_chunks to map(enumerate(kp_zero_list(kp010_chunk_count)), to (kp010_pair)
                set kp010_chunk_index to kp010_pair[0]
                set kp010_chunk_len to KPIPE_RING_CHUNK
                if kp010_chunk_index is kp010_chunk_count - 1 then
                    set kp010_chunk_len to kp010_size - kp010_chunk_index * KPIPE_RING_CHUNK
                end
                give back kp_zero_list(kp010_chunk_len)
            end)
        end
        give back {
            kind: "kpipe_ring",
            capacity: kp010_size,
            buffer: kp_zero_list(kp010_size),
            chunked: kp010_chunked,
            chunk_size: KPIPE_RING_CHUNK,
            chunks: kp010_chunks,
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
    end

    to kpipe_ring_make(kp011_capacity)
        give back kpipe_ring_new(kp011_capacity)
    end

    to kpipe_ring_new_default()
        give back kpipe_ring_new(KPIPE_DEFAULT_CAPACITY)
    end

    to kpipe_ring_capacity(kp012_ring)
        give back kp012_ring.capacity
    end

    to kpipe_ring_count(kp013_ring)
        give back kp013_ring.count
    end

    to kpipe_ring_free(kp014_ring)
        give back kp014_ring.capacity - kp014_ring.count
    end

    to kpipe_ring_is_empty(kp015_ring)
        if kp015_ring.count is 0 then
            give back yes
        end
        give back no
    end

    to kpipe_ring_is_full(kp016_ring)
        if kp016_ring.count >= kp016_ring.capacity then
            give back yes
        end
        give back no
    end

    to kp_ring_write_at(kp020_ring, kp020_data, kp020_start)
        if is_list(kp020_data) is no then
            give back {
                ok: no,
                ring: kp020_ring,
                written: 0,
                remaining: 0,
                reason: "bad_data"
            }
        end
        set kp020_begin to kp_ensure_count(kp020_start)
        if kp020_begin > length(kp020_data) then
            set kp020_begin to length(kp020_data)
        end
        set kp020_total to length(kp020_data) - kp020_begin
        set kp020_free to kpipe_ring_free(kp020_ring)
        set kp020_take to kp020_total
        if kp020_take > kp020_free then
            set kp020_take to kp020_free
        end
        if kp_bytes_valid_range(kp020_data, kp020_begin, kp020_take) is no then
            give back {
                ok: no,
                ring: kp020_ring,
                written: 0,
                remaining: kp020_total,
                reason: "bad_byte"
            }
        end
        set kp020_end to kp020_ring.tail + kp020_take
        if kp020_ring.chunked is no then
            set kp020_new_buffer to map(enumerate(kp020_ring.buffer), to (kp020_pair)
                set kp020_index to kp020_pair[0]
                set kp020_value to kp020_pair[1]
                if kp020_take > 0 then
                    if kp020_index >= kp020_ring.tail and kp020_index < kp020_end then
                        set kp020_value to kp020_data[kp020_begin + kp020_index - kp020_ring.tail]
                    else if kp020_end > kp020_ring.capacity and kp020_index < kp020_end - kp020_ring.capacity then
                        set kp020_value to kp020_data[kp020_begin + kp020_ring.capacity - kp020_ring.tail + kp020_index]
                    end
                end
                give back kp020_value
            end)
            set kp020_ring.buffer to kp020_new_buffer
        else
            set kp020_remaining to kp020_take
            set kp020_offset to 0
            while kp020_remaining > 0
                set kp020_slot to (kp020_ring.tail + kp020_offset) mod kp020_ring.capacity
                set kp020_chunk_index to floor(kp020_slot / kp020_ring.chunk_size)
                set kp020_chunk_start to kp020_chunk_index * kp020_ring.chunk_size
                set kp020_old_chunk to kp020_ring.chunks[kp020_chunk_index]
                set kp020_chunk_len to length(kp020_old_chunk)
                set kp020_within to kp020_slot - kp020_chunk_start
                set kp020_seg to kp020_remaining
                if kp020_seg > kp020_chunk_len - kp020_within then
                    set kp020_seg to kp020_chunk_len - kp020_within
                end
                set kp020_new_chunk to map(enumerate(kp020_old_chunk), to (kp020_pair)
                    set kp020_local to kp020_pair[0]
                    set kp020_value to kp020_pair[1]
                    if kp020_local >= kp020_within and kp020_local < kp020_within + kp020_seg then
                        set kp020_value to kp020_data[kp020_begin + kp020_offset + kp020_local - kp020_within]
                    end
                    give back kp020_value
                end)
                set kp020_ring.chunks to kp_list_set(kp020_ring.chunks, kp020_chunk_index, kp020_new_chunk)
                set kp020_offset to kp020_offset + kp020_seg
                set kp020_remaining to kp020_remaining - kp020_seg
            end
        end
        set kp020_next to (kp020_ring.tail + kp020_take) mod kp020_ring.capacity
        set kp020_ring.tail to kp020_next
        if kp020_take > 0 and kp020_end >= kp020_ring.capacity then
            set kp020_ring.write_wraps to kp020_ring.write_wraps + 1
        end
        set kp020_ring.count to kp020_ring.count + kp020_take
        if kp020_ring.count > kp020_ring.high_water then
            set kp020_ring.high_water to kp020_ring.count
        end
        set kp020_ring.bytes_written to kp020_ring.bytes_written + kp020_take
        if kp020_take > 0 then
            set kp020_ring.writes to kp020_ring.writes + 1
        end
        set kp020_reason to "ok"
        if kp020_take < kp020_total then
            set kp020_ring.full_count to kp020_ring.full_count + 1
            if kp020_take is 0 then
                set kp020_reason to "full"
            else
                set kp020_reason to "partial"
            end
        end
        set kp020_ok to yes
        if kp020_take is 0 and kp020_total > 0 then
            set kp020_ok to no
        end
        give back {
            ok: kp020_ok,
            ring: kp020_ring,
            written: kp020_take,
            remaining: kp020_total - kp020_take,
            reason: kp020_reason
        }
    end

    to kpipe_ring_write(kp020_ring, kp020_data)
        give back kp_ring_write_at(kp020_ring, kp020_data, 0)
    end

    to kp_ring_slot_value(kp021_ring, kp021_slot)
        if kp021_ring.chunked is no then
            give back kp021_ring.buffer[kp021_slot]
        end
        set kp021_chunk_index to floor(kp021_slot / kp021_ring.chunk_size)
        set kp021_local to kp021_slot - kp021_chunk_index * kp021_ring.chunk_size
        give back kp021_ring.chunks[kp021_chunk_index][kp021_local]
    end

    to kpipe_ring_read(kp021_ring, kp021_count)
        set kp021_want to kp_ensure_count(kp021_count)
        set kp021_take to kp021_want
        if kp021_take > kp021_ring.count then
            set kp021_take to kp021_ring.count
        end
        set kp021_data to map(enumerate(kp_zero_list(kp021_take)), to (kp021_pair)
            set kp021_slot to (kp021_ring.head + kp021_pair[0]) mod kp021_ring.capacity
            give back kp_ring_slot_value(kp021_ring, kp021_slot)
        end)
        set kp021_wrap to kp021_ring.head + kp021_take
        set kp021_ring.head to kp021_wrap mod kp021_ring.capacity
        if kp021_take > 0 and kp021_wrap >= kp021_ring.capacity then
            set kp021_ring.read_wraps to kp021_ring.read_wraps + 1
        end
        set kp021_ring.count to kp021_ring.count - kp021_take
        set kp021_ring.bytes_read to kp021_ring.bytes_read + kp021_take
        if kp021_take > 0 then
            set kp021_ring.reads to kp021_ring.reads + 1
        end
        if kp021_take is 0 and kp021_want > 0 then
            set kp021_ring.empty_count to kp021_ring.empty_count + 1
            give back {
                ok: no,
                ring: kp021_ring,
                data: [],
                count: 0,
                remaining: 0,
                reason: "empty"
            }
        end
        give back {
            ok: yes,
            ring: kp021_ring,
            data: kp021_data,
            count: kp021_take,
            remaining: kp021_ring.count,
            reason: "ok"
        }
    end

    to kpipe_ring_peek(kp022_ring, kp022_count)
        set kp022_want to kp_ensure_count(kp022_count)
        set kp022_take to kp022_want
        if kp022_take > kp022_ring.count then
            set kp022_take to kp022_ring.count
        end
        set kp022_data to map(enumerate(kp_zero_list(kp022_take)), to (kp022_pair)
            set kp022_slot to (kp022_ring.head + kp022_pair[0]) mod kp022_ring.capacity
            give back kp_ring_slot_value(kp022_ring, kp022_slot)
        end)
        give back {
            ok: yes,
            ring: kp022_ring,
            data: kp022_data,
            count: kp022_take,
            remaining: kp022_ring.count,
            reason: "ok"
        }
    end

    to kpipe_ring_to_list(kp023_ring)
        set kp023_peeked to kpipe_ring_peek(kp023_ring, kp023_ring.count)
        give back kp023_peeked.data
    end

    to kpipe_ring_clear(kp024_ring)
        set kp024_ring.buffer to kp_zero_list(kp024_ring.capacity)
        if kp024_ring.chunked is yes then
            set kp024_ring.chunks to map(enumerate(kp024_ring.chunks), to (kp024_pair)
                give back kp_zero_list(length(kp024_pair[1]))
            end)
        end
        set kp024_ring.head to 0
        set kp024_ring.tail to 0
        set kp024_ring.count to 0
        give back kp024_ring
    end

    to kpipe_ring_write_byte(kp025_ring, kp025_byte)
        give back kpipe_ring_write(kp025_ring, [kp025_byte])
    end

    to kpipe_ring_read_byte(kp026_ring)
        set kp026_result to kpipe_ring_read(kp026_ring, 1)
        set kp026_byte to nothing
        if kp026_result.count is 1 then
            set kp026_byte to kp026_result.data[0]
        end
        give back {
            ok: kp026_result.ok,
            ring: kp026_result.ring,
            byte: kp026_byte,
            reason: kp026_result.reason
        }
    end

    to kpipe_new(kp030_capacity)
        set kp030_size to kp_clamp_capacity(kp030_capacity)
        give back {
            kind: "kpipe",
            capacity: kp030_size,
            buffer: kpipe_ring_new(kp030_size),
            read_fd: 0,
            write_fd: 1,
            read_open: yes,
            write_open: yes,
            closed: no,
            read_waiters: [],
            write_waiters: [],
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
            last_reason: ""
        }
    end

    to kpipe_make(kp031_capacity)
        give back kpipe_new(kp031_capacity)
    end

    to kpipe_new_with_fds(kp032_capacity, kp032_read_fd, kp032_write_fd)
        set kp032_pipe to kpipe_new(kp032_capacity)
        set kp032_pipe.read_fd to kp032_read_fd
        set kp032_pipe.write_fd to kp032_write_fd
        give back kp032_pipe
    end

    to kpipe_capacity(kp033_pipe)
        give back kp033_pipe.capacity
    end

    to kpipe_buffered(kp034_pipe)
        give back kp034_pipe.buffer.count
    end

    to kpipe_free(kp035_pipe)
        give back kpipe_ring_free(kp035_pipe.buffer)
    end

    to kpipe_is_empty(kp036_pipe)
        give back kpipe_ring_is_empty(kp036_pipe.buffer)
    end

    to kpipe_is_full(kp037_pipe)
        give back kpipe_ring_is_full(kp037_pipe.buffer)
    end

    to kpipe_read_open(kp038_pipe)
        give back kp038_pipe.read_open
    end

    to kpipe_write_open(kp039_pipe)
        give back kp039_pipe.write_open
    end

    to kpipe_is_closed(kp040_pipe)
        give back kp040_pipe.closed
    end

    to kpipe_read_waiters(kp041_pipe)
        give back length(kp041_pipe.read_waiters)
    end

    to kpipe_write_waiters(kp042_pipe)
        give back length(kp042_pipe.write_waiters)
    end

    to kpipe_completion_count(kp043_pipe)
        give back length(kp043_pipe.completions)
    end

    to kpipe_stats(kp044_pipe)
        give back {
            capacity: kp044_pipe.capacity,
            buffered: kp044_pipe.buffer.count,
            reads: kp044_pipe.reads,
            writes: kp044_pipe.writes,
            bytes_read: kp044_pipe.bytes_read,
            bytes_written: kp044_pipe.bytes_written,
            eofs: kp044_pipe.eofs,
            epipes: kp044_pipe.epipes,
            blocked_reads: kp044_pipe.blocked_reads,
            blocked_writes: kp044_pipe.blocked_writes,
            woken_readers: kp044_pipe.woken_readers,
            woken_writers: kp044_pipe.woken_writers,
            read_waiters: length(kp044_pipe.read_waiters),
            write_waiters: length(kp044_pipe.write_waiters),
            completions: length(kp044_pipe.completions),
            completions_dropped: kp044_pipe.completions_dropped,
            atomic_writes: kp044_pipe.atomic_writes,
            partial_writes: kp044_pipe.partial_writes,
            sigpipe_pending: kp044_pipe.sigpipe_pending,
            high_water: kp044_pipe.buffer.high_water,
            read_wraps: kp044_pipe.buffer.read_wraps,
            write_wraps: kp044_pipe.buffer.write_wraps
        }
    end

    to kp_completions_full(kp045_pipe)
        if length(kp045_pipe.completions) >= KPIPE_MAX_COMPLETIONS then
            give back yes
        end
        give back no
    end

    to kpipe_add_completion(kp045_pipe, kp045_completion)
        if is_list(kp045_pipe.completions) is no then
            set kp045_pipe.completions to []
        end
        if kp_completions_full(kp045_pipe) is yes then
            set kp045_pipe.completions_dropped to kp045_pipe.completions_dropped + 1
            give back kp045_pipe
        end
        set kp045_pipe.completions to push(kp045_pipe.completions, kp045_completion)
        give back kp045_pipe
    end

    to kpipe_service_readers(kp050_pipe)
        set kp050_progress to yes
        while kp050_progress is yes and length(kp050_pipe.read_waiters) > 0 and kp050_pipe.buffer.count > 0
            set kp050_progress to no
            if kp_completions_full(kp050_pipe) is yes then
                set kp050_progress to no
            else
                set kp050_waiter to kp050_pipe.read_waiters[0]
                set kp050_pipe.read_waiters to kp_list_remove_at(kp050_pipe.read_waiters, 0)
                set kp050_result to kpipe_ring_read(kp050_pipe.buffer, kp050_waiter.count)
                set kp050_pipe.buffer to kp050_result.ring
                if kp050_result.count > 0 then
                    set kp050_pipe.reads to kp050_pipe.reads + 1
                    set kp050_pipe.bytes_read to kp050_pipe.bytes_read + kp050_result.count
                    set kp050_pipe.woken_readers to kp050_pipe.woken_readers + 1
                end
                set kp050_pipe.last_reason to "ok"
                set kp050_pipe to kpipe_add_completion(kp050_pipe, {
                    tid: kp050_waiter.tid,
                    kind: READ_END,
                    ok: yes,
                    data: kp050_result.data,
                    count: kp050_result.count,
                    remaining: kp050_result.remaining,
                    eof: no,
                    reason: "ok"
                })
                set kp050_progress to yes
            end
        end
        give back kp050_pipe
    end

    to kpipe_service_writers(kp051_pipe)
        set kp051_progress to yes
        while kp051_progress is yes and length(kp051_pipe.write_waiters) > 0
            set kp051_progress to no
            if kp_completions_full(kp051_pipe) is yes then
                set kp051_progress to no
            else
                set kp051_waiter to kp051_pipe.write_waiters[0]
                set kp051_offset to kp051_waiter.offset
                if kp051_offset is nothing then
                    set kp051_offset to 0
                end
                set kp051_total to length(kp051_waiter.data) - kp051_offset
                set kp051_limit to KPIPE_BUF
                if kp051_pipe.capacity < kp051_limit then
                    set kp051_limit to kp051_pipe.capacity
                end
                if kp051_total is 0 then
                    set kp051_pipe.write_waiters to kp_list_remove_at(kp051_pipe.write_waiters, 0)
                    set kp051_pipe.woken_writers to kp051_pipe.woken_writers + 1
                    set kp051_pipe to kpipe_add_completion(kp051_pipe, {
                        tid: kp051_waiter.tid,
                        kind: WRITE_END,
                        ok: yes,
                        written: kp051_waiter.written,
                        remaining: 0,
                        reason: "ok",
                        signal: 0
                    })
                    set kp051_progress to yes
                else if kp051_total <= kp051_limit and kp051_total > kpipe_ring_free(kp051_pipe.buffer) then
                    set kp051_progress to no
                else if kpipe_ring_free(kp051_pipe.buffer) <= 0 then
                    set kp051_progress to no
                else
                    set kp051_result to kp_ring_write_at(kp051_pipe.buffer, kp051_waiter.data, kp051_offset)
                    set kp051_pipe.buffer to kp051_result.ring
                    if kp051_result.reason is "bad_byte" then
                        set kp051_pipe.write_waiters to kp_list_remove_at(kp051_pipe.write_waiters, 0)
                        set kp051_pipe.woken_writers to kp051_pipe.woken_writers + 1
                        set kp051_pipe.last_reason to "bad_byte"
                        set kp051_pipe to kpipe_add_completion(kp051_pipe, {
                            tid: kp051_waiter.tid,
                            kind: WRITE_END,
                            ok: no,
                            written: kp051_waiter.written,
                            remaining: kp051_total,
                            reason: "bad_byte",
                            signal: 0
                        })
                        set kp051_progress to yes
                    else
                        if kp051_result.written > 0 then
                            set kp051_pipe.writes to kp051_pipe.writes + 1
                            set kp051_pipe.bytes_written to kp051_pipe.bytes_written + kp051_result.written
                            if kp051_total <= kp051_limit then
                                set kp051_pipe.atomic_writes to kp051_pipe.atomic_writes + 1
                            else if kp051_result.written < kp051_total then
                                set kp051_pipe.partial_writes to kp051_pipe.partial_writes + 1
                            end
                        end
                        set kp051_waiter.written to kp051_waiter.written + kp051_result.written
                        if kp051_result.remaining is 0 then
                            set kp051_pipe.write_waiters to kp_list_remove_at(kp051_pipe.write_waiters, 0)
                            set kp051_pipe.woken_writers to kp051_pipe.woken_writers + 1
                            set kp051_pipe.last_reason to "ok"
                            set kp051_pipe to kpipe_add_completion(kp051_pipe, {
                                tid: kp051_waiter.tid,
                                kind: WRITE_END,
                                ok: yes,
                                written: kp051_waiter.written,
                                remaining: 0,
                                reason: "ok",
                                signal: 0
                            })
                            set kp051_progress to yes
                        else
                            set kp051_waiter.offset to kp051_offset + kp051_result.written
                            set kp051_pipe.write_waiters to kp_list_set(kp051_pipe.write_waiters, 0, kp051_waiter)
                            set kp051_progress to no
                        end
                    end
                end
            end
        end
        set kp051_pipe to kpipe_service_readers(kp051_pipe)
        give back kp051_pipe
    end

    to kpipe_service_closed(kp049_pipe)
        if kp049_pipe.read_open is no then
            while length(kp049_pipe.read_waiters) > 0 and kp_completions_full(kp049_pipe) is no
                set kp049_reader to kp049_pipe.read_waiters[0]
                set kp049_pipe.read_waiters to kp_list_remove_at(kp049_pipe.read_waiters, 0)
                set kp049_pipe to kpipe_add_completion(kp049_pipe, {
                    tid: kp049_reader.tid,
                    kind: READ_END,
                    ok: no,
                    data: [],
                    count: 0,
                    remaining: 0,
                    eof: no,
                    reason: "bad_fd"
                })
            end
            while length(kp049_pipe.write_waiters) > 0 and kp_completions_full(kp049_pipe) is no
                set kp049_writer to kp049_pipe.write_waiters[0]
                set kp049_pipe.write_waiters to kp_list_remove_at(kp049_pipe.write_waiters, 0)
                set kp049_pipe.epipes to kp049_pipe.epipes + 1
                set kp049_pipe.sigpipe_pending to kp049_pipe.sigpipe_pending + 1
                set kp049_pipe to kpipe_add_completion(kp049_pipe, {
                    tid: kp049_writer.tid,
                    kind: WRITE_END,
                    ok: no,
                    written: kp049_writer.written,
                    remaining: length(kp049_writer.data),
                    reason: "broken_pipe",
                    signal: SIGPIPE
                })
            end
        end
        if kp049_pipe.write_open is no then
            while length(kp049_pipe.write_waiters) > 0 and kp_completions_full(kp049_pipe) is no
                set kp049_closing_writer to kp049_pipe.write_waiters[0]
                set kp049_pipe.write_waiters to kp_list_remove_at(kp049_pipe.write_waiters, 0)
                set kp049_pipe to kpipe_add_completion(kp049_pipe, {
                    tid: kp049_closing_writer.tid,
                    kind: WRITE_END,
                    ok: no,
                    written: kp049_closing_writer.written,
                    remaining: length(kp049_closing_writer.data),
                    reason: "bad_fd",
                    signal: 0
                })
            end
            set kp049_pipe to kpipe_service_readers(kp049_pipe)
            while length(kp049_pipe.read_waiters) > 0 and kp_completions_full(kp049_pipe) is no
                set kp049_waiter to kp049_pipe.read_waiters[0]
                set kp049_pipe.read_waiters to kp_list_remove_at(kp049_pipe.read_waiters, 0)
                set kp049_pipe.eofs to kp049_pipe.eofs + 1
                set kp049_pipe.woken_readers to kp049_pipe.woken_readers + 1
                set kp049_pipe to kpipe_add_completion(kp049_pipe, {
                    tid: kp049_waiter.tid,
                    kind: READ_END,
                    ok: yes,
                    data: [],
                    count: 0,
                    remaining: 0,
                    eof: yes,
                    reason: "eof"
                })
            end
        end
        give back kp049_pipe
    end

    to kpipe_service_pending(kp049b_pipe)
        if kp049b_pipe.read_open is yes and kp049b_pipe.write_open is yes then
            set kp049b_pipe to kpipe_service_writers(kp049b_pipe)
        else
            set kp049b_pipe to kpipe_service_closed(kp049b_pipe)
        end
        give back kp049b_pipe
    end

    to kpipe_write(kp052_pipe, kp052_data)
        if is_list(kp052_data) is no then
            set kp052_pipe.last_reason to "bad_data"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: 0,
                reason: "bad_data",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        set kp052_total to length(kp052_data)
        set kp052_free to kpipe_ring_free(kp052_pipe.buffer)
        set kp052_limit to KPIPE_BUF
        if kp052_pipe.capacity < kp052_limit then
            set kp052_limit to kp052_pipe.capacity
        end
        set kp052_validate to kp052_total
        if kp052_total <= kp052_limit and kp052_total > kp052_free then
            set kp052_validate to 0
        else if kp052_validate > kp052_free then
            set kp052_validate to kp052_free
        end
        if kp_bytes_valid_prefix(kp052_data, kp052_validate) is no then
            set kp052_pipe.last_reason to "bad_byte"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: kp052_total,
                reason: "bad_byte",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        if kp052_pipe.write_open is no then
            set kp052_pipe.last_reason to "bad_fd"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: kp_data_len(kp052_data),
                reason: "bad_fd",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        if kp052_pipe.read_open is no then
            set kp052_pipe.epipes to kp052_pipe.epipes + 1
            set kp052_pipe.sigpipe_pending to kp052_pipe.sigpipe_pending + 1
            set kp052_pipe.last_reason to "broken_pipe"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: kp_data_len(kp052_data),
                reason: "broken_pipe",
                eof: no,
                blocked: no,
                signal: SIGPIPE
            }
        end
        set kp052_total to length(kp052_data)
        if kp052_total <= kp052_limit and kp052_total > kpipe_ring_free(kp052_pipe.buffer) then
            set kp052_pipe.blocked_writes to kp052_pipe.blocked_writes + 1
            set kp052_pipe.last_reason to "would_block"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: kp052_total,
                reason: "would_block",
                eof: no,
                blocked: yes,
                signal: 0
            }
        end
        set kp052_result to kpipe_ring_write(kp052_pipe.buffer, kp052_data)
        set kp052_pipe.buffer to kp052_result.ring
        if kp052_result.written > 0 then
            set kp052_pipe.writes to kp052_pipe.writes + 1
        end
        set kp052_pipe.bytes_written to kp052_pipe.bytes_written + kp052_result.written
        if kp052_result.written > 0 then
            if kp052_total <= kp052_limit then
                if kp052_result.written < kp052_total then
                    set kp052_pipe.partial_writes to kp052_pipe.partial_writes + 1
                else
                    set kp052_pipe.atomic_writes to kp052_pipe.atomic_writes + 1
                end
            else if kp052_result.written < kp052_total then
                set kp052_pipe.partial_writes to kp052_pipe.partial_writes + 1
            end
        end
        set kp052_pipe to kpipe_service_readers(kp052_pipe)
        if kp052_result.written is 0 and kp052_total > 0 then
            set kp052_pipe.blocked_writes to kp052_pipe.blocked_writes + 1
            set kp052_pipe.last_reason to "would_block"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: kp052_total,
                reason: "would_block",
                eof: no,
                blocked: yes,
                signal: 0
            }
        end
        set kp052_pipe.last_reason to kp052_result.reason
        give back {
            ok: kp052_result.ok,
            pipe: kp052_pipe,
            written: kp052_result.written,
            remaining: kp052_result.remaining,
            reason: kp052_result.reason,
            eof: no,
            blocked: no,
            signal: 0
        }
    end

    to kpipe_write_nonblock(kp053_pipe, kp053_data)
        give back kpipe_write(kp053_pipe, kp053_data)
    end

    to kpipe_read(kp054_pipe, kp054_count)
        set kp054_want to kp_ensure_count(kp054_count)
        if kp054_pipe.read_open is no then
            set kp054_pipe.last_reason to "bad_fd"
            give back {
                ok: no,
                pipe: kp054_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_fd",
                eof: no,
                blocked: no
            }
        end
        if kp054_want <= 0 then
            give back {
                ok: yes,
                pipe: kp054_pipe,
                data: [],
                count: 0,
                remaining: kp054_pipe.buffer.count,
                reason: "ok",
                eof: no,
                blocked: no
            }
        end
        if kp054_pipe.buffer.count > 0 then
            set kp054_result to kpipe_ring_read(kp054_pipe.buffer, kp054_want)
            set kp054_pipe.buffer to kp054_result.ring
            set kp054_pipe.reads to kp054_pipe.reads + 1
            set kp054_pipe.bytes_read to kp054_pipe.bytes_read + kp054_result.count
            set kp054_pipe.last_reason to "ok"
            set kp054_pipe to kpipe_service_writers(kp054_pipe)
            give back {
                ok: yes,
                pipe: kp054_pipe,
                data: kp054_result.data,
                count: kp054_result.count,
                remaining: kp054_pipe.buffer.count,
                reason: "ok",
                eof: no,
                blocked: no
            }
        end
        if kp054_pipe.write_open is no then
            set kp054_pipe.eofs to kp054_pipe.eofs + 1
            set kp054_pipe.last_reason to "eof"
            give back {
                ok: yes,
                pipe: kp054_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "eof",
                eof: yes,
                blocked: no
            }
        end
        set kp054_pipe.blocked_reads to kp054_pipe.blocked_reads + 1
        set kp054_pipe.last_reason to "would_block"
        give back {
            ok: no,
            pipe: kp054_pipe,
            data: [],
            count: 0,
            remaining: 0,
            reason: "would_block",
            eof: no,
            blocked: yes
        }
    end

    to kpipe_read_nonblock(kp055_pipe, kp055_count)
        give back kpipe_read(kp055_pipe, kp055_count)
    end

    to kpipe_read_block(kp056_pipe, kp056_count, kp056_tid)
        set kp056_result to kpipe_read(kp056_pipe, kp056_count)
        set kp056_pipe to kp056_result.pipe
        if kp056_result.blocked is yes then
            if length(kp056_pipe.read_waiters) >= KPIPE_MAX_WAITERS then
                if kp056_pipe.blocked_reads > 0 then
                    set kp056_pipe.blocked_reads to kp056_pipe.blocked_reads - 1
                end
                set kp056_pipe.last_reason to "resource_limit"
                give back {
                    ok: no,
                    pipe: kp056_pipe,
                    data: [],
                    count: 0,
                    remaining: 0,
                    reason: "resource_limit",
                    eof: no,
                    blocked: no,
                    tid: kp056_tid
                }
            end
            set kp056_pipe.read_waiters to push(kp056_pipe.read_waiters, {tid: kp056_tid, count: kp_ensure_count(kp056_count)})
            set kp056_pipe.last_reason to "would_block"
            give back {
                ok: no,
                pipe: kp056_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "would_block",
                eof: no,
                blocked: yes,
                tid: kp056_tid
            }
        end
        set kp056_result.tid to kp056_tid
        give back kp056_result
    end

    to kpipe_write_block(kp057_pipe, kp057_data, kp057_tid)
        set kp057_result to kpipe_write(kp057_pipe, kp057_data)
        set kp057_pipe to kp057_result.pipe
        if kp057_result.blocked is yes then
            if length(kp057_pipe.write_waiters) >= KPIPE_MAX_WAITERS or length(kp057_data) > KPIPE_MAX_WAITER_BYTES then
                if kp057_pipe.blocked_writes > 0 then
                    set kp057_pipe.blocked_writes to kp057_pipe.blocked_writes - 1
                end
                set kp057_pipe.last_reason to "resource_limit"
                give back {
                    ok: no,
                    pipe: kp057_pipe,
                    written: 0,
                    remaining: kp_data_len(kp057_data),
                    reason: "resource_limit",
                    eof: no,
                    blocked: no,
                    signal: 0,
                    tid: kp057_tid
                }
            end
            set kp057_pipe.write_waiters to push(kp057_pipe.write_waiters, {
                tid: kp057_tid,
                data: kp057_data,
                written: 0,
                offset: 0
            })
            set kp057_pipe.last_reason to "would_block"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: length(kp057_data),
                reason: "would_block",
                eof: no,
                blocked: yes,
                signal: 0,
                tid: kp057_tid
            }
        end
        set kp057_result.tid to kp057_tid
        give back kp057_result
    end

    to kpipe_take_completion(kp058_pipe, kp058_tid)
        set kp058_found to -1
        set kp058_i to 0
        for each kp058_completion in kp058_pipe.completions
            if kp058_found < 0 and kp058_completion.tid is kp058_tid then
                set kp058_found to kp058_i
            end
            set kp058_i to kp058_i + 1
        end
        if kp058_found < 0 then
            give back {
                ok: no,
                pipe: kp058_pipe,
                completion: nothing,
                reason: "no_result"
            }
        end
        set kp058_completion to kp058_pipe.completions[kp058_found]
        set kp058_pipe.completions to kp_list_remove_at(kp058_pipe.completions, kp058_found)
        set kp058_pipe to kpipe_service_pending(kp058_pipe)
        give back {
            ok: yes,
            pipe: kp058_pipe,
            completion: kp058_completion,
            reason: "ok"
        }
    end

    to kpipe_close_read(kp059_pipe)
        if kp059_pipe.read_open is no then
            give back {ok: no, pipe: kp059_pipe, endpoint: READ_END, reason: "already_closed"}
        end
        set kp059_pipe.read_open to no
        set kp059_pipe to kpipe_service_closed(kp059_pipe)
        if kp059_pipe.write_open is no then
            set kp059_pipe.closed to yes
        end
        give back {ok: yes, pipe: kp059_pipe, endpoint: READ_END, reason: "ok"}
    end

    to kpipe_close_write(kp060_pipe)
        if kp060_pipe.write_open is no then
            give back {ok: no, pipe: kp060_pipe, endpoint: WRITE_END, reason: "already_closed"}
        end
        set kp060_pipe.write_open to no
        set kp060_pipe to kpipe_service_closed(kp060_pipe)
        if kp060_pipe.read_open is no then
            set kp060_pipe.closed to yes
        end
        give back {ok: yes, pipe: kp060_pipe, endpoint: WRITE_END, reason: "ok"}
    end

    to kpipe_table_new(kp070_capacity)
        give back {
            kind: "kpipe_table",
            capacity: kp_clamp_table_capacity(kp070_capacity),
            pipes: [],
            free_fds: [],
            next_fd: 0,
            created: 0,
            closed: 0,
            sigpipes: 0
        }
    end

    to kpipe_table_count(kp071_table)
        give back length(kp071_table.pipes)
    end

    to kpipe_table_lookup(kp072_table, kp072_fd)
        set kp072_i to 0
        for each kp072_pipe in kp072_table.pipes
            if kp072_pipe.read_fd is kp072_fd and kp072_pipe.read_open is yes then
                give back {
                    ok: yes,
                    table: kp072_table,
                    index: kp072_i,
                    pipe: kp072_pipe,
                    endpoint: READ_END,
                    fd: kp072_fd,
                    reason: "ok"
                }
            end
            if kp072_pipe.write_fd is kp072_fd and kp072_pipe.write_open is yes then
                give back {
                    ok: yes,
                    table: kp072_table,
                    index: kp072_i,
                    pipe: kp072_pipe,
                    endpoint: WRITE_END,
                    fd: kp072_fd,
                    reason: "ok"
                }
            end
            set kp072_i to kp072_i + 1
        end
        give back {
            ok: no,
            table: kp072_table,
            index: -1,
            pipe: nothing,
            endpoint: "",
            fd: kp072_fd,
            reason: "bad_fd"
        }
    end

    to kpipe_table_open(kp073_table, kp073_capacity)
        if length(kp073_table.pipes) >= kp073_table.capacity then
            give back {
                ok: no,
                table: kp073_table,
                pipe: nothing,
                index: -1,
                read_fd: KPIPE_FD_INVALID,
                write_fd: KPIPE_FD_INVALID,
                reason: "table_full"
            }
        end
        set kp073_read_fd to KPIPE_FD_INVALID
        set kp073_write_fd to KPIPE_FD_INVALID
        if length(kp073_table.free_fds) >= 2 then
            set kp073_read_fd to kp073_table.free_fds[0]
            set kp073_write_fd to kp073_table.free_fds[1]
            set kp073_table.free_fds to kp_list_remove_at(kp073_table.free_fds, 0)
            set kp073_table.free_fds to kp_list_remove_at(kp073_table.free_fds, 0)
        else if length(kp073_table.free_fds) is 1 then
            if kp073_table.next_fd >= KPIPE_FD_MAX then
                give back {
                    ok: no,
                    table: kp073_table,
                    pipe: nothing,
                    index: -1,
                    read_fd: KPIPE_FD_INVALID,
                    write_fd: KPIPE_FD_INVALID,
                    reason: "fd_exhausted"
                }
            end
            set kp073_read_fd to kp073_table.free_fds[0]
            set kp073_table.free_fds to kp_list_remove_at(kp073_table.free_fds, 0)
            set kp073_write_fd to kp073_table.next_fd
            set kp073_table.next_fd to kp073_table.next_fd + 1
        else
            if kp073_table.next_fd + 1 > KPIPE_FD_MAX then
                give back {
                    ok: no,
                    table: kp073_table,
                    pipe: nothing,
                    index: -1,
                    read_fd: KPIPE_FD_INVALID,
                    write_fd: KPIPE_FD_INVALID,
                    reason: "fd_exhausted"
                }
            end
            set kp073_read_fd to kp073_table.next_fd
            set kp073_write_fd to kp073_table.next_fd + 1
            set kp073_table.next_fd to kp073_table.next_fd + 2
            if kp073_table.next_fd > KPIPE_FD_MAX then
                set kp073_table.next_fd to KPIPE_FD_MAX
            end
        end
        set kp073_pipe to kpipe_new_with_fds(kp073_capacity, kp073_read_fd, kp073_write_fd)
        set kp073_table.pipes to push(kp073_table.pipes, kp073_pipe)
        set kp073_table.created to kp073_table.created + 1
        give back {
            ok: yes,
            table: kp073_table,
            pipe: kp073_pipe,
            index: length(kp073_table.pipes) - 1,
            read_fd: kp073_read_fd,
            write_fd: kp073_write_fd,
            reason: "ok"
        }
    end

    to kpipe_table_write(kp074_table, kp074_fd, kp074_data)
        set kp074_found to kpipe_table_lookup(kp074_table, kp074_fd)
        if kp074_found.ok is no then
            give back {
                ok: no,
                table: kp074_found.table,
                pipe: kp074_found.pipe,
                written: 0,
                remaining: kp_data_len(kp074_data),
                reason: kp074_found.reason,
                signal: 0
            }
        end
        if kp074_found.endpoint is not WRITE_END then
            give back {
                ok: no,
                table: kp074_table,
                pipe: kp074_found.pipe,
                written: 0,
                remaining: kp_data_len(kp074_data),
                reason: "wrong_end",
                signal: 0
            }
        end
        set kp074_result to kpipe_write(kp074_found.pipe, kp074_data)
        set kp074_table.pipes to kp_list_set(kp074_table.pipes, kp074_found.index, kp074_result.pipe)
        if kp074_result.signal is SIGPIPE then
            set kp074_table.sigpipes to kp074_table.sigpipes + 1
        end
        give back {
            ok: kp074_result.ok,
            table: kp074_table,
            pipe: kp074_result.pipe,
            written: kp074_result.written,
            remaining: kp074_result.remaining,
            reason: kp074_result.reason,
            signal: kp074_result.signal
        }
    end

    to kpipe_table_write_block(kp075_table, kp075_fd, kp075_data, kp075_tid)
        set kp075_found to kpipe_table_lookup(kp075_table, kp075_fd)
        if kp075_found.ok is no then
            give back {
                ok: no,
                table: kp075_found.table,
                pipe: kp075_found.pipe,
                written: 0,
                remaining: kp_data_len(kp075_data),
                reason: kp075_found.reason,
                blocked: no,
                signal: 0
            }
        end
        if kp075_found.endpoint is not WRITE_END then
            give back {
                ok: no,
                table: kp075_table,
                pipe: kp075_found.pipe,
                written: 0,
                remaining: kp_data_len(kp075_data),
                reason: "wrong_end",
                blocked: no,
                signal: 0
            }
        end
        set kp075_result to kpipe_write_block(kp075_found.pipe, kp075_data, kp075_tid)
        set kp075_table.pipes to kp_list_set(kp075_table.pipes, kp075_found.index, kp075_result.pipe)
        if kp075_result.signal is SIGPIPE then
            set kp075_table.sigpipes to kp075_table.sigpipes + 1
        end
        give back {
            ok: kp075_result.ok,
            table: kp075_table,
            pipe: kp075_result.pipe,
            written: kp075_result.written,
            remaining: kp075_result.remaining,
            reason: kp075_result.reason,
            blocked: kp075_result.blocked,
            signal: kp075_result.signal
        }
    end

    to kpipe_table_read(kp076_table, kp076_fd, kp076_count)
        set kp076_found to kpipe_table_lookup(kp076_table, kp076_fd)
        if kp076_found.ok is no then
            give back {
                ok: no,
                table: kp076_found.table,
                pipe: kp076_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: kp076_found.reason,
                eof: no
            }
        end
        if kp076_found.endpoint is not READ_END then
            give back {
                ok: no,
                table: kp076_table,
                pipe: kp076_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "wrong_end",
                eof: no
            }
        end
        set kp076_result to kpipe_read(kp076_found.pipe, kp076_count)
        set kp076_table.pipes to kp_list_set(kp076_table.pipes, kp076_found.index, kp076_result.pipe)
        give back {
            ok: kp076_result.ok,
            table: kp076_table,
            pipe: kp076_result.pipe,
            data: kp076_result.data,
            count: kp076_result.count,
            remaining: kp076_result.remaining,
            reason: kp076_result.reason,
            eof: kp076_result.eof
        }
    end

    to kpipe_table_read_block(kp077_table, kp077_fd, kp077_count, kp077_tid)
        set kp077_found to kpipe_table_lookup(kp077_table, kp077_fd)
        if kp077_found.ok is no then
            give back {
                ok: no,
                table: kp077_found.table,
                pipe: kp077_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: kp077_found.reason,
                eof: no,
                blocked: no
            }
        end
        if kp077_found.endpoint is not READ_END then
            give back {
                ok: no,
                table: kp077_table,
                pipe: kp077_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "wrong_end",
                eof: no,
                blocked: no
            }
        end
        set kp077_result to kpipe_read_block(kp077_found.pipe, kp077_count, kp077_tid)
        set kp077_table.pipes to kp_list_set(kp077_table.pipes, kp077_found.index, kp077_result.pipe)
        give back {
            ok: kp077_result.ok,
            table: kp077_table,
            pipe: kp077_result.pipe,
            data: kp077_result.data,
            count: kp077_result.count,
            remaining: kp077_result.remaining,
            reason: kp077_result.reason,
            eof: kp077_result.eof,
            blocked: kp077_result.blocked
        }
    end

    to kpipe_table_close(kp078_table, kp078_fd)
        set kp078_found to kpipe_table_lookup(kp078_table, kp078_fd)
        if kp078_found.ok is no then
            give back {
                ok: no,
                table: kp078_found.table,
                pipe: kp078_found.pipe,
                endpoint: kp078_found.endpoint,
                reason: kp078_found.reason,
                closed_now: no
            }
        end
        set kp078_closed to nothing
        if kp078_found.endpoint is READ_END then
            set kp078_closed to kpipe_close_read(kp078_found.pipe)
        else
            set kp078_closed to kpipe_close_write(kp078_found.pipe)
        end
        set kp078_table.pipes to kp_list_set(kp078_table.pipes, kp078_found.index, kp078_closed.pipe)
        set kp078_closed_now to no
        if kp078_closed.pipe.closed is yes and kp078_found.pipe.closed is no then
            set kp078_closed_now to yes
            set kp078_table.closed to kp078_table.closed + 1
        end
        set kp078_table.free_fds to push(kp078_table.free_fds, kp078_fd)
        if kp078_closed.pipe.closed is yes then
            set kp078_table.pipes to kp_list_remove_at(kp078_table.pipes, kp078_found.index)
        end
        give back {
            ok: kp078_closed.ok,
            table: kp078_table,
            pipe: kp078_closed.pipe,
            endpoint: kp078_closed.endpoint,
            reason: kp078_closed.reason,
            closed_now: kp078_closed_now
        }
    end

    to kpipe_table_take_completion(kp079_table, kp079_fd, kp079_tid)
        set kp079_found to kpipe_table_lookup(kp079_table, kp079_fd)
        if kp079_found.ok is no then
            give back {
                ok: no,
                table: kp079_found.table,
                pipe: kp079_found.pipe,
                completion: nothing,
                reason: kp079_found.reason
            }
        end
        set kp079_taken to kpipe_take_completion(kp079_found.pipe, kp079_tid)
        set kp079_table.pipes to kp_list_set(kp079_table.pipes, kp079_found.index, kp079_taken.pipe)
        give back {
            ok: kp079_taken.ok,
            table: kp079_table,
            pipe: kp079_taken.pipe,
            completion: kp079_taken.completion,
            reason: kp079_taken.reason
        }
    end

    to kpipe_table_stats(kp080_table)
        give back {
            capacity: kp080_table.capacity,
            pipes: length(kp080_table.pipes),
            created: kp080_table.created,
            closed: kp080_table.closed,
            sigpipes: kp080_table.sigpipes,
            next_fd: kp080_table.next_fd
        }
    end

    export all
end
