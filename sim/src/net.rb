module SimNet
    constant ARP_ENTRIES to 8
    constant UDP_DGRAM_MAX to 1472
    constant UDP_QUEUE_DEPTH to 4
    constant TCP_RX_MAX to 1024
    constant TCP_MAX_SOCKETS to 8
    constant UDP_MAX_SOCKETS to 4
    constant EPHEMERAL_BASE to 40000
    constant EPHEMERAL_MAX to 60999
    constant TCP_TX_MAX to 1024
    constant TCP_RTO_INITIAL to 10
    constant TCP_RTO_MAX to 100
    constant TCP_RETX_ATTEMPTS_MAX to 8
    constant TCP_TIME_WAIT_TICKS to 200
    constant TCP_CLOSE_TICKS to 200

    constant TCP_FIN to 1
    constant TCP_SYN to 2
    constant TCP_RST to 4
    constant TCP_PSH to 8
    constant TCP_ACK to 16

    constant TCP_CLOSED to "closed"
    constant TCP_LISTEN to "listen"
    constant TCP_SYN_SENT to "syn_sent"
    constant TCP_SYN_RECEIVED to "syn_received"
    constant TCP_ESTABLISHED to "established"
    constant TCP_FIN_WAIT_1 to "fin_wait_1"
    constant TCP_FIN_WAIT_2 to "fin_wait_2"
    constant TCP_CLOSE_WAIT to "close_wait"
    constant TCP_CLOSING to "closing"
    constant TCP_LAST_ACK to "last_ack"
    constant TCP_TIME_WAIT to "time_wait"

    to list_set(l1_items, l1_index, l1_value)
        set l1_out to []
        set l1_i to 0
        for each l1_item in l1_items
            if l1_i is l1_index then
                set l1_out to push(l1_out, l1_value)
            else
                set l1_out to push(l1_out, l1_item)
            end
            set l1_i to l1_i + 1
        end
        give back l1_out
    end

    to list_remove_at(l2_items, l2_index)
        set l2_out to []
        set l2_i to 0
        for each l2_item in l2_items
            if l2_i is not l2_index then
                set l2_out to push(l2_out, l2_item)
            end
            set l2_i to l2_i + 1
        end
        give back l2_out
    end

    to contains(l3_items, l3_value)
        for each l3_item in l3_items
            if l3_item is l3_value then
                give back yes
            end
        end
        give back no
    end

    to has_flag(l4_flags, l4_bit)
        give back floor(l4_flags / l4_bit) mod 2
    end

    to ipv4(i1_a, i1_b, i1_c, i1_d)
        give back i1_a * 16777216 + i1_b * 65536 + i1_c * 256 + i1_d
    end

    to seq_delta(s1_a, s1_b)
        set s1_diff to s1_a - s1_b
        if s1_diff < 0 then
            set s1_diff to s1_diff + 4294967296
        end
        if s1_diff >= 2147483648 then
            set s1_diff to s1_diff - 4294967296
        end
        give back s1_diff
    end

    to seq_lt(s2_a, s2_b)
        if seq_delta(s2_a, s2_b) < 0 then
            give back yes
        end
        give back no
    end

    to seq_gt(s3_a, s3_b)
        if seq_delta(s3_a, s3_b) > 0 then
            give back yes
        end
        give back no
    end

    to seq_le(s4_a, s4_b)
        if seq_delta(s4_a, s4_b) <= 0 then
            give back yes
        end
        give back no
    end

    to seq_ge(s5_a, s5_b)
        if seq_delta(s5_a, s5_b) >= 0 then
            give back yes
        end
        give back no
    end

    to ip_destination_ok_broadcast(i2_local, i2_loopback, i2_broadcast, i2_dst)
        if i2_dst is i2_local then
            give back yes
        end
        if i2_dst is i2_loopback then
            give back yes
        end
        if i2_dst is 4294967295 then
            give back yes
        end
        if i2_broadcast is not 0 and i2_dst is i2_broadcast then
            give back yes
        end
        give back no
    end

    to ip_destination_ok(i2_local, i2_loopback, i2_dst)
        give back ip_destination_ok_broadcast(i2_local, i2_loopback, 0, i2_dst)
    end

    to ip_fragment_reject(i3_flags_frag)
        if i3_flags_frag mod 16384 is not 0 then
            give back yes
        end
        give back no
    end

    to arp_new(a1_entries)
        set a1_limit to a1_entries
        if a1_limit <= 0 then
            set a1_limit to ARP_ENTRIES
        end
        give back {kind: "arp", limit: a1_limit, entries: [], evictions: 0}
    end

    to arp_add(a2_arp, a2_ip, a2_mac)
        set a2_i to 0
        for each a2_entry in a2_arp.entries
            if a2_entry.ip is a2_ip then
                set a2_arp.entries to list_set(a2_arp.entries, a2_i, {ip: a2_ip, mac: a2_mac})
                give back a2_arp
            end
            set a2_i to a2_i + 1
        end
        if length(a2_arp.entries) >= a2_arp.limit then
            set a2_arp.entries to list_remove_at(a2_arp.entries, 0)
            set a2_arp.evictions to a2_arp.evictions + 1
        end
        set a2_arp.entries to push(a2_arp.entries, {ip: a2_ip, mac: a2_mac})
        give back a2_arp
    end

    to arp_lookup(a3_arp, a3_ip)
        for each a3_entry in a3_arp.entries
            if a3_entry.ip is a3_ip then
                give back a3_entry.mac
            end
        end
        give back nothing
    end

    to udp_new(u1_port)
        give back {
            kind: "udp",
            bound: no,
            port: u1_port,
            queue: [],
            depth: UDP_QUEUE_DEPTH,
            dropped: 0,
            truncated: 0,
            received: 0
        }
    end

    to udp_bind(u2_sock, u2_port, u2_taken)
        if u2_sock.bound is yes then
            give back {ok: no, sock: u2_sock, reason: "already_bound"}
        end
        if u2_port <= 0 or u2_port > 65535 then
            give back {ok: no, sock: u2_sock, reason: "bad_port"}
        end
        if contains(u2_taken, u2_port) is yes then
            give back {ok: no, sock: u2_sock, reason: "addr_in_use"}
        end
        set u2_sock.bound to yes
        set u2_sock.port to u2_port
        give back {ok: yes, sock: u2_sock, reason: "ok"}
    end

    to udp_ephemeral_limit(u5_sock, u5_taken, u5_next, u5_limit)
        if u5_sock.bound is yes and u5_sock.port > 0 then
            give back {ok: yes, sock: u5_sock, port: u5_sock.port, next: u5_next, reason: "bound"}
        end
        set u5_candidate to u5_next
        if u5_candidate < EPHEMERAL_BASE or u5_candidate > EPHEMERAL_MAX then
            set u5_candidate to EPHEMERAL_BASE
        end
        set u5_attempts to 0
        while u5_attempts < u5_limit
            if contains(u5_taken, u5_candidate) is no then
                set u5_sock.bound to yes
                set u5_sock.port to u5_candidate
                set u5_after to u5_candidate + 1
                if u5_after > EPHEMERAL_MAX then
                    set u5_after to EPHEMERAL_BASE
                end
                give back {ok: yes, sock: u5_sock, port: u5_candidate, next: u5_after, reason: "ok"}
            end
            set u5_candidate to u5_candidate + 1
            if u5_candidate > EPHEMERAL_MAX then
                set u5_candidate to EPHEMERAL_BASE
            end
            set u5_attempts to u5_attempts + 1
        end
        give back {ok: no, sock: u5_sock, port: 0, next: u5_next, reason: "exhausted"}
    end

    to udp_ephemeral(u6_sock, u6_taken, u6_next)
        give back udp_ephemeral_limit(u6_sock, u6_taken, u6_next, 20000)
    end

    to udp_input(u3_sock, u3_data, u3_max)
        if u3_sock.bound is no then
            set u3_sock.dropped to u3_sock.dropped + 1
            give back {ok: no, sock: u3_sock, reason: "unbound"}
        end
        if length(u3_data) > u3_max then
            set u3_sock.dropped to u3_sock.dropped + 1
            set u3_sock.truncated to u3_sock.truncated + 1
            give back {ok: no, sock: u3_sock, reason: "too_large"}
        end
        if length(u3_sock.queue) >= u3_sock.depth then
            set u3_sock.queue to list_remove_at(u3_sock.queue, 0)
            set u3_sock.dropped to u3_sock.dropped + 1
        end
        set u3_sock.queue to push(u3_sock.queue, {data: u3_data, length: length(u3_data)})
        set u3_sock.received to u3_sock.received + 1
        give back {ok: yes, sock: u3_sock, reason: "ok"}
    end

    to udp_recvfrom(u4_sock)
        if length(u4_sock.queue) is 0 then
            give back {ok: no, sock: u4_sock, data: "", length: 0, reason: "empty"}
        end
        set u4_entry to u4_sock.queue[0]
        set u4_sock.queue to list_remove_at(u4_sock.queue, 0)
        give back {
            ok: yes,
            sock: u4_sock,
            data: u4_entry.data,
            length: u4_entry.length,
            reason: "ok"
        }
    end

    to tcp_new(t1_iss)
        give back {
            kind: "tcp",
            state: TCP_CLOSED,
            local_ip: 0,
            remote_ip: 0,
            local_port: 0,
            remote_port: 0,
            iss: t1_iss,
            irs: 0,
            snd_nxt: t1_iss,
            snd_una: t1_iss,
            rcv_nxt: 0,
            snd_wnd: TCP_RX_MAX,
            rcv_wnd: TCP_RX_MAX,
            rx: "",
            peer_closed: no,
            reset: no,
            tx_count: 0,
            synack_resends: 0,
            retransmits: 0,
            errors: 0,
            now: 0,
            retx_pending: no,
            retx_count: 0,
            retx_attempts: 0,
            retx_rto: TCP_RTO_INITIAL,
            retx_deadline: 0,
            time_wait_deadline: 0,
            close_deadline: 0
        }
    end

    to tcp_state(t2_sock)
        give back t2_sock.state
    end

    to tcp_arm_retx(r1_sock)
        set r1_sock.retx_pending to yes
        set r1_sock.retx_count to 1
        set r1_sock.retx_attempts to 0
        set r1_sock.retx_rto to TCP_RTO_INITIAL
        set r1_sock.retx_deadline to r1_sock.now + TCP_RTO_INITIAL
        give back r1_sock
    end

    to tcp_clear_retx(r2_sock)
        set r2_sock.retx_pending to no
        set r2_sock.retx_count to 0
        set r2_sock.retx_attempts to 0
        set r2_sock.retx_rto to TCP_RTO_INITIAL
        set r2_sock.retx_deadline to 0
        give back r2_sock
    end

    to tcp_find(f1_socks, f1_src_ip, f1_dst_ip, f1_src_port, f1_dst_port)
        set f1_listener to nothing
        for each f1_sock in f1_socks
            if f1_sock.state is TCP_LISTEN then
                if f1_sock.local_port is f1_dst_port then
                    set f1_listener to f1_sock
                end
            else
                if f1_sock.state is not TCP_CLOSED then
                    if f1_sock.local_port is f1_dst_port and f1_sock.remote_port is f1_src_port and f1_sock.remote_ip is f1_src_ip then
                        if f1_sock.local_ip is f1_dst_ip or f1_sock.local_ip is 0 then
                            give back {match: f1_sock, listener: f1_listener, reason: "connection"}
                        end
                    end
                end
            end
        end
        if f1_listener is not nothing then
            give back {match: nothing, listener: f1_listener, reason: "listener"}
        end
        give back {match: nothing, listener: nothing, reason: "none"}
    end

    to tcp_listen(t3_sock, t3_port, t3_taken)
        if t3_sock.state is not TCP_CLOSED then
            give back {ok: no, sock: t3_sock, reason: "bad_state"}
        end
        if t3_port <= 0 or t3_port > 65535 then
            give back {ok: no, sock: t3_sock, reason: "bad_port"}
        end
        if contains(t3_taken, t3_port) is yes then
            give back {ok: no, sock: t3_sock, reason: "addr_in_use"}
        end
        set t3_sock.local_port to t3_port
        set t3_sock.state to TCP_LISTEN
        give back {ok: yes, sock: t3_sock, reason: "ok"}
    end

    to tcp_connect(t4_sock, t4_ip, t4_port)
        if t4_sock.state is not TCP_CLOSED then
            give back {ok: no, sock: t4_sock, reason: "bad_state"}
        end
        if t4_port <= 0 or t4_port > 65535 then
            give back {ok: no, sock: t4_sock, reason: "bad_port"}
        end
        set t4_sock.remote_ip to t4_ip
        set t4_sock.remote_port to t4_port
        set t4_sock.snd_nxt to t4_sock.iss
        set t4_sock.snd_una to t4_sock.iss
        set t4_sock.rcv_nxt to 0
        set t4_sock.state to TCP_SYN_SENT
        set t4_sock.tx_count to t4_sock.tx_count + 1
        set t4_sock to tcp_arm_retx(t4_sock)
        give back {ok: yes, sock: t4_sock, reason: "ok"}
    end

    to tcp_recv(t5_sock)
        if t5_sock.reset is yes then
            give back {ok: no, sock: t5_sock, data: "", length: 0, eof: no, reason: "reset"}
        end
        if length(t5_sock.rx) > 0 then
            set t5_data to t5_sock.rx
            set t5_sock.rx to ""
            set t5_sock.rcv_wnd to TCP_RX_MAX
            give back {
                ok: yes,
                sock: t5_sock,
                data: t5_data,
                length: length(t5_data),
                eof: no,
                reason: "ok"
            }
        end
        if t5_sock.peer_closed is yes then
            give back {ok: yes, sock: t5_sock, data: "", length: 0, eof: yes, reason: "eof"}
        end
        give back {ok: yes, sock: t5_sock, data: "", length: 0, eof: no, reason: "empty"}
    end

    to tcp_close(t6_sock)
        if t6_sock.state is TCP_CLOSED then
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        if t6_sock.state is TCP_LISTEN then
            set t6_sock.state to TCP_CLOSED
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        if t6_sock.state is TCP_SYN_SENT then
            set t6_sock.state to TCP_CLOSED
            set t6_sock to tcp_clear_retx(t6_sock)
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        if t6_sock.state is TCP_SYN_RECEIVED then
            set t6_sock.tx_count to t6_sock.tx_count + 1
            set t6_sock.state to TCP_CLOSED
            set t6_sock to tcp_clear_retx(t6_sock)
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        if t6_sock.state is TCP_ESTABLISHED then
            set t6_sock.snd_nxt to t6_sock.snd_nxt + 1
            set t6_sock.tx_count to t6_sock.tx_count + 1
            set t6_sock.state to TCP_FIN_WAIT_1
            set t6_sock to tcp_arm_retx(t6_sock)
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        if t6_sock.state is TCP_CLOSE_WAIT then
            set t6_sock.snd_nxt to t6_sock.snd_nxt + 1
            set t6_sock.tx_count to t6_sock.tx_count + 1
            set t6_sock.state to TCP_LAST_ACK
            set t6_sock.close_deadline to t6_sock.now + TCP_CLOSE_TICKS
            set t6_sock to tcp_arm_retx(t6_sock)
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        if t6_sock.state is TCP_FIN_WAIT_2 or t6_sock.state is TCP_CLOSING or t6_sock.state is TCP_LAST_ACK then
            set t6_sock.close_deadline to t6_sock.now + TCP_CLOSE_TICKS
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        if t6_sock.state is TCP_TIME_WAIT then
            set t6_sock.state to TCP_CLOSED
            set t6_sock to tcp_clear_retx(t6_sock)
            give back {ok: yes, sock: t6_sock, reason: "ok"}
        end
        give back {ok: yes, sock: t6_sock, reason: "ok"}
    end

    to tcp_input(t7_sock, t7_src_ip, t7_dst_ip, t7_src_port, t7_dst_port, t7_seq, t7_ack, t7_flags, t7_payload, t7_window)
        if t7_sock.state is TCP_LISTEN then
            if has_flag(t7_flags, TCP_SYN) is 1 and has_flag(t7_flags, TCP_ACK) is 0 then
                set t7_child to tcp_new(t7_sock.iss + 1)
                set t7_child.local_ip to t7_dst_ip
                set t7_child.remote_ip to t7_src_ip
                set t7_child.local_port to t7_dst_port
                set t7_child.remote_port to t7_src_port
                set t7_child.irs to t7_seq
                set t7_child.rcv_nxt to t7_seq + 1
                set t7_child.state to TCP_SYN_RECEIVED
                set t7_child.tx_count to 1
                set t7_child to tcp_arm_retx(t7_child)
                give back {ok: yes, sock: t7_sock, child: t7_child, reason: "syn_received"}
            end
            give back {ok: no, sock: t7_sock, child: nothing, reason: "not_syn"}
        end

        if t7_window is not nothing then
            set t7_sock.snd_wnd to t7_window
        end

        if has_flag(t7_flags, TCP_RST) is 1 then
            if t7_sock.state is TCP_CLOSED then
                give back {ok: no, sock: t7_sock, child: nothing, reason: "closed"}
            end
            if t7_sock.state is TCP_SYN_SENT then
                if has_flag(t7_flags, TCP_ACK) is 1 and t7_ack is t7_sock.iss + 1 then
                    set t7_sock.reset to yes
                    set t7_sock.state to TCP_CLOSED
                    set t7_sock to tcp_clear_retx(t7_sock)
                    give back {ok: yes, sock: t7_sock, child: nothing, reason: "reset"}
                end
                give back {ok: no, sock: t7_sock, child: nothing, reason: "bad_rst"}
            end
            if t7_sock.rcv_wnd is 0 then
                if t7_seq is not t7_sock.rcv_nxt then
                    give back {ok: no, sock: t7_sock, child: nothing, reason: "bad_rst"}
                end
            else
                set t7_rst_offset to seq_delta(t7_seq, t7_sock.rcv_nxt)
                if t7_rst_offset < 0 or t7_rst_offset >= t7_sock.rcv_wnd then
                    give back {ok: no, sock: t7_sock, child: nothing, reason: "bad_rst"}
                end
            end
            set t7_sock.reset to yes
            set t7_sock.state to TCP_CLOSED
            set t7_sock to tcp_clear_retx(t7_sock)
            give back {ok: yes, sock: t7_sock, child: nothing, reason: "reset"}
        end

        if has_flag(t7_flags, TCP_SYN) is 1 then
            if has_flag(t7_flags, TCP_ACK) is 1 then
                if t7_sock.state is not TCP_SYN_SENT then
                    give back {ok: no, sock: t7_sock, child: nothing, reason: "unexpected_synack"}
                end
                if t7_ack is not t7_sock.iss + 1 then
                    give back {ok: no, sock: t7_sock, child: nothing, reason: "bad_ack"}
                end
                set t7_sock.irs to t7_seq
                set t7_sock.rcv_nxt to t7_seq + 1
                set t7_sock.snd_una to t7_ack
                set t7_sock.snd_nxt to t7_ack
                set t7_sock.state to TCP_ESTABLISHED
                set t7_sock.tx_count to t7_sock.tx_count + 1
                set t7_sock to tcp_clear_retx(t7_sock)
                give back {ok: yes, sock: t7_sock, child: nothing, reason: "established"}
            end
            if t7_sock.state is TCP_SYN_RECEIVED then
                set t7_sock.synack_resends to t7_sock.synack_resends + 1
                set t7_sock.tx_count to t7_sock.tx_count + 1
                give back {ok: yes, sock: t7_sock, child: nothing, reason: "synack_resend"}
            end
            give back {ok: no, sock: t7_sock, child: nothing, reason: "duplicate_syn"}
        end

        if has_flag(t7_flags, TCP_ACK) is 0 then
            give back {ok: no, sock: t7_sock, child: nothing, reason: "no_ack"}
        end

        if t7_sock.state is TCP_SYN_RECEIVED then
            if t7_ack is not t7_sock.iss + 1 then
                give back {ok: no, sock: t7_sock, child: nothing, reason: "bad_ack"}
            end
            set t7_sock.snd_una to t7_ack
            set t7_sock.snd_nxt to t7_ack
            set t7_sock.state to TCP_ESTABLISHED
            set t7_sock to tcp_clear_retx(t7_sock)
        else
            if t7_sock.state is TCP_SYN_SENT then
                give back {ok: no, sock: t7_sock, child: nothing, reason: "early_ack"}
            end
            if t7_sock.state is TCP_CLOSED then
                give back {ok: no, sock: t7_sock, child: nothing, reason: "closed"}
            end
            if seq_lt(t7_ack, t7_sock.snd_una) is yes then
                give back {ok: no, sock: t7_sock, child: nothing, reason: "stale_ack"}
            end
            if seq_gt(t7_ack, t7_sock.snd_nxt) is yes then
                give back {ok: no, sock: t7_sock, child: nothing, reason: "ack_beyond"}
            end
            set t7_sock.snd_una to t7_ack
            if t7_ack is t7_sock.snd_nxt then
                set t7_sock to tcp_clear_retx(t7_sock)
            end
            if t7_sock.state is TCP_FIN_WAIT_1 and t7_sock.snd_una is t7_sock.snd_nxt then
                if t7_sock.peer_closed is yes then
                    set t7_sock.state to TCP_TIME_WAIT
                    set t7_sock.time_wait_deadline to t7_sock.now + TCP_TIME_WAIT_TICKS
                else
                    set t7_sock.state to TCP_FIN_WAIT_2
                    set t7_sock.close_deadline to t7_sock.now + TCP_CLOSE_TICKS
                end
            end
            if t7_sock.state is TCP_CLOSING and t7_sock.snd_una is t7_sock.snd_nxt then
                set t7_sock.state to TCP_TIME_WAIT
                set t7_sock.time_wait_deadline to t7_sock.now + TCP_TIME_WAIT_TICKS
            end
            if t7_sock.state is TCP_LAST_ACK and t7_sock.snd_una is t7_sock.snd_nxt then
                set t7_sock.state to TCP_CLOSED
                set t7_sock to tcp_clear_retx(t7_sock)
            end
        end

        if t7_sock.state is TCP_TIME_WAIT and length(t7_payload) > 0 then
            set t7_sock.tx_count to t7_sock.tx_count + 1
            give back {ok: no, sock: t7_sock, child: nothing, reason: "time_wait"}
        end

        if length(t7_payload) > 0 then
            if t7_seq is t7_sock.rcv_nxt then
                set t7_space to TCP_RX_MAX - length(t7_sock.rx)
                set t7_copied to length(t7_payload)
                if t7_copied > t7_space then
                    set t7_copied to t7_space
                end
                if t7_copied > 0 then
                    set t7_sock.rx to t7_sock.rx + text.slice(t7_payload, 0, t7_copied)
                end
                set t7_sock.rcv_nxt to t7_sock.rcv_nxt + t7_copied
                set t7_sock.rcv_wnd to TCP_RX_MAX - length(t7_sock.rx)
                set t7_sock.tx_count to t7_sock.tx_count + 1
            else
                set t7_sock.tx_count to t7_sock.tx_count + 1
                give back {ok: no, sock: t7_sock, child: nothing, reason: "out_of_order_data"}
            end
        end

        if has_flag(t7_flags, TCP_FIN) is 1 then
            if t7_seq + length(t7_payload) is t7_sock.rcv_nxt then
                set t7_sock.rcv_nxt to t7_sock.rcv_nxt + 1
                set t7_sock.peer_closed to yes
                set t7_sock.tx_count to t7_sock.tx_count + 1
                if t7_sock.state is TCP_ESTABLISHED then
                    set t7_sock.state to TCP_CLOSE_WAIT
                end
                if t7_sock.state is TCP_FIN_WAIT_1 then
                    if t7_sock.snd_una is t7_sock.snd_nxt then
                        set t7_sock.state to TCP_TIME_WAIT
                        set t7_sock.time_wait_deadline to t7_sock.now + TCP_TIME_WAIT_TICKS
                        set t7_sock to tcp_clear_retx(t7_sock)
                    else
                        set t7_sock.state to TCP_CLOSING
                        set t7_sock.close_deadline to t7_sock.now + TCP_CLOSE_TICKS
                    end
                end
                if t7_sock.state is TCP_FIN_WAIT_2 then
                    set t7_sock.state to TCP_TIME_WAIT
                    set t7_sock.time_wait_deadline to t7_sock.now + TCP_TIME_WAIT_TICKS
                    set t7_sock to tcp_clear_retx(t7_sock)
                end
            else
                set t7_sock.tx_count to t7_sock.tx_count + 1
                give back {ok: no, sock: t7_sock, child: nothing, reason: "out_of_order_fin"}
            end
        end

        give back {ok: yes, sock: t7_sock, child: nothing, reason: "ok"}
    end

    to tcp_send(s6_sock, s6_data)
        if s6_sock.state is not TCP_ESTABLISHED and s6_sock.state is not TCP_CLOSE_WAIT then
            give back {ok: no, sock: s6_sock, sent: 0, reason: "bad_state"}
        end
        if length(s6_data) > TCP_TX_MAX then
            give back {ok: no, sock: s6_sock, sent: 0, reason: "too_large"}
        end
        if length(s6_data) is 0 then
            give back {ok: yes, sock: s6_sock, sent: 0, reason: "ok"}
        end
        set s6_in_flight to seq_delta(s6_sock.snd_nxt, s6_sock.snd_una)
        if s6_in_flight < 0 then
            set s6_in_flight to 0
        end
        if s6_sock.snd_wnd <= 0 then
            give back {ok: no, sock: s6_sock, sent: 0, reason: "zero_window"}
        end
        if s6_in_flight >= s6_sock.snd_wnd then
            give back {ok: no, sock: s6_sock, sent: 0, reason: "window_full"}
        end
        if length(s6_data) > s6_sock.snd_wnd - s6_in_flight then
            give back {ok: no, sock: s6_sock, sent: 0, reason: "window_exceeded"}
        end
        set s6_sock.snd_nxt to s6_sock.snd_nxt + length(s6_data)
        set s6_sock.tx_count to s6_sock.tx_count + 1
        set s6_sock to tcp_arm_retx(s6_sock)
        give back {ok: yes, sock: s6_sock, sent: length(s6_data), reason: "ok"}
    end

    to tcp_tick(t8_sock, t8_now)
        set t8_sock.now to t8_now
        if t8_sock.state is TCP_TIME_WAIT and t8_sock.time_wait_deadline > 0 and t8_now >= t8_sock.time_wait_deadline then
            set t8_sock.state to TCP_CLOSED
            set t8_sock to tcp_clear_retx(t8_sock)
            give back {sock: t8_sock, fired: "time_wait", reason: "ok"}
        end
        if t8_sock.close_deadline > 0 and t8_now >= t8_sock.close_deadline then
            if t8_sock.state is TCP_FIN_WAIT_2 or t8_sock.state is TCP_CLOSING or t8_sock.state is TCP_LAST_ACK then
                set t8_sock.state to TCP_CLOSED
                set t8_sock.close_deadline to 0
                set t8_sock to tcp_clear_retx(t8_sock)
                give back {sock: t8_sock, fired: "close", reason: "ok"}
            end
        end
        if t8_sock.retx_pending is yes and t8_sock.retx_count > 0 and t8_now >= t8_sock.retx_deadline then
            set t8_sock.retx_attempts to t8_sock.retx_attempts + 1
            if t8_sock.retx_attempts > TCP_RETX_ATTEMPTS_MAX then
                set t8_sock.state to TCP_CLOSED
                set t8_sock.reset to yes
                set t8_sock to tcp_clear_retx(t8_sock)
                give back {sock: t8_sock, fired: "retx_exhausted", reason: "ok"}
            end
            set t8_sock.retransmits to t8_sock.retransmits + 1
            set t8_sock.tx_count to t8_sock.tx_count + 1
            if t8_sock.retx_rto < TCP_RTO_MAX then
                set t8_sock.retx_rto to t8_sock.retx_rto * 2
                if t8_sock.retx_rto > TCP_RTO_MAX then
                    set t8_sock.retx_rto to TCP_RTO_MAX
                end
            end
            set t8_sock.retx_deadline to t8_now + t8_sock.retx_rto
            give back {sock: t8_sock, fired: "retransmit", reason: "ok"}
        end
        give back {sock: t8_sock, fired: "none", reason: "ok"}
    end

    to tcp_dispatch(d2_socks, d2_src_ip, d2_dst_ip, d2_src_port, d2_dst_port, d2_seq, d2_ack, d2_flags, d2_payload, d2_window)
        set d2_found to tcp_find(d2_socks, d2_src_ip, d2_dst_ip, d2_src_port, d2_dst_port)
        if d2_found.match is not nothing then
            give back tcp_input(d2_found.match, d2_src_ip, d2_dst_ip, d2_src_port, d2_dst_port, d2_seq, d2_ack, d2_flags, d2_payload, d2_window)
        end
        if d2_found.listener is not nothing and has_flag(d2_flags, TCP_SYN) is 1 and has_flag(d2_flags, TCP_ACK) is 0 then
            set d2_child to tcp_new(d2_found.listener.iss + 1)
            set d2_child.local_ip to d2_dst_ip
            set d2_child.remote_ip to d2_src_ip
            set d2_child.local_port to d2_dst_port
            set d2_child.remote_port to d2_src_port
            set d2_child.irs to d2_seq
            set d2_child.rcv_nxt to d2_seq + 1
            set d2_child.state to TCP_SYN_RECEIVED
            set d2_child.tx_count to 1
            set d2_child to tcp_arm_retx(d2_child)
            give back {ok: yes, sock: d2_found.listener, child: d2_child, reason: "syn_received"}
        end
        give back {ok: no, sock: nothing, child: nothing, reason: "no_match"}
    end

    export all
end
