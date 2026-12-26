module SimFdTable
    constant MAX_FDS to 256
    constant MAX_BYTES to 9007199254740991
    constant FD_NONE to -1
    constant FD_CLOEXEC to 1
    constant F_DUPFD to 0
    constant F_DUPFD_CLOEXEC to 1030

    constant O_RDONLY to 0
    constant O_WRONLY to 1
    constant O_RDWR to 2
    constant O_CREAT to 64
    constant O_EXCL to 128
    constant O_TRUNC to 512
    constant O_APPEND to 1024
    constant O_CLOEXEC to 524288

    constant SEEK_SET to 0
    constant SEEK_CUR to 1
    constant SEEK_END to 2

    constant EBADF to 9
    constant EACCES to 13
    constant EINVAL to 22
    constant EMFILE to 24

    constant MAX_PATH to 256
    constant FLAG_MAX to 1048575

    to is_whole_number(f000_value)
        if is_number(f000_value) is no then
            give back no
        end
        if f000_value is not f000_value then
            give back no
        end
        if f000_value < 0 - MAX_BYTES or f000_value > MAX_BYTES then
            give back no
        end
        if floor(f000_value) is not f000_value then
            give back no
        end
        give back yes
    end

    to counter_add(f000a_value, f000a_delta)
        if is_whole_number(f000a_value) is no then
            set f000a_value to 0
        end
        if is_whole_number(f000a_delta) is no then
            give back f000a_value
        end
        set f000a_sum to f000a_value + f000a_delta
        if f000a_sum > MAX_BYTES then
            give back MAX_BYTES
        end
        if f000a_sum < 0 then
            give back 0
        end
        give back f000a_sum
    end

    to counter_inc(f000c_value)
        give back counter_add(f000c_value, 1)
    end

    to valid_integer(f000a_value, f000a_lo, f000a_hi)
        if is_whole_number(f000a_value) is no then
            give back no
        end
        if f000a_value < f000a_lo or f000a_value > f000a_hi then
            give back no
        end
        give back yes
    end

    to path_bytes_have_control(f000b_bytes)
        set f000b_i to 0
        while f000b_i < length(f000b_bytes)
            set f000b_b to f000b_bytes[f000b_i]
            if f000b_b < 32 or f000b_b is 127 then
                give back yes
            end
            set f000b_i to f000b_i + 1
        end
        give back no
    end

    to utf8_next(f000f_bytes, f000f_i)
        if is_list(f000f_bytes) is no then
            give back {cp: -1, next: 0}
        end
        if valid_integer(f000f_i, 0, length(f000f_bytes) - 1) is no then
            give back {cp: -1, next: 0}
        end
        set f000f_rem to length(f000f_bytes) - f000f_i
        set f000f_b0 to f000f_bytes[f000f_i]
        if is_whole_number(f000f_b0) is no then
            give back {cp: -1, next: f000f_i + 1}
        end
        if f000f_b0 < 128 then
            give back {cp: f000f_b0, next: f000f_i + 1}
        end
        if f000f_b0 >= 194 and f000f_b0 <= 223 and f000f_rem >= 2 then
            set f000f_b1 to f000f_bytes[f000f_i + 1]
            if is_whole_number(f000f_b1) is no then
                give back {cp: -1, next: f000f_i + 1}
            end
            if f000f_b1 >= 128 and f000f_b1 <= 191 then
                give back {cp: (f000f_b0 - 192) * 64 + (f000f_b1 - 128), next: f000f_i + 2}
            end
        end
        if f000f_b0 >= 224 and f000f_b0 <= 239 and f000f_rem >= 3 then
            set f000f_b1 to f000f_bytes[f000f_i + 1]
            set f000f_b2 to f000f_bytes[f000f_i + 2]
            if is_whole_number(f000f_b1) is no or is_whole_number(f000f_b2) is no then
                give back {cp: -1, next: f000f_i + 1}
            end
            if f000f_b1 >= 128 and f000f_b1 <= 191 and f000f_b2 >= 128 and f000f_b2 <= 191 then
                set f000f_cp to (f000f_b0 - 224) * 4096 + (f000f_b1 - 128) * 64 + (f000f_b2 - 128)
                if f000f_cp >= 2048 then
                    if f000f_cp < 55296 or f000f_cp > 57343 then
                        give back {cp: f000f_cp, next: f000f_i + 3}
                    end
                end
            end
        end
        if f000f_b0 >= 240 and f000f_b0 <= 244 and f000f_rem >= 4 then
            set f000f_b1 to f000f_bytes[f000f_i + 1]
            set f000f_b2 to f000f_bytes[f000f_i + 2]
            set f000f_b3 to f000f_bytes[f000f_i + 3]
            if is_whole_number(f000f_b1) is no or is_whole_number(f000f_b2) is no or is_whole_number(f000f_b3) is no then
                give back {cp: -1, next: f000f_i + 1}
            end
            if f000f_b1 >= 128 and f000f_b1 <= 191 and f000f_b2 >= 128 and f000f_b2 <= 191 and f000f_b3 >= 128 and f000f_b3 <= 191 then
                set f000f_cp to (f000f_b0 - 240) * 262144 + (f000f_b1 - 128) * 4096 + (f000f_b2 - 128) * 64 + (f000f_b3 - 128)
                if f000f_cp >= 65536 and f000f_cp <= 1114111 then
                    give back {cp: f000f_cp, next: f000f_i + 4}
                end
            end
        end
        give back {cp: -1, next: f000f_i + 1}
    end

    to unicode_forbidden(f000g_cp)
        if is_whole_number(f000g_cp) is no then
            give back yes
        end
        if f000g_cp < 0 then
            give back yes
        end
        if f000g_cp >= 55296 and f000g_cp <= 57343 then
            give back yes
        end
        if f000g_cp >= 64976 and f000g_cp <= 65007 then
            give back yes
        end
        if f000g_cp mod 65536 is 65534 or f000g_cp mod 65536 is 65535 then
            give back yes
        end
        if f000g_cp >= 128 and f000g_cp <= 159 then
            give back yes
        end
        if f000g_cp is 173 then
            give back yes
        end
        if f000g_cp >= 1536 and f000g_cp <= 1541 then
            give back yes
        end
        if f000g_cp is 1564 then
            give back yes
        end
        if f000g_cp is 1757 then
            give back yes
        end
        if f000g_cp is 1807 then
            give back yes
        end
        if f000g_cp >= 2192 and f000g_cp <= 2193 then
            give back yes
        end
        if f000g_cp is 2274 then
            give back yes
        end
        if f000g_cp is 847 then
            give back yes
        end
        if f000g_cp >= 4447 and f000g_cp <= 4448 then
            give back yes
        end
        if f000g_cp >= 6068 and f000g_cp <= 6069 then
            give back yes
        end
        if f000g_cp >= 6155 and f000g_cp <= 6158 then
            give back yes
        end
        if f000g_cp is 12644 then
            give back yes
        end
        if f000g_cp >= 65024 and f000g_cp <= 65039 then
            give back yes
        end
        if f000g_cp is 65440 then
            give back yes
        end
        if f000g_cp >= 8203 and f000g_cp <= 8207 then
            give back yes
        end
        if f000g_cp >= 8232 and f000g_cp <= 8238 then
            give back yes
        end
        if f000g_cp >= 8288 and f000g_cp <= 8292 then
            give back yes
        end
        if f000g_cp >= 8294 and f000g_cp <= 8303 then
            give back yes
        end
        if f000g_cp is 65279 then
            give back yes
        end
        if f000g_cp >= 65529 and f000g_cp <= 65531 then
            give back yes
        end
        if f000g_cp is 69821 or f000g_cp is 69837 then
            give back yes
        end
        if f000g_cp >= 78896 and f000g_cp <= 78911 then
            give back yes
        end
        if f000g_cp >= 113664 and f000g_cp <= 113667 then
            give back yes
        end
        if f000g_cp >= 119155 and f000g_cp <= 119162 then
            give back yes
        end
        if f000g_cp is 917505 then
            give back yes
        end
        if f000g_cp >= 917506 and f000g_cp <= 917535 then
            give back yes
        end
        if f000g_cp >= 917536 and f000g_cp <= 917631 then
            give back yes
        end
        if f000g_cp >= 917760 and f000g_cp <= 917999 then
            give back yes
        end
        give back no
    end

    to path_has_forbidden_unicode(f000h_bytes)
        if is_list(f000h_bytes) is no then
            give back yes
        end
        set f000h_i to 0
        while f000h_i < length(f000h_bytes)
            set f000h_decoded to utf8_next(f000h_bytes, f000h_i)
            if unicode_forbidden(f000h_decoded.cp) is yes then
                give back yes
            end
            if f000h_decoded.next <= f000h_i then
                give back yes
            end
            set f000h_i to f000h_decoded.next
        end
        give back no
    end

    to path_has_dot_segment(f000e_bytes)
        set f000e_len to length(f000e_bytes)
        set f000e_i to 0
        while f000e_i < f000e_len
            if f000e_bytes[f000e_i] is 46 then
                set f000e_start to f000e_i
                set f000e_j to f000e_i
                set f000e_scanning to yes
                while f000e_j < f000e_len and f000e_scanning is yes
                    if f000e_bytes[f000e_j] is 46 then
                        set f000e_j to f000e_j + 1
                    else
                        set f000e_scanning to no
                    end
                end
                set f000e_count to f000e_j - f000e_start
                set f000e_before_ok to no
                if f000e_start is 0 then
                    set f000e_before_ok to yes
                else if f000e_bytes[f000e_start - 1] is 47 then
                    set f000e_before_ok to yes
                end
                set f000e_after_ok to no
                if f000e_j >= f000e_len then
                    set f000e_after_ok to yes
                else if f000e_bytes[f000e_j] is 47 then
                    set f000e_after_ok to yes
                end
                if f000e_before_ok is yes and f000e_after_ok is yes then
                    if f000e_count is 1 or f000e_count is 2 then
                        give back yes
                    end
                end
                set f000e_i to f000e_j
            else
                set f000e_i to f000e_i + 1
            end
        end
        give back no
    end

    to path_has_empty_segment(f000i_bytes)
        set f000i_len to length(f000i_bytes)
        set f000i_i to 1
        while f000i_i < f000i_len
            if f000i_bytes[f000i_i] is 47 then
                if f000i_bytes[f000i_i - 1] is 47 then
                    give back yes
                end
                if f000i_i is f000i_len - 1 then
                    give back yes
                end
            end
            set f000i_i to f000i_i + 1
        end
        give back no
    end

    to path_valid(f000c_path)
        if is_text(f000c_path) is no then
            give back no
        end
        set f000c_bytes to bytes_from_text(f000c_path)
        set f000c_len to length(f000c_bytes)
        if f000c_len <= 0 or f000c_len > MAX_PATH then
            give back no
        end
        if f000c_bytes[0] is not 47 then
            give back no
        end
        if path_bytes_have_control(f000c_bytes) is yes then
            give back no
        end
        if path_has_forbidden_unicode(f000c_bytes) is yes then
            give back no
        end
        if path_has_dot_segment(f000c_bytes) is yes then
            give back no
        end
        if path_has_empty_segment(f000c_bytes) is yes then
            give back no
        end
        give back yes
    end

    to list_set(f001_items, f001_index, f001_value)
        set f001_out to []
        set f001_i to 0
        for each f001_item in f001_items
            if f001_i is f001_index then
                set f001_out to push(f001_out, f001_value)
            else
                set f001_out to push(f001_out, f001_item)
            end
            set f001_i to f001_i + 1
        end
        give back f001_out
    end

    to list_trim_last(f001b_items)
        set f001b_out to []
        set f001b_i to 0
        set f001b_last to length(f001b_items) - 1
        for each f001b_item in f001b_items
            if f001b_i is not f001b_last then
                set f001b_out to push(f001b_out, f001b_item)
            end
            set f001b_i to f001b_i + 1
        end
        give back f001b_out
    end

    to flag_set(f002_flags, f002_bit)
        if is_whole_number(f002_flags) is no or is_whole_number(f002_bit) is no then
            give back no
        end
        if f002_flags < 0 or f002_flags > FLAG_MAX then
            give back no
        end
        if f002_bit <= 0 or f002_bit > FLAG_MAX then
            give back no
        end
        if floor(f002_flags / f002_bit) mod 2 is 1 then
            give back yes
        end
        give back no
    end

    to access_mode(f003_flags)
        give back f003_flags mod 4
    end

    to flags_known(f000d_flags)
        if f000d_flags < 0 or f000d_flags > FLAG_MAX then
            give back no
        end
        set f000d_rest to f000d_flags
        if flag_set(f000d_rest, O_CLOEXEC) is yes then
            set f000d_rest to f000d_rest - O_CLOEXEC
        end
        if flag_set(f000d_rest, O_APPEND) is yes then
            set f000d_rest to f000d_rest - O_APPEND
        end
        if flag_set(f000d_rest, O_TRUNC) is yes then
            set f000d_rest to f000d_rest - O_TRUNC
        end
        if flag_set(f000d_rest, O_EXCL) is yes then
            set f000d_rest to f000d_rest - O_EXCL
        end
        if flag_set(f000d_rest, O_CREAT) is yes then
            set f000d_rest to f000d_rest - O_CREAT
        end
        if f000d_rest < 0 or f000d_rest > 2 then
            give back no
        end
        give back yes
    end

    to flags_valid(f004_flags)
        if is_whole_number(f004_flags) is no then
            give back no
        end
        if f004_flags < 0 then
            give back no
        end
        if access_mode(f004_flags) is 3 then
            give back no
        end
        if flags_known(f004_flags) is no then
            give back no
        end
        give back yes
    end

    to fd_can_read(f005_flags)
        set f005_mode to access_mode(f005_flags)
        if f005_mode is O_RDONLY then
            give back yes
        end
        if f005_mode is O_RDWR then
            give back yes
        end
        give back no
    end

    to fd_can_write(f006_flags)
        set f006_mode to access_mode(f006_flags)
        if f006_mode is O_WRONLY then
            give back yes
        end
        if f006_mode is O_RDWR then
            give back yes
        end
        give back no
    end

    to open_cloexec(f007_flags)
        give back flag_set(f007_flags, O_CLOEXEC)
    end

    to empty_slots(f008_limit)
        set f008_slots to []
        set f008_count to f008_limit
        if valid_integer(f008_count, 0, MAX_FDS) is no then
            set f008_count to 0
        end
        set f008_i to 0
        while f008_i < f008_count
            set f008_slots to push(f008_slots, nothing)
            set f008_i to f008_i + 1
        end
        give back f008_slots
    end

    to ofd_new(f009_id, f009_kind, f009_path, f009_flags, f009_size)
        give back {
            id: f009_id,
            kind: f009_kind,
            path: f009_path,
            flags: f009_flags,
            offset: 0,
            size: f009_size,
            refs: 0,
            open: yes,
            readable: fd_can_read(f009_flags),
            writable: fd_can_write(f009_flags),
            append: flag_set(f009_flags, O_APPEND),
            reads: 0,
            writes: 0,
            seeks: 0
        }
    end

    to slot_new(f010_ofd_id, f010_cloexec)
        give back {
            open: yes,
            ofd: f010_ofd_id,
            cloexec: f010_cloexec
        }
    end

    to table_new(f011_limit)
        set f011_limit to f011_limit
        if valid_integer(f011_limit, 1, MAX_FDS) is no then
            set f011_limit to MAX_FDS
        end
        give back {
            kind: "fd_table",
            limit: f011_limit,
            slots: empty_slots(f011_limit),
            ofds: [],
            free_ofd_ids: [],
            open_count: 0,
            dup_count: 0,
            dup2_count: 0,
            dup3_count: 0,
            close_count: 0,
            read_bytes: 0,
            write_bytes: 0
        }
    end

    to free_id_usable(f055a_table, f055a_id)
        if valid_integer(f055a_id, 0, length(f055a_table.ofds) - 1) is no then
            give back no
        end
        set f055a_ofd to f055a_table.ofds[f055a_id]
        if f055a_ofd is nothing then
            give back yes
        end
        if f055a_ofd.open is yes then
            give back no
        end
        if f055a_ofd.refs is not 0 then
            give back no
        end
        set f055a_slot_count to 0
        set f055a_i to 0
        while f055a_i < f055a_table.limit
            set f055a_slot to f055a_table.slots[f055a_i]
            if f055a_slot is not nothing then
                if f055a_slot.ofd is f055a_id then
                    set f055a_slot_count to f055a_slot_count + 1
                end
            end
            set f055a_i to f055a_i + 1
        end
        if f055a_slot_count is not 0 then
            give back no
        end
        give back yes
    end

    to free_id_push(f055b_table, f055b_id)
        set f055b_exists to no
        for each f055b_existing in f055b_table.free_ofd_ids
            if f055b_existing is f055b_id then
                set f055b_exists to yes
            end
        end
        if f055b_exists is no then
            set f055b_table.free_ofd_ids to push(f055b_table.free_ofd_ids, f055b_id)
        end
        give back f055b_table
    end

    to table_add_ofd(f012_table, f012_kind, f012_path, f012_flags, f012_size)
        if flags_valid(f012_flags) is no then
            give back {ok: no, table: f012_table, ofd: nothing, ofd_id: -1, reason: "bad_flags", errno: EINVAL}
        end
        if is_whole_number(f012_size) is no then
            give back {ok: no, table: f012_table, ofd: nothing, ofd_id: -1, reason: "bad_size", errno: EINVAL}
        end
        if f012_size < 0 or f012_size > MAX_BYTES then
            give back {ok: no, table: f012_table, ofd: nothing, ofd_id: -1, reason: "bad_size", errno: EINVAL}
        end
        if path_valid(f012_path) is no then
            give back {ok: no, table: f012_table, ofd: nothing, ofd_id: -1, reason: "bad_path", errno: EINVAL}
        end
        set f012_id to -1
        while length(f012_table.free_ofd_ids) > 0 and f012_id < 0
            set f012_candidate to f012_table.free_ofd_ids[length(f012_table.free_ofd_ids) - 1]
            set f012_table.free_ofd_ids to list_trim_last(f012_table.free_ofd_ids)
            if free_id_usable(f012_table, f012_candidate) is yes then
                set f012_id to f012_candidate
            end
        end
        if f012_id < 0 then
            if length(f012_table.ofds) >= f012_table.limit then
                give back {ok: no, table: f012_table, ofd: nothing, ofd_id: -1, reason: "emfile", errno: EMFILE}
            end
            set f012_id to length(f012_table.ofds)
        end
        set f012_ofd to ofd_new(f012_id, f012_kind, f012_path, f012_flags, f012_size)
        if f012_id >= length(f012_table.ofds) then
            set f012_table.ofds to push(f012_table.ofds, f012_ofd)
        else
            set f012_table.ofds to list_set(f012_table.ofds, f012_id, f012_ofd)
        end
        give back {
            ok: yes,
            table: f012_table,
            ofd: f012_ofd,
            ofd_id: f012_id,
            reason: "ok",
            errno: 0
        }
    end

    to table_alloc_slot(f014_table, f014_min_fd)
        set f014_start to f014_min_fd
        if valid_integer(f014_start, 0, f014_table.limit - 1) is no then
            if is_whole_number(f014_start) is yes and f014_start >= f014_table.limit then
                give back {ok: no, table: f014_table, fd: -1, reason: "emfile"}
            end
            set f014_start to 0
        end
        if f014_table.limit <= 0 then
            give back {ok: no, table: f014_table, fd: -1, reason: "emfile"}
        end
        set f014_i to f014_start
        while f014_i < f014_table.limit
            if f014_table.slots[f014_i] is nothing then
                give back {ok: yes, table: f014_table, fd: f014_i, reason: "ok"}
            end
            set f014_i to f014_i + 1
        end
        give back {ok: no, table: f014_table, fd: -1, reason: "emfile"}
    end

    to ofd_get(f015_table, f015_ofd_id)
        if valid_integer(f015_ofd_id, 0, length(f015_table.ofds) - 1) is no then
            give back {ok: no, ofd: nothing, reason: "bad_ofd"}
        end
        set f015_ofd to f015_table.ofds[f015_ofd_id]
        if f015_ofd is nothing then
            give back {ok: no, ofd: nothing, reason: "bad_ofd"}
        end
        if f015_ofd.open is no then
            give back {ok: no, ofd: f015_ofd, reason: "closed"}
        end
        give back {ok: yes, ofd: f015_ofd, reason: "ok"}
    end

    to ofd_slot_ref_count(f016a_table, f016a_ofd_id)
        set f016a_count to 0
        set f016a_i to 0
        while f016a_i < f016a_table.limit
            set f016a_slot to f016a_table.slots[f016a_i]
            if f016a_slot is not nothing then
                if f016a_slot.ofd is f016a_ofd_id then
                    set f016a_count to f016a_count + 1
                end
            end
            set f016a_i to f016a_i + 1
        end
        give back f016a_count
    end

    to ofd_ref_inc(f016_table, f016_ofd_id)
        set f016_res to ofd_get(f016_table, f016_ofd_id)
        if f016_res.ok is no then
            give back {ok: no, table: f016_table, ofd: nothing, reason: f016_res.reason}
        end
        set f016_ofd to f016_res.ofd
        set f016_active to ofd_slot_ref_count(f016_table, f016_ofd_id)
        if f016_ofd.refs is not f016_active then
            if f016_ofd.refs > f016_active then
                give back {ok: no, table: f016_table, ofd: f016_ofd, reason: "ref_overflow"}
            end
            give back {ok: no, table: f016_table, ofd: f016_ofd, reason: "ref_underflow"}
        end
        set f016_ofd.refs to f016_ofd.refs + 1
        set f016_table.ofds to list_set(f016_table.ofds, f016_ofd_id, f016_ofd)
        give back {ok: yes, table: f016_table, ofd: f016_ofd, reason: "ok"}
    end

    to ofd_slot_ref_inc(f016b_table, f016b_ofd_id)
        set f016b_res to ofd_get(f016b_table, f016b_ofd_id)
        if f016b_res.ok is no then
            give back {ok: no, table: f016b_table, ofd: nothing, reason: f016b_res.reason}
        end
        set f016b_ofd to f016b_res.ofd
        set f016b_active to ofd_slot_ref_count(f016b_table, f016b_ofd_id)
        if f016b_ofd.refs < f016b_active then
            give back {ok: no, table: f016b_table, ofd: f016b_ofd, reason: "ref_underflow"}
        end
        set f016b_ofd.refs to f016b_ofd.refs + 1
        set f016b_table.ofds to list_set(f016b_table.ofds, f016b_ofd_id, f016b_ofd)
        give back {ok: yes, table: f016b_table, ofd: f016b_ofd, reason: "ok"}
    end

    to ofd_ref_dec(f017_table, f017_ofd_id)
        set f017_res to ofd_get(f017_table, f017_ofd_id)
        if f017_res.ok is no then
            give back {ok: no, table: f017_table, ofd: nothing, reason: f017_res.reason}
        end
        set f017_ofd to f017_res.ofd
        set f017_active to ofd_slot_ref_count(f017_table, f017_ofd_id)
        if f017_active <= 0 then
            if f017_ofd.refs <= 0 then
                give back {ok: no, table: f017_table, ofd: f017_ofd, reason: "ref_underflow"}
            end
            set f017_refs to f017_ofd.refs - 1
            if f017_refs <= 0 then
                set f017_ofd.refs to 0
                set f017_ofd.open to no
                set f017_table to free_id_push(f017_table, f017_ofd_id)
            else
                set f017_ofd.refs to f017_refs
            end
        else
            if f017_ofd.refs <= f017_active then
                give back {ok: no, table: f017_table, ofd: f017_ofd, reason: "ref_underflow"}
            end
            set f017_refs to f017_ofd.refs - 1
            if f017_refs <= 0 then
                set f017_ofd.refs to 0
                set f017_ofd.open to no
                set f017_table to free_id_push(f017_table, f017_ofd_id)
            else
                set f017_ofd.refs to f017_refs
            end
        end
        set f017_table.ofds to list_set(f017_table.ofds, f017_ofd_id, f017_ofd)
        give back {ok: yes, table: f017_table, ofd: f017_ofd, reason: "ok"}
    end

    to table_ofd_release(f018c_table, f018c_ofd_id)
        if valid_integer(f018c_ofd_id, 0, length(f018c_table.ofds) - 1) is no then
            give back {ok: no, table: f018c_table, ofd: nothing, ofd_id: f018c_ofd_id, reason: "bad_ofd", errno: EBADF}
        end
        set f018c_ofd to f018c_table.ofds[f018c_ofd_id]
        if f018c_ofd is nothing then
            give back {ok: no, table: f018c_table, ofd: nothing, ofd_id: f018c_ofd_id, reason: "bad_ofd", errno: EBADF}
        end
        if f018c_ofd.open is no then
            give back {ok: no, table: f018c_table, ofd: f018c_ofd, ofd_id: f018c_ofd_id, reason: "closed", errno: EBADF}
        end
        set f018c_active to ofd_slot_ref_count(f018c_table, f018c_ofd_id)
        if f018c_active > 0 then
            give back {ok: no, table: f018c_table, ofd: f018c_ofd, ofd_id: f018c_ofd_id, reason: "in_use", errno: EBADF}
        end
        if f018c_ofd.refs > 1 then
            give back {ok: no, table: f018c_table, ofd: f018c_ofd, ofd_id: f018c_ofd_id, reason: "ref_overflow", errno: EBADF}
        end
        set f018c_ofd.refs to 0
        set f018c_ofd.open to no
        set f018c_table to free_id_push(f018c_table, f018c_ofd_id)
        set f018c_table.ofds to list_set(f018c_table.ofds, f018c_ofd_id, f018c_ofd)
        give back {ok: yes, table: f018c_table, ofd: f018c_ofd, ofd_id: f018c_ofd_id, reason: "ok", errno: 0}
    end

    to table_install(f013_table, f013_fd, f013_ofd_id, f013_cloexec)
        if valid_integer(f013_fd, 0, f013_table.limit - 1) is no then
            give back {ok: no, table: f013_table, fd: -1, reason: "bad_fd", errno: EBADF}
        end
        if valid_integer(f013_ofd_id, 0, length(f013_table.ofds) - 1) is no then
            give back {ok: no, table: f013_table, fd: f013_fd, reason: "bad_ofd", errno: EBADF}
        end
        set f013_valid to f013_table.ofds[f013_ofd_id]
        if f013_valid is nothing then
            give back {ok: no, table: f013_table, fd: f013_fd, reason: "bad_ofd", errno: EBADF}
        end
        if f013_valid.open is no then
            give back {ok: no, table: f013_table, fd: f013_fd, reason: "closed", errno: EBADF}
        end
        if f013_cloexec is not yes and f013_cloexec is not no then
            give back {ok: no, table: f013_table, fd: f013_fd, reason: "bad_cloexec", errno: EINVAL}
        end
        set f013_old to f013_table.slots[f013_fd]
        set f013_occupied to f013_old is not nothing
        if f013_occupied is yes then
            if f013_old.ofd is f013_ofd_id then
                set f013_old.cloexec to f013_cloexec
                set f013_table.slots to list_set(f013_table.slots, f013_fd, f013_old)
                give back {
                    ok: yes,
                    table: f013_table,
                    fd: f013_fd,
                    slot: f013_old,
                    ofd: f013_valid,
                    reason: "ok",
                    errno: 0
                }
            end
        end
        set f013_new_active to ofd_slot_ref_count(f013_table, f013_ofd_id)
        if f013_valid.refs < f013_new_active then
            give back {ok: no, table: f013_table, fd: f013_fd, reason: "ref_underflow", errno: EBADF}
        end
        if f013_occupied is yes then
            set f013_old_res to ofd_get(f013_table, f013_old.ofd)
            if f013_old_res.ok is no then
                give back {ok: no, table: f013_table, fd: f013_fd, reason: f013_old_res.reason, errno: EBADF}
            end
            set f013_old_active to ofd_slot_ref_count(f013_table, f013_old.ofd)
            if f013_old_res.ofd.refs < f013_old_active then
                give back {ok: no, table: f013_table, fd: f013_fd, reason: "ref_underflow", errno: EBADF}
            end
        end
        set f013_inc to ofd_slot_ref_inc(f013_table, f013_ofd_id)
        if f013_inc.ok is no then
            give back {ok: no, table: f013_inc.table, fd: f013_fd, reason: f013_inc.reason, errno: EBADF}
        end
        set f013_table to f013_inc.table
        if f013_occupied is yes then
            set f013_table.slots to list_set(f013_table.slots, f013_fd, nothing)
            set f013_dec to ofd_ref_dec(f013_table, f013_old.ofd)
            if f013_dec.ok is no then
                set f013_restore_table to f013_dec.table
                set f013_restore to list_set(f013_restore_table.slots, f013_fd, f013_old)
                set f013_restore_table.slots to f013_restore
                set f013_rollback to ofd_ref_dec(f013_restore_table, f013_ofd_id)
                give back {ok: no, table: f013_rollback.table, fd: f013_fd, reason: f013_dec.reason, errno: EBADF}
            end
            set f013_table to f013_dec.table
        end
        set f013_slot to slot_new(f013_ofd_id, f013_cloexec)
        set f013_table.slots to list_set(f013_table.slots, f013_fd, f013_slot)
        if f013_occupied is no then
            set f013_table.open_count to counter_inc(f013_table.open_count)
        end
        give back {
            ok: yes,
            table: f013_table,
            fd: f013_fd,
            slot: f013_slot,
            ofd: f013_inc.ofd,
            reason: "ok",
            errno: 0
        }
    end

    to table_get(f018_table, f018_fd)
        if valid_integer(f018_fd, 0, f018_table.limit - 1) is no then
            give back {
                ok: no,
                table: f018_table,
                fd: f018_fd,
                slot: nothing,
                ofd: nothing,
                entry: nothing,
                record: nothing,
                reason: "bad_fd"
            }
        end
        set f018_slot to f018_table.slots[f018_fd]
        if f018_slot is nothing then
            give back {
                ok: no,
                table: f018_table,
                fd: f018_fd,
                slot: nothing,
                ofd: nothing,
                entry: nothing,
                record: nothing,
                reason: "bad_fd"
            }
        end
        set f018_ofd_res to ofd_get(f018_table, f018_slot.ofd)
        if f018_ofd_res.ok is no then
            give back {
                ok: no,
                table: f018_table,
                fd: f018_fd,
                slot: f018_slot,
                ofd: nothing,
                entry: nothing,
                record: f018_slot,
                reason: f018_ofd_res.reason
            }
        end
        give back {
            ok: yes,
            table: f018_table,
            fd: f018_fd,
            slot: f018_slot,
            ofd: f018_ofd_res.ofd,
            entry: f018_ofd_res.ofd,
            record: f018_slot,
            reason: "ok"
        }
    end

    to table_open_kind(f019_table, f019_path, f019_flags, f019_kind, f019_size)
        if flags_valid(f019_flags) is no then
            give back {
                ok: no,
                table: f019_table,
                fd: -1,
                ofd: nothing,
                entry: nothing,
                reason: "bad_flags",
                errno: EINVAL
            }
        end
        if path_valid(f019_path) is no then
            give back {
                ok: no,
                table: f019_table,
                fd: -1,
                ofd: nothing,
                entry: nothing,
                reason: "bad_path",
                errno: EINVAL
            }
        end
        set f019_alloc to table_alloc_slot(f019_table, 0)
        if f019_alloc.ok is no then
            give back {
                ok: no,
                table: f019_table,
                fd: -1,
                ofd: nothing,
                entry: nothing,
                reason: f019_alloc.reason,
                errno: EMFILE
            }
        end
        set f019_added to table_add_ofd(f019_table, f019_kind, f019_path, f019_flags, f019_size)
        if f019_added.ok is no then
            give back {
                ok: no,
                table: f019_added.table,
                fd: -1,
                ofd: nothing,
                entry: nothing,
                reason: f019_added.reason,
                errno: f019_added.errno
            }
        end
        set f019_installed to table_install(f019_added.table, f019_alloc.fd, f019_added.ofd_id, open_cloexec(f019_flags))
        if f019_installed.ok is no then
            set f019_table to f019_installed.table
            set f019_orphan to f019_table.ofds[f019_added.ofd_id]
            if f019_orphan is not nothing then
                if f019_orphan.open is yes then
                    if ofd_slot_ref_count(f019_table, f019_added.ofd_id) is 0 then
                        set f019_orphan.refs to 0
                        set f019_orphan.open to no
                        set f019_table.ofds to list_set(f019_table.ofds, f019_added.ofd_id, f019_orphan)
                        set f019_table to free_id_push(f019_table, f019_added.ofd_id)
                    end
                end
            end
            give back {
                ok: no,
                table: f019_table,
                fd: -1,
                ofd: nothing,
                entry: nothing,
                reason: f019_installed.reason,
                errno: f019_installed.errno
            }
        end
        set f019_table to f019_installed.table
        give back {
            ok: yes,
            table: f019_table,
            fd: f019_alloc.fd,
            ofd: f019_installed.ofd,
            entry: f019_installed.ofd,
            ofd_id: f019_added.ofd_id,
            reason: "ok",
            errno: 0
        }
    end

    to table_open(f020_table, f020_path, f020_flags)
        give back table_open_kind(f020_table, f020_path, f020_flags, "file", 0)
    end

    to table_open_sized(f021_table, f021_path, f021_flags, f021_size)
        give back table_open_kind(f021_table, f021_path, f021_flags, "file", f021_size)
    end

    to table_close_internal(f022_table, f022_fd)
        set f022_got to table_get(f022_table, f022_fd)
        if f022_got.ok is no then
            give back {
                ok: no,
                table: f022_table,
                fd: f022_fd,
                ofd_id: -1,
                reason: f022_got.reason,
                errno: EBADF
            }
        end
        set f022_table to f022_got.table
        set f022_table.slots to list_set(f022_table.slots, f022_fd, nothing)
        set f022_dec to ofd_ref_dec(f022_table, f022_got.ofd.id)
        if f022_dec.ok is no then
            set f022_table.slots to list_set(f022_table.slots, f022_fd, f022_got.slot)
            give back {
                ok: no,
                table: f022_table,
                fd: f022_fd,
                ofd_id: -1,
                reason: f022_dec.reason,
                errno: EBADF
            }
        end
        set f022_table to f022_dec.table
        set f022_table.open_count to counter_add(f022_table.open_count, 0 - 1)
        give back {
            ok: yes,
            table: f022_table,
            fd: f022_fd,
            ofd_id: f022_got.ofd.id,
            refs: f022_dec.ofd.refs,
            reason: "ok",
            errno: 0
        }
    end

    to table_close(f023_table, f023_fd)
        set f023_res to table_close_internal(f023_table, f023_fd)
        if f023_res.ok is no then
            give back f023_res
        end
        set f023_table to f023_res.table
        set f023_table.close_count to counter_inc(f023_table.close_count)
        set f023_res.table to f023_table
        give back f023_res
    end

    to table_dup_min(f024_table, f024_oldfd, f024_min_fd)
        set f024_got to table_get(f024_table, f024_oldfd)
        if f024_got.ok is no then
            give back {
                ok: no,
                table: f024_table,
                fd: -1,
                oldfd: f024_oldfd,
                ofd_id: -1,
                reason: f024_got.reason,
                errno: EBADF
            }
        end
        if valid_integer(f024_min_fd, 0, f024_got.table.limit - 1) is no then
            give back {
                ok: no,
                table: f024_got.table,
                fd: -1,
                oldfd: f024_oldfd,
                ofd_id: -1,
                reason: "bad_min_fd",
                errno: EINVAL
            }
        end
        set f024_alloc to table_alloc_slot(f024_got.table, f024_min_fd)
        if f024_alloc.ok is no then
            give back {
                ok: no,
                table: f024_got.table,
                fd: -1,
                oldfd: f024_oldfd,
                ofd_id: -1,
                reason: f024_alloc.reason,
                errno: EMFILE
            }
        end
        set f024_installed to table_install(f024_got.table, f024_alloc.fd, f024_got.ofd.id, no)
        if f024_installed.ok is no then
            give back {
                ok: no,
                table: f024_installed.table,
                fd: -1,
                oldfd: f024_oldfd,
                ofd_id: -1,
                reason: f024_installed.reason,
                errno: f024_installed.errno
            }
        end
        set f024_table to f024_installed.table
        set f024_table.dup_count to counter_inc(f024_table.dup_count)
        give back {
            ok: yes,
            table: f024_table,
            fd: f024_alloc.fd,
            oldfd: f024_oldfd,
            ofd_id: f024_got.ofd.id,
            refs: f024_installed.ofd.refs,
            reason: "ok",
            errno: 0
        }
    end

    to table_dup_min_flags(f024b_table, f024b_oldfd, f024b_min_fd, f024b_flags)
        if f024b_flags is not 0 and f024b_flags is not O_CLOEXEC then
            give back {
                ok: no,
                table: f024b_table,
                fd: -1,
                oldfd: f024b_oldfd,
                ofd_id: -1,
                reason: "bad_flags",
                errno: EINVAL
            }
        end
        set f024b_dup to table_dup_min(f024b_table, f024b_oldfd, f024b_min_fd)
        if f024b_dup.ok is no then
            give back f024b_dup
        end
        set f024b_cloexec to no
        if f024b_flags is O_CLOEXEC then
            set f024b_cloexec to yes
            set f024b_tbl to f024b_dup.table
            set f024b_slot to f024b_tbl.slots[f024b_dup.fd]
            set f024b_slot.cloexec to yes
            set f024b_tbl.slots to list_set(f024b_tbl.slots, f024b_dup.fd, f024b_slot)
            set f024b_dup.table to f024b_tbl
        end
        set f024b_dup.cloexec to f024b_cloexec
        give back f024b_dup
    end

    to table_dup_cloexec(f024c_table, f024c_oldfd)
        give back table_dup_min_flags(f024c_table, f024c_oldfd, 0, O_CLOEXEC)
    end

    to table_dup(f025_table, f025_oldfd)
        give back table_dup_min(f025_table, f025_oldfd, 0)
    end

    to table_dup2(f026_table, f026_oldfd, f026_newfd)
        set f026_got to table_get(f026_table, f026_oldfd)
        if f026_got.ok is no then
            give back {
                ok: no,
                table: f026_table,
                fd: -1,
                oldfd: f026_oldfd,
                newfd: f026_newfd,
                ofd_id: -1,
                reason: f026_got.reason,
                errno: EBADF
            }
        end
        if valid_integer(f026_newfd, 0, f026_table.limit - 1) is no then
            give back {
                ok: no,
                table: f026_table,
                fd: -1,
                oldfd: f026_oldfd,
                newfd: f026_newfd,
                ofd_id: -1,
                reason: "bad_fd",
                errno: EBADF
            }
        end
        if f026_oldfd is f026_newfd then
            give back {
                ok: yes,
                table: f026_table,
                fd: f026_newfd,
                oldfd: f026_oldfd,
                newfd: f026_newfd,
                ofd_id: f026_got.ofd.id,
                refs: f026_got.ofd.refs,
                replaced: no,
                reason: "same_fd",
                errno: 0
            }
        end
        set f026_table to f026_got.table
        set f026_replaced to no
        if f026_table.slots[f026_newfd] is not nothing then
            set f026_replaced to yes
        end
        set f026_installed to table_install(f026_table, f026_newfd, f026_got.ofd.id, no)
        if f026_installed.ok is no then
            give back {
                ok: no,
                table: f026_installed.table,
                fd: -1,
                oldfd: f026_oldfd,
                newfd: f026_newfd,
                ofd_id: -1,
                reason: f026_installed.reason,
                errno: f026_installed.errno
            }
        end
        set f026_table to f026_installed.table
        set f026_table.dup2_count to counter_inc(f026_table.dup2_count)
        give back {
            ok: yes,
            table: f026_table,
            fd: f026_newfd,
            oldfd: f026_oldfd,
            newfd: f026_newfd,
            ofd_id: f026_got.ofd.id,
            refs: f026_installed.ofd.refs,
            replaced: f026_replaced,
            reason: "ok",
            errno: 0
        }
    end

    to table_dup3(f027_table, f027_oldfd, f027_newfd, f027_flags)
        if f027_flags is not 0 and f027_flags is not O_CLOEXEC then
            give back {
                ok: no,
                table: f027_table,
                fd: -1,
                oldfd: f027_oldfd,
                newfd: f027_newfd,
                ofd_id: -1,
                reason: "bad_flags",
                errno: EINVAL
            }
        end
        if f027_oldfd is f027_newfd then
            give back {
                ok: no,
                table: f027_table,
                fd: -1,
                oldfd: f027_oldfd,
                newfd: f027_newfd,
                ofd_id: -1,
                reason: "same_fd",
                errno: EINVAL
            }
        end
        set f027_got to table_get(f027_table, f027_oldfd)
        if f027_got.ok is no then
            give back {
                ok: no,
                table: f027_table,
                fd: -1,
                oldfd: f027_oldfd,
                newfd: f027_newfd,
                ofd_id: -1,
                reason: f027_got.reason,
                errno: EBADF
            }
        end
        if valid_integer(f027_newfd, 0, f027_table.limit - 1) is no then
            give back {
                ok: no,
                table: f027_table,
                fd: -1,
                oldfd: f027_oldfd,
                newfd: f027_newfd,
                ofd_id: -1,
                reason: "bad_fd",
                errno: EBADF
            }
        end
        set f027_table to f027_got.table
        set f027_replaced to no
        if f027_table.slots[f027_newfd] is not nothing then
            set f027_replaced to yes
        end
        set f027_installed to table_install(f027_table, f027_newfd, f027_got.ofd.id, flag_set(f027_flags, O_CLOEXEC))
        if f027_installed.ok is no then
            give back {
                ok: no,
                table: f027_installed.table,
                fd: -1,
                oldfd: f027_oldfd,
                newfd: f027_newfd,
                ofd_id: -1,
                reason: f027_installed.reason,
                errno: f027_installed.errno
            }
        end
        set f027_table to f027_installed.table
        set f027_table.dup3_count to counter_inc(f027_table.dup3_count)
        give back {
            ok: yes,
            table: f027_table,
            fd: f027_newfd,
            oldfd: f027_oldfd,
            newfd: f027_newfd,
            ofd_id: f027_got.ofd.id,
            refs: f027_installed.ofd.refs,
            replaced: f027_replaced,
            reason: "ok",
            errno: 0
        }
    end

    to table_set_cloexec(f028_table, f028_fd, f028_value)
        set f028_got to table_get(f028_table, f028_fd)
        if f028_got.ok is no then
            give back {
                ok: no,
                table: f028_table,
                fd: f028_fd,
                cloexec: no,
                reason: f028_got.reason,
                errno: EBADF
            }
        end
        if f028_value is not yes and f028_value is not no then
            give back {
                ok: no,
                table: f028_got.table,
                fd: f028_fd,
                cloexec: f028_got.slot.cloexec,
                reason: "bad_cloexec",
                errno: EINVAL
            }
        end
        set f028_slot to f028_got.slot
        set f028_slot.cloexec to f028_value
        set f028_table to f028_got.table
        set f028_table.slots to list_set(f028_table.slots, f028_fd, f028_slot)
        give back {
            ok: yes,
            table: f028_table,
            fd: f028_fd,
            cloexec: f028_slot.cloexec,
            reason: "ok",
            errno: 0
        }
    end

    to table_get_cloexec(f029_table, f029_fd)
        set f029_got to table_get(f029_table, f029_fd)
        if f029_got.ok is no then
            give back {
                ok: no,
                table: f029_table,
                fd: f029_fd,
                cloexec: no,
                reason: f029_got.reason,
                errno: EBADF
            }
        end
        give back {
            ok: yes,
            table: f029_got.table,
            fd: f029_fd,
            cloexec: f029_got.slot.cloexec,
            reason: "ok",
            errno: 0
        }
    end

    to table_lseek(f030_table, f030_fd, f030_delta, f030_whence)
        set f030_got to table_get(f030_table, f030_fd)
        if f030_got.ok is no then
            give back {
                ok: no,
                table: f030_table,
                fd: f030_fd,
                offset: -1,
                reason: f030_got.reason,
                errno: EBADF
            }
        end
        if f030_whence is not SEEK_SET then
            if f030_whence is not SEEK_CUR then
                if f030_whence is not SEEK_END then
                    give back {
                        ok: no,
                        table: f030_table,
                        fd: f030_fd,
                        offset: -1,
                        reason: "bad_whence",
                        errno: EINVAL
                    }
                end
            end
        end
        if is_whole_number(f030_delta) is no then
            give back {
                ok: no,
                table: f030_table,
                fd: f030_fd,
                offset: -1,
                reason: "bad_offset",
                errno: EINVAL
            }
        end
        set f030_new to -1
        if f030_whence is SEEK_SET then
            set f030_new to f030_delta
        else if f030_whence is SEEK_CUR then
            set f030_new to f030_got.ofd.offset + f030_delta
        else
            set f030_new to f030_got.ofd.size + f030_delta
        end
        if is_whole_number(f030_new) is no then
            give back {
                ok: no,
                table: f030_table,
                fd: f030_fd,
                offset: -1,
                reason: "bad_offset",
                errno: EINVAL
            }
        end
        if f030_new < 0 or f030_new > MAX_BYTES then
            give back {
                ok: no,
                table: f030_table,
                fd: f030_fd,
                offset: -1,
                reason: "bad_offset",
                errno: EINVAL
            }
        end
        set f030_ofd to f030_got.ofd
        set f030_ofd.offset to f030_new
        set f030_ofd.seeks to counter_inc(f030_ofd.seeks)
        set f030_table to f030_got.table
        set f030_table.ofds to list_set(f030_table.ofds, f030_ofd.id, f030_ofd)
        give back {
            ok: yes,
            table: f030_table,
            fd: f030_fd,
            offset: f030_new,
            reason: "ok",
            errno: 0
        }
    end

    to table_set_offset(f031_table, f031_fd, f031_offset)
        set f031_got to table_get(f031_table, f031_fd)
        if f031_got.ok is no then
            give back {
                ok: no,
                table: f031_table,
                fd: f031_fd,
                offset: -1,
                reason: f031_got.reason,
                errno: EBADF
            }
        end
        if valid_integer(f031_offset, 0, MAX_BYTES) is no then
            give back {
                ok: no,
                table: f031_table,
                fd: f031_fd,
                offset: -1,
                reason: "bad_offset",
                errno: EINVAL
            }
        end
        set f031_ofd to f031_got.ofd
        set f031_ofd.offset to f031_offset
        set f031_table to f031_got.table
        set f031_table.ofds to list_set(f031_table.ofds, f031_ofd.id, f031_ofd)
        give back {
            ok: yes,
            table: f031_table,
            fd: f031_fd,
            offset: f031_offset,
            reason: "ok",
            errno: 0
        }
    end

    to table_read(f032_table, f032_fd, f032_count)
        set f032_got to table_get(f032_table, f032_fd)
        if f032_got.ok is no then
            give back {
                ok: no,
                table: f032_table,
                fd: f032_fd,
                read: 0,
                offset: -1,
                reason: f032_got.reason,
                errno: EBADF
            }
        end
        if valid_integer(f032_count, 0, MAX_BYTES) is no then
            give back {
                ok: no,
                table: f032_got.table,
                fd: f032_fd,
                read: 0,
                offset: -1,
                reason: "bad_length",
                errno: EINVAL
            }
        end
        if f032_got.ofd.readable is no then
            give back {
                ok: no,
                table: f032_got.table,
                fd: f032_fd,
                read: 0,
                offset: f032_got.ofd.offset,
                reason: "not_readable",
                errno: EBADF
            }
        end
        set f032_ofd to f032_got.ofd
        set f032_start to f032_ofd.offset
        if f032_start < 0 then
            set f032_start to 0
        end
        set f032_avail to f032_ofd.size - f032_start
        if f032_avail < 0 then
            set f032_avail to 0
        end
        set f032_take to f032_count
        if f032_take > f032_avail then
            set f032_take to f032_avail
        end
        set f032_ofd.offset to f032_start + f032_take
        set f032_ofd.reads to counter_inc(f032_ofd.reads)
        set f032_table to f032_got.table
        set f032_table.ofds to list_set(f032_table.ofds, f032_ofd.id, f032_ofd)
        set f032_table.read_bytes to counter_add(f032_table.read_bytes, f032_take)
        give back {
            ok: yes,
            table: f032_table,
            fd: f032_fd,
            read: f032_take,
            offset: f032_ofd.offset,
            reason: "ok",
            errno: 0
        }
    end

    to table_write(f033_table, f033_fd, f033_count)
        set f033_got to table_get(f033_table, f033_fd)
        if f033_got.ok is no then
            give back {
                ok: no,
                table: f033_table,
                fd: f033_fd,
                written: 0,
                offset: -1,
                reason: f033_got.reason,
                errno: EBADF
            }
        end
        if valid_integer(f033_count, 0, MAX_BYTES) is no then
            give back {
                ok: no,
                table: f033_got.table,
                fd: f033_fd,
                written: 0,
                offset: -1,
                reason: "bad_length",
                errno: EINVAL
            }
        end
        if f033_got.ofd.writable is no then
            give back {
                ok: no,
                table: f033_got.table,
                fd: f033_fd,
                written: 0,
                offset: f033_got.ofd.offset,
                reason: "not_writable",
                errno: EBADF
            }
        end
        if f033_count is 0 then
            give back {
                ok: yes,
                table: f033_got.table,
                fd: f033_fd,
                written: 0,
                offset: f033_got.ofd.offset,
                reason: "ok",
                errno: 0
            }
        end
        set f033_ofd to f033_got.ofd
        set f033_start to f033_ofd.offset
        if f033_ofd.append is yes then
            set f033_start to f033_ofd.size
        end
        if f033_start < 0 then
            set f033_start to 0
        end
        set f033_end to f033_start + f033_count
        if f033_end < f033_start or f033_end > MAX_BYTES then
            give back {
                ok: no,
                table: f033_got.table,
                fd: f033_fd,
                written: 0,
                offset: f033_got.ofd.offset,
                reason: "bad_length",
                errno: EINVAL
            }
        end
        set f033_size to f033_ofd.size
        if f033_end > f033_size then
            set f033_size to f033_end
        end
        set f033_ofd.offset to f033_end
        set f033_ofd.size to f033_size
        set f033_ofd.writes to counter_inc(f033_ofd.writes)
        set f033_table to f033_got.table
        set f033_table.ofds to list_set(f033_table.ofds, f033_ofd.id, f033_ofd)
        set f033_table.write_bytes to counter_add(f033_table.write_bytes, f033_count)
        give back {
            ok: yes,
            table: f033_table,
            fd: f033_fd,
            written: f033_count,
            offset: f033_ofd.offset,
            reason: "ok",
            errno: 0
        }
    end

    to table_refs(f034_table, f034_fd)
        set f034_got to table_get(f034_table, f034_fd)
        if f034_got.ok is no then
            give back 0
        end
        give back f034_got.ofd.refs
    end

    to table_offset(f035_table, f035_fd)
        set f035_got to table_get(f035_table, f035_fd)
        if f035_got.ok is no then
            give back -1
        end
        give back f035_got.ofd.offset
    end

    to table_open_count(f036_table)
        give back f036_table.open_count
    end

    to table_ofd_count(f037_table)
        set f037_count to 0
        for each f037_ofd in f037_table.ofds
            if f037_ofd is not nothing then
                if f037_ofd.open is yes then
                    set f037_count to f037_count + 1
                end
            end
        end
        give back f037_count
    end

    to fdtable_new(f038_limit)
        give back table_new(f038_limit)
    end

    to fdt_new(f039_limit)
        give back table_new(f039_limit)
    end

    to new_fd_table(f040_limit)
        give back table_new(f040_limit)
    end

    to fd_alloc(f041_table, f041_path, f041_flags)
        give back table_open(f041_table, f041_path, f041_flags)
    end

    to fd_open(f042_table, f042_path, f042_flags)
        give back table_open(f042_table, f042_path, f042_flags)
    end

    to fd_get(f043_table, f043_fd)
        give back table_get(f043_table, f043_fd)
    end

    to fd_close(f044_table, f044_fd)
        give back table_close(f044_table, f044_fd)
    end

    to fd_dup(f045_table, f045_fd)
        give back table_dup(f045_table, f045_fd)
    end

    to fd_dup_min(f046_table, f046_fd, f046_min_fd)
        give back table_dup_min(f046_table, f046_fd, f046_min_fd)
    end

    to fd_dup_min_flags(f046b_table, f046b_fd, f046b_min_fd, f046b_flags)
        give back table_dup_min_flags(f046b_table, f046b_fd, f046b_min_fd, f046b_flags)
    end

    to fd_dupfd(f046c_table, f046c_fd, f046c_min_fd)
        give back table_dup_min(f046c_table, f046c_fd, f046c_min_fd)
    end

    to fd_dupfd_cloexec(f046d_table, f046d_fd, f046d_min_fd)
        give back table_dup_min_flags(f046d_table, f046d_fd, f046d_min_fd, O_CLOEXEC)
    end

    to fd_dup_cloexec(f046e_table, f046e_fd)
        give back table_dup_cloexec(f046e_table, f046e_fd)
    end

    to fd_dup2(f047_table, f047_oldfd, f047_newfd)
        give back table_dup2(f047_table, f047_oldfd, f047_newfd)
    end

    to fd_dup3(f048_table, f048_oldfd, f048_newfd, f048_flags)
        give back table_dup3(f048_table, f048_oldfd, f048_newfd, f048_flags)
    end

    to fd_set_cloexec(f049_table, f049_fd, f049_value)
        give back table_set_cloexec(f049_table, f049_fd, f049_value)
    end

    to fd_get_cloexec(f050_table, f050_fd)
        give back table_get_cloexec(f050_table, f050_fd)
    end

    to fd_set_offset(f051_table, f051_fd, f051_offset)
        give back table_set_offset(f051_table, f051_fd, f051_offset)
    end

    to fd_lseek(f052_table, f052_fd, f052_delta, f052_whence)
        give back table_lseek(f052_table, f052_fd, f052_delta, f052_whence)
    end

    to fd_read(f053_table, f053_fd, f053_count)
        give back table_read(f053_table, f053_fd, f053_count)
    end

    to fd_write(f054_table, f054_fd, f054_count)
        give back table_write(f054_table, f054_fd, f054_count)
    end

    to fd_ofd_release(f056_table, f056_ofd_id)
        give back table_ofd_release(f056_table, f056_ofd_id)
    end

    export all
end
