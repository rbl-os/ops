module SimPs2Keyboard
    constant PS2_DATA_PORT to 96
    constant PS2_STATUS_PORT to 100
    constant PS2_COMMAND_PORT to 100
    constant PS2_IRQ_KEYBOARD to 1
    constant PS2_IRQ_MOUSE to 12
    constant PS2_VECTOR_KEYBOARD to 33
    constant PS2_STATUS_OBF to 1
    constant PS2_STATUS_IBF to 2
    constant PS2_STATUS_SYS to 4
    constant PS2_STATUS_CMD to 8
    constant PS2_STATUS_KBD_LOCK to 16
    constant PS2_STATUS_OVERRUN to 64
    constant PS2_OUT_CAP to 1
    constant PS2_KBD_INBOX_CAP to 256
    constant PS2_KBD_SEND_CAP to 4096
    constant PS2_EVENT_CAP to 4096
    constant PS2_QUEUE_CAP to 4096
    constant PS2_QUEUE_ENTRY_CAP to 16
    constant PS2_SCAN_CAP to 4096
    constant PS2_TYPED_CAP to 65536
    constant PS2_PAUSE_CAP to 8
    constant PS2_CMD_READ_CONFIG to 32
    constant PS2_CMD_WRITE_CONFIG to 96
    constant PS2_CMD_SELF_TEST to 170
    constant PS2_CMD_IFACE_TEST to 171
    constant PS2_CMD_DISABLE_KBD to 173
    constant PS2_CMD_ENABLE_KBD to 174
    constant PS2_CMD_WRITE_KBD_OUT to 210
    constant PS2_CMD_WRITE_AUX_OUT to 211
    constant PS2_CMD_WRITE_KBD_IN to 212
    constant PS2_CMD_RESET to 255
    constant PS2_ACK to 250
    constant PS2_BAT to 170
    constant PS2_SELFTEST_OK to 85
    constant PS2_IFACE_OK to 0
    constant PS2_SCANCODE_SET to 2
    constant PS2_PREFIX_EXTENDED to 224
    constant PS2_PREFIX_EXTENDED_SET1 to 224
    constant PS2_PREFIX_BREAK_SET2 to 240
    constant PS2_PREFIX_PAUSE to 225
    constant KBD_LED_SCROLL to 1
    constant KBD_LED_NUM to 2
    constant KBD_LED_CAPS to 4
    to pk_list_set(h1_items, h1_index, h1_value)
        if is_list(h1_items) is no then
            set h1_items to []
        end
        set h1_out to []
        set h1_i to 0
        for each h1_item in h1_items
            if h1_i is h1_index then
                set h1_out to push(h1_out, h1_value)
            else
                set h1_out to push(h1_out, h1_item)
            end
            set h1_i to h1_i + 1
        end
        give back h1_out
    end
    to pk_zero_list(h2_count, h2_fill)
        if is_number(h2_count) is no then
            set h2_count to 0
        else
            if floor(h2_count) is not h2_count then
                set h2_count to 0
            end
        end
        if h2_count < 0 then
            set h2_count to 0
        end
        set h2_out to []
        repeat h2_count times
            set h2_out to push(h2_out, h2_fill)
        end
        give back h2_out
    end
    to pk_pop(h3_items)
        if is_list(h3_items) is no then
            set h3_items to []
        end
        if length(h3_items) is 0 then
            give back {ok: no, value: "", items: h3_items, reason: "empty"}
        end
        set h3_value to h3_items[0]
        set h3_rest to []
        set h3_i to 1
        while h3_i < length(h3_items)
            set h3_rest to push(h3_rest, h3_items[h3_i])
            set h3_i to h3_i + 1
        end
        give back {ok: yes, value: h3_value, items: h3_rest, reason: "ok"}
    end
    to pk_clamped_index(ci_value, ci_total)
        set ci_index to ci_value
        if is_number(ci_index) is no then
            set ci_index to 0
        else
            if floor(ci_index) is not ci_index then
                set ci_index to 0
            end
        end
        if ci_index < 0 then
            set ci_index to 0
        end
        if ci_index > ci_total then
            set ci_index to ci_total
        end
        give back ci_index
    end
    to pk_ensure_list(el_value)
        if is_list(el_value) is yes then
            give back el_value
        end
        give back []
    end
    to pk_ensure_text(et_value)
        if is_text(et_value) is yes then
            give back et_value
        end
        give back ""
    end
    to pk_ensure_count(ec_value)
        if is_number(ec_value) is no then
            give back 0
        end
        if floor(ec_value) is not ec_value then
            give back 0
        end
        if ec_value < 0 then
            give back 0
        end
        give back ec_value
    end
    to pk_cap_text(ct_value, ct_cap)
        set ct_text to pk_ensure_text(ct_value)
        set ct_cap to pk_ensure_count(ct_cap)
        if length(ct_text) > ct_cap then
            give back text.slice(ct_text, 0, ct_cap)
        end
        give back ct_text
    end
    to pk_is_byte(h5b_value)
        if is_number(h5b_value) is no then
            give back no
        end
        if h5b_value < 0 then
            give back no
        end
        if h5b_value > 255 then
            give back no
        end
        if floor(h5b_value) is not h5b_value then
            give back no
        end
        give back yes
    end
    to pk_byte_list(bl_value)
        if is_list(bl_value) is no then
            give back {ok: no, items: []}
        end
        if length(bl_value) > PS2_PAUSE_CAP then
            give back {ok: no, items: []}
        end
        set bl_items to []
        set bl_i to 0
        while bl_i < length(bl_value)
            if pk_is_byte(bl_value[bl_i]) is no then
                give back {ok: no, items: []}
            end
            set bl_items to push(bl_items, bl_value[bl_i])
            set bl_i to bl_i + 1
        end
        give back {ok: yes, items: bl_items}
    end
    to pk_pause_sane(ps_keyboard)
        set ps_remaining to pk_ensure_count(ps_keyboard.pause_remaining)
        set ps_expected_result to pk_byte_list(ps_keyboard.pause_expected)
        set ps_buffer_result to pk_byte_list(ps_keyboard.pause_buffer)
        set ps_seq_result to pk_byte_list(ps_keyboard.pause_seq)
        set ps_expected to ps_expected_result.items
        set ps_buffer to ps_buffer_result.items
        set ps_seq to ps_seq_result.items
        set ps_valid to yes
        if ps_remaining > PS2_PAUSE_CAP then
            set ps_valid to no
        end
        if ps_expected_result.ok is no or ps_buffer_result.ok is no then
            set ps_valid to no
        end
        if ps_remaining is 0 then
            set ps_expected to []
            set ps_buffer to []
            set ps_seq to []
        else
            if ps_remaining is not length(ps_expected) then
                set ps_valid to no
            end
            if length(ps_buffer) + ps_remaining > PS2_PAUSE_CAP then
                set ps_valid to no
            end
            if ps_seq_result.ok is no then
                set ps_valid to no
            end
            if length(ps_seq) > 0 then
                if length(ps_seq) is not length(ps_buffer) + ps_remaining then
                    set ps_valid to no
                end
                set ps_i to 0
                while ps_i < length(ps_buffer) and ps_i < length(ps_seq)
                    if ps_buffer[ps_i] is not ps_seq[ps_i] then
                        set ps_valid to no
                    end
                    set ps_i to ps_i + 1
                end
                set ps_j to 0
                while ps_j < length(ps_expected) and length(ps_buffer) + ps_j < length(ps_seq)
                    if ps_seq[length(ps_buffer) + ps_j] is not ps_expected[ps_j] then
                        set ps_valid to no
                    end
                    set ps_j to ps_j + 1
                end
            end
        end
        if ps_valid is no then
            set ps_remaining to 0
            set ps_expected to []
            set ps_buffer to []
            set ps_seq to []
        end
        set ps_keyboard.pause_remaining to ps_remaining
        set ps_keyboard.pause_expected to ps_expected
        set ps_keyboard.pause_buffer to ps_buffer
        set ps_keyboard.pause_seq to ps_seq
        give back ps_keyboard
    end
    to pk_queue_pending(h3q_keyboard)
        set h3q_queue to pk_ensure_list(h3q_keyboard.queue)
        set h3q_keyboard.queue to h3q_queue
        set h3q_total to length(h3q_queue)
        set h3q_index to pk_clamped_index(h3q_keyboard.queue_index, h3q_total)
        give back h3q_total - h3q_index
    end
    to pk_queue_compact(h3c_keyboard)
        set h3c_queue to pk_ensure_list(h3c_keyboard.queue)
        set h3c_keyboard.queue to h3c_queue
        set h3c_total to length(h3c_queue)
        set h3c_index to pk_clamped_index(h3c_keyboard.queue_index, h3c_total)
        if h3c_index <= 0 then
            set h3c_keyboard.queue_index to 0
            give back h3c_keyboard
        end
        set h3c_rest to []
        set h3c_i to h3c_index
        while h3c_i < h3c_total
            set h3c_rest to push(h3c_rest, h3c_queue[h3c_i])
            set h3c_i to h3c_i + 1
        end
        set h3c_keyboard.queue to h3c_rest
        set h3c_keyboard.queue_index to 0
        give back h3c_keyboard
    end
    to pk_queue_admit(qa_keyboard, qa_text)
        set qa_text to pk_cap_text(qa_text, PS2_QUEUE_ENTRY_CAP)
        set qa_keyboard to pk_queue_compact(qa_keyboard)
        if length(qa_keyboard.queue) < PS2_QUEUE_CAP then
            set qa_keyboard.queue to push(qa_keyboard.queue, qa_text)
            give back {ok: yes, keyboard: qa_keyboard, evicted: no, reason: "ok"}
        end
        set qa_index to pk_clamped_index(qa_keyboard.queue_index, length(qa_keyboard.queue))
        set qa_rest to []
        set qa_i to qa_index
        if qa_i < length(qa_keyboard.queue) then
            set qa_i to qa_i + 1
        end
        while qa_i < length(qa_keyboard.queue)
            set qa_rest to push(qa_rest, qa_keyboard.queue[qa_i])
            set qa_i to qa_i + 1
        end
        set qa_keyboard.queue to push(qa_rest, qa_text)
        set qa_keyboard.queue_index to 0
        give back {ok: yes, keyboard: qa_keyboard, evicted: yes, reason: "evicted"}
    end
    to pk_valid_bit_index(vi_index)
        if is_number(vi_index) is no then
            give back no
        end
        if floor(vi_index) is not vi_index then
            give back no
        end
        if vi_index < 0 then
            give back no
        end
        if vi_index > 63 then
            give back no
        end
        give back yes
    end
    to pk_valid_mask(vm_mask)
        if is_number(vm_mask) is no then
            give back no
        end
        if floor(vm_mask) is not vm_mask then
            give back no
        end
        if vm_mask < 0 then
            give back no
        end
        give back yes
    end
    to pk_is_bool(ib_value)
        if ib_value is yes then
            give back yes
        end
        if ib_value is no then
            give back yes
        end
        give back no
    end
    to pk_is_count(ic_value)
        if is_number(ic_value) is no then
            give back no
        end
        if floor(ic_value) is not ic_value then
            give back no
        end
        if ic_value < 0 then
            give back no
        end
        give back yes
    end
    to pk_normalize_flag(nf_value)
        if nf_value is yes then
            give back yes
        end
        if nf_value is 1 then
            give back yes
        end
        if nf_value is "yes" then
            give back yes
        end
        if nf_value is "true" then
            give back yes
        end
        give back no
    end
    to pk_normalize_flags(nfs_flags)
        set nfs_out to []
        if is_list(nfs_flags) is no then
            give back nfs_out
        end
        set nfs_i to 0
        while nfs_i < length(nfs_flags) and nfs_i < PS2_SCAN_CAP
            set nfs_out to push(nfs_out, pk_normalize_flag(nfs_flags[nfs_i]))
            set nfs_i to nfs_i + 1
        end
        give back nfs_out
    end
    to pk_head_list(hl_items, hl_cap)
        set hl_items to pk_ensure_list(hl_items)
        set hl_cap to pk_ensure_count(hl_cap)
        set hl_out to []
        set hl_i to 0
        while hl_i < length(hl_items) and hl_i < hl_cap
            set hl_out to push(hl_out, hl_items[hl_i])
            set hl_i to hl_i + 1
        end
        give back hl_out
    end
    to pk_tail_list(tl_items, tl_start)
        set tl_items to pk_ensure_list(tl_items)
        set tl_out to []
        set tl_i to pk_clamped_index(tl_start, length(tl_items))
        while tl_i < length(tl_items)
            set tl_out to push(tl_out, tl_items[tl_i])
            set tl_i to tl_i + 1
        end
        give back tl_out
    end
    to pk_requeue_list(rq_pending, rq_index, rq_replay)
        set rq_pending to pk_ensure_list(rq_pending)
        set rq_replay to pk_ensure_list(rq_replay)
        set rq_out to []
        set rq_i to 0
        while rq_i < length(rq_replay)
            set rq_out to push(rq_out, rq_replay[rq_i])
            set rq_i to rq_i + 1
        end
        set rq_j to pk_clamped_index(rq_index, length(rq_pending))
        while rq_j < length(rq_pending)
            set rq_out to push(rq_out, rq_pending[rq_j])
            set rq_j to rq_j + 1
        end
        give back rq_out
    end
    to pk_byte_wrap(bw_value)
        if is_number(bw_value) is no then
            give back bw_value
        end
        if floor(bw_value) is not bw_value then
            give back bw_value
        end
        set bw_mod to floor(bw_value) % 256
        if bw_mod < 0 then
            set bw_mod to bw_mod + 256
        end
        give back bw_mod
    end
    to pk_set_bit(h4_mask, h4_index, h4_on)
        if pk_valid_mask(h4_mask) is no then
            give back h4_mask
        end
        if pk_valid_bit_index(h4_index) is no then
            give back h4_mask
        end
        set h4_place to 1
        repeat h4_index times
            set h4_place to h4_place * 2
        end
        set h4_bit to floor(h4_mask / h4_place) % 2
        if h4_on is 1 then
            if h4_bit is 0 then
                give back h4_mask + h4_place
            end
        else
            if h4_bit is 1 then
                give back h4_mask - h4_place
            end
        end
        give back h4_mask
    end
    to pk_bit_value(h5_mask, h5_index)
        if pk_valid_mask(h5_mask) is no then
            give back 0
        end
        if pk_valid_bit_index(h5_index) is no then
            give back 0
        end
        set h5_place to 1
        repeat h5_index times
            set h5_place to h5_place * 2
        end
        give back floor(h5_mask / h5_place) % 2
    end
    to pk_is_letter_name(h6_name)
        if is_text(h6_name) is no then
            give back no
        end
        if length(h6_name) is not 1 then
            give back no
        end
        set h6_bytes to bytes_from_text(h6_name)
        if length(h6_bytes) < 1 then
            give back no
        end
        if h6_bytes[0] >= 97 and h6_bytes[0] <= 122 then
            give back yes
        end
        give back no
    end
    to pk_base_char(h7_name)
        if is_text(h7_name) is no then
            give back ""
        end
        if h7_name is "space" then
            give back " "
        end
        if h7_name is "enter" then
            give back "\n"
        end
        if h7_name is "tab" then
            give back "\t"
        end
        if h7_name is "keypad_enter" then
            give back "\n"
        end
        if h7_name is "keypad_0" then
            give back "0"
        end
        if h7_name is "keypad_1" then
            give back "1"
        end
        if h7_name is "keypad_2" then
            give back "2"
        end
        if h7_name is "keypad_3" then
            give back "3"
        end
        if h7_name is "keypad_4" then
            give back "4"
        end
        if h7_name is "keypad_5" then
            give back "5"
        end
        if h7_name is "keypad_6" then
            give back "6"
        end
        if h7_name is "keypad_7" then
            give back "7"
        end
        if h7_name is "keypad_8" then
            give back "8"
        end
        if h7_name is "keypad_9" then
            give back "9"
        end
        if h7_name is "keypad_decimal" then
            give back "."
        end
        if h7_name is "keypad_add" then
            give back "+"
        end
        if h7_name is "keypad_sub" then
            give back "-"
        end
        if h7_name is "keypad_mul" then
            give back "*"
        end
        if h7_name is "keypad_div" then
            give back "/"
        end
        if length(h7_name) is 1 then
            give back h7_name
        end
        give back ""
    end
    to pk_shift_char(h8_name)
        if pk_is_letter_name(h8_name) is yes then
            give back uppercase(h8_name)
        end
        if h8_name is "1" then
            give back "!"
        end
        if h8_name is "2" then
            give back "@"
        end
        if h8_name is "3" then
            give back "#"
        end
        if h8_name is "4" then
            give back "$"
        end
        if h8_name is "5" then
            give back "%"
        end
        if h8_name is "6" then
            give back "^"
        end
        if h8_name is "7" then
            give back "&"
        end
        if h8_name is "8" then
            give back "*"
        end
        if h8_name is "9" then
            give back "("
        end
        if h8_name is "0" then
            give back ")"
        end
        if h8_name is "`" then
            give back "~"
        end
        if h8_name is "-" then
            give back "_"
        end
        if h8_name is "=" then
            give back "+"
        end
        if h8_name is "[" then
            give back "{"
        end
        if h8_name is "]" then
            give back "}"
        end
        if h8_name is "\\" then
            give back "|"
        end
        if h8_name is ";" then
            give back ":"
        end
        if h8_name is "'" then
            give back "\""
        end
        if h8_name is "," then
            give back "<"
        end
        if h8_name is "." then
            give back ">"
        end
        if h8_name is "/" then
            give back "?"
        end
        if h8_name is "space" then
            give back " "
        end
        if h8_name is "enter" then
            give back "\n"
        end
        if h8_name is "tab" then
            give back "\t"
        end
        if h8_name is "keypad_enter" then
            give back "\n"
        end
        give back ""
    end
    to pk_set2_names()
        set n1 to pk_zero_list(128, "")
        set n1 to pk_list_set(n1, 1, "f9")
        set n1 to pk_list_set(n1, 3, "f5")
        set n1 to pk_list_set(n1, 4, "f3")
        set n1 to pk_list_set(n1, 5, "f1")
        set n1 to pk_list_set(n1, 6, "f2")
        set n1 to pk_list_set(n1, 7, "f12")
        set n1 to pk_list_set(n1, 9, "f10")
        set n1 to pk_list_set(n1, 10, "f8")
        set n1 to pk_list_set(n1, 11, "f6")
        set n1 to pk_list_set(n1, 12, "f4")
        set n1 to pk_list_set(n1, 13, "tab")
        set n1 to pk_list_set(n1, 14, "`")
        set n1 to pk_list_set(n1, 17, "left_alt")
        set n1 to pk_list_set(n1, 18, "left_shift")
        set n1 to pk_list_set(n1, 20, "left_ctrl")
        set n1 to pk_list_set(n1, 21, "q")
        set n1 to pk_list_set(n1, 22, "1")
        set n1 to pk_list_set(n1, 26, "z")
        set n1 to pk_list_set(n1, 27, "s")
        set n1 to pk_list_set(n1, 28, "a")
        set n1 to pk_list_set(n1, 29, "w")
        set n1 to pk_list_set(n1, 30, "2")
        set n1 to pk_list_set(n1, 33, "c")
        set n1 to pk_list_set(n1, 34, "x")
        set n1 to pk_list_set(n1, 35, "d")
        set n1 to pk_list_set(n1, 36, "e")
        set n1 to pk_list_set(n1, 37, "4")
        set n1 to pk_list_set(n1, 38, "3")
        set n1 to pk_list_set(n1, 41, "space")
        set n1 to pk_list_set(n1, 42, "v")
        set n1 to pk_list_set(n1, 43, "f")
        set n1 to pk_list_set(n1, 44, "t")
        set n1 to pk_list_set(n1, 45, "r")
        set n1 to pk_list_set(n1, 46, "5")
        set n1 to pk_list_set(n1, 49, "n")
        set n1 to pk_list_set(n1, 50, "b")
        set n1 to pk_list_set(n1, 51, "h")
        set n1 to pk_list_set(n1, 52, "g")
        set n1 to pk_list_set(n1, 53, "y")
        set n1 to pk_list_set(n1, 54, "6")
        set n1 to pk_list_set(n1, 58, "m")
        set n1 to pk_list_set(n1, 59, "j")
        set n1 to pk_list_set(n1, 60, "u")
        set n1 to pk_list_set(n1, 61, "7")
        set n1 to pk_list_set(n1, 62, "8")
        set n1 to pk_list_set(n1, 65, ",")
        set n1 to pk_list_set(n1, 66, "k")
        set n1 to pk_list_set(n1, 67, "i")
        set n1 to pk_list_set(n1, 68, "o")
        set n1 to pk_list_set(n1, 69, "0")
        set n1 to pk_list_set(n1, 70, "9")
        set n1 to pk_list_set(n1, 73, ".")
        set n1 to pk_list_set(n1, 74, "/")
        set n1 to pk_list_set(n1, 75, "l")
        set n1 to pk_list_set(n1, 76, ";")
        set n1 to pk_list_set(n1, 77, "p")
        set n1 to pk_list_set(n1, 78, "-")
        set n1 to pk_list_set(n1, 82, "'")
        set n1 to pk_list_set(n1, 84, "[")
        set n1 to pk_list_set(n1, 85, "=")
        set n1 to pk_list_set(n1, 88, "caps_lock")
        set n1 to pk_list_set(n1, 89, "right_shift")
        set n1 to pk_list_set(n1, 90, "enter")
        set n1 to pk_list_set(n1, 91, "]")
        set n1 to pk_list_set(n1, 93, "\\")
        set n1 to pk_list_set(n1, 102, "backspace")
        set n1 to pk_list_set(n1, 118, "escape")
        set n1 to pk_list_set(n1, 119, "num_lock")
        set n1 to pk_list_set(n1, 126, "scroll_lock")
        set n1 to pk_list_set(n1, 105, "keypad_1")
        set n1 to pk_list_set(n1, 107, "keypad_4")
        set n1 to pk_list_set(n1, 108, "keypad_7")
        set n1 to pk_list_set(n1, 112, "keypad_0")
        set n1 to pk_list_set(n1, 113, "keypad_decimal")
        set n1 to pk_list_set(n1, 114, "keypad_2")
        set n1 to pk_list_set(n1, 115, "keypad_5")
        set n1 to pk_list_set(n1, 116, "keypad_6")
        set n1 to pk_list_set(n1, 117, "keypad_8")
        set n1 to pk_list_set(n1, 121, "keypad_add")
        set n1 to pk_list_set(n1, 122, "keypad_3")
        set n1 to pk_list_set(n1, 123, "keypad_sub")
        set n1 to pk_list_set(n1, 124, "keypad_mul")
        set n1 to pk_list_set(n1, 125, "keypad_9")
        give back n1
    end
    to pk_set1_keypad_names()
        set p1 to pk_zero_list(128, "")
        set p1 to pk_list_set(p1, 71, "keypad_7")
        set p1 to pk_list_set(p1, 72, "keypad_8")
        set p1 to pk_list_set(p1, 73, "keypad_9")
        set p1 to pk_list_set(p1, 75, "keypad_4")
        set p1 to pk_list_set(p1, 76, "keypad_5")
        set p1 to pk_list_set(p1, 77, "keypad_6")
        set p1 to pk_list_set(p1, 79, "keypad_1")
        set p1 to pk_list_set(p1, 80, "keypad_2")
        set p1 to pk_list_set(p1, 81, "keypad_3")
        set p1 to pk_list_set(p1, 82, "keypad_0")
        set p1 to pk_list_set(p1, 83, "keypad_decimal")
        give back p1
    end
    to pk_set2_ext_names()
        set e1 to pk_zero_list(128, "")
        set e1 to pk_list_set(e1, 17, "right_alt")
        set e1 to pk_list_set(e1, 20, "right_ctrl")
        set e1 to pk_list_set(e1, 31, "left_gui")
        set e1 to pk_list_set(e1, 39, "right_gui")
        set e1 to pk_list_set(e1, 47, "menu")
        set e1 to pk_list_set(e1, 74, "keypad_div")
        set e1 to pk_list_set(e1, 90, "keypad_enter")
        set e1 to pk_list_set(e1, 105, "end")
        set e1 to pk_list_set(e1, 107, "left")
        set e1 to pk_list_set(e1, 108, "home")
        set e1 to pk_list_set(e1, 112, "insert")
        set e1 to pk_list_set(e1, 113, "delete")
        set e1 to pk_list_set(e1, 114, "down")
        set e1 to pk_list_set(e1, 115, "clear")
        set e1 to pk_list_set(e1, 116, "right")
        set e1 to pk_list_set(e1, 117, "up")
        set e1 to pk_list_set(e1, 122, "page_down")
        set e1 to pk_list_set(e1, 125, "page_up")
        give back e1
    end
    to pk_set1_names()
        set s1 to pk_zero_list(128, "")
        set s1 to pk_list_set(s1, 1, "escape")
        set s1 to pk_list_set(s1, 2, "1")
        set s1 to pk_list_set(s1, 3, "2")
        set s1 to pk_list_set(s1, 4, "3")
        set s1 to pk_list_set(s1, 5, "4")
        set s1 to pk_list_set(s1, 6, "5")
        set s1 to pk_list_set(s1, 7, "6")
        set s1 to pk_list_set(s1, 8, "7")
        set s1 to pk_list_set(s1, 9, "8")
        set s1 to pk_list_set(s1, 10, "9")
        set s1 to pk_list_set(s1, 11, "0")
        set s1 to pk_list_set(s1, 12, "-")
        set s1 to pk_list_set(s1, 13, "=")
        set s1 to pk_list_set(s1, 14, "backspace")
        set s1 to pk_list_set(s1, 15, "tab")
        set s1 to pk_list_set(s1, 16, "q")
        set s1 to pk_list_set(s1, 17, "w")
        set s1 to pk_list_set(s1, 18, "e")
        set s1 to pk_list_set(s1, 19, "r")
        set s1 to pk_list_set(s1, 20, "t")
        set s1 to pk_list_set(s1, 21, "y")
        set s1 to pk_list_set(s1, 22, "u")
        set s1 to pk_list_set(s1, 23, "i")
        set s1 to pk_list_set(s1, 24, "o")
        set s1 to pk_list_set(s1, 25, "p")
        set s1 to pk_list_set(s1, 26, "[")
        set s1 to pk_list_set(s1, 27, "]")
        set s1 to pk_list_set(s1, 28, "enter")
        set s1 to pk_list_set(s1, 29, "left_ctrl")
        set s1 to pk_list_set(s1, 30, "a")
        set s1 to pk_list_set(s1, 31, "s")
        set s1 to pk_list_set(s1, 32, "d")
        set s1 to pk_list_set(s1, 33, "f")
        set s1 to pk_list_set(s1, 34, "g")
        set s1 to pk_list_set(s1, 35, "h")
        set s1 to pk_list_set(s1, 36, "j")
        set s1 to pk_list_set(s1, 37, "k")
        set s1 to pk_list_set(s1, 38, "l")
        set s1 to pk_list_set(s1, 39, ";")
        set s1 to pk_list_set(s1, 40, "'")
        set s1 to pk_list_set(s1, 41, "`")
        set s1 to pk_list_set(s1, 42, "left_shift")
        set s1 to pk_list_set(s1, 43, "\\")
        set s1 to pk_list_set(s1, 44, "z")
        set s1 to pk_list_set(s1, 45, "x")
        set s1 to pk_list_set(s1, 46, "c")
        set s1 to pk_list_set(s1, 47, "v")
        set s1 to pk_list_set(s1, 48, "b")
        set s1 to pk_list_set(s1, 49, "n")
        set s1 to pk_list_set(s1, 50, "m")
        set s1 to pk_list_set(s1, 51, ",")
        set s1 to pk_list_set(s1, 52, ".")
        set s1 to pk_list_set(s1, 53, "/")
        set s1 to pk_list_set(s1, 54, "right_shift")
        set s1 to pk_list_set(s1, 55, "keypad_mul")
        set s1 to pk_list_set(s1, 56, "left_alt")
        set s1 to pk_list_set(s1, 57, "space")
        set s1 to pk_list_set(s1, 58, "caps_lock")
        set s1 to pk_list_set(s1, 59, "f1")
        set s1 to pk_list_set(s1, 60, "f2")
        set s1 to pk_list_set(s1, 61, "f3")
        set s1 to pk_list_set(s1, 62, "f4")
        set s1 to pk_list_set(s1, 63, "f5")
        set s1 to pk_list_set(s1, 64, "f6")
        set s1 to pk_list_set(s1, 65, "f7")
        set s1 to pk_list_set(s1, 66, "f8")
        set s1 to pk_list_set(s1, 67, "f9")
        set s1 to pk_list_set(s1, 68, "f10")
        set s1 to pk_list_set(s1, 69, "num_lock")
        set s1 to pk_list_set(s1, 70, "scroll_lock")
        set s1 to pk_list_set(s1, 71, "home")
        set s1 to pk_list_set(s1, 72, "up")
        set s1 to pk_list_set(s1, 73, "page_up")
        set s1 to pk_list_set(s1, 74, "keypad_sub")
        set s1 to pk_list_set(s1, 75, "left")
        set s1 to pk_list_set(s1, 76, "clear")
        set s1 to pk_list_set(s1, 77, "right")
        set s1 to pk_list_set(s1, 78, "keypad_add")
        set s1 to pk_list_set(s1, 79, "end")
        set s1 to pk_list_set(s1, 80, "down")
        set s1 to pk_list_set(s1, 81, "page_down")
        set s1 to pk_list_set(s1, 82, "insert")
        set s1 to pk_list_set(s1, 83, "delete")
        set s1 to pk_list_set(s1, 87, "f11")
        set s1 to pk_list_set(s1, 88, "f12")
        give back s1
    end
    to pk_set1_ext_names()
        set x1 to pk_zero_list(128, "")
        set x1 to pk_list_set(x1, 28, "keypad_enter")
        set x1 to pk_list_set(x1, 29, "right_ctrl")
        set x1 to pk_list_set(x1, 53, "keypad_div")
        set x1 to pk_list_set(x1, 56, "right_alt")
        set x1 to pk_list_set(x1, 71, "home")
        set x1 to pk_list_set(x1, 72, "up")
        set x1 to pk_list_set(x1, 73, "page_up")
        set x1 to pk_list_set(x1, 75, "left")
        set x1 to pk_list_set(x1, 77, "right")
        set x1 to pk_list_set(x1, 79, "end")
        set x1 to pk_list_set(x1, 80, "down")
        set x1 to pk_list_set(x1, 81, "page_down")
        set x1 to pk_list_set(x1, 82, "insert")
        set x1 to pk_list_set(x1, 83, "delete")
        set x1 to pk_list_set(x1, 91, "left_gui")
        set x1 to pk_list_set(x1, 92, "right_gui")
        set x1 to pk_list_set(x1, 93, "menu")
        give back x1
    end
    to controller_new()
        give back {kind: "i8042", config: 0, out: [], out_index: 0, response_flags: [], pending: "", command_count: 0, data_writes: 0, commands: 0, reads: 0, writes: 0, irqs: 0, dropped: 0, acks: 0, irq_level: 0, overrun: no, bat_pending: no, irq_enabled: no, keyboard_enabled: yes, aux_enabled: no, self_test_ok: no, last_command: 0, last_was_command: no}
    end
    to new_controller()
        give back controller_new()
    end
    to ps2_new()
        give back controller_new()
    end
    to pk_is_controller(pc_value)
        if pc_value is nothing then
            give back no
        end
        if is_list(pc_value) is yes then
            give back no
        end
        if is_text(pc_value) is yes then
            give back no
        end
        if is_number(pc_value) is yes then
            give back no
        end
        if pc_value is yes then
            give back no
        end
        if pc_value is no then
            give back no
        end
        if pc_value.kind is not "i8042" then
            give back no
        end
        if is_list(pc_value.out) is no then
            give back no
        end
        if is_list(pc_value.response_flags) is no then
            give back no
        end
        if is_text(pc_value.pending) is no then
            give back no
        end
        if pk_is_count(pc_value.config) is no then
            give back no
        end
        if pk_is_count(pc_value.out_index) is no then
            give back no
        end
        if pk_is_count(pc_value.command_count) is no then
            give back no
        end
        if pk_is_count(pc_value.data_writes) is no then
            give back no
        end
        if pk_is_count(pc_value.commands) is no then
            give back no
        end
        if pk_is_count(pc_value.reads) is no then
            give back no
        end
        if pk_is_count(pc_value.writes) is no then
            give back no
        end
        if pk_is_count(pc_value.irqs) is no then
            give back no
        end
        if pk_is_count(pc_value.dropped) is no then
            give back no
        end
        if pk_is_count(pc_value.acks) is no then
            give back no
        end
        if pk_is_count(pc_value.irq_level) is no then
            give back no
        end
        if pk_is_count(pc_value.last_command) is no then
            give back no
        end
        if pk_is_bool(pc_value.overrun) is no then
            give back no
        end
        if pk_is_bool(pc_value.bat_pending) is no then
            give back no
        end
        if pk_is_bool(pc_value.irq_enabled) is no then
            give back no
        end
        if pk_is_bool(pc_value.keyboard_enabled) is no then
            give back no
        end
        if pk_is_bool(pc_value.aux_enabled) is no then
            give back no
        end
        if pk_is_bool(pc_value.self_test_ok) is no then
            give back no
        end
        if pk_is_bool(pc_value.last_was_command) is no then
            give back no
        end
        give back yes
    end
    to pk_controller_shape(cs_value)
        if cs_value is nothing then
            give back no
        end
        if is_list(cs_value) is yes then
            give back no
        end
        if is_text(cs_value) is yes then
            give back no
        end
        if is_number(cs_value) is yes then
            give back no
        end
        if cs_value is yes then
            give back no
        end
        if cs_value is no then
            give back no
        end
        if cs_value.kind is not "i8042" then
            give back no
        end
        give back yes
    end
    to pk_controller_sane(cs_value)
        if pk_controller_shape(cs_value) is no then
            give back controller_new()
        end
        set cs_value.config to pk_byte_wrap(pk_ensure_count(cs_value.config))
        set cs_value.pending to pk_ensure_text(cs_value.pending)
        set cs_value.command_count to pk_ensure_count(cs_value.command_count)
        set cs_value.data_writes to pk_ensure_count(cs_value.data_writes)
        set cs_value.commands to pk_ensure_count(cs_value.commands)
        set cs_value.reads to pk_ensure_count(cs_value.reads)
        set cs_value.writes to pk_ensure_count(cs_value.writes)
        set cs_value.irqs to pk_ensure_count(cs_value.irqs)
        set cs_value.dropped to pk_ensure_count(cs_value.dropped)
        set cs_value.acks to pk_ensure_count(cs_value.acks)
        set cs_value.irq_level to pk_ensure_count(cs_value.irq_level)
        set cs_value.last_command to pk_ensure_count(cs_value.last_command)
        set cs_value.out to pk_ensure_list(cs_value.out)
        set cs_value.response_flags to pk_ensure_list(cs_value.response_flags)
        set cs_flags_aligned to no
        set cs_was_desynced to no
        if length(cs_value.out) is length(cs_value.response_flags) then
            set cs_flags_aligned to yes
        else
            set cs_was_desynced to yes
        end
        if length(cs_value.out) > PS2_SCAN_CAP then
            set cs_out_scan_excess to length(cs_value.out) - PS2_SCAN_CAP
            set cs_value.out to pk_head_list(cs_value.out, PS2_SCAN_CAP)
            set cs_value.dropped to cs_value.dropped + cs_out_scan_excess
            set cs_value.overrun to yes
        end
        if length(cs_value.response_flags) > PS2_SCAN_CAP then
            set cs_value.response_flags to pk_head_list(cs_value.response_flags, PS2_SCAN_CAP)
        end
        set cs_value.response_flags to pk_normalize_flags(cs_value.response_flags)
        set cs_out_fixed to []
        set cs_flags_fixed to []
        set cs_out_bad to 0
        set cs_out_i to 0
        while cs_out_i < length(cs_value.out)
            set cs_item to cs_value.out[cs_out_i]
            set cs_item_ok to no
            if is_number(cs_item) is yes then
                if floor(cs_item) is cs_item then
                    set cs_item_ok to yes
                end
            end
            if cs_item_ok is yes and pk_is_byte(cs_item) is yes then
                set cs_out_fixed to push(cs_out_fixed, floor(cs_item))
                if cs_flags_aligned is yes then
                    set cs_flags_fixed to push(cs_flags_fixed, cs_value.response_flags[cs_out_i])
                end
            else
                set cs_out_bad to cs_out_bad + 1
                if cs_flags_aligned is no then
                    set cs_out_fixed to push(cs_out_fixed, 0)
                end
            end
            set cs_out_i to cs_out_i + 1
        end
        if cs_out_bad > 0 then
            set cs_value.dropped to cs_value.dropped + cs_out_bad
            set cs_value.overrun to yes
        end
        set cs_value.out to cs_out_fixed
        if cs_flags_aligned is yes then
            set cs_value.response_flags to cs_flags_fixed
        end
        set cs_value.out_index to pk_clamped_index(cs_value.out_index, length(cs_value.out))
        if length(cs_value.out) is length(cs_value.response_flags) and cs_value.out_index > 0 then
            set cs_value.out to pk_tail_list(cs_value.out, cs_value.out_index)
            set cs_value.response_flags to pk_tail_list(cs_value.response_flags, cs_value.out_index)
            set cs_value.out_index to 0
        end
        if length(cs_value.out) > PS2_OUT_CAP then
            set cs_out_excess to length(cs_value.out) - PS2_OUT_CAP
            set cs_value.out to pk_head_list(cs_value.out, PS2_OUT_CAP)
            set cs_value.dropped to cs_value.dropped + cs_out_excess
            set cs_value.overrun to yes
            set cs_value.out_index to pk_clamped_index(cs_value.out_index, length(cs_value.out))
        end
        if length(cs_value.response_flags) > PS2_OUT_CAP then
            set cs_value.response_flags to pk_head_list(cs_value.response_flags, PS2_OUT_CAP)
        end
        if cs_was_desynced is yes and length(cs_value.out) is length(cs_value.response_flags) then
            set cs_force_drop to length(cs_value.out)
            set cs_value.dropped to cs_value.dropped + cs_force_drop
            if cs_force_drop > 0 then
                set cs_value.overrun to yes
            end
            set cs_value.out to []
            set cs_value.response_flags to []
            set cs_value.out_index to 0
        end
        if pk_is_bool(cs_value.overrun) is no then
            set cs_value.overrun to no
        end
        if pk_is_bool(cs_value.bat_pending) is no then
            set cs_value.bat_pending to no
        end
        if pk_is_bool(cs_value.irq_enabled) is no then
            set cs_value.irq_enabled to no
        end
        if pk_is_bool(cs_value.keyboard_enabled) is no then
            set cs_value.keyboard_enabled to no
        end
        if pk_is_bool(cs_value.aux_enabled) is no then
            set cs_value.aux_enabled to no
        end
        if pk_is_bool(cs_value.self_test_ok) is no then
            set cs_value.self_test_ok to no
        end
        if pk_is_bool(cs_value.last_was_command) is no then
            set cs_value.last_was_command to no
        end
        if cs_value.pending is not "" and cs_value.pending is not "write_config" and cs_value.pending is not "write_kbd_out" and cs_value.pending is not "write_aux_out" and cs_value.pending is not "set_leds" then
            set cs_value.pending to ""
            set cs_value.dropped to cs_value.dropped + 1
        end
        give back cs_value
    end
    to pk_ensure_controller(ec_value)
        give back pk_controller_sane(ec_value)
    end
    to controller_has_output(c1_ctrl)
        set c1_ctrl to pk_ensure_controller(c1_ctrl)
        set c1_ctrl.out to pk_ensure_list(c1_ctrl.out)
        set c1_index to pk_clamped_index(c1_ctrl.out_index, length(c1_ctrl.out))
        if c1_index < length(c1_ctrl.out) then
            give back yes
        end
        if c1_ctrl.bat_pending is yes then
            give back yes
        end
        give back no
    end
    to controller_pending_output(c2_ctrl)
        set c2_ctrl to pk_ensure_controller(c2_ctrl)
        set c2_ctrl.out to pk_ensure_list(c2_ctrl.out)
        set c2_index to pk_clamped_index(c2_ctrl.out_index, length(c2_ctrl.out))
        set c2_pending to length(c2_ctrl.out) - c2_index
        if c2_ctrl.bat_pending is yes then
            set c2_pending to c2_pending + 1
        end
        give back c2_pending
    end
    to controller_status(c3_ctrl)
        set c3_ctrl to pk_ensure_controller(c3_ctrl)
        set c3_status to 0
        if c3_ctrl.self_test_ok is yes then
            set c3_status to c3_status + PS2_STATUS_SYS
        end
        if controller_has_output(c3_ctrl) is yes then
            set c3_status to c3_status + PS2_STATUS_OBF
        end
        if c3_ctrl.overrun is yes then
            set c3_status to c3_status + PS2_STATUS_OVERRUN
        end
        if c3_ctrl.pending is not "" then
            set c3_status to c3_status + PS2_STATUS_IBF
        end
        if c3_ctrl.keyboard_enabled is no then
            set c3_status to c3_status + PS2_STATUS_KBD_LOCK
        end
        if c3_ctrl.last_was_command is yes then
            set c3_status to c3_status + PS2_STATUS_CMD
        end
        give back c3_status
    end
    to controller_read_status(c4_ctrl)
        set c4_ctrl to pk_ensure_controller(c4_ctrl)
        set c4_status to controller_status(c4_ctrl)
        set c4_ctrl.reads to c4_ctrl.reads + 1
        give back {ok: yes, controller: c4_ctrl, value: c4_status, reason: "ok"}
    end
    to controller_irq_line(c8_ctrl)
        set c8_ctrl to pk_ensure_controller(c8_ctrl)
        if c8_ctrl.irq_enabled is no then
            give back 0
        end
        if c8_ctrl.keyboard_enabled is no then
            give back 0
        end
        if controller_has_output(c8_ctrl) is yes then
            give back 1
        end
        give back 0
    end
    to controller_note_irq(c5a_ctrl)
        set c5a_ctrl to pk_ensure_controller(c5a_ctrl)
        set c5a_line to controller_irq_line(c5a_ctrl)
        if c5a_line is 1 and c5a_ctrl.irq_level is 0 then
            set c5a_ctrl.irqs to c5a_ctrl.irqs + 1
        end
        set c5a_ctrl.irq_level to c5a_line
        give back c5a_ctrl
    end
    to controller_try_push_marked(c5_ctrl, c5_value, c5_response)
        set c5_ctrl to pk_ensure_controller(c5_ctrl)
        if pk_is_byte(c5_value) is no then
            set c5_ctrl.dropped to c5_ctrl.dropped + 1
            give back {ok: no, controller: c5_ctrl, value: 0, reason: "bad_byte"}
        end
        set c5_ctrl.out to pk_ensure_list(c5_ctrl.out)
        set c5_ctrl.response_flags to pk_ensure_list(c5_ctrl.response_flags)
        set c5_index to pk_clamped_index(c5_ctrl.out_index, length(c5_ctrl.out))
        set c5_ctrl.out_index to c5_index
        if length(c5_ctrl.out) - c5_index >= PS2_OUT_CAP then
            set c5_ctrl.overrun to yes
            set c5_ctrl.dropped to c5_ctrl.dropped + 1
            set c5_ctrl to controller_note_irq(c5_ctrl)
            give back {ok: no, controller: c5_ctrl, value: 0, reason: "overrun"}
        end
        set c5_ctrl.out to push(c5_ctrl.out, floor(c5_value))
        set c5_ctrl.response_flags to push(c5_ctrl.response_flags, pk_normalize_flag(c5_response))
        set c5_ctrl to controller_note_irq(c5_ctrl)
        give back {ok: yes, controller: c5_ctrl, value: floor(c5_value), reason: "ok"}
    end
    to controller_try_push_output(c5_ctrl, c5_value)
        set c5_ctrl to pk_ensure_controller(c5_ctrl)
        if c5_ctrl.keyboard_enabled is no then
            if pk_is_byte(c5_value) is yes then
                set c5_ctrl.dropped to c5_ctrl.dropped + 1
                give back {ok: no, controller: c5_ctrl, value: 0, reason: "keyboard_disabled"}
            end
        end
        give back controller_try_push_marked(c5_ctrl, c5_value, no)
    end
    to controller_try_push_response(c5r_ctrl, c5r_value)
        give back controller_try_push_marked(c5r_ctrl, c5r_value, yes)
    end
    to controller_push_output(c5p_ctrl, c5p_value)
        set c5p_result to controller_try_push_output(c5p_ctrl, c5p_value)
        give back c5p_result.controller
    end
    to controller_read_data(c6_ctrl)
        set c6_pre_desync to no
        if pk_controller_shape(c6_ctrl) is yes then
            if is_list(c6_ctrl.out) is yes and is_list(c6_ctrl.response_flags) is yes then
                if length(c6_ctrl.out) is not length(c6_ctrl.response_flags) then
                    set c6_pre_desync to yes
                end
            end
        end
        set c6_ctrl to pk_ensure_controller(c6_ctrl)
        set c6_ctrl.out to pk_ensure_list(c6_ctrl.out)
        if is_list(c6_ctrl.response_flags) is no then
            set c6_ctrl.response_flags to []
        end
        set c6_ctrl.response_flags to pk_normalize_flags(c6_ctrl.response_flags)
        set c6_index to pk_clamped_index(c6_ctrl.out_index, length(c6_ctrl.out))
        set c6_ctrl.out_index to c6_index
        if c6_pre_desync is yes then
            set c6_pre_desync_dropped to length(c6_ctrl.out)
            set c6_ctrl.dropped to c6_ctrl.dropped + c6_pre_desync_dropped
            if c6_pre_desync_dropped > 0 then
                set c6_ctrl.overrun to yes
            end
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
            set c6_ctrl.reads to c6_ctrl.reads + 1
            give back {ok: no, controller: c6_ctrl, value: 0, reason: "bad_controller_state", response: no}
        end
        if length(c6_ctrl.response_flags) is not length(c6_ctrl.out) then
            set c6_desync_dropped to length(c6_ctrl.out)
            set c6_ctrl.dropped to c6_ctrl.dropped + c6_desync_dropped
            if c6_desync_dropped > 0 then
                set c6_ctrl.overrun to yes
            end
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
            set c6_ctrl.reads to c6_ctrl.reads + 1
            give back {ok: no, controller: c6_ctrl, value: 0, reason: "bad_controller_state", response: no}
        end
        if c6_index >= length(c6_ctrl.out) then
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
            if c6_ctrl.bat_pending is yes then
                set c6_ctrl.bat_pending to no
                set c6_ctrl.self_test_ok to yes
                set c6_ctrl.reads to c6_ctrl.reads + 1
                set c6_ctrl to controller_note_irq(c6_ctrl)
                give back {ok: yes, controller: c6_ctrl, value: PS2_BAT, reason: "bat", response: yes}
            end
            set c6_ctrl to controller_note_irq(c6_ctrl)
            set c6_ctrl.reads to c6_ctrl.reads + 1
            give back {ok: no, controller: c6_ctrl, value: 0, reason: "empty", response: no}
        end
        set c6_response to no
        if c6_index < length(c6_ctrl.response_flags) then
            set c6_response to pk_normalize_flag(c6_ctrl.response_flags[c6_index])
        end
        set c6_value to c6_ctrl.out[c6_index]
        set c6_ctrl.out_index to c6_index + 1
        set c6_ctrl.reads to c6_ctrl.reads + 1
        set c6_ctrl.overrun to no
        if c6_ctrl.out_index >= length(c6_ctrl.out) then
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
        end
        if c6_ctrl.bat_pending is yes then
            set c6_ctrl.bat_pending to no
            set c6_bat to controller_try_push_response(c6_ctrl, PS2_BAT)
            set c6_ctrl to c6_bat.controller
            if c6_bat.ok is yes then
                set c6_ctrl.self_test_ok to yes
            end
        end
        set c6_ctrl to controller_note_irq(c6_ctrl)
        give back {ok: yes, controller: c6_ctrl, value: c6_value, reason: "ok", response: c6_response}
    end
    to controller_read(c7_ctrl)
        give back controller_read_data(c7_ctrl)
    end
    to controller_command(c9_ctrl, c9_command)
        set c9_ctrl to pk_ensure_controller(c9_ctrl)
        if pk_is_byte(c9_command) is no then
            set c9_ctrl.dropped to c9_ctrl.dropped + 1
            give back {ok: no, controller: c9_ctrl, response: -1, reason: "bad_command"}
        end
        if c9_ctrl.pending is not "" then
            set c9_ctrl.dropped to c9_ctrl.dropped + 1
            give back {ok: no, controller: c9_ctrl, response: -1, reason: "command_pending"}
        end
        set c9_cmd to floor(c9_command)
        set c9_ctrl.commands to c9_ctrl.commands + 1
        set c9_ctrl.last_command to c9_cmd
        set c9_ctrl.last_was_command to yes
        if c9_cmd is PS2_CMD_READ_CONFIG then
            set c9_push to controller_try_push_response(c9_ctrl, c9_ctrl.config)
            set c9_ctrl to c9_push.controller
            if c9_push.ok is no then
                give back {ok: no, controller: c9_ctrl, response: c9_ctrl.config, reason: c9_push.reason}
            end
            give back {ok: yes, controller: c9_ctrl, response: c9_ctrl.config, reason: "read_config"}
        end
        if c9_cmd is PS2_CMD_WRITE_CONFIG then
            set c9_ctrl.pending to "write_config"
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "pending_config"}
        end
        if c9_cmd is PS2_CMD_SELF_TEST then
            set c9_push to controller_try_push_response(c9_ctrl, PS2_SELFTEST_OK)
            set c9_ctrl to c9_push.controller
            if c9_push.ok is no then
                set c9_ctrl.self_test_ok to no
                give back {ok: no, controller: c9_ctrl, response: PS2_SELFTEST_OK, reason: c9_push.reason}
            end
            set c9_ctrl.self_test_ok to yes
            give back {ok: yes, controller: c9_ctrl, response: PS2_SELFTEST_OK, reason: "self_test"}
        end
        if c9_cmd is PS2_CMD_IFACE_TEST then
            set c9_push to controller_try_push_response(c9_ctrl, PS2_IFACE_OK)
            set c9_ctrl to c9_push.controller
            if c9_push.ok is no then
                give back {ok: no, controller: c9_ctrl, response: PS2_IFACE_OK, reason: c9_push.reason}
            end
            give back {ok: yes, controller: c9_ctrl, response: PS2_IFACE_OK, reason: "iface_test"}
        end
        if c9_cmd is PS2_CMD_DISABLE_KBD then
            set c9_ctrl.keyboard_enabled to no
            set c9_ctrl.config to pk_set_bit(c9_ctrl.config, 4, 1)
            set c9_ctrl to controller_note_irq(c9_ctrl)
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "keyboard_disabled"}
        end
        if c9_cmd is PS2_CMD_ENABLE_KBD then
            set c9_ctrl.keyboard_enabled to yes
            set c9_ctrl.config to pk_set_bit(c9_ctrl.config, 4, 0)
            set c9_ctrl to controller_note_irq(c9_ctrl)
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "keyboard_enabled"}
        end
        if c9_cmd is PS2_CMD_WRITE_KBD_OUT then
            set c9_ctrl.pending to "write_kbd_out"
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "pending_kbd_out"}
        end
        if c9_cmd is PS2_CMD_WRITE_AUX_OUT then
            set c9_ctrl.pending to "write_aux_out"
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "pending_aux_out"}
        end
        if c9_cmd is PS2_CMD_WRITE_KBD_IN then
            set c9_ctrl.dropped to c9_ctrl.dropped + 1
            give back {ok: no, controller: c9_ctrl, response: -1, reason: "unsupported_command"}
        end
        if c9_cmd is PS2_CMD_RESET then
            set c9_ctrl.out to []
            set c9_ctrl.response_flags to []
            set c9_ctrl.out_index to 0
            set c9_ctrl.overrun to no
            set c9_ctrl.config to 0
            set c9_ctrl.pending to ""
            set c9_ctrl.irq_enabled to no
            set c9_ctrl.keyboard_enabled to yes
            set c9_ctrl.self_test_ok to no
            set c9_ctrl.bat_pending to yes
            set c9_push to controller_try_push_response(c9_ctrl, PS2_ACK)
            set c9_ctrl to c9_push.controller
            if c9_push.ok is no then
                give back {ok: no, controller: c9_ctrl, response: PS2_ACK, reason: c9_push.reason}
            end
            give back {ok: yes, controller: c9_ctrl, response: PS2_ACK, reason: "reset"}
        end
        set c9_ctrl.dropped to c9_ctrl.dropped + 1
        give back {ok: no, controller: c9_ctrl, response: -1, reason: "bad_command"}
    end
    to controller_write_data(c10_ctrl, c10_value)
        set c10_ctrl to pk_ensure_controller(c10_ctrl)
        if pk_is_byte(c10_value) is no then
            set c10_ctrl.dropped to c10_ctrl.dropped + 1
            give back {ok: no, controller: c10_ctrl, value: 0, reason: "bad_byte"}
        end
        set c10_byte to floor(c10_value)
        set c10_ctrl.writes to c10_ctrl.writes + 1
        set c10_ctrl.data_writes to c10_ctrl.data_writes + 1
        set c10_ctrl.last_was_command to no
        if c10_ctrl.pending is "write_config" then
            set c10_ctrl.config to c10_byte
            if pk_bit_value(c10_byte, 0) is 1 then
                set c10_ctrl.irq_enabled to yes
            else
                set c10_ctrl.irq_enabled to no
            end
            if pk_bit_value(c10_byte, 4) is 1 then
                set c10_ctrl.keyboard_enabled to no
            else
                set c10_ctrl.keyboard_enabled to yes
            end
            set c10_ctrl.pending to ""
            set c10_ctrl.acks to c10_ctrl.acks + 1
            set c10_ctrl to controller_note_irq(c10_ctrl)
            give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "write_config"}
        end
        if c10_ctrl.pending is "write_kbd_out" then
            set c10_push to controller_try_push_output(c10_ctrl, c10_byte)
            set c10_ctrl to c10_push.controller
            set c10_ctrl.pending to ""
            if c10_push.ok is no then
                give back {ok: no, controller: c10_ctrl, value: c10_byte, reason: c10_push.reason}
            end
            set c10_ctrl.acks to c10_ctrl.acks + 1
            give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "write_kbd_out"}
        end
        if c10_ctrl.pending is "write_aux_out" then
            set c10_ctrl.pending to ""
            if c10_ctrl.aux_enabled is no then
                set c10_ctrl.dropped to c10_ctrl.dropped + 1
                give back {ok: no, controller: c10_ctrl, value: c10_byte, reason: "aux_disabled"}
            end
            set c10_ctrl.acks to c10_ctrl.acks + 1
            give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "write_aux_out"}
        end
        if c10_ctrl.pending is "set_leds" then
            set c10_ctrl.pending to ""
            set c10_ctrl.acks to c10_ctrl.acks + 1
            give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "set_leds"}
        end
        if c10_ctrl.keyboard_enabled is no then
            set c10_ctrl.dropped to c10_ctrl.dropped + 1
            give back {ok: no, controller: c10_ctrl, value: c10_byte, reason: "keyboard_disabled"}
        end
        set c10_ctrl.acks to c10_ctrl.acks + 1
        if c10_byte is 237 then
            set c10_ctrl.pending to "set_leds"
        end
        give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "keyboard_command"}
    end
    to controller_receive(c11_ctrl, c11_byte)
        set c11_ctrl to pk_ensure_controller(c11_ctrl)
        if pk_is_byte(c11_byte) is no then
            set c11_ctrl.dropped to c11_ctrl.dropped + 1
            give back {ok: no, controller: c11_ctrl, value: 0, irq: controller_irq_line(c11_ctrl), reason: "bad_byte"}
        end
        if c11_ctrl.keyboard_enabled is no then
            set c11_ctrl.dropped to c11_ctrl.dropped + 1
            give back {ok: no, controller: c11_ctrl, value: 0, irq: 0, reason: "keyboard_disabled"}
        end
        if controller_has_output(c11_ctrl) is yes then
            set c11_ctrl.overrun to yes
            set c11_ctrl.dropped to c11_ctrl.dropped + 1
            give back {ok: no, controller: c11_ctrl, value: 0, irq: controller_irq_line(c11_ctrl), reason: "overrun"}
        end
        set c11_push to controller_try_push_output(c11_ctrl, c11_byte)
        set c11_ctrl to c11_push.controller
        set c11_ctrl.last_was_command to no
        set c11_irq to controller_irq_line(c11_ctrl)
        give back {ok: c11_push.ok, controller: c11_ctrl, value: c11_push.value, irq: c11_irq, reason: c11_push.reason}
    end
    to controller_stats(c12_ctrl)
        set c12_ctrl to pk_ensure_controller(c12_ctrl)
        give back {commands: c12_ctrl.commands, data_writes: c12_ctrl.data_writes, reads: c12_ctrl.reads, writes: c12_ctrl.writes, irqs: c12_ctrl.irqs, dropped: c12_ctrl.dropped, acks: c12_ctrl.acks, pending_output: controller_pending_output(c12_ctrl), irq_enabled: c12_ctrl.irq_enabled, keyboard_enabled: c12_ctrl.keyboard_enabled, self_test_ok: c12_ctrl.self_test_ok, config: c12_ctrl.config}
    end
    to keyboard_new()
        give back {kind: "ps2-keyboard", controller: controller_new(), scancode_set: PS2_SCANCODE_SET, set_error: no, set1_names: pk_set1_names(), set1_ext_names: pk_set1_ext_names(), set1_keypad_names: pk_set1_keypad_names(), set2_names: pk_set2_names(), set2_ext_names: pk_set2_ext_names(), extended: no, break_pending: no, pause_remaining: 0, pause_expected: [], pause_buffer: [], pause_seq: [], shift: no, ctrl: no, alt: no, left_shift: no, right_shift: no, left_ctrl: no, right_ctrl: no, left_alt: no, right_alt: no, caps: no, num: no, num_explicit: no, scroll: no, init: no, init_reason: "", failed_closed: no, self_test: no, interface_ok: no, config: 0, leds: 0, led_writes: 0, bytes: 0, makes: 0, breaks: 0, unknown: 0, irqs: 0, handled: 0, reads: 0, dropped: 0, overflow: 0, inbox: [], led_pending: no, events: [], queue: [], queue_index: 0, typed: "", last_event: nothing}
    end
    to new_keyboard()
        give back keyboard_new()
    end
    to pk_keyboard_shape(ks_value)
        if ks_value is nothing then
            give back no
        end
        if is_list(ks_value) is yes then
            give back no
        end
        if is_text(ks_value) is yes then
            give back no
        end
        if is_number(ks_value) is yes then
            give back no
        end
        if ks_value is yes then
            give back no
        end
        if ks_value is no then
            give back no
        end
        if ks_value.kind is not "ps2-keyboard" then
            give back no
        end
        give back yes
    end
    to pk_keyboard_sane(ks_keyboard)
        if pk_keyboard_shape(ks_keyboard) is no then
            give back keyboard_new()
        end
        set ks_keyboard.controller to pk_ensure_controller(ks_keyboard.controller)
        set ks_scancode to ks_keyboard.scancode_set
        if ks_scancode is 1 or ks_scancode is 2 then
            set ks_keyboard.set_error to pk_normalize_flag(ks_keyboard.set_error)
        else
            set ks_keyboard.scancode_set to PS2_SCANCODE_SET
            set ks_keyboard.set_error to yes
        end
        if pk_is_bool(ks_keyboard.extended) is no then
            set ks_keyboard.extended to no
        end
        if pk_is_bool(ks_keyboard.break_pending) is no then
            set ks_keyboard.break_pending to no
        end
        if pk_is_bool(ks_keyboard.shift) is no then
            set ks_keyboard.shift to no
        end
        if pk_is_bool(ks_keyboard.ctrl) is no then
            set ks_keyboard.ctrl to no
        end
        if pk_is_bool(ks_keyboard.alt) is no then
            set ks_keyboard.alt to no
        end
        if pk_is_bool(ks_keyboard.left_shift) is no then
            set ks_keyboard.left_shift to no
        end
        if pk_is_bool(ks_keyboard.right_shift) is no then
            set ks_keyboard.right_shift to no
        end
        if pk_is_bool(ks_keyboard.left_ctrl) is no then
            set ks_keyboard.left_ctrl to no
        end
        if pk_is_bool(ks_keyboard.right_ctrl) is no then
            set ks_keyboard.right_ctrl to no
        end
        if pk_is_bool(ks_keyboard.left_alt) is no then
            set ks_keyboard.left_alt to no
        end
        if pk_is_bool(ks_keyboard.right_alt) is no then
            set ks_keyboard.right_alt to no
        end
        if ks_keyboard.left_shift is yes or ks_keyboard.right_shift is yes then
            set ks_keyboard.shift to yes
        else
            set ks_keyboard.shift to no
        end
        if ks_keyboard.left_ctrl is yes or ks_keyboard.right_ctrl is yes then
            set ks_keyboard.ctrl to yes
        else
            set ks_keyboard.ctrl to no
        end
        if ks_keyboard.left_alt is yes or ks_keyboard.right_alt is yes then
            set ks_keyboard.alt to yes
        else
            set ks_keyboard.alt to no
        end
        if pk_is_bool(ks_keyboard.caps) is no then
            set ks_keyboard.caps to no
        end
        if pk_is_bool(ks_keyboard.num) is no then
            set ks_keyboard.num to no
        end
        if pk_is_bool(ks_keyboard.num_explicit) is no then
            set ks_keyboard.num_explicit to no
        end
        if pk_is_bool(ks_keyboard.scroll) is no then
            set ks_keyboard.scroll to no
        end
        if pk_is_bool(ks_keyboard.init) is no then
            set ks_keyboard.init to no
        end
        if pk_is_bool(ks_keyboard.failed_closed) is no then
            set ks_keyboard.failed_closed to pk_normalize_flag(ks_keyboard.failed_closed)
        end
        if pk_is_bool(ks_keyboard.self_test) is no then
            set ks_keyboard.self_test to no
        end
        if pk_is_bool(ks_keyboard.interface_ok) is no then
            set ks_keyboard.interface_ok to no
        end
        if pk_is_bool(ks_keyboard.led_pending) is no then
            set ks_keyboard.led_pending to no
        end
        set ks_keyboard.config to pk_ensure_count(ks_keyboard.config)
        set ks_keyboard.leds to pk_ensure_count(ks_keyboard.leds)
        set ks_keyboard.init_reason to pk_ensure_text(ks_keyboard.init_reason)
        set ks_keyboard.queue to pk_ensure_list(ks_keyboard.queue)
        set ks_keyboard.events to pk_ensure_list(ks_keyboard.events)
        set ks_keyboard.inbox to pk_ensure_list(ks_keyboard.inbox)
        set ks_keyboard.typed to pk_cap_text(ks_keyboard.typed, PS2_TYPED_CAP)
        set ks_keyboard.led_writes to pk_ensure_count(ks_keyboard.led_writes)
        set ks_keyboard.bytes to pk_ensure_count(ks_keyboard.bytes)
        set ks_keyboard.makes to pk_ensure_count(ks_keyboard.makes)
        set ks_keyboard.breaks to pk_ensure_count(ks_keyboard.breaks)
        set ks_keyboard.unknown to pk_ensure_count(ks_keyboard.unknown)
        set ks_keyboard.irqs to pk_ensure_count(ks_keyboard.irqs)
        set ks_keyboard.handled to pk_ensure_count(ks_keyboard.handled)
        set ks_keyboard.reads to pk_ensure_count(ks_keyboard.reads)
        set ks_keyboard.dropped to pk_ensure_count(ks_keyboard.dropped)
        set ks_keyboard.overflow to pk_ensure_count(ks_keyboard.overflow)
        if length(ks_keyboard.events) > PS2_EVENT_CAP then
            set ks_event_excess to length(ks_keyboard.events) - PS2_EVENT_CAP
            set ks_keyboard.events to pk_head_list(ks_keyboard.events, PS2_EVENT_CAP)
            set ks_keyboard.overflow to ks_keyboard.overflow + ks_event_excess
        end
        if length(ks_keyboard.queue) > PS2_QUEUE_CAP then
            set ks_queue_excess to length(ks_keyboard.queue) - PS2_QUEUE_CAP
            set ks_keyboard.queue to pk_tail_list(ks_keyboard.queue, ks_queue_excess)
            set ks_keyboard.dropped to ks_keyboard.dropped + ks_queue_excess
            if ks_keyboard.queue_index > ks_queue_excess then
                set ks_keyboard.queue_index to ks_keyboard.queue_index - ks_queue_excess
            else
                set ks_keyboard.queue_index to 0
            end
        end
        set ks_keyboard.queue_index to pk_clamped_index(ks_keyboard.queue_index, length(ks_keyboard.queue))
        if length(ks_keyboard.inbox) > PS2_KBD_INBOX_CAP then
            set ks_inbox_excess to length(ks_keyboard.inbox) - PS2_KBD_INBOX_CAP
            set ks_keyboard.inbox to pk_head_list(ks_keyboard.inbox, PS2_KBD_INBOX_CAP)
            set ks_keyboard.dropped to ks_keyboard.dropped + ks_inbox_excess
        end
        set ks_keyboard to pk_pause_sane(ks_keyboard)
        give back ks_keyboard
    end
    to keyboard_sane(ks_value)
        give back pk_keyboard_sane(ks_value)
    end
    to keyboard_new_set(k13_set)
        set k13_keyboard to keyboard_new()
        if k13_set is 1 or k13_set is 2 then
            set k13_keyboard.scancode_set to k13_set
            set k13_keyboard.ok to yes
            set k13_keyboard.reason to "ok"
        else
            set k13_keyboard.set_error to yes
            set k13_keyboard.ok to no
            set k13_keyboard.reason to "bad_scancode_set"
        end
        give back k13_keyboard
    end
    to keyboard_new_set_checked(k13b_set)
        set k13b_keyboard to keyboard_new_set(k13b_set)
        if k13b_keyboard.set_error is yes then
            give back {ok: no, keyboard: k13b_keyboard, reason: "bad_scancode_set"}
        end
        give back {ok: yes, keyboard: k13b_keyboard, reason: "ok"}
    end
    to pk_set2_keypad_code(ca_code)
        if ca_code is 105 or ca_code is 107 or ca_code is 108 then
            give back yes
        end
        if ca_code is 112 or ca_code is 113 or ca_code is 114 then
            give back yes
        end
        if ca_code is 115 or ca_code is 116 or ca_code is 117 then
            give back yes
        end
        if ca_code is 122 or ca_code is 125 then
            give back yes
        end
        give back no
    end
    to pk_name_at(na_table, na_code)
        if is_list(na_table) is no then
            give back ""
        end
        if pk_is_count(na_code) is no then
            give back ""
        end
        if na_code >= length(na_table) then
            give back ""
        end
        give back pk_ensure_text(na_table[na_code])
    end
    to keyboard_name(k14_keyboard, k14_code, k14_extended)
        if pk_keyboard_shape(k14_keyboard) is no then
            set k14_keyboard to keyboard_new()
        end
        if pk_is_count(k14_code) is no then
            give back ""
        end
        if k14_code > 127 then
            give back ""
        end
        if k14_extended is yes then
            if k14_keyboard.scancode_set is 1 then
                give back pk_name_at(k14_keyboard.set1_ext_names, k14_code)
            end
            give back pk_name_at(k14_keyboard.set2_ext_names, k14_code)
        end
        if k14_keyboard.scancode_set is 1 then
            if k14_keyboard.num is no and k14_keyboard.num_explicit is yes then
                give back pk_name_at(k14_keyboard.set1_names, k14_code)
            end
            set k14_keypad to pk_name_at(k14_keyboard.set1_keypad_names, k14_code)
            if k14_keypad is not "" then
                give back k14_keypad
            end
            give back pk_name_at(k14_keyboard.set1_names, k14_code)
        end
        if k14_keyboard.num is no and k14_keyboard.num_explicit is yes then
            if pk_set2_keypad_code(k14_code) is yes then
                give back pk_name_at(k14_keyboard.set2_ext_names, k14_code)
            end
        end
        give back pk_name_at(k14_keyboard.set2_names, k14_code)
    end
    to keyboard_led_byte(k15_keyboard)
        set k15_keyboard to pk_keyboard_sane(k15_keyboard)
        set k15_leds to 0
        if k15_keyboard.scroll is yes then
            set k15_leds to k15_leds + KBD_LED_SCROLL
        end
        if k15_keyboard.num is yes then
            set k15_leds to k15_leds + KBD_LED_NUM
        end
        if k15_keyboard.caps is yes then
            set k15_leds to k15_leds + KBD_LED_CAPS
        end
        give back k15_leds
    end
    to keyboard_sync_leds(k16_keyboard)
        set k16_keyboard to pk_keyboard_sane(k16_keyboard)
        set k16_leds to keyboard_led_byte(k16_keyboard)
        if k16_leds is k16_keyboard.leds then
            set k16_keyboard.led_pending to no
            give back k16_keyboard
        end
        set k16_ctrl to k16_keyboard.controller
        if k16_ctrl.pending is not "" then
            set k16_keyboard.led_pending to yes
            give back k16_keyboard
        end
        if k16_ctrl.keyboard_enabled is no then
            set k16_keyboard.led_pending to yes
            give back k16_keyboard
        end
        if controller_has_output(k16_ctrl) is yes then
            set k16_keyboard.led_pending to yes
            give back k16_keyboard
        end
        set k16_cmd to controller_write_data(k16_ctrl, 237)
        set k16_ctrl to k16_cmd.controller
        if k16_cmd.ok is no or k16_ctrl.pending is not "set_leds" then
            set k16_keyboard.controller to k16_ctrl
            set k16_keyboard.led_pending to yes
            give back k16_keyboard
        end
        set k16_led to controller_write_data(k16_ctrl, k16_leds)
        set k16_ctrl to k16_led.controller
        set k16_keyboard.controller to k16_ctrl
        if k16_led.ok is yes and k16_ctrl.pending is "" then
            set k16_keyboard.leds to k16_leds
            set k16_keyboard.led_writes to k16_keyboard.led_writes + 1
            set k16_keyboard.led_pending to no
        else
            set k16_keyboard.led_pending to yes
        end
        give back k16_keyboard
    end
    to pk_decode_core(k17_keyboard, k17_raw)
        set k17_keyboard.events to pk_ensure_list(k17_keyboard.events)
        set k17_keyboard.queue to pk_ensure_list(k17_keyboard.queue)
        set k17_keyboard.inbox to pk_ensure_list(k17_keyboard.inbox)
        set k17_keyboard.typed to pk_cap_text(k17_keyboard.typed, PS2_TYPED_CAP)
        set k17_keyboard.dropped to pk_ensure_count(k17_keyboard.dropped)
        set k17_keyboard.overflow to pk_ensure_count(k17_keyboard.overflow)
        if pk_is_byte(k17_raw) is no then
            set k17_keyboard.dropped to k17_keyboard.dropped + 1
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_byte"}
        end
        if length(k17_keyboard.events) > PS2_EVENT_CAP then
            set k17_core_event_excess to length(k17_keyboard.events) - PS2_EVENT_CAP
            set k17_keyboard.events to pk_head_list(k17_keyboard.events, PS2_EVENT_CAP)
            set k17_keyboard.overflow to k17_keyboard.overflow + k17_core_event_excess
        end
        if length(k17_keyboard.queue) > PS2_QUEUE_CAP then
            set k17_core_queue_excess to length(k17_keyboard.queue) - PS2_QUEUE_CAP
            set k17_keyboard.queue to pk_tail_list(k17_keyboard.queue, k17_core_queue_excess)
            set k17_keyboard.queue_index to 0
            set k17_keyboard.dropped to k17_keyboard.dropped + k17_core_queue_excess
        end
        if length(k17_keyboard.inbox) > PS2_KBD_INBOX_CAP then
            set k17_core_inbox_excess to length(k17_keyboard.inbox) - PS2_KBD_INBOX_CAP
            set k17_keyboard.inbox to pk_head_list(k17_keyboard.inbox, PS2_KBD_INBOX_CAP)
            set k17_keyboard.dropped to k17_keyboard.dropped + k17_core_inbox_excess
        end
        if k17_keyboard.scancode_set is 1 then
            if k17_raw is PS2_PREFIX_EXTENDED_SET1 then
                set k17_keyboard.extended to yes
                give back {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "extended"}
            end
            set k17_pressed to yes
            set k17_code to k17_raw
            if k17_raw >= 128 then
                set k17_pressed to no
                set k17_code to k17_raw - 128
            end
        else
            if k17_raw is PS2_PREFIX_EXTENDED then
                set k17_keyboard.extended to yes
                give back {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "extended"}
            end
            if k17_raw is PS2_PREFIX_BREAK_SET2 then
                set k17_keyboard.break_pending to yes
                give back {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "break"}
            end
            set k17_pressed to yes
            if k17_keyboard.break_pending is yes then
                set k17_pressed to no
            end
            set k17_code to k17_raw
        end
        set k17_ext to k17_keyboard.extended
        set k17_keyboard.extended to no
        set k17_keyboard.break_pending to no
        set k17_name to keyboard_name(k17_keyboard, k17_code, k17_ext)
        if k17_name is "" then
            set k17_name to "unknown"
            set k17_keyboard.unknown to k17_keyboard.unknown + 1
        end
        if k17_pressed is yes then
            set k17_keyboard.makes to k17_keyboard.makes + 1
        else
            set k17_keyboard.breaks to k17_keyboard.breaks + 1
        end
        set k17_keyboard.bytes to k17_keyboard.bytes + 1
        if k17_name is "left_shift" then
            set k17_keyboard.left_shift to k17_pressed
        end
        if k17_name is "right_shift" then
            set k17_keyboard.right_shift to k17_pressed
        end
        if k17_name is "left_ctrl" then
            set k17_keyboard.left_ctrl to k17_pressed
        end
        if k17_name is "right_ctrl" then
            set k17_keyboard.right_ctrl to k17_pressed
        end
        if k17_name is "left_alt" then
            set k17_keyboard.left_alt to k17_pressed
        end
        if k17_name is "right_alt" then
            set k17_keyboard.right_alt to k17_pressed
        end
        if k17_keyboard.left_shift is yes or k17_keyboard.right_shift is yes then
            set k17_keyboard.shift to yes
        else
            set k17_keyboard.shift to no
        end
        if k17_keyboard.left_ctrl is yes or k17_keyboard.right_ctrl is yes then
            set k17_keyboard.ctrl to yes
        else
            set k17_keyboard.ctrl to no
        end
        if k17_keyboard.left_alt is yes or k17_keyboard.right_alt is yes then
            set k17_keyboard.alt to yes
        else
            set k17_keyboard.alt to no
        end
        if k17_name is "caps_lock" and k17_pressed is yes then
            set k17_keyboard.caps to not k17_keyboard.caps
            set k17_keyboard to keyboard_sync_leds(k17_keyboard)
        end
        if k17_name is "num_lock" and k17_pressed is yes then
            set k17_keyboard.num to not k17_keyboard.num
            set k17_keyboard.num_explicit to yes
            set k17_keyboard to keyboard_sync_leds(k17_keyboard)
        end
        if k17_name is "scroll_lock" and k17_pressed is yes then
            set k17_keyboard.scroll to not k17_keyboard.scroll
            set k17_keyboard to keyboard_sync_leds(k17_keyboard)
        end
        set k17_text to ""
        if k17_pressed is yes then
            set k17_base to pk_base_char(k17_name)
            if k17_base is not "" and k17_keyboard.ctrl is no and k17_keyboard.alt is no then
                set k17_shifted to k17_keyboard.shift
                if k17_keyboard.caps is yes and pk_is_letter_name(k17_name) is yes then
                    set k17_shifted to not k17_shifted
                end
                if k17_shifted is yes then
                    set k17_shifted_text to pk_shift_char(k17_name)
                    if k17_shifted_text is "" then
                        set k17_text to uppercase(k17_base)
                    else
                        set k17_text to k17_shifted_text
                    end
                else
                    set k17_text to k17_base
                end
            end
        end
        set k17_event to {code: k17_code, raw: k17_raw, name: k17_name, scan_set: k17_keyboard.scancode_set, pressed: k17_pressed, extended: k17_ext, shift: k17_keyboard.shift, ctrl: k17_keyboard.ctrl, alt: k17_keyboard.alt, caps: k17_keyboard.caps, text: k17_text}
        if length(k17_keyboard.events) < PS2_EVENT_CAP then
            set k17_keyboard.events to push(k17_keyboard.events, k17_event)
        else
            set k17_keyboard.overflow to k17_keyboard.overflow + 1
        end
        set k17_keyboard.last_event to k17_event
        if k17_text is not "" then
            set k17_qtext to pk_cap_text(k17_text, PS2_QUEUE_ENTRY_CAP)
            if length(k17_keyboard.queue) >= PS2_QUEUE_CAP then
                set k17_keyboard to pk_queue_compact(k17_keyboard)
            end
            if length(k17_keyboard.queue) < PS2_QUEUE_CAP then
                set k17_keyboard.queue to push(k17_keyboard.queue, k17_qtext)
            else
                if k17_qtext is "\n" then
                    set k17_admit to pk_queue_admit(k17_keyboard, k17_qtext)
                    set k17_keyboard to k17_admit.keyboard
                end
                set k17_keyboard.overflow to k17_keyboard.overflow + 1
            end
            if length(k17_keyboard.typed) < PS2_TYPED_CAP then
                set k17_keyboard.typed to pk_cap_text(k17_keyboard.typed + k17_text, PS2_TYPED_CAP)
            else
                set k17_keyboard.overflow to k17_keyboard.overflow + 1
            end
        end
        give back {ok: yes, keyboard: k17_keyboard, event: k17_event, text: k17_text, reason: "ok"}
    end
    to pk_decode_clear_pause(k17_keyboard)
        set k17_keyboard.pause_remaining to 0
        set k17_keyboard.pause_expected to []
        set k17_keyboard.pause_buffer to []
        set k17_keyboard.pause_seq to []
        give back k17_keyboard
    end
    to pk_decode_replay(k17_keyboard, k17_bytes)
        set k17_events to []
        set k17_replay_text to ""
        set k17_last to {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "ok"}
        set k17_pending to pk_ensure_list(k17_bytes)
        set k17_keyboard to pk_pause_sane(k17_keyboard)
        set k17_replay_index to 0
        set k17_steps to 0
        set k17_step_cap to PS2_PAUSE_CAP * PS2_PAUSE_CAP + 64
        set k17_precheck to 0
        set k17_bad_input to no
        while k17_precheck < length(k17_pending) and k17_precheck <= k17_step_cap
            if pk_is_byte(k17_pending[k17_precheck]) is no then
                set k17_bad_input to yes
                set k17_precheck to length(k17_pending)
            else
                set k17_precheck to k17_precheck + 1
            end
        end
        if k17_bad_input is yes then
            set k17_keyboard.dropped to pk_ensure_count(k17_keyboard.dropped) + 1
            give back {ok: no, keyboard: k17_keyboard, event: nothing, events: [], text: "", reason: "bad_byte"}
        end
        while k17_replay_index < length(k17_pending)
            set k17_raw to k17_pending[k17_replay_index]
            set k17_replay_index to k17_replay_index + 1
            set k17_steps to k17_steps + 1
            if k17_steps > k17_step_cap then
                set k17_keyboard.dropped to k17_keyboard.dropped + 1
                set k17_keyboard to pk_decode_clear_pause(k17_keyboard)
                set k17_last to {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "replay_cap"}
                set k17_replay_index to length(k17_pending)
            else
                if k17_keyboard.pause_remaining > 0 then
                    set k17_keyboard.pause_buffer to pk_ensure_list(k17_keyboard.pause_buffer)
                    set k17_matched to no
                    if length(k17_keyboard.pause_expected) > 0 then
                        if k17_raw is k17_keyboard.pause_expected[0] then
                            set k17_pop to pk_pop(k17_keyboard.pause_expected)
                            set k17_keyboard.pause_expected to k17_pop.items
                            set k17_keyboard.pause_buffer to push(k17_keyboard.pause_buffer, k17_raw)
                            set k17_keyboard.pause_remaining to k17_keyboard.pause_remaining - 1
                            set k17_matched to yes
                            if k17_keyboard.pause_remaining is 0 then
                                set k17_keyboard to pk_decode_clear_pause(k17_keyboard)
                                set k17_keyboard.extended to no
                                set k17_keyboard.break_pending to no
                            end
                            set k17_last to {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "skipped"}
                        end
                    end
                    if k17_matched is no then
                        set k17_replay to k17_keyboard.pause_buffer
                        set k17_replay to push(k17_replay, k17_raw)
                        set k17_keyboard to pk_decode_clear_pause(k17_keyboard)
                        set k17_pending to pk_requeue_list(k17_pending, k17_replay_index, k17_replay)
                        set k17_replay_index to 0
                        set k17_last to {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "replay"}
                    end
                else
                    if k17_raw is PS2_PREFIX_PAUSE then
                        set k17_keyboard.pause_buffer to []
                        if k17_keyboard.scancode_set is 1 then
                            set k17_keyboard.pause_expected to [29, 69, 225, 157, 197]
                            set k17_keyboard.pause_seq to [29, 69, 225, 157, 197]
                            set k17_keyboard.pause_remaining to 5
                        else
                            set k17_keyboard.pause_expected to [20, 119, 225, 240, 20, 240, 119]
                            set k17_keyboard.pause_seq to [20, 119, 225, 240, 20, 240, 119]
                            set k17_keyboard.pause_remaining to 7
                        end
                        set k17_last to {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "pause"}
                    else
                        set k17_last to pk_decode_core(k17_keyboard, k17_raw)
                        set k17_keyboard to k17_last.keyboard
                        set k17_replay_text to k17_replay_text + pk_ensure_text(k17_last.text)
                        if k17_last.ok is yes and k17_last.event is not nothing then
                            set k17_events to push(k17_events, k17_last.event)
                        end
                    end
                end
            end
        end
        set k17_event to nothing
        if length(k17_events) > 0 then
            set k17_event to k17_events[length(k17_events) - 1]
        end
        set k17_last.event to k17_event
        set k17_last.keyboard to k17_keyboard
        set k17_last.events to k17_events
        set k17_last.text to k17_replay_text
        give back k17_last
    end
    to keyboard_decode(k17_keyboard, k17_byte)
        if pk_keyboard_shape(k17_keyboard) is no then
            set k17_keyboard to keyboard_new()
        end
        if k17_keyboard.scancode_set is not 1 and k17_keyboard.scancode_set is not 2 then
            set k17_keyboard.scancode_set to PS2_SCANCODE_SET
            set k17_keyboard.set_error to yes
        end
        if pk_is_bool(k17_keyboard.set_error) is no then
            set k17_keyboard.set_error to pk_normalize_flag(k17_keyboard.set_error)
        end
        if pk_is_bool(k17_keyboard.failed_closed) is no then
            set k17_keyboard.failed_closed to pk_normalize_flag(k17_keyboard.failed_closed)
        end
        if pk_is_bool(k17_keyboard.extended) is no then
            set k17_keyboard.extended to no
        end
        if pk_is_bool(k17_keyboard.break_pending) is no then
            set k17_keyboard.break_pending to no
        end
        if pk_is_bool(k17_keyboard.shift) is no then
            set k17_keyboard.shift to no
        end
        if pk_is_bool(k17_keyboard.ctrl) is no then
            set k17_keyboard.ctrl to no
        end
        if pk_is_bool(k17_keyboard.alt) is no then
            set k17_keyboard.alt to no
        end
        if pk_is_bool(k17_keyboard.left_shift) is no then
            set k17_keyboard.left_shift to no
        end
        if pk_is_bool(k17_keyboard.right_shift) is no then
            set k17_keyboard.right_shift to no
        end
        if pk_is_bool(k17_keyboard.left_ctrl) is no then
            set k17_keyboard.left_ctrl to no
        end
        if pk_is_bool(k17_keyboard.right_ctrl) is no then
            set k17_keyboard.right_ctrl to no
        end
        if pk_is_bool(k17_keyboard.left_alt) is no then
            set k17_keyboard.left_alt to no
        end
        if pk_is_bool(k17_keyboard.right_alt) is no then
            set k17_keyboard.right_alt to no
        end
        if pk_is_bool(k17_keyboard.caps) is no then
            set k17_keyboard.caps to no
        end
        if pk_is_bool(k17_keyboard.num) is no then
            set k17_keyboard.num to no
        end
        if pk_is_bool(k17_keyboard.num_explicit) is no then
            set k17_keyboard.num_explicit to no
        end
        if pk_is_bool(k17_keyboard.scroll) is no then
            set k17_keyboard.scroll to no
        end
        set k17_keyboard.dropped to pk_ensure_count(k17_keyboard.dropped)
        set k17_keyboard.unknown to pk_ensure_count(k17_keyboard.unknown)
        set k17_keyboard.makes to pk_ensure_count(k17_keyboard.makes)
        set k17_keyboard.breaks to pk_ensure_count(k17_keyboard.breaks)
        set k17_keyboard.bytes to pk_ensure_count(k17_keyboard.bytes)
        set k17_keyboard.overflow to pk_ensure_count(k17_keyboard.overflow)
        if pk_is_byte(k17_byte) is no then
            set k17_keyboard.dropped to k17_keyboard.dropped + 1
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_byte"}
        end
        if k17_keyboard.set_error is yes then
            set k17_keyboard.dropped to k17_keyboard.dropped + 1
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_scancode_set"}
        end
        if k17_keyboard.failed_closed is yes then
            set k17_keyboard.dropped to k17_keyboard.dropped + 1
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "fail_closed"}
        end
        if pk_controller_shape(k17_keyboard.controller) is no then
            set k17_keyboard.controller to controller_new()
        end
        set k17_keyboard.queue to pk_ensure_list(k17_keyboard.queue)
        set k17_keyboard.events to pk_ensure_list(k17_keyboard.events)
        set k17_keyboard.inbox to pk_ensure_list(k17_keyboard.inbox)
        set k17_keyboard.typed to pk_cap_text(k17_keyboard.typed, PS2_TYPED_CAP)
        if length(k17_keyboard.queue) > PS2_QUEUE_CAP then
            set k17_keyboard to pk_keyboard_sane(k17_keyboard)
        end
        if length(k17_keyboard.events) > PS2_EVENT_CAP then
            set k17_event_excess to length(k17_keyboard.events) - PS2_EVENT_CAP
            set k17_keyboard.events to pk_head_list(k17_keyboard.events, PS2_EVENT_CAP)
            set k17_keyboard.overflow to k17_keyboard.overflow + k17_event_excess
        end
        if length(k17_keyboard.inbox) > PS2_KBD_INBOX_CAP then
            set k17_inbox_excess to length(k17_keyboard.inbox) - PS2_KBD_INBOX_CAP
            set k17_keyboard.inbox to pk_head_list(k17_keyboard.inbox, PS2_KBD_INBOX_CAP)
            set k17_keyboard.dropped to k17_keyboard.dropped + k17_inbox_excess
        end
        set k17_keyboard.queue_index to pk_clamped_index(k17_keyboard.queue_index, length(k17_keyboard.queue))
        set k17_keyboard to pk_pause_sane(k17_keyboard)
        set k17_raw to floor(k17_byte)
        give back pk_decode_replay(k17_keyboard, [k17_raw])
    end
    to keyboard_deliver(k18b_keyboard, k18b_byte)
        set k18b_keyboard to pk_keyboard_sane(k18b_keyboard)
        if pk_is_byte(k18b_byte) is no then
            set k18b_keyboard.dropped to k18b_keyboard.dropped + 1
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "bad_byte"}
        end
        set k18b_keyboard.controller to pk_ensure_controller(k18b_keyboard.controller)
        set k18b_ctrl to k18b_keyboard.controller
        if k18b_ctrl.keyboard_enabled is no then
            set k18b_ctrl.dropped to k18b_ctrl.dropped + 1
            set k18b_keyboard.controller to k18b_ctrl
            set k18b_keyboard.dropped to k18b_keyboard.dropped + 1
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "keyboard_disabled"}
        end
        if k18b_keyboard.failed_closed is yes then
            set k18b_ctrl.dropped to k18b_ctrl.dropped + 1
            set k18b_keyboard.controller to k18b_ctrl
            set k18b_keyboard.dropped to k18b_keyboard.dropped + 1
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "fail_closed"}
        end
        if controller_has_output(k18b_ctrl) is yes then
            set k18b_keyboard.inbox to pk_ensure_list(k18b_keyboard.inbox)
            if length(k18b_keyboard.inbox) >= PS2_KBD_INBOX_CAP then
                set k18b_ctrl.overrun to yes
                set k18b_ctrl.dropped to k18b_ctrl.dropped + 1
                set k18b_keyboard.controller to k18b_ctrl
                set k18b_keyboard.dropped to k18b_keyboard.dropped + 1
                give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: controller_irq_line(k18b_ctrl), reason: "overrun"}
            end
            set k18b_keyboard.inbox to push(k18b_keyboard.inbox, floor(k18b_byte))
            set k18b_irq to controller_irq_line(k18b_ctrl)
            give back {ok: yes, keyboard: k18b_keyboard, value: floor(k18b_byte), irq: k18b_irq, reason: "queued"}
        end
        set k18b_before to k18b_ctrl.irqs
        set k18b_received to controller_receive(k18b_ctrl, k18b_byte)
        set k18b_keyboard.controller to k18b_received.controller
        if k18b_received.ok is yes then
            set k18b_keyboard.irqs to k18b_keyboard.irqs + (k18b_received.controller.irqs - k18b_before)
        else
            set k18b_keyboard.dropped to k18b_keyboard.dropped + 1
        end
        give back {ok: k18b_received.ok, keyboard: k18b_keyboard, value: k18b_received.value, irq: k18b_received.irq, reason: k18b_received.reason}
    end
    to keyboard_send(k18_keyboard, k18_byte)
        give back keyboard_deliver(k18_keyboard, k18_byte)
    end
    to keyboard_send_byte(k19_keyboard, k19_byte)
        give back keyboard_send(k19_keyboard, k19_byte)
    end
    to keyboard_send_bytes(k20_keyboard, k20_bytes)
        set k20_keyboard to pk_keyboard_sane(k20_keyboard)
        if is_list(k20_bytes) is no then
            set k20_keyboard.dropped to k20_keyboard.dropped + 1
            give back {ok: no, keyboard: k20_keyboard, sent: [], results: [], dropped: 1, irq: 0, reason: "bad_bytes"}
        end
        set k20_keyboard to k20_keyboard
        set k20_sent to []
        set k20_results to []
        set k20_irq to 0
        set k20_dropped to 0
        set k20_ok to yes
        set k20_index to 0
        while k20_index < length(k20_bytes)
            if k20_index >= PS2_KBD_SEND_CAP then
                set k20_extra to length(k20_bytes) - k20_index
                set k20_dropped to k20_dropped + k20_extra
                set k20_keyboard.dropped to k20_keyboard.dropped + k20_extra
                set k20_ok to no
                set k20_index to length(k20_bytes)
            else
                set k20_b to k20_bytes[k20_index]
                set k20_r to keyboard_send(k20_keyboard, k20_b)
                set k20_keyboard to k20_r.keyboard
                if k20_r.ok is yes then
                    set k20_sent to push(k20_sent, k20_r.value)
                else
                    set k20_ok to no
                    set k20_dropped to k20_dropped + 1
                end
                set k20_results to push(k20_results, {ok: k20_r.ok, value: k20_r.value, reason: k20_r.reason})
                if k20_r.irq is 1 then
                    set k20_irq to 1
                end
                set k20_index to k20_index + 1
            end
        end
        set k20_reason to "ok"
        if k20_ok is no then
            set k20_reason to "dropped"
        end
        give back {ok: k20_ok, keyboard: k20_keyboard, sent: k20_sent, results: k20_results, dropped: k20_dropped, irq: k20_irq, reason: k20_reason}
    end
    to keyboard_pending(k21_keyboard)
        set k21_keyboard to pk_keyboard_sane(k21_keyboard)
        give back controller_pending_output(k21_keyboard.controller) + length(k21_keyboard.inbox)
    end
    to keyboard_has_irq(k22_keyboard)
        set k22_keyboard to pk_keyboard_sane(k22_keyboard)
        if length(k22_keyboard.inbox) > 0 then
            if k22_keyboard.controller.irq_enabled is yes and k22_keyboard.controller.keyboard_enabled is yes then
                give back 1
            end
        end
        give back controller_irq_line(k22_keyboard.controller)
    end
    to keyboard_irq(k23_keyboard)
        set k23_events to []
        set k23_text to ""
        set k23_count to 0
        set k23_had to no
        set k23_keyboard to pk_keyboard_sane(k23_keyboard)
        set k23_ctrl to k23_keyboard.controller
        if length(k23_ctrl.response_flags) is not length(k23_ctrl.out) then
            set k23_desync_dropped to length(k23_ctrl.out)
            set k23_ctrl.dropped to k23_ctrl.dropped + k23_desync_dropped
            if k23_desync_dropped > 0 then
                set k23_ctrl.overrun to yes
            end
            set k23_keyboard.dropped to k23_keyboard.dropped + k23_desync_dropped
            set k23_ctrl.out to []
            set k23_ctrl.response_flags to []
            set k23_ctrl.out_index to 0
            set k23_ctrl to controller_note_irq(k23_ctrl)
            set k23_keyboard.controller to k23_ctrl
            give back {ok: no, keyboard: k23_keyboard, events: [], text: "", count: 0, irq: keyboard_has_irq(k23_keyboard), reason: "bad_controller_state"}
        end
        if k23_ctrl.keyboard_enabled is no then
            set k23_disabled_dropped to controller_pending_output(k23_ctrl) + length(k23_keyboard.inbox)
            set k23_ctrl.dropped to k23_ctrl.dropped + k23_disabled_dropped
            set k23_keyboard.dropped to k23_keyboard.dropped + k23_disabled_dropped
            set k23_ctrl.out to []
            set k23_ctrl.response_flags to []
            set k23_ctrl.out_index to 0
            set k23_ctrl.bat_pending to no
            set k23_ctrl.overrun to no
            set k23_ctrl to controller_note_irq(k23_ctrl)
            set k23_keyboard.controller to k23_ctrl
            set k23_keyboard.inbox to []
            give back {ok: no, keyboard: k23_keyboard, events: [], text: "", count: 0, irq: keyboard_has_irq(k23_keyboard), reason: "keyboard_disabled"}
        end
        set k23_inbox to k23_keyboard.inbox
        set k23_keyboard.inbox to []
        set k23_inbox_index to 0
        if controller_has_output(k23_keyboard.controller) is yes or length(k23_inbox) > 0 then
            set k23_had to yes
        end
        while controller_has_output(k23_keyboard.controller) is yes or k23_inbox_index < length(k23_inbox)
            if controller_has_output(k23_keyboard.controller) is no then
                if k23_inbox_index < length(k23_inbox) then
                    set k23_byte to k23_inbox[k23_inbox_index]
                    set k23_inbox_index to k23_inbox_index + 1
                    set k23_before to k23_keyboard.controller.irqs
                    set k23_deliver to controller_receive(k23_keyboard.controller, k23_byte)
                    set k23_keyboard.controller to k23_deliver.controller
                    if k23_deliver.ok is yes then
                        set k23_keyboard.irqs to k23_keyboard.irqs + (k23_deliver.controller.irqs - k23_before)
                    else
                        set k23_keyboard.dropped to k23_keyboard.dropped + 1
                    end
                end
            end
            if controller_has_output(k23_keyboard.controller) is yes then
                set k23_read to controller_read_data(k23_keyboard.controller)
                set k23_keyboard.controller to k23_read.controller
                if k23_read.ok is yes and k23_read.response is not yes then
                    set k23_decoded to keyboard_decode(k23_keyboard, k23_read.value)
                    set k23_keyboard to k23_decoded.keyboard
                    if is_list(k23_decoded.events) is yes then
                        set k23_event_index to 0
                        while k23_event_index < length(k23_decoded.events)
                            set k23_event to k23_decoded.events[k23_event_index]
                            if k23_event is not nothing then
                                set k23_events to push(k23_events, k23_event)
                                set k23_text to k23_text + pk_ensure_text(k23_event.text)
                                set k23_count to k23_count + 1
                            end
                            set k23_event_index to k23_event_index + 1
                        end
                    else
                        if k23_decoded.ok is yes and k23_decoded.event is not nothing then
                            set k23_events to push(k23_events, k23_decoded.event)
                            set k23_text to k23_text + pk_ensure_text(k23_decoded.text)
                            set k23_count to k23_count + 1
                        end
                    end
                end
            end
        end
        set k23_keyboard.controller to controller_note_irq(k23_keyboard.controller)
        set k23_keyboard to keyboard_sync_leds(k23_keyboard)
        if k23_had is yes then
            set k23_keyboard.handled to k23_keyboard.handled + 1
        end
        give back {ok: yes, keyboard: k23_keyboard, events: k23_events, text: k23_text, count: k23_count, irq: keyboard_has_irq(k23_keyboard), reason: "ok"}
    end
    to keyboard_read_char(k24_keyboard)
        set k24_keyboard to pk_keyboard_sane(k24_keyboard)
        set k24_total to length(k24_keyboard.queue)
        set k24_index to pk_clamped_index(k24_keyboard.queue_index, k24_total)
        set k24_keyboard.queue_index to k24_index
        if k24_index >= k24_total then
            set k24_keyboard.queue to []
            set k24_keyboard.queue_index to 0
            give back {ok: no, keyboard: k24_keyboard, text: "", reason: "empty"}
        end
        set k24_entry to k24_keyboard.queue[k24_index]
        if is_text(k24_entry) is no then
            set k24_keyboard.dropped to k24_keyboard.dropped + 1
            set k24_index to k24_index + 1
            set k24_keyboard.queue_index to k24_index
            set k24_keyboard.reads to k24_keyboard.reads + 1
            if k24_index >= k24_total then
                set k24_keyboard.queue to []
                set k24_keyboard.queue_index to 0
            else
                if k24_index * 2 >= k24_total then
                    set k24_keyboard to pk_queue_compact(k24_keyboard)
                end
            end
            give back {ok: no, keyboard: k24_keyboard, text: "", reason: "bad_queue_entry"}
        end
        if length(k24_entry) > PS2_QUEUE_ENTRY_CAP then
            set k24_entry to text.slice(k24_entry, 0, PS2_QUEUE_ENTRY_CAP)
            set k24_keyboard.dropped to k24_keyboard.dropped + 1
        end
        set k24_text to pk_ensure_text(k24_entry)
        set k24_index to k24_index + 1
        set k24_keyboard.queue_index to k24_index
        set k24_keyboard.reads to k24_keyboard.reads + 1
        if k24_index >= k24_total then
            set k24_keyboard.queue to []
            set k24_keyboard.queue_index to 0
        else
            if k24_index * 2 >= k24_total then
                set k24_keyboard to pk_queue_compact(k24_keyboard)
            end
        end
        give back {ok: yes, keyboard: k24_keyboard, text: k24_text, reason: "ok"}
    end
    to keyboard_read_line(k25_keyboard)
        set k25_keyboard to pk_keyboard_sane(k25_keyboard)
        set k25_total to length(k25_keyboard.queue)
        set k25_start to pk_clamped_index(k25_keyboard.queue_index, k25_total)
        set k25_keyboard.queue_index to k25_start
        if k25_start >= k25_total then
            set k25_keyboard.queue to []
            set k25_keyboard.queue_index to 0
            give back {ok: no, keyboard: k25_keyboard, text: "", reason: "empty"}
        end
        set k25_index to k25_start
        set k25_found to no
        set k25_newline to 0
        while k25_index < k25_total and k25_found is no
            if k25_keyboard.queue[k25_index] is "\n" then
                set k25_found to yes
                set k25_newline to k25_index
            end
            set k25_index to k25_index + 1
        end
        if k25_found is no then
            give back {ok: no, keyboard: k25_keyboard, text: "", reason: "partial"}
        end
        set k25_text to ""
        set k25_truncated to no
        set k25_j to k25_start
        while k25_j <= k25_newline
            set k25_entry to k25_keyboard.queue[k25_j]
            if is_text(k25_entry) is no then
                set k25_keyboard.dropped to k25_keyboard.dropped + 1
            else
                if length(k25_entry) > PS2_QUEUE_ENTRY_CAP then
                    set k25_entry to text.slice(k25_entry, 0, PS2_QUEUE_ENTRY_CAP)
                    set k25_keyboard.dropped to k25_keyboard.dropped + 1
                end
            end
            set k25_add to pk_ensure_text(k25_entry)
            if length(k25_text) + length(k25_add) > PS2_QUEUE_CAP then
                set k25_room to PS2_QUEUE_CAP - length(k25_text)
                if k25_room > 0 then
                    set k25_text to k25_text + text.slice(k25_add, 0, k25_room)
                end
                set k25_truncated to yes
            else
                set k25_text to k25_text + k25_add
            end
            set k25_j to k25_j + 1
        end
        if k25_truncated is yes then
            set k25_keyboard.dropped to k25_keyboard.dropped + 1
        end
        set k25_keyboard.reads to k25_keyboard.reads + (k25_newline - k25_start + 1)
        set k25_keyboard.queue_index to k25_newline + 1
        set k25_keyboard to pk_queue_compact(k25_keyboard)
        give back {ok: yes, keyboard: k25_keyboard, text: k25_text, reason: "ok"}
    end
    to keyboard_clear_buffer(k26_keyboard)
        set k26_keyboard to pk_keyboard_sane(k26_keyboard)
        set k26_keyboard.dropped to k26_keyboard.dropped + length(k26_keyboard.inbox)
        set k26_keyboard.queue to []
        set k26_keyboard.queue_index to 0
        set k26_keyboard.typed to ""
        set k26_keyboard.events to []
        set k26_keyboard.last_event to nothing
        set k26_keyboard.inbox to []
        set k26_keyboard.led_pending to no
        set k26_keyboard.extended to no
        set k26_keyboard.break_pending to no
        set k26_keyboard.pause_remaining to 0
        set k26_keyboard.pause_expected to []
        set k26_keyboard.pause_buffer to []
        set k26_keyboard.pause_seq to []
        give back k26_keyboard
    end
    to keyboard_flush(k27_keyboard)
        set k27_keyboard to pk_keyboard_sane(k27_keyboard)
        set k27_ctrl to k27_keyboard.controller
        set k27_ctrl.out to []
        set k27_ctrl.response_flags to []
        set k27_ctrl.out_index to 0
        set k27_ctrl.bat_pending to no
        set k27_ctrl.overrun to no
        set k27_ctrl.pending to ""
        set k27_ctrl.last_was_command to no
        set k27_ctrl to controller_note_irq(k27_ctrl)
        set k27_keyboard.controller to k27_ctrl
        set k27_keyboard.events to []
        set k27_keyboard.queue to []
        set k27_keyboard.queue_index to 0
        set k27_keyboard.typed to ""
        set k27_keyboard.last_event to nothing
        set k27_keyboard.inbox to pk_ensure_list(k27_keyboard.inbox)
        set k27_keyboard.dropped to k27_keyboard.dropped + length(k27_keyboard.inbox)
        set k27_keyboard.inbox to []
        set k27_keyboard.led_pending to no
        set k27_keyboard.extended to no
        set k27_keyboard.break_pending to no
        set k27_keyboard.pause_remaining to 0
        set k27_keyboard.pause_expected to []
        set k27_keyboard.pause_buffer to []
        set k27_keyboard.pause_seq to []
        give back k27_keyboard
    end
    to keyboard_modifiers(k28_keyboard)
        set k28_keyboard to pk_keyboard_sane(k28_keyboard)
        give back {shift: k28_keyboard.shift, ctrl: k28_keyboard.ctrl, alt: k28_keyboard.alt, caps: k28_keyboard.caps, num: k28_keyboard.num, scroll: k28_keyboard.scroll, leds: k28_keyboard.leds}
    end
    to keyboard_stats(k29_keyboard)
        set k29_keyboard to pk_keyboard_sane(k29_keyboard)
        set k29_type_text to pk_cap_text(k29_keyboard.typed, PS2_TYPED_CAP)
        give back {scancode_set: k29_keyboard.scancode_set, set_error: k29_keyboard.set_error, init: k29_keyboard.init, init_reason: k29_keyboard.init_reason, failed_closed: k29_keyboard.failed_closed, self_test: k29_keyboard.self_test, interface_ok: k29_keyboard.interface_ok, config: k29_keyboard.config, bytes: k29_keyboard.bytes, makes: k29_keyboard.makes, breaks: k29_keyboard.breaks, unknown: k29_keyboard.unknown, irqs: k29_keyboard.irqs, handled: k29_keyboard.handled, reads: k29_keyboard.reads, dropped: k29_keyboard.dropped, overflow: k29_keyboard.overflow, inbox: length(k29_keyboard.inbox), led_pending: k29_keyboard.led_pending, events: length(k29_keyboard.events), queued: pk_queue_pending(k29_keyboard), typed: k29_type_text, leds: k29_keyboard.leds, led_writes: k29_keyboard.led_writes, pending: keyboard_pending(k29_keyboard), irq_line: keyboard_has_irq(k29_keyboard)}
    end
    to pk_reset_modifier_state(rms_keyboard)
        set rms_keyboard.shift to no
        set rms_keyboard.ctrl to no
        set rms_keyboard.alt to no
        set rms_keyboard.left_shift to no
        set rms_keyboard.right_shift to no
        set rms_keyboard.left_ctrl to no
        set rms_keyboard.right_ctrl to no
        set rms_keyboard.left_alt to no
        set rms_keyboard.right_alt to no
        set rms_keyboard.caps to no
        set rms_keyboard.num to no
        set rms_keyboard.num_explicit to no
        set rms_keyboard.scroll to no
        set rms_keyboard.leds to 0
        give back rms_keyboard
    end
    to keyboard_fail_closed(kfc_keyboard, kfc_reason)
        set kfc_keyboard to pk_keyboard_sane(kfc_keyboard)
        set kfc_ctrl to kfc_keyboard.controller
        set kfc_keyboard.dropped to kfc_keyboard.dropped + length(kfc_keyboard.inbox) + controller_pending_output(kfc_ctrl)
        set kfc_ctrl.irq_enabled to no
        set kfc_ctrl.keyboard_enabled to no
        set kfc_ctrl.self_test_ok to no
        set kfc_ctrl.out to []
        set kfc_ctrl.response_flags to []
        set kfc_ctrl.out_index to 0
        set kfc_ctrl.pending to ""
        set kfc_ctrl.bat_pending to no
        set kfc_ctrl.overrun to no
        set kfc_ctrl.last_was_command to no
        set kfc_ctrl.config to pk_set_bit(kfc_ctrl.config, 0, 0)
        set kfc_ctrl.config to pk_set_bit(kfc_ctrl.config, 4, 1)
        set kfc_ctrl to controller_note_irq(kfc_ctrl)
        set kfc_keyboard.controller to kfc_ctrl
        set kfc_keyboard.config to kfc_ctrl.config
        set kfc_keyboard.init to no
        set kfc_keyboard.init_reason to kfc_reason
        set kfc_keyboard.failed_closed to yes
        set kfc_keyboard.self_test to no
        set kfc_keyboard.interface_ok to no
        set kfc_keyboard.inbox to []
        set kfc_keyboard.queue to []
        set kfc_keyboard.queue_index to 0
        set kfc_keyboard.events to []
        set kfc_keyboard.typed to ""
        set kfc_keyboard.last_event to nothing
        set kfc_keyboard.led_pending to no
        set kfc_keyboard.extended to no
        set kfc_keyboard.break_pending to no
        set kfc_keyboard.pause_remaining to 0
        set kfc_keyboard.pause_expected to []
        set kfc_keyboard.pause_buffer to []
        set kfc_keyboard.pause_seq to []
        set kfc_keyboard to pk_reset_modifier_state(kfc_keyboard)
        give back kfc_keyboard
    end
    to keyboard_init(k30_keyboard)
        set k30_keyboard to pk_keyboard_sane(k30_keyboard)
        set k30_keyboard.self_test to no
        set k30_keyboard.interface_ok to no
        set k30_reset_ctrl to k30_keyboard.controller
        set k30_reset_ctrl.self_test_ok to no
        set k30_keyboard.controller to k30_reset_ctrl
        set k30_stale to no
        if controller_has_output(k30_keyboard.controller) is yes then
            set k30_stale to yes
        end
        if length(k30_keyboard.inbox) > 0 then
            set k30_stale to yes
        end
        if k30_keyboard.controller.pending is not "" then
            set k30_stale to yes
        end
        if k30_keyboard.controller.bat_pending is yes then
            set k30_stale to yes
        end
        set k30_keyboard to keyboard_flush(k30_keyboard)
        set k30_keyboard to pk_reset_modifier_state(k30_keyboard)
        if k30_keyboard.set_error is yes then
            give back keyboard_fail_closed(k30_keyboard, "bad_scancode_set")
        end
        if k30_stale is yes then
            give back keyboard_fail_closed(k30_keyboard, "self_test")
        end
        set k30_ok to yes
        set k30_reason to "ok"
        set k30_ctrl to k30_keyboard.controller
        set k30_self to controller_command(k30_ctrl, PS2_CMD_SELF_TEST)
        set k30_ctrl to k30_self.controller
        set k30_self_read to controller_read_data(k30_ctrl)
        set k30_ctrl to k30_self_read.controller
        if k30_self.ok is yes and k30_self_read.ok is yes and k30_self_read.response is yes and k30_self_read.value is PS2_SELFTEST_OK then
            set k30_keyboard.self_test to yes
        else
            set k30_ok to no
            set k30_reason to "self_test"
        end
        set k30_iface to controller_command(k30_ctrl, PS2_CMD_IFACE_TEST)
        set k30_ctrl to k30_iface.controller
        set k30_iface_read to controller_read_data(k30_ctrl)
        set k30_ctrl to k30_iface_read.controller
        if k30_iface.ok is yes and k30_iface_read.ok is yes and k30_iface_read.response is yes and k30_iface_read.value is PS2_IFACE_OK then
            set k30_keyboard.interface_ok to yes
        else
            if k30_ok is yes then
                set k30_ok to no
                set k30_reason to "interface"
            end
        end
        set k30_disable to controller_command(k30_ctrl, PS2_CMD_DISABLE_KBD)
        set k30_ctrl to k30_disable.controller
        if k30_disable.ok is no and k30_ok is yes then
            set k30_ok to no
            set k30_reason to "disable"
        end
        set k30_config_cmd to controller_command(k30_ctrl, PS2_CMD_READ_CONFIG)
        set k30_ctrl to k30_config_cmd.controller
        set k30_config_read to controller_read_data(k30_ctrl)
        set k30_ctrl to k30_config_read.controller
        if (k30_config_cmd.ok is no or k30_config_read.ok is no or k30_config_read.response is not yes) and k30_ok is yes then
            set k30_ok to no
            set k30_reason to "config_read"
        end
        set k30_config to k30_config_read.value
        set k30_config to pk_set_bit(k30_config, 0, 1)
        set k30_config to pk_set_bit(k30_config, 4, 0)
        set k30_write_cmd to controller_command(k30_ctrl, PS2_CMD_WRITE_CONFIG)
        set k30_ctrl to k30_write_cmd.controller
        set k30_write to controller_write_data(k30_ctrl, k30_config)
        set k30_ctrl to k30_write.controller
        if (k30_write_cmd.ok is no or k30_write.ok is no or k30_write.reason is not "write_config") and k30_ok is yes then
            set k30_ok to no
            set k30_reason to "config_write"
        end
        set k30_enable to controller_command(k30_ctrl, PS2_CMD_ENABLE_KBD)
        set k30_ctrl to k30_enable.controller
        if (k30_enable.ok is no or k30_enable.reason is not "keyboard_enabled" or k30_ctrl.keyboard_enabled is no) and k30_ok is yes then
            set k30_ok to no
            set k30_reason to "enable"
        end
        set k30_keyboard.controller to k30_ctrl
        if k30_ok is no then
            give back keyboard_fail_closed(k30_keyboard, k30_reason)
        end
        set k30_keyboard.config to k30_config
        set k30_keyboard.init to yes
        set k30_keyboard.init_reason to "ok"
        set k30_keyboard.failed_closed to no
        give back k30_keyboard
    end
    to pk_machine_shape(m0_value)
        if m0_value is nothing then
            give back no
        end
        if is_list(m0_value) is yes then
            give back no
        end
        if is_text(m0_value) is yes then
            give back no
        end
        if is_number(m0_value) is yes then
            give back no
        end
        if m0_value is yes then
            give back no
        end
        if m0_value is no then
            give back no
        end
        if m0_value.kind is not "ps2-keyboard-machine" then
            give back no
        end
        give back yes
    end
    to keyboard_machine_new()
        set m1_keyboard to keyboard_init(keyboard_new())
        give back {kind: "ps2-keyboard-machine", keyboard: m1_keyboard, irq: PS2_IRQ_KEYBOARD, vector: PS2_VECTOR_KEYBOARD, data_port: PS2_DATA_PORT, status_port: PS2_STATUS_PORT, command_port: PS2_COMMAND_PORT, mouse_irq: PS2_IRQ_MOUSE, irqs: 0, handled: 0}
    end
    to pk_machine_sane(m0_machine)
        if pk_machine_shape(m0_machine) is no then
            give back keyboard_machine_new()
        end
        set m0_machine.kind to "ps2-keyboard-machine"
        set m0_machine.keyboard to pk_keyboard_sane(m0_machine.keyboard)
        set m0_machine.irq to PS2_IRQ_KEYBOARD
        set m0_machine.vector to PS2_VECTOR_KEYBOARD
        set m0_machine.data_port to PS2_DATA_PORT
        set m0_machine.status_port to PS2_STATUS_PORT
        set m0_machine.command_port to PS2_COMMAND_PORT
        set m0_machine.mouse_irq to PS2_IRQ_MOUSE
        set m0_machine.irqs to pk_ensure_count(m0_machine.irqs)
        set m0_machine.handled to pk_ensure_count(m0_machine.handled)
        give back m0_machine
    end
    to keyboard_machine_send(m2_machine, m2_byte)
        set m2_machine to pk_machine_sane(m2_machine)
        set m2_before to m2_machine.keyboard
        set m2_result to keyboard_send(m2_before, m2_byte)
        set m2_machine.keyboard to m2_result.keyboard
        set m2_delta to m2_result.keyboard.irqs - m2_before.irqs
        if m2_delta > 0 then
            set m2_machine.irqs to m2_machine.irqs + m2_delta
        end
        give back {ok: m2_result.ok, machine: m2_machine, keyboard: m2_result.keyboard, value: m2_result.value, irq: m2_result.irq, reason: m2_result.reason}
    end
    to keyboard_machine_send_bytes(m3_machine, m3_bytes)
        set m3_machine to pk_machine_sane(m3_machine)
        set m3_before to m3_machine.keyboard
        set m3_result to keyboard_send_bytes(m3_before, m3_bytes)
        set m3_machine.keyboard to m3_result.keyboard
        set m3_delta to m3_result.keyboard.irqs - m3_before.irqs
        if m3_delta > 0 then
            set m3_machine.irqs to m3_machine.irqs + m3_delta
        end
        give back {ok: m3_result.ok, machine: m3_machine, keyboard: m3_result.keyboard, sent: m3_result.sent, results: m3_result.results, dropped: m3_result.dropped, irq: m3_result.irq, reason: m3_result.reason}
    end
    to keyboard_machine_irq(m4_machine)
        set m4_machine to pk_machine_sane(m4_machine)
        set m4_before to m4_machine.keyboard
        set m4_result to keyboard_irq(m4_before)
        set m4_machine.keyboard to m4_result.keyboard
        set m4_handled_delta to m4_result.keyboard.handled - m4_before.handled
        if m4_handled_delta > 0 then
            set m4_machine.handled to m4_machine.handled + m4_handled_delta
        end
        set m4_irq_delta to m4_result.keyboard.irqs - m4_before.irqs
        if m4_irq_delta > 0 then
            set m4_machine.irqs to m4_machine.irqs + m4_irq_delta
        end
        give back {ok: m4_result.ok, machine: m4_machine, keyboard: m4_result.keyboard, events: m4_result.events, text: m4_result.text, count: m4_result.count, irq: m4_result.irq, reason: m4_result.reason}
    end
    to keyboard_machine_read_char(m5_machine)
        set m5_machine to pk_machine_sane(m5_machine)
        set m5_result to keyboard_read_char(m5_machine.keyboard)
        set m5_machine.keyboard to m5_result.keyboard
        give back {ok: m5_result.ok, machine: m5_machine, keyboard: m5_result.keyboard, text: m5_result.text, reason: m5_result.reason}
    end
    to keyboard_machine_read_line(m6_machine)
        set m6_machine to pk_machine_sane(m6_machine)
        set m6_result to keyboard_read_line(m6_machine.keyboard)
        set m6_machine.keyboard to m6_result.keyboard
        give back {ok: m6_result.ok, machine: m6_machine, keyboard: m6_result.keyboard, text: m6_result.text, reason: m6_result.reason}
    end
    to keyboard_machine_flush(m7_machine)
        set m7_machine to pk_machine_sane(m7_machine)
        set m7_machine.keyboard to keyboard_flush(m7_machine.keyboard)
        give back {ok: yes, machine: m7_machine, keyboard: m7_machine.keyboard, reason: "ok"}
    end
    to keyboard_machine_stats(m8_machine)
        set m8_machine to pk_machine_sane(m8_machine)
        give back {kind: m8_machine.kind, irq: m8_machine.irq, vector: m8_machine.vector, mouse_irq: m8_machine.mouse_irq, irqs: m8_machine.irqs, handled: m8_machine.handled, keyboard: keyboard_stats(m8_machine.keyboard)}
    end
end
