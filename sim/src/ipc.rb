module SimIpc
    constant DEFAULT_PIPE_CAPACITY to 4096
    constant PIPE_BUF to 4096
    constant MAX_PIPES to 64
    constant FD_INVALID to -1

    constant READ_END to "read"
    constant WRITE_END to "write"

    constant SIG_DFL to 0
    constant SIG_IGN to 1
    constant SIG_HANDLER_MIN to 2
    constant NSIG to 32

    constant SIGHUP to 1
    constant SIGINT to 2
    constant SIGQUIT to 3
    constant SIGILL to 4
    constant SIGTRAP to 5
    constant SIGABRT to 6
    constant SIGBUS to 7
    constant SIGFPE to 8
    constant SIGKILL to 9
    constant SIGUSR1 to 10
    constant SIGSEGV to 11
    constant SIGUSR2 to 12
    constant SIGPIPE to 13
    constant SIGALRM to 14
    constant SIGTERM to 15
    constant SIGCHLD to 17
    constant SIGCONT to 18
    constant SIGSTOP to 19
    constant SIGTSTP to 20

    constant ACTION_TERMINATE to "terminate"
    constant ACTION_IGNORE to "ignore"
    constant ACTION_STOP to "stop"
    constant ACTION_CONTINUE to "continue"

    to list_set(q001_items, q001_index, q001_value)
        set q001_out to []
        set q001_i to 0
        for each q001_item in q001_items
            if q001_i is q001_index then
                set q001_out to push(q001_out, q001_value)
            else
                set q001_out to push(q001_out, q001_item)
            end
            set q001_i to q001_i + 1
        end
        give back q001_out
    end

    to list_remove_at(q002_items, q002_index)
        set q002_out to []
        set q002_i to 0
        for each q002_item in q002_items
            if q002_i is not q002_index then
                set q002_out to push(q002_out, q002_item)
            end
            set q002_i to q002_i + 1
        end
        give back q002_out
    end

    to clamp_positive(q003_value, q003_fallback)
        if q003_value <= 0 then
            give back q003_fallback
        end
        give back q003_value
    end

    to zero_list(q004_count)
        set q004_out to []
        set q004_i to 0
        while q004_i < q004_count
            set q004_out to push(q004_out, 0)
            set q004_i to q004_i + 1
        end
        give back q004_out
    end

    to false_list(q005_count)
        set q005_out to []
        set q005_i to 0
        while q005_i < q005_count
            set q005_out to push(q005_out, no)
            set q005_i to q005_i + 1
        end
        give back q005_out
    end

    to bytes_valid(q006_data)
        for each q006_byte in q006_data
            if q006_byte < 0 or q006_byte > 255 then
                give back no
            end
        end
        give back yes
    end

    to bool_list_get(q007_items, q007_index)
        if q007_index < 0 then
            give back no
        end
        if q007_index >= length(q007_items) then
            give back no
        end
        give back q007_items[q007_index]
    end

    to ring_new(q010_capacity)
        set q010_size to clamp_positive(q010_capacity, DEFAULT_PIPE_CAPACITY)
        give back {
            kind: "pipe_ring",
            capacity: q010_size,
            buffer: zero_list(q010_size),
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

    to ring_new_default()
        give back ring_new(DEFAULT_PIPE_CAPACITY)
    end

    to ring_make(q011_capacity)
        give back ring_new(q011_capacity)
    end

    to ring_capacity(q012_ring)
        give back q012_ring.capacity
    end

    to ring_count(q013_ring)
        give back q013_ring.count
    end

    to ring_free(q014_ring)
        give back q014_ring.capacity - q014_ring.count
    end

    to ring_is_empty(q015_ring)
        if q015_ring.count is 0 then
            give back yes
        end
        give back no
    end

    to ring_is_full(q016_ring)
        if q016_ring.count >= q016_ring.capacity then
            give back yes
        end
        give back no
    end

    to ring_high_water(q017_ring)
        give back q017_ring.high_water
    end

    to ring_clear(q018_ring)
        set q018_ring.buffer to zero_list(q018_ring.capacity)
        set q018_ring.head to 0
        set q018_ring.tail to 0
        set q018_ring.count to 0
        give back q018_ring
    end

    to ring_write(q020_ring, q020_data)
        if bytes_valid(q020_data) is no then
            give back {
                ok: no,
                ring: q020_ring,
                written: 0,
                remaining: length(q020_data),
                reason: "bad_byte"
            }
        end
        set q020_total to length(q020_data)
        set q020_free to ring_free(q020_ring)
        set q020_take to q020_total
        if q020_take > q020_free then
            set q020_take to q020_free
        end
        set q020_i to 0
        while q020_i < q020_take
            set q020_slot to q020_ring.tail
            set q020_ring.buffer to list_set(q020_ring.buffer, q020_slot, q020_data[q020_i])
            set q020_next to (q020_slot + 1) mod q020_ring.capacity
            set q020_ring.tail to q020_next
            if q020_next is 0 then
                set q020_ring.write_wraps to q020_ring.write_wraps + 1
            end
            set q020_i to q020_i + 1
        end
        set q020_ring.count to q020_ring.count + q020_take
        if q020_ring.count > q020_ring.high_water then
            set q020_ring.high_water to q020_ring.count
        end
        set q020_ring.bytes_written to q020_ring.bytes_written + q020_take
        if q020_take > 0 then
            set q020_ring.writes to q020_ring.writes + 1
        end
        set q020_reason to "ok"
        if q020_take < q020_total then
            set q020_ring.full_count to q020_ring.full_count + 1
            if q020_take is 0 then
                set q020_reason to "full"
            else
                set q020_reason to "partial"
            end
        end
        set q020_ok to yes
        if q020_take is 0 and q020_total > 0 then
            set q020_ok to no
        end
        give back {
            ok: q020_ok,
            ring: q020_ring,
            written: q020_take,
            remaining: q020_total - q020_take,
            reason: q020_reason
        }
    end

    to ring_read(q021_ring, q021_count)
        set q021_want to q021_count
        if q021_want < 0 then
            set q021_want to 0
        end
        set q021_take to q021_want
        if q021_take > q021_ring.count then
            set q021_take to q021_ring.count
        end
        set q021_data to []
        set q021_i to 0
        while q021_i < q021_take
            set q021_slot to q021_ring.head
            set q021_data to push(q021_data, q021_ring.buffer[q021_slot])
            set q021_next to (q021_slot + 1) mod q021_ring.capacity
            set q021_ring.head to q021_next
            if q021_next is 0 then
                set q021_ring.read_wraps to q021_ring.read_wraps + 1
            end
            set q021_i to q021_i + 1
        end
        set q021_ring.count to q021_ring.count - q021_take
        set q021_ring.bytes_read to q021_ring.bytes_read + q021_take
        if q021_take > 0 then
            set q021_ring.reads to q021_ring.reads + 1
        end
        if q021_take is 0 and q021_want > 0 then
            set q021_ring.empty_count to q021_ring.empty_count + 1
            give back {
                ok: no,
                ring: q021_ring,
                data: [],
                count: 0,
                remaining: 0,
                reason: "empty"
            }
        end
        give back {
            ok: yes,
            ring: q021_ring,
            data: q021_data,
            count: q021_take,
            remaining: q021_ring.count,
            reason: "ok"
        }
    end

    to ring_peek(q022_ring, q022_count)
        set q022_want to q022_count
        if q022_want < 0 then
            set q022_want to 0
        end
        set q022_take to q022_want
        if q022_take > q022_ring.count then
            set q022_take to q022_ring.count
        end
        set q022_data to []
        set q022_i to 0
        while q022_i < q022_take
            set q022_slot to (q022_ring.head + q022_i) mod q022_ring.capacity
            set q022_data to push(q022_data, q022_ring.buffer[q022_slot])
            set q022_i to q022_i + 1
        end
        give back {
            ok: yes,
            ring: q022_ring,
            data: q022_data,
            count: q022_take,
            remaining: q022_ring.count,
            reason: "ok"
        }
    end

    to ring_write_byte(q023_ring, q023_byte)
        set q023_result to ring_write(q023_ring, [q023_byte])
        give back {
            ok: q023_result.ok,
            ring: q023_result.ring,
            written: q023_result.written,
            reason: q023_result.reason
        }
    end

    to ring_read_byte(q024_ring)
        set q024_result to ring_read(q024_ring, 1)
        set q024_byte to nothing
        if q024_result.count is 1 then
            set q024_byte to q024_result.data[0]
        end
        give back {
            ok: q024_result.ok,
            ring: q024_result.ring,
            byte: q024_byte,
            reason: q024_result.reason
        }
    end

    to ring_to_list(q025_ring)
        set q025_peeked to ring_peek(q025_ring, q025_ring.count)
        give back q025_peeked.data
    end

    to ring_contiguous_read(q026_ring)
        set q026_room to q026_ring.capacity - q026_ring.head
        set q026_take to q026_ring.count
        if q026_take > q026_room then
            set q026_take to q026_room
        end
        set q026_data to []
        set q026_i to 0
        while q026_i < q026_take
            set q026_slot to q026_ring.head + q026_i
            set q026_data to push(q026_data, q026_ring.buffer[q026_slot])
            set q026_i to q026_i + 1
        end
        give back q026_data
    end

    to ring_contiguous_write(q027_ring)
        give back q027_ring.capacity - q027_ring.tail
    end

    to pipe_new(q040_capacity)
        set q040_size to clamp_positive(q040_capacity, DEFAULT_PIPE_CAPACITY)
        give back {
            kind: "pipe",
            capacity: q040_size,
            buffer: ring_new(q040_size),
            read_fd: 0,
            write_fd: 1,
            read_open: yes,
            write_open: yes,
            closed: no,
            reads: 0,
            writes: 0,
            bytes_read: 0,
            bytes_written: 0,
            eofs: 0,
            epipes: 0,
            blocked_reads: 0,
            blocked_writes: 0,
            atomic_writes: 0,
            partial_writes: 0,
            sigpipe_pending: 0,
            last_reason: ""
        }
    end

    to pipe_new_with_fds(q041_capacity, q041_read_fd, q041_write_fd)
        set q041_pipe to pipe_new(q041_capacity)
        set q041_pipe.read_fd to q041_read_fd
        set q041_pipe.write_fd to q041_write_fd
        give back q041_pipe
    end

    to pipe_make(q042_capacity)
        give back pipe_new(q042_capacity)
    end

    to pipe_capacity(q043_pipe)
        give back q043_pipe.capacity
    end

    to pipe_buffered(q044_pipe)
        give back q044_pipe.buffer.count
    end

    to pipe_free(q045_pipe)
        give back ring_free(q045_pipe.buffer)
    end

    to pipe_is_empty(q046_pipe)
        give back ring_is_empty(q046_pipe.buffer)
    end

    to pipe_is_full(q047_pipe)
        give back ring_is_full(q047_pipe.buffer)
    end

    to pipe_read_open(q048_pipe)
        give back q048_pipe.read_open
    end

    to pipe_write_open(q049_pipe)
        give back q049_pipe.write_open
    end

    to pipe_is_closed(q050_pipe)
        give back q050_pipe.closed
    end

    to pipe_stats(q051_pipe)
        give back {
            capacity: q051_pipe.capacity,
            buffered: q051_pipe.buffer.count,
            reads: q051_pipe.reads,
            writes: q051_pipe.writes,
            bytes_read: q051_pipe.bytes_read,
            bytes_written: q051_pipe.bytes_written,
            eofs: q051_pipe.eofs,
            epipes: q051_pipe.epipes,
            blocked_reads: q051_pipe.blocked_reads,
            blocked_writes: q051_pipe.blocked_writes,
            atomic_writes: q051_pipe.atomic_writes,
            partial_writes: q051_pipe.partial_writes,
            sigpipe_pending: q051_pipe.sigpipe_pending,
            high_water: q051_pipe.buffer.high_water,
            read_wraps: q051_pipe.buffer.read_wraps,
            write_wraps: q051_pipe.buffer.write_wraps
        }
    end

    to pipe_write(q060_pipe, q060_data)
        if q060_pipe.write_open is no then
            set q060_pipe.last_reason to "bad_fd"
            give back {
                ok: no,
                pipe: q060_pipe,
                written: 0,
                remaining: length(q060_data),
                reason: "bad_fd",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        if q060_pipe.read_open is no then
            set q060_pipe.epipes to q060_pipe.epipes + 1
            set q060_pipe.sigpipe_pending to q060_pipe.sigpipe_pending + 1
            set q060_pipe.last_reason to "broken_pipe"
            give back {
                ok: no,
                pipe: q060_pipe,
                written: 0,
                remaining: length(q060_data),
                reason: "broken_pipe",
                eof: no,
                blocked: no,
                signal: SIGPIPE
            }
        end
        set q060_total to length(q060_data)
        if q060_total <= PIPE_BUF then
            if q060_total > ring_free(q060_pipe.buffer) then
                set q060_pipe.blocked_writes to q060_pipe.blocked_writes + 1
                set q060_pipe.last_reason to "would_block"
                give back {
                    ok: no,
                    pipe: q060_pipe,
                    written: 0,
                    remaining: q060_total,
                    reason: "would_block",
                    eof: no,
                    blocked: yes,
                    signal: 0
                }
            end
            set q060_result to ring_write(q060_pipe.buffer, q060_data)
            set q060_pipe.buffer to q060_result.ring
            set q060_pipe.writes to q060_pipe.writes + 1
            set q060_pipe.bytes_written to q060_pipe.bytes_written + q060_result.written
            set q060_pipe.atomic_writes to q060_pipe.atomic_writes + 1
            set q060_pipe.last_reason to "ok"
            give back {
                ok: yes,
                pipe: q060_pipe,
                written: q060_result.written,
                remaining: 0,
                reason: "ok",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        set q060_result to ring_write(q060_pipe.buffer, q060_data)
        set q060_pipe.buffer to q060_result.ring
        if q060_result.written > 0 then
            set q060_pipe.writes to q060_pipe.writes + 1
        end
        set q060_pipe.bytes_written to q060_pipe.bytes_written + q060_result.written
        if q060_result.written < q060_total then
            set q060_pipe.partial_writes to q060_pipe.partial_writes + 1
        end
        set q060_ok to yes
        set q060_blocked to no
        if q060_result.written is 0 then
            set q060_ok to no
            set q060_blocked to yes
            set q060_pipe.blocked_writes to q060_pipe.blocked_writes + 1
            set q060_pipe.last_reason to "would_block"
            give back {
                ok: no,
                pipe: q060_pipe,
                written: 0,
                remaining: q060_total,
                reason: "would_block",
                eof: no,
                blocked: yes,
                signal: 0
            }
        end
        set q060_pipe.last_reason to q060_result.reason
        give back {
            ok: q060_ok,
            pipe: q060_pipe,
            written: q060_result.written,
            remaining: q060_result.remaining,
            reason: q060_result.reason,
            eof: no,
            blocked: q060_blocked,
            signal: 0
        }
    end

    to pipe_write_nonblock(q061_pipe, q061_data)
        if q061_pipe.write_open is no then
            give back {
                ok: no,
                pipe: q061_pipe,
                written: 0,
                remaining: length(q061_data),
                reason: "bad_fd",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        if q061_pipe.read_open is no then
            set q061_pipe.epipes to q061_pipe.epipes + 1
            set q061_pipe.sigpipe_pending to q061_pipe.sigpipe_pending + 1
            set q061_pipe.last_reason to "broken_pipe"
            give back {
                ok: no,
                pipe: q061_pipe,
                written: 0,
                remaining: length(q061_data),
                reason: "broken_pipe",
                eof: no,
                blocked: no,
                signal: SIGPIPE
            }
        end
        set q061_total to length(q061_data)
        if q061_total <= PIPE_BUF and q061_total > ring_free(q061_pipe.buffer) then
            set q061_pipe.last_reason to "again"
            give back {
                ok: no,
                pipe: q061_pipe,
                written: 0,
                remaining: q061_total,
                reason: "again",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        set q061_result to ring_write(q061_pipe.buffer, q061_data)
        set q061_pipe.buffer to q061_result.ring
        if q061_result.written > 0 then
            set q061_pipe.writes to q061_pipe.writes + 1
        end
        set q061_pipe.bytes_written to q061_pipe.bytes_written + q061_result.written
        if q061_total <= PIPE_BUF then
            if q061_result.written < q061_total then
                set q061_pipe.partial_writes to q061_pipe.partial_writes + 1
            else
                set q061_pipe.atomic_writes to q061_pipe.atomic_writes + 1
            end
        else
            if q061_result.written < q061_total then
                set q061_pipe.partial_writes to q061_pipe.partial_writes + 1
            end
        end
        if q061_result.written is 0 and q061_total > 0 then
            set q061_pipe.last_reason to "again"
            give back {
                ok: no,
                pipe: q061_pipe,
                written: 0,
                remaining: q061_total,
                reason: "again",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        set q061_pipe.last_reason to q061_result.reason
        give back {
            ok: yes,
            pipe: q061_pipe,
            written: q061_result.written,
            remaining: q061_result.remaining,
            reason: q061_result.reason,
            eof: no,
            blocked: no,
            signal: 0
        }
    end

    to pipe_read(q062_pipe, q062_count)
        if q062_pipe.read_open is no then
            set q062_pipe.last_reason to "bad_fd"
            give back {
                ok: no,
                pipe: q062_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_fd",
                eof: no,
                blocked: no
            }
        end
        if q062_count <= 0 then
            give back {
                ok: yes,
                pipe: q062_pipe,
                data: [],
                count: 0,
                remaining: q062_pipe.buffer.count,
                reason: "ok",
                eof: no,
                blocked: no
            }
        end
        if q062_pipe.buffer.count > 0 then
            set q062_result to ring_read(q062_pipe.buffer, q062_count)
            set q062_pipe.buffer to q062_result.ring
            set q062_pipe.reads to q062_pipe.reads + 1
            set q062_pipe.bytes_read to q062_pipe.bytes_read + q062_result.count
            set q062_pipe.last_reason to "ok"
            give back {
                ok: yes,
                pipe: q062_pipe,
                data: q062_result.data,
                count: q062_result.count,
                remaining: q062_result.remaining,
                reason: "ok",
                eof: no,
                blocked: no
            }
        end
        if q062_pipe.write_open is no then
            set q062_pipe.eofs to q062_pipe.eofs + 1
            set q062_pipe.last_reason to "eof"
            give back {
                ok: yes,
                pipe: q062_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "eof",
                eof: yes,
                blocked: no
            }
        end
        set q062_pipe.blocked_reads to q062_pipe.blocked_reads + 1
        set q062_pipe.last_reason to "would_block"
        give back {
            ok: no,
            pipe: q062_pipe,
            data: [],
            count: 0,
            remaining: 0,
            reason: "would_block",
            eof: no,
            blocked: yes
        }
    end

    to pipe_read_nonblock(q063_pipe, q063_count)
        if q063_pipe.read_open is no then
            set q063_pipe.last_reason to "bad_fd"
            give back {
                ok: no,
                pipe: q063_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_fd",
                eof: no,
                blocked: no
            }
        end
        if q063_count <= 0 then
            give back {
                ok: yes,
                pipe: q063_pipe,
                data: [],
                count: 0,
                remaining: q063_pipe.buffer.count,
                reason: "ok",
                eof: no,
                blocked: no
            }
        end
        if q063_pipe.buffer.count > 0 then
            set q063_result to ring_read(q063_pipe.buffer, q063_count)
            set q063_pipe.buffer to q063_result.ring
            set q063_pipe.reads to q063_pipe.reads + 1
            set q063_pipe.bytes_read to q063_pipe.bytes_read + q063_result.count
            set q063_pipe.last_reason to "ok"
            give back {
                ok: yes,
                pipe: q063_pipe,
                data: q063_result.data,
                count: q063_result.count,
                remaining: q063_result.remaining,
                reason: "ok",
                eof: no,
                blocked: no
            }
        end
        if q063_pipe.write_open is no then
            set q063_pipe.eofs to q063_pipe.eofs + 1
            set q063_pipe.last_reason to "eof"
            give back {
                ok: yes,
                pipe: q063_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "eof",
                eof: yes,
                blocked: no
            }
        end
        set q063_pipe.last_reason to "again"
        give back {
            ok: no,
            pipe: q063_pipe,
            data: [],
            count: 0,
            remaining: 0,
            reason: "again",
            eof: no,
            blocked: no
        }
    end

    to pipe_close_read(q064_pipe)
        if q064_pipe.read_open is no then
            give back {ok: no, pipe: q064_pipe, endpoint: READ_END, reason: "already_closed"}
        end
        set q064_pipe.read_open to no
        if q064_pipe.write_open is no then
            set q064_pipe.closed to yes
        end
        give back {ok: yes, pipe: q064_pipe, endpoint: READ_END, reason: "ok"}
    end

    to pipe_close_write(q065_pipe)
        if q065_pipe.write_open is no then
            give back {ok: no, pipe: q065_pipe, endpoint: WRITE_END, reason: "already_closed"}
        end
        set q065_pipe.write_open to no
        if q065_pipe.read_open is no then
            set q065_pipe.closed to yes
        end
        give back {ok: yes, pipe: q065_pipe, endpoint: WRITE_END, reason: "ok"}
    end

    to pipe_read_from(q066_pipe, q066_fd, q066_count)
        if q066_fd is q066_pipe.read_fd then
            give back pipe_read(q066_pipe, q066_count)
        end
        if q066_fd is q066_pipe.write_fd then
            give back {
                ok: no,
                pipe: q066_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "wrong_end",
                eof: no,
                blocked: no
            }
        end
        give back {
            ok: no,
            pipe: q066_pipe,
            data: [],
            count: 0,
            remaining: 0,
            reason: "bad_fd",
            eof: no,
            blocked: no
        }
    end

    to pipe_write_to(q067_pipe, q067_fd, q067_data)
        if q067_fd is q067_pipe.write_fd then
            give back pipe_write(q067_pipe, q067_data)
        end
        if q067_fd is q067_pipe.read_fd then
            give back {
                ok: no,
                pipe: q067_pipe,
                written: 0,
                remaining: length(q067_data),
                reason: "wrong_end",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        give back {
            ok: no,
            pipe: q067_pipe,
            written: 0,
            remaining: length(q067_data),
            reason: "bad_fd",
            eof: no,
            blocked: no,
            signal: 0
        }
    end

    to pipe_table_new(q080_capacity)
        give back {
            kind: "pipe_table",
            capacity: clamp_positive(q080_capacity, MAX_PIPES),
            pipes: [],
            next_fd: 0,
            created: 0,
            closed: 0,
            sigpipes: 0
        }
    end

    to pipe_table_make(q081_capacity)
        give back pipe_table_new(q081_capacity)
    end

    to pipe_table_count(q082_table)
        give back length(q082_table.pipes)
    end

    to pipe_table_lookup(q083_table, q083_fd)
        set q083_i to 0
        for each q083_pipe in q083_table.pipes
            if q083_pipe.read_fd is q083_fd or q083_pipe.write_fd is q083_fd then
                if q083_pipe.read_fd is q083_fd and q083_pipe.read_open is no then
                    give back {
                        ok: no,
                        table: q083_table,
                        index: q083_i,
                        pipe: q083_pipe,
                        endpoint: READ_END,
                        fd: q083_fd,
                        reason: "bad_fd"
                    }
                end
                if q083_pipe.write_fd is q083_fd and q083_pipe.write_open is no then
                    give back {
                        ok: no,
                        table: q083_table,
                        index: q083_i,
                        pipe: q083_pipe,
                        endpoint: WRITE_END,
                        fd: q083_fd,
                        reason: "bad_fd"
                    }
                end
                set q083_end to READ_END
                if q083_pipe.write_fd is q083_fd then
                    set q083_end to WRITE_END
                end
                give back {
                    ok: yes,
                    table: q083_table,
                    index: q083_i,
                    pipe: q083_pipe,
                    endpoint: q083_end,
                    fd: q083_fd,
                    reason: "ok"
                }
            end
            set q083_i to q083_i + 1
        end
        give back {
            ok: no,
            table: q083_table,
            index: -1,
            pipe: nothing,
            endpoint: "",
            fd: q083_fd,
            reason: "bad_fd"
        }
    end

    to pipe_open(q084_table, q084_capacity)
        if length(q084_table.pipes) >= q084_table.capacity then
            give back {
                ok: no,
                table: q084_table,
                pipe: nothing,
                index: -1,
                read_fd: FD_INVALID,
                write_fd: FD_INVALID,
                reason: "table_full"
            }
        end
        set q084_read_fd to q084_table.next_fd
        set q084_write_fd to q084_table.next_fd + 1
        set q084_pipe to pipe_new_with_fds(q084_capacity, q084_read_fd, q084_write_fd)
        set q084_table.pipes to push(q084_table.pipes, q084_pipe)
        set q084_table.next_fd to q084_table.next_fd + 2
        set q084_table.created to q084_table.created + 1
        give back {
            ok: yes,
            table: q084_table,
            pipe: q084_pipe,
            index: length(q084_table.pipes) - 1,
            read_fd: q084_read_fd,
            write_fd: q084_write_fd,
            reason: "ok"
        }
    end

    to pipe_table_write(q085_table, q085_fd, q085_data)
        set q085_found to pipe_table_lookup(q085_table, q085_fd)
        if q085_found.ok is no then
            give back {
                ok: no,
                table: q085_table,
                pipe: q085_found.pipe,
                written: 0,
                remaining: length(q085_data),
                reason: q085_found.reason,
                signal: 0
            }
        end
        if q085_found.endpoint is not WRITE_END then
            give back {
                ok: no,
                table: q085_table,
                pipe: q085_found.pipe,
                written: 0,
                remaining: length(q085_data),
                reason: "wrong_end",
                signal: 0
            }
        end
        set q085_result to pipe_write(q085_found.pipe, q085_data)
        set q085_table.pipes to list_set(q085_table.pipes, q085_found.index, q085_result.pipe)
        if q085_result.signal is SIGPIPE then
            set q085_table.sigpipes to q085_table.sigpipes + 1
        end
        give back {
            ok: q085_result.ok,
            table: q085_table,
            pipe: q085_result.pipe,
            written: q085_result.written,
            remaining: q085_result.remaining,
            reason: q085_result.reason,
            signal: q085_result.signal
        }
    end

    to pipe_table_read(q086_table, q086_fd, q086_count)
        set q086_found to pipe_table_lookup(q086_table, q086_fd)
        if q086_found.ok is no then
            give back {
                ok: no,
                table: q086_table,
                pipe: q086_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: q086_found.reason,
                eof: no
            }
        end
        if q086_found.endpoint is not READ_END then
            give back {
                ok: no,
                table: q086_table,
                pipe: q086_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "wrong_end",
                eof: no
            }
        end
        set q086_result to pipe_read(q086_found.pipe, q086_count)
        set q086_table.pipes to list_set(q086_table.pipes, q086_found.index, q086_result.pipe)
        give back {
            ok: q086_result.ok,
            table: q086_table,
            pipe: q086_result.pipe,
            data: q086_result.data,
            count: q086_result.count,
            remaining: q086_result.remaining,
            reason: q086_result.reason,
            eof: q086_result.eof
        }
    end

    to pipe_table_close(q087_table, q087_fd)
        set q087_found to pipe_table_lookup(q087_table, q087_fd)
        if q087_found.ok is no then
            give back {
                ok: no,
                table: q087_table,
                pipe: q087_found.pipe,
                endpoint: q087_found.endpoint,
                reason: q087_found.reason,
                closed_now: no
            }
        end
        set q087_closed to nothing
        if q087_found.endpoint is READ_END then
            set q087_closed to pipe_close_read(q087_found.pipe)
        else
            set q087_closed to pipe_close_write(q087_found.pipe)
        end
        set q087_table.pipes to list_set(q087_table.pipes, q087_found.index, q087_closed.pipe)
        set q087_closed_now to no
        if q087_closed.pipe.closed is yes and q087_found.pipe.closed is no then
            set q087_closed_now to yes
            set q087_table.closed to q087_table.closed + 1
        end
        give back {
            ok: q087_closed.ok,
            table: q087_table,
            pipe: q087_closed.pipe,
            endpoint: q087_closed.endpoint,
            reason: q087_closed.reason,
            closed_now: q087_closed_now
        }
    end

    to pipe_table_stats(q088_table)
        give back {
            capacity: q088_table.capacity,
            pipes: length(q088_table.pipes),
            created: q088_table.created,
            closed: q088_table.closed,
            sigpipes: q088_table.sigpipes,
            next_fd: q088_table.next_fd
        }
    end

    to signals_new()
        set q110_handlers to []
        set q110_pending to []
        set q110_blocked to []
        set q110_i to 0
        while q110_i < NSIG
            set q110_handlers to push(q110_handlers, SIG_DFL)
            set q110_pending to push(q110_pending, no)
            set q110_blocked to push(q110_blocked, no)
            set q110_i to q110_i + 1
        end
        give back {
            kind: "signals",
            handlers: q110_handlers,
            pending: q110_pending,
            blocked: q110_blocked,
            pending_count: 0,
            deliveries: 0,
            ignored: 0,
            default_actions: 0,
            handler_calls: 0,
            terminated: no,
            stopped: no,
            continued: 0,
            last_signal: 0,
            last_action: "",
            caught: []
        }
    end

    to signals_make()
        give back signals_new()
    end

    to signal_valid(q111_sig)
        if q111_sig >= 1 and q111_sig < NSIG then
            give back yes
        end
        give back no
    end

    to signal_catchable(q112_sig)
        if q112_sig is SIGKILL or q112_sig is SIGSTOP then
            give back no
        end
        give back yes
    end

    to signal_name(q113_sig)
        if q113_sig is SIGHUP then
            give back "SIGHUP"
        end
        if q113_sig is SIGINT then
            give back "SIGINT"
        end
        if q113_sig is SIGQUIT then
            give back "SIGQUIT"
        end
        if q113_sig is SIGILL then
            give back "SIGILL"
        end
        if q113_sig is SIGTRAP then
            give back "SIGTRAP"
        end
        if q113_sig is SIGABRT then
            give back "SIGABRT"
        end
        if q113_sig is SIGBUS then
            give back "SIGBUS"
        end
        if q113_sig is SIGFPE then
            give back "SIGFPE"
        end
        if q113_sig is SIGKILL then
            give back "SIGKILL"
        end
        if q113_sig is SIGUSR1 then
            give back "SIGUSR1"
        end
        if q113_sig is SIGSEGV then
            give back "SIGSEGV"
        end
        if q113_sig is SIGUSR2 then
            give back "SIGUSR2"
        end
        if q113_sig is SIGPIPE then
            give back "SIGPIPE"
        end
        if q113_sig is SIGALRM then
            give back "SIGALRM"
        end
        if q113_sig is SIGTERM then
            give back "SIGTERM"
        end
        if q113_sig is SIGCHLD then
            give back "SIGCHLD"
        end
        if q113_sig is SIGCONT then
            give back "SIGCONT"
        end
        if q113_sig is SIGSTOP then
            give back "SIGSTOP"
        end
        if q113_sig is SIGTSTP then
            give back "SIGTSTP"
        end
        give back "SIG_UNKNOWN"
    end

    to signal_default_action(q114_sig)
        if q114_sig is SIGCHLD then
            give back ACTION_IGNORE
        end
        if q114_sig is SIGCONT then
            give back ACTION_CONTINUE
        end
        if q114_sig is SIGSTOP or q114_sig is SIGTSTP then
            give back ACTION_STOP
        end
        give back ACTION_TERMINATE
    end

    to signal_handler(q115_state, q115_sig)
        if signal_valid(q115_sig) is no then
            give back nothing
        end
        give back q115_state.handlers[q115_sig]
    end

    to signal_is_pending(q116_state, q116_sig)
        if signal_valid(q116_sig) is no then
            give back no
        end
        give back q116_state.pending[q116_sig]
    end

    to signal_is_blocked(q117_state, q117_sig)
        if signal_valid(q117_sig) is no then
            give back no
        end
        give back q117_state.blocked[q117_sig]
    end

    to signal_set(q118_state, q118_sig, q118_action)
        if signal_valid(q118_sig) is no then
            give back {ok: no, state: q118_state, sig: q118_sig, reason: "bad_signal"}
        end
        if signal_catchable(q118_sig) is no then
            give back {ok: no, state: q118_state, sig: q118_sig, reason: "uncatchable"}
        end
        if q118_action < SIG_DFL then
            give back {ok: no, state: q118_state, sig: q118_sig, reason: "bad_action"}
        end
        set q118_state.handlers to list_set(q118_state.handlers, q118_sig, q118_action)
        give back {ok: yes, state: q118_state, sig: q118_sig, reason: "ok"}
    end

    to signal_handle(q119_state, q119_sig, q119_handler)
        give back signal_set(q119_state, q119_sig, q119_handler)
    end

    to signal_ignore(q120_state, q120_sig)
        give back signal_set(q120_state, q120_sig, SIG_IGN)
    end

    to signal_default(q121_state, q121_sig)
        give back signal_set(q121_state, q121_sig, SIG_DFL)
    end

    to signal_block(q122_state, q122_sig)
        if signal_valid(q122_sig) is no then
            give back {ok: no, state: q122_state, sig: q122_sig, reason: "bad_signal"}
        end
        if signal_catchable(q122_sig) is no then
            give back {ok: no, state: q122_state, sig: q122_sig, reason: "uncatchable"}
        end
        set q122_state.blocked to list_set(q122_state.blocked, q122_sig, yes)
        give back {ok: yes, state: q122_state, sig: q122_sig, reason: "ok"}
    end

    to signal_unblock(q123_state, q123_sig)
        if signal_valid(q123_sig) is no then
            give back {ok: no, state: q123_state, sig: q123_sig, reason: "bad_signal"}
        end
        set q123_state.blocked to list_set(q123_state.blocked, q123_sig, no)
        give back {ok: yes, state: q123_state, sig: q123_sig, reason: "ok"}
    end

    to signal_raise(q124_state, q124_sig)
        if signal_valid(q124_sig) is no then
            give back {ok: no, state: q124_state, sig: q124_sig, reason: "bad_signal"}
        end
        if q124_state.pending[q124_sig] is no then
            set q124_state.pending to list_set(q124_state.pending, q124_sig, yes)
            set q124_state.pending_count to q124_state.pending_count + 1
        end
        set q124_state.last_signal to q124_sig
        give back {ok: yes, state: q124_state, sig: q124_sig, reason: "pending"}
    end

    to signal_pending_signals(q125_state)
        set q125_out to []
        set q125_i to 1
        while q125_i < NSIG
            if q125_state.pending[q125_i] is yes then
                set q125_out to push(q125_out, q125_i)
            end
            set q125_i to q125_i + 1
        end
        give back q125_out
    end

    to signal_blocked_signals(q126_state)
        set q126_out to []
        set q126_i to 1
        while q126_i < NSIG
            if q126_state.blocked[q126_i] is yes then
                set q126_out to push(q126_out, q126_i)
            end
            set q126_i to q126_i + 1
        end
        give back q126_out
    end

    to signal_deliver(q130_state)
        set q130_i to 1
        while q130_i < NSIG
            if q130_state.pending[q130_i] is yes and q130_state.blocked[q130_i] is no then
                set q130_state.pending to list_set(q130_state.pending, q130_i, no)
                set q130_state.pending_count to q130_state.pending_count - 1
                set q130_state.last_signal to q130_i
                set q130_action to q130_state.handlers[q130_i]
                if q130_action is SIG_IGN then
                    set q130_state.ignored to q130_state.ignored + 1
                    set q130_state.last_action to "ignored"
                else if q130_action >= SIG_HANDLER_MIN then
                    set q130_state.handler_calls to q130_state.handler_calls + 1
                    set q130_state.deliveries to q130_state.deliveries + 1
                    set q130_state.caught to push(q130_state.caught, q130_i)
                    set q130_state.last_action to "handled"
                else
                    set q130_default to signal_default_action(q130_i)
                    if q130_default is ACTION_IGNORE then
                        set q130_state.ignored to q130_state.ignored + 1
                        set q130_state.last_action to "ignored"
                    else if q130_default is ACTION_CONTINUE then
                        set q130_state.stopped to no
                        set q130_state.continued to q130_state.continued + 1
                        set q130_state.deliveries to q130_state.deliveries + 1
                        set q130_state.last_action to "continued"
                    else if q130_default is ACTION_STOP then
                        set q130_state.stopped to yes
                        set q130_state.default_actions to q130_state.default_actions + 1
                        set q130_state.deliveries to q130_state.deliveries + 1
                        set q130_state.last_action to "stopped"
                    else
                        set q130_state.terminated to yes
                        set q130_state.default_actions to q130_state.default_actions + 1
                        set q130_state.deliveries to q130_state.deliveries + 1
                        set q130_state.last_action to "terminated"
                    end
                end
            end
            set q130_i to q130_i + 1
        end
        give back q130_state
    end

    to signal_raise_now(q131_state, q131_sig)
        set q131_raised to signal_raise(q131_state, q131_sig)
        if q131_raised.ok is no then
            give back {ok: no, state: q131_raised.state, sig: q131_sig, reason: q131_raised.reason}
        end
        set q131_delivered to signal_deliver(q131_raised.state)
        give back {ok: yes, state: q131_delivered, sig: q131_sig, reason: "delivered"}
    end

    to signal_stats(q132_state)
        give back {
            pending: q132_state.pending_count,
            deliveries: q132_state.deliveries,
            ignored: q132_state.ignored,
            default_actions: q132_state.default_actions,
            handler_calls: q132_state.handler_calls,
            terminated: q132_state.terminated,
            stopped: q132_state.stopped,
            continued: q132_state.continued,
            last_signal: q132_state.last_signal,
            last_action: q132_state.last_action
        }
    end

    to pipe_write_signals(q068_pipe, q068_signals, q068_data)
        set q068_result to pipe_write(q068_pipe, q068_data)
        if q068_result.signal is SIGPIPE then
            set q068_raised to signal_raise(q068_signals, SIGPIPE)
            set q068_delivered to signal_deliver(q068_raised.state)
            give back {
                ok: q068_result.ok,
                pipe: q068_result.pipe,
                signals: q068_delivered,
                written: q068_result.written,
                remaining: q068_result.remaining,
                reason: q068_result.reason,
                signal: SIGPIPE
            }
        end
        give back {
            ok: q068_result.ok,
            pipe: q068_result.pipe,
            signals: q068_signals,
            written: q068_result.written,
            remaining: q068_result.remaining,
            reason: q068_result.reason,
            signal: 0
        }
    end

    export all
end
