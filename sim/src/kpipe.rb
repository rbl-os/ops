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
    constant KPIPE_MAX_COPY_DEPTH to 64
    constant KPIPE_MAX_COPY_NODES to 65536
    constant KPIPE_MAX_PIPE_QUEUED_BYTES to 1048576
    constant KPIPE_MAX_TABLE_QUEUED_BYTES to 4194304
    constant KPIPE_MAX_PIPE_COMPLETION_BYTES to 1048576
    constant KPIPE_MAX_TABLE_COMPLETION_BYTES to 4194304
    constant KPIPE_MAX_TABLE_RING_CAPACITY to 262144
    constant KPIPE_FD_MAX to 1073741824
    constant KPIPE_FD_EXHAUSTED to 1073741825
    constant KPIPE_FD_INVALID to -1
    constant KPIPE_MAX_COUNT to 65536
    constant KPIPE_MAX_SAFE_INTEGER to 9007199254740991
    constant KPIPE_MAX_REASON_LEN to 32
    constant KPIPE_MAX_KIND_LEN to 16
    constant KPIPE_SEAL to "kpipe_canonical_v1"

    constant READ_END to "read"
    constant WRITE_END to "write"

    constant SIGPIPE to 13

    to kp_is_integer(kp004_value)
        if is_number(kp004_value) is no then
            give back no
        end
        if kp004_value is not kp004_value then
            give back no
        end
        if kp004_value > KPIPE_MAX_SAFE_INTEGER or kp004_value < 0 - KPIPE_MAX_SAFE_INTEGER then
            give back no
        end
        if floor(kp004_value) is not kp004_value then
            give back no
        end
        give back yes
    end

    to kp_list_set(kp001_items, kp001_index, kp001_value)
        if is_list(kp001_items) is no then
            give back []
        end
        set kp001_len to length(kp001_items)
        if kp_is_integer(kp001_index) is no then
            give back take(kp001_items, kp001_len)
        end
        if kp001_index < 0 or kp001_index >= kp001_len then
            give back take(kp001_items, kp001_len)
        end
        give back chain(chain(take(kp001_items, kp001_index), [kp001_value]), skip(kp001_items, kp001_index + 1))
    end

    to kp_list_remove_at(kp002_items, kp002_index)
        if is_list(kp002_items) is no then
            give back []
        end
        set kp002_len to length(kp002_items)
        if kp_is_integer(kp002_index) is no then
            give back take(kp002_items, kp002_len)
        end
        if kp002_index < 0 or kp002_index >= kp002_len then
            give back take(kp002_items, kp002_len)
        end
        give back chain(take(kp002_items, kp002_index), skip(kp002_items, kp002_index + 1))
    end

    to kp_list_slice_from(kp003_items, kp003_start)
        if is_list(kp003_items) is no then
            give back []
        end
        if kp_is_integer(kp003_start) is no then
            give back []
        end
        if kp003_start >= length(kp003_items) then
            give back []
        end
        set kp003_i to kp003_start
        if kp003_i < 0 then
            set kp003_i to 0
        end
        if kp003_i >= length(kp003_items) then
            give back []
        end
        set kp003_out to skip(kp003_items, kp003_i)
        give back kp003_out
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

    to kp_is_valid_fd(kp004_fd)
        if kp_is_integer(kp004_fd) is no then
            give back no
        end
        if kp004_fd < 0 or kp004_fd > KPIPE_FD_MAX then
            give back no
        end
        give back yes
    end

    to kp_is_valid_tid(kp004_tid)
        if kp_is_integer(kp004_tid) is no then
            give back no
        end
        if kp004_tid < 0 then
            give back no
        end
        give back yes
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
        if kp004_value > KPIPE_MAX_COUNT then
            give back KPIPE_MAX_COUNT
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

    to kp_clamp_data_offset(kp006_data, kp006_offset)
        if is_list(kp006_data) is no then
            give back nothing
        end
        set kp006_len to length(kp006_data)
        if kp_is_integer(kp006_offset) is no then
            give back nothing
        end
        if kp006_offset < 0 then
            give back nothing
        end
        if kp006_offset > kp006_len then
            give back nothing
        end
        give back kp006_offset
    end

    to kp_bytes_valid_chunk(kp006_data, kp006_start, kp006_end)
        if is_list(kp006_data) is no then
            give back no
        end
        set kp006_len to length(kp006_data)
        set kp006_lo to kp006_start
        if kp_is_integer(kp006_lo) is no then
            give back no
        end
        set kp006_hi to kp006_end
        if kp_is_integer(kp006_hi) is no then
            give back no
        end
        if kp006_lo < 0 or kp006_hi < 0 then
            give back no
        end
        if kp006_lo > kp006_len or kp006_hi > kp006_len then
            give back no
        end
        if kp006_hi < kp006_lo then
            give back no
        end
        if kp006_hi is kp006_lo then
            give back yes
        end
        set kp006_slice to kp006_data
        if kp006_lo > 0 or kp006_hi < kp006_len then
            set kp006_slice to take(skip(kp006_data, kp006_lo), kp006_hi - kp006_lo)
        end
        set kp006_size to length(kp006_slice)
        if kp006_size >= 16 then
            set kp006_checked to might fail bytes.text(kp006_slice)
            if is_text(kp006_checked) is yes then
                if length(kp006_checked) is kp006_size then
                    set kp006_returned to might fail bytes.from_text(kp006_checked)
                    if is_list(kp006_returned) is yes then
                        if kp006_returned is kp006_slice then
                            give back yes
                        end
                    end
                end
            end
        end
        set kp006_pos to 0
        while kp006_pos < kp006_size
            set kp006_value to kp006_slice[kp006_pos]
            if kp_is_integer(kp006_value) is no then
                give back no
            end
            if kp006_value < 0 or kp006_value > 255 then
                give back no
            end
            set kp006_pos to kp006_pos + 1
        end
        give back yes
    end

    to kp_bytes_valid(kp006_data)
        if is_list(kp006_data) is no then
            give back no
        end
        set kp006_data_len to length(kp006_data)
        if kp006_data_len is 0 then
            give back yes
        end
        if kp006_data_len > KPIPE_MAX_WAITER_BYTES then
            give back no
        end
        if kp006_data_len >= 16 then
            set kp006_text to might fail bytes.text(kp006_data)
            if is_text(kp006_text) is yes then
                if length(kp006_text) is kp006_data_len then
                    set kp006_back to might fail bytes.from_text(kp006_text)
                    if is_list(kp006_back) is yes then
                        if kp006_back is kp006_data then
                            give back yes
                        end
                    end
                end
            end
        end
        set kp006_bi to 0
        while kp006_bi < kp006_data_len
            set kp006_byte to kp006_data[kp006_bi]
            if is_number(kp006_byte) is no then
                give back no
            end
            if kp006_byte is not kp006_byte then
                give back no
            end
            if kp006_byte < 0 or kp006_byte > 255 then
                give back no
            end
            if floor(kp006_byte) is not kp006_byte then
                give back no
            end
            set kp006_bi to kp006_bi + 1
        end
        give back yes
    end


    to kp_bytes_valid_range(kp006_data, kp006_start, kp006_count)
        if is_list(kp006_data) is no then
            give back no
        end
        set kp006_len to length(kp006_data)
        if kp_is_integer(kp006_start) is yes and kp_is_integer(kp006_count) is yes then
            if kp006_start is 0 and kp006_count is kp006_len then
                give back kp_bytes_valid(kp006_data)
            end
        end
        set kp006_begin to kp_clamp_data_offset(kp006_data, kp006_start)
        if kp_is_integer(kp006_begin) is no then
            give back no
        end
        set kp006_limit to kp006_count
        if kp_is_integer(kp006_limit) is no then
            give back no
        end
        if kp006_limit < 0 then
            give back no
        end
        if kp006_limit > kp006_len - kp006_begin then
            give back no
        end
        if kp006_limit > KPIPE_MAX_WAITER_BYTES then
            give back no
        end
        set kp006_end to kp006_begin + kp006_limit
        set kp006_pos to kp006_begin
        while kp006_pos < kp006_end
            set kp006_next to kp006_pos + 262144
            if kp006_next > kp006_end then
                set kp006_next to kp006_end
            end
            if kp_bytes_valid_chunk(kp006_data, kp006_pos, kp006_next) is no then
                give back no
            end
            set kp006_pos to kp006_next
        end
        give back yes
    end

    to kp_bytes_valid_prefix(kp006_data, kp006_count)
        give back kp_bytes_valid_range(kp006_data, 0, kp006_count)
    end

    to kp_list_copy(kp090_items)
        set kp090_out to []
        if is_list(kp090_items) is no then
            give back kp090_out
        end
        give back take(kp090_items, length(kp090_items))
    end

    to kp_list_contains(kp091_items, kp091_value)
        if is_list(kp091_items) is no then
            give back no
        end
        for each kp091_item in kp091_items
            if kp091_item is kp091_value then
                give back yes
            end
        end
        give back no
    end

    to kp_kind_is_valid(kp091a_value, kp091a_expected)
        if is_text(kp091a_value) is no then
            give back no
        end
        if length(kp091a_value) > KPIPE_MAX_KIND_LEN then
            give back no
        end
        if kp091a_value is kp091a_expected then
            give back yes
        end
        give back no
    end

    to kp_reason_is_known(kp091b_value, kp091b_allow_empty)
        if is_text(kp091b_value) is no then
            give back no
        end
        if length(kp091b_value) > KPIPE_MAX_REASON_LEN then
            give back no
        end
        if kp091b_value is "" then
            if kp091b_allow_empty is yes then
                give back yes
            end
            give back no
        end
        if kp091b_value is "ok" or kp091b_value is "eof" or kp091b_value is "bad_fd" or kp091b_value is "broken_pipe" or kp091b_value is "bad_byte" or kp091b_value is "bad_data" or kp091b_value is "would_block" or kp091b_value is "resource_limit" or kp091b_value is "bad_pipe" or kp091b_value is "bad_table" or kp091b_value is "bad_ring" or kp091b_value is "bad_tid" or kp091b_value is "bad_completion" or kp091b_value is "duplicate_tid" or kp091b_value is "empty" or kp091b_value is "full" or kp091b_value is "partial" or kp091b_value is "table_full" or kp091b_value is "fd_exhausted" or kp091b_value is "wrong_end" or kp091b_value is "already_closed" or kp091b_value is "no_result" or kp091b_value is "bad_count" then
            give back yes
        end
        give back no
    end

    to kp_completion_reason_is_valid(kp091c_value)
        if kp091c_value is "ok" or kp091c_value is "eof" or kp091c_value is "bad_fd" or kp091c_value is "broken_pipe" or kp091c_value is "bad_byte" or kp091c_value is "bad_data" or kp091c_value is "would_block" or kp091c_value is "resource_limit" or kp091c_value is "bad_tid" or kp091c_value is "duplicate_tid" or kp091c_value is "bad_completion" or kp091c_value is "bad_pipe" or kp091c_value is "bad_ring" then
            give back yes
        end
        give back no
    end

    to kp_completion_reason_is_failure(kp091d_value)
        if kp091d_value is "bad_fd" or kp091d_value is "broken_pipe" or kp091d_value is "bad_byte" or kp091d_value is "bad_data" or kp091d_value is "would_block" or kp091d_value is "resource_limit" or kp091d_value is "bad_tid" or kp091d_value is "duplicate_tid" or kp091d_value is "bad_completion" or kp091d_value is "bad_pipe" or kp091d_value is "bad_ring" then
            give back yes
        end
        give back no
    end

    to kp_sorted_contains(kp091b_items, kp091b_value)
        if is_list(kp091b_items) is no then
            give back no
        end
        set kp091b_lo to 0
        set kp091b_hi to length(kp091b_items) - 1
        while kp091b_lo <= kp091b_hi
            set kp091b_mid to floor((kp091b_lo + kp091b_hi) / 2)
            set kp091b_cur to kp091b_items[kp091b_mid]
            if kp091b_cur is kp091b_value then
                give back yes
            end
            if kp091b_cur < kp091b_value then
                set kp091b_lo to kp091b_mid + 1
            else
                set kp091b_hi to kp091b_mid - 1
            end
        end
        give back no
    end

    to kp_sorted_add(kp091c_items, kp091c_value)
        if is_list(kp091c_items) is no then
            give back [kp091c_value]
        end
        if kp_sorted_contains(kp091c_items, kp091c_value) is yes then
            give back kp091c_items
        end
        set kp091c_out to []
        set kp091c_done to no
        for each kp091c_item in kp091c_items
            if kp091c_done is no and kp091c_value < kp091c_item then
                set kp091c_out to push(kp091c_out, kp091c_value)
                set kp091c_done to yes
            end
            set kp091c_out to push(kp091c_out, kp091c_item)
        end
        if kp091c_done is no then
            set kp091c_out to push(kp091c_out, kp091c_value)
        end
        give back kp091c_out
    end

    to kp_fd_set_bounded(kp091d_items, kp091d_limit)
        set kp091d_set to []
        if is_list(kp091d_items) is no then
            give back kp091d_set
        end
        set kp091d_inspected to 0
        for each kp091d_fd in kp091d_items
            if kp091d_inspected >= kp091d_limit or length(kp091d_set) >= kp091d_limit then
                give back kp091d_set
            end
            set kp091d_inspected to kp091d_inspected + 1
            if kp_is_valid_fd(kp091d_fd) is yes then
                set kp091d_set to kp_sorted_add(kp091d_set, kp091d_fd)
            end
        end
        give back kp091d_set
    end

    to kp_safe_list_len(kp090_items)
        if is_list(kp090_items) is no then
            give back 0
        end
        give back length(kp090_items)
    end

    to kp_safe_nonneg(kp090_value, kp090_fallback)
        if kp_is_integer(kp090_value) is no then
            give back kp090_fallback
        end
        if kp090_value < 0 then
            give back kp090_fallback
        end
        give back kp090_value
    end

    to kp_safe_bool(kp090_value, kp090_fallback)
        if kp090_value is yes then
            give back yes
        end
        if kp090_value is no then
            give back no
        end
        give back kp090_fallback
    end

    to kp_is_bool(kp090_value)
        if kp090_value is yes then
            give back yes
        end
        if kp090_value is no then
            give back yes
        end
        give back no
    end

    to kp_safe_byte(kp090_value)
        if kp_is_integer(kp090_value) is no then
            give back 0
        end
        if kp090_value < 0 or kp090_value > 255 then
            give back 0
        end
        give back kp090_value
    end

    to kp_sanitize_bytes(kp090_items)
        if is_list(kp090_items) is no then
            give back []
        end
        give back map(kp090_items, to (kp090_byte)
            give back kp_safe_byte(kp090_byte)
        end)
    end

    to kp_completion_data_len(kp092_completion)
        if is_record(kp092_completion) is no then
            give back 0
        end
        if is_list(kp092_completion.data) is no then
            give back 0
        end
        give back length(kp092_completion.data)
    end

    to kp_pipe_queued_bytes(kp092_pipe)
        set kp092_total to 0
        if is_record(kp092_pipe) is no then
            give back 0
        end
        if is_list(kp092_pipe.read_waiters) is yes then
            for each kp092_waiter in kp092_pipe.read_waiters
                if is_record(kp092_waiter) is yes then
                    if is_list(kp092_waiter.data) is yes then
                        set kp092_total to kp092_total + length(kp092_waiter.data)
                    end
                end
            end
        end
        if is_list(kp092_pipe.write_waiters) is yes then
            for each kp092_waiter in kp092_pipe.write_waiters
                if is_record(kp092_waiter) is yes then
                    if is_list(kp092_waiter.data) is yes then
                        set kp092_total to kp092_total + length(kp092_waiter.data)
                    end
                end
            end
        end
        give back kp092_total
    end

    to kp_pipe_completion_bytes(kp092_pipe)
        set kp092_total to 0
        if is_record(kp092_pipe) is no then
            give back 0
        end
        if is_list(kp092_pipe.completions) is no then
            give back 0
        end
        for each kp092_completion in kp092_pipe.completions
            set kp092_total to kp092_total + kp_completion_data_len(kp092_completion)
        end
        give back kp092_total
    end

    to kp_pipe_queued_limit(kp092_pipe)
        if is_record(kp092_pipe) is no then
            give back KPIPE_MAX_PIPE_QUEUED_BYTES
        end
        set kp092_limit to kp092_pipe.queued_budget
        if kp_is_integer(kp092_limit) is no then
            give back KPIPE_MAX_PIPE_QUEUED_BYTES
        end
        if kp092_limit < 0 or kp092_limit > KPIPE_MAX_PIPE_QUEUED_BYTES then
            give back KPIPE_MAX_PIPE_QUEUED_BYTES
        end
        give back kp092_limit
    end

    to kp_pipe_completion_limit(kp092_pipe)
        if is_record(kp092_pipe) is no then
            give back KPIPE_MAX_PIPE_COMPLETION_BYTES
        end
        set kp092_limit to kp092_pipe.completion_budget
        if kp_is_integer(kp092_limit) is no then
            give back KPIPE_MAX_PIPE_COMPLETION_BYTES
        end
        if kp092_limit < 0 or kp092_limit > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            give back KPIPE_MAX_PIPE_COMPLETION_BYTES
        end
        give back kp092_limit
    end

    to kp_pipe_completion_fits(kp092_pipe, kp092_extra)
        if is_record(kp092_pipe) is no then
            give back no
        end
        if kp_is_integer(kp092_extra) is no then
            give back no
        end
        if kp092_extra < 0 or kp092_extra > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            give back no
        end
        if kp_safe_list_len(kp092_pipe.completions) >= KPIPE_MAX_COMPLETIONS then
            give back no
        end
        if kp_pipe_completion_bytes(kp092_pipe) + kp092_extra > kp_pipe_completion_limit(kp092_pipe) then
            give back no
        end
        give back yes
    end

    to kp_table_queued_bytes(kp092_table)
        set kp092_total to 0
        if is_record(kp092_table) is no then
            give back 0
        end
        if is_list(kp092_table.pipes) is no then
            give back 0
        end
        for each kp092_pipe in kp092_table.pipes
            set kp092_total to kp092_total + kp_pipe_queued_bytes(kp092_pipe)
        end
        give back kp092_total
    end

    to kp_table_completion_bytes(kp092_table)
        set kp092_total to 0
        if is_record(kp092_table) is no then
            give back 0
        end
        if is_list(kp092_table.pipes) is no then
            give back 0
        end
        for each kp092_pipe in kp092_table.pipes
            set kp092_total to kp092_total + kp_pipe_completion_bytes(kp092_pipe)
        end
        give back kp092_total
    end

    to kp_trim_last(kp092_items)
        if is_list(kp092_items) is no then
            give back []
        end
        set kp092_len to length(kp092_items)
        if kp092_len <= 0 then
            give back []
        end
        give back take(kp092_items, kp092_len - 1)
    end

    to kp_list_deep_copy_state(kp092_items, kp092_depth, kp092_state)
        if is_list(kp092_items) is no then
            give back []
        end
        if is_record(kp092_state) is no then
            give back []
        end
        set kp092_start_depth to kp092_depth
        if is_number(kp092_start_depth) is yes then
            if kp092_start_depth > KPIPE_MAX_COPY_DEPTH then
                set kp092_state.truncated to yes
                give back []
            end
        end
        if kp_is_integer(kp092_start_depth) is no then
            set kp092_start_depth to 0
        else if kp092_start_depth < 0 then
            set kp092_start_depth to 0
        end
        set kp092_base_nodes to 0
        if kp_is_integer(kp092_state.nodes) is yes then
            if kp092_state.nodes >= 0 then
                set kp092_base_nodes to kp092_state.nodes
            end
        end
        set kp092_state.nodes to kp092_base_nodes
        if kp092_base_nodes >= KPIPE_MAX_COPY_NODES then
            set kp092_state.truncated to yes
            give back []
        end
        if kp_safe_bool(kp092_state.truncated, no) is yes then
            set kp092_state.truncated to yes
            give back []
        end
        if length(kp092_items) > KPIPE_MAX_COPY_NODES - kp092_base_nodes then
            set kp092_state.truncated to yes
            give back []
        end
        set kp092_slot0 to []
        set kp092_slot1 to []
        set kp092_slot2 to []
        set kp092_slot3 to []
        set kp092_slot4 to []
        set kp092_slot5 to []
        set kp092_slot6 to []
        set kp092_slot7 to []
        set kp092_slot8 to []
        set kp092_slot9 to []
        set kp092_slot10 to []
        set kp092_slot11 to []
        set kp092_slot12 to []
        set kp092_slot13 to []
        set kp092_slot14 to []
        set kp092_slot15 to []
        set kp092_slot16 to []
        set kp092_slot17 to []
        set kp092_slot18 to []
        set kp092_slot19 to []
        set kp092_slot20 to []
        set kp092_slot21 to []
        set kp092_slot22 to []
        set kp092_slot23 to []
        set kp092_slot24 to []
        set kp092_slot25 to []
        set kp092_slot26 to []
        set kp092_slot27 to []
        set kp092_slot28 to []
        set kp092_slot29 to []
        set kp092_slot30 to []
        set kp092_slot31 to []
        set kp092_slot32 to []
        set kp092_slot33 to []
        set kp092_slot34 to []
        set kp092_slot35 to []
        set kp092_slot36 to []
        set kp092_slot37 to []
        set kp092_slot38 to []
        set kp092_slot39 to []
        set kp092_slot40 to []
        set kp092_slot41 to []
        set kp092_slot42 to []
        set kp092_slot43 to []
        set kp092_slot44 to []
        set kp092_slot45 to []
        set kp092_slot46 to []
        set kp092_slot47 to []
        set kp092_slot48 to []
        set kp092_slot49 to []
        set kp092_slot50 to []
        set kp092_slot51 to []
        set kp092_slot52 to []
        set kp092_slot53 to []
        set kp092_slot54 to []
        set kp092_slot55 to []
        set kp092_slot56 to []
        set kp092_slot57 to []
        set kp092_slot58 to []
        set kp092_slot59 to []
        set kp092_slot60 to []
        set kp092_slot61 to []
        set kp092_slot62 to []
        set kp092_slot63 to []
        set kp092_slot64 to []
        set kp092_total to kp092_base_nodes
        set kp092_stack to {
            src: kp092_items,
            idx: 0,
            depth: kp092_start_depth,
            chain: {items: kp092_items, prev: nothing},
            level: 0,
            prev: nothing
        }
        while is_record(kp092_stack) is yes
            set kp092_top to kp092_stack
            set kp092_level to kp092_top.level
            set kp092_src to kp092_top.src
            set kp092_idx to kp092_top.idx
            set kp092_done to no
            if kp092_idx >= length(kp092_src) then
                set kp092_done to yes
            else
                set kp092_item to kp092_src[kp092_idx]
                while kp092_idx < length(kp092_src) and is_list(kp092_item) is no
                    if kp092_total >= KPIPE_MAX_COPY_NODES then
                        set kp092_state.nodes to kp092_base_nodes
                        set kp092_state.truncated to yes
                        give back []
                    end
                    set kp092_total to kp092_total + 1
                    if kp092_level <= 32 then
                        if kp092_level <= 16 then
                            if kp092_level <= 8 then
                                if kp092_level <= 4 then
                                    if kp092_level <= 2 then
                                        if kp092_level <= 1 then
                                            if kp092_level <= 0 then
                                                append("kp092_slot0", kp092_item)
                                            else
                                                append("kp092_slot1", kp092_item)
                                            end
                                        else
                                            append("kp092_slot2", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 3 then
                                            append("kp092_slot3", kp092_item)
                                        else
                                            append("kp092_slot4", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 6 then
                                        if kp092_level <= 5 then
                                            append("kp092_slot5", kp092_item)
                                        else
                                            append("kp092_slot6", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 7 then
                                            append("kp092_slot7", kp092_item)
                                        else
                                            append("kp092_slot8", kp092_item)
                                        end
                                    end
                                end
                            else
                                if kp092_level <= 12 then
                                    if kp092_level <= 10 then
                                        if kp092_level <= 9 then
                                            append("kp092_slot9", kp092_item)
                                        else
                                            append("kp092_slot10", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 11 then
                                            append("kp092_slot11", kp092_item)
                                        else
                                            append("kp092_slot12", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 14 then
                                        if kp092_level <= 13 then
                                            append("kp092_slot13", kp092_item)
                                        else
                                            append("kp092_slot14", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 15 then
                                            append("kp092_slot15", kp092_item)
                                        else
                                            append("kp092_slot16", kp092_item)
                                        end
                                    end
                                end
                            end
                        else
                            if kp092_level <= 24 then
                                if kp092_level <= 20 then
                                    if kp092_level <= 18 then
                                        if kp092_level <= 17 then
                                            append("kp092_slot17", kp092_item)
                                        else
                                            append("kp092_slot18", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 19 then
                                            append("kp092_slot19", kp092_item)
                                        else
                                            append("kp092_slot20", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 22 then
                                        if kp092_level <= 21 then
                                            append("kp092_slot21", kp092_item)
                                        else
                                            append("kp092_slot22", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 23 then
                                            append("kp092_slot23", kp092_item)
                                        else
                                            append("kp092_slot24", kp092_item)
                                        end
                                    end
                                end
                            else
                                if kp092_level <= 28 then
                                    if kp092_level <= 26 then
                                        if kp092_level <= 25 then
                                            append("kp092_slot25", kp092_item)
                                        else
                                            append("kp092_slot26", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 27 then
                                            append("kp092_slot27", kp092_item)
                                        else
                                            append("kp092_slot28", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 30 then
                                        if kp092_level <= 29 then
                                            append("kp092_slot29", kp092_item)
                                        else
                                            append("kp092_slot30", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 31 then
                                            append("kp092_slot31", kp092_item)
                                        else
                                            append("kp092_slot32", kp092_item)
                                        end
                                    end
                                end
                            end
                        end
                    else
                        if kp092_level <= 48 then
                            if kp092_level <= 40 then
                                if kp092_level <= 36 then
                                    if kp092_level <= 34 then
                                        if kp092_level <= 33 then
                                            append("kp092_slot33", kp092_item)
                                        else
                                            append("kp092_slot34", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 35 then
                                            append("kp092_slot35", kp092_item)
                                        else
                                            append("kp092_slot36", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 38 then
                                        if kp092_level <= 37 then
                                            append("kp092_slot37", kp092_item)
                                        else
                                            append("kp092_slot38", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 39 then
                                            append("kp092_slot39", kp092_item)
                                        else
                                            append("kp092_slot40", kp092_item)
                                        end
                                    end
                                end
                            else
                                if kp092_level <= 44 then
                                    if kp092_level <= 42 then
                                        if kp092_level <= 41 then
                                            append("kp092_slot41", kp092_item)
                                        else
                                            append("kp092_slot42", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 43 then
                                            append("kp092_slot43", kp092_item)
                                        else
                                            append("kp092_slot44", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 46 then
                                        if kp092_level <= 45 then
                                            append("kp092_slot45", kp092_item)
                                        else
                                            append("kp092_slot46", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 47 then
                                            append("kp092_slot47", kp092_item)
                                        else
                                            append("kp092_slot48", kp092_item)
                                        end
                                    end
                                end
                            end
                        else
                            if kp092_level <= 56 then
                                if kp092_level <= 52 then
                                    if kp092_level <= 50 then
                                        if kp092_level <= 49 then
                                            append("kp092_slot49", kp092_item)
                                        else
                                            append("kp092_slot50", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 51 then
                                            append("kp092_slot51", kp092_item)
                                        else
                                            append("kp092_slot52", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 54 then
                                        if kp092_level <= 53 then
                                            append("kp092_slot53", kp092_item)
                                        else
                                            append("kp092_slot54", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 55 then
                                            append("kp092_slot55", kp092_item)
                                        else
                                            append("kp092_slot56", kp092_item)
                                        end
                                    end
                                end
                            else
                                if kp092_level <= 60 then
                                    if kp092_level <= 58 then
                                        if kp092_level <= 57 then
                                            append("kp092_slot57", kp092_item)
                                        else
                                            append("kp092_slot58", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 59 then
                                            append("kp092_slot59", kp092_item)
                                        else
                                            append("kp092_slot60", kp092_item)
                                        end
                                    end
                                else
                                    if kp092_level <= 62 then
                                        if kp092_level <= 61 then
                                            append("kp092_slot61", kp092_item)
                                        else
                                            append("kp092_slot62", kp092_item)
                                        end
                                    else
                                        if kp092_level <= 63 then
                                            append("kp092_slot63", kp092_item)
                                        else
                                            append("kp092_slot64", kp092_item)
                                        end
                                    end
                                end
                            end
                        end
                    end
                    set kp092_idx to kp092_idx + 1
                    if kp092_idx < length(kp092_src) then
                        set kp092_item to kp092_src[kp092_idx]
                    end
                end
                if kp092_idx >= length(kp092_src) then
                    set kp092_done to yes
                else
                    if kp092_total >= KPIPE_MAX_COPY_NODES then
                        set kp092_state.nodes to kp092_base_nodes
                        set kp092_state.truncated to yes
                        give back []
                    end
                    if kp092_top.depth >= KPIPE_MAX_COPY_DEPTH then
                        set kp092_state.nodes to kp092_base_nodes
                        set kp092_state.truncated to yes
                        give back []
                    end
                    set kp092_cur to kp092_top.chain
                    while is_record(kp092_cur) is yes
                        if kp092_cur.items is kp092_item then
                            set kp092_state.nodes to kp092_base_nodes
                            set kp092_state.truncated to yes
                            give back []
                        end
                        set kp092_cur to kp092_cur.prev
                    end
                    set kp092_total to kp092_total + 1
                    set kp092_stack to {
                        src: kp092_src,
                        idx: kp092_idx + 1,
                        depth: kp092_top.depth,
                        chain: kp092_top.chain,
                        level: kp092_level,
                        prev: kp092_top.prev
                    }
                    set kp092_stack to {
                        src: kp092_item,
                        idx: 0,
                        depth: kp092_top.depth + 1,
                        chain: {items: kp092_item, prev: kp092_top.chain},
                        level: kp092_level + 1,
                        prev: kp092_stack
                    }
                end
            end
            if kp092_done is yes then
                set kp092_finished to []
                if kp092_level <= 32 then
                    if kp092_level <= 16 then
                        if kp092_level <= 8 then
                            if kp092_level <= 4 then
                                if kp092_level <= 2 then
                                    if kp092_level <= 1 then
                                        if kp092_level <= 0 then
                                            set kp092_finished to kp092_slot0
                                            set kp092_slot0 to []
                                        else
                                            set kp092_finished to kp092_slot1
                                            set kp092_slot1 to []
                                        end
                                    else
                                        set kp092_finished to kp092_slot2
                                        set kp092_slot2 to []
                                    end
                                else
                                    if kp092_level <= 3 then
                                        set kp092_finished to kp092_slot3
                                        set kp092_slot3 to []
                                    else
                                        set kp092_finished to kp092_slot4
                                        set kp092_slot4 to []
                                    end
                                end
                            else
                                if kp092_level <= 6 then
                                    if kp092_level <= 5 then
                                        set kp092_finished to kp092_slot5
                                        set kp092_slot5 to []
                                    else
                                        set kp092_finished to kp092_slot6
                                        set kp092_slot6 to []
                                    end
                                else
                                    if kp092_level <= 7 then
                                        set kp092_finished to kp092_slot7
                                        set kp092_slot7 to []
                                    else
                                        set kp092_finished to kp092_slot8
                                        set kp092_slot8 to []
                                    end
                                end
                            end
                        else
                            if kp092_level <= 12 then
                                if kp092_level <= 10 then
                                    if kp092_level <= 9 then
                                        set kp092_finished to kp092_slot9
                                        set kp092_slot9 to []
                                    else
                                        set kp092_finished to kp092_slot10
                                        set kp092_slot10 to []
                                    end
                                else
                                    if kp092_level <= 11 then
                                        set kp092_finished to kp092_slot11
                                        set kp092_slot11 to []
                                    else
                                        set kp092_finished to kp092_slot12
                                        set kp092_slot12 to []
                                    end
                                end
                            else
                                if kp092_level <= 14 then
                                    if kp092_level <= 13 then
                                        set kp092_finished to kp092_slot13
                                        set kp092_slot13 to []
                                    else
                                        set kp092_finished to kp092_slot14
                                        set kp092_slot14 to []
                                    end
                                else
                                    if kp092_level <= 15 then
                                        set kp092_finished to kp092_slot15
                                        set kp092_slot15 to []
                                    else
                                        set kp092_finished to kp092_slot16
                                        set kp092_slot16 to []
                                    end
                                end
                            end
                        end
                    else
                        if kp092_level <= 24 then
                            if kp092_level <= 20 then
                                if kp092_level <= 18 then
                                    if kp092_level <= 17 then
                                        set kp092_finished to kp092_slot17
                                        set kp092_slot17 to []
                                    else
                                        set kp092_finished to kp092_slot18
                                        set kp092_slot18 to []
                                    end
                                else
                                    if kp092_level <= 19 then
                                        set kp092_finished to kp092_slot19
                                        set kp092_slot19 to []
                                    else
                                        set kp092_finished to kp092_slot20
                                        set kp092_slot20 to []
                                    end
                                end
                            else
                                if kp092_level <= 22 then
                                    if kp092_level <= 21 then
                                        set kp092_finished to kp092_slot21
                                        set kp092_slot21 to []
                                    else
                                        set kp092_finished to kp092_slot22
                                        set kp092_slot22 to []
                                    end
                                else
                                    if kp092_level <= 23 then
                                        set kp092_finished to kp092_slot23
                                        set kp092_slot23 to []
                                    else
                                        set kp092_finished to kp092_slot24
                                        set kp092_slot24 to []
                                    end
                                end
                            end
                        else
                            if kp092_level <= 28 then
                                if kp092_level <= 26 then
                                    if kp092_level <= 25 then
                                        set kp092_finished to kp092_slot25
                                        set kp092_slot25 to []
                                    else
                                        set kp092_finished to kp092_slot26
                                        set kp092_slot26 to []
                                    end
                                else
                                    if kp092_level <= 27 then
                                        set kp092_finished to kp092_slot27
                                        set kp092_slot27 to []
                                    else
                                        set kp092_finished to kp092_slot28
                                        set kp092_slot28 to []
                                    end
                                end
                            else
                                if kp092_level <= 30 then
                                    if kp092_level <= 29 then
                                        set kp092_finished to kp092_slot29
                                        set kp092_slot29 to []
                                    else
                                        set kp092_finished to kp092_slot30
                                        set kp092_slot30 to []
                                    end
                                else
                                    if kp092_level <= 31 then
                                        set kp092_finished to kp092_slot31
                                        set kp092_slot31 to []
                                    else
                                        set kp092_finished to kp092_slot32
                                        set kp092_slot32 to []
                                    end
                                end
                            end
                        end
                    end
                else
                    if kp092_level <= 48 then
                        if kp092_level <= 40 then
                            if kp092_level <= 36 then
                                if kp092_level <= 34 then
                                    if kp092_level <= 33 then
                                        set kp092_finished to kp092_slot33
                                        set kp092_slot33 to []
                                    else
                                        set kp092_finished to kp092_slot34
                                        set kp092_slot34 to []
                                    end
                                else
                                    if kp092_level <= 35 then
                                        set kp092_finished to kp092_slot35
                                        set kp092_slot35 to []
                                    else
                                        set kp092_finished to kp092_slot36
                                        set kp092_slot36 to []
                                    end
                                end
                            else
                                if kp092_level <= 38 then
                                    if kp092_level <= 37 then
                                        set kp092_finished to kp092_slot37
                                        set kp092_slot37 to []
                                    else
                                        set kp092_finished to kp092_slot38
                                        set kp092_slot38 to []
                                    end
                                else
                                    if kp092_level <= 39 then
                                        set kp092_finished to kp092_slot39
                                        set kp092_slot39 to []
                                    else
                                        set kp092_finished to kp092_slot40
                                        set kp092_slot40 to []
                                    end
                                end
                            end
                        else
                            if kp092_level <= 44 then
                                if kp092_level <= 42 then
                                    if kp092_level <= 41 then
                                        set kp092_finished to kp092_slot41
                                        set kp092_slot41 to []
                                    else
                                        set kp092_finished to kp092_slot42
                                        set kp092_slot42 to []
                                    end
                                else
                                    if kp092_level <= 43 then
                                        set kp092_finished to kp092_slot43
                                        set kp092_slot43 to []
                                    else
                                        set kp092_finished to kp092_slot44
                                        set kp092_slot44 to []
                                    end
                                end
                            else
                                if kp092_level <= 46 then
                                    if kp092_level <= 45 then
                                        set kp092_finished to kp092_slot45
                                        set kp092_slot45 to []
                                    else
                                        set kp092_finished to kp092_slot46
                                        set kp092_slot46 to []
                                    end
                                else
                                    if kp092_level <= 47 then
                                        set kp092_finished to kp092_slot47
                                        set kp092_slot47 to []
                                    else
                                        set kp092_finished to kp092_slot48
                                        set kp092_slot48 to []
                                    end
                                end
                            end
                        end
                    else
                        if kp092_level <= 56 then
                            if kp092_level <= 52 then
                                if kp092_level <= 50 then
                                    if kp092_level <= 49 then
                                        set kp092_finished to kp092_slot49
                                        set kp092_slot49 to []
                                    else
                                        set kp092_finished to kp092_slot50
                                        set kp092_slot50 to []
                                    end
                                else
                                    if kp092_level <= 51 then
                                        set kp092_finished to kp092_slot51
                                        set kp092_slot51 to []
                                    else
                                        set kp092_finished to kp092_slot52
                                        set kp092_slot52 to []
                                    end
                                end
                            else
                                if kp092_level <= 54 then
                                    if kp092_level <= 53 then
                                        set kp092_finished to kp092_slot53
                                        set kp092_slot53 to []
                                    else
                                        set kp092_finished to kp092_slot54
                                        set kp092_slot54 to []
                                    end
                                else
                                    if kp092_level <= 55 then
                                        set kp092_finished to kp092_slot55
                                        set kp092_slot55 to []
                                    else
                                        set kp092_finished to kp092_slot56
                                        set kp092_slot56 to []
                                    end
                                end
                            end
                        else
                            if kp092_level <= 60 then
                                if kp092_level <= 58 then
                                    if kp092_level <= 57 then
                                        set kp092_finished to kp092_slot57
                                        set kp092_slot57 to []
                                    else
                                        set kp092_finished to kp092_slot58
                                        set kp092_slot58 to []
                                    end
                                else
                                    if kp092_level <= 59 then
                                        set kp092_finished to kp092_slot59
                                        set kp092_slot59 to []
                                    else
                                        set kp092_finished to kp092_slot60
                                        set kp092_slot60 to []
                                    end
                                end
                            else
                                if kp092_level <= 62 then
                                    if kp092_level <= 61 then
                                        set kp092_finished to kp092_slot61
                                        set kp092_slot61 to []
                                    else
                                        set kp092_finished to kp092_slot62
                                        set kp092_slot62 to []
                                    end
                                else
                                    if kp092_level <= 63 then
                                        set kp092_finished to kp092_slot63
                                        set kp092_slot63 to []
                                    else
                                        set kp092_finished to kp092_slot64
                                        set kp092_slot64 to []
                                    end
                                end
                            end
                        end
                    end
                end
                set kp092_stack to kp092_top.prev
                if is_record(kp092_stack) is no then
                    set kp092_state.nodes to kp092_total
                    set kp092_state.truncated to no
                    give back kp092_finished
                else
                    set kp092_parent_level to kp092_stack.level
                    if kp092_parent_level <= 32 then
                        if kp092_parent_level <= 16 then
                            if kp092_parent_level <= 8 then
                                if kp092_parent_level <= 4 then
                                    if kp092_parent_level <= 2 then
                                        if kp092_parent_level <= 1 then
                                            if kp092_parent_level <= 0 then
                                                append("kp092_slot0", kp092_finished)
                                            else
                                                append("kp092_slot1", kp092_finished)
                                            end
                                        else
                                            append("kp092_slot2", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 3 then
                                            append("kp092_slot3", kp092_finished)
                                        else
                                            append("kp092_slot4", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 6 then
                                        if kp092_parent_level <= 5 then
                                            append("kp092_slot5", kp092_finished)
                                        else
                                            append("kp092_slot6", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 7 then
                                            append("kp092_slot7", kp092_finished)
                                        else
                                            append("kp092_slot8", kp092_finished)
                                        end
                                    end
                                end
                            else
                                if kp092_parent_level <= 12 then
                                    if kp092_parent_level <= 10 then
                                        if kp092_parent_level <= 9 then
                                            append("kp092_slot9", kp092_finished)
                                        else
                                            append("kp092_slot10", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 11 then
                                            append("kp092_slot11", kp092_finished)
                                        else
                                            append("kp092_slot12", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 14 then
                                        if kp092_parent_level <= 13 then
                                            append("kp092_slot13", kp092_finished)
                                        else
                                            append("kp092_slot14", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 15 then
                                            append("kp092_slot15", kp092_finished)
                                        else
                                            append("kp092_slot16", kp092_finished)
                                        end
                                    end
                                end
                            end
                        else
                            if kp092_parent_level <= 24 then
                                if kp092_parent_level <= 20 then
                                    if kp092_parent_level <= 18 then
                                        if kp092_parent_level <= 17 then
                                            append("kp092_slot17", kp092_finished)
                                        else
                                            append("kp092_slot18", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 19 then
                                            append("kp092_slot19", kp092_finished)
                                        else
                                            append("kp092_slot20", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 22 then
                                        if kp092_parent_level <= 21 then
                                            append("kp092_slot21", kp092_finished)
                                        else
                                            append("kp092_slot22", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 23 then
                                            append("kp092_slot23", kp092_finished)
                                        else
                                            append("kp092_slot24", kp092_finished)
                                        end
                                    end
                                end
                            else
                                if kp092_parent_level <= 28 then
                                    if kp092_parent_level <= 26 then
                                        if kp092_parent_level <= 25 then
                                            append("kp092_slot25", kp092_finished)
                                        else
                                            append("kp092_slot26", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 27 then
                                            append("kp092_slot27", kp092_finished)
                                        else
                                            append("kp092_slot28", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 30 then
                                        if kp092_parent_level <= 29 then
                                            append("kp092_slot29", kp092_finished)
                                        else
                                            append("kp092_slot30", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 31 then
                                            append("kp092_slot31", kp092_finished)
                                        else
                                            append("kp092_slot32", kp092_finished)
                                        end
                                    end
                                end
                            end
                        end
                    else
                        if kp092_parent_level <= 48 then
                            if kp092_parent_level <= 40 then
                                if kp092_parent_level <= 36 then
                                    if kp092_parent_level <= 34 then
                                        if kp092_parent_level <= 33 then
                                            append("kp092_slot33", kp092_finished)
                                        else
                                            append("kp092_slot34", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 35 then
                                            append("kp092_slot35", kp092_finished)
                                        else
                                            append("kp092_slot36", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 38 then
                                        if kp092_parent_level <= 37 then
                                            append("kp092_slot37", kp092_finished)
                                        else
                                            append("kp092_slot38", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 39 then
                                            append("kp092_slot39", kp092_finished)
                                        else
                                            append("kp092_slot40", kp092_finished)
                                        end
                                    end
                                end
                            else
                                if kp092_parent_level <= 44 then
                                    if kp092_parent_level <= 42 then
                                        if kp092_parent_level <= 41 then
                                            append("kp092_slot41", kp092_finished)
                                        else
                                            append("kp092_slot42", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 43 then
                                            append("kp092_slot43", kp092_finished)
                                        else
                                            append("kp092_slot44", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 46 then
                                        if kp092_parent_level <= 45 then
                                            append("kp092_slot45", kp092_finished)
                                        else
                                            append("kp092_slot46", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 47 then
                                            append("kp092_slot47", kp092_finished)
                                        else
                                            append("kp092_slot48", kp092_finished)
                                        end
                                    end
                                end
                            end
                        else
                            if kp092_parent_level <= 56 then
                                if kp092_parent_level <= 52 then
                                    if kp092_parent_level <= 50 then
                                        if kp092_parent_level <= 49 then
                                            append("kp092_slot49", kp092_finished)
                                        else
                                            append("kp092_slot50", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 51 then
                                            append("kp092_slot51", kp092_finished)
                                        else
                                            append("kp092_slot52", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 54 then
                                        if kp092_parent_level <= 53 then
                                            append("kp092_slot53", kp092_finished)
                                        else
                                            append("kp092_slot54", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 55 then
                                            append("kp092_slot55", kp092_finished)
                                        else
                                            append("kp092_slot56", kp092_finished)
                                        end
                                    end
                                end
                            else
                                if kp092_parent_level <= 60 then
                                    if kp092_parent_level <= 58 then
                                        if kp092_parent_level <= 57 then
                                            append("kp092_slot57", kp092_finished)
                                        else
                                            append("kp092_slot58", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 59 then
                                            append("kp092_slot59", kp092_finished)
                                        else
                                            append("kp092_slot60", kp092_finished)
                                        end
                                    end
                                else
                                    if kp092_parent_level <= 62 then
                                        if kp092_parent_level <= 61 then
                                            append("kp092_slot61", kp092_finished)
                                        else
                                            append("kp092_slot62", kp092_finished)
                                        end
                                    else
                                        if kp092_parent_level <= 63 then
                                            append("kp092_slot63", kp092_finished)
                                        else
                                            append("kp092_slot64", kp092_finished)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        set kp092_state.nodes to kp092_base_nodes
        set kp092_state.truncated to yes
        give back []
    end

    to kp_list_deep_copy(kp092_items)
        give back kp_list_deep_copy_state(kp092_items, 0, {nodes: 0, truncated: no})
    end

    to kp_safe_saturating_add(kp090_base, kp090_delta)
        set kp090_value to kp_safe_nonneg(kp090_base, 0)
        set kp090_inc to 0
        if kp_is_integer(kp090_delta) is yes then
            if kp090_delta > 0 then
                set kp090_inc to kp090_delta
            end
        end
        if kp090_inc > KPIPE_MAX_SAFE_INTEGER - kp090_value then
            give back KPIPE_MAX_SAFE_INTEGER
        end
        give back kp090_value + kp090_inc
    end

    to kp_snapshot_list_copy(kp090_items)
        set kp090_out to []
        if is_list(kp090_items) is no then
            give back kp090_out
        end
        give back take(kp090_items, length(kp090_items))
    end

    to kp_ring_capacity_safe(kp111_ring)
        if is_record(kp111_ring) is no then
            give back KPIPE_DEFAULT_CAPACITY
        end
        give back kp_clamp_capacity(kp111_ring.capacity)
    end

    to kp_ring_count_safe(kp111_ring)
        if is_record(kp111_ring) is no then
            give back 0
        end
        set kp111_cap to kp_ring_capacity_safe(kp111_ring)
        set kp111_count to kp111_ring.count
        if kp_is_integer(kp111_count) is no then
            give back 0
        end
        if kp111_count < 0 then
            give back 0
        end
        if kp111_count > kp111_cap then
            give back kp111_cap
        end
        give back kp111_count
    end

    to kp_ring_chunks_canonical(kp111m_ring, kp111m_cap)
        if is_list(kp111m_ring.chunks) is no then
            give back no
        end
        if is_list(kp111m_ring.buffer) is no then
            give back no
        end
        if length(kp111m_ring.buffer) is not kp111m_cap then
            give back no
        end
        set kp111m_cs to kp111m_ring.chunk_size
        if kp_is_integer(kp111m_cs) is no then
            give back no
        end
        if kp111m_cs < KPIPE_RING_CHUNK or kp111m_cs > kp111m_cap then
            give back no
        end
        set kp111m_count to floor((kp111m_cap + kp111m_cs - 1) / kp111m_cs)
        if length(kp111m_ring.chunks) is not kp111m_count then
            give back no
        end
        set kp111m_ci to 0
        set kp111m_slot to 0
        while kp111m_ci < kp111m_count
            set kp111m_clen to kp111m_cs
            if kp111m_ci is kp111m_count - 1 then
                set kp111m_clen to kp111m_cap - kp111m_ci * kp111m_cs
            end
            set kp111m_chunk to kp111m_ring.chunks[kp111m_ci]
            if is_list(kp111m_chunk) is no then
                give back no
            end
            if length(kp111m_chunk) is not kp111m_clen then
                give back no
            end
            if kp_bytes_valid(kp111m_chunk) is no then
                give back no
            end
            set kp111m_j to 0
            while kp111m_j < kp111m_clen
                if kp111m_chunk[kp111m_j] is not kp111m_ring.buffer[kp111m_slot + kp111m_j] then
                    give back no
                end
                set kp111m_j to kp111m_j + 1
            end
            set kp111m_slot to kp111m_slot + kp111m_clen
            set kp111m_ci to kp111m_ci + 1
        end
        give back yes
    end

    to kp_ring_core_valid(kp111v_ring)
        if is_record(kp111v_ring) is no then
            give back no
        end
        if kp_is_integer(kp111v_ring.capacity) is no then
            give back no
        end
        if kp111v_ring.capacity <= 0 or kp111v_ring.capacity > KPIPE_MAX_CAPACITY then
            give back no
        end
        set kp111v_cap to kp111v_ring.capacity
        set kp111v_chunked to no
        if kp111v_cap > KPIPE_BUF then
            set kp111v_chunked to yes
        end
        if kp111v_ring.chunked is not kp111v_chunked then
            give back no
        end
        if kp_is_integer(kp111v_ring.chunk_size) is no then
            give back no
        end
        if kp111v_ring.chunk_size < KPIPE_RING_CHUNK or kp111v_ring.chunk_size > KPIPE_MAX_CAPACITY then
            give back no
        end
        if kp_is_integer(kp111v_ring.head) is no then
            give back no
        end
        if kp111v_ring.head < 0 or kp111v_ring.head >= kp111v_cap then
            give back no
        end
        if kp_is_integer(kp111v_ring.tail) is no then
            give back no
        end
        if kp111v_ring.tail < 0 or kp111v_ring.tail >= kp111v_cap then
            give back no
        end
        if kp_is_integer(kp111v_ring.count) is no then
            give back no
        end
        if kp111v_ring.count < 0 or kp111v_ring.count > kp111v_cap then
            give back no
        end
        if kp111v_ring.tail is not (kp111v_ring.head + kp111v_ring.count) mod kp111v_cap then
            give back no
        end
        if is_list(kp111v_ring.buffer) is no then
            give back no
        end
        if length(kp111v_ring.buffer) is not kp111v_cap then
            give back no
        end
        if kp_bytes_valid(kp111v_ring.buffer) is no then
            give back no
        end
        if kp111v_chunked is yes then
            if kp111v_ring.chunk_size > kp111v_cap then
                give back no
            end
            if kp_ring_chunks_canonical(kp111v_ring, kp111v_cap) is no then
                give back no
            end
        else
            if is_list(kp111v_ring.chunks) is no then
                give back no
            end
            if length(kp111v_ring.chunks) is not 0 then
                give back no
            end
        end
        give back yes
    end

    to kp_ring_clone_sealed(kp111_ring, kp111_cap, kp111_chunked)
        if kp_ring_core_valid(kp111_ring) is no then
            give back nothing
        end
        if kp111_ring.capacity is not kp111_cap then
            give back nothing
        end
        set kp111_expected_chunked to no
        if kp111_cap > KPIPE_BUF then
            set kp111_expected_chunked to yes
        end
        if kp111_chunked is not kp111_expected_chunked then
            give back nothing
        end
        set kp111_count to kp111_ring.count
        set kp111_head to kp111_ring.head
        set kp111_cs to kp111_ring.chunk_size
        set kp111_buffer to kp_snapshot_list_copy(kp111_ring.buffer)
        set kp111_chunks to []
        if kp111_chunked is yes then
            set kp111_chunks to map(kp111_ring.chunks, to (kp111_chunk)
                give back kp_snapshot_list_copy(kp111_chunk)
            end)
        end
        set kp111_tail to (kp111_head + kp111_count) mod kp111_cap
        set kp111_kind to "kpipe_ring"
        if kp_kind_is_valid(kp111_ring.kind, "kpipe_ring") is yes then
            set kp111_kind to kp111_ring.kind
        end
        set kp111_high to kp_safe_nonneg(kp111_ring.high_water, 0)
        if kp111_high > kp111_cap then
            set kp111_high to kp111_cap
        end
        give back {
            kind: kp111_kind,
            capacity: kp111_cap,
            buffer: kp111_buffer,
            sealed: yes,
            chunked: kp111_chunked,
            chunk_size: kp111_cs,
            chunks: kp111_chunks,
            head: kp111_head,
            tail: kp111_tail,
            count: kp111_count,
            high_water: kp111_high,
            writes: kp_safe_nonneg(kp111_ring.writes, 0),
            reads: kp_safe_nonneg(kp111_ring.reads, 0),
            bytes_written: kp_safe_nonneg(kp111_ring.bytes_written, 0),
            bytes_read: kp_safe_nonneg(kp111_ring.bytes_read, 0),
            full_count: kp_safe_nonneg(kp111_ring.full_count, 0),
            empty_count: kp_safe_nonneg(kp111_ring.empty_count, 0),
            read_wraps: kp_safe_nonneg(kp111_ring.read_wraps, 0),
            write_wraps: kp_safe_nonneg(kp111_ring.write_wraps, 0)
        }
    end

    to kp_ring_normalize_full(kp111_ring)
        if kp_ring_core_valid(kp111_ring) is no then
            give back nothing
        end
        set kp111_cap to kp111_ring.capacity
        set kp111_chunked to no
        if kp111_cap > KPIPE_BUF then
            set kp111_chunked to yes
        end
        set kp111_count to kp111_ring.count
        set kp111_head to kp111_ring.head
        set kp111_cs to kp111_ring.chunk_size
        set kp111_buffer to kp_snapshot_list_copy(kp111_ring.buffer)
        set kp111_chunks to []
        if kp111_chunked is yes then
            set kp111_ci to 0
            while kp111_ci < length(kp111_ring.chunks)
                set kp111_chunks to push(kp111_chunks, kp_snapshot_list_copy(kp111_ring.chunks[kp111_ci]))
                set kp111_ci to kp111_ci + 1
            end
        end
        set kp111_tail to (kp111_head + kp111_count) mod kp111_cap
        set kp111_kind to "kpipe_ring"
        if kp_kind_is_valid(kp111_ring.kind, "kpipe_ring") is yes then
            set kp111_kind to kp111_ring.kind
        end
        set kp111_high to kp_safe_nonneg(kp111_ring.high_water, 0)
        if kp111_high > kp111_cap then
            set kp111_high to kp111_cap
        end
        give back {
            kind: kp111_kind,
            capacity: kp111_cap,
            buffer: kp111_buffer,
            sealed: yes,
            chunked: kp111_chunked,
            chunk_size: kp111_cs,
            chunks: kp111_chunks,
            head: kp111_head,
            tail: kp111_tail,
            count: kp111_count,
            high_water: kp111_high,
            writes: kp_safe_nonneg(kp111_ring.writes, 0),
            reads: kp_safe_nonneg(kp111_ring.reads, 0),
            bytes_written: kp_safe_nonneg(kp111_ring.bytes_written, 0),
            bytes_read: kp_safe_nonneg(kp111_ring.bytes_read, 0),
            full_count: kp_safe_nonneg(kp111_ring.full_count, 0),
            empty_count: kp_safe_nonneg(kp111_ring.empty_count, 0),
            read_wraps: kp_safe_nonneg(kp111_ring.read_wraps, 0),
            write_wraps: kp_safe_nonneg(kp111_ring.write_wraps, 0)
        }
    end

    to kp_ring_normalize(kp111_ring)
        if is_record(kp111_ring) is yes then
            if kp111_ring.sealed is yes then
                set kp111_cap to kp_clamp_capacity(kp111_ring.capacity)
                set kp111_chunked to no
                if kp111_cap > KPIPE_BUF then
                    set kp111_chunked to yes
                end
                set kp111_clone to kp_ring_clone_sealed(kp111_ring, kp111_cap, kp111_chunked)
                if is_record(kp111_clone) is yes then
                    give back kp111_clone
                end
            end
        end
        give back kp_ring_normalize_full(kp111_ring)
    end

    to kp_ring_copy(kp092_ring)
        give back kp_ring_normalize_full(kp092_ring)
    end

    to kp_records_valid_have_duplicate_tids(kp094_items)
        if is_list(kp094_items) is no then
            give back no
        end
        set kp094_len to length(kp094_items)
        if kp094_len <= 1 then
            give back no
        end
        set kp094_tids to []
        for each kp094_vrec in kp094_items
            set kp094_tids to push(kp094_tids, kp094_vrec.tid)
        end
        set kp094_sorted to sort(kp094_tids)
        set kp094_i to 1
        while kp094_i < length(kp094_sorted)
            if kp094_sorted[kp094_i] is kp094_sorted[kp094_i - 1] then
                give back yes
            end
            set kp094_i to kp094_i + 1
        end
        give back no
    end

    to kp_records_have_duplicate_tids(kp094_items)
        if is_list(kp094_items) is no then
            give back no
        end
        set kp094_len to length(kp094_items)
        if kp094_len <= 0 then
            give back no
        end
        set kp094_i to 0
        while kp094_i < kp094_len
            set kp094_item to kp094_items[kp094_i]
            if is_record(kp094_item) is no then
                give back yes
            end
            if kp_is_valid_tid(kp094_item.tid) is no then
                give back yes
            end
            set kp094_i to kp094_i + 1
        end
        if kp094_len <= 1 then
            give back no
        end
        set kp094_tids to []
        for each kp094_hrec in kp094_items
            set kp094_tids to push(kp094_tids, kp094_hrec.tid)
        end
        set kp094_sorted to sort(kp094_tids)
        set kp094_i to 1
        while kp094_i < length(kp094_sorted)
            if kp094_sorted[kp094_i] is kp094_sorted[kp094_i - 1] then
                give back yes
            end
            set kp094_i to kp094_i + 1
        end
        give back no
    end

    to kp_records_dedupe_tids(kp094_items)
        if is_list(kp094_items) is no then
            give back nothing
        end
        set kp094_len to length(kp094_items)
        if kp094_len <= 0 then
            give back []
        end
        if kp094_len > KPIPE_MAX_WAITERS + KPIPE_MAX_COMPLETIONS then
            give back nothing
        end
        set kp094_used to []
        set kp094_out to []
        for each kp094_item in kp094_items
            if is_record(kp094_item) is no then
                give back nothing
            end
            if kp_is_valid_tid(kp094_item.tid) is no then
                give back nothing
            end
            if kp_list_contains(kp094_used, kp094_item.tid) is yes then
                give back nothing
            end
            set kp094_used to push(kp094_used, kp094_item.tid)
            set kp094_out to push(kp094_out, kp094_item)
        end
        give back kp094_out
    end

    to kp_waiter_is_canonical(kp094_waiter)
        if is_record(kp094_waiter) is no then
            give back no
        end
        if kp_is_valid_tid(kp094_waiter.tid) is no then
            give back no
        end
        if is_list(kp094_waiter.data) is no then
            give back no
        end
        set kp094_dlen to length(kp094_waiter.data)
        if kp094_dlen > KPIPE_MAX_WAITER_BYTES then
            give back no
        end
        if kp_bytes_valid(kp094_waiter.data) is no then
            give back no
        end
        set kp094_offset to kp094_waiter.offset
        if kp_is_integer(kp094_offset) is no then
            give back no
        end
        if kp094_offset < 0 or kp094_offset > kp094_dlen then
            give back no
        end
        set kp094_written to kp094_waiter.written
        if kp_is_integer(kp094_written) is no then
            give back no
        end
        if kp094_written is not kp094_offset then
            give back no
        end
        set kp094_count to kp094_waiter.count
        if kp_is_integer(kp094_count) is no then
            give back no
        end
        if kp094_count < 0 or kp094_count > KPIPE_MAX_COUNT then
            give back no
        end
        set kp094_seq to kp094_waiter.seq
        if kp_is_integer(kp094_seq) is no then
            give back no
        end
        if kp094_seq < 0 or kp094_seq > KPIPE_MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end

    to kp_waiter_copy_structure(kp093_waiter)
        if is_record(kp093_waiter) is no then
            give back nothing
        end
        if kp_is_valid_tid(kp093_waiter.tid) is no then
            give back nothing
        end
        set kp093_data to kp093_waiter.data
        if kp093_data is nothing then
            set kp093_data to []
        end
        if is_list(kp093_data) is no then
            give back nothing
        end
        if length(kp093_data) > KPIPE_MAX_WAITER_BYTES then
            give back nothing
        end
        set kp093_offset to kp093_waiter.offset
        if kp093_offset is nothing then
            set kp093_offset to 0
        end
        if kp_is_integer(kp093_offset) is no then
            give back nothing
        end
        if kp093_offset < 0 or kp093_offset > length(kp093_data) then
            give back nothing
        end
        set kp093_written to kp093_waiter.written
        if kp093_written is nothing then
            set kp093_written to kp093_offset
        end
        if kp_is_integer(kp093_written) is no then
            give back nothing
        end
        if kp093_written is not kp093_offset then
            give back nothing
        end
        set kp093_count to kp093_waiter.count
        if kp093_count is nothing then
            set kp093_count to 0
        end
        if kp_is_integer(kp093_count) is no then
            give back nothing
        end
        if kp093_count < 0 or kp093_count > KPIPE_MAX_COUNT then
            give back nothing
        end
        set kp093_seq to kp093_waiter.seq
        if kp093_seq is nothing then
            set kp093_seq to 0
        end
        if kp_is_integer(kp093_seq) is no then
            give back nothing
        end
        if kp093_seq < 0 or kp093_seq > KPIPE_MAX_SAFE_INTEGER then
            give back nothing
        end
        give back {
            tid: kp093_waiter.tid,
            count: kp093_count,
            data: kp_snapshot_list_copy(kp093_data),
            written: kp093_written,
            offset: kp093_offset,
            seq: kp093_seq
        }
    end

    to kp_waiter_copy(kp093_waiter)
        set kp093_copied to kp_waiter_copy_structure(kp093_waiter)
        if is_record(kp093_copied) is no then
            give back nothing
        end
        if kp_bytes_valid(kp093_copied.data) is no then
            give back nothing
        end
        give back kp093_copied
    end

    to kp_waiter_list_normalize(kp094_items)
        set kp094_out to []
        set kp094_rejected to []
        if is_list(kp094_items) is no then
            give back {ok: yes, waiters: [], rejected: []}
        end
        set kp094_limit to length(kp094_items)
        if kp094_limit > KPIPE_MAX_WAITERS then
            give back {ok: no, waiters: [], rejected: []}
        end
        set kp094_bytes to 0
        set kp094_i to 0
        while kp094_i < kp094_limit
            set kp094_item to kp094_items[kp094_i]
            set kp094_i to kp094_i + 1
            set kp094_valid_record to yes
            if is_record(kp094_item) is no then
                set kp094_valid_record to no
            end
            set kp094_tid to 0
            set kp094_data to []
            set kp094_dlen to 0
            set kp094_offset to 0
            set kp094_written to 0
            set kp094_count to 0
            set kp094_seq to 0
            if kp094_valid_record is yes then
                set kp094_tid to kp094_item.tid
                if is_number(kp094_tid) is no then
                    set kp094_valid_record to no
                else if kp094_tid is not kp094_tid then
                    set kp094_valid_record to no
                else if kp094_tid < 0 or kp094_tid > KPIPE_MAX_SAFE_INTEGER then
                    set kp094_valid_record to no
                else if floor(kp094_tid) is not kp094_tid then
                    set kp094_valid_record to no
                end
            end
            if kp094_valid_record is yes then
                set kp094_data to kp094_item.data
                if kp094_data is nothing then
                    set kp094_data to []
                end
                if is_list(kp094_data) is no then
                    set kp094_valid_record to no
                else
                    set kp094_dlen to length(kp094_data)
                    if kp094_dlen > KPIPE_MAX_WAITER_BYTES then
                        set kp094_valid_record to no
                    end
                end
            end
            if kp094_valid_record is yes then
                set kp094_offset to kp094_item.offset
                if kp094_offset is nothing then
                    set kp094_offset to 0
                end
                if is_number(kp094_offset) is no then
                    set kp094_valid_record to no
                else if kp094_offset is not kp094_offset then
                    set kp094_valid_record to no
                else if floor(kp094_offset) is not kp094_offset then
                    set kp094_valid_record to no
                else if kp094_offset < 0 or kp094_offset > kp094_dlen then
                    set kp094_valid_record to no
                end
            end
            if kp094_valid_record is yes then
                set kp094_written to kp094_item.written
                if kp094_written is nothing then
                    set kp094_written to kp094_offset
                end
                if is_number(kp094_written) is no then
                    set kp094_valid_record to no
                else if kp094_written is not kp094_written then
                    set kp094_valid_record to no
                else if floor(kp094_written) is not kp094_written then
                    set kp094_valid_record to no
                else if kp094_written is not kp094_offset then
                    set kp094_valid_record to no
                end
            end
            if kp094_valid_record is yes then
                set kp094_count to kp094_item.count
                if kp094_count is nothing then
                    set kp094_count to 0
                end
                if is_number(kp094_count) is no then
                    set kp094_valid_record to no
                else if kp094_count is not kp094_count then
                    set kp094_valid_record to no
                else if floor(kp094_count) is not kp094_count then
                    set kp094_valid_record to no
                else if kp094_count < 0 or kp094_count > KPIPE_MAX_COUNT then
                    set kp094_valid_record to no
                end
            end
            if kp094_valid_record is yes then
                set kp094_seq to kp094_item.seq
                if kp094_seq is nothing then
                    set kp094_seq to 0
                end
                if is_number(kp094_seq) is no then
                    set kp094_valid_record to no
                else if kp094_seq is not kp094_seq then
                    set kp094_valid_record to no
                else if floor(kp094_seq) is not kp094_seq then
                    set kp094_valid_record to no
                else if kp094_seq < 0 or kp094_seq > KPIPE_MAX_SAFE_INTEGER then
                    set kp094_valid_record to no
                end
            end
            if kp094_valid_record is yes then
                set kp094_bytes to kp094_bytes + kp094_dlen
                if kp094_bytes > KPIPE_MAX_PIPE_QUEUED_BYTES then
                    give back {ok: no, waiters: [], rejected: []}
                end
                set kp094_bytes_ok to yes
                if kp094_dlen > 64 then
                    set kp094_bytes_ok to kp_bytes_valid(kp094_data)
                else
                    set kp094_bi to 0
                    while kp094_bi < kp094_dlen and kp094_bytes_ok is yes
                        set kp094_byte to kp094_data[kp094_bi]
                        if is_number(kp094_byte) is no then
                            set kp094_bytes_ok to no
                        else if kp094_byte is not kp094_byte then
                            set kp094_bytes_ok to no
                        else if kp094_byte < 0 or kp094_byte > 255 then
                            set kp094_bytes_ok to no
                        else if floor(kp094_byte) is not kp094_byte then
                            set kp094_bytes_ok to no
                        end
                        set kp094_bi to kp094_bi + 1
                    end
                end
                set kp094_waiter to {
                    tid: kp094_tid,
                    count: kp094_count,
                    data: take(kp094_data, kp094_dlen),
                    written: kp094_written,
                    offset: kp094_offset,
                    seq: kp094_seq
                }
                if kp094_bytes_ok is yes then
                    set kp094_out to push(kp094_out, kp094_waiter)
                else
                    set kp094_rejected to push(kp094_rejected, kp094_waiter)
                end
            end
        end
        if kp_records_valid_have_duplicate_tids(kp094_out) is yes then
            give back {ok: no, waiters: [], rejected: []}
        end
        give back {ok: yes, waiters: kp094_out, rejected: kp094_rejected}
    end

    to kp_waiter_list_for_service(kp094_items)
        if is_list(kp094_items) is no then
            give back []
        end
        if length(kp094_items) > KPIPE_MAX_WAITERS then
            give back nothing
        end
        set kp094_raws to map(kp094_items, to (kp094_item)
            give back kp_waiter_copy_structure(kp094_item)
        end)
        set kp094_out to filter(kp094_raws, to (kp094_raw)
            give back is_record(kp094_raw)
        end)
        set kp094_bytes to 0
        for each kp094_raw in kp094_out
            set kp094_bytes to kp094_bytes + length(kp094_raw.data)
            if kp094_bytes > KPIPE_MAX_PIPE_QUEUED_BYTES then
                give back nothing
            end
        end
        if kp_records_valid_have_duplicate_tids(kp094_out) is yes then
            give back nothing
        end
        give back kp094_out
    end

    to kp_waiter_list_copy(kp094_items)
        if is_list(kp094_items) is no then
            give back []
        end
        set kp094_limit to length(kp094_items)
        if kp094_limit > KPIPE_MAX_WAITERS then
            give back nothing
        end
        set kp094_bounded to take(kp094_items, kp094_limit)
        set kp094_raws to map(kp094_bounded, to (kp094_item)
            give back kp_waiter_copy(kp094_item)
        end)
        set kp094_out to filter(kp094_raws, to (kp094_copied)
            give back is_record(kp094_copied)
        end)
        set kp094_bytes to 0
        for each kp094_copied in kp094_out
            set kp094_bytes to kp094_bytes + length(kp094_copied.data)
            if kp094_bytes > KPIPE_MAX_PIPE_QUEUED_BYTES then
                give back nothing
            end
        end
        if kp_records_have_duplicate_tids(kp094_out) is yes then
            give back nothing
        end
        give back kp094_out
    end

    to kp_completion_fields_valid(kp095f_kind, kp095f_ok, kp095f_eof, kp095f_reason, kp095f_signal, kp095f_dlen, kp095f_count, kp095f_written, kp095f_remaining)
        if kp095f_kind is not READ_END and kp095f_kind is not WRITE_END then
            give back no
        end
        if kp095f_ok is not yes and kp095f_ok is not no then
            give back no
        end
        if kp095f_eof is not yes and kp095f_eof is not no then
            give back no
        end
        if kp_completion_reason_is_valid(kp095f_reason) is no then
            give back no
        end
        if kp095f_count is not kp095f_dlen then
            give back no
        end
        set kp095f_failure to kp_completion_reason_is_failure(kp095f_reason)
        if kp095f_ok is yes then
            if kp095f_failure is yes then
                give back no
            end
        else
            if kp095f_failure is no then
                give back no
            end
        end
        if kp095f_kind is READ_END then
            if kp095f_signal is not 0 then
                give back no
            end
            if kp095f_written is not 0 then
                give back no
            end
            if kp095f_reason is "broken_pipe" then
                give back no
            end
            if kp095f_ok is no then
                if kp095f_dlen is not 0 or kp095f_count is not 0 or kp095f_remaining is not 0 then
                    give back no
                end
            end
            if kp095f_eof is yes then
                if kp095f_ok is not yes or kp095f_reason is not "eof" then
                    give back no
                end
                if kp095f_dlen is not 0 or kp095f_count is not 0 or kp095f_remaining is not 0 then
                    give back no
                end
            else
                if kp095f_reason is "eof" then
                    give back no
                end
            end
        else
            if kp095f_eof is not no then
                give back no
            end
            if kp095f_reason is "eof" then
                give back no
            end
            if kp095f_dlen > 0 then
                if kp095f_written < 0 or kp095f_remaining < 0 then
                    give back no
                end
                if kp095f_written > kp095f_count then
                    give back no
                end
                if kp095f_ok is yes then
                    if kp095f_remaining is not 0 then
                        give back no
                    end
                    if kp095f_written > kp095f_count then
                        give back no
                    end
                else if kp095f_written + kp095f_remaining is not kp095f_count then
                    give back no
                end
            else
                if kp095f_written is not 0 then
                    give back no
                end
                if kp095f_remaining is not 0 then
                    give back no
                end
                if kp095f_written + kp095f_remaining is not kp095f_count then
                    give back no
                end
            end
            if kp095f_signal is SIGPIPE then
                if kp095f_ok is not no or kp095f_reason is not "broken_pipe" then
                    give back no
                end
            else if kp095f_signal is 0 then
                if kp095f_reason is "broken_pipe" then
                    give back no
                end
            else
                give back no
            end
            if kp095f_ok is yes then
                if kp095f_remaining is not 0 then
                    give back no
                end
                if kp095f_written > kp095f_count then
                    give back no
                end
            end
        end
        give back yes
    end

    to kp_completion_fast_ok(kp095c_completion, kp095c_check_bytes, kp095c_copy_data)
        if is_record(kp095c_completion) is no then
            give back nothing
        end
        set kp095c_kind to kp095c_completion.kind
        if kp095c_kind is not READ_END and kp095c_kind is not WRITE_END then
            give back nothing
        end
        if kp095c_completion.endpoint is not kp095c_kind then
            give back nothing
        end
        if kp095c_completion.ok is not yes then
            give back nothing
        end
        if kp095c_completion.eof is not no then
            give back nothing
        end
        if kp095c_completion.reason is not "ok" then
            give back nothing
        end
        if kp095c_completion.signal is not 0 then
            give back nothing
        end
        if kp_is_valid_tid(kp095c_completion.tid) is no then
            give back nothing
        end
        set kp095c_data to kp095c_completion.data
        if is_list(kp095c_data) is no then
            give back nothing
        end
        set kp095c_dlen to length(kp095c_data)
        if kp095c_dlen > KPIPE_MAX_WAITER_BYTES then
            give back nothing
        end
        set kp095c_count to kp095c_completion.count
        if kp_is_integer(kp095c_count) is no then
            give back nothing
        end
        if kp095c_count is not kp095c_dlen then
            give back nothing
        end
        set kp095c_seq to kp095c_completion.seq
        if kp_is_integer(kp095c_seq) is no then
            give back nothing
        end
        if kp095c_seq < 0 or kp095c_seq > KPIPE_MAX_SAFE_INTEGER then
            give back nothing
        end
        set kp095c_remaining to kp095c_completion.remaining
        if kp_is_integer(kp095c_remaining) is no then
            give back nothing
        end
        set kp095c_written to kp095c_completion.written
        if kp_is_integer(kp095c_written) is no then
            give back nothing
        end
        if kp095c_remaining < 0 then
            give back nothing
        end
        if kp095c_kind is READ_END then
            if kp095c_written is not 0 then
                give back nothing
            end
            if kp095c_remaining > KPIPE_MAX_CAPACITY then
                give back nothing
            end
        else
            if kp095c_remaining is not 0 then
                give back nothing
            end
            if kp095c_written is not kp095c_count then
                give back nothing
            end
        end
        if kp095c_check_bytes is yes then
            if kp095c_dlen > 0 then
                if kp_bytes_valid(kp095c_data) is no then
                    give back nothing
                end
            end
        end
        set kp095c_result_data to kp095c_data
        if kp095c_copy_data is yes then
            set kp095c_result_data to kp_snapshot_list_copy(kp095c_data)
        end
        set kp095c_bytes_ok to no
        set kp095c_valid_ok to no
        if kp095c_check_bytes is yes then
            set kp095c_bytes_ok to yes
            set kp095c_valid_ok to yes
        end
        give back {
            tid: kp095c_completion.tid,
            kind: kp095c_kind,
            endpoint: kp095c_kind,
            seq: kp095c_seq,
            ok: yes,
            data: kp095c_result_data,
            count: kp095c_count,
            written: kp095c_written,
            remaining: kp095c_remaining,
            eof: no,
            reason: "ok",
            signal: 0,
            bytes_ok: kp095c_bytes_ok,
            kp_valid: kp095c_valid_ok,
            sealed: kp095c_check_bytes
        }
    end

    to kp_completion_normalize_core(kp095_completion, kp095_check_bytes, kp095_copy_data)
        if is_record(kp095_completion) is no then
            give back nothing
        end
        set kp095_fast to kp_completion_fast_ok(kp095_completion, kp095_check_bytes, kp095_copy_data)
        if is_record(kp095_fast) is yes then
            give back kp095_fast
        end
        if kp_is_valid_tid(kp095_completion.tid) is no then
            give back nothing
        end
        set kp095_kind to kp095_completion.kind
        if kp095_kind is not READ_END and kp095_kind is not WRITE_END then
            give back nothing
        end
        set kp095_endpoint to kp095_completion.endpoint
        if kp095_endpoint is nothing then
            give back nothing
        end
        if kp095_endpoint is not READ_END and kp095_endpoint is not WRITE_END then
            give back nothing
        end
        if kp095_endpoint is not kp095_kind then
            give back nothing
        end
        set kp095_data to kp095_completion.data
        if is_list(kp095_data) is no then
            give back nothing
        end
        if length(kp095_data) > KPIPE_MAX_WAITER_BYTES then
            give back nothing
        end
        if kp095_check_bytes is yes then
            if kp_bytes_valid(kp095_data) is no then
                give back nothing
            end
        end
        set kp095_count to kp095_completion.count
        if kp_is_integer(kp095_count) is no then
            give back nothing
        end
        if kp095_count < 0 or kp095_count is not length(kp095_data) then
            give back nothing
        end
        set kp095_seq to kp095_completion.seq
        if kp_is_integer(kp095_seq) is no then
            give back nothing
        end
        if kp095_seq < 0 or kp095_seq > KPIPE_MAX_SAFE_INTEGER then
            give back nothing
        end
        set kp095_ok to kp095_completion.ok
        if kp095_ok is not yes and kp095_ok is not no then
            give back nothing
        end
        set kp095_remaining to kp095_completion.remaining
        if kp_is_integer(kp095_remaining) is no then
            give back nothing
        end
        if kp095_remaining < 0 then
            give back nothing
        end
        if kp095_kind is READ_END then
            if kp095_remaining > KPIPE_MAX_CAPACITY then
                give back nothing
            end
        else if kp095_remaining > KPIPE_MAX_WAITER_BYTES then
            give back nothing
        end
        set kp095_eof to kp095_completion.eof
        if kp095_eof is not yes and kp095_eof is not no then
            give back nothing
        end
        set kp095_written to kp095_completion.written
        if kp_is_integer(kp095_written) is no then
            give back nothing
        end
        if kp095_written < 0 then
            give back nothing
        end
        if kp095_kind is READ_END then
            if kp095_written is not 0 then
                give back nothing
            end
        else if length(kp095_data) > 0 then
            if kp095_written > kp095_count then
                give back nothing
            end
            if kp095_ok is yes then
                if kp095_remaining is not 0 then
                    give back nothing
                end
                if kp095_written is not kp095_count then
                    give back nothing
                end
            else if kp095_written + kp095_remaining is not kp095_count then
                give back nothing
            end
        else
            if kp095_written is not 0 then
                give back nothing
            end
            if kp095_remaining is not 0 then
                give back nothing
            end
            if kp095_written + kp095_remaining is not kp095_count then
                give back nothing
            end
        end
        if kp095_kind is WRITE_END and kp095_ok is yes then
            if kp095_written is not kp095_count or kp095_remaining is not 0 then
                give back nothing
            end
        end
        set kp095_signal to kp095_completion.signal
        if kp_is_integer(kp095_signal) is no then
            give back nothing
        end
        if kp095_signal < 0 then
            give back nothing
        end
        if kp095_signal is not 0 then
            if kp095_kind is not WRITE_END or kp095_signal is not SIGPIPE then
                give back nothing
            end
        end
        set kp095_reason to kp095_completion.reason
        if is_text(kp095_reason) is no then
            give back nothing
        end
        if kp_completion_fields_valid(kp095_kind, kp095_ok, kp095_eof, kp095_reason, kp095_signal, length(kp095_data), kp095_count, kp095_written, kp095_remaining) is no then
            give back nothing
        end
        set kp095_result_data to kp095_data
        if kp095_copy_data is yes then
            set kp095_result_data to kp_snapshot_list_copy(kp095_data)
        end
        set kp095_bytes_ok to no
        set kp095_valid_ok to no
        if kp095_check_bytes is yes then
            set kp095_bytes_ok to yes
            set kp095_valid_ok to yes
        end
        give back {
            tid: kp095_completion.tid,
            kind: kp095_kind,
            endpoint: kp095_endpoint,
            seq: kp095_seq,
            ok: kp095_ok,
            data: kp095_result_data,
            count: kp095_count,
            written: kp095_written,
            remaining: kp095_remaining,
            eof: kp095_eof,
            reason: kp095_reason,
            signal: kp095_signal,
            bytes_ok: kp095_bytes_ok,
            kp_valid: kp095_valid_ok,
            sealed: kp095_check_bytes
        }
    end

    to kp_completion_normalize(kp095_completion)
        give back kp_completion_normalize_core(kp095_completion, yes, yes)
    end

    to kp_completion_copy(kp095_completion)
        give back kp_completion_normalize_core(kp095_completion, yes, yes)
    end

    to kp_completion_is_canonical(kp096_completion)
        if is_record(kp096_completion) is no then
            give back no
        end
        set kp096_tid to kp096_completion.tid
        set kp096_tid_f to might fail floor(kp096_tid)
        if kp096_tid_f is nothing or kp096_tid_f is not kp096_tid then
            give back no
        end
        if kp096_tid < 0 or kp096_tid > KPIPE_MAX_SAFE_INTEGER then
            give back no
        end
        set kp096_kind to kp096_completion.kind
        if kp096_kind is not READ_END and kp096_kind is not WRITE_END then
            give back no
        end
        if kp096_completion.endpoint is not kp096_kind then
            give back no
        end
        if is_list(kp096_completion.data) is no then
            give back no
        end
        set kp096_dlen to length(kp096_completion.data)
        if kp096_dlen > KPIPE_MAX_WAITER_BYTES then
            give back no
        end
        if kp_bytes_valid(kp096_completion.data) is no then
            give back no
        end
        set kp096_count to kp096_completion.count
        set kp096_count_f to might fail floor(kp096_count)
        if kp096_count_f is nothing or kp096_count_f is not kp096_count then
            give back no
        end
        if kp096_count is not kp096_dlen then
            give back no
        end
        set kp096_seq to kp096_completion.seq
        set kp096_seq_f to might fail floor(kp096_seq)
        if kp096_seq_f is nothing or kp096_seq_f is not kp096_seq then
            give back no
        end
        if kp096_seq < 0 or kp096_seq > KPIPE_MAX_SAFE_INTEGER then
            give back no
        end
        set kp096_ok to kp096_completion.ok
        if kp096_ok is not yes and kp096_ok is not no then
            give back no
        end
        set kp096_remaining to kp096_completion.remaining
        set kp096_remaining_f to might fail floor(kp096_remaining)
        if kp096_remaining_f is nothing or kp096_remaining_f is not kp096_remaining then
            give back no
        end
        if kp096_remaining < 0 then
            give back no
        end
        if kp096_kind is READ_END then
            if kp096_remaining > KPIPE_MAX_CAPACITY then
                give back no
            end
        else if kp096_remaining > KPIPE_MAX_WAITER_BYTES then
            give back no
        end
        set kp096_eof to kp096_completion.eof
        if kp096_eof is not yes and kp096_eof is not no then
            give back no
        end
        set kp096_written to kp096_completion.written
        set kp096_written_f to might fail floor(kp096_written)
        if kp096_written_f is nothing or kp096_written_f is not kp096_written then
            give back no
        end
        if kp096_written < 0 then
            give back no
        end
        if kp096_kind is READ_END then
            if kp096_written is not 0 then
                give back no
            end
        else if kp096_dlen > 0 then
            if kp096_written > kp096_count then
                give back no
            end
            if kp096_ok is yes then
                if kp096_remaining is not 0 then
                    give back no
                end
                if kp096_written is not kp096_count then
                    give back no
                end
            else if kp096_written + kp096_remaining is not kp096_count then
                give back no
            end
        else
            if kp096_written is not 0 then
                give back no
            end
            if kp096_remaining is not 0 then
                give back no
            end
            if kp096_written + kp096_remaining is not kp096_count then
                give back no
            end
        end
        if kp096_kind is WRITE_END and kp096_ok is yes then
            if kp096_written is not kp096_count or kp096_remaining is not 0 then
                give back no
            end
        end
        set kp096_signal to kp096_completion.signal
        set kp096_signal_f to might fail floor(kp096_signal)
        if kp096_signal_f is nothing or kp096_signal_f is not kp096_signal then
            give back no
        end
        if kp096_signal < 0 then
            give back no
        end
        if kp096_signal is not 0 then
            if kp096_kind is not WRITE_END or kp096_signal is not SIGPIPE then
                give back no
            end
        end
        if kp_completion_fields_valid(kp096_kind, kp096_ok, kp096_eof, kp096_completion.reason, kp096_signal, kp096_dlen, kp096_count, kp096_written, kp096_remaining) is no then
            give back no
        end
        give back yes
    end

    to kp_completion_list_copy(kp096_items)
        if is_list(kp096_items) is no then
            give back []
        end
        set kp096_limit to length(kp096_items)
        if kp096_limit > KPIPE_MAX_COMPLETIONS then
            give back nothing
        end
        set kp096_out to []
        set kp096_tids to []
        set kp096_bytes to 0
        set kp096_i to 0
        while kp096_i < kp096_limit
            set kp096_item to kp096_items[kp096_i]
            set kp096_i to kp096_i + 1
            set kp096_done to no
            if is_record(kp096_item) is yes then
                set kp096_kind to kp096_item.kind
                set kp096_endpoint to kp096_item.endpoint
                if kp096_kind is READ_END or kp096_kind is WRITE_END then
                    if kp096_endpoint is kp096_kind then
                        if kp096_item.ok is yes and kp096_item.eof is no then
                            if kp096_item.reason is "ok" and kp096_item.signal is 0 then
                                set kp096_tid to kp096_item.tid
                                if is_number(kp096_tid) is yes and kp096_tid is kp096_tid then
                                    if kp096_tid >= 0 and kp096_tid <= KPIPE_MAX_SAFE_INTEGER and floor(kp096_tid) is kp096_tid then
                                        set kp096_data to kp096_item.data
                                        if is_list(kp096_data) is yes then
                                            set kp096_dlen to length(kp096_data)
                                            if kp096_dlen <= KPIPE_MAX_WAITER_BYTES then
                                                set kp096_count to kp096_item.count
                                                if is_number(kp096_count) is yes and kp096_count is kp096_count then
                                                    if kp096_count is kp096_dlen and floor(kp096_count) is kp096_count then
                                                        set kp096_seq to kp096_item.seq
                                                        if is_number(kp096_seq) is yes and kp096_seq is kp096_seq then
                                                            if kp096_seq >= 0 and kp096_seq <= KPIPE_MAX_SAFE_INTEGER and floor(kp096_seq) is kp096_seq then
                                                                set kp096_remaining to kp096_item.remaining
                                                                if is_number(kp096_remaining) is yes and kp096_remaining is kp096_remaining then
                                                                    if kp096_remaining >= 0 and floor(kp096_remaining) is kp096_remaining then
                                                                        set kp096_written to kp096_item.written
                                                                        if is_number(kp096_written) is yes and kp096_written is kp096_written then
                                                                            if floor(kp096_written) is kp096_written then
                                                                                set kp096_geom_ok to no
                                                                                if kp096_kind is READ_END then
                                                                                    if kp096_written is 0 and kp096_remaining <= KPIPE_MAX_CAPACITY then
                                                                                        set kp096_geom_ok to yes
                                                                                    end
                                                                                else
                                                                                    if kp096_written >= 0 and kp096_written is kp096_count and kp096_remaining is 0 then
                                                                                        set kp096_geom_ok to yes
                                                                                    end
                                                                                end
                                                                                if kp096_geom_ok is yes then
                                                                                    if kp096_dlen is 0 or kp_bytes_valid(kp096_data) is yes then
                                                                                        set kp096_bytes to kp096_bytes + kp096_dlen
                                                                                        if kp096_bytes <= KPIPE_MAX_PIPE_COMPLETION_BYTES then
                                                                                            set kp096_out to push(kp096_out, {
                                                                                                tid: kp096_tid,
                                                                                                kind: kp096_kind,
                                                                                                endpoint: kp096_endpoint,
                                                                                                seq: kp096_seq,
                                                                                                ok: yes,
                                                                                                data: kp096_data,
                                                                                                count: kp096_count,
                                                                                                written: kp096_written,
                                                                                                remaining: kp096_remaining,
                                                                                                eof: no,
                                                                                                reason: "ok",
                                                                                                signal: 0,
                                                                                                bytes_ok: yes,
                                                                                                kp_valid: yes,
                                                                                                sealed: yes
                                                                                            })
                                                                                            set kp096_tids to push(kp096_tids, kp096_tid)
                                                                                            set kp096_done to yes
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if kp096_done is no then
                set kp096_norm to kp_completion_normalize_core(kp096_item, yes, yes)
                if is_record(kp096_norm) is no then
                    give back nothing
                end
                set kp096_bytes to kp096_bytes + length(kp096_norm.data)
                if kp096_bytes > KPIPE_MAX_PIPE_COMPLETION_BYTES then
                    give back nothing
                end
                set kp096_out to push(kp096_out, kp096_norm)
                set kp096_tids to push(kp096_tids, kp096_norm.tid)
            end
        end
        if kp096_limit > 1 then
            set kp096_sorted to sort(kp096_tids)
            set kp096_j to 1
            while kp096_j < kp096_limit
                if kp096_sorted[kp096_j] is kp096_sorted[kp096_j - 1] then
                    give back nothing
                end
                set kp096_j to kp096_j + 1
            end
        end
        give back kp096_out
    end

    to kp_tid_in_use(kp097_pipe, kp097_tid)
        if is_record(kp097_pipe) is no then
            give back no
        end
        if kp_is_valid_tid(kp097_tid) is no then
            give back no
        end
        if is_list(kp097_pipe.read_waiters) then
            for each kp097_waiter in kp097_pipe.read_waiters
                if is_record(kp097_waiter) is yes then
                    if kp097_waiter.tid is kp097_tid then
                        give back yes
                    end
                end
            end
        end
        if is_list(kp097_pipe.write_waiters) then
            for each kp097_waiter in kp097_pipe.write_waiters
                if is_record(kp097_waiter) is yes then
                    if kp097_waiter.tid is kp097_tid then
                        give back yes
                    end
                end
            end
        end
        if is_list(kp097_pipe.completions) then
            for each kp097_completion in kp097_pipe.completions
                if is_record(kp097_completion) is yes then
                    if kp097_completion.tid is kp097_tid then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to kp_tid_conflicts_waiter(kp097_pipe, kp097_tid, kp097_kind, kp097_index)
        if is_record(kp097_pipe) is no then
            give back no
        end
        if kp_is_valid_tid(kp097_tid) is no then
            give back no
        end
        if is_list(kp097_pipe.read_waiters) then
            set kp097_i to 0
            for each kp097_waiter in kp097_pipe.read_waiters
                set kp097_skip to no
                if kp097_kind is READ_END and kp097_i is kp097_index then
                    set kp097_skip to yes
                end
                if kp097_skip is no then
                    if is_record(kp097_waiter) is yes then
                        if kp097_waiter.tid is kp097_tid then
                            give back yes
                        end
                    end
                end
                set kp097_i to kp097_i + 1
            end
        end
        if is_list(kp097_pipe.write_waiters) then
            set kp097_i to 0
            for each kp097_waiter in kp097_pipe.write_waiters
                set kp097_skip to no
                if kp097_kind is WRITE_END and kp097_i is kp097_index then
                    set kp097_skip to yes
                end
                if kp097_skip is no then
                    if is_record(kp097_waiter) is yes then
                        if kp097_waiter.tid is kp097_tid then
                            give back yes
                        end
                    end
                end
                set kp097_i to kp097_i + 1
            end
        end
        if is_list(kp097_pipe.completions) then
            for each kp097_completion in kp097_pipe.completions
                if is_record(kp097_completion) is yes then
                    if kp097_completion.tid is kp097_tid then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to kp_waiter_bad_byte_completion(kp097w_waiter, kp097w_endpoint)
        set kp097w_reason to "bad_byte"
        if kp097w_endpoint is WRITE_END then
            set kp097w_offset to kp_clamp_data_offset(kp097w_waiter.data, kp097w_waiter.offset)
            if kp_is_integer(kp097w_offset) is no then
                set kp097w_offset to 0
            end
            set kp097w_written to kp_safe_nonneg(kp097w_waiter.written, kp097w_offset)
            if kp097w_written > KPIPE_MAX_WAITER_BYTES then
                set kp097w_written to KPIPE_MAX_WAITER_BYTES
            end
            set kp097w_remaining to length(kp097w_waiter.data) - kp097w_offset
            if kp097w_remaining < 0 then
                set kp097w_remaining to 0
            end
            if kp097w_written + kp097w_remaining > KPIPE_MAX_WAITER_BYTES then
                set kp097w_remaining to KPIPE_MAX_WAITER_BYTES - kp097w_written
            end
            give back {
                tid: kp097w_waiter.tid,
                kind: WRITE_END,
                endpoint: WRITE_END,
                seq: kp_safe_nonneg(kp097w_waiter.seq, 0),
                ok: no,
                data: kp_sanitize_bytes(kp097w_waiter.data),
                count: length(kp097w_waiter.data),
                written: kp097w_written,
                remaining: kp097w_remaining,
                eof: no,
                reason: kp097w_reason,
                signal: 0,
                bytes_ok: yes,
                kp_valid: yes,
                sealed: yes
            }
        end
        give back {
            tid: kp097w_waiter.tid,
            kind: READ_END,
            endpoint: READ_END,
            seq: kp_safe_nonneg(kp097w_waiter.seq, 0),
            ok: no,
            data: [],
            count: 0,
            written: 0,
            remaining: 0,
            eof: no,
            reason: kp097w_reason,
            signal: 0,
            bytes_ok: yes,
            kp_valid: yes,
            sealed: yes
        }
    end

    to kp_pipe_copy_core(kp098_pipe, kp098_qbudget, kp098_cbudget)
        if is_record(kp098_pipe) is no then
            give back kp098_pipe
        end
        set kp098_seq to kp098_pipe.next_seq
        if kp_is_integer(kp098_seq) is no then
            give back nothing
        end
        if kp098_seq < 0 or kp098_seq > KPIPE_MAX_SAFE_INTEGER then
            give back nothing
        end
        set kp098_reason to ""
        if kp_reason_is_known(kp098_pipe.last_reason, yes) is yes then
            set kp098_reason to kp098_pipe.last_reason
        end
        set kp098_kind to "kpipe"
        if kp_kind_is_valid(kp098_pipe.kind, "kpipe") is yes then
            set kp098_kind to kp098_pipe.kind
        end
        set kp098_rnorm to kp_waiter_list_normalize(kp098_pipe.read_waiters)
        if kp098_rnorm.ok is no then
            give back nothing
        end
        set kp098_wnorm to kp_waiter_list_normalize(kp098_pipe.write_waiters)
        if kp098_wnorm.ok is no then
            give back nothing
        end
        set kp098_rwaiters to kp098_rnorm.waiters
        set kp098_wwaiters to kp098_wnorm.waiters
        set kp098_completions to kp_completion_list_copy(kp098_pipe.completions)
        if is_list(kp098_rwaiters) is no or is_list(kp098_wwaiters) is no or is_list(kp098_completions) is no then
            give back nothing
        end
        set kp098_converted to 0
        set kp098_rconverted to 0
        for each kp098_rejected in kp098_rnorm.rejected
            set kp098_bad_completion to kp_waiter_bad_byte_completion(kp098_rejected, READ_END)
            set kp098_bad_norm to kp_completion_normalize_core(kp098_bad_completion, yes, yes)
            if is_record(kp098_bad_norm) is no then
                give back nothing
            end
            if length(kp098_completions) >= KPIPE_MAX_COMPLETIONS then
                give back nothing
            end
            set kp098_completions to push(kp098_completions, kp098_bad_norm)
            set kp098_rconverted to kp098_rconverted + 1
        end
        for each kp098_rejected in kp098_wnorm.rejected
            set kp098_bad_completion to kp_waiter_bad_byte_completion(kp098_rejected, WRITE_END)
            set kp098_bad_norm to kp_completion_normalize_core(kp098_bad_completion, yes, yes)
            if is_record(kp098_bad_norm) is no then
                give back nothing
            end
            if length(kp098_completions) >= KPIPE_MAX_COMPLETIONS then
                give back nothing
            end
            set kp098_completions to push(kp098_completions, kp098_bad_norm)
            set kp098_converted to kp098_converted + 1
        end
        set kp098_qused to 0
        for each kp098_waiter in kp098_rwaiters
            if is_list(kp098_waiter.data) is yes then
                set kp098_qused to kp098_qused + length(kp098_waiter.data)
            end
        end
        for each kp098_waiter in kp098_wwaiters
            if is_list(kp098_waiter.data) is yes then
                set kp098_qused to kp098_qused + length(kp098_waiter.data)
            end
        end
        for each kp098_waiter in kp098_rnorm.rejected
            set kp098_qused to kp098_qused + length(kp098_waiter.data)
        end
        if kp098_qused > kp098_qbudget then
            give back nothing
        end
        set kp098_cused to 0
        for each kp098_completion in kp098_completions
            if is_list(kp098_completion.data) is yes then
                set kp098_cused to kp098_cused + length(kp098_completion.data)
            end
        end
        if kp098_cused > kp098_cbudget then
            give back nothing
        end
        set kp098_all_tids to chain(chain(kp098_rwaiters, kp098_wwaiters), kp098_completions)
        if kp_records_valid_have_duplicate_tids(kp098_all_tids) is yes then
            give back nothing
        end
        set kp098_woken_readers to kp_safe_nonneg(kp098_pipe.woken_readers, 0)
        if kp098_rconverted > 0 then
            set kp098_woken_readers to kp_safe_saturating_add(kp098_woken_readers, kp098_rconverted)
            set kp098_reason to "bad_byte"
        end
        set kp098_woken_writers to kp_safe_nonneg(kp098_pipe.woken_writers, 0)
        if kp098_converted > 0 then
            set kp098_woken_writers to kp_safe_saturating_add(kp098_woken_writers, kp098_converted)
            set kp098_reason to "bad_byte"
        end
        if kp_is_bool(kp098_pipe.read_open) is no then
            give back nothing
        end
        if kp_is_bool(kp098_pipe.write_open) is no then
            give back nothing
        end
        if kp_is_bool(kp098_pipe.closed) is no then
            give back nothing
        end
        set kp098_buffer to kp_ring_normalize(kp098_pipe.buffer)
        if is_record(kp098_buffer) is no then
            give back nothing
        end
        set kp098_capacity to kp_ring_capacity_safe(kp098_buffer)
        give back {
            kind: kp098_kind,
            capacity: kp098_capacity,
            buffer: kp098_buffer,
            read_fd: kp098_pipe.read_fd,
            write_fd: kp098_pipe.write_fd,
            read_open: kp098_pipe.read_open,
            write_open: kp098_pipe.write_open,
            closed: kp098_pipe.closed,
            read_waiters: kp098_rwaiters,
            write_waiters: kp098_wwaiters,
            completions: kp098_completions,
            completions_dropped: kp_safe_nonneg(kp098_pipe.completions_dropped, 0),
            reads: kp_safe_nonneg(kp098_pipe.reads, 0),
            writes: kp_safe_nonneg(kp098_pipe.writes, 0),
            bytes_read: kp_safe_nonneg(kp098_pipe.bytes_read, 0),
            bytes_written: kp_safe_nonneg(kp098_pipe.bytes_written, 0),
            eofs: kp_safe_nonneg(kp098_pipe.eofs, 0),
            epipes: kp_safe_nonneg(kp098_pipe.epipes, 0),
            blocked_reads: kp_safe_nonneg(kp098_pipe.blocked_reads, 0),
            blocked_writes: kp_safe_nonneg(kp098_pipe.blocked_writes, 0),
            woken_readers: kp098_woken_readers,
            woken_writers: kp098_woken_writers,
            atomic_writes: kp_safe_nonneg(kp098_pipe.atomic_writes, 0),
            partial_writes: kp_safe_nonneg(kp098_pipe.partial_writes, 0),
            sigpipe_pending: kp_safe_nonneg(kp098_pipe.sigpipe_pending, 0),
            last_reason: kp098_reason,
            next_seq: kp098_seq,
            queued_budget: kp098_qbudget,
            completion_budget: kp098_cbudget
        }
    end

    to kp_ring_shallow_copy(kp111s_ring)
        if kp_ring_core_valid(kp111s_ring) is no then
            give back nothing
        end
        set kp111s_cap to kp_clamp_capacity(kp111s_ring.capacity)
        set kp111s_chunked to no
        if kp111s_cap > KPIPE_BUF then
            set kp111s_chunked to yes
        end
        set kp111s_buffer to kp_snapshot_list_copy(kp111s_ring.buffer)
        if is_list(kp111s_buffer) is no then
            set kp111s_buffer to kp_zero_list(kp111s_cap)
        end
        set kp111s_chunks to []
        if is_list(kp111s_ring.chunks) is yes then
            set kp111s_chunks to map(kp111s_ring.chunks, to (kp111s_chunk)
                give back kp_snapshot_list_copy(kp111s_chunk)
            end)
        end
        set kp111s_head to kp111s_ring.head
        if kp_is_integer(kp111s_head) is no then
            set kp111s_head to 0
        else if kp111s_head < 0 then
            set kp111s_head to 0
        end
        set kp111s_head to kp111s_head mod kp111s_cap
        set kp111s_count to kp_ring_count_safe(kp111s_ring)
        set kp111s_tail to (kp111s_head + kp111s_count) mod kp111s_cap
        set kp111s_high to kp_safe_nonneg(kp111s_ring.high_water, 0)
        if kp111s_high > kp111s_cap then
            set kp111s_high to kp111s_cap
        end
        set kp111s_kind to "kpipe_ring"
        if kp_kind_is_valid(kp111s_ring.kind, "kpipe_ring") is yes then
            set kp111s_kind to kp111s_ring.kind
        end
        set kp111s_sealed to no
        if kp111s_ring.sealed is yes then
            set kp111s_sealed to yes
        end
        give back {
            kind: kp111s_kind,
            capacity: kp111s_cap,
            buffer: kp111s_buffer,
            sealed: kp111s_sealed,
            chunked: kp111s_chunked,
            chunk_size: kp111s_ring.chunk_size,
            chunks: kp111s_chunks,
            head: kp111s_head,
            tail: kp111s_tail,
            count: kp111s_count,
            high_water: kp111s_high,
            writes: kp_safe_nonneg(kp111s_ring.writes, 0),
            reads: kp_safe_nonneg(kp111s_ring.reads, 0),
            bytes_written: kp_safe_nonneg(kp111s_ring.bytes_written, 0),
            bytes_read: kp_safe_nonneg(kp111s_ring.bytes_read, 0),
            full_count: kp_safe_nonneg(kp111s_ring.full_count, 0),
            empty_count: kp_safe_nonneg(kp111s_ring.empty_count, 0),
            read_wraps: kp_safe_nonneg(kp111s_ring.read_wraps, 0),
            write_wraps: kp_safe_nonneg(kp111s_ring.write_wraps, 0)
        }
    end

    to kp_waiter_shallow_copy(kp093s_waiter)
        if is_record(kp093s_waiter) is no then
            give back nothing
        end
        if kp_is_valid_tid(kp093s_waiter.tid) is no then
            give back nothing
        end
        set kp093s_data to kp093s_waiter.data
        if kp093s_data is nothing then
            set kp093s_data to []
        end
        if is_list(kp093s_data) is no then
            give back nothing
        end
        if length(kp093s_data) > KPIPE_MAX_WAITER_BYTES then
            give back nothing
        end
        set kp093s_offset to kp093s_waiter.offset
        if kp093s_offset is nothing then
            set kp093s_offset to 0
        end
        if kp_is_integer(kp093s_offset) is no then
            give back nothing
        end
        if kp093s_offset < 0 or kp093s_offset > length(kp093s_data) then
            give back nothing
        end
        set kp093s_written to kp093s_waiter.written
        if kp093s_written is nothing then
            set kp093s_written to kp093s_offset
        end
        if kp_is_integer(kp093s_written) is no then
            give back nothing
        end
        if kp093s_written is not kp093s_offset then
            give back nothing
        end
        set kp093s_count to kp093s_waiter.count
        if kp093s_count is nothing then
            set kp093s_count to 0
        end
        if kp_is_integer(kp093s_count) is no then
            give back nothing
        end
        if kp093s_count < 0 or kp093s_count > KPIPE_MAX_COUNT then
            give back nothing
        end
        set kp093s_seq to kp093s_waiter.seq
        if kp093s_seq is nothing then
            set kp093s_seq to 0
        end
        if kp_is_integer(kp093s_seq) is no then
            give back nothing
        end
        if kp093s_seq < 0 or kp093s_seq > KPIPE_MAX_SAFE_INTEGER then
            give back nothing
        end
        give back {
            tid: kp093s_waiter.tid,
            count: kp093s_count,
            data: kp_snapshot_list_copy(kp093s_data),
            written: kp093s_written,
            offset: kp093s_offset,
            seq: kp093s_seq
        }
    end

    to kp_pipe_shallow_copy(kp098s_pipe)
        if is_record(kp098s_pipe) is no then
            give back kp098s_pipe
        end
        set kp098s_seq to kp098s_pipe.next_seq
        if kp_is_integer(kp098s_seq) is no then
            give back nothing
        end
        if kp098s_seq < 0 or kp098s_seq > KPIPE_MAX_SAFE_INTEGER then
            give back nothing
        end
        set kp098s_reason to ""
        if kp_reason_is_known(kp098s_pipe.last_reason, yes) is yes then
            set kp098s_reason to kp098s_pipe.last_reason
        end
        set kp098s_kind to "kpipe"
        if kp_kind_is_valid(kp098s_pipe.kind, "kpipe") is yes then
            set kp098s_kind to kp098s_pipe.kind
        end
        set kp098s_rwaiters to []
        if is_list(kp098s_pipe.read_waiters) is yes then
            if length(kp098s_pipe.read_waiters) > KPIPE_MAX_WAITERS then
                give back nothing
            end
            for each kp098s_waiter in kp098s_pipe.read_waiters
                set kp098s_waiter_copy to kp_waiter_copy(kp098s_waiter)
                if is_record(kp098s_waiter_copy) is no then
                    give back nothing
                end
                set kp098s_rwaiters to push(kp098s_rwaiters, kp098s_waiter_copy)
            end
        end
        set kp098s_wwaiters to []
        if is_list(kp098s_pipe.write_waiters) is yes then
            if length(kp098s_pipe.write_waiters) > KPIPE_MAX_WAITERS then
                give back nothing
            end
            for each kp098s_waiter in kp098s_pipe.write_waiters
                set kp098s_waiter_copy to kp_waiter_copy(kp098s_waiter)
                if is_record(kp098s_waiter_copy) is no then
                    give back nothing
                end
                set kp098s_wwaiters to push(kp098s_wwaiters, kp098s_waiter_copy)
            end
        end
        set kp098s_completions to []
        if is_list(kp098s_pipe.completions) is yes then
            if length(kp098s_pipe.completions) > KPIPE_MAX_COMPLETIONS then
                give back nothing
            end
            for each kp098s_completion in kp098s_pipe.completions
                set kp098s_completion_copy to kp_completion_normalize_core(kp098s_completion, yes, yes)
                if is_record(kp098s_completion_copy) is no then
                    give back nothing
                end
                set kp098s_completions to push(kp098s_completions, kp098s_completion_copy)
            end
        end
        if kp_records_have_duplicate_tids(chain(chain(kp098s_rwaiters, kp098s_wwaiters), kp098s_completions)) is yes then
            give back nothing
        end
        set kp098s_qused to kp_pipe_queued_bytes({read_waiters: kp098s_rwaiters, write_waiters: kp098s_wwaiters})
        if kp098s_qused > KPIPE_MAX_PIPE_QUEUED_BYTES then
            give back nothing
        end
        set kp098s_cused to kp_pipe_completion_bytes({completions: kp098s_completions})
        if kp098s_cused > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            give back nothing
        end
        if kp_is_bool(kp098s_pipe.read_open) is no then
            give back nothing
        end
        if kp_is_bool(kp098s_pipe.write_open) is no then
            give back nothing
        end
        if kp_is_bool(kp098s_pipe.closed) is no then
            give back nothing
        end
        set kp098s_buffer to kp_ring_shallow_copy(kp098s_pipe.buffer)
        if is_record(kp098s_buffer) is no then
            give back nothing
        end
        give back {
            kind: kp098s_kind,
            capacity: kp_ring_capacity_safe(kp098s_buffer),
            buffer: kp098s_buffer,
            read_fd: kp098s_pipe.read_fd,
            write_fd: kp098s_pipe.write_fd,
            read_open: kp098s_pipe.read_open,
            write_open: kp098s_pipe.write_open,
            closed: kp098s_pipe.closed,
            read_waiters: kp098s_rwaiters,
            write_waiters: kp098s_wwaiters,
            completions: kp098s_completions,
            completions_dropped: kp_safe_nonneg(kp098s_pipe.completions_dropped, 0),
            reads: kp_safe_nonneg(kp098s_pipe.reads, 0),
            writes: kp_safe_nonneg(kp098s_pipe.writes, 0),
            bytes_read: kp_safe_nonneg(kp098s_pipe.bytes_read, 0),
            bytes_written: kp_safe_nonneg(kp098s_pipe.bytes_written, 0),
            eofs: kp_safe_nonneg(kp098s_pipe.eofs, 0),
            epipes: kp_safe_nonneg(kp098s_pipe.epipes, 0),
            blocked_reads: kp_safe_nonneg(kp098s_pipe.blocked_reads, 0),
            blocked_writes: kp_safe_nonneg(kp098s_pipe.blocked_writes, 0),
            woken_readers: kp_safe_nonneg(kp098s_pipe.woken_readers, 0),
            woken_writers: kp_safe_nonneg(kp098s_pipe.woken_writers, 0),
            atomic_writes: kp_safe_nonneg(kp098s_pipe.atomic_writes, 0),
            partial_writes: kp_safe_nonneg(kp098s_pipe.partial_writes, 0),
            sigpipe_pending: kp_safe_nonneg(kp098s_pipe.sigpipe_pending, 0),
            last_reason: kp098s_reason,
            next_seq: kp098s_seq,
            queued_budget: KPIPE_MAX_PIPE_QUEUED_BYTES,
            completion_budget: KPIPE_MAX_PIPE_COMPLETION_BYTES
        }
    end

    to kpipe_copy(kp098_pipe)
        if is_record(kp098_pipe) is no then
            give back kp098_pipe
        end
        set kp098_qbudget to kp098_pipe.queued_budget
        if kp_is_integer(kp098_qbudget) is no then
            set kp098_qbudget to KPIPE_MAX_PIPE_QUEUED_BYTES
        else if kp098_qbudget < 0 or kp098_qbudget > KPIPE_MAX_PIPE_QUEUED_BYTES then
            set kp098_qbudget to KPIPE_MAX_PIPE_QUEUED_BYTES
        end
        set kp098_cbudget to kp098_pipe.completion_budget
        if kp_is_integer(kp098_cbudget) is no then
            set kp098_cbudget to KPIPE_MAX_PIPE_COMPLETION_BYTES
        else if kp098_cbudget < 0 or kp098_cbudget > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            set kp098_cbudget to KPIPE_MAX_PIPE_COMPLETION_BYTES
        end
        give back kp_pipe_copy_core(kp098_pipe, kp098_qbudget, kp098_cbudget)
    end

    to kp_pipe_budget_clone_ready(kp100b_pipe, kp100b_qbudget, kp100b_cbudget)
        if is_record(kp100b_pipe) is no then
            give back nothing
        end
        if kp_is_integer(kp100b_qbudget) is no or kp_is_integer(kp100b_cbudget) is no then
            give back nothing
        end
        if kp100b_qbudget < 0 or kp100b_cbudget < 0 then
            give back nothing
        end
        if kp100b_qbudget > KPIPE_MAX_PIPE_QUEUED_BYTES or kp100b_cbudget > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            give back nothing
        end
        give back {
            kind: kp100b_pipe.kind,
            capacity: kp100b_pipe.capacity,
            buffer: kp100b_pipe.buffer,
            read_fd: kp100b_pipe.read_fd,
            write_fd: kp100b_pipe.write_fd,
            read_open: kp100b_pipe.read_open,
            write_open: kp100b_pipe.write_open,
            closed: kp100b_pipe.closed,
            read_waiters: kp100b_pipe.read_waiters,
            write_waiters: kp100b_pipe.write_waiters,
            completions: kp100b_pipe.completions,
            completions_dropped: kp100b_pipe.completions_dropped,
            reads: kp100b_pipe.reads,
            writes: kp100b_pipe.writes,
            bytes_read: kp100b_pipe.bytes_read,
            bytes_written: kp100b_pipe.bytes_written,
            eofs: kp100b_pipe.eofs,
            epipes: kp100b_pipe.epipes,
            blocked_reads: kp100b_pipe.blocked_reads,
            blocked_writes: kp100b_pipe.blocked_writes,
            woken_readers: kp100b_pipe.woken_readers,
            woken_writers: kp100b_pipe.woken_writers,
            atomic_writes: kp100b_pipe.atomic_writes,
            partial_writes: kp100b_pipe.partial_writes,
            sigpipe_pending: kp100b_pipe.sigpipe_pending,
            last_reason: kp100b_pipe.last_reason,
            next_seq: kp100b_pipe.next_seq,
            queued_budget: kp100b_qbudget,
            completion_budget: kp100b_cbudget
        }
    end

    to kp_pipe_budget_clone(kp100b_pipe, kp100b_qbudget, kp100b_cbudget)
        if is_record(kp100b_pipe) is no then
            give back nothing
        end
        if kp_is_integer(kp100b_qbudget) is no or kp_is_integer(kp100b_cbudget) is no then
            give back nothing
        end
        if kp100b_qbudget < 0 or kp100b_cbudget < 0 then
            give back nothing
        end
        if kp100b_qbudget > KPIPE_MAX_PIPE_QUEUED_BYTES or kp100b_cbudget > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            give back nothing
        end
        give back kp_pipe_copy_core(kp100b_pipe, kp100b_qbudget, kp100b_cbudget)
    end

    to kp_table_refresh_budgets_ready(kp100r_table)
        if is_record(kp100r_table) is no then
            give back nothing
        end
        set kp100r_pipes to kp100r_table.pipes
        if is_list(kp100r_pipes) is no then
            give back nothing
        end
        set kp100r_free_in to kp100r_table.free_fds
        if is_list(kp100r_free_in) is no then
            give back nothing
        end
        if length(kp100r_pipes) > KPIPE_MAX_PIPES then
            give back nothing
        end
        set kp100r_capacity to kp_clamp_table_capacity(kp100r_table.capacity)
        if length(kp100r_pipes) > kp100r_capacity then
            give back nothing
        end
        if length(kp100r_free_in) > KPIPE_MAX_PIPES * 2 then
            give back nothing
        end
        set kp100r_qtotal to 0
        set kp100r_ctotal to 0
        set kp100r_rtotal to 0
        set kp100r_used to []
        for each kp100r_pipe in kp100r_pipes
            if is_record(kp100r_pipe) is no then
                give back nothing
            end
            if kp_is_valid_fd(kp100r_pipe.read_fd) is no or kp_is_valid_fd(kp100r_pipe.write_fd) is no then
                give back nothing
            end
            if kp100r_pipe.read_fd is kp100r_pipe.write_fd then
                give back nothing
            end
            if kp_sorted_contains(kp100r_used, kp100r_pipe.read_fd) is yes then
                give back nothing
            end
            if kp_sorted_contains(kp100r_used, kp100r_pipe.write_fd) is yes then
                give back nothing
            end
            set kp100r_used to kp_sorted_add(kp100r_used, kp100r_pipe.read_fd)
            set kp100r_used to kp_sorted_add(kp100r_used, kp100r_pipe.write_fd)
            set kp100r_pipe_q to kp_pipe_queued_bytes(kp100r_pipe)
            set kp100r_pipe_c to kp_pipe_completion_bytes(kp100r_pipe)
            if kp100r_pipe_q > KPIPE_MAX_PIPE_QUEUED_BYTES then
                give back nothing
            end
            if kp100r_pipe_c > KPIPE_MAX_PIPE_COMPLETION_BYTES then
                give back nothing
            end
            set kp100r_qtotal to kp100r_qtotal + kp100r_pipe_q
            set kp100r_ctotal to kp100r_ctotal + kp100r_pipe_c
            set kp100r_rtotal to kp100r_rtotal + kp_ring_capacity_safe(kp100r_pipe.buffer)
            if kp100r_rtotal > KPIPE_MAX_TABLE_RING_CAPACITY then
                give back nothing
            end
        end
        if kp100r_qtotal > KPIPE_MAX_TABLE_QUEUED_BYTES then
            give back nothing
        end
        if kp100r_ctotal > KPIPE_MAX_TABLE_COMPLETION_BYTES then
            give back nothing
        end
        set kp100r_free to []
        set kp100r_free_seen to []
        for each kp100r_fd in kp100r_free_in
            if kp_is_valid_fd(kp100r_fd) is no then
                give back nothing
            end
            if kp_sorted_contains(kp100r_used, kp100r_fd) is yes then
                give back nothing
            end
            if kp_sorted_contains(kp100r_free_seen, kp100r_fd) is yes then
                give back nothing
            end
            set kp100r_free_seen to kp_sorted_add(kp100r_free_seen, kp100r_fd)
            set kp100r_free to push(kp100r_free, kp100r_fd)
        end
        set kp100r_out to []
        for each kp100r_pipe in kp100r_pipes
            set kp100r_qother to kp100r_qtotal - kp_pipe_queued_bytes(kp100r_pipe)
            set kp100r_qroom to KPIPE_MAX_TABLE_QUEUED_BYTES - kp100r_qother
            if kp100r_qroom < 0 then
                give back nothing
            end
            if kp100r_qroom > KPIPE_MAX_PIPE_QUEUED_BYTES then
                set kp100r_qroom to KPIPE_MAX_PIPE_QUEUED_BYTES
            end
            set kp100r_cother to kp100r_ctotal - kp_pipe_completion_bytes(kp100r_pipe)
            set kp100r_croom to KPIPE_MAX_TABLE_COMPLETION_BYTES - kp100r_cother
            if kp100r_croom < 0 then
                give back nothing
            end
            if kp100r_croom > KPIPE_MAX_PIPE_COMPLETION_BYTES then
                set kp100r_croom to KPIPE_MAX_PIPE_COMPLETION_BYTES
            end
            set kp100r_cloned to kp_pipe_budget_clone(kp100r_pipe, kp100r_qroom, kp100r_croom)
            if is_record(kp100r_cloned) is no then
                give back nothing
            end
            set kp100r_out to push(kp100r_out, kp100r_cloned)
        end
        set kp100r_next to kp100r_table.next_fd
        if kp_is_integer(kp100r_next) is no then
            set kp100r_next to 0
        else if kp100r_next < 0 then
            set kp100r_next to 0
        else if kp100r_next > KPIPE_FD_MAX + 1 then
            set kp100r_next to KPIPE_FD_MAX + 1
        end
        set kp100r_created to kp100r_table.created
        if kp_is_integer(kp100r_created) is no then
            set kp100r_created to 0
        else if kp100r_created < 0 then
            set kp100r_created to 0
        end
        set kp100r_closed to kp100r_table.closed
        if kp_is_integer(kp100r_closed) is no then
            set kp100r_closed to 0
        else if kp100r_closed < 0 then
            set kp100r_closed to 0
        end
        set kp100r_sigpipes to kp100r_table.sigpipes
        if kp_is_integer(kp100r_sigpipes) is no then
            set kp100r_sigpipes to 0
        else if kp100r_sigpipes < 0 then
            set kp100r_sigpipes to 0
        end
        set kp100r_kind to "kpipe_table"
        if kp_kind_is_valid(kp100r_table.kind, "kpipe_table") is yes then
            set kp100r_kind to kp100r_table.kind
        end
        give back {
            kind: kp100r_kind,
            capacity: kp100r_capacity,
            pipes: kp100r_out,
            free_fds: kp100r_free,
            next_fd: kp100r_next,
            created: kp100r_created,
            closed: kp100r_closed,
            sigpipes: kp100r_sigpipes
        }
    end

    to kp_table_refresh_budgets_canonical(kp100r_table)
        if is_record(kp100r_table) is no then
            give back nothing
        end
        set kp100r_pipes to kp100r_table.pipes
        if is_list(kp100r_pipes) is no then
            give back nothing
        end
        set kp100r_free_in to kp100r_table.free_fds
        if is_list(kp100r_free_in) is no then
            give back nothing
        end
        if length(kp100r_pipes) > KPIPE_MAX_PIPES then
            give back nothing
        end
        set kp100r_capacity to kp_clamp_table_capacity(kp100r_table.capacity)
        if length(kp100r_pipes) > kp100r_capacity then
            give back nothing
        end
        if length(kp100r_free_in) > KPIPE_MAX_PIPES * 2 then
            give back nothing
        end
        set kp100r_qtotal to 0
        set kp100r_ctotal to 0
        set kp100r_rtotal to 0
        set kp100r_used to []
        for each kp100r_pipe in kp100r_pipes
            if is_record(kp100r_pipe) is no then
                give back nothing
            end
            if kp_is_valid_fd(kp100r_pipe.read_fd) is no or kp_is_valid_fd(kp100r_pipe.write_fd) is no then
                give back nothing
            end
            if kp100r_pipe.read_fd is kp100r_pipe.write_fd then
                give back nothing
            end
            if kp_sorted_contains(kp100r_used, kp100r_pipe.read_fd) is yes then
                give back nothing
            end
            if kp_sorted_contains(kp100r_used, kp100r_pipe.write_fd) is yes then
                give back nothing
            end
            set kp100r_used to kp_sorted_add(kp100r_used, kp100r_pipe.read_fd)
            set kp100r_used to kp_sorted_add(kp100r_used, kp100r_pipe.write_fd)
            set kp100r_pipe_q to kp_pipe_queued_bytes(kp100r_pipe)
            set kp100r_pipe_c to kp_pipe_completion_bytes(kp100r_pipe)
            if kp100r_pipe_q > KPIPE_MAX_PIPE_QUEUED_BYTES then
                give back nothing
            end
            if kp100r_pipe_c > KPIPE_MAX_PIPE_COMPLETION_BYTES then
                give back nothing
            end
            set kp100r_qtotal to kp100r_qtotal + kp100r_pipe_q
            set kp100r_ctotal to kp100r_ctotal + kp100r_pipe_c
            set kp100r_rtotal to kp100r_rtotal + kp_ring_capacity_safe(kp100r_pipe.buffer)
            if kp100r_rtotal > KPIPE_MAX_TABLE_RING_CAPACITY then
                give back nothing
            end
        end
        if kp100r_qtotal > KPIPE_MAX_TABLE_QUEUED_BYTES then
            give back nothing
        end
        if kp100r_ctotal > KPIPE_MAX_TABLE_COMPLETION_BYTES then
            give back nothing
        end
        set kp100r_free to []
        set kp100r_free_seen to []
        for each kp100r_fd in kp100r_free_in
            if kp_is_valid_fd(kp100r_fd) is no then
                give back nothing
            end
            if kp_sorted_contains(kp100r_used, kp100r_fd) is yes then
                give back nothing
            end
            if kp_sorted_contains(kp100r_free_seen, kp100r_fd) is yes then
                give back nothing
            end
            set kp100r_free_seen to kp_sorted_add(kp100r_free_seen, kp100r_fd)
            set kp100r_free to push(kp100r_free, kp100r_fd)
        end
        set kp100r_out to []
        for each kp100r_pipe in kp100r_pipes
            set kp100r_qother to kp100r_qtotal - kp_pipe_queued_bytes(kp100r_pipe)
            set kp100r_qroom to KPIPE_MAX_TABLE_QUEUED_BYTES - kp100r_qother
            if kp100r_qroom < 0 then
                give back nothing
            end
            if kp100r_qroom > KPIPE_MAX_PIPE_QUEUED_BYTES then
                set kp100r_qroom to KPIPE_MAX_PIPE_QUEUED_BYTES
            end
            set kp100r_cother to kp100r_ctotal - kp_pipe_completion_bytes(kp100r_pipe)
            set kp100r_croom to KPIPE_MAX_TABLE_COMPLETION_BYTES - kp100r_cother
            if kp100r_croom < 0 then
                give back nothing
            end
            if kp100r_croom > KPIPE_MAX_PIPE_COMPLETION_BYTES then
                set kp100r_croom to KPIPE_MAX_PIPE_COMPLETION_BYTES
            end
            set kp100r_cloned to kp_pipe_budget_clone_ready(kp100r_pipe, kp100r_qroom, kp100r_croom)
            if is_record(kp100r_cloned) is no then
                give back nothing
            end
            set kp100r_out to push(kp100r_out, kp100r_cloned)
        end
        set kp100r_next to kp100r_table.next_fd
        if kp_is_integer(kp100r_next) is no then
            set kp100r_next to 0
        else if kp100r_next < 0 then
            set kp100r_next to 0
        else if kp100r_next > KPIPE_FD_MAX + 1 then
            set kp100r_next to KPIPE_FD_MAX + 1
        end
        set kp100r_created to kp100r_table.created
        if kp_is_integer(kp100r_created) is no then
            set kp100r_created to 0
        else if kp100r_created < 0 then
            set kp100r_created to 0
        end
        set kp100r_closed to kp100r_table.closed
        if kp_is_integer(kp100r_closed) is no then
            set kp100r_closed to 0
        else if kp100r_closed < 0 then
            set kp100r_closed to 0
        end
        set kp100r_sigpipes to kp100r_table.sigpipes
        if kp_is_integer(kp100r_sigpipes) is no then
            set kp100r_sigpipes to 0
        else if kp100r_sigpipes < 0 then
            set kp100r_sigpipes to 0
        end
        set kp100r_kind to "kpipe_table"
        if kp_kind_is_valid(kp100r_table.kind, "kpipe_table") is yes then
            set kp100r_kind to kp100r_table.kind
        end
        give back {
            kind: kp100r_kind,
            capacity: kp100r_capacity,
            pipes: kp100r_out,
            free_fds: kp100r_free,
            next_fd: kp100r_next,
            created: kp100r_created,
            closed: kp100r_closed,
            sigpipes: kp100r_sigpipes
        }
    end

    to kp_table_normalize(kp100_table)
        if is_record(kp100_table) is no then
            give back kp100_table
        end
        set kp100_capacity to kp_clamp_table_capacity(kp100_table.capacity)
        set kp100_max_pipes to kp100_capacity
        if kp100_max_pipes > KPIPE_MAX_PIPES then
            set kp100_max_pipes to KPIPE_MAX_PIPES
        end
        set kp100_pipes to []
        set kp100_kept to []
        set kp100_used to []
        set kp100_rtotal to 0
        set kp100_qtotal to 0
        set kp100_ctotal to 0
        set kp100_free to []
        set kp100_free_seen to []
        set kp100_free_limit to KPIPE_MAX_PIPES * 2
        if is_list(kp100_table.pipes) is no then
            give back nothing
        end
        if is_list(kp100_table.free_fds) is no then
            give back nothing
        end
        if length(kp100_table.pipes) > kp100_max_pipes then
            give back nothing
        end
        for each kp100_pipe in kp100_table.pipes
            if is_record(kp100_pipe) is no then
                give back nothing
            end
            set kp100_rfd to kp100_pipe.read_fd
            set kp100_wfd to kp100_pipe.write_fd
            if kp_is_valid_fd(kp100_rfd) is no then
                give back nothing
            end
            if kp_is_valid_fd(kp100_wfd) is no then
                give back nothing
            end
            if kp100_rfd is kp100_wfd then
                give back nothing
            end
            if kp_sorted_contains(kp100_used, kp100_rfd) is yes then
                give back nothing
            end
            if kp_sorted_contains(kp100_used, kp100_wfd) is yes then
                give back nothing
            end
            set kp100_used to kp_sorted_add(kp100_used, kp100_rfd)
            set kp100_used to kp_sorted_add(kp100_used, kp100_wfd)
            set kp100_pipe_q to kp_pipe_queued_bytes(kp100_pipe)
            set kp100_pipe_c to kp_pipe_completion_bytes(kp100_pipe)
            if kp100_pipe_q > KPIPE_MAX_PIPE_QUEUED_BYTES then
                give back nothing
            end
            if kp100_pipe_c > KPIPE_MAX_PIPE_COMPLETION_BYTES then
                give back nothing
            end
            set kp100_qtotal to kp100_qtotal + kp100_pipe_q
            set kp100_ctotal to kp100_ctotal + kp100_pipe_c
            if kp100_qtotal > KPIPE_MAX_TABLE_QUEUED_BYTES then
                give back nothing
            end
            if kp100_ctotal > KPIPE_MAX_TABLE_COMPLETION_BYTES then
                give back nothing
            end
            set kp100_rtotal to kp100_rtotal + kp_ring_capacity_safe(kp100_pipe.buffer)
            if kp100_rtotal > KPIPE_MAX_TABLE_RING_CAPACITY then
                give back nothing
            end
            set kp100_kept to push(kp100_kept, kp100_pipe)
        end
        if length(kp100_table.free_fds) > kp100_free_limit then
            give back nothing
        end
        for each kp100_fd in kp100_table.free_fds
            if kp_is_valid_fd(kp100_fd) is no then
                give back nothing
            end
            if kp_sorted_contains(kp100_used, kp100_fd) is yes then
                give back nothing
            end
            if kp_sorted_contains(kp100_free_seen, kp100_fd) is yes then
                give back nothing
            end
            set kp100_free_seen to kp_sorted_add(kp100_free_seen, kp100_fd)
            set kp100_free to push(kp100_free, kp100_fd)
        end
        for each kp100_pipe in kp100_kept
            set kp100_copied to kpipe_copy(kp100_pipe)
            if is_record(kp100_copied) is no then
                give back nothing
            end
            set kp100_pipes to push(kp100_pipes, kp100_copied)
        end
        set kp100_next to kp100_table.next_fd
        if kp_is_integer(kp100_next) is no then
            set kp100_next to 0
        else if kp100_next < 0 then
            set kp100_next to 0
        else if kp100_next > KPIPE_FD_MAX + 1 then
            set kp100_next to KPIPE_FD_MAX + 1
        end
        set kp100_created to kp100_table.created
        if kp_is_integer(kp100_created) is no then
            set kp100_created to 0
        else if kp100_created < 0 then
            set kp100_created to 0
        end
        set kp100_closed to kp100_table.closed
        if kp_is_integer(kp100_closed) is no then
            set kp100_closed to 0
        else if kp100_closed < 0 then
            set kp100_closed to 0
        end
        set kp100_sigpipes to kp100_table.sigpipes
        if kp_is_integer(kp100_sigpipes) is no then
            set kp100_sigpipes to 0
        else if kp100_sigpipes < 0 then
            set kp100_sigpipes to 0
        end
        set kp100_kind to "kpipe_table"
        if kp_kind_is_valid(kp100_table.kind, "kpipe_table") is yes then
            set kp100_kind to kp100_table.kind
        end
        set kp100_result to {
            kind: kp100_kind,
            capacity: kp100_capacity,
            pipes: kp100_pipes,
            free_fds: kp100_free,
            next_fd: kp100_next,
            created: kp100_created,
            closed: kp100_closed,
            sigpipes: kp100_sigpipes
        }
        give back kp_table_refresh_budgets_canonical(kp100_result)
    end

    to kp_table_refresh_budgets(kp100r_table)
        if is_record(kp100r_table) is no then
            give back nothing
        end
        give back kp_table_normalize(kp100r_table)
    end

    to kp_table_copy(kp099_table)
        give back kp_table_normalize(kp099_table)
    end

    to kp_table_used_fds(kp100_table)
        set kp100_used to []
        if is_record(kp100_table) is no then
            give back kp100_used
        end
        if is_list(kp100_table.pipes) is no then
            give back kp100_used
        end
        set kp100_seen to []
        for each kp100_pipe in kp100_table.pipes
            if is_record(kp100_pipe) is yes then
                if kp_is_valid_fd(kp100_pipe.read_fd) is yes then
                    if kp_sorted_contains(kp100_seen, kp100_pipe.read_fd) is no then
                        set kp100_seen to kp_sorted_add(kp100_seen, kp100_pipe.read_fd)
                        set kp100_used to push(kp100_used, kp100_pipe.read_fd)
                    end
                end
                if kp_is_valid_fd(kp100_pipe.write_fd) is yes then
                    if kp_sorted_contains(kp100_seen, kp100_pipe.write_fd) is no then
                        set kp100_seen to kp_sorted_add(kp100_seen, kp100_pipe.write_fd)
                        set kp100_used to push(kp100_used, kp100_pipe.write_fd)
                    end
                end
            end
        end
        give back kp100_used
    end

    to kp_find_available_fd(kp100_occupied, kp100_reserved, kp100_start)
        set kp100_occupied_set to kp_fd_set_bounded(kp100_occupied, KPIPE_MAX_PIPES * 2)
        set kp100_reserved_set to kp_fd_set_bounded(kp100_reserved, KPIPE_MAX_PIPES * 2)
        set kp100_candidate to kp100_start
        if kp_is_integer(kp100_candidate) is no then
            set kp100_candidate to 0
        end
        if kp100_candidate < 0 then
            set kp100_candidate to 0
        end
        while kp100_candidate <= KPIPE_FD_MAX
            if kp_sorted_contains(kp100_occupied_set, kp100_candidate) is no then
                if kp_sorted_contains(kp100_reserved_set, kp100_candidate) is no then
                    give back kp100_candidate
                end
            end
            set kp100_candidate to kp100_candidate + 1
        end
        give back KPIPE_FD_INVALID
    end

    to kp_table_prepare_pipe(kp100_table, kp100_index, kp100_pipe)
        if is_record(kp100_table) is no or is_record(kp100_pipe) is no then
            give back kp100_pipe
        end
        set kp100_other_q to 0
        set kp100_other_c to 0
        set kp100_i to 0
        if is_list(kp100_table.pipes) is yes then
            for each kp100_other in kp100_table.pipes
                if kp100_i is not kp100_index and is_record(kp100_other) is yes then
                    set kp100_other_q to kp100_other_q + kp_pipe_queued_bytes(kp100_other)
                    set kp100_other_c to kp100_other_c + kp_pipe_completion_bytes(kp100_other)
                end
                set kp100_i to kp100_i + 1
            end
        end
        set kp100_qrem to KPIPE_MAX_TABLE_QUEUED_BYTES - kp100_other_q
        if kp100_qrem < 0 then
            set kp100_qrem to 0
        end
        if kp100_qrem > KPIPE_MAX_PIPE_QUEUED_BYTES then
            set kp100_qrem to KPIPE_MAX_PIPE_QUEUED_BYTES
        end
        set kp100_crem to KPIPE_MAX_TABLE_COMPLETION_BYTES - kp100_other_c
        if kp100_crem < 0 then
            set kp100_crem to 0
        end
        if kp100_crem > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            set kp100_crem to KPIPE_MAX_PIPE_COMPLETION_BYTES
        end
        set kp100_pipe.queued_budget to kp100_qrem
        set kp100_pipe.completion_budget to kp100_crem
        give back kp100_pipe
    end

    to kp_pipe_reset_budgets(kp100_pipe)
        give back nothing
    end

    to kp_table_commit_pipe(kp100c_table, kp100c_index, kp100c_pipe)
        if is_record(kp100c_table) is no or is_record(kp100c_pipe) is no then
            give back nothing
        end
        if is_list(kp100c_table.pipes) is no then
            give back nothing
        end
        if kp_is_integer(kp100c_index) is no then
            give back nothing
        end
        if kp100c_index < 0 or kp100c_index >= length(kp100c_table.pipes) then
            give back nothing
        end
        if length(kp100c_table.pipes) > KPIPE_MAX_PIPES then
            give back nothing
        end
        set kp100c_other_q to 0
        set kp100c_other_c to 0
        set kp100c_i to 0
        for each kp100c_other in kp100c_table.pipes
            if is_record(kp100c_other) is no then
                give back nothing
            end
            if kp100c_i is not kp100c_index then
                set kp100c_other_q to kp100c_other_q + kp_pipe_queued_bytes(kp100c_other)
                set kp100c_other_c to kp100c_other_c + kp_pipe_completion_bytes(kp100c_other)
            end
            set kp100c_i to kp100c_i + 1
        end
        set kp100c_qrem to KPIPE_MAX_TABLE_QUEUED_BYTES - kp100c_other_q
        if kp100c_qrem < 0 then
            give back nothing
        end
        if kp100c_qrem > KPIPE_MAX_PIPE_QUEUED_BYTES then
            set kp100c_qrem to KPIPE_MAX_PIPE_QUEUED_BYTES
        end
        set kp100c_crem to KPIPE_MAX_TABLE_COMPLETION_BYTES - kp100c_other_c
        if kp100c_crem < 0 then
            give back nothing
        end
        if kp100c_crem > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            set kp100c_crem to KPIPE_MAX_PIPE_COMPLETION_BYTES
        end
        set kp100c_canon to kp_pipe_budget_clone_ready(kp100c_pipe, kp100c_qrem, kp100c_crem)
        if is_record(kp100c_canon) is no then
            give back nothing
        end
        set kp100c_total_q to kp100c_other_q + kp_pipe_queued_bytes(kp100c_canon)
        set kp100c_total_c to kp100c_other_c + kp_pipe_completion_bytes(kp100c_canon)
        if kp100c_total_q > KPIPE_MAX_TABLE_QUEUED_BYTES or kp100c_total_c > KPIPE_MAX_TABLE_COMPLETION_BYTES then
            give back nothing
        end
        set kp100c_pipes to []
        set kp100c_i to 0
        for each kp100c_other in kp100c_table.pipes
            if kp100c_i is kp100c_index then
                set kp100c_pipes to push(kp100c_pipes, kp100c_canon)
            else
                set kp100c_oq to kp_pipe_queued_bytes(kp100c_other)
                set kp100c_oc to kp_pipe_completion_bytes(kp100c_other)
                set kp100c_oqb to KPIPE_MAX_TABLE_QUEUED_BYTES - (kp100c_total_q - kp100c_oq)
                if kp100c_oqb < 0 then
                    give back nothing
                end
                if kp100c_oqb > KPIPE_MAX_PIPE_QUEUED_BYTES then
                    set kp100c_oqb to KPIPE_MAX_PIPE_QUEUED_BYTES
                end
                set kp100c_ocb to KPIPE_MAX_TABLE_COMPLETION_BYTES - (kp100c_total_c - kp100c_oc)
                if kp100c_ocb < 0 then
                    give back nothing
                end
                if kp100c_ocb > KPIPE_MAX_PIPE_COMPLETION_BYTES then
                    set kp100c_ocb to KPIPE_MAX_PIPE_COMPLETION_BYTES
                end
                set kp100c_other.queued_budget to kp100c_oqb
                set kp100c_other.completion_budget to kp100c_ocb
                set kp100c_pipes to push(kp100c_pipes, kp100c_other)
            end
            set kp100c_i to kp100c_i + 1
        end
        set kp100c_table.pipes to kp100c_pipes
        set kp100c_pipe.queued_budget to kp100c_qrem
        set kp100c_pipe.completion_budget to kp100c_crem
        give back {table: kp100c_table, pipe: kp100c_pipe}
    end

    to kp_table_reap_ready_canonical(kp100_table)
        if is_record(kp100_table) is no then
            give back kp100_table
        end
        set kp100_raw_pipes to kp100_table.pipes
        if is_list(kp100_raw_pipes) is no then
            give back nothing
        end
        if length(kp100_raw_pipes) > KPIPE_MAX_PIPES then
            give back nothing
        end
        set kp100_raw_free to kp100_table.free_fds
        if is_list(kp100_raw_free) is no then
            give back nothing
        end
        if length(kp100_raw_free) > KPIPE_MAX_PIPES * 2 then
            give back nothing
        end
        set kp100_input_used to []
        set kp100_input_free to []
        for each kp100_pipe in kp100_raw_pipes
            if is_record(kp100_pipe) is no then
                give back nothing
            end
            if kp_is_valid_fd(kp100_pipe.read_fd) is no or kp_is_valid_fd(kp100_pipe.write_fd) is no then
                give back nothing
            end
            if kp100_pipe.read_fd is kp100_pipe.write_fd then
                give back nothing
            end
            if is_list(kp100_pipe.read_waiters) is no or is_list(kp100_pipe.write_waiters) is no or is_list(kp100_pipe.completions) is no then
                give back nothing
            end
            if kp_is_bool(kp100_pipe.read_open) is no or kp_is_bool(kp100_pipe.write_open) is no or kp_is_bool(kp100_pipe.closed) is no then
                give back nothing
            end
            if kp_sorted_contains(kp100_input_used, kp100_pipe.read_fd) is yes or kp_sorted_contains(kp100_input_used, kp100_pipe.write_fd) is yes then
                give back nothing
            end
            set kp100_input_used to kp_sorted_add(kp100_input_used, kp100_pipe.read_fd)
            set kp100_input_used to kp_sorted_add(kp100_input_used, kp100_pipe.write_fd)
        end
        for each kp100_fd in kp100_raw_free
            if kp_is_valid_fd(kp100_fd) is no then
                give back nothing
            end
            if kp_sorted_contains(kp100_input_used, kp100_fd) is yes then
                give back nothing
            end
            if kp_sorted_contains(kp100_input_free, kp100_fd) is yes then
                give back nothing
            end
            set kp100_input_free to kp_sorted_add(kp100_input_free, kp100_fd)
        end
        set kp100_pipes to []
        set kp100_reaped to []
        for each kp100_pipe in kp100_raw_pipes
            set kp100_pending to no
            if length(kp100_pipe.read_waiters) > 0 then
                set kp100_pending to yes
            end
            if length(kp100_pipe.write_waiters) > 0 then
                set kp100_pending to yes
            end
            if length(kp100_pipe.completions) > 0 then
                set kp100_pending to yes
            end
            if kp100_pipe.read_open is no and kp100_pipe.write_open is no and kp100_pending is no then
                set kp100_reaped to push(kp100_reaped, kp100_pipe)
            else
                set kp100_pipes to push(kp100_pipes, kp100_pipe)
            end
        end
        set kp100_used_set to []
        for each kp100_pipe in kp100_pipes
            set kp100_used_set to kp_sorted_add(kp100_used_set, kp100_pipe.read_fd)
            set kp100_used_set to kp_sorted_add(kp100_used_set, kp100_pipe.write_fd)
        end
        set kp100_free_set to kp100_input_free
        for each kp100_pipe in kp100_reaped
            if kp_sorted_contains(kp100_used_set, kp100_pipe.read_fd) is no then
                set kp100_free_set to kp_sorted_add(kp100_free_set, kp100_pipe.read_fd)
            end
            if kp_sorted_contains(kp100_used_set, kp100_pipe.write_fd) is no then
                set kp100_free_set to kp_sorted_add(kp100_free_set, kp100_pipe.write_fd)
            end
        end
        set kp100_clean_free to []
        set kp100_free_limit to KPIPE_MAX_PIPES * 2
        for each kp100_fd in kp100_free_set
            if length(kp100_clean_free) < kp100_free_limit then
                set kp100_clean_free to push(kp100_clean_free, kp100_fd)
            end
        end
        give back {
            kind: kp100_table.kind,
            capacity: kp100_table.capacity,
            pipes: kp100_pipes,
            free_fds: kp100_clean_free,
            next_fd: kp100_table.next_fd,
            created: kp100_table.created,
            closed: kp100_table.closed,
            sigpipes: kp100_table.sigpipes
        }
    end

    to kp_table_endpoints_strict(kp100_table)
        if is_record(kp100_table) is no then
            give back no
        end
        if is_list(kp100_table.pipes) is no then
            give back no
        end
        if is_list(kp100_table.free_fds) is no then
            give back no
        end
        if length(kp100_table.pipes) > KPIPE_MAX_PIPES then
            give back no
        end
        if length(kp100_table.free_fds) > KPIPE_MAX_PIPES * 2 then
            give back no
        end
        set kp100_seen to []
        for each kp100_pipe in kp100_table.pipes
            if is_record(kp100_pipe) is no then
                give back no
            end
            if kp_is_valid_fd(kp100_pipe.read_fd) is no then
                give back no
            end
            if kp_is_valid_fd(kp100_pipe.write_fd) is no then
                give back no
            end
            if kp100_pipe.read_fd is kp100_pipe.write_fd then
                give back no
            end
            if kp_sorted_contains(kp100_seen, kp100_pipe.read_fd) is yes or kp_sorted_contains(kp100_seen, kp100_pipe.write_fd) is yes then
                give back no
            end
            set kp100_seen to kp_sorted_add(kp100_seen, kp100_pipe.read_fd)
            set kp100_seen to kp_sorted_add(kp100_seen, kp100_pipe.write_fd)
        end
        set kp100_free_seen to []
        for each kp100_fd in kp100_table.free_fds
            if kp_is_valid_fd(kp100_fd) is no then
                give back no
            end
            if kp_sorted_contains(kp100_seen, kp100_fd) is yes then
                give back no
            end
            if kp_sorted_contains(kp100_free_seen, kp100_fd) is yes then
                give back no
            end
            set kp100_free_seen to kp_sorted_add(kp100_free_seen, kp100_fd)
        end
        give back yes
    end

    to kp_table_reap_ready(kp100_table)
        if is_record(kp100_table) is no then
            give back kp100_table
        end
        if kp_table_endpoints_strict(kp100_table) is no then
            give back nothing
        end
        set kp100_table to kp_table_normalize(kp100_table)
        if is_record(kp100_table) is no then
            give back kp100_table
        end
        give back kp_table_reap_ready_canonical(kp100_table)
    end

    to kp_table_reap(kp100_table)
        if is_record(kp100_table) is no then
            give back kp100_table
        end
        if kp_table_endpoints_strict(kp100_table) is no then
            give back nothing
        end
        set kp100_table to kp_table_normalize(kp100_table)
        if is_record(kp100_table) is no then
            give back kp100_table
        end
        give back kp_table_reap_ready_canonical(kp100_table)
    end

    to kp_seq_next(kp101_pipe)
        if is_record(kp101_pipe) is no then
            give back nothing
        end
        set kp101_seq to kp101_pipe.next_seq
        if kp_is_integer(kp101_seq) is no then
            give back nothing
        end
        if kp101_seq < 0 or kp101_seq >= KPIPE_MAX_SAFE_INTEGER then
            give back nothing
        end
        give back kp101_seq
    end

    to kpipe_ring_new(kp010_capacity)
        set kp010_size to kp_clamp_capacity(kp010_capacity)
        set kp010_chunked to no
        set kp010_chunks to []
        set kp010_chunk_size to KPIPE_RING_CHUNK
        if kp010_size > KPIPE_BUF then
            set kp010_chunked to yes
            set kp010_chunk_count to floor((kp010_size + kp010_chunk_size - 1) / kp010_chunk_size)
            set kp010_chunks to map(enumerate(kp_zero_list(kp010_chunk_count)), to (kp010_pair)
                set kp010_chunk_index to kp010_pair[0]
                set kp010_chunk_len to kp010_chunk_size
                if kp010_chunk_index is kp010_chunk_count - 1 then
                    set kp010_chunk_len to kp010_size - kp010_chunk_index * kp010_chunk_size
                end
                give back kp_zero_list(kp010_chunk_len)
            end)
        end
        give back {
            kind: "kpipe_ring",
            capacity: kp010_size,
            buffer: kp_zero_list(kp010_size),
            sealed: yes,
            chunked: kp010_chunked,
            chunk_size: kp010_chunk_size,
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
        give back kp_ring_capacity_safe(kp012_ring)
    end

    to kpipe_ring_count(kp013_ring)
        give back kp_ring_count_safe(kp013_ring)
    end

    to kpipe_ring_free(kp014_ring)
        set kp014_cap to kp_ring_capacity_safe(kp014_ring)
        set kp014_count to kp_ring_count_safe(kp014_ring)
        give back kp014_cap - kp014_count
    end

    to kpipe_ring_is_empty(kp015_ring)
        if kp_ring_count_safe(kp015_ring) is 0 then
            give back yes
        end
        give back no
    end

    to kpipe_ring_is_full(kp016_ring)
        if kp_ring_count_safe(kp016_ring) >= kp_ring_capacity_safe(kp016_ring) then
            give back yes
        end
        give back no
    end

    to kp_ring_write_at(kp020_ring, kp020_data, kp020_start)
        set kp020_raw to kp020_ring
        set kp020_ring to kp_ring_normalize(kp020_ring)
        if is_record(kp020_ring) is no then
            give back {
                ok: no,
                ring: kp020_raw,
                written: 0,
                remaining: kp_data_len(kp020_data),
                reason: "bad_ring"
            }
        end
        if is_list(kp020_data) is no then
            give back {
                ok: no,
                ring: kp020_ring,
                written: 0,
                remaining: 0,
                reason: "bad_data"
            }
        end
        set kp020_begin to kp_clamp_data_offset(kp020_data, kp020_start)
        if kp_is_integer(kp020_begin) is no then
            give back {
                ok: no,
                ring: kp020_ring,
                written: 0,
                remaining: length(kp020_data),
                reason: "bad_data"
            }
        end
        set kp020_total to length(kp020_data) - kp020_begin
        set kp020_free to kpipe_ring_free(kp020_ring)
        set kp020_take to kp020_total
        if kp020_take > kp020_free then
            set kp020_take to kp020_free
        end
        if kp020_total > KPIPE_MAX_WAITER_BYTES then
            give back {
                ok: no,
                ring: kp020_ring,
                written: 0,
                remaining: kp020_total,
                reason: "resource_limit"
            }
        end
        if kp_bytes_valid_range(kp020_data, kp020_begin, kp020_total) is no then
            give back {
                ok: no,
                ring: kp020_ring,
                written: 0,
                remaining: kp020_total,
                reason: "bad_byte"
            }
        end
        set kp020_new_buffer to kp020_ring.buffer
        set kp020_new_chunks to kp020_ring.chunks
        if kp020_take > 0 then
            set kp020_cap to kp020_ring.capacity
            set kp020_tail to kp020_ring.tail
            if kp020_tail + kp020_take <= kp020_cap then
                set kp020_slice to take(skip(kp020_data, kp020_begin), kp020_take)
                set kp020_new_buffer to chain(chain(take(kp020_new_buffer, kp020_tail), kp020_slice), skip(kp020_new_buffer, kp020_tail + kp020_take))
            else
                set kp020_first to kp020_cap - kp020_tail
                set kp020_second to kp020_take - kp020_first
                set kp020_slice1 to take(skip(kp020_data, kp020_begin), kp020_first)
                set kp020_slice2 to take(skip(kp020_data, kp020_begin + kp020_first), kp020_second)
                set kp020_mid to take(skip(kp020_new_buffer, kp020_second), kp020_tail - kp020_second)
                set kp020_new_buffer to chain(chain(kp020_slice2, kp020_mid), kp020_slice1)
            end
            if kp020_ring.chunked is yes then
                set kp020_cs to kp020_ring.chunk_size
                if kp_is_integer(kp020_cs) is no or kp020_cs <= 0 or kp020_cs > kp020_cap then
                    give back {
                        ok: no,
                        ring: kp020_ring,
                        written: 0,
                        remaining: kp020_total,
                        reason: "bad_ring"
                    }
                end
                set kp020_remaining to kp020_take
                set kp020_offset to 0
                set kp020_guard to 0
                while kp020_remaining > 0
                    set kp020_guard to kp020_guard + 1
                    if kp020_guard > kp020_take + 1 then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_slot to (kp020_ring.tail + kp020_offset) mod kp020_cap
                    if kp020_slot < 0 or kp020_slot >= kp020_cap then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_chunk_index to floor(kp020_slot / kp020_cs)
                    if kp020_chunk_index < 0 or kp020_chunk_index >= length(kp020_new_chunks) then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_chunk_start to kp020_chunk_index * kp020_cs
                    set kp020_old_chunk to kp020_new_chunks[kp020_chunk_index]
                    if is_list(kp020_old_chunk) is no then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_chunk_len to length(kp020_old_chunk)
                    if kp020_chunk_len <= 0 or kp020_chunk_len > kp020_cs then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_within to kp020_slot - kp020_chunk_start
                    if kp020_within < 0 or kp020_within >= kp020_chunk_len then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_seg to kp020_remaining
                    if kp020_seg > kp020_chunk_len - kp020_within then
                        set kp020_seg to kp020_chunk_len - kp020_within
                    end
                    if kp020_seg <= 0 then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_slice to take(skip(kp020_data, kp020_begin + kp020_offset), kp020_seg)
                    if length(kp020_slice) is not kp020_seg then
                        give back {
                            ok: no,
                            ring: kp020_ring,
                            written: 0,
                            remaining: kp020_total,
                            reason: "bad_ring"
                        }
                    end
                    set kp020_new_chunk to chain(chain(take(kp020_old_chunk, kp020_within), kp020_slice), skip(kp020_old_chunk, kp020_within + kp020_seg))
                    set kp020_new_chunks to kp_list_set(kp020_new_chunks, kp020_chunk_index, kp020_new_chunk)
                    set kp020_offset to kp020_offset + kp020_seg
                    set kp020_remaining to kp020_remaining - kp020_seg
                end
            end
        end
        set kp020_ring.buffer to kp020_new_buffer
        set kp020_ring.chunks to kp020_new_chunks
        set kp020_end to kp020_ring.tail + kp020_take
        set kp020_next to kp020_end mod kp020_ring.capacity
        set kp020_ring.tail to kp020_next
        if kp020_take > 0 and kp020_end >= kp020_ring.capacity then
            set kp020_ring.write_wraps to kp_safe_saturating_add(kp020_ring.write_wraps, 1)
        end
        set kp020_ring.count to kp_safe_saturating_add(kp020_ring.count, kp020_take)
        if kp020_ring.count > kp020_ring.high_water then
            set kp020_ring.high_water to kp020_ring.count
        end
        set kp020_ring.bytes_written to kp_safe_saturating_add(kp020_ring.bytes_written, kp020_take)
        if kp020_take > 0 then
            set kp020_ring.writes to kp_safe_saturating_add(kp020_ring.writes, 1)
        end
        set kp020_reason to "ok"
        if kp020_take < kp020_total then
            set kp020_ring.full_count to kp_safe_saturating_add(kp020_ring.full_count, 1)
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
        if is_record(kp021_ring) is no then
            give back 0
        end
        set kp021_cap to kp021_ring.capacity
        if kp_is_integer(kp021_cap) is no then
            set kp021_cap to KPIPE_DEFAULT_CAPACITY
        else if kp021_cap <= 0 then
            set kp021_cap to KPIPE_DEFAULT_CAPACITY
        else if kp021_cap > KPIPE_MAX_CAPACITY then
            set kp021_cap to KPIPE_MAX_CAPACITY
        end
        if kp_is_integer(kp021_slot) is no then
            give back 0
        end
        if kp021_slot < 0 then
            give back 0
        end
        set kp021_slot to kp021_slot mod kp021_cap
        set kp021_chunked to no
        if kp021_cap > KPIPE_BUF then
            set kp021_chunked to yes
        end
        if kp021_chunked is no then
            set kp021_buf to kp021_ring.buffer
            if is_list(kp021_buf) is no then
                give back 0
            end
            if kp021_slot >= length(kp021_buf) then
                give back 0
            end
            set kp021_value to kp021_buf[kp021_slot]
            if kp_is_integer(kp021_value) is no then
                give back 0
            end
            if kp021_value < 0 or kp021_value > 255 then
                give back 0
            end
            give back kp021_value
        end
        set kp021_chunks to kp021_ring.chunks
        if is_list(kp021_chunks) is no then
            give back 0
        end
        set kp021_cs to kp021_ring.chunk_size
        if kp_is_integer(kp021_cs) is no then
            give back 0
        end
        if kp021_cs <= 0 or kp021_cs > kp021_cap then
            give back 0
        end
        set kp021_chunk_index to floor(kp021_slot / kp021_cs)
        set kp021_local to kp021_slot - kp021_chunk_index * kp021_cs
        if kp021_chunk_index < 0 or kp021_chunk_index >= length(kp021_chunks) then
            give back 0
        end
        set kp021_chunk to kp021_chunks[kp021_chunk_index]
        if is_list(kp021_chunk) is no then
            give back 0
        end
        if kp021_local < 0 or kp021_local >= length(kp021_chunk) then
            give back 0
        end
        set kp021_value to kp021_chunk[kp021_local]
        if kp_is_integer(kp021_value) is no then
            give back 0
        end
        if kp021_value < 0 or kp021_value > 255 then
            give back 0
        end
        give back kp021_value
    end

    to kp_ring_extract(kp021_ring, kp021_start, kp021_count)
        if kp_ring_core_valid(kp021_ring) is no then
            give back []
        end
        if kp_is_integer(kp021_start) is no then
            give back []
        end
        if kp021_start < 0 then
            give back []
        end
        if kp_is_integer(kp021_count) is no then
            give back []
        end
        if kp021_count <= 0 then
            give back []
        end
        set kp021_cap to kp021_ring.capacity
        if kp021_start >= kp021_cap then
            set kp021_start to kp021_start mod kp021_cap
        end
        if kp021_count > kp021_cap then
            set kp021_count to kp021_cap
        end
        if kp021_ring.chunked is no then
            set kp021_buf to kp021_ring.buffer
            if is_list(kp021_buf) is no then
                give back []
            end
            if length(kp021_buf) is not kp021_cap then
                give back []
            end
            set kp021_out to []
            if kp021_start + kp021_count <= kp021_cap then
                set kp021_out to take(skip(kp021_buf, kp021_start), kp021_count)
            else
                set kp021_first to kp021_cap - kp021_start
                set kp021_second to kp021_count - kp021_first
                set kp021_out to chain(take(skip(kp021_buf, kp021_start), kp021_first), take(kp021_buf, kp021_second))
            end
            if kp_bytes_valid(kp021_out) is no then
                give back []
            end
            if length(kp021_out) is not kp021_count then
                give back []
            end
            give back kp021_out
        end
        set kp021_chunks to kp021_ring.chunks
        if is_list(kp021_chunks) is no then
            give back []
        end
        set kp021_cs to kp021_ring.chunk_size
        if kp_is_integer(kp021_cs) is no or kp021_cs <= 0 or kp021_cs > kp021_cap then
            give back []
        end
        set kp021_out to []
        set kp021_remaining to kp021_count
        set kp021_slot to kp021_start
        set kp021_guard to 0
        while kp021_remaining > 0
            set kp021_guard to kp021_guard + 1
            if kp021_guard > kp021_count + 1 then
                give back []
            end
            set kp021_chunk_index to floor(kp021_slot / kp021_cs)
            set kp021_local to kp021_slot - kp021_chunk_index * kp021_cs
            if kp021_chunk_index < 0 or kp021_chunk_index >= length(kp021_chunks) then
                give back []
            end
            set kp021_chunk to kp021_chunks[kp021_chunk_index]
            if is_list(kp021_chunk) is no then
                give back []
            end
            if kp021_local < 0 or kp021_local >= length(kp021_chunk) then
                give back []
            end
            set kp021_seg to kp021_remaining
            if kp021_seg > length(kp021_chunk) - kp021_local then
                set kp021_seg to length(kp021_chunk) - kp021_local
            end
            if kp021_seg <= 0 then
                give back []
            end
            if kp_bytes_valid_range(kp021_chunk, kp021_local, kp021_seg) is no then
                give back []
            end
            set kp021_piece to take(skip(kp021_chunk, kp021_local), kp021_seg)
            if length(kp021_piece) is not kp021_seg then
                give back []
            end
            set kp021_out to chain(kp021_out, kp021_piece)
            set kp021_remaining to kp021_remaining - kp021_seg
            set kp021_slot to (kp021_slot + kp021_seg) mod kp021_cap
        end
        if length(kp021_out) is not kp021_count then
            give back []
        end
        give back kp021_out
    end

    to kpipe_ring_read(kp021_ring, kp021_count)
        set kp021_raw to kp021_ring
        set kp021_ring to kp_ring_normalize(kp021_ring)
        if is_record(kp021_ring) is no then
            give back {
                ok: no,
                ring: kp021_raw,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_ring"
            }
        end
        if kp_is_integer(kp021_count) is no then
            give back {
                ok: no,
                ring: kp021_ring,
                data: [],
                count: 0,
                remaining: kp021_ring.count,
                reason: "bad_count"
            }
        end
        if kp021_count < 0 then
            give back {
                ok: no,
                ring: kp021_ring,
                data: [],
                count: 0,
                remaining: kp021_ring.count,
                reason: "bad_count"
            }
        end
        set kp021_want to kp_ensure_count(kp021_count)
        set kp021_take to kp021_want
        if kp021_take > kp021_ring.count then
            set kp021_take to kp021_ring.count
        end
        set kp021_data to kp_ring_extract(kp021_ring, kp021_ring.head, kp021_take)
        if length(kp021_data) is not kp021_take then
            give back {
                ok: no,
                ring: kp021_ring,
                data: [],
                count: 0,
                remaining: kp021_ring.count,
                reason: "bad_ring"
            }
        end
        if kp_bytes_valid(kp021_data) is no then
            give back {
                ok: no,
                ring: kp021_ring,
                data: [],
                count: 0,
                remaining: kp021_ring.count,
                reason: "bad_ring"
            }
        end
        set kp021_wrap to kp021_ring.head + kp021_take
        set kp021_ring.head to kp021_wrap mod kp021_ring.capacity
        if kp021_take > 0 and kp021_wrap >= kp021_ring.capacity then
            set kp021_ring.read_wraps to kp_safe_saturating_add(kp021_ring.read_wraps, 1)
        end
        set kp021_ring.count to kp021_ring.count - kp021_take
        set kp021_ring.tail to (kp021_ring.head + kp021_ring.count) mod kp021_ring.capacity
        set kp021_ring.bytes_read to kp_safe_saturating_add(kp021_ring.bytes_read, kp021_take)
        if kp021_take > 0 then
            set kp021_ring.reads to kp_safe_saturating_add(kp021_ring.reads, 1)
        end
        if kp021_take is 0 and kp021_want > 0 then
            set kp021_ring.empty_count to kp_safe_saturating_add(kp021_ring.empty_count, 1)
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
        set kp022_raw to kp022_ring
        set kp022_ring to kp_ring_normalize(kp022_ring)
        if is_record(kp022_ring) is no then
            give back {
                ok: no,
                ring: kp022_raw,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_ring"
            }
        end
        if kp_is_integer(kp022_count) is no then
            give back {
                ok: no,
                ring: kp022_ring,
                data: [],
                count: 0,
                remaining: kp022_ring.count,
                reason: "bad_count"
            }
        end
        if kp022_count < 0 then
            give back {
                ok: no,
                ring: kp022_ring,
                data: [],
                count: 0,
                remaining: kp022_ring.count,
                reason: "bad_count"
            }
        end
        set kp022_want to kp_ensure_count(kp022_count)
        set kp022_take to kp022_want
        if kp022_take > kp022_ring.count then
            set kp022_take to kp022_ring.count
        end
        set kp022_data to kp_ring_extract(kp022_ring, kp022_ring.head, kp022_take)
        if length(kp022_data) is not kp022_take then
            give back {
                ok: no,
                ring: kp022_ring,
                data: [],
                count: 0,
                remaining: kp022_ring.count,
                reason: "bad_ring"
            }
        end
        if kp_bytes_valid(kp022_data) is no then
            give back {
                ok: no,
                ring: kp022_ring,
                data: [],
                count: 0,
                remaining: kp022_ring.count,
                reason: "bad_ring"
            }
        end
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
        set kp023_peeked to kpipe_ring_peek(kp023_ring, kp_ring_count_safe(kp023_ring))
        give back kp023_peeked.data
    end

    to kpipe_ring_clear(kp024_ring)
        set kp024_ring to kp_ring_normalize(kp024_ring)
        if is_record(kp024_ring) is no then
            give back nothing
        end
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
            last_reason: "",
            next_seq: 0,
            queued_budget: KPIPE_MAX_PIPE_QUEUED_BYTES,
            completion_budget: KPIPE_MAX_PIPE_COMPLETION_BYTES
        }
    end

    to kpipe_make(kp031_capacity)
        give back kpipe_new(kp031_capacity)
    end

    to kpipe_new_with_fds(kp032_capacity, kp032_read_fd, kp032_write_fd)
        set kp032_pipe to kpipe_new(kp032_capacity)
        set kp032_rfd to kp032_read_fd
        if kp_is_valid_fd(kp032_rfd) is no then
            set kp032_rfd to 0
        end
        set kp032_wfd to kp032_write_fd
        if kp_is_valid_fd(kp032_wfd) is no then
            set kp032_wfd to 1
        end
        if kp032_wfd is kp032_rfd then
            if kp032_rfd is not 0 then
                set kp032_wfd to 0
            else
                set kp032_wfd to 1
            end
        end
        set kp032_pipe.read_fd to kp032_rfd
        set kp032_pipe.write_fd to kp032_wfd
        give back kp032_pipe
    end

    to kpipe_capacity(kp033_pipe)
        if is_record(kp033_pipe) is no then
            give back KPIPE_DEFAULT_CAPACITY
        end
        give back kp_clamp_capacity(kp033_pipe.capacity)
    end

    to kpipe_buffered(kp034_pipe)
        if is_record(kp034_pipe) is no then
            give back 0
        end
        give back kp_ring_count_safe(kp034_pipe.buffer)
    end

    to kpipe_free(kp035_pipe)
        if is_record(kp035_pipe) is no then
            give back 0
        end
        give back kpipe_ring_free(kp035_pipe.buffer)
    end

    to kpipe_is_empty(kp036_pipe)
        if is_record(kp036_pipe) is no then
            give back yes
        end
        give back kpipe_ring_is_empty(kp036_pipe.buffer)
    end

    to kpipe_is_full(kp037_pipe)
        if is_record(kp037_pipe) is no then
            give back no
        end
        give back kpipe_ring_is_full(kp037_pipe.buffer)
    end

    to kpipe_read_open(kp038_pipe)
        if is_record(kp038_pipe) is no then
            give back no
        end
        give back kp_safe_bool(kp038_pipe.read_open, no)
    end

    to kpipe_write_open(kp039_pipe)
        if is_record(kp039_pipe) is no then
            give back no
        end
        give back kp_safe_bool(kp039_pipe.write_open, no)
    end

    to kpipe_is_closed(kp040_pipe)
        if is_record(kp040_pipe) is no then
            give back yes
        end
        give back kp_safe_bool(kp040_pipe.closed, yes)
    end

    to kpipe_read_waiters(kp041_pipe)
        if is_record(kp041_pipe) is no then
            give back 0
        end
        give back kp_safe_list_len(kp041_pipe.read_waiters)
    end

    to kpipe_write_waiters(kp042_pipe)
        if is_record(kp042_pipe) is no then
            give back 0
        end
        give back kp_safe_list_len(kp042_pipe.write_waiters)
    end

    to kpipe_completion_count(kp043_pipe)
        if is_record(kp043_pipe) is no then
            give back 0
        end
        give back kp_safe_list_len(kp043_pipe.completions)
    end

    to kpipe_stats(kp044_pipe)
        set kp044_pipe to kpipe_copy(kp044_pipe)
        if is_record(kp044_pipe) is no then
            give back {
                capacity: KPIPE_DEFAULT_CAPACITY,
                buffered: 0,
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
                read_waiters: 0,
                write_waiters: 0,
                completions: 0,
                completions_dropped: 0,
                atomic_writes: 0,
                partial_writes: 0,
                sigpipe_pending: 0,
                high_water: 0,
                read_wraps: 0,
                write_wraps: 0
            }
        end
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
        if is_record(kp045_pipe) is no then
            give back no
        end
        if kp_safe_list_len(kp045_pipe.completions) >= KPIPE_MAX_COMPLETIONS then
            give back yes
        end
        give back no
    end

    to kp_pipe_add_completion_ready(kp045_pipe, kp045_completion)
        if is_record(kp045_pipe) is no then
            set kp045_pipe to kpipe_new(KPIPE_DEFAULT_CAPACITY)
            set kp045_pipe.completions_dropped to 1
            set kp045_pipe.last_reason to "bad_pipe"
            give back kp045_pipe
        end
        if is_record(kp045_completion) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "bad_completion"
            give back kp045_pipe
        end
        if is_list(kp045_pipe.completions) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "bad_pipe"
            give back kp045_pipe
        end
        if kp_is_valid_tid(kp045_completion.tid) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "bad_tid"
            give back kp045_pipe
        end
        set kp045_data to kp045_completion.data
        if kp045_data is nothing then
            set kp045_data to []
        end
        if is_list(kp045_data) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "bad_data"
            give back kp045_pipe
        end
        set kp045_normalized to kp_completion_normalize_core(kp045_completion, no, no)
        if is_record(kp045_normalized) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "bad_completion"
            give back kp045_pipe
        end
        if kp_tid_in_use(kp045_pipe, kp045_normalized.tid) is yes then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "duplicate_tid"
            give back kp045_pipe
        end
        if kp_completions_full(kp045_pipe) is yes then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "resource_limit"
            give back kp045_pipe
        end
        set kp045_data_len to length(kp045_data)
        if kp_pipe_completion_fits(kp045_pipe, kp045_data_len) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "resource_limit"
            give back kp045_pipe
        end
        if kp_bytes_valid_range(kp045_data, 0, kp045_data_len) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "bad_byte"
            give back kp045_pipe
        end
        if is_record(kp045_normalized) is no then
            set kp045_pipe.completions_dropped to kp_safe_saturating_add(kp045_pipe.completions_dropped, 1)
            set kp045_pipe.last_reason to "bad_completion"
            give back kp045_pipe
        end
        set kp045_normalized.data to kp_snapshot_list_copy(kp045_data)
        set kp045_normalized.bytes_ok to yes
        set kp045_normalized.kp_valid to yes
        set kp045_normalized.sealed to yes
        set kp045_pipe.completions to push(kp045_pipe.completions, kp045_normalized)
        give back kp045_pipe
    end

    to kpipe_add_completion(kp045_pipe, kp045_completion)
        if is_record(kp045_pipe) is no then
            give back kp_pipe_add_completion_ready(kp045_pipe, kp045_completion)
        end
        set kp045_copied to kpipe_copy(kp045_pipe)
        if is_record(kp045_copied) is no then
            give back nothing
        end
        give back kp_pipe_add_completion_ready(kp045_copied, kp045_completion)
    end

    to kp_service_waiter_valid(kp050w_waiter)
        if is_record(kp050w_waiter) is no then
            give back no
        end
        if kp_is_valid_tid(kp050w_waiter.tid) is no then
            give back no
        end
        set kp050w_data to kp050w_waiter.data
        if kp050w_data is nothing then
            set kp050w_data to []
        end
        if is_list(kp050w_data) is no then
            give back no
        end
        if length(kp050w_data) > KPIPE_MAX_WAITER_BYTES then
            give back no
        end
        set kp050w_offset to kp050w_waiter.offset
        if kp050w_offset is nothing then
            set kp050w_offset to 0
        end
        if kp_is_integer(kp050w_offset) is no then
            give back no
        end
        if kp050w_offset < 0 or kp050w_offset > length(kp050w_data) then
            give back no
        end
        set kp050w_written to kp050w_waiter.written
        if kp050w_written is nothing then
            set kp050w_written to kp050w_offset
        end
        if kp_is_integer(kp050w_written) is no then
            give back no
        end
        if kp050w_written is not kp050w_offset then
            give back no
        end
        set kp050w_count to kp050w_waiter.count
        if kp050w_count is nothing then
            set kp050w_count to 0
        end
        if kp_is_integer(kp050w_count) is no then
            give back no
        end
        if kp050w_count < 0 or kp050w_count > KPIPE_MAX_COUNT then
            give back no
        end
        set kp050w_seq to kp050w_waiter.seq
        if kp050w_seq is nothing then
            set kp050w_seq to 0
        end
        if kp_is_integer(kp050w_seq) is no then
            give back no
        end
        if kp050w_seq < 0 or kp050w_seq > KPIPE_MAX_SAFE_INTEGER then
            give back no
        end
        give back yes
    end

    to kp_pipe_counter_ok(kp050c_value)
        if kp_is_integer(kp050c_value) is no then
            give back no
        end
        if kp050c_value < 0 then
            give back no
        end
        give back yes
    end

    to kp_pipe_counters_valid(kp050c_pipe)
        if kp_pipe_counter_ok(kp050c_pipe.completions_dropped) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.reads) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.writes) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.bytes_read) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.bytes_written) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.eofs) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.epipes) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.blocked_reads) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.blocked_writes) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.woken_readers) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.woken_writers) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.atomic_writes) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.partial_writes) is no then
            give back no
        end
        if kp_pipe_counter_ok(kp050c_pipe.sigpipe_pending) is no then
            give back no
        end
        give back yes
    end

    to kp_pipe_runtime_valid(kp050v_pipe)
        if is_record(kp050v_pipe) is no then
            give back no
        end
        if is_list(kp050v_pipe.read_waiters) is no then
            give back no
        end
        if is_list(kp050v_pipe.write_waiters) is no then
            give back no
        end
        if is_list(kp050v_pipe.completions) is no then
            give back no
        end
        if kp_ring_core_valid(kp050v_pipe.buffer) is no then
            give back no
        end
        if kp_is_integer(kp050v_pipe.capacity) is no then
            give back no
        end
        if kp050v_pipe.capacity <= 0 or kp050v_pipe.capacity > KPIPE_MAX_CAPACITY then
            give back no
        end
        if kp050v_pipe.capacity is not kp050v_pipe.buffer.capacity then
            give back no
        end
        if kp_is_valid_fd(kp050v_pipe.read_fd) is no then
            give back no
        end
        if kp_is_valid_fd(kp050v_pipe.write_fd) is no then
            give back no
        end
        if kp050v_pipe.read_fd is kp050v_pipe.write_fd then
            give back no
        end
        if kp_is_bool(kp050v_pipe.read_open) is no then
            give back no
        end
        if kp_is_bool(kp050v_pipe.write_open) is no then
            give back no
        end
        if kp_is_bool(kp050v_pipe.closed) is no then
            give back no
        end
        if kp_is_integer(kp050v_pipe.queued_budget) is no then
            give back no
        end
        if kp050v_pipe.queued_budget < 0 or kp050v_pipe.queued_budget > KPIPE_MAX_PIPE_QUEUED_BYTES then
            give back no
        end
        if kp_is_integer(kp050v_pipe.completion_budget) is no then
            give back no
        end
        if kp050v_pipe.completion_budget < 0 or kp050v_pipe.completion_budget > KPIPE_MAX_PIPE_COMPLETION_BYTES then
            give back no
        end
        if kp_pipe_counters_valid(kp050v_pipe) is no then
            give back no
        end
        give back yes
    end

    to kp_service_readers_owned(kp050_pipe)
        if is_record(kp050_pipe) is no then
            give back kp050_pipe
        end
        if kp_pipe_runtime_valid(kp050_pipe) is no then
            set kp050_pipe.last_reason to "bad_pipe"
            give back kp050_pipe
        end
        set kp050_progress to yes
        while kp050_progress is yes and length(kp050_pipe.read_waiters) > 0 and kp050_pipe.buffer.count > 0
            set kp050_progress to no
            if kp_completions_full(kp050_pipe) is yes then
                set kp050_progress to no
            else
                set kp050_waiter to kp050_pipe.read_waiters[0]
                if kp_service_waiter_valid(kp050_waiter) is no then
                    set kp050_pipe.last_reason to "bad_pipe"
                    give back kp050_pipe
                end
                if kp_tid_conflicts_waiter(kp050_pipe, kp050_waiter.tid, READ_END, 0) is yes then
                    set kp050_progress to no
                else
                    set kp050_result to kpipe_ring_read(kp050_pipe.buffer, kp050_waiter.count)
                    set kp050_extra to 0
                    if kp050_result.ok is yes then
                        set kp050_extra to length(kp050_result.data)
                    end
                    if kp_pipe_completion_fits(kp050_pipe, kp050_extra) is no then
                        set kp050_progress to no
                    else
                        set kp050_after_waiters to kp_list_remove_at(kp050_pipe.read_waiters, 0)
                        set kp050_before_completions to kp_safe_list_len(kp050_pipe.completions)
                        set kp050_pipe.read_waiters to kp050_after_waiters
                        if kp050_result.ok is yes then
                            set kp050_pipe to kp_pipe_add_completion_ready(kp050_pipe, {
                                tid: kp050_waiter.tid,
                                kind: READ_END,
                                endpoint: READ_END,
                                seq: kp050_waiter.seq,
                                ok: yes,
                                data: kp050_result.data,
                                count: kp050_result.count,
                                written: 0,
                                remaining: kp050_result.remaining,
                                eof: no,
                                reason: "ok",
                                signal: 0
                            })
                        else
                            set kp050_pipe to kp_pipe_add_completion_ready(kp050_pipe, {
                                tid: kp050_waiter.tid,
                                kind: READ_END,
                                endpoint: READ_END,
                                seq: kp050_waiter.seq,
                                ok: no,
                                data: [],
                                count: 0,
                                written: 0,
                                remaining: kp050_pipe.buffer.count,
                                eof: no,
                                reason: kp050_result.reason,
                                signal: 0
                            })
                        end
                        if kp_safe_list_len(kp050_pipe.completions) > kp050_before_completions then
                            if kp050_result.ok is yes then
                                set kp050_pipe.buffer to kp050_result.ring
                                if kp050_result.count > 0 then
                                    set kp050_pipe.reads to kp_safe_saturating_add(kp050_pipe.reads, 1)
                                    set kp050_pipe.bytes_read to kp_safe_saturating_add(kp050_pipe.bytes_read, kp050_result.count)
                                end
                                set kp050_pipe.woken_readers to kp_safe_saturating_add(kp050_pipe.woken_readers, 1)
                                set kp050_pipe.last_reason to "ok"
                            else
                                set kp050_pipe.woken_readers to kp_safe_saturating_add(kp050_pipe.woken_readers, 1)
                                set kp050_pipe.last_reason to kp050_result.reason
                            end
                            set kp050_progress to yes
                        else
                            set kp050_pipe.read_waiters to chain([kp050_waiter], kp050_after_waiters)
                            set kp050_progress to no
                        end
                    end
                end
            end
        end
        give back kp050_pipe
    end

    to kpipe_service_readers(kp050_pipe)
        if is_record(kp050_pipe) is no then
            give back kp050_pipe
        end
        set kp050_pipe to kpipe_copy(kp050_pipe)
        give back kp_service_readers_owned(kp050_pipe)
    end

    to kp_service_writers_owned(kp051_pipe)
        if is_record(kp051_pipe) is no then
            give back kp051_pipe
        end
        if kp_pipe_runtime_valid(kp051_pipe) is no then
            set kp051_pipe.last_reason to "bad_pipe"
            give back kp051_pipe
        end
        if kp_safe_list_len(kp051_pipe.read_waiters) > 0 and kp_ring_count_safe(kp051_pipe.buffer) > 0 then
            set kp051_pipe to kp_service_readers_owned(kp051_pipe)
        end
        set kp051_progress to yes
        while kp051_progress is yes and length(kp051_pipe.write_waiters) > 0
            set kp051_progress to no
            if kp_completions_full(kp051_pipe) is no then
                set kp051_waiter to kp051_pipe.write_waiters[0]
                if kp_service_waiter_valid(kp051_waiter) is no then
                    set kp051_pipe.last_reason to "bad_pipe"
                    give back kp051_pipe
                end
                if kp_tid_conflicts_waiter(kp051_pipe, kp051_waiter.tid, WRITE_END, 0) is no then
                    set kp051_offset to kp_clamp_data_offset(kp051_waiter.data, kp051_waiter.offset)
                    if kp_is_integer(kp051_offset) is no then
                        set kp051_pipe.last_reason to "bad_pipe"
                        give back kp051_pipe
                    end
                    set kp051_total to length(kp051_waiter.data) - kp051_offset
                    set kp051_limit to KPIPE_BUF
                    set kp051_capacity to kp_ring_capacity_safe(kp051_pipe.buffer)
                    if kp051_capacity < kp051_limit then
                        set kp051_limit to kp051_capacity
                    end
                    if kp051_total is 0 then
                        if kp_pipe_completion_fits(kp051_pipe, length(kp051_waiter.data)) is yes then
                            set kp051_old_reason to kp051_pipe.last_reason
                            set kp051_old_dropped to kp051_pipe.completions_dropped
                            set kp051_after_waiters to kp_list_remove_at(kp051_pipe.write_waiters, 0)
                            set kp051_before_completions to kp_safe_list_len(kp051_pipe.completions)
                            set kp051_pipe.write_waiters to kp051_after_waiters
                            set kp051_pipe to kp_pipe_add_completion_ready(kp051_pipe, {
                                tid: kp051_waiter.tid,
                                kind: WRITE_END,
                                endpoint: WRITE_END,
                                seq: kp051_waiter.seq,
                                ok: yes,
                                data: kp051_waiter.data,
                                count: length(kp051_waiter.data),
                                written: kp051_waiter.written,
                                remaining: 0,
                                eof: no,
                                reason: "ok",
                                signal: 0
                            })
                            if kp_safe_list_len(kp051_pipe.completions) > kp051_before_completions then
                                set kp051_pipe.woken_writers to kp_safe_saturating_add(kp051_pipe.woken_writers, 1)
                                set kp051_progress to yes
                            else
                                set kp051_pipe.write_waiters to chain([kp051_waiter], kp051_after_waiters)
                                set kp051_pipe.last_reason to kp051_old_reason
                                set kp051_pipe.completions_dropped to kp051_old_dropped
                            end
                        end
                    else if kp051_total <= kp051_limit and kp051_total > kpipe_ring_free(kp051_pipe.buffer) then
                        set kp051_progress to no
                    else if kpipe_ring_free(kp051_pipe.buffer) <= 0 then
                        set kp051_progress to no
                    else
                        set kp051_result to kp_ring_write_at(kp051_pipe.buffer, kp051_waiter.data, kp051_offset)
                        if kp051_result.reason is "bad_byte" then
                            set kp051_bad_completion to kp_waiter_bad_byte_completion(kp051_waiter, WRITE_END)
                            if kp_pipe_completion_fits(kp051_pipe, length(kp051_bad_completion.data)) is yes then
                                set kp051_old_buffer to kp051_pipe.buffer
                                set kp051_old_waiters to kp051_pipe.write_waiters
                                set kp051_old_writes to kp051_pipe.writes
                                set kp051_old_bytes_written to kp051_pipe.bytes_written
                                set kp051_old_partial_writes to kp051_pipe.partial_writes
                                set kp051_old_woken_writers to kp051_pipe.woken_writers
                                set kp051_old_reason to kp051_pipe.last_reason
                                set kp051_old_dropped to kp051_pipe.completions_dropped
                                set kp051_after_waiters to kp_list_remove_at(kp051_pipe.write_waiters, 0)
                                set kp051_before_completions to kp_safe_list_len(kp051_pipe.completions)
                                set kp051_pipe.write_waiters to kp051_after_waiters
                                set kp051_pipe.buffer to kp051_result.ring
                                set kp051_pipe to kp_pipe_add_completion_ready(kp051_pipe, kp051_bad_completion)
                                if kp_safe_list_len(kp051_pipe.completions) > kp051_before_completions then
                                    set kp051_pipe.woken_writers to kp_safe_saturating_add(kp051_pipe.woken_writers, 1)
                                    set kp051_pipe.last_reason to "bad_byte"
                                    set kp051_progress to yes
                                else
                                    set kp051_pipe.buffer to kp051_old_buffer
                                    set kp051_pipe.write_waiters to kp051_old_waiters
                                    set kp051_pipe.writes to kp051_old_writes
                                    set kp051_pipe.bytes_written to kp051_old_bytes_written
                                    set kp051_pipe.partial_writes to kp051_old_partial_writes
                                    set kp051_pipe.woken_writers to kp051_old_woken_writers
                                    set kp051_pipe.last_reason to kp051_old_reason
                                    set kp051_pipe.completions_dropped to kp051_old_dropped
                                end
                            end
                        else if kp051_result.remaining is 0 then
                            if kp_pipe_completion_fits(kp051_pipe, length(kp051_waiter.data)) is yes then
                                set kp051_old_buffer to kp051_pipe.buffer
                                set kp051_old_waiters to kp051_pipe.write_waiters
                                set kp051_old_writes to kp051_pipe.writes
                                set kp051_old_bytes_written to kp051_pipe.bytes_written
                                set kp051_old_partial_writes to kp051_pipe.partial_writes
                                set kp051_old_woken_writers to kp051_pipe.woken_writers
                                set kp051_old_reason to kp051_pipe.last_reason
                                set kp051_old_dropped to kp051_pipe.completions_dropped
                                set kp051_after_waiters to kp_list_remove_at(kp051_pipe.write_waiters, 0)
                                set kp051_before_completions to kp_safe_list_len(kp051_pipe.completions)
                                set kp051_pipe.write_waiters to kp051_after_waiters
                                set kp051_pipe.buffer to kp051_result.ring
                                if kp051_result.written > 0 then
                                    set kp051_pipe.writes to kp_safe_saturating_add(kp051_pipe.writes, 1)
                                    set kp051_pipe.bytes_written to kp_safe_saturating_add(kp051_pipe.bytes_written, kp051_result.written)
                                    if kp051_waiter.written is 0 and kp051_waiter.offset is 0 then
                                        set kp051_pipe.partial_writes to kp_safe_saturating_add(kp051_pipe.partial_writes, 1)
                                    end
                                end
                                set kp051_pipe.woken_writers to kp_safe_saturating_add(kp051_pipe.woken_writers, 1)
                                set kp051_pipe.last_reason to "ok"
                                set kp051_pipe to kp_pipe_add_completion_ready(kp051_pipe, {
                                    tid: kp051_waiter.tid,
                                    kind: WRITE_END,
                                    endpoint: WRITE_END,
                                    seq: kp051_waiter.seq,
                                    ok: yes,
                                    data: kp051_waiter.data,
                                    count: length(kp051_waiter.data),
                                    written: kp_safe_saturating_add(kp051_waiter.written, kp051_result.written),
                                    remaining: 0,
                                    eof: no,
                                    reason: "ok",
                                    signal: 0
                                })
                                if kp_safe_list_len(kp051_pipe.completions) > kp051_before_completions then
                                    set kp051_progress to yes
                                else
                                    set kp051_pipe.buffer to kp051_old_buffer
                                    set kp051_pipe.write_waiters to kp051_old_waiters
                                    set kp051_pipe.writes to kp051_old_writes
                                    set kp051_pipe.bytes_written to kp051_old_bytes_written
                                    set kp051_pipe.partial_writes to kp051_old_partial_writes
                                    set kp051_pipe.woken_writers to kp051_old_woken_writers
                                    set kp051_pipe.last_reason to kp051_old_reason
                                    set kp051_pipe.completions_dropped to kp051_old_dropped
                                end
                            end
                        else
                            set kp051_pipe.buffer to kp051_result.ring
                            if kp051_result.written > 0 then
                                set kp051_pipe.writes to kp_safe_saturating_add(kp051_pipe.writes, 1)
                                set kp051_pipe.bytes_written to kp_safe_saturating_add(kp051_pipe.bytes_written, kp051_result.written)
                                if kp051_waiter.written is 0 and kp051_waiter.offset is 0 then
                                    set kp051_pipe.partial_writes to kp_safe_saturating_add(kp051_pipe.partial_writes, 1)
                                end
                            end
                            set kp051_waiter.written to kp_safe_saturating_add(kp051_waiter.written, kp051_result.written)
                            set kp051_waiter.offset to kp051_offset + kp051_result.written
                            set kp051_pipe.write_waiters to kp_list_set(kp051_pipe.write_waiters, 0, kp051_waiter)
                        end
                    end
                end
            end
        end
        set kp051_pipe to kp_service_readers_owned(kp051_pipe)
        give back kp051_pipe
    end

    to kpipe_service_writers(kp051_pipe)
        if is_record(kp051_pipe) is no then
            give back kp051_pipe
        end
        set kp051_pipe to kpipe_copy(kp051_pipe)
        give back kp_service_writers_owned(kp051_pipe)
    end

    to kp_service_closed_owned(kp049_pipe)
        if is_record(kp049_pipe) is no then
            give back kp049_pipe
        end
        if kp_pipe_runtime_valid(kp049_pipe) is no then
            set kp049_pipe.last_reason to "bad_pipe"
            give back kp049_pipe
        end
        if kp049_pipe.write_open is no then
            set kp049_progress to yes
            while kp049_progress is yes and length(kp049_pipe.write_waiters) > 0
                set kp049_progress to no
                if kp_completions_full(kp049_pipe) is no then
                    set kp049_closing_writer to kp049_pipe.write_waiters[0]
                    if kp_service_waiter_valid(kp049_closing_writer) is no then
                        set kp049_pipe.last_reason to "bad_pipe"
                        give back kp049_pipe
                    end
                    if kp_tid_conflicts_waiter(kp049_pipe, kp049_closing_writer.tid, WRITE_END, 0) is no then
                        set kp049_data to kp049_closing_writer.data
                        if is_list(kp049_data) is no then
                            set kp049_data to []
                        end
                        if kp_bytes_valid(kp049_data) is no then
                            set kp049_pipe.last_reason to "bad_pipe"
                            give back kp049_pipe
                        end
                        set kp049_data_len to length(kp049_data)
                        set kp049_written to kp049_closing_writer.written
                        if kp049_written is nothing then
                            set kp049_written to kp049_closing_writer.offset
                        end
                        if kp049_written is nothing then
                            set kp049_written to 0
                        end
                        if kp_is_integer(kp049_written) is no or kp049_written < 0 or kp049_written > kp049_data_len then
                            set kp049_pipe.last_reason to "bad_pipe"
                            give back kp049_pipe
                        end
                        set kp049_remaining to kp049_data_len - kp049_written
                        if kp_pipe_completion_fits(kp049_pipe, kp049_data_len) is yes then
                            set kp049_after to kp_list_remove_at(kp049_pipe.write_waiters, 0)
                            set kp049_before to kp_safe_list_len(kp049_pipe.completions)
                            set kp049_pipe.write_waiters to kp049_after
                            set kp049_pipe to kp_pipe_add_completion_ready(kp049_pipe, {
                                tid: kp049_closing_writer.tid,
                                kind: WRITE_END,
                                endpoint: WRITE_END,
                                seq: kp049_closing_writer.seq,
                                ok: no,
                                data: kp049_data,
                                count: kp049_data_len,
                                written: kp049_written,
                                remaining: kp049_remaining,
                                eof: no,
                                reason: "bad_fd",
                                signal: 0
                            })
                            if kp_safe_list_len(kp049_pipe.completions) > kp049_before then
                                set kp049_progress to yes
                            else
                                set kp049_pipe.write_waiters to chain([kp049_closing_writer], kp049_after)
                            end
                        end
                    end
                end
            end
        else if kp049_pipe.read_open is no then
            set kp049_progress to yes
            while kp049_progress is yes and length(kp049_pipe.write_waiters) > 0
                set kp049_progress to no
                if kp_completions_full(kp049_pipe) is no then
                    set kp049_writer to kp049_pipe.write_waiters[0]
                    if kp_service_waiter_valid(kp049_writer) is no then
                        set kp049_pipe.last_reason to "bad_pipe"
                        give back kp049_pipe
                    end
                    if kp_tid_conflicts_waiter(kp049_pipe, kp049_writer.tid, WRITE_END, 0) is no then
                        set kp049_data to kp049_writer.data
                        if is_list(kp049_data) is no then
                            set kp049_data to []
                        end
                        if kp_bytes_valid(kp049_data) is no then
                            set kp049_pipe.last_reason to "bad_pipe"
                            give back kp049_pipe
                        end
                        set kp049_data_len to length(kp049_data)
                        set kp049_written to kp049_writer.written
                        if kp049_written is nothing then
                            set kp049_written to kp049_writer.offset
                        end
                        if kp049_written is nothing then
                            set kp049_written to 0
                        end
                        if kp_is_integer(kp049_written) is no or kp049_written < 0 or kp049_written > kp049_data_len then
                            set kp049_pipe.last_reason to "bad_pipe"
                            give back kp049_pipe
                        end
                        set kp049_remaining to kp049_data_len - kp049_written
                        if kp_pipe_completion_fits(kp049_pipe, kp049_data_len) is yes then
                            set kp049_after to kp_list_remove_at(kp049_pipe.write_waiters, 0)
                            set kp049_before to kp_safe_list_len(kp049_pipe.completions)
                            set kp049_pipe.write_waiters to kp049_after
                            set kp049_pipe to kp_pipe_add_completion_ready(kp049_pipe, {
                                tid: kp049_writer.tid,
                                kind: WRITE_END,
                                endpoint: WRITE_END,
                                seq: kp049_writer.seq,
                                ok: no,
                                data: kp049_data,
                                count: kp049_data_len,
                                written: kp049_written,
                                remaining: kp049_remaining,
                                eof: no,
                                reason: "broken_pipe",
                                signal: SIGPIPE
                            })
                            if kp_safe_list_len(kp049_pipe.completions) > kp049_before then
                                set kp049_pipe.epipes to kp_safe_saturating_add(kp049_pipe.epipes, 1)
                                set kp049_pipe.sigpipe_pending to kp_safe_saturating_add(kp049_pipe.sigpipe_pending, 1)
                                set kp049_progress to yes
                            else
                                set kp049_pipe.write_waiters to chain([kp049_writer], kp049_after)
                            end
                        end
                    end
                end
            end
        end
        if kp049_pipe.read_open is no then
            set kp049_progress to yes
            while kp049_progress is yes and length(kp049_pipe.read_waiters) > 0
                set kp049_progress to no
                if kp_completions_full(kp049_pipe) is no then
                    set kp049_reader to kp049_pipe.read_waiters[0]
                    if kp_service_waiter_valid(kp049_reader) is no then
                        set kp049_pipe.last_reason to "bad_pipe"
                        give back kp049_pipe
                    end
                    if kp_tid_conflicts_waiter(kp049_pipe, kp049_reader.tid, READ_END, 0) is no then
                        if kp_pipe_completion_fits(kp049_pipe, 0) is yes then
                            set kp049_after to kp_list_remove_at(kp049_pipe.read_waiters, 0)
                            set kp049_before to kp_safe_list_len(kp049_pipe.completions)
                            set kp049_pipe.read_waiters to kp049_after
                            set kp049_pipe to kp_pipe_add_completion_ready(kp049_pipe, {
                                tid: kp049_reader.tid,
                                kind: READ_END,
                                endpoint: READ_END,
                                seq: kp049_reader.seq,
                                ok: no,
                                data: [],
                                count: 0,
                                written: 0,
                                remaining: 0,
                                eof: no,
                                reason: "bad_fd",
                                signal: 0
                            })
                            if kp_safe_list_len(kp049_pipe.completions) > kp049_before then
                                set kp049_progress to yes
                            else
                                set kp049_pipe.read_waiters to chain([kp049_reader], kp049_after)
                            end
                        end
                    end
                end
            end
        else if kp049_pipe.write_open is no then
            set kp049_pipe to kp_service_readers_owned(kp049_pipe)
            set kp049_progress to yes
            while kp049_progress is yes and length(kp049_pipe.read_waiters) > 0
                set kp049_progress to no
                if kp_completions_full(kp049_pipe) is no then
                    set kp049_waiter to kp049_pipe.read_waiters[0]
                    if kp_service_waiter_valid(kp049_waiter) is no then
                        set kp049_pipe.last_reason to "bad_pipe"
                        give back kp049_pipe
                    end
                    if kp_tid_conflicts_waiter(kp049_pipe, kp049_waiter.tid, READ_END, 0) is no then
                        if kp_pipe_completion_fits(kp049_pipe, 0) is yes then
                            set kp049_after to kp_list_remove_at(kp049_pipe.read_waiters, 0)
                            set kp049_before to kp_safe_list_len(kp049_pipe.completions)
                            set kp049_pipe.read_waiters to kp049_after
                            set kp049_pipe to kp_pipe_add_completion_ready(kp049_pipe, {
                                tid: kp049_waiter.tid,
                                kind: READ_END,
                                endpoint: READ_END,
                                seq: kp049_waiter.seq,
                                ok: yes,
                                data: [],
                                count: 0,
                                written: 0,
                                remaining: 0,
                                eof: yes,
                                reason: "eof",
                                signal: 0
                            })
                            if kp_safe_list_len(kp049_pipe.completions) > kp049_before then
                                set kp049_pipe.eofs to kp_safe_saturating_add(kp049_pipe.eofs, 1)
                                set kp049_pipe.woken_readers to kp_safe_saturating_add(kp049_pipe.woken_readers, 1)
                                set kp049_progress to yes
                            else
                                set kp049_pipe.read_waiters to chain([kp049_waiter], kp049_after)
                            end
                        end
                    end
                end
            end
        end
        give back kp049_pipe
    end

    to kpipe_service_closed(kp049_pipe)
        if is_record(kp049_pipe) is no then
            give back kp049_pipe
        end
        set kp049_pipe to kpipe_copy(kp049_pipe)
        give back kp_service_closed_owned(kp049_pipe)
    end

    to kp_service_pending_owned(kp049b_pipe)
        if is_record(kp049b_pipe) is no then
            give back kp049b_pipe
        end
        if kp_pipe_runtime_valid(kp049b_pipe) is no then
            set kp049b_pipe.last_reason to "bad_pipe"
            give back kp049b_pipe
        end
        set kp049b_has_read to no
        if is_list(kp049b_pipe.read_waiters) is yes then
            if length(kp049b_pipe.read_waiters) > 0 then
                set kp049b_has_read to yes
            end
        end
        set kp049b_has_write to no
        if is_list(kp049b_pipe.write_waiters) is yes then
            if length(kp049b_pipe.write_waiters) > 0 then
                set kp049b_has_write to yes
            end
        end
        if kp049b_has_read is no and kp049b_has_write is no then
            give back kp049b_pipe
        end
        if kp049b_pipe.read_open is yes and kp049b_pipe.write_open is yes then
            if kp049b_has_read is yes and kp_ring_count_safe(kp049b_pipe.buffer) > 0 then
                set kp049b_pipe to kp_service_readers_owned(kp049b_pipe)
            end
            if kp049b_has_write is yes then
                set kp049b_pipe to kp_service_writers_owned(kp049b_pipe)
            end
        else
            set kp049b_pipe to kp_service_closed_owned(kp049b_pipe)
        end
        give back kp049b_pipe
    end

    to kpipe_service_pending(kp049b_pipe)
        if is_record(kp049b_pipe) is no then
            give back kp049b_pipe
        end
        set kp049b_has_read to no
        if is_list(kp049b_pipe.read_waiters) is yes then
            if length(kp049b_pipe.read_waiters) > 0 then
                set kp049b_has_read to yes
            end
        end
        set kp049b_has_write to no
        if is_list(kp049b_pipe.write_waiters) is yes then
            if length(kp049b_pipe.write_waiters) > 0 then
                set kp049b_has_write to yes
            end
        end
        if kp049b_has_read is no and kp049b_has_write is no then
            give back kp049b_pipe
        end
        if kp049b_pipe.read_open is yes and kp049b_pipe.write_open is yes then
            if kp049b_has_read is yes and kp_ring_count_safe(kp049b_pipe.buffer) > 0 then
                set kp049b_pipe to kpipe_service_readers(kp049b_pipe)
            end
            if kp049b_has_write is yes then
                set kp049b_pipe to kpipe_service_writers(kp049b_pipe)
            end
        else
            set kp049b_pipe to kpipe_service_closed(kp049b_pipe)
        end
        give back kp049b_pipe
    end

    to kp_pipe_write_owned(kp052_pipe, kp052_data)
        if is_record(kp052_pipe) is no then
            set kp052_bad to kpipe_new(KPIPE_DEFAULT_CAPACITY)
            set kp052_bad.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp052_bad,
                written: 0,
                remaining: kp_data_len(kp052_data),
                reason: "bad_pipe",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        if kp_pipe_runtime_valid(kp052_pipe) is no then
            set kp052_pipe.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: kp_data_len(kp052_data),
                reason: "bad_pipe",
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
            set kp052_pipe.epipes to kp_safe_saturating_add(kp052_pipe.epipes, 1)
            set kp052_pipe.sigpipe_pending to kp_safe_saturating_add(kp052_pipe.sigpipe_pending, 1)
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
        set kp052_pipe.capacity to kp_ring_capacity_safe(kp052_pipe.buffer)
        set kp052_limit to KPIPE_BUF
        if kp052_pipe.capacity < kp052_limit then
            set kp052_limit to kp052_pipe.capacity
        end
        if kp052_total > KPIPE_MAX_WAITER_BYTES then
            set kp052_pipe.last_reason to "resource_limit"
            give back {
                ok: no,
                pipe: kp052_pipe,
                written: 0,
                remaining: kp052_total,
                reason: "resource_limit",
                eof: no,
                blocked: no,
                signal: 0
            }
        end
        if kp_bytes_valid_range(kp052_data, 0, kp052_total) is no then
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
        if kp052_total > 0 and length(kp052_pipe.write_waiters) > 0 then
            if kpipe_ring_free(kp052_pipe.buffer) > 0 then
                set kp052_pipe to kp_service_writers_owned(kp052_pipe)
            end
            if length(kp052_pipe.write_waiters) > 0 then
                set kp052_pipe.blocked_writes to kp_safe_saturating_add(kp052_pipe.blocked_writes, 1)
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
        end
        set kp052_free to kpipe_ring_free(kp052_pipe.buffer)
        if kp052_total <= kp052_limit and kp052_total > kpipe_ring_free(kp052_pipe.buffer) then
            set kp052_pipe.blocked_writes to kp_safe_saturating_add(kp052_pipe.blocked_writes, 1)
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
            set kp052_pipe.writes to kp_safe_saturating_add(kp052_pipe.writes, 1)
        end
        set kp052_pipe.bytes_written to kp_safe_saturating_add(kp052_pipe.bytes_written, kp052_result.written)
        if kp052_result.written > 0 then
            if kp052_total <= kp052_limit then
                if kp052_result.written < kp052_total then
                    set kp052_pipe.partial_writes to kp_safe_saturating_add(kp052_pipe.partial_writes, 1)
                else
                    set kp052_pipe.atomic_writes to kp_safe_saturating_add(kp052_pipe.atomic_writes, 1)
                end
            else if kp052_result.written < kp052_total then
                set kp052_pipe.partial_writes to kp_safe_saturating_add(kp052_pipe.partial_writes, 1)
            end
        end
        set kp052_pipe to kp_service_readers_owned(kp052_pipe)
        if kp052_result.written is 0 and kp052_total > 0 then
            set kp052_pipe.blocked_writes to kp_safe_saturating_add(kp052_pipe.blocked_writes, 1)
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

    to kpipe_write(kp052_pipe, kp052_data)
        set kp052_pipe to kpipe_copy(kp052_pipe)
        give back kp_pipe_write_owned(kp052_pipe, kp052_data)
    end

    to kpipe_write_nonblock(kp053_pipe, kp053_data)
        give back kpipe_write(kp053_pipe, kp053_data)
    end

    to kp_pipe_read_owned(kp054_pipe, kp054_count)
        set kp054_want to kp_ensure_count(kp054_count)
        if is_record(kp054_pipe) is no then
            set kp054_bad to kpipe_new(KPIPE_DEFAULT_CAPACITY)
            set kp054_bad.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp054_bad,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_pipe",
                eof: no,
                blocked: no
            }
        end
        if kp_pipe_runtime_valid(kp054_pipe) is no then
            set kp054_pipe.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp054_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_pipe",
                eof: no,
                blocked: no
            }
        end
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
        if kp_is_integer(kp054_count) is no then
            set kp054_pipe.last_reason to "bad_count"
            give back {
                ok: no,
                pipe: kp054_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_count",
                eof: no,
                blocked: no
            }
        end
        if kp054_count < 0 then
            set kp054_pipe.last_reason to "bad_count"
            give back {
                ok: no,
                pipe: kp054_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_count",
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
        if length(kp054_pipe.read_waiters) > 0 then
            if kp054_pipe.buffer.count > 0 then
                set kp054_pipe to kp_service_readers_owned(kp054_pipe)
            end
            if length(kp054_pipe.read_waiters) > 0 then
                set kp054_pipe.blocked_reads to kp_safe_saturating_add(kp054_pipe.blocked_reads, 1)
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
        end
        if kp054_pipe.buffer.count > 0 then
            set kp054_result to kpipe_ring_read(kp054_pipe.buffer, kp054_want)
            if kp054_result.ok is no then
                set kp054_pipe.last_reason to kp054_result.reason
                give back {
                    ok: no,
                    pipe: kp054_pipe,
                    data: [],
                    count: 0,
                    remaining: kp054_pipe.buffer.count,
                    reason: kp054_result.reason,
                    eof: no,
                    blocked: no
                }
            end
            set kp054_pipe.buffer to kp054_result.ring
            set kp054_pipe.reads to kp_safe_saturating_add(kp054_pipe.reads, 1)
            set kp054_pipe.bytes_read to kp_safe_saturating_add(kp054_pipe.bytes_read, kp054_result.count)
            set kp054_pipe.last_reason to "ok"
            set kp054_pipe to kp_service_writers_owned(kp054_pipe)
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
            set kp054_pipe.eofs to kp_safe_saturating_add(kp054_pipe.eofs, 1)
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
        set kp054_pipe.blocked_reads to kp_safe_saturating_add(kp054_pipe.blocked_reads, 1)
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

    to kpipe_read(kp054_pipe, kp054_count)
        set kp054_pipe to kpipe_copy(kp054_pipe)
        give back kp_pipe_read_owned(kp054_pipe, kp054_count)
    end

    to kpipe_read_nonblock(kp055_pipe, kp055_count)
        give back kpipe_read(kp055_pipe, kp055_count)
    end

    to kp_pipe_read_block_owned(kp056_pipe, kp056_count, kp056_tid)
        if is_record(kp056_pipe) is no then
            set kp056_bad to kpipe_new(KPIPE_DEFAULT_CAPACITY)
            set kp056_bad.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp056_bad,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_pipe",
                eof: no,
                blocked: no,
                tid: kp056_tid
            }
        end
        if kp_pipe_runtime_valid(kp056_pipe) is no then
            set kp056_pipe.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp056_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_pipe",
                eof: no,
                blocked: no,
                tid: kp056_tid
            }
        end
        if kp_is_valid_tid(kp056_tid) is no then
            set kp056_pipe.last_reason to "bad_tid"
            give back {
                ok: no,
                pipe: kp056_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_tid",
                eof: no,
                blocked: no,
                tid: kp056_tid
            }
        end
        if kp_tid_in_use(kp056_pipe, kp056_tid) is yes then
            set kp056_pipe.last_reason to "duplicate_tid"
            give back {
                ok: no,
                pipe: kp056_pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "duplicate_tid",
                eof: no,
                blocked: no,
                tid: kp056_tid
            }
        end
        set kp056_prior_blocked to 0
        if is_record(kp056_pipe) is yes then
            set kp056_prior_blocked to kp_safe_nonneg(kp056_pipe.blocked_reads, 0)
        end
        set kp056_result to kp_pipe_read_owned(kp056_pipe, kp056_count)
        set kp056_pipe to kp056_result.pipe
        if kp056_result.blocked is yes then
            if length(kp056_pipe.read_waiters) >= KPIPE_MAX_WAITERS then
                set kp056_pipe.blocked_reads to kp056_prior_blocked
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
            set kp056_seq to kp_seq_next(kp056_pipe)
            if kp056_seq is nothing then
                set kp056_pipe.blocked_reads to kp056_prior_blocked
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
            set kp056_pipe.next_seq to kp056_seq + 1
            set kp056_pipe.read_waiters to push(kp056_pipe.read_waiters, {
                tid: kp056_tid,
                count: kp_ensure_count(kp056_count),
                seq: kp056_seq,
                data: [],
                written: 0,
                offset: 0,
                bytes_ok: yes,
                kp_valid: yes
            })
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
                tid: kp056_tid,
                seq: kp056_seq
            }
        end
        set kp056_result.tid to kp056_tid
        give back kp056_result
    end

    to kpipe_read_block(kp056_pipe, kp056_count, kp056_tid)
        if is_record(kp056_pipe) is yes then
            set kp056_pipe to kpipe_copy(kp056_pipe)
        end
        give back kp_pipe_read_block_owned(kp056_pipe, kp056_count, kp056_tid)
    end

    to kp_pipe_write_block_owned(kp057_pipe, kp057_data, kp057_tid)
        if is_record(kp057_pipe) is no then
            set kp057_bad to kpipe_new(KPIPE_DEFAULT_CAPACITY)
            set kp057_bad.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp057_bad,
                written: 0,
                remaining: kp_data_len(kp057_data),
                reason: "bad_pipe",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        if kp_pipe_runtime_valid(kp057_pipe) is no then
            set kp057_pipe.last_reason to "bad_pipe"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp_data_len(kp057_data),
                reason: "bad_pipe",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        if kp_is_valid_tid(kp057_tid) is no then
            set kp057_pipe.last_reason to "bad_tid"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp_data_len(kp057_data),
                reason: "bad_tid",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        if kp_tid_in_use(kp057_pipe, kp057_tid) is yes then
            set kp057_pipe.last_reason to "duplicate_tid"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp_data_len(kp057_data),
                reason: "duplicate_tid",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        if kp057_pipe.write_open is no then
            set kp057_pipe.last_reason to "bad_fd"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp_data_len(kp057_data),
                reason: "bad_fd",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        if kp057_pipe.read_open is no then
            set kp057_pipe.epipes to kp_safe_saturating_add(kp057_pipe.epipes, 1)
            set kp057_pipe.sigpipe_pending to kp_safe_saturating_add(kp057_pipe.sigpipe_pending, 1)
            set kp057_pipe.last_reason to "broken_pipe"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp_data_len(kp057_data),
                reason: "broken_pipe",
                eof: no,
                blocked: no,
                signal: SIGPIPE,
                tid: kp057_tid
            }
        end
        if is_list(kp057_data) is no then
            set kp057_pipe.last_reason to "bad_data"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp_data_len(kp057_data),
                reason: "bad_data",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        set kp057_data_len to kp_data_len(kp057_data)
        if kp057_data_len > KPIPE_MAX_WAITER_BYTES then
            set kp057_pipe.last_reason to "resource_limit"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp057_data_len,
                reason: "resource_limit",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        set kp057_pre_free to kpipe_ring_free(kp057_pipe.buffer)
        set kp057_pre_waiters to kp_safe_list_len(kp057_pipe.write_waiters)
        set kp057_will_not_finish to no
        if kp057_data_len > kp057_pre_free then
            set kp057_will_not_finish to yes
        end
        if kp057_data_len > 0 and kp057_pre_waiters > 0 then
            set kp057_will_not_finish to yes
        end
        if kp057_will_not_finish is yes then
            set kp057_pre_over to no
            if kp057_pre_waiters >= KPIPE_MAX_WAITERS then
                set kp057_pre_over to yes
            end
            if kp057_data_len > KPIPE_MAX_WAITER_BYTES then
                set kp057_pre_over to yes
            end
            if kp_pipe_queued_bytes(kp057_pipe) + kp057_data_len > kp_pipe_queued_limit(kp057_pipe) then
                set kp057_pre_over to yes
            end
            if kp057_pre_over is yes then
                set kp057_pipe.last_reason to "resource_limit"
                give back {
                    ok: no,
                    pipe: kp057_pipe,
                    written: 0,
                    remaining: kp057_data_len,
                    reason: "resource_limit",
                    eof: no,
                    blocked: no,
                    signal: 0,
                    tid: kp057_tid
                }
            end
        end
        if kp_bytes_valid_range(kp057_data, 0, kp057_data_len) is no then
            set kp057_pipe.last_reason to "bad_byte"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp057_data_len,
                reason: "bad_byte",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        set kp057_original to kpipe_copy(kp057_pipe)
        if is_record(kp057_original) is no then
            set kp057_pipe.last_reason to "resource_limit"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: 0,
                remaining: kp057_data_len,
                reason: "resource_limit",
                eof: no,
                blocked: no,
                signal: 0,
                tid: kp057_tid
            }
        end
        set kp057_result to kp_pipe_write_owned(kp057_pipe, kp057_data)
        set kp057_pipe to kp057_result.pipe
        if kp057_result.blocked is yes or kp057_result.reason is "partial" then
            set kp057_data_len to kp_data_len(kp057_data)
            set kp057_queued_before to kp_pipe_queued_bytes(kp057_pipe)
            set kp057_over_budget to no
            if length(kp057_pipe.write_waiters) >= KPIPE_MAX_WAITERS then
                set kp057_over_budget to yes
            end
            if kp057_data_len > KPIPE_MAX_WAITER_BYTES then
                set kp057_over_budget to yes
            end
            if kp057_queued_before + kp057_data_len > kp_pipe_queued_limit(kp057_pipe) then
                set kp057_over_budget to yes
            end
            if kp057_over_budget is yes then
                set kp057_original.last_reason to "resource_limit"
                give back {
                    ok: no,
                    pipe: kp057_original,
                    written: 0,
                    remaining: kp057_data_len,
                    reason: "resource_limit",
                    eof: no,
                    blocked: no,
                    signal: 0,
                    tid: kp057_tid
                }
            end
            set kp057_initial to kp057_result.written
            if kp057_result.blocked is yes then
                set kp057_initial to 0
            else
                set kp057_pipe.blocked_writes to kp_safe_saturating_add(kp057_pipe.blocked_writes, 1)
            end
            set kp057_seq to kp_seq_next(kp057_pipe)
            if kp057_seq is nothing then
                set kp057_original.last_reason to "resource_limit"
                give back {
                    ok: no,
                    pipe: kp057_original,
                    written: 0,
                    remaining: kp057_data_len,
                    reason: "resource_limit",
                    eof: no,
                    blocked: no,
                    signal: 0,
                    tid: kp057_tid
                }
            end
            set kp057_pipe.next_seq to kp057_seq + 1
            set kp057_pipe.write_waiters to push(kp057_pipe.write_waiters, {
                tid: kp057_tid,
                count: 0,
                data: kp057_data,
                written: kp057_initial,
                offset: kp057_initial,
                seq: kp057_seq
            })
            set kp057_pipe.last_reason to "would_block"
            give back {
                ok: no,
                pipe: kp057_pipe,
                written: kp057_initial,
                remaining: kp057_result.remaining,
                reason: "would_block",
                eof: no,
                blocked: yes,
                signal: 0,
                tid: kp057_tid,
                seq: kp057_seq
            }
        end
        set kp057_result.tid to kp057_tid
        give back kp057_result
    end

    to kpipe_write_block(kp057_pipe, kp057_data, kp057_tid)
        if is_record(kp057_pipe) is yes then
            set kp057_pipe to kpipe_copy(kp057_pipe)
        end
        give back kp_pipe_write_block_owned(kp057_pipe, kp057_data, kp057_tid)
    end

    to kpipe_take_completion_ready(kp058_pipe, kp058_tid, kp058_endpoint, kp058_seq)
        if is_record(kp058_pipe) is no then
            give back {
                ok: no,
                pipe: kp058_pipe,
                completion: nothing,
                reason: "bad_pipe"
            }
        end
        if kp_is_valid_tid(kp058_tid) is no then
            give back {
                ok: no,
                pipe: kp058_pipe,
                completion: nothing,
                reason: "no_result"
            }
        end
        if is_list(kp058_pipe.completions) is no then
            give back {
                ok: no,
                pipe: kp058_pipe,
                completion: nothing,
                reason: "no_result"
            }
        end
        set kp058_found to -1
        set kp058_selected to nothing
        set kp058_i to 0
        while kp058_i < length(kp058_pipe.completions) and kp058_found < 0
            set kp058_completion to kp058_pipe.completions[kp058_i]
            if is_record(kp058_completion) is yes then
                if kp058_completion.tid is kp058_tid then
                    set kp058_canon to kp_completion_normalize_core(kp058_completion, yes, yes)
                    if is_record(kp058_canon) is yes then
                        set kp058_matches to yes
                        if kp058_endpoint is not nothing and kp058_canon.endpoint is not kp058_endpoint then
                            set kp058_matches to no
                        end
                        if kp058_seq is not nothing and kp058_canon.seq is not kp058_seq then
                            set kp058_matches to no
                        end
                        if kp058_matches is yes then
                            set kp058_found to kp058_i
                            set kp058_selected to kp058_canon
                        end
                    end
                end
            end
            set kp058_i to kp058_i + 1
        end
        if kp058_found < 0 or is_record(kp058_selected) is no then
            give back {
                ok: no,
                pipe: kp058_pipe,
                completion: nothing,
                reason: "no_result"
            }
        end
        set kp058_completion to kp058_selected
        set kp058_pipe.completions to kp_list_remove_at(kp058_pipe.completions, kp058_found)
        set kp058_pipe to kp_service_pending_owned(kp058_pipe)
        give back {
            ok: yes,
            pipe: kp058_pipe,
            completion: kp058_completion,
            reason: "ok"
        }
    end

    to kpipe_take_completion(kp058_pipe, kp058_tid, kp058_endpoint, kp058_seq)
        set kp058_pipe to kpipe_copy(kp058_pipe)
        give back kpipe_take_completion_ready(kp058_pipe, kp058_tid, kp058_endpoint, kp058_seq)
    end

    to kpipe_close_read(kp059_pipe)
        set kp059_pipe to kpipe_copy(kp059_pipe)
        if is_record(kp059_pipe) is no then
            set kp059_bad to kpipe_new(KPIPE_DEFAULT_CAPACITY)
            set kp059_bad.last_reason to "bad_pipe"
            give back {ok: no, pipe: kp059_bad, endpoint: READ_END, reason: "bad_pipe"}
        end
        if kp059_pipe.read_open is no then
            give back {ok: no, pipe: kp059_pipe, endpoint: READ_END, reason: "already_closed"}
        end
        set kp059_pipe.read_open to no
        set kp059_pipe to kp_service_closed_owned(kp059_pipe)
        if kp059_pipe.write_open is no then
            set kp059_pipe.closed to yes
        end
        give back {ok: yes, pipe: kp059_pipe, endpoint: READ_END, reason: "ok"}
    end

    to kpipe_close_write(kp060_pipe)
        set kp060_pipe to kpipe_copy(kp060_pipe)
        if is_record(kp060_pipe) is no then
            set kp060_bad to kpipe_new(KPIPE_DEFAULT_CAPACITY)
            set kp060_bad.last_reason to "bad_pipe"
            give back {ok: no, pipe: kp060_bad, endpoint: WRITE_END, reason: "bad_pipe"}
        end
        if kp060_pipe.write_open is no then
            give back {ok: no, pipe: kp060_pipe, endpoint: WRITE_END, reason: "already_closed"}
        end
        set kp060_pipe.write_open to no
        set kp060_pipe to kp_service_closed_owned(kp060_pipe)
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
        if is_record(kp071_table) is no then
            give back 0
        end
        if is_list(kp071_table.pipes) is no then
            give back 0
        end
        give back length(kp071_table.pipes)
    end

    to kp_table_lookup_ready(kp072_table, kp072_fd)
        if kp_is_valid_fd(kp072_fd) is no then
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
        if is_record(kp072_table) is no then
            give back {
                ok: no,
                table: kp072_table,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp072_fd,
                reason: "bad_table"
            }
        end
        set kp072_i to 0
        if is_list(kp072_table.pipes) is yes then
            for each kp072_pipe in kp072_table.pipes
                if is_record(kp072_pipe) is yes then
                    if kp072_pipe.read_fd is kp072_fd and kp072_pipe.read_open is yes then
                        set kp072_copy to kp_pipe_shallow_copy(kp072_pipe)
                        if is_record(kp072_copy) is no then
                            give back {
                                ok: no,
                                table: kp072_table,
                                index: -1,
                                pipe: nothing,
                                endpoint: "",
                                fd: kp072_fd,
                                reason: "resource_limit"
                            }
                        end
                        give back {
                            ok: yes,
                            table: kp072_table,
                            index: kp072_i,
                            pipe: kp072_copy,
                            endpoint: READ_END,
                            fd: kp072_fd,
                            reason: "ok"
                        }
                    end
                    if kp072_pipe.write_fd is kp072_fd and kp072_pipe.write_open is yes then
                        set kp072_copy to kp_pipe_shallow_copy(kp072_pipe)
                        if is_record(kp072_copy) is no then
                            give back {
                                ok: no,
                                table: kp072_table,
                                index: -1,
                                pipe: nothing,
                                endpoint: "",
                                fd: kp072_fd,
                                reason: "resource_limit"
                            }
                        end
                        give back {
                            ok: yes,
                            table: kp072_table,
                            index: kp072_i,
                            pipe: kp072_copy,
                            endpoint: WRITE_END,
                            fd: kp072_fd,
                            reason: "ok"
                        }
                    end
                end
                set kp072_i to kp072_i + 1
            end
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

    to kpipe_table_lookup(kp072_table, kp072_fd)
        if kp_is_valid_fd(kp072_fd) is no then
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
        if is_record(kp072_table) is no then
            give back {
                ok: no,
                table: kp072_table,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp072_fd,
                reason: "bad_table"
            }
        end
        set kp072_norm to kp_table_normalize(kp072_table)
        if is_record(kp072_norm) is no then
            give back {
                ok: no,
                table: nothing,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp072_fd,
                reason: "resource_limit"
            }
        end
        give back kp_table_lookup_ready(kp072_norm, kp072_fd)
    end

    to kp_table_find_ready(kp102_table, kp102_fd)
        if kp_is_valid_fd(kp102_fd) is no then
            give back {
                ok: no,
                table: kp102_table,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp102_fd,
                reason: "bad_fd"
            }
        end
        if is_record(kp102_table) is no then
            give back {
                ok: no,
                table: kp102_table,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp102_fd,
                reason: "bad_table"
            }
        end
        set kp102_i to 0
        if is_list(kp102_table.pipes) is yes then
            for each kp102_pipe in kp102_table.pipes
                if is_record(kp102_pipe) is yes then
                    if kp102_pipe.read_fd is kp102_fd then
                        give back {
                            ok: yes,
                            table: kp102_table,
                            index: kp102_i,
                            pipe: kp102_pipe,
                            endpoint: READ_END,
                            fd: kp102_fd,
                            reason: "ok"
                        }
                    end
                    if kp102_pipe.write_fd is kp102_fd then
                        give back {
                            ok: yes,
                            table: kp102_table,
                            index: kp102_i,
                            pipe: kp102_pipe,
                            endpoint: WRITE_END,
                            fd: kp102_fd,
                            reason: "ok"
                        }
                    end
                end
                set kp102_i to kp102_i + 1
            end
        end
        give back {
            ok: no,
            table: kp102_table,
            index: -1,
            pipe: nothing,
            endpoint: "",
            fd: kp102_fd,
            reason: "bad_fd"
        }
    end

    to kpipe_table_find_fd(kp102_table, kp102_fd)
        if kp_is_valid_fd(kp102_fd) is no then
            give back {
                ok: no,
                table: kp102_table,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp102_fd,
                reason: "bad_fd"
            }
        end
        if is_record(kp102_table) is no then
            give back {
                ok: no,
                table: kp102_table,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp102_fd,
                reason: "bad_table"
            }
        end
        set kp102_norm to kp_table_normalize(kp102_table)
        if is_record(kp102_norm) is no then
            give back {
                ok: no,
                table: nothing,
                index: -1,
                pipe: nothing,
                endpoint: "",
                fd: kp102_fd,
                reason: "resource_limit"
            }
        end
        give back kp_table_find_ready(kp102_norm, kp102_fd)
    end

    to kp_table_ring_capacity_used(kp073u_table)
        set kp073u_total to 0
        if is_record(kp073u_table) is no then
            give back 0
        end
        if is_list(kp073u_table.pipes) is no then
            give back 0
        end
        if length(kp073u_table.pipes) > KPIPE_MAX_PIPES then
            give back KPIPE_MAX_TABLE_RING_CAPACITY + 1
        end
        for each kp073u_pipe in kp073u_table.pipes
            if is_record(kp073u_pipe) is yes then
                set kp073u_total to kp073u_total + kp_ring_capacity_safe(kp073u_pipe.buffer)
                if kp073u_total > KPIPE_MAX_TABLE_RING_CAPACITY then
                    give back kp073u_total
                end
            end
        end
        give back kp073u_total
    end

    to kpipe_table_open(kp073_table, kp073_capacity)
        set kp073_table to kp_table_normalize(kp073_table)
        if is_record(kp073_table) is no then
            give back {
                ok: no,
                table: kp073_table,
                pipe: nothing,
                index: -1,
                read_fd: KPIPE_FD_INVALID,
                write_fd: KPIPE_FD_INVALID,
                reason: "bad_table"
            }
        end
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
        set kp073_open_capacity to kp_clamp_capacity(kp073_capacity)
        if kp_table_ring_capacity_used(kp073_table) + kp073_open_capacity > KPIPE_MAX_TABLE_RING_CAPACITY then
            give back {
                ok: no,
                table: kp073_table,
                pipe: nothing,
                index: -1,
                read_fd: KPIPE_FD_INVALID,
                write_fd: KPIPE_FD_INVALID,
                reason: "resource_limit"
            }
        end
        set kp073_other_q to 0
        set kp073_other_c to 0
        for each kp073_existing in kp073_table.pipes
            if is_record(kp073_existing) is yes then
                set kp073_other_q to kp073_other_q + kp_pipe_queued_bytes(kp073_existing)
                set kp073_other_c to kp073_other_c + kp_pipe_completion_bytes(kp073_existing)
            end
        end
        if KPIPE_MAX_TABLE_QUEUED_BYTES - kp073_other_q <= 0 then
            give back {
                ok: no,
                table: kp073_table,
                pipe: nothing,
                index: -1,
                read_fd: KPIPE_FD_INVALID,
                write_fd: KPIPE_FD_INVALID,
                reason: "resource_limit"
            }
        end
        if KPIPE_MAX_TABLE_COMPLETION_BYTES - kp073_other_c <= 0 then
            give back {
                ok: no,
                table: kp073_table,
                pipe: nothing,
                index: -1,
                read_fd: KPIPE_FD_INVALID,
                write_fd: KPIPE_FD_INVALID,
                reason: "resource_limit"
            }
        end
        set kp073_used to kp_table_used_fds(kp073_table)
        set kp073_free to kp_list_copy(kp073_table.free_fds)
        set kp073_next to kp073_table.next_fd
        set kp073_read_fd to KPIPE_FD_INVALID
        set kp073_write_fd to KPIPE_FD_INVALID
        if length(kp073_free) >= 2 then
            set kp073_read_fd to kp073_free[0]
            set kp073_write_fd to kp073_free[1]
            set kp073_free to kp_list_remove_at(kp073_free, 0)
            set kp073_free to kp_list_remove_at(kp073_free, 0)
        else if length(kp073_free) is 1 then
            set kp073_read_fd to kp073_free[0]
            set kp073_occupied to kp_list_copy(kp073_used)
            set kp073_occupied to push(kp073_occupied, kp073_read_fd)
            set kp073_write_fd to kp_find_available_fd(kp073_occupied, [], kp073_next)
            if kp073_write_fd < 0 then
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
            set kp073_free to kp_list_remove_at(kp073_free, 0)
            set kp073_next to kp073_write_fd + 1
        else
            set kp073_occupied to kp_list_copy(kp073_used)
            set kp073_read_fd to kp_find_available_fd(kp073_occupied, kp073_free, kp073_next)
            if kp073_read_fd < 0 then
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
            set kp073_occupied to push(kp073_occupied, kp073_read_fd)
            set kp073_write_fd to kp_find_available_fd(kp073_occupied, kp073_free, kp073_read_fd + 1)
            if kp073_write_fd < 0 then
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
            set kp073_next to kp073_write_fd + 1
        end
        set kp073_table.free_fds to kp073_free
        set kp073_table.next_fd to kp073_next
        set kp073_pipe to kpipe_new_with_fds(kp073_capacity, kp073_read_fd, kp073_write_fd)
        set kp073_pipe to kp_table_prepare_pipe(kp073_table, length(kp073_table.pipes), kp073_pipe)
        set kp073_table.pipes to push(kp073_table.pipes, kpipe_copy(kp073_pipe))
        set kp073_table.created to kp_safe_saturating_add(kp073_table.created, 1)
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
        set kp074_table to kp_table_normalize(kp074_table)
        if is_record(kp074_table) is no then
            give back {
                ok: no,
                table: kp074_table,
                pipe: nothing,
                written: 0,
                remaining: kp_data_len(kp074_data),
                reason: "bad_table",
                signal: 0
            }
        end
        set kp074_found to kp_table_lookup_ready(kp074_table, kp074_fd)
        if kp074_found.ok is no then
            give back {
                ok: no,
                table: kp074_table,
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
        set kp074_input to kp_table_prepare_pipe(kp074_table, kp074_found.index, kp074_found.pipe)
        set kp074_result to kp_pipe_write_owned(kp074_input, kp074_data)
        set kp074_commit to kp_table_commit_pipe(kp074_table, kp074_found.index, kp074_result.pipe)
        if is_record(kp074_commit) is no then
            give back {
                ok: no,
                table: kp074_table,
                pipe: kp074_found.pipe,
                written: 0,
                remaining: kp_data_len(kp074_data),
                reason: "resource_limit",
                signal: 0
            }
        end
        set kp074_table to kp074_commit.table
        set kp074_result.pipe to kp074_commit.pipe
        if kp074_result.signal is SIGPIPE then
            set kp074_table.sigpipes to kp_safe_saturating_add(kp074_table.sigpipes, 1)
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
        set kp075_table to kp_table_normalize(kp075_table)
        if is_record(kp075_table) is no then
            give back {
                ok: no,
                table: kp075_table,
                pipe: nothing,
                written: 0,
                remaining: kp_data_len(kp075_data),
                reason: "bad_table",
                blocked: no,
                signal: 0,
                tid: kp075_tid
            }
        end
        set kp075_found to kp_table_lookup_ready(kp075_table, kp075_fd)
        if kp075_found.ok is no then
            give back {
                ok: no,
                table: kp075_table,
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
        set kp075_input to kp_table_prepare_pipe(kp075_table, kp075_found.index, kp075_found.pipe)
        set kp075_result to kp_pipe_write_block_owned(kp075_input, kp075_data, kp075_tid)
        set kp075_commit to kp_table_commit_pipe(kp075_table, kp075_found.index, kp075_result.pipe)
        if is_record(kp075_commit) is no then
            give back {
                ok: no,
                table: kp075_table,
                pipe: kp075_found.pipe,
                written: 0,
                remaining: kp_data_len(kp075_data),
                reason: "resource_limit",
                blocked: no,
                signal: 0,
                tid: kp075_tid
            }
        end
        set kp075_table to kp075_commit.table
        set kp075_result.pipe to kp075_commit.pipe
        if kp075_result.signal is SIGPIPE then
            set kp075_table.sigpipes to kp_safe_saturating_add(kp075_table.sigpipes, 1)
        end
        give back {
            ok: kp075_result.ok,
            table: kp075_table,
            pipe: kp075_result.pipe,
            written: kp075_result.written,
            remaining: kp075_result.remaining,
            reason: kp075_result.reason,
            blocked: kp075_result.blocked,
            signal: kp075_result.signal,
            tid: kp075_tid
        }
    end

    to kpipe_table_read(kp076_table, kp076_fd, kp076_count)
        set kp076_table to kp_table_normalize(kp076_table)
        if is_record(kp076_table) is no then
            give back {
                ok: no,
                table: kp076_table,
                pipe: nothing,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_table",
                eof: no
            }
        end
        set kp076_found to kp_table_lookup_ready(kp076_table, kp076_fd)
        if kp076_found.ok is no then
            give back {
                ok: no,
                table: kp076_table,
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
        set kp076_input to kp_table_prepare_pipe(kp076_table, kp076_found.index, kp076_found.pipe)
        set kp076_result to kp_pipe_read_owned(kp076_input, kp076_count)
        set kp076_commit to kp_table_commit_pipe(kp076_table, kp076_found.index, kp076_result.pipe)
        if is_record(kp076_commit) is no then
            give back {
                ok: no,
                table: kp076_table,
                pipe: kp076_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "resource_limit",
                eof: no
            }
        end
        set kp076_table to kp076_commit.table
        set kp076_result.pipe to kp076_commit.pipe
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
        set kp077_table to kp_table_normalize(kp077_table)
        if is_record(kp077_table) is no then
            give back {
                ok: no,
                table: kp077_table,
                pipe: nothing,
                data: [],
                count: 0,
                remaining: 0,
                reason: "bad_table",
                eof: no,
                blocked: no,
                tid: kp077_tid
            }
        end
        set kp077_found to kp_table_lookup_ready(kp077_table, kp077_fd)
        if kp077_found.ok is no then
            give back {
                ok: no,
                table: kp077_table,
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
        set kp077_input to kp_table_prepare_pipe(kp077_table, kp077_found.index, kp077_found.pipe)
        set kp077_result to kp_pipe_read_block_owned(kp077_input, kp077_count, kp077_tid)
        set kp077_commit to kp_table_commit_pipe(kp077_table, kp077_found.index, kp077_result.pipe)
        if is_record(kp077_commit) is no then
            give back {
                ok: no,
                table: kp077_table,
                pipe: kp077_found.pipe,
                data: [],
                count: 0,
                remaining: 0,
                reason: "resource_limit",
                eof: no,
                blocked: no,
                tid: kp077_tid
            }
        end
        set kp077_table to kp077_commit.table
        set kp077_result.pipe to kp077_commit.pipe
        give back {
            ok: kp077_result.ok,
            table: kp077_table,
            pipe: kp077_result.pipe,
            data: kp077_result.data,
            count: kp077_result.count,
            remaining: kp077_result.remaining,
            reason: kp077_result.reason,
            eof: kp077_result.eof,
            blocked: kp077_result.blocked,
            tid: kp077_tid
        }
    end

    to kpipe_table_close(kp078_table, kp078_fd)
        set kp078_table to kp_table_normalize(kp078_table)
        if is_record(kp078_table) is no then
            give back {
                ok: no,
                table: kp078_table,
                pipe: nothing,
                endpoint: "",
                reason: "bad_table",
                closed_now: no
            }
        end
        set kp078_found to kp_table_lookup_ready(kp078_table, kp078_fd)
        if kp078_found.ok is no then
            give back {
                ok: no,
                table: kp078_table,
                pipe: kp078_found.pipe,
                endpoint: kp078_found.endpoint,
                reason: kp078_found.reason,
                closed_now: no
            }
        end
        set kp078_input to kp_table_prepare_pipe(kp078_table, kp078_found.index, kp078_found.pipe)
        set kp078_closed to nothing
        if kp078_found.endpoint is READ_END then
            set kp078_closed to kpipe_close_read(kp078_input)
        else
            set kp078_closed to kpipe_close_write(kp078_input)
        end
        set kp078_commit to kp_table_commit_pipe(kp078_table, kp078_found.index, kp078_closed.pipe)
        if is_record(kp078_commit) is no then
            give back {
                ok: no,
                table: kp078_table,
                pipe: kp078_found.pipe,
                endpoint: kp078_closed.endpoint,
                reason: "resource_limit",
                closed_now: no
            }
        end
        set kp078_table to kp078_commit.table
        set kp078_closed.pipe to kp078_commit.pipe
        set kp078_closed_now to no
        if kp078_closed.pipe.closed is yes and kp078_found.pipe.closed is no then
            set kp078_closed_now to yes
            set kp078_table.closed to kp_safe_saturating_add(kp078_table.closed, 1)
        end
        set kp078_table to kp_table_reap_ready_canonical(kp078_table)
        set kp078_table to kp_table_refresh_budgets_canonical(kp078_table)
        give back {
            ok: kp078_closed.ok,
            table: kp078_table,
            pipe: kp078_closed.pipe,
            endpoint: kp078_closed.endpoint,
            reason: kp078_closed.reason,
            closed_now: kp078_closed_now
        }
    end

    to kpipe_table_take_completion(kp079_table, kp079_fd, kp079_tid, kp079_seq)
        set kp079_table to kp_table_normalize(kp079_table)
        if is_record(kp079_table) is no then
            give back {
                ok: no,
                table: kp079_table,
                pipe: nothing,
                completion: nothing,
                reason: "bad_table"
            }
        end
        set kp079_found to kp_table_find_ready(kp079_table, kp079_fd)
        if kp079_found.ok is no then
            give back {
                ok: no,
                table: kp079_table,
                pipe: nothing,
                completion: nothing,
                reason: kp079_found.reason
            }
        end
        set kp079_input to kp_table_prepare_pipe(kp079_table, kp079_found.index, kp079_found.pipe)
        set kp079_taken to kpipe_take_completion_ready(kp079_input, kp079_tid, kp079_found.endpoint, kp079_seq)
        set kp079_commit to kp_table_commit_pipe(kp079_table, kp079_found.index, kp079_taken.pipe)
        if is_record(kp079_commit) is no then
            give back {
                ok: no,
                table: kp079_table,
                pipe: kp079_found.pipe,
                completion: nothing,
                reason: "resource_limit"
            }
        end
        set kp079_table to kp079_commit.table
        set kp079_taken.pipe to kp079_commit.pipe
        set kp079_table to kp_table_reap_ready_canonical(kp079_table)
        set kp079_table to kp_table_refresh_budgets_canonical(kp079_table)
        give back {
            ok: kp079_taken.ok,
            table: kp079_table,
            pipe: kp079_taken.pipe,
            completion: kp079_taken.completion,
            reason: kp079_taken.reason
        }
    end

    to kpipe_table_reap(kp080_table)
        give back kp_table_reap(kp080_table)
    end

    to kpipe_table_stats(kp080_table)
        set kp080_norm to kp_table_normalize(kp080_table)
        if is_record(kp080_norm) is no then
            give back {
                capacity: 0,
                pipes: 0,
                created: 0,
                closed: 0,
                sigpipes: 0,
                next_fd: 0
            }
        end
        give back {
            capacity: kp080_norm.capacity,
            pipes: length(kp080_norm.pipes),
            created: kp080_norm.created,
            closed: kp080_norm.closed,
            sigpipes: kp080_norm.sigpipes,
            next_fd: kp080_norm.next_fd
        }
    end

    export all
end
