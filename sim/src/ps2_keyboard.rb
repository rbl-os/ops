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
    constant PS2_MASK_CAP to 9007199254740991
    constant PS2_BIT_INDEX_MAX to 52
    constant PS2_SCAN_CAP to 4096
    constant PS2_TYPED_CAP to 65536
    constant PS2_PAUSE_CAP to 8
    constant PS2_REPLAY_CAP to 4096
    constant PS2_REPLAY_BUF_CAP to 64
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
    constant PS2_ATTEST_MODE to "hmac-sha256"
    constant PS2_CHECKSUM_DOMAIN to "rbos-ps2-i8042-hmac-sha256-v1"
    constant PS2_CHECKSUM_DOMAIN_BYTES to [114, 98, 111, 115, 45, 112, 115, 50, 45, 105, 56, 48, 52, 50, 45, 104, 109, 97, 99, 45, 115, 104, 97, 50, 53, 54, 45, 118, 49]
    constant PS2_RECORD_KEY_CAP to 256
    constant PK_RECORD_RESERVED_NAMES to ["False", "None", "True", "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass", "raise", "return", "try", "while", "with", "yield", "match", "case", "count", "index", "_fields", "_field_defaults", "_make", "_replace", "_asdict", "__getnewargs__"]
    constant PS2_ATTEST_DEVICE_FINGERPRINT_DOMAIN to "rbos-ps2-device-key-fingerprint-v1:"
    constant PS2_ATTEST_DEVICE_KEY_DOMAIN to "rbos-ps2-device-key-v1:"
    constant PS2_OS_CSPRNG_PATH to "/proc/sys/kernel/random/uuid"
    constant PS2_ATTEST_SEAL_MOD to 4294967291
    constant PS2_TEXT_HARD_CAP to PS2_TYPED_CAP
    constant PS2_TEXT_MEASURE_CHARS to PS2_TYPED_CAP * 2
    set PK_ATTEST_MEMORY_SECRET to {ok: no, key: [], fingerprint: ""}
    set PK_VERIFY_CACHE to {valid: no}
    set PK_CAP_VERIFY_CACHE to {valid: no}
    constant PK_AND4 to [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 0, 2, 2, 0, 0, 2, 2, 0, 0, 2, 2, 0, 0, 2, 2, 0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3, 0, 0, 0, 0, 4, 4, 4, 4, 0, 0, 0, 0, 4, 4, 4, 4, 0, 1, 0, 1, 4, 5, 4, 5, 0, 1, 0, 1, 4, 5, 4, 5, 0, 0, 2, 2, 4, 4, 6, 6, 0, 0, 2, 2, 4, 4, 6, 6, 0, 1, 2, 3, 4, 5, 6, 7, 0, 1, 2, 3, 4, 5, 6, 7, 0, 0, 0, 0, 0, 0, 0, 0, 8, 8, 8, 8, 8, 8, 8, 8, 0, 1, 0, 1, 0, 1, 0, 1, 8, 9, 8, 9, 8, 9, 8, 9, 0, 0, 2, 2, 0, 0, 2, 2, 8, 8, 10, 10, 8, 8, 10, 10, 0, 1, 2, 3, 0, 1, 2, 3, 8, 9, 10, 11, 8, 9, 10, 11, 0, 0, 0, 0, 4, 4, 4, 4, 8, 8, 8, 8, 12, 12, 12, 12, 0, 1, 0, 1, 4, 5, 4, 5, 8, 9, 8, 9, 12, 13, 12, 13, 0, 0, 2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 14, 14, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
    constant PK_POW2 to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    constant PK_SHA256_K to [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
    constant PK_SHA256_H to [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    constant PS2_CHECKSUM_MSG_CAP to 65536
    constant PS2_SHA256_MSG_CAP to 65536
    constant PS2_COPY_DEPTH_CAP to 16
    constant PS2_COPY_NODE_CAP to 16384
    constant PS2_COPY_LIST_CAP to 65536
    constant PS2_EVENT_CLONE_NODE_CAP to 65536
    constant PK_SET2_NAMES to ["", "f9", "", "f5", "f3", "f1", "f2", "f12", "", "f10", "f8", "f6", "f4", "tab", "`", "", "", "left_alt", "left_shift", "", "left_ctrl", "q", "1", "", "", "", "z", "s", "a", "w", "2", "", "", "c", "x", "d", "e", "4", "3", "", "", "space", "v", "f", "t", "r", "5", "", "", "n", "b", "h", "g", "y", "6", "", "", "", "m", "j", "u", "7", "8", "", "", ",", "k", "i", "o", "0", "9", "", "", ".", "/", "l", ";", "p", "-", "", "", "", "'", "", "[", "=", "", "", "caps_lock", "right_shift", "enter", "]", "", "\\", "", "", "", "", "", "", "", "", "backspace", "", "", "keypad_1", "", "keypad_4", "keypad_7", "", "", "", "keypad_0", "keypad_decimal", "keypad_2", "keypad_5", "keypad_6", "keypad_8", "escape", "num_lock", "f11", "keypad_add", "keypad_3", "keypad_sub", "keypad_mul", "keypad_9", "scroll_lock", ""]
    constant PK_SET1_KEYPAD_NAMES to ["", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "keypad_7", "keypad_8", "keypad_9", "", "keypad_4", "keypad_5", "keypad_6", "", "keypad_1", "keypad_2", "keypad_3", "keypad_0", "keypad_decimal", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", ""]
    constant PK_SET2_EXT_NAMES to ["", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "right_alt", "", "", "right_ctrl", "", "", "", "", "", "", "", "", "", "", "left_gui", "", "", "", "", "", "", "", "right_gui", "", "", "", "", "", "", "", "menu", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "keypad_div", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "keypad_enter", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "end", "", "left", "home", "", "", "", "insert", "delete", "down", "clear", "right", "up", "", "", "", "", "page_down", "", "print_screen", "page_up", "", ""]
    constant PK_SET1_NAMES to ["", "escape", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", "backspace", "tab", "q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]", "enter", "left_ctrl", "a", "s", "d", "f", "g", "h", "j", "k", "l", ";", "'", "`", "left_shift", "\\", "z", "x", "c", "v", "b", "n", "m", ",", ".", "/", "right_shift", "keypad_mul", "left_alt", "space", "caps_lock", "f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "num_lock", "scroll_lock", "home", "up", "page_up", "keypad_sub", "left", "clear", "right", "keypad_add", "end", "down", "page_down", "insert", "delete", "", "", "", "f11", "f12", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", ""]
    constant PK_SET1_EXT_NAMES to ["", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "keypad_enter", "right_ctrl", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "keypad_div", "", "print_screen", "right_alt", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "home", "up", "page_up", "", "left", "", "right", "", "end", "down", "page_down", "insert", "delete", "", "", "", "", "", "", "", "left_gui", "right_gui", "menu", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", ""]
    to pk_list_set(h1_items, h1_index, h1_value)
        if is_list(h1_items) is no then
            give back []
        end
        if is_number(h1_index) is no then
            give back h1_items
        end
        if h1_index is not h1_index then
            give back h1_items
        end
        if h1_index - h1_index is not 0 then
            give back h1_items
        end
        if floor(h1_index) is not h1_index then
            give back h1_items
        end
        if h1_index < 0 or h1_index >= length(h1_items) then
            give back h1_items
        end
        set h1_prefix to take(h1_items, h1_index)
        set h1_suffix to skip(h1_items, h1_index + 1)
        set h1_out to chain(h1_prefix, [h1_value], h1_suffix)
        give back h1_out
    end
    to pk_pop(h3_items)
        if is_list(h3_items) is no then
            give back {ok: no, value: "", items: [], reason: "bad_list"}
        end
        if length(h3_items) is 0 then
            give back {ok: no, value: "", items: h3_items, reason: "empty"}
        end
        set h3_value to h3_items[0]
        set h3_rest to skip(h3_items, 1)
        give back {ok: yes, value: h3_value, items: h3_rest, reason: "ok"}
    end
    to pk_is_nan(nv_value)
        if is_number(nv_value) is no then
            give back no
        end
        if nv_value is not nv_value then
            give back yes
        end
        if nv_value > 0 or nv_value < 0 then
            give back no
        end
        if nv_value - nv_value is not 0 then
            give back yes
        end
        give back no
    end
    to pk_is_byte(h5b_value)
        if is_number(h5b_value) is no then
            give back no
        end
        if h5b_value is not h5b_value then
            give back no
        end
        if pk_is_nan(h5b_value) is yes then
            give back no
        end
        if h5b_value - h5b_value is not 0 then
            give back no
        end
        if h5b_value < 0 or h5b_value > 255 then
            give back no
        end
        if floor(h5b_value) is not h5b_value then
            give back no
        end
        give back yes
    end
    to pk_clamped_index(ci_value, ci_total)
        set ci_max to 0
        if is_number(ci_total) is yes then
            if pk_is_nan(ci_total) is no then
                if ci_total > 0 and floor(ci_total) is ci_total then
                    set ci_max to ci_total
                    if ci_max > PS2_MASK_CAP then
                        set ci_max to PS2_MASK_CAP
                    end
                end
            end
        end
        set ci_index to ci_value
        if is_number(ci_index) is no then
            give back 0
        end
        if pk_is_nan(ci_index) is yes then
            give back 0
        end
        if floor(ci_index) is not ci_index then
            give back 0
        end
        if ci_index < 0 then
            give back 0
        end
        if ci_index > ci_max then
            give back ci_max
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
    to pk_bytes_safe(bs_value)
        if is_text(bs_value) is no then
            give back {ok: no, bytes: []}
        end
        set bs_bytes to []
        try
            set bs_bytes to bytes_from_text(bs_value)
        catch bs_err
            give back {ok: no, bytes: []}
        end
        if is_list(bs_bytes) is no then
            give back {ok: no, bytes: []}
        end
        give back {ok: yes, bytes: bs_bytes}
    end
    to pk_text_from_bytes_safe(tfb_value)
        if is_list(tfb_value) is no then
            give back {ok: no, text: ""}
        end
        set tfb_text to ""
        try
            set tfb_text to bytes_text(tfb_value)
        catch tfb_err
            give back {ok: no, text: ""}
        end
        if is_text(tfb_text) is no then
            give back {ok: no, text: ""}
        end
        give back {ok: yes, text: tfb_text}
    end
    to pk_is_count(ic_value)
        if is_number(ic_value) is no then
            give back no
        end
        if ic_value is not ic_value then
            give back no
        end
        if ic_value < 0 or ic_value > PS2_MASK_CAP then
            give back no
        end
        if floor(ic_value) is not ic_value then
            give back no
        end
        give back yes
    end
    to pk_is_cap(cp_value)
        if is_number(cp_value) is no then
            give back no
        end
        if pk_is_nan(cp_value) is yes then
            give back no
        end
        if cp_value < 0 or cp_value > PS2_MASK_CAP then
            give back no
        end
        if floor(cp_value) is not cp_value then
            give back no
        end
        give back yes
    end
    to pk_is_bounded_int(bi_value, bi_max)
        if pk_is_cap(bi_max) is no then
            give back no
        end
        if is_number(bi_value) is no then
            give back no
        end
        if bi_value < 0 or bi_value > bi_max then
            give back no
        end
        if bi_value is not bi_value then
            give back no
        end
        if bi_value - bi_value is not 0 then
            give back no
        end
        if floor(bi_value) is not bi_value then
            give back no
        end
        give back yes
    end
    to pk_ensure_count(ec_value)
        if pk_is_count(ec_value) is no then
            give back 0
        end
        give back floor(ec_value)
    end
    to pk_sat_add(sa_value, sa_delta)
        set sa_base to 0
        if is_number(sa_value) is yes then
            if pk_is_nan(sa_value) is yes then
                give back PS2_MASK_CAP
            end
            if sa_value > 0 then
                if sa_value > PS2_MASK_CAP then
                    set sa_base to PS2_MASK_CAP
                else
                    set sa_base to floor(sa_value)
                end
            end
        end
        set sa_add to 0
        if is_number(sa_delta) is yes then
            if pk_is_nan(sa_delta) is yes then
                give back PS2_MASK_CAP
            end
            if sa_delta > 0 then
                if sa_delta > PS2_MASK_CAP then
                    set sa_add to PS2_MASK_CAP
                else
                    set sa_add to floor(sa_delta)
                end
            end
        end
        if sa_add > PS2_MASK_CAP - sa_base then
            give back PS2_MASK_CAP
        end
        give back sa_base + sa_add
    end
    to pk_text_loss_count(tl_value)
        if is_text(tl_value) is yes then
            if length(tl_value) > 0 then
                set tl_chars to length(tl_value)
                set tl_n to tl_chars
                if tl_chars <= PS2_TEXT_MEASURE_CHARS then
                    try
                        set tl_n to length(bytes_from_text(tl_value))
                    catch tl_err
                        set tl_n to tl_chars
                    end
                else
                    set tl_n to 0
                    set tl_pos to 0
                    while tl_pos < tl_chars and tl_n < PS2_MASK_CAP
                        set tl_take to PS2_TEXT_MEASURE_CHARS
                        if tl_pos + tl_take > tl_chars then
                            set tl_take to tl_chars - tl_pos
                        end
                        set tl_window to text.slice(tl_value, tl_pos, tl_take)
                        set tl_part to tl_take
                        try
                            set tl_part to length(bytes_from_text(tl_window))
                        catch tl_err
                            set tl_part to tl_take
                        end
                        set tl_n to pk_sat_add(tl_n, tl_part)
                        set tl_pos to tl_pos + tl_take
                    end
                end
                if tl_n < 1 then
                    set tl_n to 1
                end
                if tl_n > PS2_MASK_CAP then
                    set tl_n to PS2_MASK_CAP
                end
                give back tl_n
            end
            give back 1
        end
        if is_list(tl_value) is yes then
            set tl_n to length(tl_value)
            if tl_n < 1 then
                give back 1
            end
            if tl_n > PS2_MASK_CAP then
                set tl_n to PS2_MASK_CAP
            end
            give back tl_n
        end
        if is_record(tl_value) is yes then
            set tl_n to length(keys(tl_value))
            if tl_n < 1 then
                give back 1
            end
            if tl_n > PS2_MASK_CAP then
                set tl_n to PS2_MASK_CAP
            end
            give back tl_n
        end
        give back 1
    end
    to pk_buffer_loss_count(bl_value)
        if bl_value is nothing then
            give back 0
        end
        if is_list(bl_value) is yes then
            give back length(bl_value)
        end
        if is_text(bl_value) is yes and length(bl_value) is 0 then
            give back 0
        end
        give back pk_text_loss_count(bl_value)
    end
    to pk_list_loss_count(ll_items, ll_start, ll_end)
        set ll_loss to 0
        if is_list(ll_items) is yes then
            if is_number(ll_start) is no or is_number(ll_end) is no then
                give back 0
            end
            if pk_is_nan(ll_start) is yes or pk_is_nan(ll_end) is yes then
                give back 0
            end
            set ll_i to floor(ll_start)
            set ll_stop to floor(ll_end)
            if ll_i < 0 then
                set ll_i to 0
            end
            if ll_stop > length(ll_items) then
                set ll_stop to length(ll_items)
            end
            if ll_stop > PS2_COPY_LIST_CAP then
                set ll_stop to PS2_COPY_LIST_CAP
            end
            while ll_i < ll_stop
                set ll_loss to pk_sat_add(ll_loss, pk_text_loss_count(ll_items[ll_i]))
                set ll_i to ll_i + 1
            end
        end
        give back ll_loss
    end
    to pk_sat_mul(sm_value, sm_factor)
        set sm_left to 0
        if is_number(sm_value) is yes then
            if pk_is_nan(sm_value) is yes then
                give back PS2_MASK_CAP
            end
            if sm_value > 0 then
                if sm_value > PS2_MASK_CAP then
                    set sm_left to PS2_MASK_CAP
                else
                    set sm_left to floor(sm_value)
                end
            end
        end
        set sm_right to 0
        if is_number(sm_factor) is yes then
            if pk_is_nan(sm_factor) is yes then
                give back PS2_MASK_CAP
            end
            if sm_factor > 0 then
                if sm_factor > PS2_MASK_CAP then
                    set sm_right to PS2_MASK_CAP
                else
                    set sm_right to floor(sm_factor)
                end
            end
        end
        if sm_left is 0 then
            give back 0
        end
        if sm_right is 0 then
            give back 0
        end
        if sm_left > floor(PS2_MASK_CAP / sm_right) then
            give back PS2_MASK_CAP
        end
        if sm_left * sm_right > PS2_MASK_CAP then
            give back PS2_MASK_CAP
        end
        give back sm_left * sm_right
    end
    to pk_codepoint_allowed(cp_value)
        if is_number(cp_value) is no then
            give back no
        end
        if pk_is_nan(cp_value) is yes then
            give back no
        end
        if floor(cp_value) is not cp_value then
            give back no
        end
        if cp_value >= 32 and cp_value <= 126 then
            give back yes
        end
        if cp_value >= 160 and cp_value <= 172 then
            give back yes
        end
        if cp_value >= 174 and cp_value <= 846 then
            give back yes
        end
        if cp_value >= 848 and cp_value <= 879 then
            give back yes
        end
        if cp_value >= 880 and cp_value <= 1327 then
            give back yes
        end
        if cp_value >= 1424 and cp_value <= 1524 then
            give back yes
        end
        if cp_value >= 7680 and cp_value <= 8191 then
            give back yes
        end
        if cp_value >= 8192 and cp_value <= 8202 then
            give back yes
        end
        if cp_value >= 8208 and cp_value <= 8231 then
            give back yes
        end
        if cp_value >= 8240 and cp_value <= 8286 then
            give back yes
        end
        if cp_value >= 8352 and cp_value <= 8383 then
            give back yes
        end
        if cp_value >= 8448 and cp_value <= 8527 then
            give back yes
        end
        if cp_value >= 8592 and cp_value <= 9983 then
            give back yes
        end
        if cp_value >= 9984 and cp_value <= 10175 then
            give back yes
        end
        if cp_value >= 12288 and cp_value <= 12351 then
            give back yes
        end
        if cp_value >= 12352 and cp_value <= 12543 then
            give back yes
        end
        if cp_value >= 13312 and cp_value <= 19903 then
            give back yes
        end
        if cp_value >= 19968 and cp_value <= 40959 then
            give back yes
        end
        if cp_value >= 44032 and cp_value <= 55203 then
            give back yes
        end
        if cp_value >= 63744 and cp_value <= 64255 then
            give back yes
        end
        if cp_value >= 65281 and cp_value <= 65374 then
            give back yes
        end
        if cp_value >= 127744 and cp_value <= 129791 then
            give back yes
        end
        give back no
    end
    to pk_char_has_unsafe_control(cu_char)
        if is_text(cu_char) is no then
            give back yes
        end
        set cu_text to cu_char
        if cu_text is "" then
            give back no
        end
        set cu_parsed to pk_bytes_safe(cu_text)
        if cu_parsed.ok is no then
            give back yes
        end
        set cu_bytes to cu_parsed.bytes
        set cu_len to length(cu_bytes)
        if cu_len is 0 then
            give back no
        end
        set cu_b0 to cu_bytes[0]
        if cu_b0 < 128 then
            if cu_len is not 1 then
                give back yes
            end
            if cu_b0 is 9 or cu_b0 is 10 then
                give back no
            end
            if pk_codepoint_allowed(cu_b0) is yes then
                give back no
            end
            give back yes
        end
        set cu_cp to -1
        if cu_b0 >= 194 and cu_b0 <= 223 then
            if cu_len is not 2 then
                give back yes
            end
            set cu_b1 to cu_bytes[1]
            if cu_b1 >= 128 and cu_b1 <= 191 then
                set cu_cp to (cu_b0 - 192) * 64 + (cu_b1 - 128)
            end
        else
            if cu_b0 >= 224 and cu_b0 <= 239 then
                if cu_len is not 3 then
                    give back yes
                end
                set cu_b1 to cu_bytes[1]
                set cu_b2 to cu_bytes[2]
                if cu_b1 >= 128 and cu_b1 <= 191 and cu_b2 >= 128 and cu_b2 <= 191 then
                    set cu_cp to (cu_b0 - 224) * 4096 + (cu_b1 - 128) * 64 + (cu_b2 - 128)
                    if cu_cp < 2048 then
                        set cu_cp to -1
                    end
                    if cu_cp >= 55296 and cu_cp <= 57343 then
                        set cu_cp to -1
                    end
                end
            else
                if cu_b0 >= 240 and cu_b0 <= 244 then
                    if cu_len is not 4 then
                        give back yes
                    end
                    set cu_b1 to cu_bytes[1]
                    set cu_b2 to cu_bytes[2]
                    set cu_b3 to cu_bytes[3]
                    if cu_b1 >= 128 and cu_b1 <= 191 and cu_b2 >= 128 and cu_b2 <= 191 and cu_b3 >= 128 and cu_b3 <= 191 then
                        set cu_cp to (cu_b0 - 240) * 262144 + (cu_b1 - 128) * 4096 + (cu_b2 - 128) * 64 + (cu_b3 - 128)
                        if cu_cp < 65536 or cu_cp > 1114111 then
                            set cu_cp to -1
                        end
                    end
                end
            end
        end
        if cu_cp < 0 then
            give back yes
        end
        if pk_codepoint_allowed(cu_cp) is yes then
            give back no
        end
        give back yes
    end
    to pk_text_measure_bytes(tm_value)
        if is_text(tm_value) is no then
            give back 0
        end
        set tm_chars to length(tm_value)
        if tm_chars <= 0 then
            give back 0
        end
        if tm_chars <= PS2_TEXT_MEASURE_CHARS then
            set tm_bytes_len to tm_chars
            try
                set tm_bytes_len to length(bytes_from_text(tm_value))
            catch tm_err
                set tm_bytes_len to tm_chars
            end
            if tm_bytes_len > PS2_MASK_CAP then
                set tm_bytes_len to PS2_MASK_CAP
            end
            give back tm_bytes_len
        end
        set tm_total to 0
        set tm_pos to 0
        while tm_pos < tm_chars and tm_total < PS2_MASK_CAP
            set tm_take to PS2_TEXT_MEASURE_CHARS
            if tm_pos + tm_take > tm_chars then
                set tm_take to tm_chars - tm_pos
            end
            set tm_window to text.slice(tm_value, tm_pos, tm_take)
            set tm_part to tm_take
            try
                set tm_part to length(bytes_from_text(tm_window))
            catch tm_err
                set tm_part to tm_take
            end
            set tm_total to pk_sat_add(tm_total, tm_part)
            set tm_pos to tm_pos + tm_take
        end
        if tm_total > PS2_MASK_CAP then
            set tm_total to PS2_MASK_CAP
        end
        give back tm_total
    end
    to pk_text_is_ascii(ta_value)
        if is_text(ta_value) is no then
            give back no
        end
        set ta_text to ta_value
        if ta_text is "" then
            give back yes
        end
        if length(ta_text) > PS2_TEXT_HARD_CAP then
            give back no
        end
        set ta_parsed to pk_bytes_safe(ta_text)
        if ta_parsed.ok is no then
            give back no
        end
        set ta_bytes to ta_parsed.bytes
        if length(ta_bytes) is not length(ta_text) then
            give back no
        end
        set ta_i to 0
        while ta_i < length(ta_bytes)
            set ta_b to ta_bytes[ta_i]
            if pk_is_byte(ta_b) is no then
                give back no
            end
            if floor(ta_b) > 127 then
                give back no
            end
            set ta_i to ta_i + 1
        end
        give back yes
    end
    to pk_text_ascii_safe(as_value)
        if is_text(as_value) is no then
            give back no
        end
        set as_text to as_value
        if as_text is "" then
            give back yes
        end
        if length(as_text) > PS2_TEXT_HARD_CAP then
            give back no
        end
        set as_parsed to pk_bytes_safe(as_text)
        if as_parsed.ok is no then
            give back no
        end
        set as_bytes to as_parsed.bytes
        if length(as_bytes) is not length(as_text) then
            give back no
        end
        set as_i to 0
        while as_i < length(as_bytes)
            set as_b to as_bytes[as_i]
            if pk_is_byte(as_b) is no then
                give back no
            end
            set as_b to floor(as_b)
            if as_b is 9 or as_b is 10 then
                set as_i to as_i + 1
            else
                if as_b >= 32 and as_b <= 126 then
                    set as_i to as_i + 1
                else
                    give back no
                end
            end
        end
        give back yes
    end
    to pk_text_printable_ascii(pa_value)
        if is_text(pa_value) is no then
            give back no
        end
        set pa_text to pa_value
        if pa_text is "" then
            give back yes
        end
        if length(pa_text) > PS2_TEXT_HARD_CAP then
            give back no
        end
        set pa_parsed to pk_bytes_safe(pa_text)
        if pa_parsed.ok is no then
            give back no
        end
        set pa_bytes to pa_parsed.bytes
        if length(pa_bytes) is not length(pa_text) then
            give back no
        end
        set pa_i to 0
        while pa_i < length(pa_bytes)
            set pa_b to pa_bytes[pa_i]
            if pk_is_byte(pa_b) is no then
                give back no
            end
            set pa_b to floor(pa_b)
            if pa_b < 32 or pa_b > 126 then
                give back no
            end
            set pa_i to pa_i + 1
        end
        give back yes
    end
    to pk_text_has_forbidden_ascii_control(fc_text)
        if is_text(fc_text) is no then
            give back yes
        end
        if fc_text is "" then
            give back no
        end
        if length(fc_text) > PS2_TEXT_HARD_CAP then
            give back yes
        end
        set fc_parsed to pk_bytes_safe(fc_text)
        if fc_parsed.ok is no then
            give back yes
        end
        set fc_bytes to fc_parsed.bytes
        if length(fc_bytes) is not length(fc_text) then
            give back yes
        end
        if regex_is_match(fc_text, "[^\\x09\\x0A\\x20-\\x7E]") is yes then
            give back yes
        end
        give back no
    end
    to pk_utf8_step(us_bytes, us_pos)
        if is_list(us_bytes) is no then
            give back {cp: -1, step: 1, valid: no}
        end
        set us_len to length(us_bytes)
        if pk_is_count(us_pos) is no or us_pos < 0 or us_pos >= us_len then
            give back {cp: -1, step: 1, valid: no}
        end
        set us_b0 to us_bytes[us_pos]
        if pk_is_byte(us_b0) is no then
            give back {cp: -1, step: 1, valid: no}
        end
        set us_b0 to floor(us_b0)
        if us_b0 < 128 then
            give back {cp: us_b0, step: 1, valid: yes}
        end
        if us_b0 >= 194 and us_b0 <= 223 and us_pos + 2 <= us_len then
            set us_b1 to us_bytes[us_pos + 1]
            if pk_is_byte(us_b1) is yes then
                set us_b1 to floor(us_b1)
                if us_b1 >= 128 and us_b1 <= 191 then
                    give back {cp: (us_b0 - 192) * 64 + (us_b1 - 128), step: 2, valid: yes}
                end
            end
            give back {cp: -1, step: 1, valid: no}
        end
        if us_b0 >= 224 and us_b0 <= 239 and us_pos + 3 <= us_len then
            set us_b1 to us_bytes[us_pos + 1]
            set us_b2 to us_bytes[us_pos + 2]
            if pk_is_byte(us_b1) is yes and pk_is_byte(us_b2) is yes then
                set us_b1 to floor(us_b1)
                set us_b2 to floor(us_b2)
                if us_b1 >= 128 and us_b1 <= 191 and us_b2 >= 128 and us_b2 <= 191 then
                    set us_cp to (us_b0 - 224) * 4096 + (us_b1 - 128) * 64 + (us_b2 - 128)
                    if us_cp >= 2048 and (us_cp < 55296 or us_cp > 57343) then
                        give back {cp: us_cp, step: 3, valid: yes}
                    end
                end
            end
            give back {cp: -1, step: 1, valid: no}
        end
        if us_b0 >= 240 and us_b0 <= 244 and us_pos + 4 <= us_len then
            set us_b1 to us_bytes[us_pos + 1]
            set us_b2 to us_bytes[us_pos + 2]
            set us_b3 to us_bytes[us_pos + 3]
            if pk_is_byte(us_b1) is yes and pk_is_byte(us_b2) is yes and pk_is_byte(us_b3) is yes then
                set us_b1 to floor(us_b1)
                set us_b2 to floor(us_b2)
                set us_b3 to floor(us_b3)
                if us_b1 >= 128 and us_b1 <= 191 and us_b2 >= 128 and us_b2 <= 191 and us_b3 >= 128 and us_b3 <= 191 then
                    set us_cp to (us_b0 - 240) * 262144 + (us_b1 - 128) * 4096 + (us_b2 - 128) * 64 + (us_b3 - 128)
                    if us_cp >= 65536 and us_cp <= 1114111 then
                        give back {cp: us_cp, step: 4, valid: yes}
                    end
                end
            end
        end
        give back {cp: -1, step: 1, valid: no}
    end
    to pk_utf8_prefix_bytes(pb_bytes, pb_max_chars)
        if is_list(pb_bytes) is no then
            give back []
        end
        if pk_is_count(pb_max_chars) is no or pb_max_chars <= 0 then
            give back []
        end
        set pb_limit to floor(pb_max_chars)
        set pb_len to length(pb_bytes)
        if pb_limit > PS2_SCAN_CAP then
            set pb_limit to PS2_SCAN_CAP
        end
        if pb_len > PS2_TYPED_CAP * 4 then
            set pb_len to PS2_TYPED_CAP * 4
        end
        set pb_pos to 0
        set pb_chars to 0
        while pb_pos < pb_len and pb_chars < pb_limit
            set pb_step to pk_utf8_step(pb_bytes, pb_pos)
            if pb_step.valid is no then
                give back take(pb_bytes, pb_pos)
            end
            set pb_pos to pb_pos + pb_step.step
            set pb_chars to pb_chars + 1
        end
        give back take(pb_bytes, pb_pos)
    end
    to pk_utf8_prefix_chars(pc_text, pc_max_chars)
        if is_text(pc_text) is no then
            give back ""
        end
        set pc_limit to pk_ensure_count(pc_max_chars)
        if pc_limit <= 0 then
            give back ""
        end
        if pc_limit > PS2_SCAN_CAP then
            set pc_limit to PS2_SCAN_CAP
        end
        set pc_window to pc_text
        if length(pc_text) > pc_limit then
            set pc_window to text.slice(pc_text, 0, pc_limit)
        end
        set pc_parsed to pk_bytes_safe(pc_window)
        if pc_parsed.ok is no then
            give back ""
        end
        set pc_bytes to pc_parsed.bytes
        give back bytes_text(pk_utf8_prefix_bytes(pc_bytes, pc_limit))
    end
    to pk_text_has_unsafe_control(hc_value)
        if is_text(hc_value) is no then
            give back yes
        end
        set hc_text to hc_value
        if hc_text is "" then
            give back no
        end
        if length(hc_text) > PS2_TEXT_HARD_CAP then
            give back yes
        end
        set hc_parsed to pk_bytes_safe(hc_text)
        if hc_parsed.ok is no then
            give back yes
        end
        set hc_bytes to hc_parsed.bytes
        set hc_i to 0
        set hc_len to length(hc_bytes)
        while hc_i < hc_len
            set hc_step to pk_utf8_step(hc_bytes, hc_i)
            if hc_step.valid is no then
                give back yes
            end
            set hc_cp to hc_step.cp
            if hc_cp < 128 then
                if hc_cp is not 9 and hc_cp is not 10 then
                    if hc_cp < 32 or hc_cp > 126 then
                        give back yes
                    end
                end
            else
                if pk_codepoint_allowed(hc_cp) is no then
                    give back yes
                end
            end
            set hc_i to hc_i + hc_step.step
        end
        give back no
    end
    to pk_char_codepoint(cc_char)
        set cc_parsed to pk_bytes_safe(pk_ensure_text(cc_char))
        if cc_parsed.ok is no then
            give back -1
        end
        set cc_bytes to cc_parsed.bytes
        set cc_len to length(cc_bytes)
        if cc_len is 0 then
            give back -1
        end
        set cc_b0 to cc_bytes[0]
        if cc_len is 1 then
            give back cc_b0
        end
        if cc_len is 2 then
            if cc_b0 >= 194 and cc_b0 <= 223 then
                set cc_b1 to cc_bytes[1]
                if cc_b1 >= 128 and cc_b1 <= 191 then
                    give back (cc_b0 - 192) * 64 + (cc_b1 - 128)
                end
            end
            give back -1
        end
        if cc_len is 3 then
            if cc_b0 >= 224 and cc_b0 <= 239 then
                set cc_b1 to cc_bytes[1]
                set cc_b2 to cc_bytes[2]
                if cc_b1 >= 128 and cc_b1 <= 191 and cc_b2 >= 128 and cc_b2 <= 191 then
                    set cc_cp to (cc_b0 - 224) * 4096 + (cc_b1 - 128) * 64 + (cc_b2 - 128)
                    if cc_cp >= 2048 and (cc_cp < 55296 or cc_cp > 57343) then
                        give back cc_cp
                    end
                end
            end
            give back -1
        end
        if cc_len is 4 then
            if cc_b0 >= 240 and cc_b0 <= 244 then
                set cc_b1 to cc_bytes[1]
                set cc_b2 to cc_bytes[2]
                set cc_b3 to cc_bytes[3]
                if cc_b1 >= 128 and cc_b1 <= 191 and cc_b2 >= 128 and cc_b2 <= 191 and cc_b3 >= 128 and cc_b3 <= 191 then
                    set cc_cp to (cc_b0 - 240) * 262144 + (cc_b1 - 128) * 4096 + (cc_b2 - 128) * 64 + (cc_b3 - 128)
                    if cc_cp >= 65536 and cc_cp <= 1114111 then
                        give back cc_cp
                    end
                end
            end
            give back -1
        end
        give back -1
    end
    to pk_ascii_printable_char(ap_code)
        if pk_is_byte(ap_code) is no then
            give back ""
        end
        if ap_code < 33 or ap_code > 126 then
            give back ""
        end
        give back bytes_text([floor(ap_code)])
    end
    to pk_cap_text_bytes(tb_value, tb_cap)
        if is_text(tb_value) is no then
            give back ""
        end
        set tb_text to tb_value
        set tb_limit to pk_ensure_count(tb_cap)
        if tb_limit > PS2_TEXT_HARD_CAP then
            set tb_limit to PS2_TEXT_HARD_CAP
        end
        if tb_limit <= 0 then
            give back ""
        end
        if tb_text is "" then
            give back ""
        end
        set tb_window to tb_text
        if length(tb_text) > tb_limit then
            set tb_window to text.slice(tb_text, 0, tb_limit)
        end
        set tb_bytes to []
        try
            set tb_bytes to bytes_from_text(tb_window)
        catch tb_err
            give back ""
        end
        set tb_total to length(tb_bytes)
        if tb_total is 0 then
            give back ""
        end
        if tb_total is length(tb_window) then
            if tb_limit < tb_total then
                give back text.slice(tb_window, 0, tb_limit)
            end
            give back tb_window
        end
        set tb_used to 0
        set tb_pos to 0
        while tb_pos < tb_total and tb_used < tb_limit
            set tb_step to pk_utf8_step(tb_bytes, tb_pos)
            if tb_step.valid is no then
                give back ""
            end
            if tb_used + tb_step.step <= tb_limit then
                set tb_used to tb_used + tb_step.step
                set tb_pos to tb_pos + tb_step.step
            else
                set tb_pos to tb_total
            end
        end
        if tb_used >= tb_total then
            give back tb_window
        end
        give back bytes_text(take(tb_bytes, tb_used))
    end
    to pk_cap_text_meta(tb_value, tb_cap)
        if is_text(tb_value) is no then
            give back {text: "", dropped: 0, truncated: no}
        end
        set tb_orig to tb_value
        set tb_capped to pk_cap_text_bytes(tb_orig, tb_cap)
        if tb_capped is tb_orig then
            give back {text: tb_orig, dropped: 0, truncated: no}
        end
        set tb_before to pk_text_measure_bytes(tb_orig)
        set tb_dropped to tb_before - pk_text_measure_bytes(tb_capped)
        if tb_orig is not "" and tb_dropped < 1 then
            set tb_dropped to 1
        end
        give back {text: tb_capped, dropped: tb_dropped, truncated: yes}
    end
    to pk_text_within_bytes(tw_value, tw_cap)
        if is_text(tw_value) is no then
            give back no
        end
        set tw_text to tw_value
        set tw_limit to pk_ensure_count(tw_cap)
        if tw_limit > PS2_TEXT_HARD_CAP then
            set tw_limit to PS2_TEXT_HARD_CAP
        end
        if tw_limit < 0 then
            give back no
        end
        if tw_text is "" then
            give back yes
        end
        if length(tw_text) > tw_limit then
            give back no
        end
        set tw_bytes to []
        try
            set tw_bytes to bytes_from_text(tw_text)
        catch tw_err
            give back no
        end
        if length(tw_bytes) > tw_limit then
            give back no
        end
        give back yes
    end
    to pk_text_fold_fullwidth(fw_value)
        set fw_text to pk_ensure_text(fw_value)
        if fw_text is "" then
            give back {text: fw_text, changed: no, dropped: 0, truncated: no, invalid: no}
        end
        set fw_dropped to 0
        set fw_truncated to no
        if pk_text_within_bytes(fw_text, PS2_TYPED_CAP) is no then
            set fw_cap to pk_cap_text_meta(fw_text, PS2_TYPED_CAP)
            set fw_text to fw_cap.text
            set fw_dropped to fw_cap.dropped
            set fw_truncated to fw_cap.truncated
        end
        set fw_parsed to pk_bytes_safe(fw_text)
        if fw_parsed.ok is no then
            give back {text: "", changed: no, dropped: pk_sat_add(fw_dropped, 1), truncated: yes, invalid: yes}
        end
        set fw_bytes to fw_parsed.bytes
        set fw_len to length(fw_bytes)
        if fw_len is length(fw_text) then
            give back {text: fw_text, changed: no, dropped: fw_dropped, truncated: fw_truncated, invalid: no}
        end
        set fw_scan to 0
        set fw_changed to no
        while fw_scan < fw_len
            set fw_step to pk_utf8_step(fw_bytes, fw_scan)
            if fw_step.valid is no then
                give back {text: "", changed: no, dropped: pk_sat_add(fw_dropped, 1), truncated: yes, invalid: yes}
            end
            set fw_cp to fw_step.cp
            if fw_cp >= 65281 and fw_cp <= 65374 then
                set fw_changed to yes
            end
            if fw_cp is 12288 then
                set fw_changed to yes
            end
            set fw_scan to fw_scan + fw_step.step
        end
        if fw_changed is no then
            give back {text: fw_text, changed: no, dropped: fw_dropped, truncated: fw_truncated, invalid: no}
        end
        set fw_out to []
        set fw_pos to 0
        while fw_pos < fw_len
            set fw_step to pk_utf8_step(fw_bytes, fw_pos)
            set fw_cp to fw_step.cp
            if fw_cp >= 65281 and fw_cp <= 65374 then
                set fw_out to push(fw_out, fw_cp - 65248)
            else
                if fw_cp is 12288 then
                    set fw_out to push(fw_out, 32)
                else
                    set fw_k to 0
                    while fw_k < fw_step.step
                        set fw_out to push(fw_out, fw_bytes[fw_pos + fw_k])
                        set fw_k to fw_k + 1
                    end
                end
            end
            set fw_pos to fw_pos + fw_step.step
        end
        give back {text: bytes_text(fw_out), changed: yes, dropped: fw_dropped, truncated: fw_truncated, invalid: no}
    end
    to pk_cap_text(ct_value, ct_cap)
        give back pk_cap_text_bytes(ct_value, ct_cap)
    end
    to pk_queue_text_normalize(qn_value, qn_cap)
        if is_text(qn_value) is no then
            give back {segments: [], dropped: 1, truncated: yes, normalized: no, invalid: yes}
        end
        set qn_limit to pk_ensure_count(qn_cap)
        set qn_raw to qn_value
        if qn_limit > PS2_TEXT_HARD_CAP then
            set qn_limit to PS2_TEXT_HARD_CAP
        end
        if qn_limit <= 0 then
            set qn_fail_dropped to 0
            if length(qn_raw) > 0 then
                set qn_fail_dropped to pk_text_measure_bytes(qn_raw)
                if qn_fail_dropped > PS2_MASK_CAP then
                    set qn_fail_dropped to PS2_MASK_CAP
                end
            end
            set qn_fail_damaged to no
            if qn_fail_dropped > 0 then
                set qn_fail_damaged to yes
            end
            give back {segments: [""], dropped: qn_fail_dropped, truncated: qn_fail_damaged, normalized: no, invalid: no}
        end
        set qn_pre_cap to 0
        if qn_limit > floor(PS2_MASK_CAP / 4) then
            set qn_pre_cap to PS2_MASK_CAP
        else
            set qn_pre_cap to qn_limit * 4
        end
        set qn_dropped to 0
        if length(qn_raw) > qn_pre_cap then
            set qn_pre_before to pk_text_measure_bytes(qn_raw)
            set qn_raw to pk_utf8_prefix_chars(qn_raw, qn_pre_cap)
            set qn_pre_drop to qn_pre_before - pk_text_measure_bytes(qn_raw)
            if qn_pre_drop < 1 then
                set qn_pre_drop to 1
            end
            set qn_dropped to pk_sat_add(qn_dropped, qn_pre_drop)
        end
        if pk_text_within_bytes(qn_raw, qn_pre_cap) is no then
            set qn_pre_before to pk_text_measure_bytes(qn_raw)
            set qn_raw to pk_cap_text_bytes(qn_raw, qn_pre_cap)
            set qn_pre_drop to qn_pre_before - pk_text_measure_bytes(qn_raw)
            if qn_pre_drop < 1 then
                set qn_pre_drop to 1
            end
            set qn_dropped to pk_sat_add(qn_dropped, qn_pre_drop)
        end
        set qn_invalid to no
        set qn_fold to pk_text_fold_fullwidth(qn_raw)
        set qn_text to qn_fold.text
        set qn_normalized to qn_fold.changed
        if qn_fold.dropped > 0 then
            set qn_dropped to pk_sat_add(qn_dropped, qn_fold.dropped)
        end
        if qn_fold.invalid is yes then
            set qn_invalid to yes
        end
        if length(qn_text) > qn_limit then
            set qn_before_bytes to pk_text_measure_bytes(qn_text)
            set qn_text to pk_utf8_prefix_chars(qn_text, qn_limit)
            set qn_post_drop to qn_before_bytes - pk_text_measure_bytes(qn_text)
            if qn_post_drop < 1 then
                set qn_post_drop to 1
            end
            set qn_dropped to pk_sat_add(qn_dropped, qn_post_drop)
        end
        if pk_text_within_bytes(qn_text, qn_limit) is no then
            set qn_before_bytes to pk_text_measure_bytes(qn_text)
            set qn_text to pk_cap_text_bytes(qn_text, qn_limit)
            set qn_post_drop to qn_before_bytes - pk_text_measure_bytes(qn_text)
            if qn_post_drop < 1 then
                set qn_post_drop to 1
            end
            set qn_dropped to pk_sat_add(qn_dropped, qn_post_drop)
        end
        set qn_segments to []
        set qn_part_bytes to []
        set qn_parsed to pk_bytes_safe(qn_text)
        if qn_parsed.ok is no then
            give back {segments: [], dropped: pk_sat_add(qn_dropped, 1), truncated: yes, normalized: qn_normalized, invalid: yes}
        end
        set qn_bytes to qn_parsed.bytes
        set qn_pos to 0
        set qn_byte_len to length(qn_bytes)
        while qn_pos < qn_byte_len
            set qn_step to pk_utf8_step(qn_bytes, qn_pos)
            set qn_cp to qn_step.cp
            if qn_cp is 10 then
                if length(qn_part_bytes) > 0 then
                    set qn_segments to push(qn_segments, bytes_text(qn_part_bytes))
                    set qn_part_bytes to []
                end
                set qn_segments to push(qn_segments, "\n")
            else
                set qn_keep to yes
                if qn_step.valid is no then
                    set qn_keep to no
                    set qn_invalid to yes
                else
                    if qn_cp is not 9 and qn_cp is not 10 then
                        if pk_codepoint_allowed(qn_cp) is no then
                            set qn_keep to no
                        end
                    end
                end
                if qn_keep is yes then
                    set qn_k to 0
                    while qn_k < qn_step.step
                        set qn_part_bytes to push(qn_part_bytes, qn_bytes[qn_pos + qn_k])
                        set qn_k to qn_k + 1
                    end
                else
                    set qn_dropped to pk_sat_add(qn_dropped, 1)
                end
            end
            set qn_pos to qn_pos + qn_step.step
        end
        if length(qn_part_bytes) > 0 then
            set qn_segments to push(qn_segments, bytes_text(qn_part_bytes))
        end
        if length(qn_segments) is 0 then
            set qn_segments to [""]
        end
        set qn_damaged to no
        if qn_dropped > 0 then
            set qn_damaged to yes
        end
        give back {segments: qn_segments, dropped: qn_dropped, truncated: qn_damaged, normalized: qn_normalized, invalid: qn_invalid}
    end
    to pk_queue_entry_clean(qe_entry)
        if is_text(qe_entry) is no then
            give back no
        end
        if qe_entry is "" then
            give back yes
        end
        if qe_entry is "\n" then
            give back yes
        end
        if length(qe_entry) > PS2_QUEUE_ENTRY_CAP then
            give back no
        end
        set qe_parsed to pk_bytes_safe(qe_entry)
        if qe_parsed.ok is no then
            give back no
        end
        set qe_bytes to qe_parsed.bytes
        if length(qe_bytes) > PS2_QUEUE_ENTRY_CAP then
            give back no
        end
        if length(qe_bytes) is length(qe_entry) then
            set qe_b_i to 0
            while qe_b_i < length(qe_bytes)
                set qe_b to qe_bytes[qe_b_i]
                if is_number(qe_b) is no then
                    give back no
                end
                if pk_is_nan(qe_b) is yes then
                    give back no
                end
                if floor(qe_b) is not qe_b then
                    give back no
                end
                if qe_b < 0 or qe_b > 255 then
                    give back no
                end
                set qe_b to floor(qe_b)
                if qe_b is 10 then
                    give back no
                end
                if qe_b is not 9 then
                    if qe_b < 32 or qe_b > 126 then
                        give back no
                    end
                end
                set qe_b_i to qe_b_i + 1
            end
            give back yes
        end
        set qe_fold to pk_text_fold_fullwidth(qe_entry)
        if qe_fold.changed is yes then
            give back no
        end
        if contains(qe_entry, "\n") is yes then
            give back no
        end
        if pk_text_has_unsafe_control(qe_entry) is yes then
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
    to pk_normalize_flag(nf_value)
        if pk_is_bool(nf_value) is no then
            give back no
        end
        if nf_value is yes then
            give back yes
        end
        give back no
    end
    to pk_fail_closed_flag(fc_value)
        if pk_is_bool(fc_value) is no then
            give back no
        end
        if fc_value is yes then
            give back yes
        end
        give back no
    end
    to pk_positive_flag(pf_value)
        if pk_is_bool(pf_value) is no then
            give back no
        end
        if pf_value is yes then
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
    to pk_response_flags_sane(rf_flags)
        set rf_out to []
        if is_list(rf_flags) is no then
            give back rf_out
        end
        set rf_limit to length(rf_flags)
        if rf_limit > PS2_SCAN_CAP then
            set rf_limit to PS2_SCAN_CAP
        end
        set rf_i to 0
        while rf_i < rf_limit
            if pk_is_bool(rf_flags[rf_i]) is yes then
                set rf_out to push(rf_out, rf_flags[rf_i])
            else
                set rf_out to push(rf_out, no)
            end
            set rf_i to rf_i + 1
        end
        give back rf_out
    end

    to pk_scrub_text(tx_value, tx_cap)
        if is_text(tx_value) is no then
            give back {text: "", dropped: 1, invalid: yes}
        end
        set tx_limit to pk_ensure_count(tx_cap)
        if tx_limit > PS2_TEXT_HARD_CAP then
            set tx_limit to PS2_TEXT_HARD_CAP
        end
        set tx_raw to tx_value
        if tx_limit <= 0 then
            set tx_fail_dropped to 0
            if length(tx_raw) > 0 then
                set tx_fail_dropped to pk_text_measure_bytes(tx_raw)
                if tx_fail_dropped > PS2_MASK_CAP then
                    set tx_fail_dropped to PS2_MASK_CAP
                end
            end
            give back {text: "", dropped: tx_fail_dropped, invalid: no}
        end
        set tx_pre_cap to 0
        if tx_limit > floor(PS2_MASK_CAP / 4) then
            set tx_pre_cap to PS2_MASK_CAP
        else
            set tx_pre_cap to tx_limit * 4
        end
        set tx_dropped to 0
        if length(tx_raw) > tx_pre_cap then
            set tx_pre_before to pk_text_measure_bytes(tx_raw)
            set tx_raw to pk_cap_text_bytes(tx_raw, tx_pre_cap)
            set tx_dropped to tx_pre_before - pk_text_measure_bytes(tx_raw)
            if tx_dropped < 1 then
                set tx_dropped to 1
            end
        end
        set tx_fold to pk_text_fold_fullwidth(tx_raw)
        set tx_text to tx_fold.text
        if tx_fold.dropped > 0 then
            set tx_dropped to pk_sat_add(tx_dropped, tx_fold.dropped)
        end
        set tx_invalid to no
        if tx_fold.invalid is yes then
            set tx_invalid to yes
        end
        if pk_text_within_bytes(tx_text, tx_limit) is no then
            set tx_before_bytes to pk_text_measure_bytes(tx_text)
            set tx_text to pk_cap_text_bytes(tx_text, tx_limit)
            set tx_post_drop to tx_before_bytes - pk_text_measure_bytes(tx_text)
            if tx_post_drop < 1 then
                set tx_post_drop to 1
            end
            set tx_dropped to pk_sat_add(tx_dropped, tx_post_drop)
        end
        set tx_truncated to no
        if tx_dropped > 0 then
            set tx_truncated to yes
        end
        if pk_text_ascii_safe(tx_text) is yes then
            give back {text: tx_text, dropped: tx_dropped, invalid: tx_invalid, truncated: tx_truncated}
        end
        set tx_parsed to pk_bytes_safe(tx_text)
        if tx_parsed.ok is no then
            give back {text: "", dropped: pk_sat_add(tx_dropped, 1), invalid: yes, truncated: yes}
        end
        set tx_bytes to tx_parsed.bytes
        set tx_byte_len to length(tx_bytes)
        set tx_out_bytes to []
        set tx_bpos to 0
        set tx_any_drop to no
        while tx_bpos < tx_byte_len
            set tx_step to pk_utf8_step(tx_bytes, tx_bpos)
            set tx_unsafe to no
            if tx_step.valid is no then
                set tx_unsafe to yes
                set tx_invalid to yes
            else
                set tx_cp to tx_step.cp
                if tx_cp < 128 then
                    if tx_cp is not 9 and tx_cp is not 10 then
                        if tx_cp < 32 or tx_cp > 126 then
                            set tx_unsafe to yes
                        end
                    end
                else
                    if pk_codepoint_allowed(tx_cp) is no then
                        set tx_unsafe to yes
                    end
                end
            end
            if tx_unsafe is yes then
                set tx_any_drop to yes
                set tx_dropped to pk_sat_add(tx_dropped, 1)
            else
                set tx_k to 0
                while tx_k < tx_step.step
                    set tx_out_bytes to push(tx_out_bytes, tx_bytes[tx_bpos + tx_k])
                    set tx_k to tx_k + 1
                end
            end
            set tx_bpos to tx_bpos + tx_step.step
        end
        set tx_truncated to no
        if tx_dropped > 0 then
            set tx_truncated to yes
        end
        if tx_any_drop is no then
            give back {text: tx_text, dropped: tx_dropped, invalid: tx_invalid, truncated: tx_truncated}
        end
        give back {text: bytes_text(tx_out_bytes), dropped: tx_dropped, invalid: tx_invalid, truncated: tx_truncated}
    end
    to pk_deep_copy_shallow(ds_value)
        if is_list(ds_value) is no then
            give back ds_value
        end
        set ds_out to []
        set ds_len to length(ds_value)
        if ds_len > PS2_COPY_LIST_CAP then
            set ds_len to PS2_COPY_LIST_CAP
        end
        set ds_i to 0
        while ds_i < ds_len
            set ds_out to push(ds_out, ds_value[ds_i])
            set ds_i to ds_i + 1
        end
        give back ds_out
    end
    to pk_copy_value_bounded(cb_root)
        set cb_scheduled to 1
        set cb_stack to [{kind: "v", value: cb_root, depth: 0}]
        while length(cb_stack) > 0
            set cb_last to length(cb_stack) - 1
            set cb_frame to cb_stack[cb_last]
            if cb_frame.kind is "c" then
                set cb_container to cb_frame.value
                set cb_next to cb_frame.idx
                if cb_next < length(cb_container) then
                    set cb_stack to pk_list_set(cb_stack, cb_last, {kind: "c", value: cb_container, idx: cb_next + 1, depth: cb_frame.depth})
                    set cb_stack to push(cb_stack, {kind: "v", value: cb_container[cb_next], depth: cb_frame.depth + 1})
                else
                    set cb_stack to take(cb_stack, cb_last)
                end
            else
                set cb_value to cb_frame.value
                set cb_depth to cb_frame.depth
                if cb_depth > PS2_COPY_DEPTH_CAP then
                    give back no
                end
                if is_list(cb_value) is yes or is_record(cb_value) is yes then
                    set cb_container to cb_value
                    if is_record(cb_value) is yes then
                        set cb_container to values(cb_value)
                    end
                    set cb_charge to length(cb_container)
                    set cb_len to length(cb_container)
                    if cb_len > PS2_COPY_LIST_CAP then
                        give back no
                    end
                    if cb_scheduled > PS2_COPY_NODE_CAP - cb_charge then
                        give back no
                    end
                    set cb_scheduled to cb_scheduled + cb_charge
                    if cb_len > 0 then
                        set cb_stack to pk_list_set(cb_stack, cb_last, {kind: "c", value: cb_container, idx: 1, depth: cb_depth})
                        set cb_stack to push(cb_stack, {kind: "v", value: cb_container[0], depth: cb_depth + 1})
                    else
                        set cb_stack to take(cb_stack, cb_last)
                    end
                else
                    set cb_stack to take(cb_stack, cb_last)
                end
            end
        end
        give back yes
    end
    to pk_field_name_safe(fn_name)
        if is_text(fn_name) is no then
            give back no
        end
        if length(fn_name) > 64 then
            give back no
        end
        set fn_parsed to pk_bytes_safe(fn_name)
        if fn_parsed.ok is no then
            give back no
        end
        set fn_bytes to fn_parsed.bytes
        if length(fn_bytes) < 1 or length(fn_bytes) > 64 then
            give back no
        end
        set fn_first to fn_bytes[0]
        if fn_first < 65 or fn_first > 90 then
            if fn_first < 97 or fn_first > 122 then
                give back no
            end
        end
        set fn_i to 1
        while fn_i < length(fn_bytes)
            set fn_b to fn_bytes[fn_i]
            set fn_ok to no
            if fn_b >= 65 and fn_b <= 90 then
                set fn_ok to yes
            end
            if fn_b >= 97 and fn_b <= 122 then
                set fn_ok to yes
            end
            if fn_b >= 48 and fn_b <= 57 then
                set fn_ok to yes
            end
            if fn_b is 95 then
                set fn_ok to yes
            end
            if fn_ok is no then
                give back no
            end
            set fn_i to fn_i + 1
        end
        if contains(PK_RECORD_RESERVED_NAMES, fn_name) is yes then
            give back no
        end
        give back yes
    end
    to pk_record_keys_safe(rk_keys)
        if is_list(rk_keys) is no then
            give back no
        end
        if length(rk_keys) > PS2_RECORD_KEY_CAP then
            give back no
        end
        set rk_seen to []
        set rk_i to 0
        while rk_i < length(rk_keys)
            set rk_key to rk_keys[rk_i]
            if pk_field_name_safe(rk_key) is no then
                give back no
            end
            if contains(rk_seen, rk_key) is yes then
                give back no
            end
            set rk_seen to push(rk_seen, rk_key)
            set rk_i to rk_i + 1
        end
        give back yes
    end
    to pk_clone_value_bounded_cap(cv_root, cv_cap_value)
        set cv_cap to PS2_COPY_NODE_CAP
        if pk_is_count(cv_cap_value) is yes and cv_cap_value > 0 then
            set cv_cap to floor(cv_cap_value)
            if cv_cap > PS2_EVENT_CLONE_NODE_CAP then
                set cv_cap to PS2_EVENT_CLONE_NODE_CAP
            end
        end
        set cv_used to 0
        set cv_ops to 0
        set cv_op_cap to cv_cap * 6 + 1024
        set cv_stack to [{kind: "visit", value: cv_root, depth: 0, items: [], keys: [], source: [], idx: 0, total: 0, isrec: no}]
        set cv_result to nothing
        set cv_ok to yes
        while length(cv_stack) > 0 and cv_ok is yes
            set cv_ops to cv_ops + 1
            if cv_ops > cv_op_cap then
                set cv_ok to no
            end
            if cv_ok is no then
                set cv_last to 0
                set cv_frame to {kind: "visit", value: nothing, depth: PS2_COPY_DEPTH_CAP + 1, items: [], keys: [], source: [], idx: 0, total: 0, isrec: no}
            else
                set cv_last to length(cv_stack) - 1
                set cv_frame to cv_stack[cv_last]
            end
            if cv_frame.kind is "visit" then
                set cv_value to cv_frame.value
                set cv_depth to cv_frame.depth
                if cv_depth > PS2_COPY_DEPTH_CAP then
                    set cv_ok to no
                else
                    if is_list(cv_value) is yes or is_record(cv_value) is yes then
                        set cv_isrec to no
                        set cv_source to cv_value
                        set cv_keys to []
                        if is_record(cv_value) is yes then
                            set cv_isrec to yes
                            set cv_keys to keys(cv_value)
                            set cv_source to values(cv_value)
                            if pk_record_keys_safe(cv_keys) is no then
                                set cv_ok to no
                            end
                        end
                        set cv_total to length(cv_source)
                        if cv_ok is no then
                            set cv_total to PS2_COPY_LIST_CAP + 1
                        end
                        if cv_total > PS2_COPY_LIST_CAP then
                            set cv_ok to no
                        else
                            if cv_used > cv_cap - cv_total then
                                set cv_ok to no
                            else
                                set cv_used to cv_used + cv_total
                                set cv_build to {kind: "build", value: nothing, depth: cv_depth, items: [], keys: cv_keys, source: cv_source, idx: 0, total: cv_total, isrec: cv_isrec}
                                set cv_stack to pk_list_set(cv_stack, cv_last, cv_build)
                            end
                        end
                    else
                        set cv_stack to take(cv_stack, cv_last)
                        if length(cv_stack) is 0 then
                            set cv_result to cv_value
                        else
                            set cv_plast to length(cv_stack) - 1
                            set cv_parent to cv_stack[cv_plast]
                            set cv_pitems to push(cv_parent.items, cv_value)
                            set cv_stack to pk_list_set(cv_stack, cv_plast, {kind: cv_parent.kind, value: cv_parent.value, depth: cv_parent.depth, items: cv_pitems, keys: cv_parent.keys, source: cv_parent.source, idx: cv_parent.idx, total: cv_parent.total, isrec: cv_parent.isrec})
                        end
                    end
                end
            else
                if cv_frame.idx < cv_frame.total then
                    set cv_child_i to cv_frame.idx
                    set cv_next to {kind: "build", value: nothing, depth: cv_frame.depth, items: cv_frame.items, keys: cv_frame.keys, source: cv_frame.source, idx: cv_child_i + 1, total: cv_frame.total, isrec: cv_frame.isrec}
                    set cv_stack to pk_list_set(cv_stack, cv_last, cv_next)
                    set cv_stack to push(cv_stack, {kind: "visit", value: cv_frame.source[cv_child_i], depth: cv_frame.depth + 1, items: [], keys: [], source: [], idx: 0, total: 0, isrec: no})
                else
                    set cv_built to cv_frame.items
                    if cv_frame.isrec is yes then
                        set cv_built to collections.namedtuple(cv_frame.keys, cv_frame.items)
                    end
                    set cv_stack to take(cv_stack, cv_last)
                    if length(cv_stack) is 0 then
                        set cv_result to cv_built
                    else
                        set cv_plast to length(cv_stack) - 1
                        set cv_parent to cv_stack[cv_plast]
                        set cv_pitems to push(cv_parent.items, cv_built)
                        set cv_stack to pk_list_set(cv_stack, cv_plast, {kind: cv_parent.kind, value: cv_parent.value, depth: cv_parent.depth, items: cv_pitems, keys: cv_parent.keys, source: cv_parent.source, idx: cv_parent.idx, total: cv_parent.total, isrec: cv_parent.isrec})
                    end
                end
            end
        end
        if cv_ok is no then
            give back {ok: no, value: nothing}
        end
        give back {ok: yes, value: cv_result}
    end
    to pk_clone_value_bounded(cv_root)
        give back pk_clone_value_bounded_cap(cv_root, PS2_COPY_NODE_CAP)
    end
    to pk_deep_copy_value(dc_value)
        if is_list(dc_value) is no and is_record(dc_value) is no then
            give back dc_value
        end
        if is_list(dc_value) is yes then
            if length(dc_value) <= PS2_COPY_LIST_CAP then
                set dc_flat to yes
                set dc_scan to 0
                while dc_scan < length(dc_value)
                    if is_list(dc_value[dc_scan]) is yes or is_record(dc_value[dc_scan]) is yes then
                        set dc_flat to no
                        set dc_scan to length(dc_value)
                    else
                        set dc_scan to dc_scan + 1
                    end
                end
                if dc_flat is yes then
                    give back pk_deep_copy_shallow(dc_value)
                end
            end
        end
        set dc_clone to pk_clone_value_bounded(dc_value)
        if dc_clone.ok is yes then
            give back dc_clone.value
        end
        if is_list(dc_value) is yes then
            give back []
        end
        give back {}
    end
    to pk_safe_clone_field(sc_value)
        give back pk_deep_copy_value(sc_value)
    end
    to pk_set2_names()
        give back pk_deep_copy_value(PK_SET2_NAMES)
    end
    to pk_set1_keypad_names()
        give back pk_deep_copy_value(PK_SET1_KEYPAD_NAMES)
    end
    to pk_set2_ext_names()
        give back pk_deep_copy_value(PK_SET2_EXT_NAMES)
    end
    to pk_set1_names()
        give back pk_deep_copy_value(PK_SET1_NAMES)
    end
    to pk_set1_ext_names()
        give back pk_deep_copy_value(PK_SET1_EXT_NAMES)
    end
    to pk_attest_nonce_validate(av_nonce)
        if is_text(av_nonce) is no then
            give back no
        end
        if length(av_nonce) < 16 or length(av_nonce) > 64 then
            give back no
        end
        set av_bytes to []
        try
            set av_bytes to bytes_from_text(av_nonce)
        catch av_err
            give back no
        end
        if length(av_bytes) < 16 or length(av_bytes) > 64 then
            give back no
        end
        set av_i to 0
        while av_i < length(av_bytes)
            if av_bytes[av_i] < 33 or av_bytes[av_i] > 126 then
                give back no
            end
            set av_i to av_i + 1
        end
        give back yes
    end
    to pk_attest_nonce_valid(av_nonce)
        give back pk_attest_nonce_validate(av_nonce)
    end
    to pk_attest_nonce_fallback()
        give back ""
    end
    to pk_attest_entropy_token_ok(et_token)
        if is_text(et_token) is no then
            give back no
        end
        set et_parsed to pk_bytes_safe(et_token)
        if et_parsed.ok is no then
            give back no
        end
        set et_bytes to et_parsed.bytes
        if length(et_bytes) is not 36 then
            give back no
        end
        set et_i to 0
        while et_i < 36
            set et_b to et_bytes[et_i]
            if et_i is 8 or et_i is 13 or et_i is 18 or et_i is 23 then
                if et_b is not 45 then
                    give back no
                end
            else
                set et_hex to no
                if et_b >= 48 and et_b <= 57 then
                    set et_hex to yes
                end
                if et_b >= 97 and et_b <= 102 then
                    set et_hex to yes
                end
                if et_hex is no then
                    give back no
                end
            end
            set et_i to et_i + 1
        end
        if et_bytes[14] is not 52 then
            give back no
        end
        set et_var to et_bytes[19]
        if et_var is not 56 and et_var is not 57 and et_var is not 97 and et_var is not 98 then
            give back no
        end
        give back yes
    end
    to pk_os_csprng_token()
        set ct_raw to nothing
        try
            set ct_raw to files_read(PS2_OS_CSPRNG_PATH)
        catch ct_err
            give back ""
        end
        if is_text(ct_raw) is no then
            give back ""
        end
        set ct_tok to trim(ct_raw)
        if pk_attest_entropy_token_ok(ct_tok) is no then
            give back ""
        end
        give back ct_tok
    end
    to pk_attest_nonce_new()
        set sn_i to 0
        while sn_i < 4
            set sn_nonce to pk_os_csprng_token()
            if pk_attest_nonce_valid(sn_nonce) is yes then
                give back sn_nonce
            end
            set sn_i to sn_i + 1
        end
        give back ""
    end
    to pk_attest_tag_is_32(ts_tag)
        if is_list(ts_tag) is no or length(ts_tag) is not 32 then
            give back no
        end
        set ts_i to 0
        while ts_i < 32
            if pk_is_byte(ts_tag[ts_i]) is no then
                give back no
            end
            set ts_i to ts_i + 1
        end
        give back yes
    end
    to pk_attest_tag_shape_ok(ts_tag)
        if is_list(ts_tag) is no then
            give back no
        end
        if length(ts_tag) is 0 then
            give back yes
        end
        give back pk_attest_tag_is_32(ts_tag)
    end
    to controller_new()
        give back {kind: "i8042", config: 0, out: [], out_index: 0, response_flags: [], pending: "", command_count: 0, data_writes: 0, commands: 0, reads: 0, writes: 0, irqs: 0, dropped: 0, acks: 0, irq_level: 0, overrun: no, bat_pending: no, irq_enabled: no, keyboard_enabled: yes, aux_enabled: no, self_test_ok: no, last_command: 0, last_was_command: no, inbuf: 0, self_test_seq: 0, self_test_token: 0, self_test_tag: [], attest_nonce: pk_attest_nonce_new(), attest_cap_tag: [], attest_seal: 0, bad_state: no, resyncs: 0}
    end
    to new_controller()
        give back controller_new()
    end
    to ps2_new()
        give back controller_new()
    end

    to keyboard_new()
        give back {kind: "ps2-keyboard", controller: controller_new(), scancode_set: PS2_SCANCODE_SET, set_error: no, set1_names: pk_set1_names(), set1_ext_names: pk_set1_ext_names(), set1_keypad_names: pk_set1_keypad_names(), set2_names: pk_set2_names(), set2_ext_names: pk_set2_ext_names(), extended: no, break_pending: no, pause_remaining: 0, pause_expected: [], pause_buffer: [], pause_seq: [], shift: no, ctrl: no, alt: no, left_shift: no, right_shift: no, left_ctrl: no, right_ctrl: no, left_alt: no, right_alt: no, caps: no, num: no, num_explicit: no, scroll: no, init: no, init_reason: "", failed_closed: no, self_test: no, interface_ok: no, config: 0, leds: 0, led_writes: 0, bytes: 0, makes: 0, breaks: 0, unknown: 0, irqs: 0, handled: 0, reads: 0, dropped: 0, overflow: 0, inbox: [], led_pending: no, events: [], queue: [], queue_index: 0, typed: "", typed_chars: 0, typed_bytes: 0, typed_ascii: yes, typed_verified: "", typed_verified_bytes: 0, typed_verified_ascii: yes, pressed: [], resyncs: 0, attested: no, attest_token: 0, gate_fail_sig: 0, bad_state: no, last_event: nothing}
    end
    to new_keyboard()
        give back keyboard_new()
    end

    to pk_clone_failed_keyboard()
        set cfk_keyboard to keyboard_new()
        set cfk_keyboard.bad_state to yes
        set cfk_keyboard.failed_closed to yes
        set cfk_keyboard.attested to no
        set cfk_keyboard.attest_token to 0
        set cfk_keyboard.dropped to 1
        set cfk_keyboard.overflow to 1
        give back cfk_keyboard
    end
    to pk_keyboard_record_copy_early(kr_keyboard)
        if is_record(kr_keyboard) is no then
            give back keyboard_new()
        end
        if kr_keyboard.kind is not "ps2-keyboard" then
            give back keyboard_new()
        end
        give back {kind: "ps2-keyboard", controller: kr_keyboard.controller, scancode_set: kr_keyboard.scancode_set, set_error: kr_keyboard.set_error, set1_names: kr_keyboard.set1_names, set1_ext_names: kr_keyboard.set1_ext_names, set1_keypad_names: kr_keyboard.set1_keypad_names, set2_names: kr_keyboard.set2_names, set2_ext_names: kr_keyboard.set2_ext_names, extended: kr_keyboard.extended, break_pending: kr_keyboard.break_pending, pause_remaining: kr_keyboard.pause_remaining, pause_expected: pk_deep_copy_shallow(kr_keyboard.pause_expected), pause_buffer: pk_deep_copy_shallow(kr_keyboard.pause_buffer), pause_seq: pk_deep_copy_shallow(kr_keyboard.pause_seq), shift: kr_keyboard.shift, ctrl: kr_keyboard.ctrl, alt: kr_keyboard.alt, left_shift: kr_keyboard.left_shift, right_shift: kr_keyboard.right_shift, left_ctrl: kr_keyboard.left_ctrl, right_ctrl: kr_keyboard.right_ctrl, left_alt: kr_keyboard.left_alt, right_alt: kr_keyboard.right_alt, caps: kr_keyboard.caps, num: kr_keyboard.num, num_explicit: kr_keyboard.num_explicit, scroll: kr_keyboard.scroll, init: kr_keyboard.init, init_reason: kr_keyboard.init_reason, failed_closed: kr_keyboard.failed_closed, self_test: kr_keyboard.self_test, interface_ok: kr_keyboard.interface_ok, config: kr_keyboard.config, leds: kr_keyboard.leds, led_writes: kr_keyboard.led_writes, bytes: kr_keyboard.bytes, makes: kr_keyboard.makes, breaks: kr_keyboard.breaks, unknown: kr_keyboard.unknown, irqs: kr_keyboard.irqs, handled: kr_keyboard.handled, reads: kr_keyboard.reads, dropped: kr_keyboard.dropped, overflow: kr_keyboard.overflow, inbox: pk_deep_copy_shallow(kr_keyboard.inbox), led_pending: kr_keyboard.led_pending, events: kr_keyboard.events, queue: kr_keyboard.queue, queue_index: kr_keyboard.queue_index, typed: kr_keyboard.typed, typed_chars: kr_keyboard.typed_chars, typed_bytes: kr_keyboard.typed_bytes, typed_ascii: kr_keyboard.typed_ascii, typed_verified: kr_keyboard.typed_verified, typed_verified_bytes: kr_keyboard.typed_verified_bytes, typed_verified_ascii: kr_keyboard.typed_verified_ascii, pressed: pk_deep_copy_shallow(kr_keyboard.pressed), resyncs: kr_keyboard.resyncs, attested: kr_keyboard.attested, attest_token: kr_keyboard.attest_token, gate_fail_sig: kr_keyboard.gate_fail_sig, bad_state: kr_keyboard.bad_state, last_event: kr_keyboard.last_event}
    end
    to pk_typed_ascii_clean(tc_text)
        if is_text(tc_text) is no then
            give back no
        end
        give back pk_text_ascii_safe(tc_text)
    end
    to pk_typed_fast_ok(tf_keyboard)
        if is_record(tf_keyboard) is no then
            give back no
        end
        if tf_keyboard.kind is not "ps2-keyboard" then
            give back no
        end
        if is_record(tf_keyboard.controller) is no then
            give back no
        end
        if tf_keyboard.controller.kind is not "i8042" then
            give back no
        end
        if tf_keyboard.scancode_set is not 1 and tf_keyboard.scancode_set is not 2 then
            give back no
        end
        if pk_is_bool(tf_keyboard.bad_state) is no then
            give back no
        end
        if pk_is_bool(tf_keyboard.set_error) is no or pk_is_bool(tf_keyboard.extended) is no or pk_is_bool(tf_keyboard.break_pending) is no then
            give back no
        end
        if pk_is_bool(tf_keyboard.failed_closed) is no or pk_is_bool(tf_keyboard.attested) is no then
            give back no
        end
        if is_text(tf_keyboard.typed) is no then
            give back no
        end
        set tf_text to tf_keyboard.typed
        set tf_chars to length(tf_text)
        if tf_chars > PS2_TYPED_CAP then
            give back no
        end
        if is_text(tf_keyboard.typed_verified) is no or tf_keyboard.typed_verified is not tf_text then
            give back no
        end
        if pk_is_cap(tf_keyboard.typed_chars) is no then
            give back no
        end
        if floor(tf_keyboard.typed_chars) is not tf_chars then
            give back no
        end
        if pk_is_cap(tf_keyboard.typed_bytes) is no then
            give back no
        end
        if floor(tf_keyboard.typed_bytes) is not tf_chars then
            give back no
        end
        if pk_is_cap(tf_keyboard.typed_verified_bytes) is no then
            give back no
        end
        if floor(tf_keyboard.typed_verified_bytes) is not tf_chars then
            give back no
        end
        if tf_keyboard.typed_ascii is not yes then
            give back no
        end
        if tf_keyboard.typed_verified_ascii is not yes then
            give back no
        end
        if pk_text_has_forbidden_ascii_control(tf_text) is yes then
            give back no
        end
        give back yes
    end
    to pk_typed_sane(tk_keyboard)
        if pk_typed_fast_ok(tk_keyboard) is yes then
            give back tk_keyboard
        end
        if is_record(tk_keyboard) is no then
            give back pk_clone_failed_keyboard()
        end
        if tk_keyboard.kind is not "ps2-keyboard" then
            give back pk_clone_failed_keyboard()
        end
        set tk_keyboard to pk_keyboard_record_copy_early(tk_keyboard)
        set tk_ctrl_bad to no
        if is_record(tk_keyboard.controller) is no then
            set tk_ctrl_bad to yes
        else
            if tk_keyboard.controller.kind is not "i8042" then
                set tk_ctrl_bad to yes
            end
        end
        if tk_ctrl_bad is yes then
            set tk_keyboard.controller to controller_new()
            set tk_keyboard.bad_state to yes
            set tk_keyboard.dropped to pk_sat_add(tk_keyboard.dropped, 1)
        end
        if tk_keyboard.scancode_set is not 1 and tk_keyboard.scancode_set is not 2 then
            set tk_keyboard.scancode_set to PS2_SCANCODE_SET
            set tk_keyboard.set_error to yes
        end
        set tk_text to pk_ensure_text(tk_keyboard.typed)
        set tk_loss to 0
        set tk_nontext to no
        set tk_nontext_loss to 0
        if is_text(tk_keyboard.typed) is no then
            set tk_nontext to yes
            set tk_nontext_loss to pk_text_loss_count(tk_keyboard.typed)
            set tk_loss to tk_nontext_loss
        end
        set tk_pre_chars to pk_text_measure_bytes(tk_text)
        set tk_capped to pk_cap_text_bytes(tk_text, PS2_TYPED_CAP)
        set tk_byte_loss to tk_pre_chars - pk_text_measure_bytes(tk_capped)
        if tk_byte_loss > 0 then
            set tk_loss to tk_loss + tk_byte_loss
        end
        set tk_text to tk_capped
        set tk_scrub to pk_scrub_text(tk_text, PS2_TYPED_CAP)
        set tk_loss to tk_loss + tk_scrub.dropped
        set tk_text to tk_scrub.text
        set tk_post_bytes to pk_text_measure_bytes(tk_text)
        if tk_post_bytes > PS2_TYPED_CAP then
            set tk_capped2 to pk_cap_text_bytes(tk_text, PS2_TYPED_CAP)
            set tk_byte_loss2 to pk_text_measure_bytes(tk_text) - pk_text_measure_bytes(tk_capped2)
            if tk_byte_loss2 < 1 then
                set tk_byte_loss2 to 1
            end
            set tk_loss to tk_loss + tk_byte_loss2
            set tk_text to tk_capped2
        end
        if tk_loss > 0 then
            set tk_keyboard.dropped to pk_sat_add(tk_keyboard.dropped, tk_loss)
        end
        if tk_nontext is yes then
            set tk_keyboard.overflow to pk_sat_add(tk_keyboard.overflow, tk_nontext_loss)
        end
        set tk_chars to length(tk_text)
        set tk_parsed to pk_bytes_safe(tk_text)
        if tk_parsed.ok is no then
            set tk_text to ""
            set tk_parsed to pk_bytes_safe(tk_text)
        end
        set tk_bytes to length(tk_parsed.bytes)
        set tk_ascii to no
        if tk_bytes is tk_chars then
            set tk_ascii to yes
        end
        set tk_keyboard.typed to tk_text
        set tk_keyboard.typed_chars to tk_chars
        set tk_keyboard.typed_bytes to tk_bytes
        set tk_keyboard.typed_ascii to tk_ascii
        set tk_keyboard.typed_verified to tk_text
        set tk_keyboard.typed_verified_bytes to tk_bytes
        set tk_keyboard.typed_verified_ascii to tk_ascii
        give back tk_keyboard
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
    to pk_pause_sequence(ps_set)
        if ps_set is 1 then
            give back [29, 69, 225, 157, 197]
        end
        if ps_set is 2 then
            give back [20, 119, 225, 240, 20, 240, 119]
        end
        give back []
    end
    to pk_pause_sane(ps_keyboard)
        if is_record(ps_keyboard) is no then
            give back pk_clone_failed_keyboard()
        end
        if ps_keyboard.kind is not "ps2-keyboard" then
            give back pk_clone_failed_keyboard()
        end
        set ps_fast to yes
        if ps_keyboard.pause_remaining is not 0 then
            set ps_fast to no
        end
        if is_list(ps_keyboard.pause_expected) is no then
            set ps_fast to no
        else
            if length(ps_keyboard.pause_expected) is not 0 then
                set ps_fast to no
            end
        end
        if is_list(ps_keyboard.pause_buffer) is no then
            set ps_fast to no
        else
            if length(ps_keyboard.pause_buffer) is not 0 then
                set ps_fast to no
            end
        end
        if is_list(ps_keyboard.pause_seq) is no then
            set ps_fast to no
        else
            if length(ps_keyboard.pause_seq) is not 0 then
                set ps_fast to no
            end
        end
        if ps_fast is yes then
            give back ps_keyboard
        end
        set ps_clone to pk_clone_value_bounded(ps_keyboard)
        if ps_clone.ok is no then
            give back pk_clone_failed_keyboard()
        end
        set ps_keyboard to ps_clone.value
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
            set ps_canonical to pk_pause_sequence(ps_keyboard.scancode_set)
            if ps_remaining is not length(ps_expected) then
                set ps_valid to no
            end
            if length(ps_buffer) + ps_remaining > PS2_PAUSE_CAP then
                set ps_valid to no
            end
            if length(ps_buffer) + ps_remaining is not length(ps_canonical) then
                set ps_valid to no
            end
            if ps_seq_result.ok is no then
                set ps_valid to no
            end
            if length(ps_seq) > 0 and ps_seq is not ps_canonical then
                set ps_valid to no
            end
            set ps_i to 0
            while ps_i < length(ps_buffer) and ps_i < length(ps_canonical)
                if ps_buffer[ps_i] is not ps_canonical[ps_i] then
                    set ps_valid to no
                end
                set ps_i to ps_i + 1
            end
            set ps_j to 0
            while ps_j < length(ps_expected) and length(ps_buffer) + ps_j < length(ps_canonical)
                if ps_expected[ps_j] is not ps_canonical[length(ps_buffer) + ps_j] then
                    set ps_valid to no
                end
                set ps_j to ps_j + 1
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
        if is_record(h3q_keyboard) is no then
            give back 0
        end
        if h3q_keyboard.kind is not "ps2-keyboard" then
            give back 0
        end
        set h3q_queue to pk_ensure_list(h3q_keyboard.queue)
        set h3q_keyboard.queue to h3q_queue
        set h3q_total to length(h3q_queue)
        set h3q_index to pk_clamped_index(h3q_keyboard.queue_index, h3q_total)
        give back h3q_total - h3q_index
    end
    to pk_queue_drop_head(dh_keyboard, dh_count)
        if is_record(dh_keyboard) is no then
            give back pk_clone_failed_keyboard()
        end
        if dh_keyboard.kind is not "ps2-keyboard" then
            give back pk_clone_failed_keyboard()
        end
        set dh_queue to pk_ensure_list(dh_keyboard.queue)
        set dh_total to length(dh_queue)
        set dh_drop to pk_ensure_count(dh_count)
        if dh_drop <= 0 then
            set dh_keyboard.queue to dh_queue
            set dh_keyboard.queue_index to pk_clamped_index(dh_keyboard.queue_index, dh_total)
            give back dh_keyboard
        end
        if dh_drop > dh_total then
            set dh_drop to dh_total
        end
        set dh_cursor to pk_clamped_index(dh_keyboard.queue_index, dh_total)
        set dh_new to pk_tail_list(dh_queue, dh_drop)
        set dh_new_cursor to 0
        if dh_cursor > dh_drop then
            set dh_new_cursor to dh_cursor - dh_drop
        end
        set dh_keyboard.queue to dh_new
        set dh_keyboard.queue_index to pk_clamped_index(dh_new_cursor, length(dh_new))
        give back dh_keyboard
    end
    to pk_queue_compact(h3c_keyboard)
        if is_record(h3c_keyboard) is no then
            give back pk_clone_failed_keyboard()
        end
        if h3c_keyboard.kind is not "ps2-keyboard" then
            give back pk_clone_failed_keyboard()
        end
        set h3c_queue to pk_ensure_list(h3c_keyboard.queue)
        set h3c_keyboard.queue to h3c_queue
        set h3c_total to length(h3c_queue)
        set h3c_index to pk_clamped_index(h3c_keyboard.queue_index, h3c_total)
        if h3c_index <= 0 then
            set h3c_keyboard.queue_index to 0
            give back h3c_keyboard
        end
        set h3c_new_queue to skip(h3c_queue, h3c_index)
        if is_list(h3c_new_queue) is no then
            set h3c_new_queue to []
        end
        if length(h3c_new_queue) > PS2_COPY_LIST_CAP then
            set h3c_new_queue to take(h3c_new_queue, PS2_COPY_LIST_CAP)
        end
        set h3c_keyboard.queue to h3c_new_queue
        set h3c_keyboard.queue_index to 0
        give back h3c_keyboard
    end
    to pk_queue_sanitize_entry(qs_keyboard, qs_index)
        if is_record(qs_keyboard) is no then
            give back pk_clone_failed_keyboard()
        end
        if qs_keyboard.kind is not "ps2-keyboard" then
            give back pk_clone_failed_keyboard()
        end
        set qs_queue to pk_ensure_list(qs_keyboard.queue)
        set qs_total to length(qs_queue)
        if qs_total > PS2_QUEUE_CAP then
            set qs_tail_loss to pk_list_loss_count(qs_queue, PS2_QUEUE_CAP, qs_total)
            if qs_tail_loss > 0 then
                set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, qs_tail_loss)
            end
            set qs_queue to take(qs_queue, PS2_QUEUE_CAP)
            set qs_keyboard.queue_index to pk_clamped_index(qs_keyboard.queue_index, length(qs_queue))
        end
        set qs_keyboard.queue to qs_queue
        if pk_is_count(qs_index) is no then
            give back qs_keyboard
        end
        set qs_index to floor(qs_index)
        if qs_index < 0 or qs_index >= length(qs_queue) then
            give back qs_keyboard
        end
        set qs_entry to qs_queue[qs_index]
        if pk_queue_entry_clean(qs_entry) is yes then
            give back qs_keyboard
        end
        if is_text(qs_entry) is no then
            set qs_prefix to take(qs_queue, qs_index)
            set qs_suffix to skip(qs_queue, qs_index + 1)
            set qs_keyboard.queue to chain(qs_prefix, qs_suffix)
            set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, 1)
            set qs_cursor to qs_keyboard.queue_index
            if pk_is_count(qs_cursor) is yes and qs_cursor > qs_index then
                set qs_cursor to qs_cursor - 1
            end
            set qs_keyboard.queue_index to pk_clamped_index(qs_cursor, length(qs_keyboard.queue))
            give back qs_keyboard
        end
        set qs_norm to pk_queue_text_normalize(qs_entry, PS2_QUEUE_ENTRY_CAP)
        if qs_norm.dropped > 0 then
            set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, qs_norm.dropped)
        end
        set qs_parts to qs_norm.segments
        if length(qs_parts) <= 1 then
            if length(qs_parts) is 1 then
                if qs_queue[qs_index] is not qs_parts[0] then
                    set qs_keyboard.queue to pk_list_set(qs_queue, qs_index, qs_parts[0])
                end
            end
            give back qs_keyboard
        end
        set qs_out to []
        set qs_i to 0
        while qs_i < length(qs_queue)
            if qs_i is qs_index then
                set qs_j to 0
                while qs_j < length(qs_parts)
                    if length(qs_out) < PS2_QUEUE_CAP then
                        set qs_out to push(qs_out, qs_parts[qs_j])
                    else
                        set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, pk_text_loss_count(qs_parts[qs_j]))
                    end
                    set qs_j to qs_j + 1
                end
            else
                if length(qs_out) < PS2_QUEUE_CAP then
                    set qs_out to push(qs_out, qs_queue[qs_i])
                else
                    set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, pk_text_loss_count(qs_queue[qs_i]))
                end
            end
            set qs_i to qs_i + 1
        end
        set qs_keyboard.queue to qs_out
        set qs_cursor to qs_keyboard.queue_index
        if pk_is_count(qs_cursor) is yes and qs_cursor > qs_index then
            set qs_cursor to qs_cursor + length(qs_parts) - 1
        end
        set qs_keyboard.queue_index to pk_clamped_index(qs_cursor, length(qs_out))
        give back qs_keyboard
    end
    to pk_valid_bit_index(vi_index)
        if is_number(vi_index) is no then
            give back no
        end
        if pk_is_nan(vi_index) is yes then
            give back no
        end
        if vi_index < 0 or vi_index > PS2_BIT_INDEX_MAX then
            give back no
        end
        if floor(vi_index) is not vi_index then
            give back no
        end
        give back yes
    end
    to pk_valid_mask(vm_mask)
        if is_number(vm_mask) is no then
            give back no
        end
        if pk_is_nan(vm_mask) is yes then
            give back no
        end
        if vm_mask < 0 or vm_mask > PS2_MASK_CAP then
            give back no
        end
        if floor(vm_mask) is not vm_mask then
            give back no
        end
        give back yes
    end

    to pk_head_list(hl_items, hl_cap)
        if is_list(hl_items) is no then
            give back []
        end
        set hl_original_len to length(hl_items)
        set hl_len to hl_original_len
        if hl_len > PS2_COPY_LIST_CAP then
            set hl_len to PS2_COPY_LIST_CAP
        end
        set hl_keep to pk_clamped_index(hl_cap, hl_len)
        if hl_keep > PS2_COPY_LIST_CAP then
            set hl_keep to PS2_COPY_LIST_CAP
        end
        if hl_original_len <= PS2_COPY_LIST_CAP and hl_keep is hl_original_len then
            give back hl_items
        end
        give back take(hl_items, hl_keep)
    end
    to pk_tail_list(tl_items, tl_start)
        if is_list(tl_items) is no then
            give back []
        end
        set tl_original_len to length(tl_items)
        set tl_i to pk_clamped_index(tl_start, tl_original_len)
        if tl_i is 0 and tl_original_len <= PS2_COPY_LIST_CAP then
            give back tl_items
        end
        set tl_out to skip(tl_items, tl_i)
        if is_list(tl_out) is no then
            give back []
        end
        if length(tl_out) > PS2_COPY_LIST_CAP then
            set tl_out to take(tl_out, PS2_COPY_LIST_CAP)
        end
        give back tl_out
    end
    to pk_requeue_list(rq_pending, rq_index, rq_replay)
        set rq_out to []
        if is_list(rq_pending) is no or is_list(rq_replay) is no then
            give back rq_out
        end
        set rq_check_i to 0
        while rq_check_i < length(rq_replay)
            if pk_is_byte(rq_replay[rq_check_i]) is no then
                give back []
            end
            set rq_check_i to rq_check_i + 1
        end
        set rq_check_i to 0
        while rq_check_i < length(rq_pending)
            if pk_is_byte(rq_pending[rq_check_i]) is no then
                give back []
            end
            set rq_check_i to rq_check_i + 1
        end
        set rq_replay_len to length(rq_replay)
        if rq_replay_len > PS2_REPLAY_BUF_CAP then
            set rq_replay_len to PS2_REPLAY_BUF_CAP
        end
        set rq_i to 0
        while rq_i < rq_replay_len and length(rq_out) < PS2_REPLAY_BUF_CAP
            set rq_out to push(rq_out, rq_replay[rq_i])
            set rq_i to rq_i + 1
        end
        set rq_pending_len to length(rq_pending)
        if rq_pending_len > PS2_REPLAY_CAP then
            set rq_pending_len to PS2_REPLAY_CAP
        end
        set rq_j to pk_clamped_index(rq_index, rq_pending_len)
        while rq_j < rq_pending_len and length(rq_out) < PS2_REPLAY_BUF_CAP
            set rq_out to push(rq_out, rq_pending[rq_j])
            set rq_j to rq_j + 1
        end
        give back rq_out
    end
    to pk_byte_wrap(bw_value)
        if is_number(bw_value) is no then
            give back bw_value
        end
        if pk_is_nan(bw_value) is yes then
            give back bw_value
        end
        if bw_value < 0 - PS2_MASK_CAP or bw_value > PS2_MASK_CAP then
            give back bw_value
        end
        if floor(bw_value) is not bw_value then
            give back bw_value
        end
        set bw_int to floor(bw_value)
        set bw_mod to bw_int % 256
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
        if h4_on is not 0 and h4_on is not 1 then
            give back h4_mask
        end
        set h4_place to 1
        repeat h4_index times
            set h4_place to h4_place * 2
        end
        if h4_place > PS2_MASK_CAP then
            give back h4_mask
        end
        set h4_bit to floor(floor(h4_mask) / h4_place) % 2
        if h4_on is 1 then
            if h4_bit is 0 then
                if h4_mask + h4_place > PS2_MASK_CAP then
                    give back h4_mask
                end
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
        if h5_place > PS2_MASK_CAP then
            give back 0
        end
        give back floor(floor(h5_mask) / h5_place) % 2
    end
    to pk_is_letter_name(h6_name)
        if is_text(h6_name) is no then
            give back no
        end
        set h6_parsed to pk_bytes_safe(h6_name)
        if h6_parsed.ok is no then
            give back no
        end
        set h6_bytes to h6_parsed.bytes
        if length(h6_bytes) is not 1 then
            give back no
        end
        set h6_b to h6_bytes[0]
        if is_number(h6_b) is no then
            give back no
        end
        if pk_is_nan(h6_b) is yes then
            give back no
        end
        if floor(h6_b) is not h6_b then
            give back no
        end
        if h6_b >= 97 and h6_b <= 122 then
            give back yes
        end
        give back no
    end
    to pk_base_char(h7_name)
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
        if is_text(h7_name) is yes then
            set h7_parsed to pk_bytes_safe(h7_name)
            if h7_parsed.ok is no then
                give back ""
            end
            set h7_bytes to h7_parsed.bytes
            if length(h7_bytes) is 1 then
                set h7_b to h7_bytes[0]
                if is_number(h7_b) is yes then
                    if pk_is_nan(h7_b) is no then
                        if floor(h7_b) is h7_b then
                            if h7_b >= 32 and h7_b <= 126 then
                                give back h7_name
                            end
                        end
                    end
                end
            end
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
        if h8_name is "keypad_0" then
            give back "0"
        end
        if h8_name is "keypad_1" then
            give back "1"
        end
        if h8_name is "keypad_2" then
            give back "2"
        end
        if h8_name is "keypad_3" then
            give back "3"
        end
        if h8_name is "keypad_4" then
            give back "4"
        end
        if h8_name is "keypad_5" then
            give back "5"
        end
        if h8_name is "keypad_6" then
            give back "6"
        end
        if h8_name is "keypad_7" then
            give back "7"
        end
        if h8_name is "keypad_8" then
            give back "8"
        end
        if h8_name is "keypad_9" then
            give back "9"
        end
        if h8_name is "keypad_decimal" then
            give back "."
        end
        if h8_name is "keypad_add" then
            give back "+"
        end
        if h8_name is "keypad_sub" then
            give back "-"
        end
        if h8_name is "keypad_mul" then
            give back "*"
        end
        if h8_name is "keypad_div" then
            give back "/"
        end
        give back ""
    end
    to pk_controller_schema_ok(pc_value)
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
        if is_record(pc_value) is no then
            give back no
        end
        if pc_value.kind is not "i8042" then
            give back no
        end
        if is_list(pc_value.out) is no or is_list(pc_value.response_flags) is no then
            give back no
        end
        set pc_out_len to length(pc_value.out)
        if pc_out_len > PS2_OUT_CAP then
            give back no
        end
        if length(pc_value.response_flags) is not pc_out_len then
            give back no
        end
        set pc_i to 0
        while pc_i < pc_out_len
            if pk_is_byte(pc_value.out[pc_i]) is no then
                give back no
            end
            if pk_is_bool(pc_value.response_flags[pc_i]) is no then
                give back no
            end
            set pc_i to pc_i + 1
        end
        if pk_is_count(pc_value.config) is no then
            give back no
        end
        if pc_value.config > 255 then
            give back no
        end
        if pk_is_count(pc_value.out_index) is no then
            give back no
        end
        if pc_value.out_index > pc_out_len then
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
        if pk_is_count(pc_value.inbuf) is no then
            give back no
        end
        if pk_is_count(pc_value.resyncs) is no then
            give back no
        end
        if pk_is_count(pc_value.self_test_seq) is no then
            give back no
        end
        if pk_is_count(pc_value.self_test_token) is no then
            give back no
        end
        if pk_attest_nonce_valid(pc_value.attest_nonce) is no then
            give back no
        end
        if is_list(pc_value.self_test_tag) is no then
            give back no
        end
        if is_list(pc_value.attest_cap_tag) is no then
            give back no
        end
        if pk_is_count(pc_value.attest_seal) is no then
            give back no
        end
        if pc_value.attest_seal > PS2_ATTEST_SEAL_MOD - 1 then
            give back no
        end
        if pk_is_bool(pc_value.self_test_ok) is no then
            give back no
        end
        set pc_tag_len to length(pc_value.self_test_tag)
        set pc_cap_len to length(pc_value.attest_cap_tag)
        if pc_tag_len is not 0 and pk_attest_tag_is_32(pc_value.self_test_tag) is no then
            give back no
        end
        if pc_cap_len is not 0 and pk_attest_tag_is_32(pc_value.attest_cap_tag) is no then
            give back no
        end
        set pc_claim to no
        if pc_value.self_test_ok is yes or pc_value.self_test_seq > 0 or pc_value.self_test_token > 0 or pc_tag_len > 0 or pc_cap_len > 0 or pc_value.attest_seal is not 0 then
            set pc_claim to yes
        end
        if pc_claim is yes then
            if pc_value.self_test_ok is not yes then
                give back no
            end
            if pc_value.self_test_seq < 1 or pc_value.self_test_seq > PS2_CHECKSUM_MSG_CAP then
                give back no
            end
            if pc_value.self_test_token < 1 then
                give back no
            end
            if pk_attest_tag_is_32(pc_value.self_test_tag) is no then
                give back no
            end
            if pk_attest_tag_is_32(pc_value.attest_cap_tag) is no then
                give back no
            end
        else
            if pc_value.self_test_ok is not no then
                give back no
            end
            if pc_value.self_test_seq is not 0 then
                give back no
            end
            if pc_value.self_test_token is not 0 then
                give back no
            end
            if pc_tag_len is not 0 then
                give back no
            end
            if pc_cap_len is not 0 then
                give back no
            end
            if pc_value.attest_seal is not 0 then
                give back no
            end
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
        if pk_is_bool(pc_value.last_was_command) is no then
            give back no
        end
        if pk_is_bool(pc_value.bad_state) is no then
            give back no
        end
        if is_text(pc_value.pending) is no then
            give back no
        end
        set pc_pending to pc_value.pending
        if pc_pending is not "" and pc_pending is not "write_config" and pc_pending is not "write_kbd_out" and pc_pending is not "write_aux_out" and pc_pending is not "set_leds" then
            give back no
        end
        if pc_pending is "" and pc_value.inbuf is not 0 then
            give back no
        end
        if pc_pending is not "" and pc_value.inbuf is not 1 then
            give back no
        end
        give back yes
    end
    to pk_controller_record_shape(cs_value)
        if is_record(cs_value) is no then
            give back no
        end
        if is_text(cs_value.kind) is no then
            give back no
        end
        if cs_value.kind is not "i8042" then
            give back no
        end
        give back yes
    end
    to pk_controller_config_consistent_fields(cc_value)
        if pk_controller_record_shape(cc_value) is no then
            give back no
        end
        if pk_is_count(cc_value.config) is no then
            give back no
        end
        if cc_value.config > 255 then
            give back no
        end
        if pk_is_bool(cc_value.aux_enabled) is no or pk_is_bool(cc_value.irq_enabled) is no or pk_is_bool(cc_value.keyboard_enabled) is no then
            give back no
        end
        set cc_mod8 to cc_value.config - floor(cc_value.config / 8) * 8
        set cc_aux_expected to no
        if cc_mod8 is 2 or cc_mod8 is 3 then
            set cc_aux_expected to yes
        end
        if cc_value.aux_enabled is not cc_aux_expected then
            give back no
        end
        set cc_irq_expected to no
        if cc_value.config - floor(cc_value.config / 2) * 2 is 1 then
            set cc_irq_expected to yes
        end
        if cc_value.irq_enabled is not cc_irq_expected then
            give back no
        end
        set cc_kbd_expected to yes
        if floor(cc_value.config / 16) - floor(cc_value.config / 32) * 2 is 1 then
            set cc_kbd_expected to no
        end
        if cc_value.keyboard_enabled is not cc_kbd_expected then
            give back no
        end
        give back yes
    end
    to pk_controller_config_consistent(cc_value)
        if pk_controller_schema_ok(cc_value) is no then
            give back no
        end
        give back pk_controller_config_consistent_fields(cc_value)
    end
    to pk_is_controller(pc_value)
        if pk_controller_schema_ok(pc_value) is no then
            give back no
        end
        give back pk_controller_config_consistent_fields(pc_value)
    end
    to pk_controller_shape(cs_value)
        if pk_controller_record_shape(cs_value) is no then
            give back no
        end
        if pk_controller_schema_ok(cs_value) is no then
            give back no
        end
        if pk_controller_config_consistent_fields(cs_value) is no then
            give back no
        end
        give back yes
    end
    to pk_count_eq_ct_probe(ce_left, ce_right)
        set ce_valid_flag to no
        if pk_is_count(ce_left) is yes and pk_is_count(ce_right) is yes then
            set ce_valid_flag to yes
        end
        set ce_a to 0
        set ce_b to 0
        if ce_valid_flag is yes then
            set ce_a to floor(ce_left)
            set ce_b to floor(ce_right)
        end
        set ce_diff to 1
        if ce_valid_flag is yes then
            set ce_diff to 0
        end
        set ce_i to 0
        while ce_i <= PS2_BIT_INDEX_MAX
            set ce_abit to ce_a - floor(ce_a / 2) * 2
            set ce_bbit to ce_b - floor(ce_b / 2) * 2
            set ce_bitdiff to ce_abit - ce_bbit
            set ce_diff to ce_diff + ce_bitdiff * ce_bitdiff
            set ce_a to floor(ce_a / 2)
            set ce_b to floor(ce_b / 2)
            set ce_i to ce_i + 1
        end
        set ce_equal to no
        if ce_valid_flag is yes and ce_diff is 0 then
            set ce_equal to yes
        end
        give back {equal: ce_equal, probes: ce_i}
    end
    to pk_count_eq_ct(ce_left, ce_right)
        set ce_result to pk_count_eq_ct_probe(ce_left, ce_right)
        give back ce_result.equal
    end
    to pk_attest_mix(am_seq)
        if pk_is_count(am_seq) is no then
            give back 0
        end
        if am_seq < 1 or am_seq > PS2_CHECKSUM_MSG_CAP then
            give back 0
        end
        set am_v to floor(am_seq)
        set am_mix to pk_sat_add(pk_sat_mul(am_v, 131), 7)
        set am_mix to pk_sat_add(am_mix, pk_sat_mul(pk_byte_wrap(am_v), 3))
        if am_mix is 0 then
            set am_mix to 1
        end
        give back am_mix
    end
    to pk_checksum_mix(cm_seq)
        give back pk_attest_mix(cm_seq)
    end
    to pk_count_eq_scan(ces_left, ces_right)
        give back pk_count_eq_ct(ces_left, ces_right)
    end
    to pk_byte_xor_fast(xf_a, xf_b)
        if pk_is_byte(xf_a) is no or pk_is_byte(xf_b) is no then
            give back 0
        end
        set xf_left to floor(xf_a)
        set xf_right to floor(xf_b)
        set xf_ll to xf_left % 16
        set xf_lh to floor(xf_left / 16)
        set xf_rl to xf_right % 16
        set xf_rh to floor(xf_right / 16)
        set xf_out_lo to xf_ll + xf_rl - 2 * PK_AND4[xf_ll * 16 + xf_rl]
        set xf_out_hi to xf_lh + xf_rh - 2 * PK_AND4[xf_lh * 16 + xf_rh]
        give back xf_out_lo + xf_out_hi * 16
    end
    to pk_byte_xor(bx_a, bx_b)
        return pk_byte_xor_fast(bx_a, bx_b)
    end
    to pk_bytes_from_ints(bi_items)
        if is_list(bi_items) is no then
            give back bytes_create(0)
        end
        set bi_list to bi_items
        set bi_count to length(bi_list)
        if bi_count > PS2_CHECKSUM_MSG_CAP then
            give back bytes_create(0)
        end
        set bi_i to 0
        while bi_i < bi_count
            if pk_is_byte(bi_list[bi_i]) is no then
                give back bytes_create(0)
            end
            set bi_i to bi_i + 1
        end
        set bi_buf to bytes_create(bi_count)
        set bi_i to 0
        while bi_i < bi_count
            set bi_buf to bytes_write_u8(bi_buf, bi_i, floor(bi_list[bi_i]))
            set bi_i to bi_i + 1
        end
        give back bi_buf
    end
    to pk_u32(su_value)
        if is_number(su_value) is no then
            give back 0
        end
        if pk_is_nan(su_value) is yes then
            give back 0
        end
        if su_value > PS2_MASK_CAP or su_value < 0 - PS2_MASK_CAP then
            give back 0
        end
        if su_value - su_value is not 0 then
            give back 0
        end
        if floor(su_value) is not su_value then
            give back 0
        end
        set su_out to floor(su_value) % 4294967296
        if su_out < 0 then
            set su_out to su_out + 4294967296
        end
        give back su_out
    end
    to pk_is_u32_word(wd_value)
        if is_number(wd_value) is no then
            give back no
        end
        if pk_is_nan(wd_value) is yes then
            give back no
        end
        if wd_value - wd_value is not 0 then
            give back no
        end
        if wd_value < 0 or wd_value > 4294967295 then
            give back no
        end
        if floor(wd_value) is not wd_value then
            give back no
        end
        give back yes
    end
    to pk_and32(sa_a, sa_b)
        set sa_left to pk_u32(sa_a)
        set sa_right to pk_u32(sa_b)
        set sa_out to 0
        set sa_place to 1
        set sa_i to 0
        while sa_i < 8
            set sa_an to sa_left % 16
            set sa_bn to sa_right % 16
            set sa_out to sa_out + PK_AND4[sa_an * 16 + sa_bn] * sa_place
            set sa_left to floor(sa_left / 16)
            set sa_right to floor(sa_right / 16)
            set sa_place to sa_place * 16
            set sa_i to sa_i + 1
        end
        give back sa_out
    end
    to pk_xor32(sx_a, sx_b)
        set sx_left to pk_u32(sx_a)
        set sx_right to pk_u32(sx_b)
        give back pk_u32(sx_left + sx_right - 2 * pk_and32(sx_left, sx_right))
    end
    to pk_not32(sn_a)
        give back 4294967295 - pk_u32(sn_a)
    end
    to pk_add32(sad_a, sad_b)
        give back pk_u32(pk_u32(sad_a) + pk_u32(sad_b))
    end
    to pk_rotr32(sr_x, sr_n)
        if pk_is_u32_word(sr_x) is no then
            give back 0
        end
        if pk_is_nan(sr_n) is yes then
            give back 0
        end
        if is_number(sr_n) is no then
            give back 0
        end
        if sr_n - sr_n is not 0 then
            give back 0
        end
        if floor(sr_n) is not sr_n then
            give back 0
        end
        if sr_n < 0 or sr_n > 31 then
            give back 0
        end
        set sr_val to floor(sr_x)
        set sr_count to floor(sr_n)
        if sr_count is 0 then
            give back sr_val
        end
        set sr_pow to PK_POW2[sr_count]
        set sr_low to sr_val % sr_pow
        set sr_high to floor(sr_val / sr_pow)
        give back sr_high + sr_low * PK_POW2[32 - sr_count]
    end
    to pk_sha_ch(sc_x, sc_y, sc_z)
        give back pk_xor32(pk_and32(sc_x, sc_y), pk_and32(pk_not32(sc_x), sc_z))
    end
    to pk_sha_maj(sm_x, sm_y, sm_z)
        set sm_xy to pk_and32(sm_x, sm_y)
        set sm_xz to pk_and32(sm_x, sm_z)
        set sm_yz to pk_and32(sm_y, sm_z)
        give back pk_xor32(pk_xor32(sm_xy, sm_xz), sm_yz)
    end
    to pk_sha_big0(sb_x)
        set sb_v to pk_u32(sb_x)
        set sb_r2 to pk_rotr32(sb_v, 2)
        set sb_r13 to pk_rotr32(sb_v, 13)
        set sb_r22 to pk_rotr32(sb_v, 22)
        give back pk_xor32(pk_xor32(sb_r2, sb_r13), sb_r22)
    end
    to pk_sha_big1(sb_x)
        set sb_v to pk_u32(sb_x)
        set sb_r6 to pk_rotr32(sb_v, 6)
        set sb_r11 to pk_rotr32(sb_v, 11)
        set sb_r25 to pk_rotr32(sb_v, 25)
        give back pk_xor32(pk_xor32(sb_r6, sb_r11), sb_r25)
    end
    to pk_sha_small0(ss_x)
        set ss_v to pk_u32(ss_x)
        set ss_r7 to pk_rotr32(ss_v, 7)
        set ss_r18 to pk_rotr32(ss_v, 18)
        set ss_s3 to floor(ss_v / 8)
        give back pk_xor32(pk_xor32(ss_r7, ss_r18), ss_s3)
    end
    to pk_sha_small1(ss_x)
        set ss_v to pk_u32(ss_x)
        set ss_r17 to pk_rotr32(ss_v, 17)
        set ss_r19 to pk_rotr32(ss_v, 19)
        set ss_s10 to floor(ss_v / 1024)
        give back pk_xor32(pk_xor32(ss_r17, ss_r19), ss_s10)
    end
    to pk_sha256_compress(sh_h, sh_w)
        if is_list(sh_h) is no or is_list(sh_w) is no then
            give back []
        end
        if length(sh_h) is not 8 or length(sh_w) is not 64 then
            give back []
        end
        set sh_check to 0
        while sh_check < 8
            if pk_is_u32_word(sh_h[sh_check]) is no then
                give back []
            end
            set sh_check to sh_check + 1
        end
        set sh_check to 0
        while sh_check < 64
            if pk_is_u32_word(sh_w[sh_check]) is no then
                give back []
            end
            set sh_check to sh_check + 1
        end
        set sh_a to pk_u32(sh_h[0])
        set sh_b to pk_u32(sh_h[1])
        set sh_c to pk_u32(sh_h[2])
        set sh_d to pk_u32(sh_h[3])
        set sh_e to pk_u32(sh_h[4])
        set sh_f to pk_u32(sh_h[5])
        set sh_g to pk_u32(sh_h[6])
        set sh_hv to pk_u32(sh_h[7])
        set sh_i to 0
        while sh_i < 64
            set sh_s1 to pk_sha_big1(sh_e)
            set sh_ch to pk_sha_ch(sh_e, sh_f, sh_g)
            set sh_t1 to pk_u32(sh_hv + sh_s1 + sh_ch + PK_SHA256_K[sh_i] + sh_w[sh_i])
            set sh_s0 to pk_sha_big0(sh_a)
            set sh_maj to pk_sha_maj(sh_a, sh_b, sh_c)
            set sh_t2 to pk_u32(sh_s0 + sh_maj)
            set sh_hv to sh_g
            set sh_g to sh_f
            set sh_f to sh_e
            set sh_e to pk_u32(sh_d + sh_t1)
            set sh_d to sh_c
            set sh_c to sh_b
            set sh_b to sh_a
            set sh_a to pk_u32(sh_t1 + sh_t2)
            set sh_i to sh_i + 1
        end
        give back [pk_u32(sh_h[0] + sh_a), pk_u32(sh_h[1] + sh_b), pk_u32(sh_h[2] + sh_c), pk_u32(sh_h[3] + sh_d), pk_u32(sh_h[4] + sh_e), pk_u32(sh_h[5] + sh_f), pk_u32(sh_h[6] + sh_g), pk_u32(sh_h[7] + sh_hv)]
    end
    to pk_sha256_bytes_fast(sh_msg)
        if is_list(sh_msg) is no then
            give back []
        end
        if length(sh_msg) > PS2_SHA256_MSG_CAP then
            give back []
        end
        set sh_check_i to 0
        while sh_check_i < length(sh_msg)
            if pk_is_byte(sh_msg[sh_check_i]) is no then
                give back []
            end
            set sh_check_i to sh_check_i + 1
        end
        set sh_hex to nothing
        try
            set sh_hex to hash.sha256(sh_msg)
        catch sh_err
            give back []
        end
        if is_text(sh_hex) is no then
            give back []
        end
        if length(sh_hex) is not 64 then
            give back []
        end
        set sh_out to nothing
        try
            set sh_out to hex.decode(sh_hex)
        catch sh_err
            give back []
        end
        if is_list(sh_out) is no or length(sh_out) is not 32 then
            give back []
        end
        give back sh_out
    end
    to pk_sha256_bytes(sh_msg)
        if is_list(sh_msg) is no then
            give back []
        end
        if length(sh_msg) > PS2_SHA256_MSG_CAP then
            give back []
        end
        set sh_i to 0
        while sh_i < length(sh_msg)
            if pk_is_byte(sh_msg[sh_i]) is no then
                give back []
            end
            set sh_i to sh_i + 1
        end
        give back pk_sha256_bytes_fast(sh_msg)
    end
    to pk_hmac_sha256_fast(hm_key, hm_msg)
        if is_list(hm_key) is no or is_list(hm_msg) is no then
            give back []
        end
        if length(hm_key) is 0 or length(hm_key) > PS2_SHA256_MSG_CAP then
            give back []
        end
        if length(hm_msg) > PS2_SHA256_MSG_CAP - 128 then
            give back []
        end
        set hm_check_i to 0
        while hm_check_i < length(hm_key)
            if pk_is_byte(hm_key[hm_check_i]) is no then
                give back []
            end
            set hm_check_i to hm_check_i + 1
        end
        set hm_check_i to 0
        while hm_check_i < length(hm_msg)
            if pk_is_byte(hm_msg[hm_check_i]) is no then
                give back []
            end
            set hm_check_i to hm_check_i + 1
        end
        set hm_key_use to hm_key
        if length(hm_key_use) > 64 then
            set hm_key_use to pk_sha256_bytes_fast(hm_key_use)
            if length(hm_key_use) is not 32 then
                give back []
            end
        end
        set hm_i to 0
        set hm_ipad to []
        set hm_opad to []
        while hm_i < length(hm_key_use)
            set hm_kf to floor(hm_key_use[hm_i])
            set hm_lo to hm_kf % 16
            set hm_hi to floor(hm_kf / 16)
            set hm_ilo to hm_lo + 6 - 2 * PK_AND4[hm_lo * 16 + 6]
            set hm_ihi to hm_hi + 3 - 2 * PK_AND4[hm_hi * 16 + 3]
            set hm_ipad to push(hm_ipad, hm_ilo + hm_ihi * 16)
            set hm_olo to hm_lo + 12 - 2 * PK_AND4[hm_lo * 16 + 12]
            set hm_ohi to hm_hi + 5 - 2 * PK_AND4[hm_hi * 16 + 5]
            set hm_opad to push(hm_opad, hm_olo + hm_ohi * 16)
            set hm_i to hm_i + 1
        end
        while hm_i < 64
            set hm_ipad to push(hm_ipad, 54)
            set hm_opad to push(hm_opad, 92)
            set hm_i to hm_i + 1
        end
        set hm_inner to chain(hm_ipad, hm_msg)
        set hm_inner_digest to pk_sha256_bytes_fast(hm_inner)
        if length(hm_inner_digest) is not 32 then
            give back []
        end
        set hm_outer to chain(hm_opad, hm_inner_digest)
        give back pk_sha256_bytes_fast(hm_outer)
    end
    to pk_attest_fast_hashbytes(fh_bytes)
        if is_list(fh_bytes) is no then
            give back []
        end
        if length(fh_bytes) > PS2_SHA256_MSG_CAP then
            give back []
        end
        set fh_check_i to 0
        while fh_check_i < length(fh_bytes)
            if pk_is_byte(fh_bytes[fh_check_i]) is no then
                give back []
            end
            set fh_check_i to fh_check_i + 1
        end
        set fh_hex to nothing
        try
            set fh_hex to hash.sha256(fh_bytes)
        catch fh_err
            give back []
        end
        if is_text(fh_hex) is no or length(fh_hex) is not 64 then
            give back []
        end
        set fh_out to nothing
        try
            set fh_out to hex.decode(fh_hex)
        catch fh_err2
            give back []
        end
        if is_list(fh_out) is no or length(fh_out) is not 32 then
            give back []
        end
        give back fh_out
    end
    to pk_attest_fast_hmac32(fk_key, fk_msg)
        if is_list(fk_key) is no or length(fk_key) is not 32 then
            give back []
        end
        if is_list(fk_msg) is no then
            give back []
        end
        if length(fk_msg) > PS2_SHA256_MSG_CAP - 64 then
            give back []
        end
        set fk_check_i to 0
        while fk_check_i < 32
            if pk_is_byte(fk_key[fk_check_i]) is no then
                give back []
            end
            set fk_check_i to fk_check_i + 1
        end
        set fk_check_i to 0
        while fk_check_i < length(fk_msg)
            if pk_is_byte(fk_msg[fk_check_i]) is no then
                give back []
            end
            set fk_check_i to fk_check_i + 1
        end
        set fk_ipad to []
        set fk_opad to []
        set fk_i to 0
        while fk_i < 32
            set fk_b to floor(fk_key[fk_i])
            set fk_lo to fk_b % 16
            set fk_hi to floor(fk_b / 16)
            set fk_ipad to push(fk_ipad, (fk_lo + 6 - 2 * PK_AND4[fk_lo * 16 + 6]) + (fk_hi + 3 - 2 * PK_AND4[fk_hi * 16 + 3]) * 16)
            set fk_opad to push(fk_opad, (fk_lo + 12 - 2 * PK_AND4[fk_lo * 16 + 12]) + (fk_hi + 5 - 2 * PK_AND4[fk_hi * 16 + 5]) * 16)
            set fk_i to fk_i + 1
        end
        while fk_i < 64
            set fk_ipad to push(fk_ipad, 54)
            set fk_opad to push(fk_opad, 92)
            set fk_i to fk_i + 1
        end
        set fk_inner to pk_attest_fast_hashbytes(chain(fk_ipad, fk_msg))
        if length(fk_inner) is not 32 then
            give back []
        end
        give back pk_attest_fast_hashbytes(chain(fk_opad, fk_inner))
    end
    to pk_hmac_sha256(hm_key, hm_msg)
        if is_list(hm_key) is no or is_list(hm_msg) is no then
            give back []
        end
        if length(hm_key) > PS2_SHA256_MSG_CAP or length(hm_key) is 0 then
            give back []
        end
        if length(hm_msg) > PS2_SHA256_MSG_CAP - 128 then
            give back []
        end
        set hm_i to 0
        while hm_i < length(hm_key)
            set hm_v to hm_key[hm_i]
            if is_number(hm_v) is no then
                give back []
            end
            if hm_v is not hm_v then
                give back []
            end
            if hm_v < 0 or hm_v > 255 then
                give back []
            end
            if floor(hm_v) is not hm_v then
                give back []
            end
            set hm_i to hm_i + 1
        end
        set hm_i to 0
        while hm_i < length(hm_msg)
            set hm_v to hm_msg[hm_i]
            if is_number(hm_v) is no then
                give back []
            end
            if hm_v is not hm_v then
                give back []
            end
            if hm_v < 0 or hm_v > 255 then
                give back []
            end
            if floor(hm_v) is not hm_v then
                give back []
            end
            set hm_i to hm_i + 1
        end
        give back pk_hmac_sha256_fast(hm_key, hm_msg)
    end
    to pk_dec_bytes(dc_value)
        if pk_is_count(dc_value) is no then
            if dc_value is -1 then
                give back [45, 49]
            end
            give back []
        end
        set dc_n to floor(dc_value)
        if dc_n is 0 then
            give back [48]
        end
        set dc_digits to []
        while dc_n > 0
            set dc_digit to dc_n - floor(dc_n / 10) * 10
            set dc_digits to push(dc_digits, 48 + dc_digit)
            set dc_n to floor(dc_n / 10)
        end
        set dc_out to []
        set dc_i to length(dc_digits) - 1
        while dc_i >= 0
            set dc_out to push(dc_out, dc_digits[dc_i])
            set dc_i to dc_i - 1
        end
        give back dc_out
    end
    to pk_attest_mac_bytes(mac_tag, mac_payload)
        if pk_is_byte(mac_tag) is no then
            give back []
        end
        if is_list(mac_payload) is no then
            give back []
        end
        if length(mac_payload) > PS2_SHA256_MSG_CAP - length(PS2_CHECKSUM_DOMAIN_BYTES) - 3 then
            give back []
        end
        set mac_i to 0
        while mac_i < length(mac_payload)
            if pk_is_byte(mac_payload[mac_i]) is no then
                give back []
            end
            set mac_i to mac_i + 1
        end
        set mac_msg to chain(chain(PS2_CHECKSUM_DOMAIN_BYTES, [58, floor(mac_tag), 58]), mac_payload)
        give back pk_attest_fast_hashbytes(mac_msg)
    end
    to pk_mac_count(mac_bytes)
        if is_list(mac_bytes) is no or length(mac_bytes) is not 32 then
            give back 0
        end
        set mc_out to 0
        set mc_i to 0
        while mc_i < 6
            if pk_is_byte(mac_bytes[mc_i]) is no then
                give back 0
            end
            set mc_out to mc_out * 256 + floor(mac_bytes[mc_i])
            set mc_i to mc_i + 1
        end
        if pk_is_byte(mac_bytes[6]) is no then
            give back 0
        end
        set mc_out to mc_out * 32 + floor(floor(mac_bytes[6]) / 8)
        if mc_out < 1 then
            set mc_out to 1
        end
        if mc_out > PS2_MASK_CAP then
            set mc_out to PS2_MASK_CAP
        end
        give back mc_out
    end
    to pk_attest_mac_count(mac_tag, mac_payload)
        give back pk_mac_count(pk_attest_mac_bytes(mac_tag, mac_payload))
    end
    to pk_bytes_eq_ct_probe(eqb_left, eqb_right)
        set eqb_left_list to 0
        set eqb_right_list to 0
        if is_list(eqb_left) is yes then
            set eqb_left_list to 1
        end
        if is_list(eqb_right) is yes then
            set eqb_right_list to 1
        end
        set eqb_left_len to 0
        set eqb_right_len to 0
        if eqb_left_list is 1 then
            set eqb_left_len to length(eqb_left)
        end
        if eqb_right_list is 1 then
            set eqb_right_len to length(eqb_right)
        end
        set eqb_left_len_ok to 0
        if eqb_left_len is 32 then
            set eqb_left_len_ok to 1
        end
        set eqb_right_len_ok to 0
        if eqb_right_len is 32 then
            set eqb_right_len_ok to 1
        end
        set eqb_left_ok to eqb_left_list * eqb_left_len_ok
        set eqb_right_ok to eqb_right_list * eqb_right_len_ok
        set eqb_diff to 0
        set eqb_i to 0
        while eqb_i < 32
            set eqb_l to 0
            set eqb_r to 0
            set eqb_l_valid to 0
            set eqb_r_valid to 0
            set eqb_lv to 0
            set eqb_rv to 0
            if eqb_left_ok is 1 then
                set eqb_lv to eqb_left[eqb_i]
            end
            if eqb_right_ok is 1 then
                set eqb_rv to eqb_right[eqb_i]
            end            if eqb_left_ok is 1 then
                if is_number(eqb_lv) is yes then
                    if eqb_lv is eqb_lv then
                        if eqb_lv >= 0 and eqb_lv <= 255 then
                            if floor(eqb_lv) is eqb_lv then
                                set eqb_l to floor(eqb_lv)
                                set eqb_l_valid to eqb_left_ok
                            end
                        end
                    end
                end
            end
            if eqb_right_ok is 1 then
                if is_number(eqb_rv) is yes then
                    if eqb_rv is eqb_rv then
                        if eqb_rv >= 0 and eqb_rv <= 255 then
                            if floor(eqb_rv) is eqb_rv then
                                set eqb_r to floor(eqb_rv)
                                set eqb_r_valid to eqb_right_ok
                            end
                        end
                    end
                end
            end
            set eqb_valid to eqb_l_valid * eqb_r_valid
            set eqb_delta to (eqb_l - eqb_r) * eqb_valid
            set eqb_diff to eqb_diff + eqb_delta * eqb_delta + (1 - eqb_valid)
            set eqb_i to eqb_i + 1
        end
        set eqb_equal to no
        if eqb_diff is 0 then
            set eqb_equal to yes
        end
        give back {equal: eqb_equal, probes: eqb_i}
    end
    to pk_bytes_eq_ct(eqb_left, eqb_right)
        set eqb_probe to pk_bytes_eq_ct_probe(eqb_left, eqb_right)
        give back eqb_probe.equal
    end
    to pk_bytes_eq_ct_fast(eqb_left, eqb_right)
        if is_list(eqb_left) is no or is_list(eqb_right) is no then
            give back no
        end
        if length(eqb_left) is not 32 or length(eqb_right) is not 32 then
            give back no
        end
        set eqb_diff to 0
        set eqb_i to 0
        while eqb_i < 32
            set eqb_lv to eqb_left[eqb_i]
            set eqb_rv to eqb_right[eqb_i]
            if pk_is_byte(eqb_lv) is no or pk_is_byte(eqb_rv) is no then
                give back no
            end
            set eqb_d to floor(eqb_lv) - floor(eqb_rv)
            set eqb_diff to eqb_diff + eqb_d * eqb_d
            set eqb_i to eqb_i + 1
        end
        give back eqb_diff is 0
    end
    to pk_attest_tag_eq(te_left, te_right)
        if is_list(te_left) is no or is_list(te_right) is no then
            give back no
        end
        if length(te_left) is not 32 or length(te_right) is not 32 then
            give back no
        end
        set te_diff to 0
        set te_i to 0
        while te_i < 32
            if pk_is_byte(te_left[te_i]) is no or pk_is_byte(te_right[te_i]) is no then
                give back no
            end
            set te_d to floor(te_left[te_i]) - floor(te_right[te_i])
            set te_diff to te_diff + te_d * te_d
            set te_i to te_i + 1
        end
        if te_diff is 0 then
            give back yes
        end
        give back no
    end
    to pk_attest_device_hex_decode(hd_text)
        if is_text(hd_text) is no then
            give back []
        end
        set hd_parsed to pk_bytes_safe(hd_text)
        if hd_parsed.ok is no then
            give back []
        end
        set hd_bytes to hd_parsed.bytes
        if length(hd_bytes) is not 64 then
            give back []
        end
        set hd_i to 0
        while hd_i < 64
            set hd_b to hd_bytes[hd_i]
            set hd_ok to no
            if hd_b >= 48 and hd_b <= 57 then
                set hd_ok to yes
            end
            if hd_b >= 65 and hd_b <= 70 then
                set hd_ok to yes
            end
            if hd_b >= 97 and hd_b <= 102 then
                set hd_ok to yes
            end
            if hd_ok is no then
                give back []
            end
            set hd_i to hd_i + 1
        end
        set hd_out to nothing
        try
            set hd_out to hex.decode(hd_text)
        catch hd_err
            give back []
        end
        if is_list(hd_out) is no or length(hd_out) is not 32 then
            give back []
        end
        set hd_i to 0
        while hd_i < 32
            if pk_is_byte(hd_out[hd_i]) is no then
                give back []
            end
            set hd_i to hd_i + 1
        end
        give back hd_out
    end
    to pk_attest_device_hex_encode(he_bytes)
        if is_list(he_bytes) is no or length(he_bytes) is not 32 then
            give back ""
        end
        set he_i to 0
        while he_i < 32
            if pk_is_byte(he_bytes[he_i]) is no then
                give back ""
            end
            set he_i to he_i + 1
        end
        set he_text to nothing
        try
            set he_text to hex.encode(he_bytes)
        catch he_err
            give back ""
        end
        if is_text(he_text) is no then
            give back ""
        end
        set he_parsed to pk_bytes_safe(he_text)
        if he_parsed.ok is no or length(he_parsed.bytes) is not 64 then
            give back ""
        end
        give back he_text
    end
    to pk_attest_device_key_from_entropy(ke_parts)
        if is_list(ke_parts) is no or length(ke_parts) is not 8 then
            give back []
        end
        set ke_material to ""
        set ke_i to 0
        while ke_i < 8
            set ke_part to ke_parts[ke_i]
            if pk_attest_entropy_token_ok(ke_part) is no then
                give back []
            end
            set ke_j to 0
            while ke_j < ke_i
                if ke_parts[ke_j] is ke_part then
                    give back []
                end
                set ke_j to ke_j + 1
            end
            set ke_material to ke_material + ":" + ke_part
            set ke_i to ke_i + 1
        end
        set ke_parsed to pk_bytes_safe(ke_material)
        if ke_parsed.ok is no then
            give back []
        end
        set ke_msg to chain(bytes_from_text(PS2_ATTEST_DEVICE_KEY_DOMAIN), ke_parsed.bytes)
        set ke_key to pk_attest_fast_hashbytes(ke_msg)
        if length(ke_key) is not 32 then
            give back []
        end
        give back ke_key
    end
    to pk_attest_device_fingerprint_bytes(fb_key)
        if is_list(fb_key) is no or length(fb_key) is not 32 then
            give back []
        end
        set fb_msg to chain(bytes_from_text(PS2_ATTEST_DEVICE_FINGERPRINT_DOMAIN), fb_key)
        set fb_fp to pk_attest_fast_hashbytes(fb_msg)
        if length(fb_fp) is not 32 then
            give back []
        end
        give back fb_fp
    end
    to pk_attest_device_generate_key()
        set gk_parts to []
        set gk_i to 0
        while gk_i < 8
            set gk_part to pk_os_csprng_token()
            if pk_attest_entropy_token_ok(gk_part) is no then
                give back []
            end
            set gk_parts to push(gk_parts, gk_part)
            set gk_i to gk_i + 1
        end
        give back pk_attest_device_key_from_entropy(gk_parts)
    end
    to pk_attest_device_secret_pair_ok(pr_key, pr_fp)
        if pk_attest_tag_is_32(pr_key) is no then
            give back no
        end
        if is_text(pr_fp) is no then
            give back no
        end
        set pr_expected to pk_attest_device_fingerprint_bytes(pr_key)
        if length(pr_expected) is not 32 then
            give back no
        end
        set pr_stored to pk_attest_device_hex_decode(pr_fp)
        if length(pr_stored) is not 32 then
            give back no
        end
        give back pk_attest_tag_eq(pr_stored, pr_expected)
    end
    to pk_attest_device_secret_ensure()
        if PK_ATTEST_MEMORY_SECRET.ok is yes then
            if pk_attest_device_secret_pair_ok(PK_ATTEST_MEMORY_SECRET.key, PK_ATTEST_MEMORY_SECRET.fingerprint) is yes then
                give back {ok: yes, provisioned: no, reason: "memory"}
            end
            set PK_ATTEST_MEMORY_SECRET to {ok: no, key: [], fingerprint: ""}
            give back {ok: no, provisioned: no, reason: "secret_integrity_failed"}
        end
        set ds_new_key to pk_attest_device_generate_key()
        if pk_attest_tag_is_32(ds_new_key) is no then
            set PK_ATTEST_MEMORY_SECRET to {ok: no, key: [], fingerprint: ""}
            give back {ok: no, provisioned: no, reason: "key_generation_failed"}
        end
        set ds_new_fp to pk_attest_device_fingerprint_bytes(ds_new_key)
        if length(ds_new_fp) is not 32 then
            set PK_ATTEST_MEMORY_SECRET to {ok: no, key: [], fingerprint: ""}
            give back {ok: no, provisioned: no, reason: "fingerprint_failed"}
        end
        set PK_ATTEST_MEMORY_SECRET to {ok: yes, key: pk_deep_copy_shallow(ds_new_key), fingerprint: pk_attest_device_hex_encode(ds_new_fp)}
        give back {ok: yes, provisioned: no, reason: "memory"}
    end
    to pk_attest_device_secret_reload_from(rd_key_path, rd_lock_path)
        if is_text(rd_key_path) is no or is_text(rd_lock_path) is no then
            give back {ok: no, provisioned: no, reason: "bad_provisioning_path"}
        end
        give back {ok: no, provisioned: no, reason: "memory_only"}
    end
    to pk_attest_device_secret_reload()
        give back {ok: no, provisioned: no, reason: "reload_unauthorized"}
    end
    to pk_attest_device_secret_status()
        set ds_status to pk_attest_device_secret_ensure()
        set ds_fp to ""
        if ds_status.ok is yes then
            set ds_fp to PK_ATTEST_MEMORY_SECRET.fingerprint
        end
        give back {ok: ds_status.ok, provisioned: no, reason: ds_status.reason, fingerprint: ds_fp, external: no, storage: "memory"}
    end
    to pk_attest_device_root_key()
        set dk_status to pk_attest_device_secret_ensure()
        if dk_status.ok is not yes then
            give back []
        end
        set dk_key to PK_ATTEST_MEMORY_SECRET.key
        if pk_attest_tag_is_32(dk_key) is no then
            give back []
        end
        give back pk_deep_copy_shallow(dk_key)
    end
    to pk_checksum_hash_bytes(ch_bytes)
        if is_list(ch_bytes) is no then
            give back 0
        end
        if length(ch_bytes) > PS2_CHECKSUM_MSG_CAP then
            give back 0
        end
        set ch_list to ch_bytes
        if length(ch_list) is 0 then
            give back 0
        end
        set ch_hash to 5381
        set ch_i to 0
        while ch_i < length(ch_list)
            set ch_b to ch_list[ch_i]
            if pk_is_byte(ch_b) is no then
                give back 0
            end
            set ch_hash to (ch_hash * 33 + floor(ch_b) + 1) % 4294967296
            set ch_i to ch_i + 1
        end
        if ch_hash is 0 then
            set ch_hash to 1
        end
        give back ch_hash
    end
    to pk_attest_full_matches(am_nonce, am_seq, am_token, am_tag)
        if pk_attest_nonce_valid(am_nonce) is no then
            give back no
        end
        if pk_is_count(am_seq) is no or pk_is_count(am_token) is no then
            give back no
        end
        if am_seq < 1 or am_seq > PS2_CHECKSUM_MSG_CAP or am_token < 1 then
            give back no
        end
        if pk_attest_tag_is_32(am_tag) is no then
            give back no
        end
        set am_key to pk_attest_nonce_key(am_nonce)
        if length(am_key) is not 32 then
            give back no
        end
        set am_payload to pk_dec_bytes(floor(am_seq))
        if length(am_payload) is 0 then
            give back no
        end
        set am_msg to chain(chain(PS2_CHECKSUM_DOMAIN_BYTES, [58, 116, 58]), am_payload)
        set am_expected_tag to pk_attest_fast_hmac32(am_key, am_msg)
        if length(am_expected_tag) is not 32 then
            give back no
        end
        if pk_attest_tag_eq(am_tag, am_expected_tag) is no then
            give back no
        end
        set am_expected_token to pk_mac_count(am_expected_tag)
        if am_expected_token < 1 then
            give back no
        end
        give back pk_count_eq_ct(am_token, am_expected_token)
    end
    to pk_attest_bool_code(abc_value)
        if abc_value is yes then
            give back 1
        end
        if abc_value is no then
            give back 0
        end
        give back 2
    end
    to pk_attest_count_code(acc_value)
        if pk_is_count(acc_value) is yes then
            give back floor(acc_value)
        end
        give back -1
    end
    to pk_attest_nonce_key(at_nonce)
        if pk_attest_nonce_valid(at_nonce) is no then
            give back []
        end
        set at_root to pk_attest_device_root_key()
        if length(at_root) is not 32 then
            give back []
        end
        set at_parsed to pk_bytes_safe(at_nonce)
        if at_parsed.ok is no then
            give back []
        end
        set at_key_msg to chain(at_root, chain([107, 101, 121, 45, 118, 49, 58], at_parsed.bytes))
        return pk_attest_fast_hashbytes(at_key_msg)
    end
    to pk_attest_state_payload(as_ok, as_seq, as_config, as_irq, as_kbd, as_aux)
        set as_values to [as_ok, as_seq, as_config, as_irq, as_kbd, as_aux]
        set as_payload to []
        set as_i to 0
        while as_i < length(as_values)
            if as_i > 0 then
                set as_payload to push(as_payload, 58)
            end
            set as_digits to pk_dec_bytes(as_values[as_i])
            if length(as_digits) is 0 then
                give back []
            end
            set as_j to 0
            while as_j < length(as_digits)
                set as_payload to push(as_payload, as_digits[as_j])
                set as_j to as_j + 1
            end
            set as_i to as_i + 1
        end
        give back as_payload
    end
    to pk_attest_seal_mix_list(sm_acc, sm_items)
        if is_number(sm_acc) is no or pk_is_nan(sm_acc) is yes then
            set sm_acc to 0
        end
        if is_list(sm_items) is no then
            return (floor(sm_acc) * 1315423911 + 300) % 1000003
        end
        set sm_i to 0
        set sm_len to length(sm_items)
        if sm_len > PS2_SCAN_CAP then
            set sm_len to PS2_SCAN_CAP
        end
        set sm_out to floor(sm_acc)
        while sm_i < sm_len
            set sm_b to sm_items[sm_i]
            if pk_is_byte(sm_b) is no then
                set sm_b to 0
            else
                set sm_b to floor(sm_b)
            end
            set sm_out to (sm_out * 1315423911 + sm_b + 1) % 1000003
            set sm_i to sm_i + 1
        end
        set sm_out to (sm_out * 1315423911 + 300) % 1000003
        give back sm_out
    end
    to pk_attest_seal_mix_int(si_acc, si_value)
        set si_digits to pk_dec_bytes(si_value)
        if length(si_digits) is 0 then
            set si_digits to [0]
        end
        give back pk_attest_seal_mix_list(si_acc, si_digits)
    end
    to pk_controller_cap_payload(ct_ctrl)
        set ct_ok_code to pk_attest_bool_code(ct_ctrl.self_test_ok)
        set ct_seq_code to pk_attest_count_code(ct_ctrl.self_test_seq)
        set ct_token_code to pk_attest_count_code(ct_ctrl.self_test_token)
        set ct_config_code to pk_attest_count_code(ct_ctrl.config)
        set ct_irq_code to pk_attest_bool_code(ct_ctrl.irq_enabled)
        set ct_keyboard_code to pk_attest_bool_code(ct_ctrl.keyboard_enabled)
        set ct_aux_code to pk_attest_bool_code(ct_ctrl.aux_enabled)
        set ct_values to [ct_ok_code, ct_seq_code, ct_token_code, ct_config_code, ct_irq_code, ct_keyboard_code, ct_aux_code, 1, 0]
        set ct_payload to []
        set ct_i to 0
        while ct_i < length(ct_values)
            if ct_i > 0 then
                set ct_payload to push(ct_payload, 58)
            end
            set ct_digits to pk_dec_bytes(ct_values[ct_i])
            if length(ct_digits) is 0 then
                give back []
            end
            set ct_j to 0
            while ct_j < length(ct_digits)
                set ct_payload to push(ct_payload, ct_digits[ct_j])
                set ct_j to ct_j + 1
            end
            set ct_i to ct_i + 1
        end
        give back ct_payload
    end
    to pk_controller_cap_tag_for(ct_ctrl)
        if pk_controller_record_shape(ct_ctrl) is no then
            give back []
        end
        if ct_ctrl.self_test_ok is not yes then
            give back []
        end
        set ct_root_key to pk_attest_device_root_key()
        if length(ct_root_key) is not 32 or pk_attest_nonce_valid(ct_ctrl.attest_nonce) is no then
            give back []
        end
        set ct_payload to pk_controller_cap_payload(ct_ctrl)
        if length(ct_payload) is 0 then
            give back []
        end
        set ct_nonce_parsed to pk_bytes_safe(ct_ctrl.attest_nonce)
        if ct_nonce_parsed.ok is no then
            give back []
        end
        set ct_nonce_bytes to ct_nonce_parsed.bytes
        set ct_msg to chain(chain(chain(PS2_CHECKSUM_DOMAIN_BYTES, [58, 99, 97, 112, 58]), ct_nonce_bytes), chain([58], ct_payload))
        set ct_tag to pk_attest_fast_hmac32(ct_root_key, ct_msg)
        if pk_attest_tag_is_32(ct_tag) is no then
            give back []
        end
        give back ct_tag
    end
    to pk_controller_seal_for(ct_ctrl)
        if pk_controller_record_shape(ct_ctrl) is no then
            give back -1
        end
        if ct_ctrl.self_test_ok is not yes then
            give back -1
        end
        if pk_attest_nonce_valid(ct_ctrl.attest_nonce) is no then
            give back -1
        end
        set sf_root_key to pk_attest_device_root_key()
        if length(sf_root_key) is not 32 then
            give back -1
        end
        set sf_cap to ct_ctrl.attest_cap_tag
        if pk_attest_tag_is_32(sf_cap) is no then
            give back -1
        end
        set sf_tag to ct_ctrl.self_test_tag
        if pk_attest_tag_is_32(sf_tag) is no then
            give back -1
        end
        set sf_msg to chain(PS2_CHECKSUM_DOMAIN_BYTES, [58, 115, 101, 97, 108, 58])
        set sf_msg to chain(sf_msg, sf_root_key)
        set sf_nonce_parsed to pk_bytes_safe(pk_ensure_text(ct_ctrl.attest_nonce))
        if sf_nonce_parsed.ok is no then
            give back -1
        end
        set sf_msg to chain(sf_msg, sf_nonce_parsed.bytes)
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, pk_dec_bytes(pk_attest_bool_code(ct_ctrl.self_test_ok)))
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, pk_dec_bytes(pk_attest_count_code(ct_ctrl.self_test_seq)))
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, pk_dec_bytes(pk_attest_count_code(ct_ctrl.self_test_token)))
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, pk_dec_bytes(pk_attest_count_code(ct_ctrl.config)))
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, pk_dec_bytes(pk_attest_bool_code(ct_ctrl.irq_enabled)))
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, pk_dec_bytes(pk_attest_bool_code(ct_ctrl.keyboard_enabled)))
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, pk_dec_bytes(pk_attest_bool_code(ct_ctrl.aux_enabled)))
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, sf_tag)
        set sf_msg to chain(sf_msg, [58])
        set sf_msg to chain(sf_msg, sf_cap)
        set sf_digest to pk_attest_fast_hmac32(sf_root_key, sf_msg)
        if length(sf_digest) is not 32 then
            give back -1
        end
        set sf_acc to 97
        set sf_i to 0
        while sf_i < 32
            set sf_acc to (sf_acc * 257 + sf_digest[sf_i] + 1) % PS2_ATTEST_SEAL_MOD
            set sf_i to sf_i + 1
        end
        give back sf_acc
    end
    to pk_controller_attest_set_cache(ct_ctrl)
        if pk_controller_record_shape(ct_ctrl) is no then
            give back ct_ctrl
        end
        if ct_ctrl.self_test_ok is not yes then
            set ct_ctrl.attest_cap_tag to []
            set ct_ctrl.attest_seal to 0
            give back ct_ctrl
        end
        set ct_cap to pk_controller_cap_tag_for(ct_ctrl)
        set ct_ctrl.attest_cap_tag to ct_cap
        if pk_attest_tag_is_32(ct_cap) is yes then
            set ct_seal to pk_controller_seal_for(ct_ctrl)
            if pk_is_count(ct_seal) is yes then
                set ct_ctrl.attest_seal to ct_seal
            else
                set ct_ctrl.attest_seal to 0
            end
        else
            set ct_ctrl.attest_seal to 0
        end
        give back ct_ctrl
    end
    to pk_controller_attest_seal_ok(ct_ctrl)
        if pk_controller_record_shape(ct_ctrl) is no then
            give back no
        end
        if pk_attest_tag_is_32(ct_ctrl.attest_cap_tag) is no then
            give back no
        end
        if pk_is_count(ct_ctrl.attest_seal) is no then
            give back no
        end
        if ct_ctrl.attest_seal > PS2_ATTEST_SEAL_MOD - 1 then
            give back no
        end
        if pk_verify_cache_match(ct_ctrl) is yes then
            give back yes
        end
        set ct_seal_now to pk_controller_seal_for(ct_ctrl)
        if pk_is_count(ct_seal_now) is no then
            give back no
        end
        give back ct_ctrl.attest_seal is ct_seal_now
    end
    to pk_controller_attest_cache_matches(cm_ctrl)
        if pk_controller_record_shape(cm_ctrl) is no then
            give back no
        end
        if cm_ctrl.self_test_ok is not yes then
            give back no
        end
        if pk_attest_tag_is_32(cm_ctrl.attest_cap_tag) is no then
            give back no
        end
        if pk_is_count(cm_ctrl.attest_seal) is no then
            give back no
        end
        set cm_cap to pk_controller_cap_tag_for(cm_ctrl)
        if pk_attest_tag_is_32(cm_cap) is no then
            give back no
        end
        if pk_attest_tag_eq(cm_ctrl.attest_cap_tag, cm_cap) is no then
            give back no
        end
        if pk_controller_attest_seal_ok(cm_ctrl) is no then
            give back no
        end
        give back yes
    end
    to pk_controller_attest_clear_cap_ok(cc_cap, cc_ctrl)
        if is_record(cc_cap) is no then
            give back no
        end
        if pk_is_bool(cc_cap.broken) is no or cc_cap.broken is not no then
            give back no
        end
        if pk_is_bool(cc_cap.active) is no or cc_cap.active is not no then
            give back no
        end
        if is_list(cc_cap.tag) is no or length(cc_cap.tag) is not 0 then
            give back no
        end
        if is_text(cc_cap.nonce) is no or cc_cap.nonce is not cc_ctrl.attest_nonce then
            give back no
        end
        give back yes
    end
    to pk_attest_state_tag(st_nonce, st_seq, st_config, st_irq, st_kbd, st_aux)
        if pk_is_count(st_seq) is no or st_seq < 1 or st_seq > PS2_CHECKSUM_MSG_CAP then
            give back []
        end
        if pk_is_count(st_config) is no or st_config < 0 or st_config > 255 then
            give back []
        end
        if st_irq is not yes and st_irq is not no then
            give back []
        end
        if st_kbd is not yes and st_kbd is not no then
            give back []
        end
        if st_aux is not yes and st_aux is not no then
            give back []
        end
        set st_key to pk_attest_nonce_key(st_nonce)
        if length(st_key) is not 32 then
            give back []
        end
        set st_payload to pk_attest_state_payload(1, floor(st_seq), floor(st_config), pk_attest_bool_code(st_irq), pk_attest_bool_code(st_kbd), pk_attest_bool_code(st_aux))
        if length(st_payload) is 0 then
            give back []
        end
        set st_msg to chain(chain(PS2_CHECKSUM_DOMAIN_BYTES, [58, 115, 58]), st_payload)
        return pk_attest_fast_hmac32(st_key, st_msg)
    end
    to pk_attest_seq_tag(sq_nonce, sq_seq)
        if pk_is_count(sq_seq) is no or sq_seq < 1 or sq_seq > PS2_CHECKSUM_MSG_CAP then
            give back []
        end
        set sq_key to pk_attest_nonce_key(sq_nonce)
        if length(sq_key) is not 32 then
            give back []
        end
        set sq_payload to pk_dec_bytes(floor(sq_seq))
        if length(sq_payload) is 0 then
            give back []
        end
        set sq_msg to chain(chain(PS2_CHECKSUM_DOMAIN_BYTES, [58, 116, 58]), sq_payload)
        return pk_attest_fast_hmac32(sq_key, sq_msg)
    end
    to pk_attest_full_matches_state(fs_nonce, fs_seq, fs_token, fs_tag, fs_config, fs_irq, fs_kbd, fs_aux)
        if pk_attest_nonce_valid(fs_nonce) is no then
            give back no
        end
        if pk_is_count(fs_seq) is no or pk_is_count(fs_token) is no then
            give back no
        end
        if fs_seq < 1 or fs_seq > PS2_CHECKSUM_MSG_CAP or fs_token < 1 then
            give back no
        end
        if pk_attest_tag_is_32(fs_tag) is no then
            give back no
        end
        set fs_expected_tag to pk_attest_state_tag(fs_nonce, fs_seq, fs_config, fs_irq, fs_kbd, fs_aux)
        if length(fs_expected_tag) is not 32 then
            give back no
        end
        if pk_attest_tag_eq(fs_tag, fs_expected_tag) is no then
            give back no
        end
        set fs_expected_token to pk_mac_count(fs_expected_tag)
        if fs_expected_token < 1 then
            give back no
        end
        give back pk_count_eq_ct(fs_token, fs_expected_token)
    end
    to pk_controller_shallow_copy(sc_ctrl)
        if pk_controller_record_shape(sc_ctrl) is no then
            give back sc_ctrl
        end
        set sc_out to pk_deep_copy_shallow(sc_ctrl.out)
        set sc_flags to pk_deep_copy_shallow(sc_ctrl.response_flags)
        set sc_tag to pk_deep_copy_shallow(sc_ctrl.self_test_tag)
        set sc_cap to pk_deep_copy_shallow(sc_ctrl.attest_cap_tag)
        give back {kind: "i8042", config: sc_ctrl.config, out: sc_out, out_index: sc_ctrl.out_index, response_flags: sc_flags, pending: sc_ctrl.pending, command_count: sc_ctrl.command_count, data_writes: sc_ctrl.data_writes, commands: sc_ctrl.commands, reads: sc_ctrl.reads, writes: sc_ctrl.writes, irqs: sc_ctrl.irqs, dropped: sc_ctrl.dropped, acks: sc_ctrl.acks, irq_level: sc_ctrl.irq_level, overrun: sc_ctrl.overrun, bat_pending: sc_ctrl.bat_pending, irq_enabled: sc_ctrl.irq_enabled, keyboard_enabled: sc_ctrl.keyboard_enabled, aux_enabled: sc_ctrl.aux_enabled, self_test_ok: sc_ctrl.self_test_ok, last_command: sc_ctrl.last_command, last_was_command: sc_ctrl.last_was_command, inbuf: sc_ctrl.inbuf, self_test_seq: sc_ctrl.self_test_seq, self_test_token: sc_ctrl.self_test_token, self_test_tag: sc_tag, attest_nonce: sc_ctrl.attest_nonce, attest_cap_tag: sc_cap, attest_seal: sc_ctrl.attest_seal, bad_state: sc_ctrl.bad_state, resyncs: sc_ctrl.resyncs}
    end
    to pk_controller_detach(cd_ctrl)
        if is_record(cd_ctrl) is no then
            give back cd_ctrl
        end
        if pk_controller_record_shape(cd_ctrl) is yes then
            give back pk_controller_shallow_copy(cd_ctrl)
        end
        set cd_clone to pk_clone_value_bounded(cd_ctrl)
        if cd_clone.ok is yes then
            give back cd_clone.value
        end
        give back {}
    end
    to pk_controller_attest_rebind(rb_ctrl)
        if pk_controller_record_shape(rb_ctrl) is no then
            give back rb_ctrl
        end
        set rb_copy to pk_controller_detach(rb_ctrl)
        if rb_copy.self_test_ok is not yes then
            give back rb_copy
        end
        set rb_tag to pk_attest_state_tag(rb_copy.attest_nonce, rb_copy.self_test_seq, rb_copy.config, rb_copy.irq_enabled, rb_copy.keyboard_enabled, rb_copy.aux_enabled)
        if length(rb_tag) is 32 then
            set rb_copy.self_test_tag to rb_tag
            set rb_copy.self_test_token to pk_mac_count(rb_tag)
        else
            set rb_copy.self_test_tag to []
            set rb_copy.self_test_token to 0
        end
        give back pk_controller_attest_set_cache(rb_copy)
    end
    to pk_clear_controller_attestation(ca_ctrl)
        set ca_copy to pk_controller_detach(ca_ctrl)
        if is_record(ca_copy) is no then
            give back ca_copy
        end
        set ca_copy.self_test_ok to no
        set ca_copy.self_test_seq to 0
        set ca_copy.self_test_token to 0
        set ca_copy.self_test_tag to []
        give back pk_controller_attest_set_cache(ca_copy)
    end
    to pk_controller_attest_claimed(mat_ctrl)
        if pk_controller_record_shape(mat_ctrl) is no then
            give back no
        end
        if pk_is_bool(mat_ctrl.self_test_ok) is no then
            give back yes
        end
        if mat_ctrl.self_test_ok is yes then
            give back yes
        end
        if pk_is_count(mat_ctrl.self_test_seq) is no then
            give back yes
        end
        if mat_ctrl.self_test_seq > 0 then
            give back yes
        end
        if pk_is_count(mat_ctrl.self_test_token) is no then
            give back yes
        end
        if mat_ctrl.self_test_token > 0 then
            give back yes
        end
        if is_list(mat_ctrl.self_test_tag) is no then
            give back yes
        end
        if length(mat_ctrl.self_test_tag) > 0 then
            give back yes
        end
        if is_list(mat_ctrl.attest_cap_tag) is no then
            give back yes
        end
        if length(mat_ctrl.attest_cap_tag) > 0 then
            give back yes
        end
        if pk_is_count(mat_ctrl.attest_seal) is no then
            give back yes
        end
        if mat_ctrl.attest_seal is not 0 then
            give back yes
        end
        give back no
    end
    to pk_controller_attest_legacy_partial(lp_ctrl)
        if pk_controller_record_shape(lp_ctrl) is no then
            give back no
        end
        if pk_is_bool(lp_ctrl.self_test_ok) is no then
            give back no
        end
        if lp_ctrl.self_test_ok is not yes then
            give back no
        end
        if pk_is_count(lp_ctrl.self_test_seq) is no or lp_ctrl.self_test_seq is not 0 then
            give back no
        end
        if pk_is_count(lp_ctrl.self_test_token) is no or lp_ctrl.self_test_token is not 0 then
            give back no
        end
        if is_list(lp_ctrl.self_test_tag) is no or length(lp_ctrl.self_test_tag) is not 0 then
            give back no
        end
        if is_list(lp_ctrl.attest_cap_tag) is no or length(lp_ctrl.attest_cap_tag) is not 0 then
            give back no
        end
        if pk_is_count(lp_ctrl.attest_seal) is no or lp_ctrl.attest_seal is not 0 then
            give back no
        end
        give back yes
    end
    to pk_controller_attest_clear_state_fields_ok(ca_state)
        if pk_controller_record_shape(ca_state) is no then
            give back no
        end
        if ca_state.bad_state is not no then
            give back no
        end
        if ca_state.self_test_ok is not no then
            give back no
        end
        if pk_is_count(ca_state.self_test_seq) is no then
            give back no
        end
        if ca_state.self_test_seq is not 0 then
            give back no
        end
        if pk_is_count(ca_state.self_test_token) is no then
            give back no
        end
        if ca_state.self_test_token is not 0 then
            give back no
        end
        if is_list(ca_state.self_test_tag) is no or length(ca_state.self_test_tag) is not 0 then
            give back no
        end
        if is_list(ca_state.attest_cap_tag) is no or length(ca_state.attest_cap_tag) is not 0 then
            give back no
        end
        if pk_is_count(ca_state.attest_seal) is no or ca_state.attest_seal is not 0 then
            give back no
        end
        give back yes
    end
    to pk_controller_attest_clear_state_ok(ca_state)
        if pk_controller_shape(ca_state) is no then
            give back no
        end
        give back pk_controller_attest_clear_state_fields_ok(ca_state)
    end
    to pk_verify_cache_match(vm_ctrl)
        if PK_VERIFY_CACHE.valid is not yes then
            give back no
        end
        if PK_ATTEST_MEMORY_SECRET.ok is not yes then
            give back no
        end
        if PK_VERIFY_CACHE.fingerprint is not PK_ATTEST_MEMORY_SECRET.fingerprint then
            give back no
        end
        if PK_VERIFY_CACHE.nonce is not vm_ctrl.attest_nonce then
            give back no
        end
        if PK_VERIFY_CACHE.self_ok is not vm_ctrl.self_test_ok then
            give back no
        end
        if PK_VERIFY_CACHE.seq is not vm_ctrl.self_test_seq then
            give back no
        end
        if PK_VERIFY_CACHE.token is not vm_ctrl.self_test_token then
            give back no
        end
        if PK_VERIFY_CACHE.config is not vm_ctrl.config then
            give back no
        end
        if PK_VERIFY_CACHE.irq_enabled is not vm_ctrl.irq_enabled then
            give back no
        end
        if PK_VERIFY_CACHE.keyboard_enabled is not vm_ctrl.keyboard_enabled then
            give back no
        end
        if PK_VERIFY_CACHE.aux_enabled is not vm_ctrl.aux_enabled then
            give back no
        end
        if PK_VERIFY_CACHE.seal is not vm_ctrl.attest_seal then
            give back no
        end
        if pk_attest_tag_eq(PK_VERIFY_CACHE.self_tag, vm_ctrl.self_test_tag) is no then
            give back no
        end
        if pk_attest_tag_eq(PK_VERIFY_CACHE.cap_tag, vm_ctrl.attest_cap_tag) is no then
            give back no
        end
        give back yes
    end
    to pk_verify_cache_store(vs_ctrl)
        set PK_VERIFY_CACHE to {valid: yes, fingerprint: PK_ATTEST_MEMORY_SECRET.fingerprint, nonce: vs_ctrl.attest_nonce, self_ok: vs_ctrl.self_test_ok, seq: vs_ctrl.self_test_seq, token: vs_ctrl.self_test_token, config: vs_ctrl.config, irq_enabled: vs_ctrl.irq_enabled, keyboard_enabled: vs_ctrl.keyboard_enabled, aux_enabled: vs_ctrl.aux_enabled, seal: vs_ctrl.attest_seal, self_tag: pk_deep_copy_shallow(vs_ctrl.self_test_tag), cap_tag: pk_deep_copy_shallow(vs_ctrl.attest_cap_tag)}
        give back yes
    end
    to pk_cap_verify_cache_match(vm_cap)
        if PK_CAP_VERIFY_CACHE.valid is not yes then
            give back no
        end
        if PK_ATTEST_MEMORY_SECRET.ok is not yes then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.fingerprint is not PK_ATTEST_MEMORY_SECRET.fingerprint then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.nonce is not vm_cap.nonce then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.ok_code is not vm_cap.ok_code then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.seq_code is not vm_cap.seq_code then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.token_code is not vm_cap.token_code then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.config_code is not vm_cap.config_code then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.irq_code is not vm_cap.irq_code then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.keyboard_code is not vm_cap.keyboard_code then
            give back no
        end
        if PK_CAP_VERIFY_CACHE.aux_code is not vm_cap.aux_code then
            give back no
        end
        if pk_attest_tag_eq(PK_CAP_VERIFY_CACHE.tag, vm_cap.tag) is no then
            give back no
        end
        give back yes
    end
    to pk_cap_verify_cache_store(vs_cap)
        set PK_CAP_VERIFY_CACHE to {valid: yes, fingerprint: PK_ATTEST_MEMORY_SECRET.fingerprint, nonce: vs_cap.nonce, ok_code: vs_cap.ok_code, seq_code: vs_cap.seq_code, token_code: vs_cap.token_code, config_code: vs_cap.config_code, irq_code: vs_cap.irq_code, keyboard_code: vs_cap.keyboard_code, aux_code: vs_cap.aux_code, tag: pk_deep_copy_shallow(vs_cap.tag)}
        give back yes
    end
    to pk_controller_attest_fields_compute(af_ctrl)
        if pk_controller_record_shape(af_ctrl) is no then
            give back no
        end
        if af_ctrl.bad_state is not no then
            give back no
        end
        if af_ctrl.self_test_ok is not yes then
            give back no
        end
        if pk_is_count(af_ctrl.self_test_seq) is no or af_ctrl.self_test_seq < 1 then
            give back no
        end
        if af_ctrl.self_test_seq > PS2_CHECKSUM_MSG_CAP then
            give back no
        end
        if pk_is_count(af_ctrl.self_test_token) is no or af_ctrl.self_test_token < 1 then
            give back no
        end
        if pk_attest_nonce_valid(af_ctrl.attest_nonce) is no then
            give back no
        end
        if pk_attest_tag_is_32(af_ctrl.self_test_tag) is no then
            give back no
        end
        if pk_is_count(af_ctrl.attest_seal) is no then
            give back no
        end
        if pk_verify_cache_match(af_ctrl) is yes then
            give back yes
        end
        if pk_attest_full_matches_state(af_ctrl.attest_nonce, af_ctrl.self_test_seq, af_ctrl.self_test_token, af_ctrl.self_test_tag, af_ctrl.config, af_ctrl.irq_enabled, af_ctrl.keyboard_enabled, af_ctrl.aux_enabled) is no then
            give back no
        end
        if pk_controller_attest_cache_matches(af_ctrl) is no then
            give back no
        end
        set af_stored to pk_verify_cache_store(af_ctrl)
        give back yes
    end
    to pk_controller_attest_fields_only(af_ctrl)
        give back pk_controller_attest_fields_compute(af_ctrl)
    end
    to pk_controller_attest_fields_ok(af_ctrl)
        if pk_controller_shape(af_ctrl) is no then
            give back no
        end
        give back pk_controller_attest_fields_only(af_ctrl)
    end
    to pk_self_test_token(st_evidence)
        if is_record(st_evidence) is no then
            give back 0
        end
        if pk_controller_record_shape(st_evidence) is no then
            give back 0
        end
        if st_evidence.bad_state is not no then
            give back 0
        end
        if st_evidence.self_test_ok is not yes then
            give back 0
        end
        if pk_is_count(st_evidence.self_test_token) is no or st_evidence.self_test_token < 1 then
            give back 0
        end
        if pk_attest_tag_is_32(st_evidence.self_test_tag) is no then
            give back 0
        end
        if pk_mac_count(st_evidence.self_test_tag) < 1 then
            give back 0
        end
        if pk_count_eq_ct(st_evidence.self_test_token, pk_mac_count(st_evidence.self_test_tag)) is no then
            give back 0
        end
        if pk_controller_attest_fields_ok(st_evidence) is no then
            give back 0
        end
        give back floor(st_evidence.self_test_token)
    end
    to pk_controller_attest_material(mat_ctrl)
        if pk_controller_attest_fields_ok(mat_ctrl) is yes then
            give back yes
        end
        give back no
    end
    to pk_controller_complete(cc_value)
        if pk_controller_record_shape(cc_value) is no then
            give back no
        end
        set cc_keys to keys(cc_value)
        set cc_required to ["kind", "config", "out", "out_index", "response_flags", "pending", "command_count", "data_writes", "commands", "reads", "writes", "irqs", "dropped", "acks", "irq_level", "overrun", "bat_pending", "irq_enabled", "keyboard_enabled", "aux_enabled", "self_test_ok", "last_command", "last_was_command", "inbuf", "self_test_seq", "self_test_token", "self_test_tag", "attest_nonce", "attest_cap_tag", "attest_seal", "bad_state", "resyncs"]
        set cc_i to 0
        while cc_i < length(cc_required)
            if contains(cc_keys, cc_required[cc_i]) is no then
                give back no
            end
            set cc_i to cc_i + 1
        end
        give back yes
    end
    to pk_controller_attest_loose_ok(al_ctrl)
        if pk_controller_record_shape(al_ctrl) is no then
            give back no
        end
        if pk_controller_complete(al_ctrl) is no then
            give back no
        end
        give back pk_controller_attest_fields_only(al_ctrl)
    end
    to pk_controller_attest_state_valid(av_ctrl)
        give back pk_controller_attest_fields_ok(av_ctrl)
    end
    to pk_controller_attest_cap_ok(cp_cap)
        if is_record(cp_cap) is no then
            give back no
        end
        set cp_keys to keys(cp_cap)
        set cp_required to ["active", "broken", "tag", "nonce", "ok_code", "seq_code", "token_code", "config_code", "irq_code", "keyboard_code", "aux_code"]
        set cp_i to 0
        while cp_i < length(cp_required)
            if contains(cp_keys, cp_required[cp_i]) is no then
                give back no
            end
            set cp_i to cp_i + 1
        end
        if pk_is_bool(cp_cap.active) is no or pk_is_bool(cp_cap.broken) is no then
            give back no
        end
        if cp_cap.active is not yes or cp_cap.broken is not no then
            give back no
        end
        if pk_attest_tag_is_32(cp_cap.tag) is no then
            give back no
        end
        if pk_attest_nonce_valid(cp_cap.nonce) is no then
            give back no
        end
        if pk_is_count(cp_cap.ok_code) is no or cp_cap.ok_code > 1 then
            give back no
        end
        if pk_is_count(cp_cap.irq_code) is no or cp_cap.irq_code > 1 then
            give back no
        end
        if pk_is_count(cp_cap.keyboard_code) is no or cp_cap.keyboard_code > 1 then
            give back no
        end
        if pk_is_count(cp_cap.aux_code) is no or cp_cap.aux_code > 1 then
            give back no
        end
        if pk_is_count(cp_cap.seq_code) is no or pk_is_count(cp_cap.token_code) is no or pk_is_count(cp_cap.config_code) is no then
            give back no
        end
        set cp_values to [cp_cap.ok_code, cp_cap.seq_code, cp_cap.token_code, cp_cap.config_code, cp_cap.irq_code, cp_cap.keyboard_code, cp_cap.aux_code, pk_attest_bool_code(cp_cap.active), pk_attest_bool_code(cp_cap.broken)]
        if pk_cap_verify_cache_match(cp_cap) is yes then
            give back yes
        end
        set cp_payload to []
        set cp_i to 0
        while cp_i < length(cp_values)
            if cp_i > 0 then
                set cp_payload to push(cp_payload, 58)
            end
            set cp_digits to pk_dec_bytes(cp_values[cp_i])
            if length(cp_digits) is 0 then
                give back no
            end
            set cp_j to 0
            while cp_j < length(cp_digits)
                set cp_payload to push(cp_payload, cp_digits[cp_j])
                set cp_j to cp_j + 1
            end
            set cp_i to cp_i + 1
        end
        set cp_root_key to pk_attest_device_root_key()
        if length(cp_root_key) is not 32 then
            give back no
        end
        set cp_nonce_parsed to pk_bytes_safe(cp_cap.nonce)
        if cp_nonce_parsed.ok is no then
            give back no
        end
        set cp_nonce_bytes to cp_nonce_parsed.bytes
        set cp_msg to chain(chain(chain(PS2_CHECKSUM_DOMAIN_BYTES, [58, 99, 97, 112, 58]), cp_nonce_bytes), chain([58], cp_payload))
        set cp_expected to pk_attest_fast_hmac32(cp_root_key, cp_msg)
        if pk_attest_tag_is_32(cp_expected) is no then
            give back no
        end
        if pk_attest_tag_eq(cp_cap.tag, cp_expected) is no then
            give back no
        end
        set cp_stored to pk_cap_verify_cache_store(cp_cap)
        give back yes
    end
    to pk_controller_attest_cap_meta_ok(cp_cap, cp_ctrl)
        if is_record(cp_cap) is no then
            give back no
        end
        set cp_keys to keys(cp_cap)
        set cp_required to ["active", "broken", "tag", "nonce", "ok_code", "seq_code", "token_code", "config_code", "irq_code", "keyboard_code", "aux_code"]
        set cp_i to 0
        while cp_i < length(cp_required)
            if contains(cp_keys, cp_required[cp_i]) is no then
                give back no
            end
            set cp_i to cp_i + 1
        end
        if pk_is_bool(cp_cap.active) is no or pk_is_bool(cp_cap.broken) is no then
            give back no
        end
        if cp_cap.active is not yes or cp_cap.broken is not no then
            give back no
        end
        if pk_attest_tag_is_32(cp_cap.tag) is no then
            give back no
        end
        if pk_attest_nonce_valid(cp_cap.nonce) is no then
            give back no
        end
        if cp_cap.nonce is not cp_ctrl.attest_nonce then
            give back no
        end
        set cp_ok_code to pk_attest_bool_code(cp_ctrl.self_test_ok)
        set cp_seq_code to pk_attest_count_code(cp_ctrl.self_test_seq)
        set cp_token_code to pk_attest_count_code(cp_ctrl.self_test_token)
        set cp_config_code to pk_attest_count_code(cp_ctrl.config)
        set cp_irq_code to pk_attest_bool_code(cp_ctrl.irq_enabled)
        set cp_keyboard_code to pk_attest_bool_code(cp_ctrl.keyboard_enabled)
        set cp_aux_code to pk_attest_bool_code(cp_ctrl.aux_enabled)
        if pk_is_count(cp_cap.ok_code) is no or cp_cap.ok_code > 1 or cp_cap.ok_code is not cp_ok_code then
            give back no
        end
        if pk_is_count(cp_cap.irq_code) is no or cp_cap.irq_code > 1 or cp_cap.irq_code is not cp_irq_code then
            give back no
        end
        if pk_is_count(cp_cap.keyboard_code) is no or cp_cap.keyboard_code > 1 or cp_cap.keyboard_code is not cp_keyboard_code then
            give back no
        end
        if pk_is_count(cp_cap.aux_code) is no or cp_cap.aux_code > 1 or cp_cap.aux_code is not cp_aux_code then
            give back no
        end
        if pk_is_count(cp_cap.seq_code) is no or cp_cap.seq_code is not cp_seq_code then
            give back no
        end
        if pk_is_count(cp_cap.token_code) is no or cp_cap.token_code is not cp_token_code then
            give back no
        end
        if pk_is_count(cp_cap.config_code) is no or cp_cap.config_code is not cp_config_code then
            give back no
        end
        give back yes
    end
    to pk_controller_attest_cap_matches_state(cm_cap, cm_ctrl)
        if pk_controller_record_shape(cm_ctrl) is no then
            give back no
        end
        if pk_controller_attest_cap_ok(cm_cap) is no then
            give back no
        end
        if pk_controller_attest_cap_meta_ok(cm_cap, cm_ctrl) is no then
            give back no
        end
        if pk_attest_tag_is_32(cm_ctrl.attest_cap_tag) is no then
            give back no
        end
        if pk_attest_tag_eq(cm_cap.tag, cm_ctrl.attest_cap_tag) is no then
            give back no
        end
        if cm_cap.nonce is not cm_ctrl.attest_nonce then
            give back no
        end
        if cm_cap.broken is not no then
            give back no
        end
        give back yes
    end
    to pk_controller_attest_capture(ac_ctrl)
        if pk_controller_shape(ac_ctrl) is no then
            give back {active: no, tag: [], broken: yes, nonce: "", ok_code: 2, seq_code: -1, token_code: -1, config_code: -1, irq_code: 2, keyboard_code: 2, aux_code: 2}
        end
        set ac_ok_code to pk_attest_bool_code(ac_ctrl.self_test_ok)
        set ac_seq_code to pk_attest_count_code(ac_ctrl.self_test_seq)
        set ac_token_code to pk_attest_count_code(ac_ctrl.self_test_token)
        set ac_config_code to pk_attest_count_code(ac_ctrl.config)
        set ac_irq_code to pk_attest_bool_code(ac_ctrl.irq_enabled)
        set ac_keyboard_code to pk_attest_bool_code(ac_ctrl.keyboard_enabled)
        set ac_aux_code to pk_attest_bool_code(ac_ctrl.aux_enabled)
        set ac_tag to []
        set ac_active to no
        set ac_broken to yes
        if pk_controller_attest_clear_state_fields_ok(ac_ctrl) is yes then
            set ac_broken to no
        else
            if pk_controller_attest_fields_ok(ac_ctrl) is yes then
                set ac_active to yes
                set ac_broken to no
                set ac_tag to pk_deep_copy_shallow(ac_ctrl.attest_cap_tag)
            end
        end
        give back {active: ac_active, tag: ac_tag, broken: ac_broken, nonce: ac_ctrl.attest_nonce, ok_code: ac_ok_code, seq_code: ac_seq_code, token_code: ac_token_code, config_code: ac_config_code, irq_code: ac_irq_code, keyboard_code: ac_keyboard_code, aux_code: ac_aux_code}
    end
    to pk_controller_attest_capture_trusted(tc_ctrl)
        set tc_ok_code to pk_attest_bool_code(tc_ctrl.self_test_ok)
        set tc_seq_code to pk_attest_count_code(tc_ctrl.self_test_seq)
        set tc_token_code to pk_attest_count_code(tc_ctrl.self_test_token)
        set tc_config_code to pk_attest_count_code(tc_ctrl.config)
        set tc_irq_code to pk_attest_bool_code(tc_ctrl.irq_enabled)
        set tc_keyboard_code to pk_attest_bool_code(tc_ctrl.keyboard_enabled)
        set tc_aux_code to pk_attest_bool_code(tc_ctrl.aux_enabled)
        set tc_tag to []
        set tc_active to no
        set tc_broken to yes
        if pk_controller_attest_clear_state_fields_ok(tc_ctrl) is yes then
            set tc_broken to no
        else
            if tc_ctrl.bad_state is no and tc_ctrl.self_test_ok is yes then
                if pk_controller_attest_fields_ok(tc_ctrl) is yes then
                    set tc_active to yes
                    set tc_broken to no
                    set tc_tag to pk_deep_copy_shallow(tc_ctrl.attest_cap_tag)
                end
            end
        end
        give back {active: tc_active, tag: tc_tag, broken: tc_broken, nonce: tc_ctrl.attest_nonce, ok_code: tc_ok_code, seq_code: tc_seq_code, token_code: tc_token_code, config_code: tc_config_code, irq_code: tc_irq_code, keyboard_code: tc_keyboard_code, aux_code: tc_aux_code}
    end
    to pk_controller_attest_finish_trusted(af_ctrl, af_cap)
        if pk_controller_record_shape(af_ctrl) is no then
            if is_record(af_ctrl) is yes then
                give back pk_controller_detach(af_ctrl)
            end
            give back af_ctrl
        end
        set af_ctrl to pk_controller_detach(af_ctrl)
        if pk_controller_shape(af_ctrl) is yes then
            if pk_controller_attest_clear_state_fields_ok(af_ctrl) is yes then
                if pk_controller_attest_clear_cap_ok(af_cap, af_ctrl) is yes then
                    give back af_ctrl
                end
                set af_ctrl.bad_state to yes
                set af_ctrl.dropped to pk_sat_add(af_ctrl.dropped, 1)
                give back af_ctrl
            end
            if pk_controller_attest_fields_ok(af_ctrl) is yes then
                if pk_controller_attest_cap_matches_state(af_cap, af_ctrl) is yes then
                    give back af_ctrl
                end
                set af_ctrl to pk_clear_controller_attestation(af_ctrl)
                set af_ctrl.bad_state to yes
                set af_ctrl.dropped to pk_sat_add(af_ctrl.dropped, 1)
                give back af_ctrl
            end
        end
        set af_ctrl to pk_clear_controller_attestation(af_ctrl)
        set af_ctrl.bad_state to yes
        set af_ctrl.dropped to pk_sat_add(af_ctrl.dropped, 1)
        give back af_ctrl
    end
    to pk_controller_attest_finish(af_ctrl, af_cap)
        if pk_controller_record_shape(af_ctrl) is no then
            if is_record(af_ctrl) is yes then
                give back pk_controller_detach(af_ctrl)
            end
            give back af_ctrl
        end
        set af_ctrl to pk_controller_detach(af_ctrl)
        if pk_controller_shape(af_ctrl) is yes then
            if pk_controller_attest_clear_state_fields_ok(af_ctrl) is yes then
                if pk_controller_attest_clear_cap_ok(af_cap, af_ctrl) is yes then
                    give back af_ctrl
                end
                set af_ctrl.bad_state to yes
                set af_ctrl.dropped to pk_sat_add(af_ctrl.dropped, 1)
                give back af_ctrl
            end
            if pk_controller_attest_fields_ok(af_ctrl) is yes then
                if pk_controller_attest_cap_matches_state(af_cap, af_ctrl) is yes then
                    give back af_ctrl
                end
                set af_ctrl to pk_clear_controller_attestation(af_ctrl)
                set af_ctrl.bad_state to yes
                set af_ctrl.dropped to pk_sat_add(af_ctrl.dropped, 1)
                give back af_ctrl
            end
        end
        set af_ctrl to pk_clear_controller_attestation(af_ctrl)
        set af_ctrl.bad_state to yes
        set af_ctrl.dropped to pk_sat_add(af_ctrl.dropped, 1)
        give back af_ctrl
    end
    to pk_controller_attest_snapshot(at_ctrl)
        if pk_controller_record_shape(at_ctrl) is no then
            give back {ok: no, self_test_ok: no, seq: 0, token: 0, tag: [], nonce: "", cap_tag: [], seal: 0}
        end
        if pk_controller_attest_fields_only(at_ctrl) is no then
            give back {ok: no, self_test_ok: no, seq: 0, token: 0, tag: [], nonce: "", cap_tag: [], seal: 0}
        end
        give back {ok: yes, self_test_ok: at_ctrl.self_test_ok, seq: at_ctrl.self_test_seq, token: at_ctrl.self_test_token, tag: pk_deep_copy_shallow(at_ctrl.self_test_tag), nonce: at_ctrl.attest_nonce, cap_tag: pk_deep_copy_shallow(at_ctrl.attest_cap_tag), seal: at_ctrl.attest_seal}
    end
    to pk_controller_attest_preclear(pc_ctrl)
        if pk_controller_record_shape(pc_ctrl) is no then
            give back pc_ctrl
        end
        set pc_ctrl.self_test_ok to no
        set pc_ctrl.self_test_seq to 0
        set pc_ctrl.self_test_token to 0
        set pc_ctrl.self_test_tag to []
        set pc_ctrl.attest_cap_tag to []
        set pc_ctrl.attest_seal to 0
        set pc_ctrl.bad_state to no
        give back pc_ctrl
    end
    to pk_controller_attest_restore(ar_ctrl, ar_snap)
        if pk_controller_record_shape(ar_ctrl) is no then
            give back ar_ctrl
        end
        if is_record(ar_snap) is no then
            give back ar_ctrl
        end
        if ar_snap.ok is not yes then
            give back ar_ctrl
        end
        set ar_ctrl.self_test_ok to ar_snap.self_test_ok
        set ar_ctrl.self_test_seq to ar_snap.seq
        set ar_ctrl.self_test_token to ar_snap.token
        set ar_ctrl.self_test_tag to pk_deep_copy_shallow(ar_snap.tag)
        set ar_ctrl.attest_nonce to ar_snap.nonce
        set ar_ctrl.attest_cap_tag to pk_deep_copy_shallow(ar_snap.cap_tag)
        set ar_ctrl.attest_seal to ar_snap.seal
        set ar_ctrl.bad_state to no
        if pk_controller_attest_fields_ok(ar_ctrl) is yes then
            give back ar_ctrl
        end
        set ar_ctrl to pk_clear_controller_attestation(ar_ctrl)
        give back ar_ctrl
    end
    to pk_controller_attest_broken(bk_ctrl)
        set bk_cap to pk_controller_attest_capture(bk_ctrl)
        give back bk_cap.broken
    end
    to pk_controller_fast_ok(fc_ctrl)
        if pk_controller_schema_ok(fc_ctrl) is no then
            give back no
        end
        if pk_controller_config_consistent_fields(fc_ctrl) is no then
            give back no
        end
        if fc_ctrl.bad_state is not no then
            give back no
        end
        if pk_controller_attest_clear_state_fields_ok(fc_ctrl) is yes then
            give back yes
        end
        if pk_controller_attest_fields_only(fc_ctrl) is yes then
            give back yes
        end
        give back no
    end
    to pk_controller_desynced(ds_ctrl)
        if pk_controller_record_shape(ds_ctrl) is no then
            give back no
        end
        set ds_out_list to no
        if is_list(ds_ctrl.out) is yes then
            set ds_out_list to yes
        end
        set ds_out_ok to ds_out_list
        if ds_ctrl.out is nothing then
            set ds_out_ok to yes
        end
        set ds_flags_list to no
        if is_list(ds_ctrl.response_flags) is yes then
            set ds_flags_list to yes
        end
        set ds_flags_ok to ds_flags_list
        if ds_ctrl.response_flags is nothing then
            set ds_flags_ok to yes
        end
        if ds_out_ok is no or ds_flags_ok is no then
            give back yes
        end
        if ds_out_list is yes and ds_flags_list is yes then
            if length(ds_ctrl.out) is not length(ds_ctrl.response_flags) then
                give back yes
            end
            give back no
        end
        if ds_out_list is no and ds_flags_list is no then
            give back no
        end
        give back yes
    end

    to pk_clone_controller_stats(cc_ctrl)
        if pk_controller_record_shape(cc_ctrl) is no then
            give back cc_ctrl
        end
        set cc_fail to no
        set cc_out_c to pk_clone_value_bounded(cc_ctrl.out)
        set cc_out to []
        if cc_out_c.ok is yes then
            set cc_out to cc_out_c.value
        else
            set cc_fail to yes
        end
        set cc_flags_c to pk_clone_value_bounded(cc_ctrl.response_flags)
        set cc_flags to []
        if cc_flags_c.ok is yes then
            set cc_flags to cc_flags_c.value
        else
            set cc_fail to yes
        end
        set cc_tag_c to pk_clone_value_bounded(cc_ctrl.self_test_tag)
        set cc_tag to []
        if cc_tag_c.ok is yes then
            set cc_tag to cc_tag_c.value
        else
            set cc_fail to yes
        end
        set cc_cap_c to pk_clone_value_bounded(cc_ctrl.attest_cap_tag)
        set cc_cap to []
        if cc_cap_c.ok is yes then
            set cc_cap to cc_cap_c.value
        else
            set cc_fail to yes
        end
        set cc_bad to cc_ctrl.bad_state
        set cc_dropped to cc_ctrl.dropped
        set cc_overrun to cc_ctrl.overrun
        if cc_fail is yes then
            set cc_bad to yes
            set cc_dropped to pk_sat_add(cc_dropped, 1)
            set cc_overrun to yes
        end
        give back {kind: "i8042", config: cc_ctrl.config, out: cc_out, out_index: cc_ctrl.out_index, response_flags: cc_flags, pending: cc_ctrl.pending, command_count: cc_ctrl.command_count, data_writes: cc_ctrl.data_writes, commands: cc_ctrl.commands, reads: cc_ctrl.reads, writes: cc_ctrl.writes, irqs: cc_ctrl.irqs, dropped: cc_dropped, acks: cc_ctrl.acks, irq_level: cc_ctrl.irq_level, overrun: cc_overrun, bat_pending: cc_ctrl.bat_pending, irq_enabled: cc_ctrl.irq_enabled, keyboard_enabled: cc_ctrl.keyboard_enabled, aux_enabled: cc_ctrl.aux_enabled, self_test_ok: cc_ctrl.self_test_ok, last_command: cc_ctrl.last_command, last_was_command: cc_ctrl.last_was_command, inbuf: cc_ctrl.inbuf, self_test_seq: cc_ctrl.self_test_seq, self_test_token: cc_ctrl.self_test_token, self_test_tag: cc_tag, attest_nonce: cc_ctrl.attest_nonce, attest_cap_tag: cc_cap, attest_seal: cc_ctrl.attest_seal, bad_state: cc_bad, resyncs: cc_ctrl.resyncs}
    end
    to pk_controller_sane(cs_value)
        if pk_controller_fast_ok(cs_value) is yes then
            give back pk_controller_shallow_copy(cs_value)
        end
        if pk_controller_record_shape(cs_value) is no then
            set cs_fresh to controller_new()
            set cs_fresh.bad_state to yes
            give back cs_fresh
        end
        set cs_clone to pk_clone_value_bounded(cs_value)
        if cs_clone.ok is no then
            set cs_fail to controller_new()
            set cs_fail.bad_state to yes
            set cs_fail.dropped to pk_sat_add(cs_fail.dropped, 1)
            set cs_fail.overflow to pk_sat_add(cs_fail.overflow, 1)
            give back cs_fail
        end
        set cs_value to cs_clone.value
        set cs_pending_orig to cs_value.pending
        set cs_complete to pk_controller_complete(cs_value)
        set cs_missing to no
        if cs_complete is no then
            set cs_missing to yes
        end
        if cs_missing is no and pk_controller_attest_claimed(cs_value) is yes then
            if pk_controller_attest_fields_ok(cs_value) is no then
                set cs_legacy_partial to pk_controller_attest_legacy_partial(cs_value)
                set cs_value to pk_clear_controller_attestation(cs_value)
                if cs_legacy_partial is no then
                    set cs_value.bad_state to yes
                end
            end
        end
        set cs_attest_keep_ok to pk_controller_attest_clear_state_ok(cs_value)
        if pk_is_count(cs_value.config) is yes then
            set cs_value.config to cs_value.config - floor(cs_value.config / 256) * 256
        else
            if cs_complete is yes then
                set cs_missing to yes
            end
            set cs_value.config to 0
        end
        if is_text(cs_pending_orig) is no then
            if cs_complete is yes then
                set cs_missing to yes
                set cs_value.bad_state to yes
                set cs_value.dropped to pk_sat_add(cs_value.dropped, 1)
            end
        end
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
        set cs_was_desynced to pk_controller_desynced(cs_value)
        set cs_desync_pending to 0
        if cs_was_desynced is yes then
            if is_list(cs_value.out) is yes then
                set cs_desync_index to pk_clamped_index(cs_value.out_index, length(cs_value.out))
                set cs_desync_pending to length(cs_value.out) - cs_desync_index
            end
            if cs_value.bat_pending is yes then
                set cs_desync_pending to cs_desync_pending + 1
            end
        end
        set cs_value.out to pk_ensure_list(cs_value.out)
        set cs_value.response_flags to pk_ensure_list(cs_value.response_flags)
        if cs_was_desynced is yes then
            if cs_desync_pending < 0 then
                set cs_desync_pending to 0
            end
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_desync_pending)
            set cs_value.overrun to yes
            set cs_value.out to []
            set cs_value.response_flags to []
            set cs_value.out_index to 0
            set cs_value.bat_pending to no
            set cs_value.pending to ""
            set cs_value.inbuf to 0
            set cs_value.last_was_command to no
        end
        set cs_flags_aligned to no
        if length(cs_value.out) is length(cs_value.response_flags) then
            set cs_flags_aligned to yes
        end
        if cs_flags_aligned is no then
            set cs_desync_pending2 to length(cs_value.out)
            if length(cs_value.response_flags) > cs_desync_pending2 then
                set cs_desync_pending2 to length(cs_value.response_flags)
            end
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_desync_pending2)
            set cs_value.overrun to yes
            set cs_value.out to []
            set cs_value.response_flags to []
            set cs_value.out_index to 0
            set cs_value.bat_pending to no
            set cs_value.pending to ""
            set cs_value.inbuf to 0
            set cs_value.last_was_command to no
            set cs_flags_aligned to yes
        end
        if length(cs_value.out) > PS2_SCAN_CAP then
            set cs_out_scan_excess to length(cs_value.out) - PS2_SCAN_CAP
            set cs_value.out to pk_head_list(cs_value.out, PS2_SCAN_CAP)
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_out_scan_excess)
            set cs_value.overrun to yes
        end
        if length(cs_value.response_flags) > PS2_SCAN_CAP then
            set cs_value.response_flags to pk_head_list(cs_value.response_flags, PS2_SCAN_CAP)
        end
        set cs_raw_index to cs_value.out_index
        set cs_index_oob to no
        if is_number(cs_raw_index) is yes then
            if pk_is_nan(cs_raw_index) is no then
                if cs_raw_index > length(cs_value.out) then
                    set cs_index_oob to yes
                end
            end
        end
        set cs_flag_bad_count to 0
        set cs_flag_check_i to 0
        while cs_flag_check_i < length(cs_value.response_flags)
            if pk_is_bool(cs_value.response_flags[cs_flag_check_i]) is no then
                set cs_flag_bad_count to cs_flag_bad_count + 1
            end
            set cs_flag_check_i to cs_flag_check_i + 1
        end
        if cs_flag_bad_count > 0 then
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_flag_bad_count)
            set cs_value.overrun to yes
            set cs_value.bad_state to yes
        end
        set cs_value.response_flags to pk_response_flags_sane(cs_value.response_flags)
        if cs_flags_aligned is yes and length(cs_value.response_flags) is not length(cs_value.out) then
            set cs_desync_pending3 to length(cs_value.out)
            if length(cs_value.response_flags) > cs_desync_pending3 then
                set cs_desync_pending3 to length(cs_value.response_flags)
            end
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_desync_pending3)
            set cs_value.overrun to yes
            set cs_value.out to []
            set cs_value.response_flags to []
            set cs_value.out_index to 0
            set cs_value.bat_pending to no
            set cs_value.pending to ""
            set cs_value.inbuf to 0
            set cs_value.last_was_command to no
            set cs_flags_aligned to no
        end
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
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_out_bad)
            set cs_value.overrun to yes
        end
        set cs_value.out to cs_out_fixed
        if cs_flags_aligned is yes then
            set cs_value.response_flags to cs_flags_fixed
        end
        set cs_value.out_index to pk_clamped_index(cs_value.out_index, length(cs_value.out))
        if cs_index_oob is yes and cs_value.out_index > 0 then
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_value.out_index)
            set cs_value.overrun to yes
        end
        if length(cs_value.out) is length(cs_value.response_flags) and cs_value.out_index > 0 then
            set cs_value.out to pk_tail_list(cs_value.out, cs_value.out_index)
            set cs_value.response_flags to pk_tail_list(cs_value.response_flags, cs_value.out_index)
            set cs_value.out_index to 0
        end
        if length(cs_value.out) > PS2_OUT_CAP then
            set cs_out_excess to length(cs_value.out) - PS2_OUT_CAP
            set cs_value.out to pk_head_list(cs_value.out, PS2_OUT_CAP)
            set cs_value.dropped to pk_sat_add(cs_value.dropped, cs_out_excess)
            set cs_value.overrun to yes
            set cs_value.out_index to pk_clamped_index(cs_value.out_index, length(cs_value.out))
        end
        if length(cs_value.response_flags) > PS2_OUT_CAP then
            set cs_value.response_flags to pk_head_list(cs_value.response_flags, PS2_OUT_CAP)
        end
        set cs_bad_flags to no
        if pk_is_bool(cs_value.overrun) is no then
            set cs_value.overrun to no
            set cs_bad_flags to yes
        end
        if pk_is_bool(cs_value.bat_pending) is no then
            set cs_value.bat_pending to no
            set cs_bad_flags to yes
        end
        if pk_is_bool(cs_value.irq_enabled) is no then
            set cs_value.irq_enabled to no
            set cs_bad_flags to yes
        end
        if pk_is_bool(cs_value.keyboard_enabled) is no then
            set cs_value.keyboard_enabled to no
            set cs_bad_flags to yes
        end
        if pk_is_bool(cs_value.aux_enabled) is no then
            set cs_value.aux_enabled to no
            set cs_bad_flags to yes
        end
        if pk_is_bool(cs_value.self_test_ok) is no then
            set cs_value.self_test_ok to no
            set cs_bad_flags to yes
        end
        if pk_is_bool(cs_value.last_was_command) is no then
            set cs_value.last_was_command to no
            set cs_bad_flags to yes
        end
        if pk_is_bool(cs_value.bad_state) is no then
            if cs_value.bad_state is nothing then
                set cs_value.bad_state to no
            else
                set cs_value.bad_state to yes
                set cs_bad_flags to yes
            end
        end
        if cs_bad_flags is yes then
            set cs_value.bad_state to yes
        end
        set cs_value.inbuf to pk_ensure_count(cs_value.inbuf)
        set cs_value.self_test_seq to pk_ensure_count(cs_value.self_test_seq)
        set cs_value.self_test_token to pk_ensure_count(cs_value.self_test_token)
        if pk_attest_nonce_valid(cs_value.attest_nonce) is no then
            set cs_value.attest_nonce to pk_attest_nonce_new()
            set cs_value.bad_state to yes
            set cs_value.self_test_ok to no
            set cs_value.self_test_seq to 0
            set cs_value.self_test_token to 0
            set cs_value.self_test_tag to []
        end
        if pk_attest_tag_shape_ok(cs_value.self_test_tag) is no then
            set cs_value.self_test_tag to []
            set cs_value.bad_state to yes
            set cs_value.self_test_ok to no
            set cs_value.self_test_seq to 0
            set cs_value.self_test_token to 0
        end
        set cs_value.resyncs to pk_ensure_count(cs_value.resyncs)
        if cs_value.irq_enabled is yes then
            set cs_value.config to pk_set_bit(cs_value.config, 0, 1)
        else
            set cs_value.config to pk_set_bit(cs_value.config, 0, 0)
        end
        if cs_value.keyboard_enabled is yes then
            set cs_value.config to pk_set_bit(cs_value.config, 4, 0)
        else
            set cs_value.config to pk_set_bit(cs_value.config, 4, 1)
        end
        if cs_value.aux_enabled is no then
            if pk_bit_value(cs_value.config, 1) is 1 and pk_bit_value(cs_value.config, 2) is 0 then
                set cs_value.aux_enabled to yes
            end
        end
        if cs_value.aux_enabled is yes then
            set cs_value.config to pk_set_bit(cs_value.config, 1, 1)
            set cs_value.config to pk_set_bit(cs_value.config, 2, 0)
        else
            set cs_value.config to pk_set_bit(cs_value.config, 1, 0)
        end
        if cs_value.pending is not "" and cs_value.pending is not "write_config" and cs_value.pending is not "write_kbd_out" and cs_value.pending is not "write_aux_out" and cs_value.pending is not "set_leds" then
            set cs_value.pending to ""
            set cs_value.dropped to pk_sat_add(cs_value.dropped, 1)
        end
        if cs_value.pending is "" then
            set cs_value.inbuf to 0
        else
            set cs_value.inbuf to 1
        end
        if cs_missing is yes then
            set cs_value.bad_state to yes
        end
        if pk_controller_attest_fields_ok(cs_value) is no then
            if cs_missing is yes or cs_attest_keep_ok is no then
                set cs_value to pk_clear_controller_attestation(cs_value)
            end
        end
        if pk_is_count(cs_value.attest_seal) is no then
            set cs_value.attest_seal to 0
        end
        if is_list(cs_value.attest_cap_tag) is no then
            set cs_value.attest_cap_tag to []
        end
        if pk_controller_attest_fields_ok(cs_value) is yes then
            if pk_controller_attest_seal_ok(cs_value) is no then
                set cs_value to pk_controller_attest_set_cache(cs_value)
            end
        end
        give back cs_value
    end
    to pk_ensure_controller(ec_value)
        if pk_controller_fast_ok(ec_value) is yes then
            give back pk_controller_shallow_copy(ec_value)
        end
        give back pk_controller_sane(ec_value)
    end
    to keyboard_attestation_mode()
        give back PS2_ATTEST_MODE
    end
    to pk_controller_attested(pa_ctrl)
        set pa_ctrl to pk_ensure_controller(pa_ctrl)
        if pk_controller_attest_fields_ok(pa_ctrl) is no then
            give back no
        end
        give back yes
    end
    to controller_resync(cr_ctrl)
        set cr_ctrl to pk_ensure_controller(cr_ctrl)
        set cr_cap to pk_controller_attest_capture_trusted(cr_ctrl)
        if cr_cap.broken is yes then
            set cr_ctrl to pk_controller_sane(cr_ctrl)
            set cr_cap to pk_controller_attest_capture_trusted(cr_ctrl)
        end
        set cr_ctrl.out to []
        set cr_ctrl.response_flags to []
        set cr_ctrl.out_index to 0
        set cr_ctrl.bat_pending to no
        set cr_ctrl.overrun to no
        set cr_ctrl.pending to ""
        set cr_ctrl.inbuf to 0
        set cr_ctrl.last_was_command to no
        set cr_ctrl.irq_level to 0
        set cr_ctrl.resyncs to pk_sat_add(cr_ctrl.resyncs, 1)
        set cr_ctrl to pk_controller_attest_finish_trusted(cr_ctrl, cr_cap)
        give back cr_ctrl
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
        set c3_out to pk_ensure_list(c3_ctrl.out)
        set c3_index to pk_clamped_index(c3_ctrl.out_index, length(c3_out))
        if c3_index < length(c3_out) then
            set c3_status to c3_status + PS2_STATUS_OBF
        end
        if c3_ctrl.overrun is yes then
            set c3_status to c3_status + PS2_STATUS_OVERRUN
        end
        if c3_ctrl.inbuf > 0 then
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
        set c4_pre_desync to pk_controller_desynced(c4_ctrl)
        set c4_ctrl to pk_ensure_controller(c4_ctrl)
        if pk_controller_attest_broken(c4_ctrl) is yes then
            set c4_ctrl to pk_controller_sane(c4_ctrl)
        end
        if c4_pre_desync is yes or c4_ctrl.bad_state is yes then
            set c4_ctrl.reads to pk_sat_add(c4_ctrl.reads, 1)
            give back {ok: no, controller: c4_ctrl, value: 0, reason: "bad_controller_state"}
        end
        set c4_status to controller_status(c4_ctrl)
        set c4_ctrl.reads to pk_sat_add(c4_ctrl.reads, 1)
        give back {ok: yes, controller: c4_ctrl, value: c4_status, reason: "ok"}
    end
    to pk_controller_irq_line_trusted(i8_ctrl)
        if i8_ctrl.bad_state is yes then
            give back 0
        end
        if i8_ctrl.irq_enabled is no then
            give back 0
        end
        if i8_ctrl.keyboard_enabled is no then
            give back 0
        end
        set i8_out to pk_ensure_list(i8_ctrl.out)
        set i8_index to pk_clamped_index(i8_ctrl.out_index, length(i8_out))
        if i8_index < length(i8_out) then
            give back 1
        end
        if i8_ctrl.bat_pending is yes then
            give back 1
        end
        give back 0
    end
    to controller_irq_line(c8_ctrl)
        set c8_ctrl to pk_ensure_controller(c8_ctrl)
        give back pk_controller_irq_line_trusted(c8_ctrl)
    end
    to pk_controller_note_irq_trusted(n8_ctrl)
        set n8_line to pk_controller_irq_line_trusted(n8_ctrl)
        if n8_line is 1 and n8_ctrl.irq_level is 0 then
            set n8_ctrl.irqs to pk_sat_add(n8_ctrl.irqs, 1)
        end
        set n8_ctrl.irq_level to n8_line
        give back n8_ctrl
    end
    to controller_note_irq(c5a_ctrl)
        set c5a_ctrl to pk_ensure_controller(c5a_ctrl)
        give back pk_controller_note_irq_trusted(c5a_ctrl)
    end
    to controller_try_push_marked(c5_ctrl, c5_value, c5_response)
        set c5_pre_desync to pk_controller_desynced(c5_ctrl)
        set c5_ctrl to pk_ensure_controller(c5_ctrl)
        set c5_cap to pk_controller_attest_capture_trusted(c5_ctrl)
        if c5_cap.broken is yes then
            set c5_ctrl to pk_controller_sane(c5_ctrl)
        end
        if c5_pre_desync is yes or c5_ctrl.bad_state is yes then
            set c5_ctrl.dropped to pk_sat_add(c5_ctrl.dropped, 1)
            set c5_ctrl.overrun to yes
            set c5_ctrl to pk_controller_attest_finish_trusted(c5_ctrl, c5_cap)
            set c5_ctrl to pk_controller_note_irq_trusted(c5_ctrl)
            give back {ok: no, controller: c5_ctrl, value: 0, reason: "bad_controller_state"}
        end
        if pk_is_byte(c5_value) is no then
            set c5_ctrl.dropped to pk_sat_add(c5_ctrl.dropped, 1)
            give back {ok: no, controller: c5_ctrl, value: 0, reason: "bad_byte"}
        end
        set c5_ctrl.out to pk_ensure_list(c5_ctrl.out)
        set c5_ctrl.response_flags to pk_ensure_list(c5_ctrl.response_flags)
        set c5_index to pk_clamped_index(c5_ctrl.out_index, length(c5_ctrl.out))
        if c5_index > 0 then
            set c5_ctrl.out to pk_tail_list(c5_ctrl.out, c5_index)
            set c5_ctrl.response_flags to pk_tail_list(c5_ctrl.response_flags, c5_index)
            set c5_index to 0
        end
        set c5_ctrl.out_index to c5_index
        if length(c5_ctrl.out) >= PS2_OUT_CAP then
            set c5_ctrl.overrun to yes
            set c5_ctrl.dropped to pk_sat_add(c5_ctrl.dropped, 1)
            set c5_ctrl to pk_controller_attest_finish_trusted(c5_ctrl, c5_cap)
            set c5_ctrl to pk_controller_note_irq_trusted(c5_ctrl)
            give back {ok: no, controller: c5_ctrl, value: 0, reason: "overrun"}
        end
        set c5_ctrl.out to push(c5_ctrl.out, floor(c5_value))
        set c5_ctrl.response_flags to push(c5_ctrl.response_flags, pk_fail_closed_flag(c5_response))
        set c5_ctrl to pk_controller_attest_finish_trusted(c5_ctrl, c5_cap)
        set c5_ctrl to pk_controller_note_irq_trusted(c5_ctrl)
        give back {ok: yes, controller: c5_ctrl, value: floor(c5_value), reason: "ok"}
    end
    to controller_try_push_output(c5_ctrl, c5_value)
        if pk_controller_desynced(c5_ctrl) is yes then
            give back controller_try_push_marked(c5_ctrl, c5_value, no)
        end
        set c5_ctrl to pk_ensure_controller(c5_ctrl)
        if c5_ctrl.keyboard_enabled is no then
            if pk_is_byte(c5_value) is yes then
                set c5_ctrl.dropped to pk_sat_add(c5_ctrl.dropped, 1)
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
        set c6_pre_desync to pk_controller_desynced(c6_ctrl)
        set c6_ctrl to pk_ensure_controller(c6_ctrl)
        set c6_cap to pk_controller_attest_capture_trusted(c6_ctrl)
        if c6_cap.broken is yes then
            set c6_ctrl to pk_controller_sane(c6_ctrl)
        end
        set c6_ctrl.out to pk_ensure_list(c6_ctrl.out)
        if is_list(c6_ctrl.response_flags) is no then
            set c6_ctrl.response_flags to []
        end
        set c6_ctrl.response_flags to pk_response_flags_sane(c6_ctrl.response_flags)
        set c6_index to pk_clamped_index(c6_ctrl.out_index, length(c6_ctrl.out))
        set c6_ctrl.out_index to c6_index
        if c6_pre_desync is yes or c6_ctrl.bad_state is yes then
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
            set c6_ctrl.bat_pending to no
            set c6_ctrl.pending to ""
            set c6_ctrl.inbuf to 0
            set c6_ctrl.last_was_command to no
            set c6_ctrl.reads to pk_sat_add(c6_ctrl.reads, 1)
            set c6_ctrl to pk_controller_attest_finish_trusted(c6_ctrl, c6_cap)
            set c6_ctrl to pk_controller_note_irq_trusted(c6_ctrl)
            give back {ok: no, controller: c6_ctrl, value: 0, reason: "bad_controller_state", response: no}
        end
        if length(c6_ctrl.response_flags) is not length(c6_ctrl.out) then
            set c6_desync_dropped to length(c6_ctrl.out) - c6_index
            if c6_desync_dropped < 0 then
                set c6_desync_dropped to 0
            end
            set c6_ctrl.dropped to pk_sat_add(c6_ctrl.dropped, c6_desync_dropped)
            if c6_desync_dropped > 0 then
                set c6_ctrl.overrun to yes
            end
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
            set c6_ctrl.bat_pending to no
            set c6_ctrl.pending to ""
            set c6_ctrl.inbuf to 0
            set c6_ctrl.last_was_command to no
            set c6_ctrl.reads to pk_sat_add(c6_ctrl.reads, 1)
            set c6_ctrl to pk_controller_attest_finish_trusted(c6_ctrl, c6_cap)
            set c6_ctrl to pk_controller_note_irq_trusted(c6_ctrl)
            give back {ok: no, controller: c6_ctrl, value: 0, reason: "bad_controller_state", response: no}
        end
        if c6_index >= length(c6_ctrl.out) then
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
            if c6_ctrl.bat_pending is yes then
                set c6_ctrl.bat_pending to no
                if c6_ctrl.overrun is yes then
                    set c6_ctrl.dropped to pk_sat_add(c6_ctrl.dropped, 1)
                end
                set c6_ctrl.overrun to no
                set c6_ctrl.reads to pk_sat_add(c6_ctrl.reads, 1)
                set c6_ctrl to pk_controller_attest_finish_trusted(c6_ctrl, c6_cap)
                set c6_ctrl to pk_controller_note_irq_trusted(c6_ctrl)
                give back {ok: yes, controller: c6_ctrl, value: PS2_BAT, reason: "bat", response: yes}
            end
            set c6_ctrl to pk_controller_attest_finish_trusted(c6_ctrl, c6_cap)
            set c6_ctrl to pk_controller_note_irq_trusted(c6_ctrl)
            set c6_ctrl.reads to pk_sat_add(c6_ctrl.reads, 1)
            give back {ok: no, controller: c6_ctrl, value: 0, reason: "empty", response: no}
        end
        set c6_response to no
        if c6_index < length(c6_ctrl.response_flags) then
            set c6_response to pk_fail_closed_flag(c6_ctrl.response_flags[c6_index])
        end
        set c6_value to c6_ctrl.out[c6_index]
        set c6_ctrl.out_index to c6_index + 1
        set c6_ctrl.reads to pk_sat_add(c6_ctrl.reads, 1)
        set c6_ctrl.overrun to no
        if c6_ctrl.out_index >= length(c6_ctrl.out) then
            set c6_ctrl.out to []
            set c6_ctrl.response_flags to []
            set c6_ctrl.out_index to 0
        end
        if c6_ctrl.bat_pending is yes then
            set c6_ctrl.bat_pending to no
            set c6_ctrl to pk_controller_attest_finish_trusted(c6_ctrl, c6_cap)
            set c6_bat to controller_try_push_response(c6_ctrl, PS2_BAT)
            set c6_ctrl to c6_bat.controller
        else
            set c6_ctrl to pk_controller_attest_finish_trusted(c6_ctrl, c6_cap)
        end
        set c6_ctrl to pk_controller_note_irq_trusted(c6_ctrl)
        give back {ok: yes, controller: c6_ctrl, value: c6_value, reason: "ok", response: c6_response}
    end
    to controller_read(c7_ctrl)
        give back controller_read_data(c7_ctrl)
    end
    to controller_command(c9_ctrl, c9_command)
        set c9_pre_desync to pk_controller_desynced(c9_ctrl)
        set c9_ctrl to pk_ensure_controller(c9_ctrl)
        set c9_cap to pk_controller_attest_capture_trusted(c9_ctrl)
        if c9_cap.broken is yes then
            set c9_ctrl to pk_controller_sane(c9_ctrl)
        end
        if c9_pre_desync is yes or c9_ctrl.bad_state is yes then
            set c9_ctrl.dropped to pk_sat_add(c9_ctrl.dropped, 1)
            set c9_ctrl.overrun to yes
            set c9_ctrl to pk_controller_attest_finish_trusted(c9_ctrl, c9_cap)
            set c9_ctrl to pk_controller_note_irq_trusted(c9_ctrl)
            give back {ok: no, controller: c9_ctrl, response: -1, reason: "bad_controller_state"}
        end
        if pk_is_byte(c9_command) is no then
            set c9_ctrl.dropped to pk_sat_add(c9_ctrl.dropped, 1)
            give back {ok: no, controller: c9_ctrl, response: -1, reason: "bad_command"}
        end
        if c9_ctrl.pending is not "" then
            set c9_ctrl.dropped to pk_sat_add(c9_ctrl.dropped, 1)
            give back {ok: no, controller: c9_ctrl, response: -1, reason: "command_pending"}
        end
        set c9_cmd to floor(c9_command)
        set c9_prev_commands to c9_ctrl.commands
        set c9_prev_last to c9_ctrl.last_command
        set c9_prev_was to c9_ctrl.last_was_command
        set c9_ctrl.commands to pk_sat_add(c9_ctrl.commands, 1)
        set c9_ctrl.last_command to c9_cmd
        set c9_ctrl.last_was_command to yes
        if c9_cmd is PS2_CMD_READ_CONFIG then
            set c9_push to controller_try_push_response(c9_ctrl, c9_ctrl.config)
            set c9_ctrl to c9_push.controller
            if c9_push.ok is no then
                set c9_ctrl.commands to c9_prev_commands
                set c9_ctrl.last_command to c9_prev_last
                set c9_ctrl.last_was_command to c9_prev_was
                give back {ok: no, controller: c9_ctrl, response: c9_ctrl.config, reason: c9_push.reason}
            end
            give back {ok: yes, controller: c9_ctrl, response: c9_ctrl.config, reason: "read_config"}
        end
        if c9_cmd is PS2_CMD_WRITE_CONFIG then
            set c9_pcap to pk_controller_attest_capture_trusted(c9_ctrl)
            set c9_ctrl.pending to "write_config"
            set c9_ctrl.inbuf to 1
            set c9_ctrl to pk_controller_attest_finish_trusted(c9_ctrl, c9_pcap)
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "pending_config"}
        end
        if c9_cmd is PS2_CMD_SELF_TEST then
            set c9_prev_out to pk_deep_copy_shallow(c9_ctrl.out)
            set c9_prev_flags to pk_deep_copy_shallow(c9_ctrl.response_flags)
            set c9_prev_index to c9_ctrl.out_index
            set c9_next_seq to pk_sat_add(c9_ctrl.self_test_seq, 1)
            set c9_tag to []
            set c9_token to 0
            if pk_attest_nonce_valid(c9_ctrl.attest_nonce) is yes then
                if pk_is_count(c9_next_seq) is yes then
                    if c9_next_seq >= 1 and c9_next_seq <= PS2_CHECKSUM_MSG_CAP then
                        set c9_tag to pk_attest_state_tag(c9_ctrl.attest_nonce, c9_next_seq, c9_ctrl.config, c9_ctrl.irq_enabled, c9_ctrl.keyboard_enabled, c9_ctrl.aux_enabled)
                        if length(c9_tag) is 32 then
                            set c9_token to pk_mac_count(c9_tag)
                        else
                            set c9_tag to []
                        end
                    end
                end
            end
            if length(c9_tag) is not 32 or c9_token < 1 then
                set c9_ctrl to pk_clear_controller_attestation(c9_ctrl)
                set c9_ctrl.commands to c9_prev_commands
                set c9_ctrl.last_command to c9_prev_last
                set c9_ctrl.last_was_command to c9_prev_was
                give back {ok: no, controller: c9_ctrl, response: PS2_SELFTEST_OK, reason: "self_test"}
            end
            set c9_ctrl.self_test_ok to yes
            set c9_ctrl.self_test_seq to c9_next_seq
            set c9_ctrl.self_test_token to c9_token
            set c9_ctrl.self_test_tag to c9_tag
            set c9_ctrl to pk_controller_attest_set_cache(c9_ctrl)
            if pk_controller_attest_fields_ok(c9_ctrl) is no then
                set c9_ctrl to pk_clear_controller_attestation(c9_ctrl)
                set c9_ctrl.commands to c9_prev_commands
                set c9_ctrl.last_command to c9_prev_last
                set c9_ctrl.last_was_command to c9_prev_was
                give back {ok: no, controller: c9_ctrl, response: PS2_SELFTEST_OK, reason: "self_test"}
            end
            set c9_push to controller_try_push_response(c9_ctrl, PS2_SELFTEST_OK)
            if c9_push.ok is no then
                set c9_ctrl to c9_push.controller
                set c9_ctrl.out to c9_prev_out
                set c9_ctrl.response_flags to c9_prev_flags
                set c9_ctrl.out_index to c9_prev_index
                set c9_ctrl to pk_clear_controller_attestation(c9_ctrl)
                set c9_ctrl.commands to c9_prev_commands
                set c9_ctrl.last_command to c9_prev_last
                set c9_ctrl.last_was_command to c9_prev_was
                give back {ok: no, controller: c9_ctrl, response: PS2_SELFTEST_OK, reason: c9_push.reason}
            end
            set c9_ctrl to c9_push.controller
            give back {ok: yes, controller: c9_ctrl, response: PS2_SELFTEST_OK, reason: "self_test"}
        end
        if c9_cmd is PS2_CMD_IFACE_TEST then
            set c9_push to controller_try_push_response(c9_ctrl, PS2_IFACE_OK)
            set c9_ctrl to c9_push.controller
            if c9_push.ok is no then
                set c9_ctrl.commands to c9_prev_commands
                set c9_ctrl.last_command to c9_prev_last
                set c9_ctrl.last_was_command to c9_prev_was
                give back {ok: no, controller: c9_ctrl, response: PS2_IFACE_OK, reason: c9_push.reason}
            end
            give back {ok: yes, controller: c9_ctrl, response: PS2_IFACE_OK, reason: "iface_test"}
        end
        if c9_cmd is PS2_CMD_DISABLE_KBD then
            set c9_ctrl.keyboard_enabled to no
            set c9_ctrl.config to pk_set_bit(c9_ctrl.config, 4, 1)
            set c9_ctrl to pk_controller_attest_rebind(c9_ctrl)
            set c9_pcap to pk_controller_attest_capture_trusted(c9_ctrl)
            set c9_ctrl to pk_controller_attest_finish_trusted(c9_ctrl, c9_pcap)
            set c9_ctrl to pk_controller_note_irq_trusted(c9_ctrl)
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "keyboard_disabled"}
        end
        if c9_cmd is PS2_CMD_ENABLE_KBD then
            set c9_ctrl.keyboard_enabled to yes
            set c9_ctrl.config to pk_set_bit(c9_ctrl.config, 4, 0)
            set c9_ctrl to pk_controller_attest_rebind(c9_ctrl)
            set c9_pcap to pk_controller_attest_capture_trusted(c9_ctrl)
            set c9_ctrl to pk_controller_attest_finish_trusted(c9_ctrl, c9_pcap)
            set c9_ctrl to pk_controller_note_irq_trusted(c9_ctrl)
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "keyboard_enabled"}
        end
        if c9_cmd is PS2_CMD_WRITE_KBD_OUT then
            set c9_pcap to pk_controller_attest_capture_trusted(c9_ctrl)
            set c9_ctrl.pending to "write_kbd_out"
            set c9_ctrl.inbuf to 1
            set c9_ctrl to pk_controller_attest_finish_trusted(c9_ctrl, c9_pcap)
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "pending_kbd_out"}
        end
        if c9_cmd is PS2_CMD_WRITE_AUX_OUT then
            set c9_pcap to pk_controller_attest_capture_trusted(c9_ctrl)
            set c9_ctrl.pending to "write_aux_out"
            set c9_ctrl.inbuf to 1
            set c9_ctrl to pk_controller_attest_finish_trusted(c9_ctrl, c9_pcap)
            give back {ok: yes, controller: c9_ctrl, response: -1, reason: "pending_aux_out"}
        end
        if c9_cmd is PS2_CMD_WRITE_KBD_IN then
            set c9_ctrl.dropped to pk_sat_add(c9_ctrl.dropped, 1)
            set c9_ctrl.commands to c9_prev_commands
            set c9_ctrl.last_command to c9_prev_last
            set c9_ctrl.last_was_command to c9_prev_was
            give back {ok: no, controller: c9_ctrl, response: -1, reason: "unsupported_command"}
        end
        if c9_cmd is PS2_CMD_RESET then
            set c9_out_list to pk_ensure_list(c9_ctrl.out)
            set c9_out_index to pk_clamped_index(c9_ctrl.out_index, length(c9_out_list))
            set c9_unread to length(c9_out_list) - c9_out_index
            if c9_unread < 0 then
                set c9_unread to 0
            end
            if c9_unread > 0 then
                set c9_ctrl.dropped to pk_sat_add(c9_ctrl.dropped, c9_unread)
            end
            set c9_ctrl.out to []
            set c9_ctrl.response_flags to []
            set c9_ctrl.out_index to 0
            set c9_ctrl.overrun to yes
            if c9_unread is 0 then
                set c9_ctrl.overrun to no
            end
            set c9_ctrl.config to 0
            set c9_ctrl.pending to ""
            set c9_ctrl.inbuf to 0
            set c9_ctrl.irq_enabled to no
            set c9_ctrl.irq_level to 0
            set c9_ctrl.keyboard_enabled to yes
            set c9_ctrl.aux_enabled to no
            set c9_ctrl to pk_clear_controller_attestation(c9_ctrl)
            set c9_ctrl.bat_pending to yes
            set c9_push to controller_try_push_response(c9_ctrl, PS2_ACK)
            set c9_ctrl to c9_push.controller
            if c9_push.ok is no then
                set c9_ctrl.commands to c9_prev_commands
                set c9_ctrl.last_command to c9_prev_last
                set c9_ctrl.last_was_command to c9_prev_was
                give back {ok: no, controller: c9_ctrl, response: PS2_ACK, reason: c9_push.reason}
            end
            give back {ok: yes, controller: c9_ctrl, response: PS2_ACK, reason: "reset"}
        end
        set c9_ctrl.dropped to pk_sat_add(c9_ctrl.dropped, 1)
        set c9_ctrl.commands to c9_prev_commands
        set c9_ctrl.last_command to c9_prev_last
        set c9_ctrl.last_was_command to c9_prev_was
        give back {ok: no, controller: c9_ctrl, response: -1, reason: "bad_command"}
    end
    to controller_write_data(c10_ctrl, c10_value)
        set c10_pre_desync to pk_controller_desynced(c10_ctrl)
        set c10_ctrl to pk_ensure_controller(c10_ctrl)
        set c10_cap0 to pk_controller_attest_capture_trusted(c10_ctrl)
        if c10_cap0.broken is yes then
            set c10_ctrl to pk_controller_sane(c10_ctrl)
        end
        if c10_pre_desync is yes or c10_ctrl.bad_state is yes then
            set c10_ctrl.dropped to pk_sat_add(c10_ctrl.dropped, 1)
            set c10_ctrl.overrun to yes
            set c10_ctrl to pk_controller_attest_finish_trusted(c10_ctrl, c10_cap0)
            set c10_ctrl to pk_controller_note_irq_trusted(c10_ctrl)
            give back {ok: no, controller: c10_ctrl, value: 0, reason: "bad_controller_state"}
        end
        if pk_is_byte(c10_value) is no then
            set c10_ctrl.dropped to pk_sat_add(c10_ctrl.dropped, 1)
            give back {ok: no, controller: c10_ctrl, value: 0, reason: "bad_byte"}
        end
        set c10_byte to floor(c10_value)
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
            set c10_ctrl.aux_enabled to no
            if pk_bit_value(c10_byte, 1) is 1 and pk_bit_value(c10_byte, 2) is 0 then
                set c10_ctrl.aux_enabled to yes
            end
            set c10_ctrl.pending to ""
            set c10_ctrl.inbuf to 0
            set c10_ctrl.writes to pk_sat_add(c10_ctrl.writes, 1)
            set c10_ctrl.data_writes to pk_sat_add(c10_ctrl.data_writes, 1)
            set c10_ctrl.acks to pk_sat_add(c10_ctrl.acks, 1)
            set c10_ctrl to pk_controller_attest_rebind(c10_ctrl)
            set c10_pcap to pk_controller_attest_capture_trusted(c10_ctrl)
            set c10_ctrl to pk_controller_attest_finish_trusted(c10_ctrl, c10_pcap)
            set c10_ctrl to pk_controller_note_irq_trusted(c10_ctrl)
            give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "write_config"}
        end
        if c10_ctrl.pending is "write_kbd_out" then
            set c10_push to controller_try_push_output(c10_ctrl, c10_byte)
            set c10_ctrl to c10_push.controller
            set c10_pcap to pk_controller_attest_capture_trusted(c10_ctrl)
            set c10_ctrl.pending to ""
            set c10_ctrl.inbuf to 0
            set c10_ctrl to pk_controller_attest_finish_trusted(c10_ctrl, c10_pcap)
            if c10_push.ok is no then
                give back {ok: no, controller: c10_ctrl, value: c10_byte, reason: c10_push.reason}
            end
            set c10_ctrl.writes to pk_sat_add(c10_ctrl.writes, 1)
            set c10_ctrl.data_writes to pk_sat_add(c10_ctrl.data_writes, 1)
            set c10_ctrl.acks to pk_sat_add(c10_ctrl.acks, 1)
            give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "write_kbd_out"}
        end
        if c10_ctrl.pending is "write_aux_out" then
            set c10_pcap to pk_controller_attest_capture_trusted(c10_ctrl)
            set c10_ctrl.pending to ""
            set c10_ctrl.inbuf to 0
            set c10_ctrl to pk_controller_attest_finish_trusted(c10_ctrl, c10_pcap)
            if c10_ctrl.aux_enabled is no then
                set c10_ctrl.dropped to pk_sat_add(c10_ctrl.dropped, 1)
                give back {ok: no, controller: c10_ctrl, value: c10_byte, reason: "aux_disabled"}
            end
            set c10_ctrl.writes to pk_sat_add(c10_ctrl.writes, 1)
            set c10_ctrl.data_writes to pk_sat_add(c10_ctrl.data_writes, 1)
            set c10_ctrl.acks to pk_sat_add(c10_ctrl.acks, 1)
            give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "write_aux_out"}
        end
        if c10_ctrl.pending is "set_leds" then
            set c10_pcap to pk_controller_attest_capture_trusted(c10_ctrl)
            set c10_ctrl.pending to ""
            set c10_ctrl.inbuf to 0
            set c10_ctrl to pk_controller_attest_finish_trusted(c10_ctrl, c10_pcap)
            if c10_ctrl.keyboard_enabled is no then
                set c10_ctrl.dropped to pk_sat_add(c10_ctrl.dropped, 1)
                give back {ok: no, controller: c10_ctrl, value: c10_byte, reason: "keyboard_disabled"}
            end
            set c10_led to c10_byte - floor(c10_byte / 8) * 8
            set c10_ctrl.writes to pk_sat_add(c10_ctrl.writes, 1)
            set c10_ctrl.data_writes to pk_sat_add(c10_ctrl.data_writes, 1)
            set c10_ctrl.acks to pk_sat_add(c10_ctrl.acks, 1)
            give back {ok: yes, controller: c10_ctrl, value: c10_led, reason: "set_leds"}
        end
        if c10_ctrl.keyboard_enabled is no then
            set c10_ctrl.dropped to pk_sat_add(c10_ctrl.dropped, 1)
            give back {ok: no, controller: c10_ctrl, value: c10_byte, reason: "keyboard_disabled"}
        end
        set c10_ctrl.writes to pk_sat_add(c10_ctrl.writes, 1)
        set c10_ctrl.data_writes to pk_sat_add(c10_ctrl.data_writes, 1)
        set c10_ctrl.acks to pk_sat_add(c10_ctrl.acks, 1)
        if c10_byte is 237 then
            set c10_pcap to pk_controller_attest_capture_trusted(c10_ctrl)
            set c10_ctrl.pending to "set_leds"
            set c10_ctrl.inbuf to 1
            set c10_ctrl to pk_controller_attest_finish_trusted(c10_ctrl, c10_pcap)
        end
        give back {ok: yes, controller: c10_ctrl, value: c10_byte, reason: "keyboard_command"}
    end
    to controller_receive(c11_ctrl, c11_byte)
        set c11_pre_desync to pk_controller_desynced(c11_ctrl)
        set c11_raw_disabled to no
        set c11_raw_bad to no
        if pk_controller_schema_ok(c11_ctrl) is yes then
            if c11_ctrl.keyboard_enabled is no then
                set c11_raw_disabled to yes
            end
            if c11_ctrl.bad_state is yes then
                set c11_raw_bad to yes
            end
        end
        set c11_ctrl to pk_ensure_controller(c11_ctrl)
        set c11_cap to pk_controller_attest_capture_trusted(c11_ctrl)
        if c11_cap.broken is yes then
            set c11_ctrl to pk_controller_sane(c11_ctrl)
        end
        if c11_raw_disabled is yes and c11_raw_bad is no and c11_ctrl.keyboard_enabled is no then
            set c11_ctrl.bad_state to no
            set c11_ctrl.dropped to pk_sat_add(c11_ctrl.dropped, 1)
            set c11_ctrl to pk_controller_note_irq_trusted(c11_ctrl)
            give back {ok: no, controller: c11_ctrl, value: 0, irq: controller_irq_line(c11_ctrl), reason: "keyboard_disabled"}
        end
        if c11_pre_desync is yes or c11_ctrl.bad_state is yes then
            set c11_ctrl.dropped to pk_sat_add(c11_ctrl.dropped, 1)
            set c11_ctrl.overrun to yes
            set c11_ctrl.out to []
            set c11_ctrl.response_flags to []
            set c11_ctrl.out_index to 0
            set c11_ctrl.bat_pending to no
            set c11_ctrl.pending to ""
            set c11_ctrl.inbuf to 0
            set c11_ctrl.last_was_command to no
            set c11_ctrl to pk_controller_attest_finish_trusted(c11_ctrl, c11_cap)
            set c11_ctrl to pk_controller_note_irq_trusted(c11_ctrl)
            give back {ok: no, controller: c11_ctrl, value: 0, irq: controller_irq_line(c11_ctrl), reason: "bad_controller_state"}
        end
        if pk_is_byte(c11_byte) is no then
            set c11_ctrl.dropped to pk_sat_add(c11_ctrl.dropped, 1)
            give back {ok: no, controller: c11_ctrl, value: 0, irq: controller_irq_line(c11_ctrl), reason: "bad_byte"}
        end
        if c11_ctrl.keyboard_enabled is no then
            set c11_ctrl.dropped to pk_sat_add(c11_ctrl.dropped, 1)
            set c11_ctrl to pk_controller_note_irq_trusted(c11_ctrl)
            give back {ok: no, controller: c11_ctrl, value: 0, irq: controller_irq_line(c11_ctrl), reason: "keyboard_disabled"}
        end
        set c11_ctrl.out to pk_ensure_list(c11_ctrl.out)
        set c11_ctrl.response_flags to pk_ensure_list(c11_ctrl.response_flags)
        set c11_index to pk_clamped_index(c11_ctrl.out_index, length(c11_ctrl.out))
        set c11_ctrl.out_index to c11_index
        set c11_has to no
        if c11_index < length(c11_ctrl.out) then
            set c11_has to yes
        end
        if c11_ctrl.bat_pending is yes then
            set c11_has to yes
        end
        if c11_has is yes then
            set c11_ctrl.overrun to yes
            set c11_ctrl.dropped to pk_sat_add(c11_ctrl.dropped, 1)
            set c11_line to 0
            if c11_ctrl.irq_enabled is yes then
                set c11_line to 1
            end
            if c11_line is 1 and c11_ctrl.irq_level is 0 then
                set c11_ctrl.irqs to pk_sat_add(c11_ctrl.irqs, 1)
            end
            set c11_ctrl.irq_level to c11_line
            set c11_ctrl to pk_controller_attest_finish_trusted(c11_ctrl, c11_cap)
            give back {ok: no, controller: c11_ctrl, value: 0, irq: c11_line, reason: "overrun"}
        end
        set c11_byte to floor(c11_byte)
        if c11_index > 0 then
            set c11_ctrl.out to pk_tail_list(c11_ctrl.out, c11_index)
            set c11_ctrl.response_flags to pk_tail_list(c11_ctrl.response_flags, c11_index)
            set c11_ctrl.out_index to 0
        end
        set c11_ctrl.out to push(c11_ctrl.out, c11_byte)
        set c11_ctrl.response_flags to push(c11_ctrl.response_flags, no)
        set c11_ctrl.last_was_command to no
        set c11_line to 0
        if c11_ctrl.irq_enabled is yes then
            set c11_line to 1
        end
        if c11_line is 1 and c11_ctrl.irq_level is 0 then
            set c11_ctrl.irqs to pk_sat_add(c11_ctrl.irqs, 1)
        end
        set c11_ctrl.irq_level to c11_line
        set c11_ctrl to pk_controller_attest_finish_trusted(c11_ctrl, c11_cap)
        give back {ok: yes, controller: c11_ctrl, value: c11_byte, irq: c11_line, reason: "ok"}
    end
    to controller_stats(c12_ctrl)
        set c12_ctrl to pk_ensure_controller(c12_ctrl)
        give back {commands: c12_ctrl.commands, data_writes: c12_ctrl.data_writes, reads: c12_ctrl.reads, writes: c12_ctrl.writes, irqs: c12_ctrl.irqs, dropped: c12_ctrl.dropped, acks: c12_ctrl.acks, pending_output: controller_pending_output(c12_ctrl), irq_enabled: c12_ctrl.irq_enabled, keyboard_enabled: c12_ctrl.keyboard_enabled, self_test_ok: c12_ctrl.self_test_ok, config: c12_ctrl.config}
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
    to pk_keyboard_shallow_copy(sk_keyboard)
        if pk_keyboard_shape(sk_keyboard) is no then
            give back keyboard_new()
        end
        set sk_ctrl to sk_keyboard.controller
        if pk_controller_record_shape(sk_ctrl) is yes then
            set sk_ctrl to pk_controller_shallow_copy(sk_ctrl)
        end
        set sk_last_event to sk_keyboard.last_event
        give back {kind: "ps2-keyboard", controller: sk_ctrl, scancode_set: sk_keyboard.scancode_set, set_error: sk_keyboard.set_error, set1_names: sk_keyboard.set1_names, set1_ext_names: sk_keyboard.set1_ext_names, set1_keypad_names: sk_keyboard.set1_keypad_names, set2_names: sk_keyboard.set2_names, set2_ext_names: sk_keyboard.set2_ext_names, extended: sk_keyboard.extended, break_pending: sk_keyboard.break_pending, pause_remaining: sk_keyboard.pause_remaining, pause_expected: pk_deep_copy_shallow(sk_keyboard.pause_expected), pause_buffer: pk_deep_copy_shallow(sk_keyboard.pause_buffer), pause_seq: pk_deep_copy_shallow(sk_keyboard.pause_seq), shift: sk_keyboard.shift, ctrl: sk_keyboard.ctrl, alt: sk_keyboard.alt, left_shift: sk_keyboard.left_shift, right_shift: sk_keyboard.right_shift, left_ctrl: sk_keyboard.left_ctrl, right_ctrl: sk_keyboard.right_ctrl, left_alt: sk_keyboard.left_alt, right_alt: sk_keyboard.right_alt, caps: sk_keyboard.caps, num: sk_keyboard.num, num_explicit: sk_keyboard.num_explicit, scroll: sk_keyboard.scroll, init: sk_keyboard.init, init_reason: sk_keyboard.init_reason, failed_closed: sk_keyboard.failed_closed, self_test: sk_keyboard.self_test, interface_ok: sk_keyboard.interface_ok, config: sk_keyboard.config, leds: sk_keyboard.leds, led_writes: sk_keyboard.led_writes, bytes: sk_keyboard.bytes, makes: sk_keyboard.makes, breaks: sk_keyboard.breaks, unknown: sk_keyboard.unknown, irqs: sk_keyboard.irqs, handled: sk_keyboard.handled, reads: sk_keyboard.reads, dropped: sk_keyboard.dropped, overflow: sk_keyboard.overflow, inbox: pk_deep_copy_shallow(sk_keyboard.inbox), led_pending: sk_keyboard.led_pending, events: pk_deep_copy_shallow(sk_keyboard.events), queue: pk_deep_copy_shallow(sk_keyboard.queue), queue_index: sk_keyboard.queue_index, typed: sk_keyboard.typed, typed_chars: sk_keyboard.typed_chars, typed_bytes: sk_keyboard.typed_bytes, typed_ascii: sk_keyboard.typed_ascii, typed_verified: sk_keyboard.typed_verified, typed_verified_bytes: sk_keyboard.typed_verified_bytes, typed_verified_ascii: sk_keyboard.typed_verified_ascii, pressed: pk_deep_copy_shallow(sk_keyboard.pressed), resyncs: sk_keyboard.resyncs, attested: sk_keyboard.attested, attest_token: sk_keyboard.attest_token, gate_fail_sig: sk_keyboard.gate_fail_sig, bad_state: sk_keyboard.bad_state, last_event: sk_last_event}
    end
    to pk_clone_keyboard_internal(ci_keyboard, ci_deep_tables)
        if pk_keyboard_shape(ci_keyboard) is no then
            give back keyboard_new()
        end
        set ci_fail to no
        set ci_ctrl to ci_keyboard.controller
        if pk_controller_record_shape(ci_ctrl) is yes then
            set ci_ctrl to pk_clone_controller_stats(ci_ctrl)
            if ci_ctrl.bad_state is yes and ci_keyboard.controller.bad_state is not yes then
                set ci_fail to yes
            end
        end
        set ci_set1_names_c to pk_clone_value_bounded(ci_keyboard.set1_names)
        set ci_set1_names to []
        if ci_set1_names_c.ok is yes then
            set ci_set1_names to ci_set1_names_c.value
        else
            set ci_fail to yes
        end
        set ci_set1_ext_names_c to pk_clone_value_bounded(ci_keyboard.set1_ext_names)
        set ci_set1_ext_names to []
        if ci_set1_ext_names_c.ok is yes then
            set ci_set1_ext_names to ci_set1_ext_names_c.value
        else
            set ci_fail to yes
        end
        set ci_set1_keypad_names_c to pk_clone_value_bounded(ci_keyboard.set1_keypad_names)
        set ci_set1_keypad_names to []
        if ci_set1_keypad_names_c.ok is yes then
            set ci_set1_keypad_names to ci_set1_keypad_names_c.value
        else
            set ci_fail to yes
        end
        set ci_set2_names_c to pk_clone_value_bounded(ci_keyboard.set2_names)
        set ci_set2_names to []
        if ci_set2_names_c.ok is yes then
            set ci_set2_names to ci_set2_names_c.value
        else
            set ci_fail to yes
        end
        set ci_set2_ext_names_c to pk_clone_value_bounded(ci_keyboard.set2_ext_names)
        set ci_set2_ext_names to []
        if ci_set2_ext_names_c.ok is yes then
            set ci_set2_ext_names to ci_set2_ext_names_c.value
        else
            set ci_fail to yes
        end
        set ci_pause_expected_c to pk_clone_value_bounded(ci_keyboard.pause_expected)
        set ci_pause_expected to []
        if ci_pause_expected_c.ok is yes then
            set ci_pause_expected to ci_pause_expected_c.value
        else
            set ci_fail to yes
        end
        set ci_pause_buffer_c to pk_clone_value_bounded(ci_keyboard.pause_buffer)
        set ci_pause_buffer to []
        if ci_pause_buffer_c.ok is yes then
            set ci_pause_buffer to ci_pause_buffer_c.value
        else
            set ci_fail to yes
        end
        set ci_pause_seq_c to pk_clone_value_bounded(ci_keyboard.pause_seq)
        set ci_pause_seq to []
        if ci_pause_seq_c.ok is yes then
            set ci_pause_seq to ci_pause_seq_c.value
        else
            set ci_fail to yes
        end
        set ci_inbox_c to pk_clone_value_bounded(ci_keyboard.inbox)
        set ci_inbox to []
        if ci_inbox_c.ok is yes then
            set ci_inbox to ci_inbox_c.value
        else
            set ci_fail to yes
        end
        set ci_events_c to pk_clone_value_bounded_cap(ci_keyboard.events, PS2_EVENT_CLONE_NODE_CAP)
        set ci_events to []
        if ci_events_c.ok is yes then
            set ci_events to ci_events_c.value
        else
            set ci_fail to yes
        end
        set ci_queue_c to pk_clone_value_bounded(ci_keyboard.queue)
        set ci_queue to []
        if ci_queue_c.ok is yes then
            set ci_queue to ci_queue_c.value
        else
            set ci_fail to yes
        end
        set ci_pressed_c to pk_clone_value_bounded(ci_keyboard.pressed)
        set ci_pressed to []
        if ci_pressed_c.ok is yes then
            set ci_pressed to ci_pressed_c.value
        else
            set ci_fail to yes
        end
        set ci_last_event_c to pk_clone_value_bounded(ci_keyboard.last_event)
        set ci_last_event to []
        if ci_last_event_c.ok is yes then
            set ci_last_event to ci_last_event_c.value
        else
            set ci_fail to yes
        end
        set ci_bad to ci_keyboard.bad_state
        set ci_dropped to ci_keyboard.dropped
        set ci_overflow to ci_keyboard.overflow
        if ci_fail is yes then
            set ci_bad to yes
            set ci_dropped to pk_sat_add(ci_dropped, 1)
            set ci_overflow to pk_sat_add(ci_overflow, 1)
        end
        give back {kind: "ps2-keyboard", controller: ci_ctrl, scancode_set: ci_keyboard.scancode_set, set_error: ci_keyboard.set_error, set1_names: ci_set1_names, set1_ext_names: ci_set1_ext_names, set1_keypad_names: ci_set1_keypad_names, set2_names: ci_set2_names, set2_ext_names: ci_set2_ext_names, extended: ci_keyboard.extended, break_pending: ci_keyboard.break_pending, pause_remaining: ci_keyboard.pause_remaining, pause_expected: ci_pause_expected, pause_buffer: ci_pause_buffer, pause_seq: ci_pause_seq, shift: ci_keyboard.shift, ctrl: ci_keyboard.ctrl, alt: ci_keyboard.alt, left_shift: ci_keyboard.left_shift, right_shift: ci_keyboard.right_shift, left_ctrl: ci_keyboard.left_ctrl, right_ctrl: ci_keyboard.right_ctrl, left_alt: ci_keyboard.left_alt, right_alt: ci_keyboard.right_alt, caps: ci_keyboard.caps, num: ci_keyboard.num, num_explicit: ci_keyboard.num_explicit, scroll: ci_keyboard.scroll, init: ci_keyboard.init, init_reason: ci_keyboard.init_reason, failed_closed: ci_keyboard.failed_closed, self_test: ci_keyboard.self_test, interface_ok: ci_keyboard.interface_ok, config: ci_keyboard.config, leds: ci_keyboard.leds, led_writes: ci_keyboard.led_writes, bytes: ci_keyboard.bytes, makes: ci_keyboard.makes, breaks: ci_keyboard.breaks, unknown: ci_keyboard.unknown, irqs: ci_keyboard.irqs, handled: ci_keyboard.handled, reads: ci_keyboard.reads, dropped: ci_dropped, overflow: ci_overflow, inbox: ci_inbox, led_pending: ci_keyboard.led_pending, events: ci_events, queue: ci_queue, queue_index: ci_keyboard.queue_index, typed: ci_keyboard.typed, typed_chars: ci_keyboard.typed_chars, typed_bytes: ci_keyboard.typed_bytes, typed_ascii: ci_keyboard.typed_ascii, typed_verified: ci_keyboard.typed_verified, typed_verified_bytes: ci_keyboard.typed_verified_bytes, typed_verified_ascii: ci_keyboard.typed_verified_ascii, pressed: ci_pressed, resyncs: ci_keyboard.resyncs, attested: ci_keyboard.attested, attest_token: ci_keyboard.attest_token, gate_fail_sig: ci_keyboard.gate_fail_sig, bad_state: ci_bad, last_event: ci_last_event}
    end
    to pk_clone_keyboard_stats(ck_keyboard)
        give back pk_clone_keyboard_internal(ck_keyboard, yes)
    end
    to pk_clone_keyboard_runtime(ck_keyboard)
        give back pk_clone_keyboard_internal(ck_keyboard, no)
    end
    to pk_name_entry_has_control(nc_text)
        set nc_value to pk_ensure_text(nc_text)
        if pk_text_printable_ascii(nc_value) is no then
            give back yes
        end
        give back no
    end
    to pk_name_entry_needs_cap(nc_text)
        set nc_value to pk_ensure_text(nc_text)
        if length(nc_value) > PS2_QUEUE_ENTRY_CAP then
            give back yes
        end
        set nc_parsed to pk_bytes_safe(nc_value)
        if nc_parsed.ok is no then
            give back yes
        end
        set nc_bytes to nc_parsed.bytes
        if length(nc_bytes) > PS2_QUEUE_ENTRY_CAP then
            give back yes
        end
        if length(nc_bytes) is length(nc_value) then
            set nc_b_i to 0
            while nc_b_i < length(nc_bytes)
                set nc_b to nc_bytes[nc_b_i]
                if is_number(nc_b) is no then
                    give back yes
                end
                if nc_b >= 32 and nc_b <= 126 then
                    if floor(nc_b) is not nc_b then
                        give back yes
                    end
                else
                    give back yes
                end
                set nc_b_i to nc_b_i + 1
            end
            give back no
        end
        set nc_fold to pk_text_fold_fullwidth(nc_value)
        if nc_fold.changed is yes then
            give back yes
        end
        if pk_text_is_ascii(nc_fold.text) is no then
            give back yes
        end
        give back pk_name_entry_has_control(nc_fold.text)
    end
    to pk_name_entry_clean(nc_entry)
        if is_text(nc_entry) is no then
            give back ""
        end
        set nc_entry to pk_cap_text_bytes(nc_entry, PS2_QUEUE_ENTRY_CAP * 4)
        set nc_fold to pk_text_fold_fullwidth(nc_entry)
        set nc_text to nc_fold.text
        if pk_text_is_ascii(nc_text) is no then
            give back ""
        end
        if pk_text_within_bytes(nc_text, PS2_QUEUE_ENTRY_CAP) is no then
            set nc_text to pk_cap_text(nc_text, PS2_QUEUE_ENTRY_CAP)
        end
        if pk_name_entry_has_control(nc_text) is yes then
            give back ""
        end
        give back nc_text
    end
    to pk_name_tables_fast_ok(nf_keyboard, nf_code)
        if pk_name_table_entry_fast_ok(nf_keyboard.set2_names, nf_code) is no then
            give back no
        end
        if pk_name_table_entry_fast_ok(nf_keyboard.set2_ext_names, nf_code) is no then
            give back no
        end
        give back yes
    end
    to pk_name_table_entry_fast_ok(nt_table, nt_code)
        if is_list(nt_table) is no then
            give back no
        end
        if length(nt_table) > 128 then
            give back no
        end
        if pk_is_count(nt_code) is no then
            give back no
        end
        if nt_code >= length(nt_table) then
            give back yes
        end
        set nt_entry to nt_table[floor(nt_code)]
        if is_text(nt_entry) is no then
            give back no
        end
        if length(nt_entry) > PS2_QUEUE_ENTRY_CAP then
            give back no
        end
        if pk_text_printable_ascii(nt_entry) is no then
            give back no
        end
        give back yes
    end
    to pk_sane_name_table_report(nt_table)
        if is_list(nt_table) is no then
            give back {table: [], loss: 1, bad: yes}
        end
        set nt_len to length(nt_table)
        set nt_loss to 0
        set nt_bad to no
        set nt_scan to nt_len
        if nt_scan > 128 then
            set nt_loss to nt_loss + (nt_scan - 128)
            set nt_bad to yes
            set nt_scan to 128
        end
        set nt_out to []
        set nt_i to 0
        while nt_i < nt_scan
            set nt_entry to nt_table[nt_i]
            if is_text(nt_entry) is yes then
                set nt_clean to pk_name_entry_clean(nt_entry)
                if nt_clean is not nt_entry then
                    set nt_loss to nt_loss + 1
                    set nt_bad to yes
                end
                set nt_out to push(nt_out, nt_clean)
            else
                set nt_out to push(nt_out, "")
                set nt_loss to nt_loss + 1
                set nt_bad to yes
            end
            set nt_i to nt_i + 1
        end
        give back {table: nt_out, loss: nt_loss, bad: nt_bad}
    end
    to pk_sane_name_table(nt_table)
        set nt_report to pk_sane_name_table_report(nt_table)
        give back nt_report.table
    end
    to pk_pressed_sane(ps_keyboard)
        if pk_pressed_fast_ok(ps_keyboard.pressed) is yes then
            give back ps_keyboard
        end
        if is_record(ps_keyboard) is no then
            give back pk_clone_failed_keyboard()
        end
        if ps_keyboard.kind is not "ps2-keyboard" then
            give back pk_clone_failed_keyboard()
        end
        set ps_keyboard to pk_keyboard_record_copy_early(ps_keyboard)
        set ps_source to ps_keyboard.pressed
        if is_list(ps_source) is no then
            if ps_source is not nothing then
                set ps_keyboard.dropped to pk_sat_add(ps_keyboard.dropped, 1)
            end
            set ps_keyboard.pressed to []
            give back ps_keyboard
        end
        set ps_total to length(ps_source)
        set ps_limit to ps_total
        set ps_dropped to 0
        if ps_total > 128 then
            set ps_dropped to ps_total - 128
            set ps_limit to 128
        end
        set ps_out to []
        set ps_i to 0
        while ps_i < ps_limit
            set ps_entry to ps_source[ps_i]
            set ps_keep to no
            if is_text(ps_entry) is yes then
                if length(ps_entry) > 0 and length(ps_entry) <= 32 then
                    if pk_text_printable_ascii(ps_entry) is yes then
                        set ps_keep to yes
                    end
                end
            end
            if ps_keep is yes then
                if contains(ps_out, ps_entry) is yes then
                    set ps_dropped to ps_dropped + 1
                else
                    if length(ps_out) < 128 then
                        set ps_out to push(ps_out, ps_entry)
                    else
                        set ps_dropped to ps_dropped + 1
                    end
                end
            else
                set ps_dropped to ps_dropped + 1
            end
            set ps_i to ps_i + 1
        end
        set ps_keyboard.pressed to ps_out
        if ps_dropped > 0 then
            set ps_keyboard.dropped to pk_sat_add(ps_keyboard.dropped, ps_dropped)
        end
        give back ps_keyboard
    end
    to pk_pressed_fast_ok(pf_pressed)
        if is_list(pf_pressed) is no then
            give back no
        end
        set pf_len to length(pf_pressed)
        if pf_len > 128 then
            give back no
        end
        set pf_i to 0
        while pf_i < pf_len
            set pf_entry to pf_pressed[pf_i]
            if is_text(pf_entry) is no then
                give back no
            end
            set pf_chars to length(pf_entry)
            if pf_chars is 0 or pf_chars > 32 then
                give back no
            end
            if pk_text_printable_ascii(pf_entry) is no then
                give back no
            end
            if pf_i > 0 then
                if contains(take(pf_pressed, pf_i), pf_entry) is yes then
                    give back no
                end
            end
            set pf_i to pf_i + 1
        end
        give back yes
    end
    to pk_sane_name_table_checked_report(nt_table, nt_default)
        if is_list(nt_table) is no then
            set ntc_loss to pk_buffer_loss_count(nt_table)
            if ntc_loss < 1 then
                set ntc_loss to 1
            end
            set ntc_table to pk_sane_name_table(pk_deep_copy_value(nt_default))
            give back {table: ntc_table, loss: ntc_loss, bad: yes}
        end
        set ntc_len to length(nt_table)
        if ntc_len is 0 then
            set ntc_table to pk_sane_name_table(pk_deep_copy_value(nt_default))
            give back {table: ntc_table, loss: 1, bad: yes}
        end
        set ntc_scan to ntc_len
        if ntc_scan > 128 then
            set ntc_scan to 128
        end
        set ntc_bad_entry to no
        set ntc_i to 0
        while ntc_i < ntc_scan
            if is_text(nt_table[ntc_i]) is no then
                set ntc_bad_entry to yes
            end
            set ntc_i to ntc_i + 1
        end
        if ntc_bad_entry is yes then
            set ntc_loss to pk_buffer_loss_count(nt_table)
            if ntc_loss < 1 then
                set ntc_loss to 1
            end
            set ntc_table to pk_sane_name_table(pk_deep_copy_value(nt_default))
            give back {table: ntc_table, loss: ntc_loss, bad: yes}
        end
        set ntc_report to pk_sane_name_table_report(nt_table)
        give back ntc_report
    end
    to pk_sane_name_table_checked(nt_table, nt_default)
        set ntc_checked to pk_sane_name_table_checked_report(nt_table, nt_default)
        give back ntc_checked.table
    end
    to pk_keyboard_tables_sane(ts_keyboard)
        if pk_keyboard_shape(ts_keyboard) is no then
            give back ts_keyboard
        end
        set ts_loss to 0
        set ts_bad to no
        set ts_r to pk_sane_name_table_checked_report(ts_keyboard.set1_names, PK_SET1_NAMES)
        set ts_keyboard.set1_names to ts_r.table
        set ts_loss to ts_loss + ts_r.loss
        if ts_r.bad is yes then
            set ts_bad to yes
        end
        set ts_r to pk_sane_name_table_checked_report(ts_keyboard.set1_ext_names, PK_SET1_EXT_NAMES)
        set ts_keyboard.set1_ext_names to ts_r.table
        set ts_loss to ts_loss + ts_r.loss
        if ts_r.bad is yes then
            set ts_bad to yes
        end
        set ts_r to pk_sane_name_table_checked_report(ts_keyboard.set1_keypad_names, PK_SET1_KEYPAD_NAMES)
        set ts_keyboard.set1_keypad_names to ts_r.table
        set ts_loss to ts_loss + ts_r.loss
        if ts_r.bad is yes then
            set ts_bad to yes
        end
        set ts_r to pk_sane_name_table_checked_report(ts_keyboard.set2_names, PK_SET2_NAMES)
        set ts_keyboard.set2_names to ts_r.table
        set ts_loss to ts_loss + ts_r.loss
        if ts_r.bad is yes then
            set ts_bad to yes
        end
        set ts_r to pk_sane_name_table_checked_report(ts_keyboard.set2_ext_names, PK_SET2_EXT_NAMES)
        set ts_keyboard.set2_ext_names to ts_r.table
        set ts_loss to ts_loss + ts_r.loss
        if ts_r.bad is yes then
            set ts_bad to yes
        end
        if ts_loss > 0 then
            set ts_keyboard.dropped to pk_sat_add(ts_keyboard.dropped, ts_loss)
            set ts_keyboard.overflow to pk_sat_add(ts_keyboard.overflow, ts_loss)
        end
        if ts_bad is yes then
            set ts_keyboard.bad_state to yes
        end
        give back ts_keyboard
    end
    to pk_keyboard_sane_core(ks_keyboard)
        if pk_keyboard_shape(ks_keyboard) is no then
            give back keyboard_new()
        end
        set ks_pre_desync to pk_controller_desynced(ks_keyboard.controller)
        set ks_keyboard.controller to pk_ensure_controller(ks_keyboard.controller)
        if ks_pre_desync is yes then
            set ks_keyboard.failed_closed to yes
        end
        set ks_ctrl_attested to no
        if ks_keyboard.controller.self_test_ok is yes then
            set ks_ctrl_attested to yes
        else
            if pk_controller_attest_clear_state_ok(ks_keyboard.controller) is no then
                set ks_keyboard.controller to pk_clear_controller_attestation(ks_keyboard.controller)
            end
        end
        set ks_pair_ok to no
        if ks_ctrl_attested is yes and ks_keyboard.attested is yes then
            if pk_is_count(ks_keyboard.attest_token) is yes then
                if pk_count_eq_ct(ks_keyboard.attest_token, ks_keyboard.controller.self_test_token) is yes then
                    set ks_pair_ok to yes
                end
            end
        end
        if ks_pair_ok is no then
            if ks_ctrl_attested is yes then
                set ks_keyboard.controller to pk_clear_controller_attestation(ks_keyboard.controller)
            end
            set ks_keyboard.attested to no
            set ks_keyboard.attest_token to 0
        end
        set ks_scancode to ks_keyboard.scancode_set
        if ks_scancode is 1 or ks_scancode is 2 then
            if pk_is_bool(ks_keyboard.set_error) is no then
                set ks_keyboard.set_error to yes
            else
                set ks_keyboard.set_error to pk_fail_closed_flag(ks_keyboard.set_error)
            end
        else
            if ks_scancode is nothing then
                set ks_keyboard.scancode_set to PS2_SCANCODE_SET
                if pk_is_bool(ks_keyboard.set_error) is no then
                    set ks_keyboard.set_error to yes
                else
                    set ks_keyboard.set_error to pk_fail_closed_flag(ks_keyboard.set_error)
                end
            else
                set ks_keyboard.scancode_set to PS2_SCANCODE_SET
                set ks_keyboard.set_error to yes
            end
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
        set ks_bad_flags to no
        if pk_is_bool(ks_keyboard.caps) is no then
            set ks_keyboard.caps to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.num) is no then
            set ks_keyboard.num to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.num_explicit) is no then
            set ks_keyboard.num_explicit to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.scroll) is no then
            set ks_keyboard.scroll to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.init) is no then
            set ks_keyboard.init to no
            set ks_keyboard.failed_closed to yes
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.failed_closed) is no then
            set ks_keyboard.failed_closed to yes
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.self_test) is no then
            set ks_keyboard.self_test to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.interface_ok) is no then
            set ks_keyboard.interface_ok to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.led_pending) is no then
            set ks_keyboard.led_pending to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.attested) is no then
            set ks_keyboard.attested to no
            set ks_bad_flags to yes
        end
        if pk_is_bool(ks_keyboard.bad_state) is no then
            if ks_keyboard.bad_state is nothing then
                set ks_keyboard.bad_state to no
            else
                set ks_keyboard.bad_state to yes
                set ks_bad_flags to yes
            end
        end
        if ks_bad_flags is yes then
            set ks_keyboard.bad_state to yes
        end
        set ks_keyboard.config to pk_ensure_count(ks_keyboard.config)
        set ks_keyboard.leds to pk_ensure_count(ks_keyboard.leds)
        set ks_keyboard.init_reason to pk_ensure_text(ks_keyboard.init_reason)
        set ks_buffer_loss to 0
        if is_list(ks_keyboard.queue) is no then
            set ks_buffer_loss to pk_sat_add(ks_buffer_loss, pk_buffer_loss_count(ks_keyboard.queue))
            set ks_keyboard.queue to []
        end
        if is_list(ks_keyboard.events) is no then
            set ks_buffer_loss to pk_sat_add(ks_buffer_loss, pk_buffer_loss_count(ks_keyboard.events))
            set ks_keyboard.events to []
        end
        if is_list(ks_keyboard.inbox) is no then
            set ks_buffer_loss to pk_sat_add(ks_buffer_loss, pk_buffer_loss_count(ks_keyboard.inbox))
            set ks_keyboard.inbox to []
        end
        if ks_buffer_loss > 0 then
            set ks_keyboard.dropped to pk_sat_add(ks_keyboard.dropped, ks_buffer_loss)
            set ks_keyboard.overflow to pk_sat_add(ks_keyboard.overflow, ks_buffer_loss)
        end
        set ks_keyboard to pk_typed_sane(ks_keyboard)
        set ks_keyboard to pk_pressed_sane(ks_keyboard)
        if pk_is_bool(ks_keyboard.attested) is no then
            set ks_keyboard.attested to no
        end
        if pk_is_bool(ks_keyboard.bad_state) is no then
            if ks_keyboard.bad_state is nothing then
                set ks_keyboard.bad_state to no
            else
                set ks_keyboard.bad_state to yes
            end
        end
        if ks_keyboard.controller.bad_state is yes then
            set ks_keyboard.bad_state to yes
        end
        set ks_keyboard.attest_token to pk_ensure_count(ks_keyboard.attest_token)
        if pk_is_count(ks_keyboard.gate_fail_sig) is no then
            set ks_keyboard.gate_fail_sig to 0
        end
        set ks_keyboard.resyncs to pk_ensure_count(ks_keyboard.resyncs)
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
            set ks_keyboard.overflow to pk_sat_add(ks_keyboard.overflow, ks_event_excess)
        end
        if length(ks_keyboard.queue) > PS2_QUEUE_CAP then
            set ks_queue_excess to length(ks_keyboard.queue) - PS2_QUEUE_CAP
            set ks_queue_loss to pk_list_loss_count(ks_keyboard.queue, 0, ks_queue_excess)
            set ks_keyboard to pk_queue_drop_head(ks_keyboard, ks_queue_excess)
            set ks_keyboard.dropped to pk_sat_add(ks_keyboard.dropped, ks_queue_loss)
        end
        set ks_keyboard.queue_index to pk_clamped_index(ks_keyboard.queue_index, length(ks_keyboard.queue))
        if length(ks_keyboard.inbox) > PS2_KBD_INBOX_CAP then
            set ks_inbox_excess to length(ks_keyboard.inbox) - PS2_KBD_INBOX_CAP
            set ks_keyboard.inbox to pk_head_list(ks_keyboard.inbox, PS2_KBD_INBOX_CAP)
            set ks_keyboard to pk_note_byte_loss(ks_keyboard, ks_inbox_excess)
        end
        set ks_keyboard to pk_pause_sane(ks_keyboard)
        give back ks_keyboard
    end
    to pk_keyboard_queue_entries_sane(qs_keyboard)
        set qs_source to pk_ensure_list(qs_keyboard.queue)
        set qs_total to length(qs_source)
        set qs_cursor to pk_clamped_index(qs_keyboard.queue_index, qs_total)
        set qs_limit to qs_total
        if qs_limit > PS2_QUEUE_CAP then
            set qs_limit to PS2_QUEUE_CAP
            set qs_excess to qs_total - qs_limit
            set qs_excess_loss to pk_list_loss_count(qs_source, qs_limit, qs_total)
            set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, qs_excess_loss)
        end
        set qs_fixed to []
        set qs_new_cursor to 0
        set qs_cursor_set to no
        set qs_i to 0
        while qs_i < qs_limit
            if qs_i is qs_cursor and qs_cursor_set is no then
                set qs_new_cursor to length(qs_fixed)
                set qs_cursor_set to yes
            end
            set qs_entry to qs_source[qs_i]
            set qs_parts to []
            if is_text(qs_entry) is yes then
                if pk_queue_entry_clean(qs_entry) is yes then
                    set qs_parts to [qs_entry]
                else
                    set qs_norm to pk_queue_text_normalize(qs_entry, PS2_QUEUE_ENTRY_CAP)
                    set qs_parts to qs_norm.segments
                    if qs_norm.dropped > 0 then
                        set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, qs_norm.dropped)
                    end
                end
            else
                set qs_parts to []
                set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, 1)
            end
            set qs_j to 0
            while qs_j < length(qs_parts)
                if length(qs_fixed) < PS2_QUEUE_CAP then
                    set qs_fixed to push(qs_fixed, qs_parts[qs_j])
                else
                    set qs_keyboard.dropped to pk_sat_add(qs_keyboard.dropped, pk_text_loss_count(qs_parts[qs_j]))
                end
                set qs_j to qs_j + 1
            end
            set qs_i to qs_i + 1
        end
        if qs_cursor_set is no then
            set qs_new_cursor to length(qs_fixed)
        end
        set qs_keyboard.queue to qs_fixed
        set qs_keyboard.queue_index to pk_clamped_index(qs_new_cursor, length(qs_fixed))
        give back qs_keyboard
    end
    to pk_keyboard_sane(ks_keyboard)
        give back pk_keyboard_sane_core(ks_keyboard)
    end
    to pk_keyboard_sane_full(ks_keyboard)
        set ks_full to pk_keyboard_sane_core(ks_keyboard)
        if is_list(ks_full.events) is yes then
            set ks_events_clone to pk_clone_value_bounded_cap(ks_full.events, PS2_EVENT_CLONE_NODE_CAP)
            if ks_events_clone.ok is yes then
                set ks_full.events to ks_events_clone.value
            else
                set ks_full.events to []
                set ks_full.dropped to pk_sat_add(ks_full.dropped, 1)
                set ks_full.overflow to pk_sat_add(ks_full.overflow, 1)
            end
        end
        set ks_full to pk_keyboard_tables_sane(ks_full)
        give back ks_full
    end
    to pk_keyboard_sane_no_tables(ks_keyboard)
        give back pk_keyboard_sane_core(ks_keyboard)
    end
    to keyboard_sane(ks_value)
        set ks_full to pk_keyboard_sane_full(ks_value)
        give back pk_keyboard_queue_entries_sane(ks_full)
    end
    to pk_list_has(li_items, li_value)
        if is_list(li_items) is no then
            give back no
        end
        set li_i to 0
        while li_i < length(li_items)
            if li_items[li_i] is li_value then
                give back yes
            end
            set li_i to li_i + 1
        end
        give back no
    end
    to pk_pressed_mark(pm_keyboard, pm_name, pm_down)
        set pm_pressed to pk_ensure_list(pm_keyboard.pressed)
        set pm_found to pk_list_has(pm_pressed, pm_name)
        if pm_down is yes then
            if pm_found is no and length(pm_pressed) < 128 then
                set pm_pressed to push(pm_pressed, pm_name)
            end
        else
            set pm_out to []
            set pm_i to 0
            while pm_i < length(pm_pressed)
                if pm_pressed[pm_i] is not pm_name then
                    set pm_out to push(pm_out, pm_pressed[pm_i])
                end
                set pm_i to pm_i + 1
            end
            set pm_pressed to pm_out
        end
        set pm_keyboard.pressed to pm_pressed
        give back pm_keyboard
    end
    to pk_resync_modifiers_core(rm_keyboard)
        set rm_keyboard.shift to no
        set rm_keyboard.ctrl to no
        set rm_keyboard.alt to no
        set rm_keyboard.left_shift to no
        set rm_keyboard.right_shift to no
        set rm_keyboard.left_ctrl to no
        set rm_keyboard.right_ctrl to no
        set rm_keyboard.left_alt to no
        set rm_keyboard.right_alt to no
        set rm_keyboard.extended to no
        set rm_keyboard.break_pending to no
        set rm_keyboard.pause_remaining to 0
        set rm_keyboard.pause_expected to []
        set rm_keyboard.pause_buffer to []
        set rm_keyboard.pause_seq to []
        set rm_keyboard.pressed to []
        give back rm_keyboard
    end
    to keyboard_resync_modifiers(rk_keyboard)
        set rk_keyboard to pk_keyboard_sane_no_tables(rk_keyboard)
        set rk_keyboard to pk_resync_modifiers_core(rk_keyboard)
        set rk_keyboard.resyncs to pk_sat_add(rk_keyboard.resyncs, 1)
        give back rk_keyboard
    end
    to pk_note_byte_loss(lb_keyboard, lb_count)
        set lb_keyboard.dropped to pk_sat_add(lb_keyboard.dropped, lb_count)
        if lb_count > 0 then
            set lb_keyboard to pk_resync_modifiers_core(lb_keyboard)
            set lb_keyboard.resyncs to pk_sat_add(lb_keyboard.resyncs, 1)
        end
        give back lb_keyboard
    end
    to keyboard_pressed_keys(pk_keyboard)
        set pk_keyboard to pk_keyboard_sane_no_tables(pk_keyboard)
        give back pk_keyboard.pressed
    end
    to pk_gate_token_fingerprint(gf_token)
        if pk_is_count(gf_token) is no then
            give back 0
        end
        give back floor(gf_token)
    end
    to pk_gate_sig(gs_keyboard)
        set gs_sig to 0
        if gs_keyboard.init is yes then
            set gs_sig to pk_sat_add(gs_sig, 1)
        end
        if gs_keyboard.bad_state is yes then
            set gs_sig to pk_sat_add(gs_sig, 2)
        end
        if gs_keyboard.failed_closed is yes then
            set gs_sig to pk_sat_add(gs_sig, 4)
        end
        if gs_keyboard.set_error is yes then
            set gs_sig to pk_sat_add(gs_sig, 8)
        end
        if gs_keyboard.attested is yes then
            set gs_sig to pk_sat_add(gs_sig, 16)
        end
        if gs_keyboard.self_test is yes then
            set gs_sig to pk_sat_add(gs_sig, 32)
        end
        if gs_keyboard.interface_ok is yes then
            set gs_sig to pk_sat_add(gs_sig, 64)
        end
        if gs_keyboard.init_reason is "ok" then
            set gs_sig to pk_sat_add(gs_sig, 128)
        end
        if gs_keyboard.controller.irq_enabled is yes then
            set gs_sig to pk_sat_add(gs_sig, 256)
        end
        if gs_keyboard.controller.keyboard_enabled is yes then
            set gs_sig to pk_sat_add(gs_sig, 512)
        end
        set gs_field to pk_gate_token_fingerprint(gs_keyboard.attest_token) % 4294967291
        set gs_sig to (gs_sig * 65537 + gs_field) % 4294967291
        set gs_field to pk_gate_token_fingerprint(gs_keyboard.controller.self_test_token) % 4294967291
        set gs_sig to (gs_sig * 65537 + gs_field) % 4294967291
        set gs_field to pk_ensure_count(gs_keyboard.controller.self_test_seq) % 4294967291
        set gs_sig to (gs_sig * 65537 + gs_field) % 4294967291
        set gs_field to pk_ensure_count(gs_keyboard.config) % 4294967291
        set gs_sig to (gs_sig * 65537 + gs_field) % 4294967291
        set gs_field to pk_ensure_count(gs_keyboard.controller.config) % 4294967291
        set gs_sig to (gs_sig * 65537 + gs_field) % 4294967291
        if gs_sig < 1 then
            set gs_sig to 1
        end
        give back gs_sig
    end
    to pk_gate_fail(gf_keyboard, gf_sig)
        if pk_is_count(gf_keyboard.gate_fail_sig) is no then
            set gf_keyboard.gate_fail_sig to 0
        end
        if gf_keyboard.gate_fail_sig is not gf_sig then
            set gf_keyboard.dropped to pk_sat_add(gf_keyboard.dropped, 1)
            set gf_keyboard.gate_fail_sig to gf_sig
        end
        give back gf_keyboard
    end
    to pk_keyboard_claims_init(ci_keyboard)
        if pk_keyboard_shape(ci_keyboard) is no then
            give back yes
        end
        if pk_is_bool(ci_keyboard.init) is no then
            if ci_keyboard.init is not nothing then
                give back yes
            end
        else
            if ci_keyboard.init is yes then
                give back yes
            end
        end
        if pk_is_bool(ci_keyboard.attested) is no then
            if ci_keyboard.attested is not nothing then
                give back yes
            end
        else
            if ci_keyboard.attested is yes then
                give back yes
            end
        end
        if pk_is_bool(ci_keyboard.failed_closed) is no then
            give back yes
        end
        if pk_is_bool(ci_keyboard.self_test) is no then
            if ci_keyboard.self_test is not nothing then
                give back yes
            end
        else
            if ci_keyboard.self_test is yes then
                give back yes
            end
        end
        if pk_is_bool(ci_keyboard.interface_ok) is no then
            if ci_keyboard.interface_ok is not nothing then
                give back yes
            end
        else
            if ci_keyboard.interface_ok is yes then
                give back yes
            end
        end
        if is_text(ci_keyboard.init_reason) is no then
            if ci_keyboard.init_reason is not nothing then
                give back yes
            end
        else
            if ci_keyboard.init_reason is not "" then
                give back yes
            end
        end
        if pk_is_count(ci_keyboard.attest_token) is no then
            if ci_keyboard.attest_token is not nothing then
                give back yes
            end
        else
            if ci_keyboard.attest_token > 0 then
                give back yes
            end
        end
        give back no
    end
    to pk_sync_keyboard_attest_token(kt_keyboard)
        if pk_keyboard_shape(kt_keyboard) is no then
            give back kt_keyboard
        end
        if kt_keyboard.attested is yes then
            if pk_controller_shape(kt_keyboard.controller) is yes then
                if pk_controller_attest_fields_ok(kt_keyboard.controller) is yes then
                    set kt_keyboard.attest_token to kt_keyboard.controller.self_test_token
                else
                    set kt_keyboard.attested to no
                    set kt_keyboard.attest_token to 0
                end
            else
                set kt_keyboard.attested to no
                set kt_keyboard.attest_token to 0
            end
        end
        give back kt_keyboard
    end
    to pk_sync_keyboard_attest_token_fast(kt_keyboard)
        if pk_keyboard_shape(kt_keyboard) is no then
            give back kt_keyboard
        end
        if kt_keyboard.attested is yes then
            set kt_fast_ok to no
            if pk_controller_shape(kt_keyboard.controller) is yes then
                if pk_controller_attest_fields_ok(kt_keyboard.controller) is yes then
                    if pk_is_count(kt_keyboard.controller.self_test_token) is yes and kt_keyboard.controller.self_test_token > 0 then
                        set kt_fast_ok to yes
                    end
                end
            end
            if kt_fast_ok is yes then
                set kt_keyboard.attest_token to kt_keyboard.controller.self_test_token
            else
                set kt_keyboard.attested to no
                set kt_keyboard.attest_token to 0
            end
        end
        give back kt_keyboard
    end
    to keyboard_require_init(ri_keyboard)
        set ri_keyboard to pk_keyboard_sane(ri_keyboard)
        set ri_before to ri_keyboard.dropped
        set ri_sig to pk_gate_sig(ri_keyboard)
        if ri_keyboard.init is no or ri_keyboard.bad_state is yes then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            set ri_keyboard.gate_fail_sig to ri_sig
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if ri_keyboard.failed_closed is yes or ri_keyboard.set_error is yes then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if ri_keyboard.attested is no or ri_keyboard.self_test is no or ri_keyboard.interface_ok is no then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if ri_keyboard.init_reason is not "ok" then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if pk_is_count(ri_keyboard.attest_token) is no or pk_count_eq_ct(ri_keyboard.attest_token, ri_keyboard.controller.self_test_token) is no then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if ri_keyboard.controller.self_test_seq is 0 then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if pk_controller_attested(ri_keyboard.controller) is no then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if ri_keyboard.controller.irq_enabled is no or ri_keyboard.controller.keyboard_enabled is no then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if pk_bit_value(ri_keyboard.controller.config, 0) is not 1 or pk_bit_value(ri_keyboard.controller.config, 4) is not 0 then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        if ri_keyboard.config is not ri_keyboard.controller.config then
            set ri_keyboard to pk_gate_fail(ri_keyboard, ri_sig)
            give back {ok: no, keyboard: ri_keyboard, reason: "bad_state", dropped: ri_keyboard.dropped - ri_before}
        end
        set ri_keyboard.gate_fail_sig to 0
        set ri_delta to ri_keyboard.dropped - ri_before
        if ri_delta < 0 then
            set ri_delta to 0
        end
        give back {ok: yes, keyboard: ri_keyboard, reason: "ok", dropped: ri_delta}
    end
    to pk_keyboard_attest_gate(ag_keyboard)
        if pk_keyboard_shape(ag_keyboard) is no then
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if pk_keyboard_claims_init(ag_keyboard) is no then
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if ag_keyboard.failed_closed is not no then
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if ag_keyboard.set_error is not no then
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if ag_keyboard.scancode_set is not 1 and ag_keyboard.scancode_set is not 2 then
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if ag_keyboard.bad_state is not no then
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if pk_controller_shape(ag_keyboard.controller) is no then
            if pk_controller_record_shape(ag_keyboard.controller) is yes and pk_controller_complete(ag_keyboard.controller) is yes then
                if pk_controller_desynced(ag_keyboard.controller) is yes or ag_keyboard.controller.keyboard_enabled is no then
                    give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
                end
                set ag_keyboard to pk_note_byte_loss(ag_keyboard, 1)
                give back {ok: no, keyboard: ag_keyboard, dropped: 1, applied: no}
            end
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if ag_keyboard.controller.keyboard_enabled is no or ag_keyboard.controller.irq_enabled is no then
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        if pk_controller_fast_ok(ag_keyboard.controller) is no then
            if ag_keyboard.controller.self_test_ok is yes and ag_keyboard.attested is yes and ag_keyboard.controller.bad_state is no then
                if pk_controller_desynced(ag_keyboard.controller) is no then
                    if pk_controller_attest_fields_ok(ag_keyboard.controller) is no then
                        give back {ok: no, keyboard: ag_keyboard, dropped: 0, applied: no}
                    end
                end
            end
            give back {ok: yes, keyboard: ag_keyboard, dropped: 0, applied: no}
        end
        set ag_gate to keyboard_require_init(ag_keyboard)
        if ag_gate.ok is no then
            give back {ok: no, keyboard: ag_gate.keyboard, dropped: ag_gate.dropped, applied: yes}
        end
        give back {ok: yes, keyboard: ag_gate.keyboard, dropped: ag_gate.dropped, applied: yes}
    end
    to pk_mutation_gate(mg_keyboard)
        if pk_keyboard_shape(mg_keyboard) is no then
            set mg_bad to keyboard_new()
            set mg_bad.bad_state to yes
            set mg_bad.failed_closed to yes
            set mg_bad.dropped to 1
            give back {ok: no, keyboard: mg_bad, reason: "bad_state", dropped: 1}
        end
        set mg_kb to mg_keyboard
        set mg_bad_state to no
        if pk_is_bool(mg_kb.bad_state) is yes then
            if mg_kb.bad_state is yes then
                set mg_bad_state to yes
            end
        else
            if mg_kb.bad_state is not nothing then
                set mg_bad_state to yes
            end
        end
        if mg_bad_state is yes then
            set mg_kb.dropped to pk_sat_add(pk_ensure_count(mg_kb.dropped), 1)
            give back {ok: no, keyboard: mg_kb, reason: "bad_state", dropped: 1}
        end
        set mg_closed to no
        if pk_is_bool(mg_kb.failed_closed) is no then
            set mg_closed to yes
        else
            if mg_kb.failed_closed is yes then
                set mg_closed to yes
            end
        end
        if mg_closed is yes then
            set mg_kb.dropped to pk_sat_add(pk_ensure_count(mg_kb.dropped), 1)
            give back {ok: no, keyboard: mg_kb, reason: "fail_closed", dropped: 1}
        end
        set mg_bad_set to no
        if mg_kb.scancode_set is not 1 and mg_kb.scancode_set is not 2 then
            set mg_bad_set to yes
        end
        if pk_is_bool(mg_kb.set_error) is no then
            set mg_bad_set to yes
        else
            if mg_kb.set_error is yes then
                set mg_bad_set to yes
            end
        end
        if mg_bad_set is yes then
            set mg_kb.dropped to pk_sat_add(pk_ensure_count(mg_kb.dropped), 1)
            give back {ok: no, keyboard: mg_kb, reason: "bad_scancode_set", dropped: 1}
        end
        set mg_gate to pk_keyboard_attest_gate(mg_kb)
        if mg_gate.ok is no then
            give back {ok: no, keyboard: mg_gate.keyboard, reason: "bad_state", dropped: mg_gate.dropped}
        end
        give back {ok: yes, keyboard: mg_gate.keyboard, reason: "ok", dropped: 0}
    end
    to pk_typed_append(ta_keyboard, ta_add)
        set ta_gate to pk_mutation_gate(ta_keyboard)
        set ta_keyboard to ta_gate.keyboard
        if ta_gate.ok is no then
            give back ta_keyboard
        end
        set ta_keyboard to pk_typed_sane(ta_keyboard)
        set ta_clean to pk_ensure_text(ta_add)
        set ta_add_scrub to pk_scrub_text(ta_clean, PS2_TYPED_CAP)
        set ta_clean to ta_add_scrub.text
        if ta_add_scrub.dropped > 0 then
            set ta_keyboard.dropped to pk_sat_add(ta_keyboard.dropped, ta_add_scrub.dropped)
        end
        set ta_typed to ta_keyboard.typed
        set ta_chars to ta_keyboard.typed_chars
        set ta_bytes to ta_keyboard.typed_bytes
        set ta_ascii to ta_keyboard.typed_ascii
        set ta_room to PS2_TYPED_CAP - ta_bytes
        if ta_room < 0 then
            set ta_room to 0
        end
        set ta_capped to pk_cap_text_bytes(ta_clean, ta_room)
        set ta_clipped to pk_text_measure_bytes(ta_clean) - pk_text_measure_bytes(ta_capped)
        if ta_clipped < 0 then
            set ta_clipped to 0
        end
        if ta_clipped > 0 then
            set ta_keyboard.overflow to pk_sat_add(ta_keyboard.overflow, ta_clipped)
            set ta_keyboard.dropped to pk_sat_add(ta_keyboard.dropped, ta_clipped)
        end
        set ta_add_chars to length(ta_capped)
        set ta_add_parsed to pk_bytes_safe(ta_capped)
        if ta_add_parsed.ok is no then
            set ta_bad_loss to pk_text_measure_bytes(ta_capped)
            if ta_bad_loss < 1 then
                set ta_bad_loss to 1
            end
            set ta_keyboard.overflow to pk_sat_add(ta_keyboard.overflow, ta_bad_loss)
            set ta_keyboard.dropped to pk_sat_add(ta_keyboard.dropped, ta_bad_loss)
            set ta_capped to ""
            set ta_add_parsed to pk_bytes_safe(ta_capped)
        end
        set ta_add_bytes to length(ta_add_parsed.bytes)
        set ta_add_ascii to no
        if ta_add_bytes is ta_add_chars then
            set ta_add_ascii to yes
        end
        set ta_result to ta_typed + ta_capped
        set ta_result_chars to ta_chars + ta_add_chars
        set ta_result_bytes to ta_bytes + ta_add_bytes
        set ta_result_ascii to no
        if ta_ascii is yes and ta_add_ascii is yes then
            set ta_result_ascii to yes
        end
        set ta_keyboard.typed to ta_result
        set ta_keyboard.typed_chars to ta_result_chars
        set ta_keyboard.typed_bytes to ta_result_bytes
        set ta_keyboard.typed_ascii to ta_result_ascii
        set ta_keyboard.typed_verified to ta_result
        set ta_keyboard.typed_verified_bytes to ta_result_bytes
        set ta_keyboard.typed_verified_ascii to ta_result_ascii
        give back ta_keyboard
    end
    to pk_queue_admit(qa_keyboard, qa_text)
        set qa_gate to pk_mutation_gate(qa_keyboard)
        set qa_keyboard to qa_gate.keyboard
        if qa_gate.ok is no then
            give back {ok: no, keyboard: qa_keyboard, evicted: no, overflowed: no, dropped: qa_gate.dropped, reason: qa_gate.reason}
        end
        if is_text(qa_text) is no then
            give back {ok: no, keyboard: qa_keyboard, evicted: no, overflowed: no, dropped: 0, reason: "bad_text"}
        end
        set qa_keyboard.dropped to pk_ensure_count(qa_keyboard.dropped)
        set qa_drop_before to qa_keyboard.dropped
        set qa_keyboard.queue to pk_ensure_list(qa_keyboard.queue)
        if length(qa_keyboard.queue) > PS2_QUEUE_CAP then
            set qa_over to length(qa_keyboard.queue) - PS2_QUEUE_CAP
            set qa_head_loss to pk_list_loss_count(qa_keyboard.queue, 0, qa_over)
            set qa_keyboard to pk_queue_drop_head(qa_keyboard, qa_over)
            set qa_keyboard.dropped to pk_sat_add(qa_keyboard.dropped, qa_head_loss)
        end
        set qa_norm to pk_queue_text_normalize(qa_text, PS2_QUEUE_ENTRY_CAP)
        set qa_keyboard to pk_queue_compact(qa_keyboard)
        if qa_norm.dropped > 0 then
            set qa_keyboard.dropped to pk_sat_add(qa_keyboard.dropped, qa_norm.dropped)
        end
        set qa_segments to qa_norm.segments
        if length(qa_segments) < 1 then
            set qa_segments to [""]
        end
        set qa_overflowed to no
        set qa_seg_i to 0
        while qa_seg_i < length(qa_segments)
            set qa_seg to qa_segments[qa_seg_i]
            if length(qa_keyboard.queue) < PS2_QUEUE_CAP then
                set qa_keyboard.queue to push(qa_keyboard.queue, qa_seg)
            else
                set qa_seg_loss to pk_text_loss_count(qa_seg)
                set qa_keyboard.dropped to pk_sat_add(qa_keyboard.dropped, qa_seg_loss)
                set qa_keyboard.overflow to pk_sat_add(qa_keyboard.overflow, qa_seg_loss)
                set qa_overflowed to yes
            end
            set qa_seg_i to qa_seg_i + 1
        end
        set qa_drop_delta to qa_keyboard.dropped - qa_drop_before
        if qa_drop_delta < 0 then
            set qa_drop_delta to 0
        end
        if qa_overflowed is yes then
            give back {ok: yes, keyboard: qa_keyboard, evicted: no, overflowed: yes, dropped: qa_drop_delta, reason: "overflow"}
        end
        give back {ok: yes, keyboard: qa_keyboard, evicted: no, overflowed: no, dropped: qa_drop_delta, reason: "ok"}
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
        if na_code >= length(na_table) or na_code >= 128 then
            give back ""
        end
        set na_index to floor(na_code)
        if is_text(na_table[na_index]) is no then
            give back ""
        end
        set na_entry to na_table[na_index]
        if length(na_entry) > PS2_QUEUE_ENTRY_CAP * 4 then
            give back ""
        end
        set na_entry to pk_cap_text_bytes(na_entry, PS2_QUEUE_ENTRY_CAP * 4)
        set na_fold to pk_text_fold_fullwidth(na_entry)
        if pk_text_is_ascii(na_fold.text) is no then
            give back ""
        end
        set na_text to pk_cap_text(na_fold.text, PS2_QUEUE_ENTRY_CAP)
        if pk_name_entry_has_control(na_text) is yes then
            give back ""
        end
        give back na_text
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
        set k15_keyboard to pk_keyboard_sane_no_tables(k15_keyboard)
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
        if pk_keyboard_shape(k16_keyboard) is no then
            set k16_bad to keyboard_new()
            set k16_bad.failed_closed to yes
            set k16_bad.bad_state to yes
            give back k16_bad
        end
        set k16_keyboard to pk_keyboard_sane_no_tables(k16_keyboard)
        set k16_leds to keyboard_led_byte(k16_keyboard)
        set k16_ctrl to k16_keyboard.controller
        if pk_controller_desynced(k16_ctrl) is yes then
            set k16_keyboard.led_pending to yes
            give back k16_keyboard
        end
        if k16_ctrl.pending is "set_leds" then
            if k16_ctrl.keyboard_enabled is no then
                set k16_keyboard.led_pending to yes
                give back k16_keyboard
            end
            set k16_finish to controller_write_data(k16_ctrl, k16_leds)
            set k16_ctrl to k16_finish.controller
            set k16_keyboard.controller to k16_ctrl
            set k16_keyboard to pk_sync_keyboard_attest_token_fast(k16_keyboard)
            if k16_finish.ok is yes and k16_ctrl.pending is "" then
                set k16_keyboard.leds to k16_leds
                set k16_keyboard.led_writes to pk_sat_add(k16_keyboard.led_writes, 1)
                set k16_keyboard.led_pending to no
            else
                set k16_keyboard.led_pending to yes
            end
            give back k16_keyboard
        end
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
            set k16_keyboard to pk_sync_keyboard_attest_token_fast(k16_keyboard)
            set k16_keyboard.led_pending to yes
            give back k16_keyboard
        end
        set k16_led to controller_write_data(k16_ctrl, k16_leds)
        set k16_ctrl to k16_led.controller
        set k16_keyboard.controller to k16_ctrl
            set k16_keyboard to pk_sync_keyboard_attest_token_fast(k16_keyboard)
        if k16_led.ok is yes and k16_ctrl.pending is "" then
            set k16_keyboard.leds to k16_leds
            set k16_keyboard.led_writes to pk_sat_add(k16_keyboard.led_writes, 1)
            set k16_keyboard.led_pending to no
        else
            set k16_keyboard.led_pending to yes
        end
        give back k16_keyboard
    end
    to pk_decode_core_body(k17_keyboard, k17_raw)
        set k17_keyboard.events to pk_ensure_list(k17_keyboard.events)
        set k17_keyboard.queue to pk_ensure_list(k17_keyboard.queue)
        set k17_keyboard.inbox to pk_ensure_list(k17_keyboard.inbox)
        set k17_keyboard to pk_typed_sane(k17_keyboard)
        set k17_keyboard to pk_pressed_sane(k17_keyboard)
        set k17_keyboard.dropped to pk_ensure_count(k17_keyboard.dropped)
        set k17_keyboard.overflow to pk_ensure_count(k17_keyboard.overflow)
        set k17_keyboard.resyncs to pk_ensure_count(k17_keyboard.resyncs)
        if pk_is_byte(k17_raw) is no then
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, 1)
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_byte"}
        end
        if length(k17_keyboard.events) > PS2_EVENT_CAP then
            set k17_core_event_excess to length(k17_keyboard.events) - PS2_EVENT_CAP
            set k17_keyboard.events to pk_head_list(k17_keyboard.events, PS2_EVENT_CAP)
            set k17_keyboard.overflow to pk_sat_add(k17_keyboard.overflow, k17_core_event_excess)
        end
        if length(k17_keyboard.queue) > PS2_QUEUE_CAP then
            set k17_core_queue_excess to length(k17_keyboard.queue) - PS2_QUEUE_CAP
            set k17_keyboard to pk_queue_drop_head(k17_keyboard, k17_core_queue_excess)
            set k17_keyboard.dropped to pk_sat_add(k17_keyboard.dropped, k17_core_queue_excess)
        end
        set k17_keyboard.queue_index to pk_clamped_index(k17_keyboard.queue_index, length(k17_keyboard.queue))
        if length(k17_keyboard.inbox) > PS2_KBD_INBOX_CAP then
            set k17_core_inbox_excess to length(k17_keyboard.inbox) - PS2_KBD_INBOX_CAP
            set k17_keyboard.inbox to pk_head_list(k17_keyboard.inbox, PS2_KBD_INBOX_CAP)
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, k17_core_inbox_excess)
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
        if k17_keyboard.scancode_set is 2 and k17_ext is yes and k17_code is 18 then
            set k17_keyboard.bytes to pk_sat_add(k17_keyboard.bytes, 1)
            if k17_pressed is yes then
                set k17_keyboard.makes to pk_sat_add(k17_keyboard.makes, 1)
            else
                set k17_keyboard.breaks to pk_sat_add(k17_keyboard.breaks, 1)
            end
            give back {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "print_screen_prefix"}
        end
        set k17_name to keyboard_name(k17_keyboard, k17_code, k17_ext)
        if k17_name is "" then
            set k17_name to "unknown"
            set k17_keyboard.unknown to pk_sat_add(k17_keyboard.unknown, 1)
        end
        if k17_pressed is yes then
            set k17_keyboard.makes to pk_sat_add(k17_keyboard.makes, 1)
        else
            set k17_keyboard.breaks to pk_sat_add(k17_keyboard.breaks, 1)
        end
        set k17_keyboard.bytes to pk_sat_add(k17_keyboard.bytes, 1)
        set k17_was_down to no
        if k17_pressed is yes then
            set k17_was_down to pk_list_has(pk_ensure_list(k17_keyboard.pressed), k17_name)
        end
        set k17_keyboard to pk_pressed_mark(k17_keyboard, k17_name, k17_pressed)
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
        if k17_name is "caps_lock" and k17_pressed is yes and k17_was_down is no then
            set k17_keyboard.caps to not k17_keyboard.caps
            set k17_keyboard to keyboard_sync_leds(k17_keyboard)
        end
        if k17_name is "num_lock" and k17_pressed is yes and k17_was_down is no then
            set k17_keyboard.num to not k17_keyboard.num
            set k17_keyboard.num_explicit to yes
            set k17_keyboard to keyboard_sync_leds(k17_keyboard)
        end
        if k17_name is "scroll_lock" and k17_pressed is yes and k17_was_down is no then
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
            set k17_keyboard.overflow to pk_sat_add(k17_keyboard.overflow, 1)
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
                set k17_keyboard.dropped to pk_sat_add(k17_keyboard.dropped, 1)
                set k17_keyboard.overflow to pk_sat_add(k17_keyboard.overflow, 1)
            end
            if k17_keyboard.typed_bytes < PS2_TYPED_CAP then
                set k17_keyboard to pk_typed_append(k17_keyboard, k17_text)
            else
                set k17_typed_lost to length(k17_text)
                if k17_typed_lost < 1 then
                    set k17_typed_lost to 1
                end
                set k17_keyboard.overflow to pk_sat_add(k17_keyboard.overflow, k17_typed_lost)
            end
        end
        give back {ok: yes, keyboard: k17_keyboard, event: k17_event, text: k17_text, reason: "ok"}
    end
    to pk_decode_core(k17_keyboard, k17_raw)
        give back pk_decode_core_body(k17_keyboard, k17_raw)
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
        set k17_keyboard.dropped to pk_ensure_count(k17_keyboard.dropped)
        set k17_keyboard.overflow to pk_ensure_count(k17_keyboard.overflow)
        set k17_keyboard.resyncs to pk_ensure_count(k17_keyboard.resyncs)
        if length(k17_pending) > PS2_REPLAY_CAP then
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, length(k17_pending))
            set k17_keyboard to pk_decode_clear_pause(k17_keyboard)
            set k17_keyboard.extended to no
            set k17_keyboard.break_pending to no
            give back {ok: no, keyboard: k17_keyboard, event: nothing, events: [], text: "", reason: "replay_cap"}
        end
        set k17_precheck to 0
        set k17_bad_input to no
        while k17_precheck < length(k17_pending)
            if pk_is_byte(k17_pending[k17_precheck]) is no then
                set k17_bad_input to yes
                set k17_precheck to length(k17_pending)
            else
                set k17_precheck to k17_precheck + 1
            end
        end
        if k17_bad_input is yes then
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, length(k17_pending))
            give back {ok: no, keyboard: k17_keyboard, event: nothing, events: [], text: "", reason: "bad_byte"}
        end
        set k17_pending_index to 0
        set k17_replay to []
        set k17_replay_index to 0
        set k17_steps to 0
        set k17_aborted to no
        set k17_step_cap to length(k17_pending) + PS2_PAUSE_CAP * PS2_PAUSE_CAP + 64
        while k17_pending_index < length(k17_pending) or k17_replay_index < length(k17_replay)
            set k17_steps to k17_steps + 1
            if k17_steps > k17_step_cap then
                set k17_discard to length(k17_pending) - k17_pending_index + length(k17_replay) - k17_replay_index
                if k17_discard < 1 then
                    set k17_discard to 1
                end
                set k17_keyboard to pk_note_byte_loss(k17_keyboard, k17_discard)
                set k17_keyboard to pk_decode_clear_pause(k17_keyboard)
                set k17_keyboard.extended to no
                set k17_keyboard.break_pending to no
                set k17_aborted to yes
                set k17_last to {ok: no, keyboard: k17_keyboard, event: nothing, events: k17_events, text: k17_replay_text, reason: "replay_cap", truncated: yes, dropped: k17_discard}
                set k17_pending_index to length(k17_pending)
                set k17_replay_index to length(k17_replay)
            else
                set k17_raw to 0
                if k17_replay_index < length(k17_replay) then
                    set k17_raw to k17_replay[k17_replay_index]
                    set k17_replay_index to k17_replay_index + 1
                else
                    set k17_raw to k17_pending[k17_pending_index]
                    set k17_pending_index to k17_pending_index + 1
                end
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
                        set k17_new_replay to [k17_raw]
                        set k17_tail_i to k17_replay_index
                        while k17_tail_i < length(k17_replay)
                            set k17_new_replay to push(k17_new_replay, k17_replay[k17_tail_i])
                            set k17_tail_i to k17_tail_i + 1
                        end
                        if length(k17_new_replay) > PS2_REPLAY_BUF_CAP then
                            set k17_drop_replay to length(k17_new_replay) - PS2_REPLAY_BUF_CAP
                            set k17_new_replay to pk_head_list(k17_new_replay, PS2_REPLAY_BUF_CAP)
                            set k17_keyboard to pk_note_byte_loss(k17_keyboard, k17_drop_replay)
                        end
                        set k17_replay to k17_new_replay
                        set k17_replay_index to 0
                        set k17_keyboard to pk_decode_clear_pause(k17_keyboard)
                        set k17_last to {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "replay"}
                    end
                else
                    if k17_raw is PS2_PREFIX_PAUSE then
                        set k17_keyboard.pause_buffer to []
                        set k17_pause_seq to pk_pause_sequence(k17_keyboard.scancode_set)
                        set k17_keyboard.pause_expected to k17_pause_seq
                        set k17_keyboard.pause_seq to k17_pause_seq
                        set k17_keyboard.pause_remaining to length(k17_pause_seq)
                        set k17_last to {ok: yes, keyboard: k17_keyboard, event: nothing, text: "", reason: "pause"}
                    else
                        set k17_last to pk_decode_core_body(k17_keyboard, k17_raw)
                        set k17_keyboard to k17_last.keyboard
                        set k17_replay_text to pk_cap_text(k17_replay_text + pk_ensure_text(k17_last.text), PS2_TYPED_CAP)
                        if k17_last.ok is yes and k17_last.event is not nothing then
                            set k17_events to push(k17_events, k17_last.event)
                        end
                    end
                end
            end
        end
        if k17_aborted is yes then
            if length(k17_events) > 0 then
                set k17_last.event to k17_events[length(k17_events) - 1]
            end
            set k17_last.keyboard to k17_keyboard
            set k17_last.events to k17_events
            set k17_last.text to k17_replay_text
            give back k17_last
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
            set k17_bad_kbd to keyboard_new()
            set k17_bad_kbd.bad_state to yes
            set k17_bad_kbd to pk_note_byte_loss(k17_bad_kbd, 1)
            give back {ok: no, keyboard: k17_bad_kbd, event: nothing, text: "", reason: "bad_state"}
        end
        set k17_init_gate to pk_keyboard_attest_gate(k17_keyboard)
        if k17_init_gate.ok is no then
            give back {ok: no, keyboard: k17_init_gate.keyboard, event: nothing, text: "", reason: "bad_state"}
        end
        set k17_keyboard to k17_init_gate.keyboard
        if k17_keyboard.bad_state is not yes and k17_keyboard.bad_state is not no then
            if k17_keyboard.bad_state is nothing then
                set k17_keyboard.bad_state to no
            else
                set k17_keyboard.bad_state to yes
            end
        end
        if k17_keyboard.bad_state is yes then
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, 1)
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_state"}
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
        set k17_pre_desync to pk_controller_desynced(k17_keyboard.controller)
        if k17_pre_desync is yes then
            set k17_keyboard to pk_keyboard_sane(k17_keyboard)
            set k17_keyboard.failed_closed to yes
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, 1)
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_controller_state"}
        end
        set k17_fast to yes
        if k17_keyboard.scancode_set is not 2 then
            set k17_fast to no
        end
        if k17_keyboard.set_error is not no then
            set k17_fast to no
        end
        if k17_keyboard.failed_closed is not no then
            set k17_fast to no
        end
        if k17_keyboard.extended is not no then
            set k17_fast to no
        end
        if k17_keyboard.break_pending is not no then
            set k17_fast to no
        end
        if k17_keyboard.shift is not no then
            set k17_fast to no
        end
        if k17_keyboard.ctrl is not no then
            set k17_fast to no
        end
        if k17_keyboard.alt is not no then
            set k17_fast to no
        end
        if k17_keyboard.left_shift is not no then
            set k17_fast to no
        end
        if k17_keyboard.right_shift is not no then
            set k17_fast to no
        end
        if k17_keyboard.left_ctrl is not no then
            set k17_fast to no
        end
        if k17_keyboard.right_ctrl is not no then
            set k17_fast to no
        end
        if k17_keyboard.left_alt is not no then
            set k17_fast to no
        end
        if k17_keyboard.right_alt is not no then
            set k17_fast to no
        end
        if k17_keyboard.caps is not no then
            set k17_fast to no
        end
        if k17_keyboard.num is not no then
            set k17_fast to no
        end
        if k17_keyboard.num_explicit is not no then
            set k17_fast to no
        end
        if k17_keyboard.scroll is not no then
            set k17_fast to no
        end
        if k17_keyboard.pause_remaining is not 0 then
            set k17_fast to no
        end
        if pk_is_cap(k17_keyboard.queue_index) is no then
            set k17_fast to no
        end
        if is_list(k17_keyboard.pause_expected) is no then
            set k17_fast to no
        else
            if length(k17_keyboard.pause_expected) is not 0 then
                set k17_fast to no
            end
        end
        if is_list(k17_keyboard.pause_buffer) is no then
            set k17_fast to no
        else
            if length(k17_keyboard.pause_buffer) is not 0 then
                set k17_fast to no
            end
        end
        if is_list(k17_keyboard.pause_seq) is no then
            set k17_fast to no
        else
            if length(k17_keyboard.pause_seq) is not 0 then
                set k17_fast to no
            end
        end
        if is_list(k17_keyboard.queue) is no then
            set k17_fast to no
        else
            if length(k17_keyboard.queue) > PS2_QUEUE_CAP then
                set k17_fast to no
            else
                if k17_keyboard.queue_index > length(k17_keyboard.queue) then
                    set k17_fast to no
                end
            end
        end
        if is_list(k17_keyboard.events) is no then
            set k17_fast to no
        else
            if length(k17_keyboard.events) > PS2_EVENT_CAP then
                set k17_fast to no
            end
        end
        if is_list(k17_keyboard.inbox) is no then
            set k17_fast to no
        else
            if length(k17_keyboard.inbox) is not 0 then
                set k17_fast to no
            end
        end
        if pk_typed_fast_ok(k17_keyboard) is no then
            set k17_fast to no
        else
            if k17_keyboard.typed_ascii is not yes then
                set k17_fast to no
            end
        end
        if k17_fast is yes then
            if k17_keyboard.init is not yes and k17_keyboard.init is not no then
                set k17_fast to no
            end
            if k17_keyboard.self_test is not yes and k17_keyboard.self_test is not no then
                set k17_fast to no
            end
            if k17_keyboard.interface_ok is not yes and k17_keyboard.interface_ok is not no then
                set k17_fast to no
            end
            if k17_keyboard.led_pending is not yes and k17_keyboard.led_pending is not no then
                set k17_fast to no
            end
            if k17_keyboard.attested is not yes and k17_keyboard.attested is not no then
                set k17_fast to no
            end
            if is_text(k17_keyboard.init_reason) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.config) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.leds) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.led_writes) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.irqs) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.handled) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.reads) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.resyncs) is no then
                set k17_fast to no
            end
            if pk_is_cap(k17_keyboard.attest_token) is no then
                set k17_fast to no
            end
        end
        if is_number(k17_keyboard.dropped) is no then
            set k17_fast to no
        else
            if k17_keyboard.dropped < 0 or k17_keyboard.dropped > PS2_MASK_CAP then
                set k17_fast to no
            else
                if floor(k17_keyboard.dropped) is not k17_keyboard.dropped then
                    set k17_fast to no
                end
            end
        end
        if is_number(k17_keyboard.unknown) is no then
            set k17_fast to no
        else
            if k17_keyboard.unknown < 0 or k17_keyboard.unknown > PS2_MASK_CAP then
                set k17_fast to no
            else
                if floor(k17_keyboard.unknown) is not k17_keyboard.unknown then
                    set k17_fast to no
                end
            end
        end
        if is_number(k17_keyboard.makes) is no then
            set k17_fast to no
        else
            if k17_keyboard.makes < 0 or k17_keyboard.makes > PS2_MASK_CAP then
                set k17_fast to no
            else
                if floor(k17_keyboard.makes) is not k17_keyboard.makes then
                    set k17_fast to no
                end
            end
        end
        if is_number(k17_keyboard.breaks) is no then
            set k17_fast to no
        else
            if k17_keyboard.breaks < 0 or k17_keyboard.breaks > PS2_MASK_CAP then
                set k17_fast to no
            else
                if floor(k17_keyboard.breaks) is not k17_keyboard.breaks then
                    set k17_fast to no
                end
            end
        end
        if is_number(k17_keyboard.bytes) is no then
            set k17_fast to no
        else
            if k17_keyboard.bytes < 0 or k17_keyboard.bytes > PS2_MASK_CAP then
                set k17_fast to no
            else
                if floor(k17_keyboard.bytes) is not k17_keyboard.bytes then
                    set k17_fast to no
                end
            end
        end
        if is_number(k17_keyboard.overflow) is no then
            set k17_fast to no
        else
            if k17_keyboard.overflow < 0 or k17_keyboard.overflow > PS2_MASK_CAP then
                set k17_fast to no
            else
                if floor(k17_keyboard.overflow) is not k17_keyboard.overflow then
                    set k17_fast to no
                end
            end
        end
        if pk_controller_fast_ok(k17_keyboard.controller) is no then
            set k17_fast to no
        end
        if pk_pressed_fast_ok(k17_keyboard.pressed) is no then
            set k17_fast to no
        end
        if is_number(k17_byte) is no then
            set k17_fast to no
        else
            if floor(k17_byte) is not k17_byte then
                set k17_fast to no
            else
                if k17_byte < 0 then
                    set k17_fast to no
                else
                    if k17_byte >= 128 then
                        set k17_fast to no
                    end
                end
            end
        end
        if k17_fast is yes then
            if is_list(k17_keyboard.set2_names) is no then
                set k17_fast to no
            else
                if k17_byte >= length(k17_keyboard.set2_names) then
                    set k17_fast to no
                end
            end
        end
        if k17_fast is yes then
            set k17_raw to floor(k17_byte)
            set k17_name to k17_keyboard.set2_names[k17_raw]
            if is_text(k17_name) is no then
                set k17_fast to no
            else
                if length(k17_name) is not 1 then
                    set k17_fast to no
                else
                    set k17_parsed to pk_bytes_safe(k17_name)
                    if k17_parsed.ok is no then
                        set k17_fast to no
                    else
                        set k17_nbytes to k17_parsed.bytes
                    end
                    if k17_parsed.ok is yes and length(k17_nbytes) is not 1 then
                        set k17_fast to no
                    else
                        set k17_nbyte0 to k17_nbytes[0]
                        if is_number(k17_nbyte0) is no then
                            set k17_fast to no
                        else
                            if floor(k17_nbyte0) is not k17_nbyte0 then
                                set k17_fast to no
                            else
                                if k17_nbyte0 < 32 or k17_nbyte0 > 126 then
                                    set k17_fast to no
                                end
                            end
                        end
                    end
                end
            end
        end
        if k17_fast is yes then
            set k17_event to {code: k17_raw, raw: k17_raw, name: k17_name, scan_set: 2, pressed: yes, extended: no, shift: no, ctrl: no, alt: no, caps: no, text: k17_name}
            if k17_keyboard.makes < PS2_MASK_CAP then
                set k17_keyboard.makes to k17_keyboard.makes + 1
            end
            if k17_keyboard.bytes < PS2_MASK_CAP then
                set k17_keyboard.bytes to k17_keyboard.bytes + 1
            end
            set k17_has_pressed to no
            set k17_pi to 0
            set k17_plen to length(k17_keyboard.pressed)
            while k17_pi < k17_plen
                if k17_keyboard.pressed[k17_pi] is k17_name then
                    set k17_has_pressed to yes
                    set k17_pi to k17_plen
                else
                    set k17_pi to k17_pi + 1
                end
            end
            if k17_has_pressed is no and k17_plen < 128 then
                set k17_keyboard.pressed to push(k17_keyboard.pressed, k17_name)
            end
            if length(k17_keyboard.events) < PS2_EVENT_CAP then
                set k17_keyboard.events to push(k17_keyboard.events, k17_event)
            else
                if k17_keyboard.overflow < PS2_MASK_CAP then
                    set k17_keyboard.overflow to k17_keyboard.overflow + 1
                end
            end
            set k17_keyboard.last_event to k17_event
            if length(k17_keyboard.queue) < PS2_QUEUE_CAP then
                set k17_keyboard.queue to push(k17_keyboard.queue, k17_name)
            else
                if k17_keyboard.queue_index > 0 then
                    set k17_compacted to pk_tail_list(k17_keyboard.queue, k17_keyboard.queue_index)
                    set k17_compacted to push(k17_compacted, k17_name)
                    set k17_keyboard.queue to k17_compacted
                    set k17_keyboard.queue_index to 0
                else
                    if k17_keyboard.dropped < PS2_MASK_CAP then
                        set k17_keyboard.dropped to k17_keyboard.dropped + 1
                    end
                    if k17_keyboard.overflow < PS2_MASK_CAP then
                        set k17_keyboard.overflow to k17_keyboard.overflow + 1
                    end
                end
            end
            if k17_keyboard.typed_bytes < PS2_TYPED_CAP then
                set k17_keyboard.typed to k17_keyboard.typed + k17_name
                if k17_keyboard.typed_chars < PS2_MASK_CAP then
                    set k17_keyboard.typed_chars to k17_keyboard.typed_chars + 1
                end
                set k17_keyboard.typed_bytes to k17_keyboard.typed_bytes + 1
                set k17_keyboard.typed_verified to k17_keyboard.typed
                set k17_keyboard.typed_verified_bytes to k17_keyboard.typed_bytes
                set k17_keyboard.typed_verified_ascii to yes
            else
                if k17_keyboard.overflow < PS2_MASK_CAP then
                    set k17_keyboard.overflow to k17_keyboard.overflow + 1
                end
            end
            give back {ok: yes, keyboard: k17_keyboard, event: k17_event, events: [k17_event], text: k17_name, reason: "ok"}
        end
        if k17_keyboard.scancode_set is not 1 and k17_keyboard.scancode_set is not 2 then
            set k17_keyboard.scancode_set to PS2_SCANCODE_SET
            set k17_keyboard.set_error to yes
        end
        if pk_is_bool(k17_keyboard.set_error) is no then
            set k17_keyboard.set_error to yes
        end
        if pk_is_bool(k17_keyboard.failed_closed) is no then
            set k17_keyboard.failed_closed to yes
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
        set k17_keyboard.resyncs to pk_ensure_count(k17_keyboard.resyncs)
        if pk_is_byte(k17_byte) is no then
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, 1)
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_byte"}
        end
        if k17_keyboard.set_error is yes then
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, 1)
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_scancode_set"}
        end
        if k17_keyboard.failed_closed is yes then
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, 1)
            give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "fail_closed"}
        end
        if pk_controller_shape(k17_keyboard.controller) is no then
            set k17_keyboard.controller to controller_new()
        else
            if pk_controller_fast_ok(k17_keyboard.controller) is no then
                set k17_keyboard.controller to pk_ensure_controller(k17_keyboard.controller)
                if k17_keyboard.controller.bad_state is yes then
                    set k17_keyboard to pk_note_byte_loss(k17_keyboard, 1)
                    set k17_keyboard.bad_state to yes
                    give back {ok: no, keyboard: k17_keyboard, event: nothing, text: "", reason: "bad_controller_state"}
                end
                if pk_controller_fast_ok(k17_keyboard.controller) is no then
                    set k17_ctrl_drop to controller_pending_output(k17_keyboard.controller)
                    set k17_resync to controller_resync(k17_keyboard.controller)
                    if k17_ctrl_drop > 0 then
                        set k17_resync.dropped to pk_sat_add(k17_resync.dropped, k17_ctrl_drop)
                    end
                    set k17_keyboard.controller to k17_resync
                end
            end
        end
        set k17_keyboard.queue to pk_ensure_list(k17_keyboard.queue)
        set k17_keyboard.events to pk_ensure_list(k17_keyboard.events)
        set k17_keyboard.inbox to pk_ensure_list(k17_keyboard.inbox)
        if length(k17_keyboard.queue) > PS2_QUEUE_CAP then
            set k17_keyboard to pk_keyboard_sane(k17_keyboard)
        end
        if length(k17_keyboard.events) > PS2_EVENT_CAP then
            set k17_event_excess to length(k17_keyboard.events) - PS2_EVENT_CAP
            set k17_keyboard.events to pk_head_list(k17_keyboard.events, PS2_EVENT_CAP)
            set k17_keyboard.overflow to pk_sat_add(k17_keyboard.overflow, k17_event_excess)
        end
        if length(k17_keyboard.inbox) > PS2_KBD_INBOX_CAP then
            set k17_inbox_excess to length(k17_keyboard.inbox) - PS2_KBD_INBOX_CAP
            set k17_keyboard.inbox to pk_head_list(k17_keyboard.inbox, PS2_KBD_INBOX_CAP)
            set k17_keyboard to pk_note_byte_loss(k17_keyboard, k17_inbox_excess)
        end
        set k17_keyboard.queue_index to pk_clamped_index(k17_keyboard.queue_index, length(k17_keyboard.queue))
        set k17_keyboard to pk_typed_sane(k17_keyboard)
        set k17_keyboard to pk_pressed_sane(k17_keyboard)
        set k17_keyboard to pk_pause_sane(k17_keyboard)
        set k17_raw to floor(k17_byte)
        give back pk_decode_replay(k17_keyboard, [k17_raw])
    end
    to pk_keyboard_deliver_sane(k18b_keyboard, k18b_byte)
        if pk_is_byte(k18b_byte) is no then
            set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, 1)
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "bad_byte"}
        end
        set k18b_keyboard.controller to pk_ensure_controller(k18b_keyboard.controller)
        set k18b_ctrl to k18b_keyboard.controller
        set k18b_cap to pk_controller_attest_capture(k18b_ctrl)
        if pk_controller_desynced(k18b_ctrl) is yes then
            set k18b_desync_drop to controller_pending_output(k18b_ctrl) + length(k18b_keyboard.inbox) + 1
            set k18b_ctrl.dropped to pk_sat_add(k18b_ctrl.dropped, k18b_desync_drop)
            set k18b_ctrl.overrun to yes
            set k18b_ctrl.out to []
            set k18b_ctrl.response_flags to []
            set k18b_ctrl.out_index to 0
            set k18b_ctrl.bat_pending to no
            set k18b_ctrl.pending to ""
            set k18b_ctrl.inbuf to 0
            set k18b_ctrl.last_was_command to no
            if k18b_ctrl.bad_state is not yes then
                set k18b_ctrl to pk_controller_attest_finish(k18b_ctrl, k18b_cap)
            end
            set k18b_ctrl to controller_note_irq(k18b_ctrl)
            set k18b_keyboard.controller to k18b_ctrl
            set k18b_keyboard to pk_sync_keyboard_attest_token_fast(k18b_keyboard)
            set k18b_keyboard.inbox to []
            set k18b_keyboard.failed_closed to yes
            set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, k18b_desync_drop)
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "bad_controller_state"}
        end
        if k18b_ctrl.keyboard_enabled is no then
            set k18b_ctrl.dropped to pk_sat_add(k18b_ctrl.dropped, 1)
            if k18b_ctrl.bad_state is not yes then
                set k18b_ctrl to pk_controller_attest_finish(k18b_ctrl, k18b_cap)
            end
            set k18b_keyboard.controller to k18b_ctrl
            set k18b_keyboard to pk_sync_keyboard_attest_token_fast(k18b_keyboard)
            set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, 1)
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "keyboard_disabled"}
        end
        if k18b_keyboard.set_error is yes then
            set k18b_ctrl.dropped to pk_sat_add(k18b_ctrl.dropped, 1)
            if k18b_ctrl.bad_state is not yes then
                set k18b_ctrl to pk_controller_attest_finish(k18b_ctrl, k18b_cap)
            end
            set k18b_keyboard.controller to k18b_ctrl
            set k18b_keyboard to pk_sync_keyboard_attest_token_fast(k18b_keyboard)
            set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, 1)
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "bad_scancode_set"}
        end
        if k18b_keyboard.failed_closed is yes then
            set k18b_ctrl.dropped to pk_sat_add(k18b_ctrl.dropped, 1)
            if k18b_ctrl.bad_state is not yes then
                set k18b_ctrl to pk_controller_attest_finish(k18b_ctrl, k18b_cap)
            end
            set k18b_keyboard.controller to k18b_ctrl
            set k18b_keyboard to pk_sync_keyboard_attest_token_fast(k18b_keyboard)
            set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, 1)
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: "fail_closed"}
        end
        if k18b_keyboard.bad_state is yes or k18b_ctrl.bad_state is yes then
            set k18b_bad_drop to controller_pending_output(k18b_ctrl) + length(k18b_keyboard.inbox) + 1
            set k18b_ctrl.dropped to pk_sat_add(k18b_ctrl.dropped, k18b_bad_drop)
            set k18b_ctrl.out to []
            set k18b_ctrl.response_flags to []
            set k18b_ctrl.out_index to 0
            set k18b_ctrl.bat_pending to no
            set k18b_ctrl.pending to ""
            set k18b_ctrl.inbuf to 0
            set k18b_ctrl.last_was_command to no
            if k18b_ctrl.bad_state is not yes then
                set k18b_ctrl to pk_controller_attest_finish(k18b_ctrl, k18b_cap)
            end
            set k18b_ctrl to controller_note_irq(k18b_ctrl)
            set k18b_keyboard.controller to k18b_ctrl
            set k18b_keyboard to pk_sync_keyboard_attest_token_fast(k18b_keyboard)
            set k18b_keyboard.inbox to []
            set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, k18b_bad_drop)
            set k18b_keyboard.bad_state to yes
            set k18b_reason to "bad_state"
            if k18b_ctrl.bad_state is yes then
                set k18b_reason to "bad_controller_state"
            end
            give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: 0, reason: k18b_reason}
        end
        if controller_has_output(k18b_ctrl) is yes then
            set k18b_keyboard.inbox to pk_ensure_list(k18b_keyboard.inbox)
            if length(k18b_keyboard.inbox) >= PS2_KBD_INBOX_CAP then
                set k18b_ctrl.overrun to yes
                set k18b_ctrl.dropped to pk_sat_add(k18b_ctrl.dropped, 1)
                set k18b_keyboard.controller to k18b_ctrl
                set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, 1)
                give back {ok: no, keyboard: k18b_keyboard, value: 0, irq: controller_irq_line(k18b_ctrl), reason: "overrun"}
            end
            set k18b_keyboard.inbox to push(k18b_keyboard.inbox, floor(k18b_byte))
            set k18b_irq to controller_irq_line(k18b_ctrl)
            give back {ok: yes, keyboard: k18b_keyboard, value: floor(k18b_byte), irq: k18b_irq, reason: "queued"}
        end
        set k18b_before to k18b_ctrl.irqs
        set k18b_received to controller_receive(k18b_ctrl, k18b_byte)
        set k18b_keyboard.controller to k18b_received.controller
        set k18b_keyboard to pk_sync_keyboard_attest_token_fast(k18b_keyboard)
        if k18b_received.ok is yes then
            set k18b_keyboard.irqs to pk_sat_add(k18b_keyboard.irqs, (k18b_received.controller.irqs - k18b_before))
        else
            set k18b_keyboard to pk_note_byte_loss(k18b_keyboard, 1)
        end
        give back {ok: k18b_received.ok, keyboard: k18b_keyboard, value: k18b_received.value, irq: k18b_received.irq, reason: k18b_received.reason}
    end
    to keyboard_raw_deliver(k18r_keyboard, k18r_byte)
        if pk_keyboard_shape(k18r_keyboard) is no then
            set k18r_bad_kbd to keyboard_new()
            set k18r_bad_kbd.bad_state to yes
            set k18r_bad_kbd to pk_note_byte_loss(k18r_bad_kbd, 1)
            give back {ok: no, keyboard: k18r_bad_kbd, value: 0, irq: 0, reason: "bad_state"}
        end
        set k18r_keyboard to pk_keyboard_sane_no_tables(k18r_keyboard)
        give back pk_keyboard_deliver_sane(k18r_keyboard, k18r_byte)
    end
    to keyboard_raw_send_byte(k19r_keyboard, k19r_byte)
        give back keyboard_raw_deliver(k19r_keyboard, k19r_byte)
    end
    to keyboard_raw_send_bytes(k20r_keyboard, k20r_bytes)
        set k20r_keyboard to pk_keyboard_sane(k20r_keyboard)
        set k20r_before_dropped to k20r_keyboard.dropped
        if is_list(k20r_bytes) is no then
            set k20r_keyboard.dropped to pk_sat_add(k20r_keyboard.dropped, 1)
            set k20r_bad_dropped to k20r_keyboard.dropped - k20r_before_dropped
            if k20r_bad_dropped < 0 then
                set k20r_bad_dropped to 0
            end
            give back {ok: no, keyboard: k20r_keyboard, sent: [], results: [], dropped: k20r_bad_dropped, irq: 0, reason: "bad_bytes"}
        end
        set k20r_sent to []
        set k20r_results to []
        set k20r_irq to 0
        set k20r_ok to yes
        set k20r_index to 0
        while k20r_index < length(k20r_bytes)
            if k20r_index >= PS2_KBD_SEND_CAP then
                set k20r_extra to length(k20r_bytes) - k20r_index
                set k20r_keyboard to pk_note_byte_loss(k20r_keyboard, k20r_extra)
                set k20r_ok to no
                set k20r_index to length(k20r_bytes)
            else
                set k20r_b to k20r_bytes[k20r_index]
                set k20r_r to pk_keyboard_deliver_sane(k20r_keyboard, k20r_b)
                set k20r_keyboard to k20r_r.keyboard
                if k20r_r.ok is yes then
                    set k20r_sent to push(k20r_sent, k20r_r.value)
                else
                    set k20r_ok to no
                end
                set k20r_results to push(k20r_results, {ok: k20r_r.ok, value: k20r_r.value, reason: k20r_r.reason})
                if k20r_r.irq is 1 then
                    set k20r_irq to 1
                end
                set k20r_index to k20r_index + 1
            end
        end
        set k20r_dropped to k20r_keyboard.dropped - k20r_before_dropped
        if k20r_dropped < 0 then
            set k20r_dropped to 0
        end
        set k20r_reason to "ok"
        if k20r_ok is no then
            set k20r_reason to "dropped"
        end
        give back {ok: k20r_ok, keyboard: k20r_keyboard, sent: k20r_sent, results: k20r_results, dropped: k20r_dropped, irq: k20r_irq, reason: k20r_reason}
    end
    to keyboard_deliver(k18b_keyboard, k18b_byte)
        if pk_keyboard_shape(k18b_keyboard) is no then
            set k18b_bad_kbd to keyboard_new()
            set k18b_bad_kbd.bad_state to yes
            set k18b_bad_kbd to pk_note_byte_loss(k18b_bad_kbd, 1)
            give back {ok: no, keyboard: k18b_bad_kbd, value: 0, irq: 0, reason: "bad_state"}
        end
        set k18b_init_gate to pk_keyboard_attest_gate(k18b_keyboard)
        if k18b_init_gate.ok is no then
            give back {ok: no, keyboard: k18b_init_gate.keyboard, value: 0, irq: 0, reason: "bad_state"}
        end
        set k18b_keyboard to k18b_init_gate.keyboard
        give back pk_keyboard_deliver_sane(pk_keyboard_sane(k18b_keyboard), k18b_byte)
    end
    to keyboard_send(k18_keyboard, k18_byte)
        give back keyboard_deliver(k18_keyboard, k18_byte)
    end
    to keyboard_send_byte(k19_keyboard, k19_byte)
        give back keyboard_send(k19_keyboard, k19_byte)
    end
    to keyboard_send_bytes(k20_keyboard, k20_bytes)
        if pk_keyboard_shape(k20_keyboard) is no then
            set k20_bad_kbd to keyboard_new()
            set k20_bad_kbd.bad_state to yes
            set k20_bad_kbd to pk_note_byte_loss(k20_bad_kbd, 1)
            give back {ok: no, keyboard: k20_bad_kbd, sent: [], results: [], dropped: 1, irq: 0, reason: "bad_state"}
        end
        set k20_pre_attested to no
        if pk_keyboard_shape(k20_keyboard) is yes then
            if k20_keyboard.attested is yes then
                set k20_pre_attested to yes
            end
        end
        set k20_pre_fields_ok to yes
        if k20_pre_attested is yes then
            if pk_controller_attest_fields_ok(k20_keyboard.controller) is no then
                set k20_pre_fields_ok to no
            end
        end
        set k20_keyboard to pk_keyboard_sane(k20_keyboard)
        if k20_pre_attested is yes and k20_pre_fields_ok is no then
            set k20_keyboard to pk_note_byte_loss(k20_keyboard, 1)
            give back {ok: no, keyboard: k20_keyboard, sent: [], results: [], dropped: 1, irq: 0, reason: "bad_state"}
        end
        if k20_keyboard.attested is yes then
            if pk_controller_attest_fields_ok(k20_keyboard.controller) is no then
                set k20_keyboard to pk_note_byte_loss(k20_keyboard, 1)
                give back {ok: no, keyboard: k20_keyboard, sent: [], results: [], dropped: 1, irq: 0, reason: "bad_state"}
            end
            if pk_count_eq_ct(k20_keyboard.attest_token, k20_keyboard.controller.self_test_token) is no then
                set k20_keyboard to pk_note_byte_loss(k20_keyboard, 1)
                give back {ok: no, keyboard: k20_keyboard, sent: [], results: [], dropped: 1, irq: 0, reason: "bad_state"}
            end
        end
        set k20_init_gate to pk_keyboard_attest_gate(k20_keyboard)
        if k20_init_gate.ok is no then
            give back {ok: no, keyboard: k20_init_gate.keyboard, sent: [], results: [], dropped: k20_init_gate.dropped, irq: 0, reason: "bad_state"}
        end
        set k20_keyboard to k20_init_gate.keyboard
        set k20_before_dropped to k20_keyboard.dropped
        if is_list(k20_bytes) is no then
            set k20_keyboard.dropped to pk_sat_add(k20_keyboard.dropped, 1)
            set k20_bad_dropped to k20_keyboard.dropped - k20_before_dropped
            if k20_bad_dropped < 0 then
                set k20_bad_dropped to 0
            end
            give back {ok: no, keyboard: k20_keyboard, sent: [], results: [], dropped: k20_bad_dropped, irq: 0, reason: "bad_bytes"}
        end
        set k20_sent to []
        set k20_results to []
        set k20_irq to 0
        set k20_ok to yes
        set k20_index to 0
        while k20_index < length(k20_bytes)
            if k20_index >= PS2_KBD_SEND_CAP then
                set k20_extra to length(k20_bytes) - k20_index
                set k20_keyboard to pk_note_byte_loss(k20_keyboard, k20_extra)
                set k20_ok to no
                set k20_index to length(k20_bytes)
            else
                set k20_b to k20_bytes[k20_index]
                if k20_keyboard.bad_state is no and k20_keyboard.failed_closed is no and k20_keyboard.set_error is no and k20_keyboard.controller.keyboard_enabled is no then
                    set k20_ctrl to k20_keyboard.controller
                    set k20_ctrl.dropped to pk_sat_add(k20_ctrl.dropped, 1)
                    set k20_keyboard.controller to k20_ctrl
                    set k20_keyboard to pk_note_byte_loss(k20_keyboard, 1)
                    set k20_ok to no
                    set k20_results to push(k20_results, {ok: no, value: 0, reason: "keyboard_disabled"})
                else
                    set k20_r to pk_keyboard_deliver_sane(k20_keyboard, k20_b)
                    set k20_keyboard to k20_r.keyboard
                    if k20_r.ok is yes then
                        set k20_sent to push(k20_sent, k20_r.value)
                    else
                        set k20_ok to no
                    end
                    set k20_results to push(k20_results, {ok: k20_r.ok, value: k20_r.value, reason: k20_r.reason})
                    if k20_r.irq is 1 then
                        set k20_irq to 1
                    end
                end
                set k20_index to k20_index + 1
            end
        end
        set k20_dropped to k20_keyboard.dropped - k20_before_dropped
        if k20_dropped < 0 then
            set k20_dropped to 0
        end
        set k20_reason to "ok"
        if k20_ok is no then
            set k20_reason to "dropped"
        end
        give back {ok: k20_ok, keyboard: k20_keyboard, sent: k20_sent, results: k20_results, dropped: k20_dropped, irq: k20_irq, reason: k20_reason}
    end
    to keyboard_pending(k21_keyboard)
        set k21_keyboard to pk_keyboard_sane_no_tables(k21_keyboard)
        give back controller_pending_output(k21_keyboard.controller) + length(k21_keyboard.inbox)
    end
    to keyboard_has_irq(k22_keyboard)
        set k22_keyboard to pk_keyboard_sane_no_tables(k22_keyboard)
        if length(k22_keyboard.inbox) > 0 then
            if k22_keyboard.controller.irq_enabled is yes and k22_keyboard.controller.keyboard_enabled is yes then
                give back 1
            end
        end
        give back controller_irq_line(k22_keyboard.controller)
    end
    to pk_keyboard_irq_impl(k23_keyboard)
        set k23_events to []
        set k23_text to ""
        set k23_count to 0
        set k23_had to no
        set k23_pre_desync to no
        set k23_pre_out to []
        set k23_pre_bat to no
        set k23_pre_inbox_len to 0
        set k23_pre_raw_index to 0
        set k23_pre_failed to no
        set k23_raw_disabled to no
        set k23_raw_bad to no
        set k23_snap to {ok: no, self_test_ok: no, seq: 0, token: 0, tag: [], nonce: "", cap_tag: [], seal: 0}
        if pk_keyboard_shape(k23_keyboard) is yes then
            set k23_snap to pk_controller_attest_snapshot(k23_keyboard.controller)
        end
        if pk_keyboard_shape(k23_keyboard) is yes then
            if pk_controller_schema_ok(k23_keyboard.controller) is yes then
                if k23_keyboard.controller.keyboard_enabled is no then
                    set k23_raw_disabled to yes
                end
                if k23_keyboard.controller.bad_state is yes then
                    set k23_raw_bad to yes
                end
            end
            if pk_controller_record_shape(k23_keyboard.controller) is yes then
                if k23_keyboard.controller.bad_state is yes then
                    set k23_raw_bad to yes
                end
                if pk_controller_complete(k23_keyboard.controller) is yes then
                    if k23_keyboard.controller.keyboard_enabled is no and k23_keyboard.controller.bad_state is no and k23_raw_disabled is no then
                        set k23_dis_probe to pk_controller_shallow_copy(k23_keyboard.controller)
                        set k23_dis_probe to pk_controller_attest_preclear(k23_dis_probe)
                        set k23_dis_probe to pk_controller_sane(k23_dis_probe)
                        if k23_dis_probe.bad_state is no and k23_dis_probe.keyboard_enabled is no then
                            set k23_raw_disabled to yes
                        end
                    end
                    set k23_pre_desync to pk_controller_desynced(k23_keyboard.controller)
                    if k23_pre_desync is yes then
                        set k23_pre_raw to k23_keyboard.controller
                        if is_list(k23_pre_raw.out) is yes then
                            set k23_pre_out to k23_pre_raw.out
                        end
                        set k23_pre_raw_index to pk_clamped_index(k23_pre_raw.out_index, length(k23_pre_out))
                        if pk_is_count(k23_pre_raw.irq_level) is yes then
                            if k23_pre_raw.irq_level > 0 then
                            end
                        end
                        if k23_keyboard.failed_closed is yes then
                            set k23_pre_failed to yes
                        end
                        if k23_pre_raw.bat_pending is yes then
                            set k23_pre_bat to yes
                        end
                        if is_list(k23_keyboard.inbox) is yes then
                            set k23_pre_inbox_len to length(k23_keyboard.inbox)
                        end
                    end
                end
            end
        end
        if k23_raw_disabled is yes and k23_snap.ok is not yes then
            if pk_controller_record_shape(k23_keyboard.controller) is yes and pk_controller_complete(k23_keyboard.controller) is yes then
                set k23_dis_clean to pk_controller_shallow_copy(k23_keyboard.controller)
                set k23_dis_clean to pk_controller_attest_preclear(k23_dis_clean)
                set k23_keyboard.controller to k23_dis_clean
            end
        end
        if k23_pre_desync is yes and k23_raw_bad is no then
            if pk_controller_record_shape(k23_keyboard.controller) is yes and pk_controller_complete(k23_keyboard.controller) is yes then
                set k23_des_clean to pk_controller_shallow_copy(k23_keyboard.controller)
                set k23_des_clean.out to []
                set k23_des_clean.response_flags to []
                set k23_des_clean.out_index to 0
                set k23_des_clean.bat_pending to no
                set k23_des_clean.pending to ""
                set k23_des_clean.inbuf to 0
                set k23_des_clean.last_was_command to no
                set k23_keyboard.controller to k23_des_clean
            end
        end
        set k23_keyboard to pk_keyboard_sane(k23_keyboard)
        set k23_ctrl to k23_keyboard.controller
        set k23_cap to pk_controller_attest_capture(k23_ctrl)
        if k23_pre_desync is yes then
            set k23_pre_pending to length(k23_pre_out) - k23_pre_raw_index
            if k23_pre_pending < 0 then
                set k23_pre_pending to 0
            end
            if k23_pre_bat is yes then
                set k23_pre_pending to k23_pre_pending + 1
            end
            set k23_pre_loss to k23_pre_pending + k23_pre_inbox_len
            if k23_pre_loss > 0 then
                set k23_ctrl.dropped to pk_sat_add(k23_ctrl.dropped, k23_pre_loss)
            end
            set k23_ctrl.overrun to yes
            set k23_ctrl.out to []
            set k23_ctrl.response_flags to []
            set k23_ctrl.out_index to 0
            set k23_ctrl.bat_pending to no
            set k23_ctrl.pending to ""
            set k23_ctrl.inbuf to 0
            set k23_ctrl.last_was_command to no
            if k23_snap.ok is yes then
                set k23_ctrl to pk_controller_attest_restore(k23_ctrl, k23_snap)
                if pk_controller_attest_fields_ok(k23_ctrl) is yes then
                    set k23_ctrl.overrun to no
                    set k23_keyboard.controller to k23_ctrl
                    set k23_keyboard.attested to yes
                    set k23_keyboard.attest_token to k23_ctrl.self_test_token
                    set k23_keyboard.bad_state to no
                end
            end
            set k23_cap to pk_controller_attest_capture(k23_ctrl)
            set k23_ctrl to pk_controller_attest_finish(k23_ctrl, k23_cap)
            set k23_ctrl to controller_note_irq(k23_ctrl)
            set k23_keyboard.controller to k23_ctrl
            set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
            set k23_desync_dropped to k23_pre_pending + k23_pre_inbox_len
            if k23_desync_dropped > 0 then
                set k23_keyboard to pk_note_byte_loss(k23_keyboard, k23_desync_dropped)
            else
                set k23_keyboard to pk_resync_modifiers_core(k23_keyboard)
                set k23_keyboard.resyncs to pk_sat_add(k23_keyboard.resyncs, 1)
            end
            set k23_keyboard.inbox to []
            set k23_keyboard.failed_closed to yes
            give back {ok: no, keyboard: k23_keyboard, events: [], text: "", count: 0, irq: keyboard_has_irq(k23_keyboard), reason: "bad_controller_state"}
        end
        if k23_raw_disabled is yes and k23_raw_bad is no and k23_ctrl.keyboard_enabled is no and k23_ctrl.bad_state is no and k23_keyboard.bad_state is no then
            set k23_disabled_dropped to controller_pending_output(k23_ctrl) + length(k23_keyboard.inbox)
            set k23_ctrl.dropped to pk_sat_add(k23_ctrl.dropped, k23_disabled_dropped)
            set k23_keyboard to pk_note_byte_loss(k23_keyboard, k23_disabled_dropped)
            if k23_disabled_dropped <= 0 then
                set k23_keyboard to pk_resync_modifiers_core(k23_keyboard)
                set k23_keyboard.resyncs to pk_sat_add(k23_keyboard.resyncs, 1)
            end
            set k23_ctrl.out to []
            set k23_ctrl.response_flags to []
            set k23_ctrl.out_index to 0
            set k23_ctrl.bat_pending to no
            set k23_ctrl.overrun to no
            set k23_ctrl.pending to ""
            set k23_ctrl.inbuf to 0
            set k23_ctrl.last_was_command to no
            set k23_ctrl.bad_state to no
            set k23_keyboard.bad_state to no
            if k23_snap.ok is yes then
                set k23_ctrl to pk_controller_attest_restore(k23_ctrl, k23_snap)
                if pk_controller_attest_fields_ok(k23_ctrl) is yes then
                    set k23_ctrl.bad_state to no
                    set k23_ctrl.overrun to no
                    set k23_keyboard.controller to k23_ctrl
                    set k23_keyboard.attested to yes
                    set k23_keyboard.attest_token to k23_ctrl.self_test_token
                    set k23_keyboard.bad_state to no
                end
            end
            set k23_cap to pk_controller_attest_capture(k23_ctrl)
            set k23_ctrl to pk_controller_attest_finish(k23_ctrl, k23_cap)
            set k23_ctrl to controller_note_irq(k23_ctrl)
            set k23_keyboard.controller to k23_ctrl
            set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
            set k23_keyboard.inbox to []
            give back {ok: no, keyboard: k23_keyboard, events: [], text: "", count: 0, irq: keyboard_has_irq(k23_keyboard), reason: "keyboard_disabled"}
        end
        if k23_ctrl.bad_state is yes or k23_keyboard.bad_state is yes then
            set k23_bad_dropped to controller_pending_output(k23_ctrl) + length(k23_keyboard.inbox)
            set k23_ctrl.dropped to pk_sat_add(k23_ctrl.dropped, k23_bad_dropped)
            set k23_keyboard to pk_note_byte_loss(k23_keyboard, k23_bad_dropped)
            set k23_ctrl.out to []
            set k23_ctrl.response_flags to []
            set k23_ctrl.out_index to 0
            set k23_ctrl.bat_pending to no
            set k23_ctrl.overrun to no
            set k23_ctrl.pending to ""
            set k23_ctrl.inbuf to 0
            set k23_ctrl.last_was_command to no
            set k23_ctrl to pk_controller_attest_finish(k23_ctrl, k23_cap)
            set k23_ctrl to controller_note_irq(k23_ctrl)
            set k23_keyboard.controller to k23_ctrl
            set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
            set k23_keyboard.inbox to []
            give back {ok: no, keyboard: k23_keyboard, events: [], text: "", count: 0, irq: keyboard_has_irq(k23_keyboard), reason: "bad_controller_state"}
        end
        if k23_ctrl.keyboard_enabled is no then
            set k23_disabled_dropped to controller_pending_output(k23_ctrl) + length(k23_keyboard.inbox)
            set k23_ctrl.dropped to pk_sat_add(k23_ctrl.dropped, k23_disabled_dropped)
            set k23_keyboard to pk_note_byte_loss(k23_keyboard, k23_disabled_dropped)
            if k23_disabled_dropped <= 0 then
                set k23_keyboard to pk_resync_modifiers_core(k23_keyboard)
                set k23_keyboard.resyncs to pk_sat_add(k23_keyboard.resyncs, 1)
            end
            set k23_ctrl.out to []
            set k23_ctrl.response_flags to []
            set k23_ctrl.out_index to 0
            set k23_ctrl.bat_pending to no
            set k23_ctrl.overrun to no
            set k23_ctrl.pending to ""
            set k23_ctrl.inbuf to 0
            set k23_ctrl.last_was_command to no
            if k23_snap.ok is yes then
                set k23_ctrl to pk_controller_attest_restore(k23_ctrl, k23_snap)
                if pk_controller_attest_fields_ok(k23_ctrl) is yes then
                    set k23_ctrl.bad_state to no
                    set k23_ctrl.overrun to no
                    set k23_keyboard.controller to k23_ctrl
                    set k23_keyboard.attested to yes
                    set k23_keyboard.attest_token to k23_ctrl.self_test_token
                    set k23_keyboard.bad_state to no
                end
            end
            set k23_cap to pk_controller_attest_capture(k23_ctrl)
            set k23_ctrl to pk_controller_attest_finish(k23_ctrl, k23_cap)
            set k23_ctrl to controller_note_irq(k23_ctrl)
            set k23_keyboard.controller to k23_ctrl
            set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
            set k23_keyboard.inbox to []
            give back {ok: no, keyboard: k23_keyboard, events: [], text: "", count: 0, irq: keyboard_has_irq(k23_keyboard), reason: "keyboard_disabled"}
        end
        if k23_keyboard.set_error is yes or k23_keyboard.failed_closed is yes then
            set k23_closed to "fail_closed"
            if k23_keyboard.set_error is yes then
                set k23_closed to "bad_scancode_set"
            end
            set k23_closed_dropped to controller_pending_output(k23_ctrl) + length(k23_keyboard.inbox)
            set k23_ctrl.dropped to pk_sat_add(k23_ctrl.dropped, k23_closed_dropped)
            set k23_keyboard to pk_note_byte_loss(k23_keyboard, k23_closed_dropped)
            if k23_closed_dropped <= 0 then
                set k23_keyboard to pk_resync_modifiers_core(k23_keyboard)
                set k23_keyboard.resyncs to pk_sat_add(k23_keyboard.resyncs, 1)
            end
            set k23_ctrl.out to []
            set k23_ctrl.response_flags to []
            set k23_ctrl.out_index to 0
            set k23_ctrl.bat_pending to no
            set k23_ctrl.overrun to no
            set k23_ctrl.pending to ""
            set k23_ctrl.inbuf to 0
            set k23_ctrl.last_was_command to no
            set k23_ctrl to pk_controller_attest_finish(k23_ctrl, k23_cap)
            set k23_ctrl to controller_note_irq(k23_ctrl)
            set k23_keyboard.controller to k23_ctrl
            set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
            set k23_keyboard.inbox to []
            give back {ok: no, keyboard: k23_keyboard, events: [], text: "", count: 0, irq: keyboard_has_irq(k23_keyboard), reason: k23_closed}
        end
        set k23_inbox to k23_keyboard.inbox
        set k23_keyboard.inbox to []
        set k23_inbox_index to 0
        set k23_drain_iters to 0
        set k23_drain_cap to length(k23_inbox) * 4 + PS2_OUT_CAP * 4 + 16
        set k23_drain_stop to no
        if controller_has_output(k23_keyboard.controller) is yes or length(k23_inbox) > 0 then
            set k23_had to yes
        end
        while (controller_has_output(k23_keyboard.controller) is yes or k23_inbox_index < length(k23_inbox)) and k23_drain_stop is no
            set k23_drain_iters to k23_drain_iters + 1
            if k23_drain_iters > k23_drain_cap then
                set k23_drain_stop to yes
            else
                set k23_before_has to controller_has_output(k23_keyboard.controller)
                set k23_before_pending to controller_pending_output(k23_keyboard.controller)
                set k23_before_inbox to k23_inbox_index
                set k23_progress to no
                if controller_has_output(k23_keyboard.controller) is no then
                    if k23_inbox_index < length(k23_inbox) then
                        set k23_byte to k23_inbox[k23_inbox_index]
                        set k23_inbox_index to k23_inbox_index + 1
                        set k23_progress to yes
                        set k23_before to k23_keyboard.controller.irqs
                        set k23_deliver to controller_receive(k23_keyboard.controller, k23_byte)
                        set k23_keyboard.controller to k23_deliver.controller
                        set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
                        if k23_deliver.ok is yes then
                            set k23_keyboard.irqs to pk_sat_add(k23_keyboard.irqs, (k23_deliver.controller.irqs - k23_before))
                        else
                            set k23_keyboard to pk_note_byte_loss(k23_keyboard, 1)
                        end
                    end
                end
                set k23_read_no_progress to no
                if controller_has_output(k23_keyboard.controller) is yes then
                    set k23_read to controller_read_data(k23_keyboard.controller)
                    set k23_keyboard.controller to k23_read.controller
                    set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
                    if k23_read.ok is no and controller_has_output(k23_keyboard.controller) is yes then
                        set k23_read_no_progress to yes
                    end
                    if k23_read.ok is yes then
                        set k23_progress to yes
                        if k23_read.response is not yes then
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
                if k23_read_no_progress is yes then
                    set k23_drain_stop to yes
                else
                    if k23_progress is no then
                        set k23_drain_stop to yes
                    else
                        if k23_before_has is yes and k23_inbox_index is k23_before_inbox then
                            if controller_has_output(k23_keyboard.controller) is yes then
                                set k23_after_pending to controller_pending_output(k23_keyboard.controller)
                                if k23_after_pending >= k23_before_pending then
                                    set k23_drain_stop to yes
                                end
                            end
                        end
                    end
                end
            end
        end
        if k23_drain_stop is yes then
            set k23_stuck_pending to controller_pending_output(k23_keyboard.controller)
            if k23_inbox_index < length(k23_inbox) then
                set k23_stuck_pending to k23_stuck_pending + (length(k23_inbox) - k23_inbox_index)
            end
            if k23_stuck_pending < 1 then
                set k23_stuck_pending to 1
            end
            set k23_cap_stuck to pk_controller_attest_capture(k23_keyboard.controller)
            set k23_ctrl_stuck to k23_keyboard.controller
            if pk_controller_record_shape(k23_ctrl_stuck) is yes then
                set k23_ctrl_stuck.dropped to pk_sat_add(k23_ctrl_stuck.dropped, k23_stuck_pending)
                set k23_ctrl_stuck.out to []
                set k23_ctrl_stuck.response_flags to []
                set k23_ctrl_stuck.out_index to 0
                set k23_ctrl_stuck.bat_pending to no
                set k23_ctrl_stuck.pending to ""
                set k23_ctrl_stuck.inbuf to 0
                set k23_ctrl_stuck.last_was_command to no
                set k23_ctrl_stuck.overrun to yes
                set k23_ctrl_stuck to pk_controller_attest_finish(k23_ctrl_stuck, k23_cap_stuck)
                set k23_ctrl_stuck to controller_note_irq(k23_ctrl_stuck)
                set k23_keyboard.controller to k23_ctrl_stuck
            end
            set k23_keyboard to pk_note_byte_loss(k23_keyboard, k23_stuck_pending)
            set k23_keyboard.failed_closed to yes
            set k23_keyboard.inbox to []
            set k23_inbox_index to length(k23_inbox)
            set k23_keyboard to pk_sync_keyboard_attest_token_fast(k23_keyboard)
        end
        set k23_keyboard.controller to controller_note_irq(k23_keyboard.controller)
        set k23_keyboard to keyboard_sync_leds(k23_keyboard)
        if k23_had is yes then
            set k23_keyboard.handled to pk_sat_add(k23_keyboard.handled, 1)
        end
        give back {ok: yes, keyboard: k23_keyboard, events: k23_events, text: k23_text, count: k23_count, irq: keyboard_has_irq(k23_keyboard), reason: "ok"}
    end
    to keyboard_irq(k23_keyboard)
        if pk_keyboard_shape(k23_keyboard) is no then
            set k23_bad_kbd to keyboard_new()
            set k23_bad_kbd.bad_state to yes
            set k23_bad_kbd to pk_note_byte_loss(k23_bad_kbd, 1)
            give back {ok: no, keyboard: k23_bad_kbd, events: [], text: "", count: 0, irq: 0, reason: "bad_state"}
        end
        set k23_init_gate to pk_keyboard_attest_gate(k23_keyboard)
        if k23_init_gate.ok is no then
            give back {ok: no, keyboard: k23_init_gate.keyboard, events: [], text: "", count: 0, irq: 0, reason: "bad_state"}
        end
        set k23_keyboard to k23_init_gate.keyboard
        give back pk_keyboard_irq_impl(k23_keyboard)
    end
    to keyboard_raw_irq(k23r_keyboard)
        if pk_keyboard_shape(k23r_keyboard) is no then
            set k23r_bad_kbd to keyboard_new()
            set k23r_bad_kbd.bad_state to yes
            set k23r_bad_kbd to pk_note_byte_loss(k23r_bad_kbd, 1)
            give back {ok: no, keyboard: k23r_bad_kbd, events: [], text: "", count: 0, irq: 0, reason: "bad_state"}
        end
        set k23r_keyboard to pk_keyboard_sane(k23r_keyboard)
        give back pk_keyboard_irq_impl(k23r_keyboard)
    end
    to pk_keyboard_discard_buffered(db_keyboard)
        set db_queue to pk_ensure_list(db_keyboard.queue)
        set db_loss to pk_list_loss_count(db_queue, 0, length(db_queue))
        set db_inbox to pk_ensure_list(db_keyboard.inbox)
        if length(db_inbox) > 0 then
            set db_loss to pk_sat_add(db_loss, length(db_inbox))
        end
        set db_ctrl to db_keyboard.controller
        if pk_controller_record_shape(db_ctrl) is yes then
            set db_cap to pk_controller_attest_capture(db_ctrl)
            set db_pending to controller_pending_output(db_ctrl)
            set db_ctrl.dropped to pk_sat_add(db_ctrl.dropped, db_pending)
            if db_pending > 0 then
                set db_loss to pk_sat_add(db_loss, db_pending)
            end
            set db_ctrl.out to []
            set db_ctrl.response_flags to []
            set db_ctrl.out_index to 0
            set db_ctrl.pending to ""
            set db_ctrl.inbuf to 0
            set db_ctrl.bat_pending to no
            set db_ctrl.last_was_command to no
            set db_ctrl to pk_controller_attest_finish(db_ctrl, db_cap)
            set db_ctrl to controller_note_irq(db_ctrl)
            set db_keyboard.controller to db_ctrl
        else
            set db_keyboard.controller to controller_new()
        end
        set db_keyboard.queue to []
        set db_keyboard.queue_index to 0
        set db_keyboard.inbox to []
        if db_loss > 0 then
            set db_keyboard.dropped to pk_sat_add(db_keyboard.dropped, db_loss)
        end
        set db_keyboard to pk_sync_keyboard_attest_token_fast(db_keyboard)
        give back db_keyboard
    end
    to pk_keyboard_read_gate(rg_keyboard)
        if pk_keyboard_shape(rg_keyboard) is no then
            set rg_bad to keyboard_new()
            set rg_bad.bad_state to yes
            set rg_bad.failed_closed to yes
            set rg_bad.dropped to 1
            give back {ok: no, keyboard: rg_bad, reason: "bad_state"}
        end
        set rg_kb to pk_keyboard_sane_no_tables(rg_keyboard)
        set rg_reason to ""
        if rg_kb.bad_state is yes then
            set rg_reason to "bad_state"
        else
            if rg_kb.failed_closed is yes then
                set rg_reason to "fail_closed"
            else
                if rg_kb.set_error is yes or (rg_kb.scancode_set is not 1 and rg_kb.scancode_set is not 2) then
                    set rg_reason to "bad_scancode_set"
                end
            end
        end
        if rg_reason is not "" then
            set rg_kb to pk_keyboard_discard_buffered(rg_kb)
            give back {ok: no, keyboard: rg_kb, reason: rg_reason}
        end
        give back {ok: yes, keyboard: rg_kb, reason: "ok"}
    end
    to pk_utf8_split_first(sf_value)
        if is_text(sf_value) is no then
            give back {char: "", rest: ""}
        end
        set sf_text to sf_value
        if sf_text is "" then
            give back {char: "", rest: ""}
        end
        set sf_parsed to pk_bytes_safe(sf_text)
        if sf_parsed.ok is no then
            give back {char: "", rest: ""}
        end
        set sf_bytes to sf_parsed.bytes
        if length(sf_bytes) is 0 then
            give back {char: "", rest: ""}
        end
        set sf_step to pk_utf8_step(sf_bytes, 0)
        if sf_step.valid is no then
            give back {char: "", rest: ""}
        end
        set sf_char_parsed to pk_text_from_bytes_safe(take(sf_bytes, sf_step.step))
        if sf_char_parsed.ok is no then
            give back {char: "", rest: ""}
        end
        set sf_rest_parsed to pk_text_from_bytes_safe(pk_tail_list(sf_bytes, sf_step.step))
        if sf_rest_parsed.ok is no then
            give back {char: "", rest: ""}
        end
        give back {char: sf_char_parsed.text, rest: sf_rest_parsed.text}
    end
    to keyboard_read_char(k24_keyboard)
        set k24_gate to pk_keyboard_read_gate(k24_keyboard)
        set k24_keyboard to k24_gate.keyboard
        if k24_gate.ok is no then
            give back {ok: no, keyboard: k24_keyboard, text: "", newline: no, reason: k24_gate.reason}
        end
        set k24_total to length(k24_keyboard.queue)
        set k24_index to pk_clamped_index(k24_keyboard.queue_index, k24_total)
        set k24_keyboard.queue_index to k24_index
        if k24_index >= k24_total then
            set k24_keyboard.queue to []
            set k24_keyboard.queue_index to 0
            give back {ok: no, keyboard: k24_keyboard, text: "", newline: no, reason: "empty"}
        end
        set k24_entry to k24_keyboard.queue[k24_index]
        if is_text(k24_entry) is no then
            set k24_keyboard.dropped to pk_sat_add(k24_keyboard.dropped, 1)
            set k24_index to k24_index + 1
            set k24_keyboard.queue_index to k24_index
            set k24_keyboard.reads to pk_sat_add(k24_keyboard.reads, 1)
            if k24_index >= k24_total then
                set k24_keyboard.queue to []
                set k24_keyboard.queue_index to 0
            else
                if k24_index * 2 >= k24_total then
                    set k24_keyboard to pk_queue_compact(k24_keyboard)
                end
            end
            give back {ok: no, keyboard: k24_keyboard, text: "", newline: no, reason: "bad_queue_entry"}
        end
        set k24_keyboard to pk_queue_sanitize_entry(k24_keyboard, k24_index)
        set k24_total to length(k24_keyboard.queue)
        set k24_index to pk_clamped_index(k24_index, k24_total)
        set k24_keyboard.queue_index to k24_index
        if k24_index >= k24_total then
            set k24_keyboard.queue to []
            set k24_keyboard.queue_index to 0
            set k24_keyboard.reads to pk_sat_add(k24_keyboard.reads, 1)
            give back {ok: no, keyboard: k24_keyboard, text: "", newline: no, reason: "bad_queue_entry"}
        end
        set k24_entry to k24_keyboard.queue[k24_index]
        if k24_entry is "" then
            set k24_index to k24_index + 1
            set k24_keyboard.queue_index to k24_index
            set k24_keyboard.reads to pk_sat_add(k24_keyboard.reads, 1)
            if k24_index >= k24_total then
                set k24_keyboard.queue to []
                set k24_keyboard.queue_index to 0
            else
                if k24_index * 2 >= k24_total then
                    set k24_keyboard to pk_queue_compact(k24_keyboard)
                end
            end
            give back {ok: no, keyboard: k24_keyboard, text: "", newline: no, reason: "empty_entry"}
        end
        if pk_text_within_bytes(k24_entry, PS2_QUEUE_ENTRY_CAP) is no then
            set k24_entry to pk_cap_text_bytes(k24_entry, PS2_QUEUE_ENTRY_CAP)
            set k24_keyboard.dropped to pk_sat_add(k24_keyboard.dropped, 1)
        end
        set k24_entry_text to pk_ensure_text(k24_entry)
        set k24_split to pk_utf8_split_first(k24_entry_text)
        set k24_char to k24_split.char
        set k24_rest to k24_split.rest
        set k24_keyboard.reads to pk_sat_add(k24_keyboard.reads, 1)
        if k24_rest is not "" then
            set k24_keyboard.queue to pk_list_set(k24_keyboard.queue, k24_index, k24_rest)
            set k24_keyboard.queue_index to k24_index
        else
            set k24_index to k24_index + 1
            set k24_keyboard.queue_index to k24_index
            if k24_index >= k24_total then
                set k24_keyboard.queue to []
                set k24_keyboard.queue_index to 0
            else
                if k24_index * 2 >= k24_total then
                    set k24_keyboard to pk_queue_compact(k24_keyboard)
                end
            end
        end
        set k24_newline to no
        if k24_char is "\n" then
            set k24_newline to yes
        end
        give back {ok: yes, keyboard: k24_keyboard, text: k24_char, newline: k24_newline, reason: "ok"}
    end
    to keyboard_read_line(k25_keyboard)
        set k25_gate to pk_keyboard_read_gate(k25_keyboard)
        set k25_keyboard to k25_gate.keyboard
        if k25_gate.ok is no then
            give back {ok: no, keyboard: k25_keyboard, text: "", truncated: no, reason: k25_gate.reason}
        end
        set k25_total to length(k25_keyboard.queue)
        set k25_start to pk_clamped_index(k25_keyboard.queue_index, k25_total)
        set k25_keyboard.queue_index to k25_start
        if k25_start >= k25_total then
            set k25_keyboard.queue to []
            set k25_keyboard.queue_index to 0
            give back {ok: no, keyboard: k25_keyboard, text: "", truncated: no, reason: "empty"}
        end
        set k25_index to k25_start
        set k25_found to no
        set k25_newline to 0
        set k25_scan_damaged to no
        set k25_scan_iters to 0
        set k25_scan_cap to k25_total * 4 + PS2_QUEUE_CAP + 8
        while k25_index < length(k25_keyboard.queue) and k25_found is no
            set k25_scan_iters to k25_scan_iters + 1
            if k25_scan_iters > k25_scan_cap then
                set k25_scan_damaged to yes
                set k25_index to length(k25_keyboard.queue)
            else
                set k25_before_drop to k25_keyboard.dropped
                set k25_prev_total to length(k25_keyboard.queue)
                set k25_prev_index to k25_index
                set k25_prev_entry to nothing
                if k25_index >= 0 and k25_index < k25_prev_total then
                    set k25_prev_entry to k25_keyboard.queue[k25_index]
                end
                set k25_keyboard to pk_queue_sanitize_entry(k25_keyboard, k25_index)
                set k25_struct_changed to no
                set k25_after_total to length(k25_keyboard.queue)
                if k25_after_total < k25_prev_total then
                    set k25_struct_changed to yes
                else
                    if k25_after_total > k25_prev_total then
                        set k25_inserted to k25_after_total - k25_prev_total + 1
                        set k25_rebuilt to ""
                        set k25_rebuild_i to 0
                        while k25_rebuild_i < k25_inserted and k25_prev_index + k25_rebuild_i < k25_after_total
                            set k25_rebuild_entry to k25_keyboard.queue[k25_prev_index + k25_rebuild_i]
                            if is_text(k25_rebuild_entry) is yes then
                                set k25_rebuilt to k25_rebuilt + k25_rebuild_entry
                            else
                                set k25_rebuilt to k25_rebuilt + "\ufffd"
                            end
                            set k25_rebuild_i to k25_rebuild_i + 1
                        end
                        if is_text(k25_prev_entry) is no then
                            set k25_struct_changed to yes
                        else
                            if k25_rebuilt is not k25_prev_entry then
                                set k25_struct_changed to yes
                            end
                        end
                    else
                        if is_text(k25_prev_entry) is no then
                            set k25_struct_changed to yes
                        else
                            if k25_prev_index >= 0 and k25_prev_index < k25_after_total then
                                if is_text(k25_keyboard.queue[k25_prev_index]) is no then
                                    set k25_struct_changed to yes
                                else
                                    if k25_keyboard.queue[k25_prev_index] is not k25_prev_entry then
                                        set k25_struct_changed to yes
                                    end
                                end
                            end
                        end
                    end
                end
                if k25_keyboard.dropped > k25_before_drop or k25_struct_changed is yes then
                    set k25_scan_damaged to yes
                end
                set k25_total to length(k25_keyboard.queue)
                set k25_index to pk_clamped_index(k25_index, k25_total)
                if k25_index >= k25_total then
                    set k25_index to k25_total
                else
                    if k25_keyboard.queue[k25_index] is "\n" then
                        set k25_found to yes
                        set k25_newline to k25_index
                    else
                        if k25_total < k25_prev_total then
                            set k25_index to pk_clamped_index(k25_index, k25_total)
                        else
                            set k25_index to k25_index + 1
                        end
                        if k25_index is k25_prev_index and k25_total is k25_prev_total then
                            set k25_scan_damaged to yes
                            set k25_keyboard.dropped to pk_sat_add(k25_keyboard.dropped, 1)
                            set k25_index to k25_index + 1
                        end
                    end
                end
            end
        end
        if k25_found is no then
            set k25_partial_truncated to no
            if k25_scan_damaged is yes then
                set k25_partial_truncated to yes
            end
            give back {ok: no, keyboard: k25_keyboard, text: "", truncated: k25_partial_truncated, reason: "partial"}
        end
        set k25_pieces to []
        set k25_used to 0
        set k25_truncated to no
        if k25_scan_damaged is yes then
            set k25_truncated to yes
        end
        set k25_reserve to 1
        set k25_j to k25_start
        while k25_j <= k25_newline
            set k25_entry to k25_keyboard.queue[k25_j]
            set k25_add to ""
            if is_text(k25_entry) is no then
                set k25_keyboard.dropped to pk_sat_add(k25_keyboard.dropped, 1)
                set k25_truncated to yes
            else
                if pk_text_within_bytes(k25_entry, PS2_QUEUE_ENTRY_CAP) is no then
                    set k25_before_bytes to pk_text_measure_bytes(k25_entry)
                    set k25_entry to pk_cap_text_bytes(k25_entry, PS2_QUEUE_ENTRY_CAP)
                    set k25_lost_bytes to k25_before_bytes - pk_text_measure_bytes(k25_entry)
                    if k25_lost_bytes < 1 then
                        set k25_lost_bytes to 1
                    end
                    set k25_keyboard.dropped to pk_sat_add(k25_keyboard.dropped, k25_lost_bytes)
                    set k25_truncated to yes
                end
                set k25_add to pk_ensure_text(k25_entry)
            end
            set k25_add_bytes to pk_text_measure_bytes(pk_ensure_text(k25_add))
            if k25_add is "\n" and k25_j is k25_newline then
                if k25_used < PS2_QUEUE_CAP then
                    set k25_pieces to push(k25_pieces, "\n")
                    set k25_used to k25_used + 1
                else
                    set k25_keyboard.dropped to pk_sat_add(k25_keyboard.dropped, 1)
                    set k25_truncated to yes
                end
            else
                set k25_budget to PS2_QUEUE_CAP - k25_reserve
                if k25_used + k25_add_bytes <= k25_budget then
                    if k25_add is not "" then
                        set k25_pieces to push(k25_pieces, k25_add)
                    end
                    set k25_used to k25_used + k25_add_bytes
                else
                    set k25_room to k25_budget - k25_used
                    if k25_room > 0 and k25_add_bytes > 0 then
                        set k25_prefix to pk_cap_text_bytes(k25_add, k25_room)
                        set k25_prefix to pk_ensure_text(k25_prefix)
                        if k25_prefix is not "" then
                            set k25_pieces to push(k25_pieces, k25_prefix)
                        end
                        set k25_used to k25_used + pk_text_measure_bytes(k25_prefix)
                    else
                        set k25_prefix to ""
                    end
                    set k25_prefix_bytes to pk_text_measure_bytes(pk_ensure_text(k25_prefix))
                    set k25_clipped_bytes to k25_add_bytes - k25_prefix_bytes
                    if k25_clipped_bytes < 0 then
                        set k25_clipped_bytes to k25_add_bytes
                    end
                    if k25_clipped_bytes < 1 and k25_add is not "" then
                        set k25_clipped_bytes to 1
                    end
                    set k25_keyboard.dropped to pk_sat_add(k25_keyboard.dropped, k25_clipped_bytes)
                    set k25_truncated to yes
                end
            end
            set k25_j to k25_j + 1
        end
        set k25_text to join(k25_pieces, "")
        set k25_keyboard.reads to pk_sat_add(k25_keyboard.reads, (k25_newline - k25_start + 1))
        set k25_keyboard.queue_index to k25_newline + 1
        set k25_keyboard to pk_queue_compact(k25_keyboard)
        give back {ok: yes, keyboard: k25_keyboard, text: k25_text, truncated: k25_truncated, reason: "ok"}
    end
    to keyboard_gate_send(gs_keyboard, gs_byte)
        set gs_check to keyboard_require_init(gs_keyboard)
        if gs_check.ok is no then
            give back {ok: no, keyboard: gs_check.keyboard, value: 0, irq: 0, reason: gs_check.reason}
        end
        give back keyboard_send(gs_check.keyboard, gs_byte)
    end
    to keyboard_gate_send_bytes(gsb_keyboard, gsb_bytes)
        set gsb_check to keyboard_require_init(gsb_keyboard)
        if gsb_check.ok is no then
            give back {ok: no, keyboard: gsb_check.keyboard, sent: [], results: [], dropped: gsb_check.dropped, irq: 0, reason: gsb_check.reason}
        end
        give back keyboard_send_bytes(gsb_check.keyboard, gsb_bytes)
    end
    to keyboard_gate_irq(gi_keyboard)
        set gi_check to keyboard_require_init(gi_keyboard)
        if gi_check.ok is no then
            give back {ok: no, keyboard: gi_check.keyboard, events: [], text: "", count: 0, irq: 0, reason: gi_check.reason}
        end
        give back keyboard_irq(gi_check.keyboard)
    end
    to keyboard_gate_read_char(gc_keyboard)
        set gc_check to keyboard_require_init(gc_keyboard)
        if gc_check.ok is no then
            set gc_clear to pk_keyboard_discard_buffered(gc_check.keyboard)
            give back {ok: no, keyboard: gc_clear, text: "", reason: gc_check.reason}
        end
        give back keyboard_read_char(gc_check.keyboard)
    end
    to keyboard_gate_read_line(gl_keyboard)
        set gl_check to keyboard_require_init(gl_keyboard)
        if gl_check.ok is no then
            set gl_clear to pk_keyboard_discard_buffered(gl_check.keyboard)
            give back {ok: no, keyboard: gl_clear, text: "", truncated: no, reason: gl_check.reason}
        end
        give back keyboard_read_line(gl_check.keyboard)
    end
    to keyboard_clear_buffer(k26_keyboard)
        set k26_keyboard to pk_keyboard_sane_no_tables(k26_keyboard)
        set k26_dirty to no
        if k26_keyboard.extended is yes or k26_keyboard.break_pending is yes then
            set k26_dirty to yes
        end
        if k26_keyboard.pause_remaining > 0 then
            set k26_dirty to yes
        end
        if k26_keyboard.shift is yes or k26_keyboard.ctrl is yes or k26_keyboard.alt is yes then
            set k26_dirty to yes
        end
        if k26_keyboard.left_shift is yes or k26_keyboard.right_shift is yes then
            set k26_dirty to yes
        end
        if k26_keyboard.left_ctrl is yes or k26_keyboard.right_ctrl is yes then
            set k26_dirty to yes
        end
        if k26_keyboard.left_alt is yes or k26_keyboard.right_alt is yes then
            set k26_dirty to yes
        end
        if length(k26_keyboard.pressed) > 0 then
            set k26_dirty to yes
        end
        set k26_ctrl to k26_keyboard.controller
        set k26_cap to pk_controller_attest_capture(k26_ctrl)
        set k26_keyboard.dropped to pk_sat_add(k26_keyboard.dropped, controller_pending_output(k26_ctrl))
        set k26_ctrl.out to []
        set k26_ctrl.response_flags to []
        set k26_ctrl.out_index to 0
        set k26_ctrl.bat_pending to no
        set k26_ctrl.overrun to no
        set k26_ctrl.pending to ""
        set k26_ctrl.inbuf to 0
        set k26_ctrl.last_was_command to no
        set k26_ctrl to pk_controller_attest_finish(k26_ctrl, k26_cap)
        set k26_ctrl to controller_note_irq(k26_ctrl)
        set k26_keyboard.controller to k26_ctrl
        set k26_keyboard.dropped to pk_sat_add(k26_keyboard.dropped, length(k26_keyboard.inbox))
        set k26_keyboard.queue to []
        set k26_keyboard.queue_index to 0
        set k26_keyboard.typed to ""
        set k26_keyboard.typed_chars to 0
        set k26_keyboard.typed_bytes to 0
        set k26_keyboard.typed_ascii to yes
        set k26_keyboard.typed_verified to ""
        set k26_keyboard.typed_verified_bytes to 0
        set k26_keyboard.typed_verified_ascii to yes
        set k26_keyboard.events to []
        set k26_keyboard.last_event to nothing
        set k26_keyboard.inbox to []
        set k26_keyboard to pk_resync_modifiers_core(k26_keyboard)
        if k26_keyboard.led_pending is yes then
            set k26_keyboard to keyboard_sync_leds(k26_keyboard)
        end
        if k26_dirty is yes then
            set k26_keyboard.resyncs to pk_sat_add(k26_keyboard.resyncs, 1)
        end
        set k26_keyboard to pk_sync_keyboard_attest_token_fast(k26_keyboard)
        give back k26_keyboard
    end
    to keyboard_flush(k27_keyboard)
        set k27_keyboard to pk_keyboard_sane_no_tables(k27_keyboard)
        set k27_dirty to no
        if k27_keyboard.extended is yes or k27_keyboard.break_pending is yes then
            set k27_dirty to yes
        end
        if k27_keyboard.pause_remaining > 0 then
            set k27_dirty to yes
        end
        if k27_keyboard.shift is yes or k27_keyboard.ctrl is yes or k27_keyboard.alt is yes then
            set k27_dirty to yes
        end
        if k27_keyboard.left_shift is yes or k27_keyboard.right_shift is yes then
            set k27_dirty to yes
        end
        if k27_keyboard.left_ctrl is yes or k27_keyboard.right_ctrl is yes then
            set k27_dirty to yes
        end
        if k27_keyboard.left_alt is yes or k27_keyboard.right_alt is yes then
            set k27_dirty to yes
        end
        if length(k27_keyboard.pressed) > 0 then
            set k27_dirty to yes
        end
        set k27_ctrl to k27_keyboard.controller
        set k27_cap to pk_controller_attest_capture(k27_ctrl)
        set k27_keyboard.dropped to pk_sat_add(k27_keyboard.dropped, controller_pending_output(k27_ctrl))
        set k27_ctrl.out to []
        set k27_ctrl.response_flags to []
        set k27_ctrl.out_index to 0
        set k27_ctrl.bat_pending to no
        set k27_ctrl.overrun to no
        set k27_ctrl.pending to ""
        set k27_ctrl.inbuf to 0
        set k27_ctrl.last_was_command to no
        set k27_ctrl to pk_controller_attest_finish(k27_ctrl, k27_cap)
        set k27_ctrl to controller_note_irq(k27_ctrl)
        set k27_keyboard.controller to k27_ctrl
        set k27_keyboard.events to []
        set k27_keyboard.queue to []
        set k27_keyboard.queue_index to 0
        set k27_keyboard.typed to ""
        set k27_keyboard.typed_chars to 0
        set k27_keyboard.typed_bytes to 0
        set k27_keyboard.typed_ascii to yes
        set k27_keyboard.typed_verified to ""
        set k27_keyboard.typed_verified_bytes to 0
        set k27_keyboard.typed_verified_ascii to yes
        set k27_keyboard.last_event to nothing
        set k27_keyboard.inbox to pk_ensure_list(k27_keyboard.inbox)
        set k27_keyboard.dropped to pk_sat_add(k27_keyboard.dropped, length(k27_keyboard.inbox))
        set k27_keyboard.inbox to []
        set k27_keyboard.led_pending to no
        set k27_keyboard to pk_resync_modifiers_core(k27_keyboard)
        if k27_dirty is yes then
            set k27_keyboard.resyncs to pk_sat_add(k27_keyboard.resyncs, 1)
        end
        set k27_keyboard to pk_sync_keyboard_attest_token_fast(k27_keyboard)
        give back k27_keyboard
    end
    to keyboard_modifiers(k28_keyboard)
        set k28_keyboard to pk_keyboard_sane_no_tables(k28_keyboard)
        give back {shift: k28_keyboard.shift, ctrl: k28_keyboard.ctrl, alt: k28_keyboard.alt, caps: k28_keyboard.caps, num: k28_keyboard.num, scroll: k28_keyboard.scroll, leds: k28_keyboard.leds}
    end
    to pk_controller_copy(cc_ctrl)
        give back pk_clone_controller_stats(cc_ctrl)
    end
    to pk_keyboard_copy(ck_keyboard)
        give back pk_clone_keyboard_stats(ck_keyboard)
    end
    to keyboard_stats(k29_keyboard)
        set k29_keyboard to pk_clone_keyboard_stats(k29_keyboard)
        set k29_keyboard to pk_keyboard_sane_full(k29_keyboard)
        set k29_keyboard to pk_keyboard_queue_entries_sane(k29_keyboard)
        set k29_type_text to k29_keyboard.typed
        set k29_q_total to length(k29_keyboard.queue)
        set k29_q_index to pk_clamped_index(k29_keyboard.queue_index, k29_q_total)
        set k29_queued to 0
        set k29_qi to k29_q_index
        while k29_qi < k29_q_total
            if is_text(k29_keyboard.queue[k29_qi]) is yes then
                set k29_queued to k29_queued + 1
            end
            set k29_qi to k29_qi + 1
        end
        set k29_dropped to k29_keyboard.dropped
        give back {scancode_set: k29_keyboard.scancode_set, set_error: k29_keyboard.set_error, init: k29_keyboard.init, init_reason: k29_keyboard.init_reason, failed_closed: k29_keyboard.failed_closed, self_test: k29_keyboard.self_test, interface_ok: k29_keyboard.interface_ok, config: k29_keyboard.config, bytes: k29_keyboard.bytes, makes: k29_keyboard.makes, breaks: k29_keyboard.breaks, unknown: k29_keyboard.unknown, irqs: k29_keyboard.irqs, handled: k29_keyboard.handled, reads: k29_keyboard.reads, dropped: k29_dropped, overflow: k29_keyboard.overflow, inbox: length(k29_keyboard.inbox), led_pending: k29_keyboard.led_pending, events: length(k29_keyboard.events), queued: k29_queued, typed: k29_type_text, typed_chars: k29_keyboard.typed_chars, typed_bytes: k29_keyboard.typed_bytes, typed_ascii: k29_keyboard.typed_ascii, leds: k29_keyboard.leds, led_writes: k29_keyboard.led_writes, pending: keyboard_pending(k29_keyboard), irq_line: keyboard_has_irq(k29_keyboard), resyncs: k29_keyboard.resyncs, pressed: length(k29_keyboard.pressed), attested: k29_keyboard.attested, bad_state: k29_keyboard.bad_state}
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
        set rms_keyboard.pressed to []
        give back rms_keyboard
    end
    to keyboard_fail_closed(kfc_keyboard, kfc_reason)
        set kfc_keyboard to pk_keyboard_sane(kfc_keyboard)
        set kfc_ctrl to kfc_keyboard.controller
        set kfc_keyboard.dropped to pk_sat_add(kfc_keyboard.dropped, length(kfc_keyboard.inbox) + controller_pending_output(kfc_ctrl))
        set kfc_ctrl.irq_enabled to no
        set kfc_ctrl.keyboard_enabled to no
        set kfc_ctrl to pk_clear_controller_attestation(kfc_ctrl)
        set kfc_ctrl.out to []
        set kfc_ctrl.response_flags to []
        set kfc_ctrl.out_index to 0
        set kfc_ctrl.pending to ""
        set kfc_ctrl.inbuf to 0
        set kfc_ctrl.bat_pending to no
        set kfc_ctrl.overrun to no
        set kfc_ctrl.last_was_command to no
        set kfc_ctrl.self_test_token to 0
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
        set kfc_keyboard.typed_chars to 0
        set kfc_keyboard.typed_bytes to 0
        set kfc_keyboard.typed_ascii to yes
        set kfc_keyboard.typed_verified to ""
        set kfc_keyboard.typed_verified_bytes to 0
        set kfc_keyboard.typed_verified_ascii to yes
        set kfc_keyboard.attested to no
        set kfc_keyboard.attest_token to 0
        set kfc_keyboard.bad_state to no
        if kfc_keyboard.controller.bad_state is yes then
            set kfc_keyboard.bad_state to yes
        end
        set kfc_keyboard.last_event to nothing
        set kfc_keyboard.led_pending to no
        set kfc_keyboard.extended to no
        set kfc_keyboard.break_pending to no
        set kfc_keyboard.pause_remaining to 0
        set kfc_keyboard.pause_expected to []
        set kfc_keyboard.pause_buffer to []
        set kfc_keyboard.pause_seq to []
        set kfc_keyboard.gate_fail_sig to 0
        set kfc_keyboard to pk_reset_modifier_state(kfc_keyboard)
        give back kfc_keyboard
    end
    to keyboard_init(k30_keyboard)
        set k30_pre_desync to no
        set k30_pre_closed to no
        set k30_pre_overrun to no
        if pk_keyboard_shape(k30_keyboard) is yes then
            if k30_keyboard.failed_closed is yes then
                set k30_pre_closed to yes
            end
            if pk_controller_record_shape(k30_keyboard.controller) is yes then
                if pk_controller_desynced(k30_keyboard.controller) is yes then
                    set k30_pre_desync to yes
                end
                if k30_keyboard.controller.overrun is yes then
                    set k30_pre_overrun to yes
                end
            end
        end
        set k30_keyboard to pk_keyboard_sane(k30_keyboard)
        if k30_pre_desync is yes or (k30_pre_closed is yes and k30_pre_overrun is yes) then
            set k30_bad to keyboard_fail_closed(k30_keyboard, "bad_controller_state")
            set k30_bad.bad_state to yes
            set k30_bad_ctrl to k30_bad.controller
            set k30_bad_ctrl.bad_state to yes
            set k30_bad.controller to k30_bad_ctrl
            give back k30_bad
        end
        if k30_keyboard.bad_state is yes or k30_keyboard.controller.bad_state is yes then
            set k30_bad to keyboard_fail_closed(k30_keyboard, "bad_controller_state")
            set k30_bad.bad_state to yes
            set k30_bad_ctrl to k30_bad.controller
            set k30_bad_ctrl.bad_state to yes
            set k30_bad.controller to k30_bad_ctrl
            give back k30_bad
        end
        set k30_keyboard.self_test to no
        set k30_keyboard.interface_ok to no
        set k30_keyboard.attested to no
        set k30_keyboard.attest_token to 0
        set k30_reset_ctrl to k30_keyboard.controller
        set k30_reset_ctrl to pk_clear_controller_attestation(k30_reset_ctrl)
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
        set k30_ctrl to k30_keyboard.controller
        set k30_self to controller_command(k30_ctrl, PS2_CMD_SELF_TEST)
        set k30_ctrl to k30_self.controller
        if k30_self.ok is no then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "self_test")
        end
        set k30_self_read to controller_read_data(k30_ctrl)
        set k30_ctrl to k30_self_read.controller
        if k30_self_read.ok is no or k30_self_read.response is not yes or k30_self_read.value is not PS2_SELFTEST_OK then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "self_test")
        end
        set k30_keyboard.self_test to yes
        set k30_iface to controller_command(k30_ctrl, PS2_CMD_IFACE_TEST)
        set k30_ctrl to k30_iface.controller
        if k30_iface.ok is no then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "interface")
        end
        set k30_iface_read to controller_read_data(k30_ctrl)
        set k30_ctrl to k30_iface_read.controller
        if k30_iface_read.ok is no or k30_iface_read.response is not yes or k30_iface_read.value is not PS2_IFACE_OK then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "interface")
        end
        set k30_keyboard.interface_ok to yes
        set k30_disable to controller_command(k30_ctrl, PS2_CMD_DISABLE_KBD)
        set k30_ctrl to k30_disable.controller
        if k30_disable.ok is no then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "disable")
        end
        set k30_config_cmd to controller_command(k30_ctrl, PS2_CMD_READ_CONFIG)
        set k30_ctrl to k30_config_cmd.controller
        if k30_config_cmd.ok is no then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "config_read")
        end
        set k30_config_read to controller_read_data(k30_ctrl)
        set k30_ctrl to k30_config_read.controller
        if k30_config_read.ok is no or k30_config_read.response is not yes or pk_is_byte(k30_config_read.value) is no then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "config_read")
        end
        set k30_config to floor(k30_config_read.value)
        set k30_config to pk_set_bit(k30_config, 0, 1)
        set k30_config to pk_set_bit(k30_config, 4, 0)
        set k30_write_cmd to controller_command(k30_ctrl, PS2_CMD_WRITE_CONFIG)
        set k30_ctrl to k30_write_cmd.controller
        if k30_write_cmd.ok is no then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "config_write")
        end
        set k30_write to controller_write_data(k30_ctrl, k30_config)
        set k30_ctrl to k30_write.controller
        if k30_write.ok is no or k30_write.reason is not "write_config" then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "config_write")
        end
        set k30_enable to controller_command(k30_ctrl, PS2_CMD_ENABLE_KBD)
        set k30_ctrl to k30_enable.controller
        if k30_enable.ok is no or k30_enable.reason is not "keyboard_enabled" or k30_ctrl.keyboard_enabled is no then
            set k30_keyboard.controller to k30_ctrl
            give back keyboard_fail_closed(k30_keyboard, "enable")
        end
        set k30_keyboard.controller to k30_ctrl
        set k30_keyboard.config to k30_config
        if pk_controller_attested(k30_ctrl) is no then
            give back keyboard_fail_closed(k30_keyboard, "attestation")
        end
        if pk_self_test_token(k30_ctrl) < 1 then
            give back keyboard_fail_closed(k30_keyboard, "attestation")
        end
        set k30_keyboard.init to yes
        set k30_keyboard.init_reason to "ok"
        set k30_keyboard.failed_closed to no
        set k30_keyboard.bad_state to no
        set k30_keyboard.gate_fail_sig to 0
        set k30_keyboard.attested to yes
        set k30_keyboard.attest_token to k30_ctrl.self_test_token
        set k30_keyboard to pk_sync_keyboard_attest_token(k30_keyboard)
        if k30_keyboard.attested is no or k30_keyboard.attest_token < 1 then
            give back keyboard_fail_closed(k30_keyboard, "attestation")
        end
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
    to pk_machine_sane(m0_machine)
        if pk_machine_shape(m0_machine) is no then
            set m0_bad to keyboard_machine_new()
            set m0_bad.bad_state to yes
            set m0_bad.keyboard to keyboard_fail_closed(m0_bad.keyboard, "bad_machine_state")
            give back m0_bad
        end
        set m0_machine to {kind: "ps2-keyboard-machine", keyboard: m0_machine.keyboard, irq: m0_machine.irq, vector: m0_machine.vector, data_port: m0_machine.data_port, status_port: m0_machine.status_port, command_port: m0_machine.command_port, mouse_irq: m0_machine.mouse_irq, irqs: m0_machine.irqs, handled: m0_machine.handled, bad_state: m0_machine.bad_state}
        set m0_machine.kind to "ps2-keyboard-machine"
        if pk_is_bool(m0_machine.bad_state) is no then
            if m0_machine.bad_state is nothing then
                set m0_machine.bad_state to no
            else
                set m0_machine.bad_state to yes
            end
        end
        if pk_keyboard_shape(m0_machine.keyboard) is no then
            set m0_machine.keyboard to keyboard_fail_closed(keyboard_new(), "bad_keyboard_state")
            set m0_machine.bad_state to yes
        else
            set m0_machine.keyboard to pk_keyboard_shallow_copy(m0_machine.keyboard)
            set m0_machine.keyboard to pk_keyboard_sane(m0_machine.keyboard)
        end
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
    to keyboard_machine_new()
        set m1_keyboard to keyboard_init(keyboard_new())
        give back {kind: "ps2-keyboard-machine", keyboard: m1_keyboard, irq: PS2_IRQ_KEYBOARD, vector: PS2_VECTOR_KEYBOARD, data_port: PS2_DATA_PORT, status_port: PS2_STATUS_PORT, command_port: PS2_COMMAND_PORT, mouse_irq: PS2_IRQ_MOUSE, irqs: 0, handled: 0, bad_state: no}
    end
    to keyboard_machine_send(m2_machine, m2_byte)
        set m2_machine to pk_machine_sane(m2_machine)
        if m2_machine.bad_state is yes then
            give back {ok: no, machine: m2_machine, keyboard: m2_machine.keyboard, value: 0, irq: 0, reason: "bad_machine_state"}
        end
        set m2_before to m2_machine.keyboard
        set m2_result to keyboard_send(m2_before, m2_byte)
        set m2_machine.keyboard to m2_result.keyboard
        set m2_delta to m2_result.keyboard.irqs - m2_before.irqs
        if m2_delta > 0 then
            set m2_machine.irqs to pk_sat_add(m2_machine.irqs, m2_delta)
        end
        give back {ok: m2_result.ok, machine: m2_machine, keyboard: m2_result.keyboard, value: m2_result.value, irq: m2_result.irq, reason: m2_result.reason}
    end
    to keyboard_machine_send_bytes(m3_machine, m3_bytes)
        set m3_machine to pk_machine_sane(m3_machine)
        if m3_machine.bad_state is yes then
            give back {ok: no, machine: m3_machine, keyboard: m3_machine.keyboard, sent: [], results: [], dropped: 0, irq: 0, reason: "bad_machine_state"}
        end
        set m3_before to m3_machine.keyboard
        set m3_result to keyboard_send_bytes(m3_before, m3_bytes)
        set m3_machine.keyboard to m3_result.keyboard
        set m3_delta to m3_result.keyboard.irqs - m3_before.irqs
        if m3_delta > 0 then
            set m3_machine.irqs to pk_sat_add(m3_machine.irqs, m3_delta)
        end
        give back {ok: m3_result.ok, machine: m3_machine, keyboard: m3_result.keyboard, sent: m3_result.sent, results: m3_result.results, dropped: m3_result.dropped, irq: m3_result.irq, reason: m3_result.reason}
    end
    to keyboard_machine_irq(m4_machine)
        set m4_machine to pk_machine_sane(m4_machine)
        if m4_machine.bad_state is yes then
            give back {ok: no, machine: m4_machine, keyboard: m4_machine.keyboard, events: [], text: "", count: 0, irq: 0, reason: "bad_machine_state"}
        end
        set m4_before to m4_machine.keyboard
        set m4_result to keyboard_irq(m4_before)
        set m4_machine.keyboard to m4_result.keyboard
        set m4_handled_delta to m4_result.keyboard.handled - m4_before.handled
        if m4_handled_delta > 0 then
            set m4_machine.handled to pk_sat_add(m4_machine.handled, m4_handled_delta)
        end
        set m4_irq_delta to m4_result.keyboard.irqs - m4_before.irqs
        if m4_irq_delta > 0 then
            set m4_machine.irqs to pk_sat_add(m4_machine.irqs, m4_irq_delta)
        end
        give back {ok: m4_result.ok, machine: m4_machine, keyboard: m4_result.keyboard, events: m4_result.events, text: m4_result.text, count: m4_result.count, irq: m4_result.irq, reason: m4_result.reason}
    end
    to keyboard_machine_read_char(m5_machine)
        set m5_machine to pk_machine_sane(m5_machine)
        if m5_machine.bad_state is yes then
            set m5_machine.keyboard to pk_keyboard_discard_buffered(m5_machine.keyboard)
            give back {ok: no, machine: m5_machine, keyboard: m5_machine.keyboard, text: "", reason: "bad_machine_state"}
        end
        set m5_result to keyboard_read_char(m5_machine.keyboard)
        set m5_machine.keyboard to m5_result.keyboard
        give back {ok: m5_result.ok, machine: m5_machine, keyboard: m5_result.keyboard, text: m5_result.text, reason: m5_result.reason}
    end
    to keyboard_machine_read_line(m6_machine)
        set m6_machine to pk_machine_sane(m6_machine)
        if m6_machine.bad_state is yes then
            set m6_machine.keyboard to pk_keyboard_discard_buffered(m6_machine.keyboard)
            give back {ok: no, machine: m6_machine, keyboard: m6_machine.keyboard, text: "", truncated: no, reason: "bad_machine_state"}
        end
        set m6_result to keyboard_read_line(m6_machine.keyboard)
        set m6_machine.keyboard to m6_result.keyboard
        give back {ok: m6_result.ok, machine: m6_machine, keyboard: m6_result.keyboard, text: m6_result.text, truncated: m6_result.truncated, reason: m6_result.reason}
    end
    to keyboard_machine_flush(m7_machine)
        set m7_machine to pk_machine_sane(m7_machine)
        if m7_machine.bad_state is yes then
            give back {ok: no, machine: m7_machine, keyboard: m7_machine.keyboard, reason: "bad_machine_state"}
        end
        set m7_machine.keyboard to keyboard_flush(m7_machine.keyboard)
        give back {ok: yes, machine: m7_machine, keyboard: m7_machine.keyboard, reason: "ok"}
    end
    to keyboard_machine_stats(m8_machine)
        set m8_machine to pk_machine_sane(m8_machine)
        give back {kind: m8_machine.kind, irq: m8_machine.irq, vector: m8_machine.vector, mouse_irq: m8_machine.mouse_irq, irqs: m8_machine.irqs, handled: m8_machine.handled, bad_state: m8_machine.bad_state, keyboard: keyboard_stats(m8_machine.keyboard)}
    end


    export pk_list_set, pk_pop, pk_is_nan, pk_is_byte, pk_clamped_index, pk_ensure_list, pk_ensure_text, pk_bytes_safe, pk_is_count, pk_is_cap, pk_is_bounded_int, pk_ensure_count, pk_text_loss_count, pk_buffer_loss_count, pk_list_loss_count, pk_sat_add, pk_sat_mul, pk_codepoint_allowed, pk_char_has_unsafe_control, pk_text_measure_bytes, pk_text_is_ascii, pk_text_ascii_safe, pk_text_printable_ascii, pk_text_has_forbidden_ascii_control, pk_utf8_step, pk_utf8_prefix_bytes, pk_utf8_prefix_chars, pk_text_has_unsafe_control, pk_char_codepoint, pk_ascii_printable_char, pk_cap_text_bytes
    export pk_text_within_bytes, pk_text_fold_fullwidth, pk_cap_text, pk_cap_text_meta, pk_queue_text_normalize, pk_queue_entry_clean, pk_is_bool, pk_normalize_flag, pk_fail_closed_flag, pk_positive_flag, pk_normalize_flags, pk_response_flags_sane, pk_scrub_text, pk_deep_copy_shallow, pk_copy_value_bounded, pk_field_name_safe, pk_record_keys_safe, pk_clone_value_bounded_cap, pk_clone_value_bounded, pk_deep_copy_value, pk_safe_clone_field, pk_set2_names, pk_set1_keypad_names, pk_set2_ext_names, pk_set1_names, pk_set1_ext_names, pk_attest_nonce_valid, pk_attest_tag_is_32, pk_attest_tag_shape_ok, controller_new
    export new_controller, ps2_new, keyboard_new, new_keyboard, pk_clone_failed_keyboard, pk_keyboard_record_copy_early, pk_typed_ascii_clean, pk_typed_fast_ok, pk_typed_sane, pk_byte_list, pk_pause_sequence, pk_pause_sane, pk_queue_pending, pk_queue_drop_head, pk_queue_compact, pk_queue_sanitize_entry, pk_valid_bit_index, pk_valid_mask, pk_head_list, pk_tail_list, pk_requeue_list, pk_byte_wrap, pk_set_bit, pk_bit_value, pk_is_letter_name, pk_base_char, pk_shift_char, pk_controller_schema_ok, pk_controller_record_shape, pk_controller_config_consistent_fields, pk_controller_config_consistent
    export pk_is_controller, pk_controller_shape, pk_count_eq_ct, pk_count_eq_scan, pk_byte_xor_fast, pk_byte_xor, pk_bytes_from_ints, pk_u32, pk_is_u32_word, pk_and32, pk_xor32, pk_not32, pk_add32, pk_rotr32, pk_bytes_eq_ct, pk_bytes_eq_ct_fast, pk_attest_device_secret_status, pk_controller_attest_fields_ok, pk_controller_attest_material, pk_controller_complete, pk_controller_attest_cap_ok, pk_controller_attest_cap_meta_ok, pk_controller_fast_ok, pk_controller_desynced, pk_clone_controller_stats, pk_controller_sane, pk_ensure_controller, pk_controller_attested, controller_resync
    export controller_has_output, controller_pending_output, controller_status, controller_read_status, pk_controller_irq_line_trusted, controller_irq_line, pk_controller_note_irq_trusted, controller_note_irq, controller_try_push_marked, controller_try_push_output, controller_try_push_response, controller_push_output, controller_read_data, controller_read, controller_command, controller_write_data, controller_receive, controller_stats, pk_keyboard_shape, pk_keyboard_shallow_copy, pk_clone_keyboard_internal, pk_clone_keyboard_stats, pk_clone_keyboard_runtime, pk_name_entry_has_control
    export pk_name_entry_needs_cap, pk_name_entry_clean, pk_name_tables_fast_ok, pk_name_table_entry_fast_ok, pk_sane_name_table_report, pk_sane_name_table, pk_pressed_sane, pk_pressed_fast_ok, pk_sane_name_table_checked_report, pk_sane_name_table_checked, pk_keyboard_tables_sane, pk_keyboard_sane_core, pk_keyboard_queue_entries_sane, pk_keyboard_sane, pk_keyboard_sane_full, pk_keyboard_sane_no_tables, keyboard_sane, pk_list_has, pk_pressed_mark, pk_resync_modifiers_core, keyboard_resync_modifiers, pk_note_byte_loss, keyboard_pressed_keys, pk_gate_token_fingerprint, pk_gate_sig, pk_gate_fail
    export pk_keyboard_claims_init, pk_sync_keyboard_attest_token, pk_sync_keyboard_attest_token_fast, keyboard_require_init, pk_keyboard_attest_gate, pk_mutation_gate, pk_typed_append, pk_queue_admit, keyboard_new_set, keyboard_new_set_checked, pk_set2_keypad_code, pk_name_at, keyboard_name, keyboard_led_byte, keyboard_sync_leds, pk_decode_core_body, pk_decode_core, pk_decode_clear_pause, pk_decode_replay, keyboard_decode, pk_keyboard_deliver_sane, keyboard_raw_deliver, keyboard_raw_send_byte, keyboard_raw_send_bytes, keyboard_deliver, keyboard_send, keyboard_send_byte, keyboard_send_bytes
    export keyboard_pending, keyboard_has_irq, pk_keyboard_irq_impl, keyboard_irq, keyboard_raw_irq, pk_keyboard_discard_buffered, pk_keyboard_read_gate, pk_utf8_split_first, keyboard_read_char, keyboard_read_line, keyboard_gate_send, keyboard_gate_send_bytes, keyboard_gate_irq, keyboard_gate_read_char, keyboard_gate_read_line, keyboard_clear_buffer, keyboard_flush, keyboard_modifiers, pk_controller_copy, pk_keyboard_copy, keyboard_stats, pk_reset_modifier_state, keyboard_fail_closed, keyboard_init, pk_machine_shape, pk_machine_sane, keyboard_machine_new, keyboard_machine_send
    export keyboard_machine_send_bytes, keyboard_machine_irq, keyboard_machine_read_char, keyboard_machine_read_line, keyboard_machine_flush, keyboard_machine_stats


end
