test "net: ARP cache stores entries, refreshes and evicts the oldest"
    import SimNet
    set arp to SimNet.arp_new(4)
    expect arp.kind to be "arp"
    expect arp.limit to be 4
    expect arp.evictions to be 0

    set arp to SimNet.arp_add(arp, SimNet.ipv4(10, 0, 2, 1), "aa:00:00:00:00:01")
    set arp to SimNet.arp_add(arp, SimNet.ipv4(10, 0, 2, 2), "aa:00:00:00:00:02")
    set arp to SimNet.arp_add(arp, SimNet.ipv4(10, 0, 2, 3), "aa:00:00:00:00:03")
    set arp to SimNet.arp_add(arp, SimNet.ipv4(10, 0, 2, 4), "aa:00:00:00:00:04")
    expect length(arp.entries) to be 4
    expect SimNet.arp_lookup(arp, SimNet.ipv4(10, 0, 2, 3)) to be "aa:00:00:00:00:03"

    set arp to SimNet.arp_add(arp, SimNet.ipv4(10, 0, 2, 3), "aa:00:00:00:00:33")
    expect length(arp.entries) to be 4
    expect SimNet.arp_lookup(arp, SimNet.ipv4(10, 0, 2, 3)) to be "aa:00:00:00:00:33"
    expect arp.evictions to be 0

    set arp to SimNet.arp_add(arp, SimNet.ipv4(10, 0, 2, 5), "aa:00:00:00:00:05")
    expect length(arp.entries) to be 4
    expect arp.evictions to be 1
    expect SimNet.arp_lookup(arp, SimNet.ipv4(10, 0, 2, 1)) to be nothing
    expect SimNet.arp_lookup(arp, SimNet.ipv4(10, 0, 2, 5)) to be "aa:00:00:00:00:05"
    expect SimNet.arp_lookup(arp, SimNet.ipv4(10, 0, 2, 99)) to be nothing
end

test "net: IPv4 destination filtering and fragment rejection mirror the kernel"
    import SimNet
    set local to SimNet.ipv4(10, 0, 2, 15)
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set broadcast to SimNet.ipv4(10, 0, 2, 255)
    expect SimNet.ip_destination_ok(local, loopback, local) to be yes
    expect SimNet.ip_destination_ok(local, loopback, loopback) to be yes
    expect SimNet.ip_destination_ok(local, loopback, 4294967295) to be yes
    expect SimNet.ip_destination_ok(local, loopback, SimNet.ipv4(192, 0, 2, 1)) to be no
    expect SimNet.ip_destination_ok_broadcast(local, loopback, broadcast, local) to be yes
    expect SimNet.ip_destination_ok_broadcast(local, loopback, broadcast, broadcast) to be yes
    expect SimNet.ip_destination_ok_broadcast(local, loopback, broadcast, 4294967295) to be yes
    expect SimNet.ip_destination_ok_broadcast(local, loopback, broadcast, SimNet.ipv4(10, 0, 3, 255)) to be no
    expect SimNet.ip_fragment_reject(0) to be no
    expect SimNet.ip_fragment_reject(16384) to be no
    expect SimNet.ip_fragment_reject(8192) to be yes
    expect SimNet.ip_fragment_reject(16383) to be yes
end

test "net: UDP bind conflicts, MTU boundaries and zero-length datagrams"
    import SimNet
    set udp_max to 1472
    set sock to SimNet.udp_new(0)
    expect sock.bound to be no
    set bound to SimNet.udp_bind(sock, 9000, [])
    expect bound.ok to be yes
    expect bound.sock.bound to be yes
    expect bound.sock.port to be 9000

    set again to SimNet.udp_bind(bound.sock, 9001, [])
    expect again.ok to be no
    expect again.reason to be "already_bound"

    set other to SimNet.udp_new(0)
    set conflict to SimNet.udp_bind(other, 9000, [9000])
    expect conflict.ok to be no
    expect conflict.reason to be "addr_in_use"

    set big to ""
    repeat 1472 times
        set big to big + "x"
    end
    set accepted to SimNet.udp_input(bound.sock, big, udp_max)
    expect accepted.ok to be yes
    set received to SimNet.udp_recvfrom(accepted.sock)
    expect received.ok to be yes
    expect received.length to be 1472
    expect length(received.data) to be 1472

    set oversized to big + "x"
    set dropped to SimNet.udp_input(received.sock, oversized, udp_max)
    expect dropped.ok to be no
    expect dropped.reason to be "too_large"
    expect dropped.sock.dropped to be 1
    expect dropped.sock.truncated to be 1

    set zero to SimNet.udp_input(dropped.sock, "", udp_max)
    expect zero.ok to be yes
    set zero_recv to SimNet.udp_recvfrom(zero.sock)
    expect zero_recv.ok to be yes
    expect zero_recv.length to be 0
    expect zero_recv.data to be ""
    set empty to SimNet.udp_recvfrom(zero_recv.sock)
    expect empty.ok to be no
    expect empty.reason to be "empty"

    set zero_port to SimNet.udp_bind(SimNet.udp_new(0), 0, [])
    expect zero_port.ok to be no
    expect zero_port.reason to be "bad_port"
    set max_port to SimNet.udp_bind(SimNet.udp_new(0), 65535, [])
    expect max_port.ok to be yes
    set over_port to SimNet.udp_bind(SimNet.udp_new(0), 65536, [])
    expect over_port.ok to be no
    expect over_port.reason to be "bad_port"

    set overflow to SimNet.udp_new(0)
    set overflow_bound to SimNet.udp_bind(overflow, 9100, [])
    set q1 to SimNet.udp_input(overflow_bound.sock, "0", udp_max)
    set q2 to SimNet.udp_input(q1.sock, "1", udp_max)
    set q3 to SimNet.udp_input(q2.sock, "2", udp_max)
    set q4 to SimNet.udp_input(q3.sock, "3", udp_max)
    set q5 to SimNet.udp_input(q4.sock, "4", udp_max)
    expect q5.ok to be yes
    expect length(q5.sock.queue) to be 4
    expect q5.sock.dropped to be 1
    set d1 to SimNet.udp_recvfrom(q5.sock)
    expect d1.data to be "1"
    set d2 to SimNet.udp_recvfrom(d1.sock)
    expect d2.data to be "2"
    set d3 to SimNet.udp_recvfrom(d2.sock)
    expect d3.data to be "3"
    set d4 to SimNet.udp_recvfrom(d3.sock)
    expect d4.data to be "4"
    set d5 to SimNet.udp_recvfrom(d4.sock)
    expect d5.ok to be no
    expect d5.reason to be "empty"
end

test "net: TCP handshake rejects malformed SYN-ACK and out-of-window ACKs"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set client to SimNet.tcp_new(1000)
    set connected to SimNet.tcp_connect(client, loopback, 8080)
    expect connected.ok to be yes
    expect connected.sock.state to be "syn_sent"
    expect connected.sock.tx_count to be 1
    set client to connected.sock

    set bad to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 5000, 1002, tcp_syn + tcp_ack, "")
    expect bad.ok to be no
    expect bad.reason to be "bad_ack"
    expect bad.sock.state to be "syn_sent"

    set early to SimNet.tcp_input(bad.sock, loopback, loopback, 8080, 0, 5001, 1001, tcp_ack, "")
    expect early.ok to be no
    expect early.reason to be "early_ack"
    expect early.sock.state to be "syn_sent"

    set good to SimNet.tcp_input(early.sock, loopback, loopback, 8080, 0, 5000, 1001, tcp_syn + tcp_ack, "")
    expect good.ok to be yes
    expect good.sock.state to be "established"
    expect good.sock.rcv_nxt to be 5001
    expect good.sock.snd_una to be 1001

    set beyond to SimNet.tcp_input(good.sock, loopback, loopback, 8080, 0, 5001, 1200, tcp_ack, "")
    expect beyond.ok to be no
    expect beyond.reason to be "ack_beyond"
    expect beyond.sock.snd_una to be 1001

    set stale to SimNet.tcp_input(beyond.sock, loopback, loopback, 8080, 0, 5001, 1000, tcp_ack, "")
    expect stale.ok to be no
    expect stale.reason to be "stale_ack"
    expect stale.sock.snd_una to be 1001
end

test "net: TCP SYN_RECEIVED re-emits SYN-ACK and validates the final ACK"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set listener to SimNet.tcp_new(5000)
    set listening to SimNet.tcp_listen(listener, 8080, [])
    expect listening.ok to be yes
    expect listening.sock.state to be "listen"
    set listener to listening.sock

    set syn to SimNet.tcp_input(listener, loopback, loopback, 40000, 8080, 7000, 0, tcp_syn, "")
    expect syn.ok to be yes
    expect syn.reason to be "syn_received"
    expect syn.child.state to be "syn_received"
    expect syn.child.rcv_nxt to be 7001
    set child to syn.child

    set duplicate to SimNet.tcp_input(child, loopback, loopback, 40000, 8080, 7000, 0, tcp_syn, "")
    expect duplicate.ok to be yes
    expect duplicate.reason to be "synack_resend"
    expect duplicate.sock.synack_resends to be 1
    expect duplicate.sock.tx_count to be 2

    set bad_ack to SimNet.tcp_input(duplicate.sock, loopback, loopback, 40000, 8080, 7001, 9000, tcp_ack, "")
    expect bad_ack.ok to be no
    expect bad_ack.reason to be "bad_ack"
    expect bad_ack.sock.state to be "syn_received"

    set established to SimNet.tcp_input(bad_ack.sock, loopback, loopback, 40000, 8080, 7001, bad_ack.sock.iss + 1, tcp_ack, "")
    expect established.ok to be yes
    expect established.sock.state to be "established"
end

test "net: TCP close rejects duplicate listeners and handles every state"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set tcp_fin to 1
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set first to SimNet.tcp_new(1)
    set listen_first to SimNet.tcp_listen(first, 8080, [])
    expect listen_first.ok to be yes

    set second to SimNet.tcp_new(2)
    set conflict to SimNet.tcp_listen(second, 8080, [8080])
    expect conflict.ok to be no
    expect conflict.reason to be "addr_in_use"

    set relisten to SimNet.tcp_listen(listen_first.sock, 8081, [])
    expect relisten.ok to be no
    expect relisten.reason to be "bad_state"

    set closed_listen to SimNet.tcp_close(listen_first.sock)
    expect closed_listen.ok to be yes
    expect closed_listen.sock.state to be "closed"

    set relisten_after_close to SimNet.tcp_listen(SimNet.tcp_new(99), 8080, [])
    expect relisten_after_close.ok to be yes
    expect relisten_after_close.sock.state to be "listen"

    set zero_listen to SimNet.tcp_listen(SimNet.tcp_new(10), 0, [])
    expect zero_listen.ok to be no
    expect zero_listen.reason to be "bad_port"
    set one_listen to SimNet.tcp_listen(SimNet.tcp_new(16), 1, [])
    expect one_listen.ok to be yes
    set max_listen to SimNet.tcp_listen(SimNet.tcp_new(11), 65535, [])
    expect max_listen.ok to be yes
    set over_listen to SimNet.tcp_listen(SimNet.tcp_new(12), 65536, [])
    expect over_listen.ok to be no
    expect over_listen.reason to be "bad_port"
    set zero_connect to SimNet.tcp_connect(SimNet.tcp_new(13), loopback, 0)
    expect zero_connect.ok to be no
    expect zero_connect.reason to be "bad_port"
    set one_connect to SimNet.tcp_connect(SimNet.tcp_new(17), loopback, 1)
    expect one_connect.ok to be yes
    set over_connect to SimNet.tcp_connect(SimNet.tcp_new(14), loopback, 65536)
    expect over_connect.ok to be no
    expect over_connect.reason to be "bad_port"
    set max_connect to SimNet.tcp_connect(SimNet.tcp_new(15), loopback, 65535)
    expect max_connect.ok to be yes

    set client to SimNet.tcp_new(1000)
    set connected to SimNet.tcp_connect(client, loopback, 8080)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 5000, 1001, tcp_syn + tcp_ack, "")
    expect established.sock.state to be "established"

    set closing to SimNet.tcp_close(established.sock)
    expect closing.ok to be yes
    expect closing.sock.state to be "fin_wait_1"

    set peer_fin to SimNet.tcp_input(closing.sock, loopback, loopback, 8080, 0, 5001, closing.sock.snd_nxt, tcp_fin + tcp_ack, "")
    expect peer_fin.ok to be yes
    expect peer_fin.sock.state to be "time_wait"

    set time_wait_close to SimNet.tcp_close(peer_fin.sock)
    expect time_wait_close.sock.state to be "closed"
end

test "net: TCP out-of-order FIN does not change state and EOF is clean"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set tcp_fin to 1
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set client to SimNet.tcp_new(2000)
    set connected to SimNet.tcp_connect(client, loopback, 8080)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 6000, 2001, tcp_syn + tcp_ack, "")
    set client to established.sock
    expect client.state to be "established"

    set out_of_order to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 6101, client.snd_nxt, tcp_fin + tcp_ack, "")
    expect out_of_order.ok to be no
    expect out_of_order.reason to be "out_of_order_fin"
    expect out_of_order.sock.state to be "established"
    expect out_of_order.sock.peer_closed to be no

    set in_order to SimNet.tcp_input(out_of_order.sock, loopback, loopback, 8080, 0, 6001, out_of_order.sock.snd_nxt, tcp_fin + tcp_ack, "")
    expect in_order.ok to be yes
    expect in_order.sock.state to be "close_wait"
    expect in_order.sock.peer_closed to be yes

    set eof to SimNet.tcp_recv(in_order.sock)
    expect eof.ok to be yes
    expect eof.eof to be yes
    expect eof.length to be 0

    set closing to SimNet.tcp_close(eof.sock)
    expect closing.sock.state to be "last_ack"
    set finished to SimNet.tcp_input(closing.sock, loopback, loopback, 8080, 0, closing.sock.rcv_nxt, closing.sock.snd_nxt, tcp_ack, "")
    expect finished.sock.state to be "closed"
end

test "net: TCP RST and SYN_RECEIVED close abandon the socket"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set tcp_rst to 4
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set client to SimNet.tcp_new(3000)
    set connected to SimNet.tcp_connect(client, loopback, 8080)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 7000, 3001, tcp_syn + tcp_ack, "")
    set reset to SimNet.tcp_input(established.sock, loopback, loopback, 8080, 0, 7001, established.sock.snd_nxt, tcp_rst, "")
    expect reset.ok to be yes
    expect reset.sock.state to be "closed"
    expect reset.sock.reset to be yes
    set recv to SimNet.tcp_recv(reset.sock)
    expect recv.ok to be no
    expect recv.reason to be "reset"

    set listener to SimNet.tcp_new(4000)
    set listening to SimNet.tcp_listen(listener, 9090, [])
    set syn to SimNet.tcp_input(listening.sock, loopback, loopback, 41000, 9090, 8000, 0, tcp_syn, "")
    expect syn.child.state to be "syn_received"
    set closed to SimNet.tcp_close(syn.child)
    expect closed.ok to be yes
    expect closed.sock.state to be "closed"
    expect closed.sock.tx_count to be 2
end

test "net: TCP closed and TIME_WAIT sockets reject payload"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set tcp_fin to 1
    set tcp_rst to 4
    set loopback to SimNet.ipv4(127, 0, 0, 1)

    set client to SimNet.tcp_new(3400)
    set connected to SimNet.tcp_connect(client, loopback, 8090)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8090, 0, 7000, 3401, tcp_syn + tcp_ack, "")
    set client to established.sock
    expect client.state to be "established"

    set reset to SimNet.tcp_input(client, loopback, loopback, 8090, 0, client.rcv_nxt, client.snd_nxt, tcp_rst, "")
    expect reset.sock.state to be "closed"
    expect reset.sock.reset to be yes

    set closed_data to SimNet.tcp_input(reset.sock, loopback, loopback, 8090, 0, reset.sock.rcv_nxt, reset.sock.snd_nxt, tcp_ack, "data")
    expect closed_data.ok to be no
    expect closed_data.reason to be "closed"
    expect closed_data.sock.rx to be ""
    expect closed_data.sock.rcv_nxt to be 7001

    set wait_client to SimNet.tcp_new(3500)
    set wait_connected to SimNet.tcp_connect(wait_client, loopback, 8091)
    set wait_client to wait_connected.sock
    set wait_established to SimNet.tcp_input(wait_client, loopback, loopback, 8091, 0, 7100, 3501, tcp_syn + tcp_ack, "")
    set wait_client to wait_established.sock
    set wait_closing to SimNet.tcp_close(wait_client)
    expect wait_closing.sock.state to be "fin_wait_1"

    set wait_fin to SimNet.tcp_input(wait_closing.sock, loopback, loopback, 8091, 0, wait_closing.sock.rcv_nxt, wait_closing.sock.snd_nxt, tcp_fin + tcp_ack, "")
    expect wait_fin.sock.state to be "time_wait"
    set wait_rcv to wait_fin.sock.rcv_nxt

    set wait_data to SimNet.tcp_input(wait_fin.sock, loopback, loopback, 8091, 0, wait_rcv, wait_fin.sock.snd_nxt, tcp_ack, "data")
    expect wait_data.ok to be no
    expect wait_data.reason to be "time_wait"
    expect wait_data.sock.state to be "time_wait"
    expect wait_data.sock.rx to be ""
    expect wait_data.sock.rcv_nxt to be wait_rcv
end

test "net: TCP RST is validated against connection sequence space"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set tcp_rst to 4
    set loopback to SimNet.ipv4(127, 0, 0, 1)

    set client to SimNet.tcp_new(3600)
    set connected to SimNet.tcp_connect(client, loopback, 8092)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8092, 0, 7200, 3601, tcp_syn + tcp_ack, "")
    set client to established.sock
    expect client.state to be "established"

    set stale to SimNet.tcp_input(client, loopback, loopback, 8092, 0, client.rcv_nxt - 1, client.snd_nxt, tcp_rst, "")
    expect stale.ok to be no
    expect stale.reason to be "bad_rst"
    expect stale.sock.state to be "established"
    expect stale.sock.reset to be no

    set far to SimNet.tcp_input(stale.sock, loopback, loopback, 8092, 0, stale.sock.rcv_nxt + 1024, stale.sock.snd_nxt, tcp_rst, "")
    expect far.ok to be no
    expect far.reason to be "bad_rst"
    expect far.sock.state to be "established"
    expect far.sock.reset to be no

    set send_seq to SimNet.tcp_input(far.sock, loopback, loopback, 8092, 0, far.sock.snd_nxt, far.sock.snd_nxt, tcp_rst, "")
    expect send_seq.ok to be no
    expect send_seq.reason to be "bad_rst"
    expect send_seq.sock.state to be "established"
    expect send_seq.sock.reset to be no

    set valid to SimNet.tcp_input(send_seq.sock, loopback, loopback, 8092, 0, send_seq.sock.rcv_nxt, send_seq.sock.snd_nxt, tcp_rst, "")
    expect valid.ok to be yes
    expect valid.sock.state to be "closed"
    expect valid.sock.reset to be yes

    set syn_client to SimNet.tcp_new(3700)
    set syn_sent to SimNet.tcp_connect(syn_client, loopback, 8093)
    expect syn_sent.sock.state to be "syn_sent"
    set syn_bad_rst to SimNet.tcp_input(syn_sent.sock, loopback, loopback, 8093, 0, 5000, 3702, tcp_rst + tcp_ack, "")
    expect syn_bad_rst.ok to be no
    expect syn_bad_rst.reason to be "bad_rst"
    expect syn_bad_rst.sock.state to be "syn_sent"
    expect syn_bad_rst.sock.reset to be no
    set syn_good_rst to SimNet.tcp_input(syn_bad_rst.sock, loopback, loopback, 8093, 0, 5000, 3701, tcp_rst + tcp_ack, "")
    expect syn_good_rst.ok to be yes
    expect syn_good_rst.sock.state to be "closed"
    expect syn_good_rst.sock.reset to be yes
end

test "net: peer FIN keeps unacknowledged retransmission state until it is ACKed"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set tcp_fin to 1
    set loopback to SimNet.ipv4(127, 0, 0, 1)

    set client to SimNet.tcp_new(7300)
    set connected to SimNet.tcp_connect(client, loopback, 8095)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8095, 0, 7400, 7301, tcp_syn + tcp_ack, "")
    set client to established.sock
    expect client.state to be "established"

    set sent to SimNet.tcp_send(client, "DATA")
    expect sent.ok to be yes
    expect sent.sock.retx_pending to be yes
    set client to sent.sock

    set close_wait to SimNet.tcp_input(client, loopback, loopback, 8095, 0, client.rcv_nxt, client.snd_una, tcp_fin + tcp_ack, "")
    expect close_wait.sock.state to be "close_wait"
    expect close_wait.sock.retx_pending to be yes

    set now to close_wait.sock.retx_deadline
    set retransmitted to SimNet.tcp_tick(close_wait.sock, now)
    expect retransmitted.fired to be "retransmit"
    expect retransmitted.sock.retx_pending to be yes
    expect retransmitted.sock.retransmits to be 1

    set waiting to SimNet.tcp_new(7500)
    set wait_connected to SimNet.tcp_connect(waiting, loopback, 8096)
    set waiting to wait_connected.sock
    set wait_established to SimNet.tcp_input(waiting, loopback, loopback, 8096, 0, 7600, 7501, tcp_syn + tcp_ack, "")
    set waiting to wait_established.sock
    set wait_sent to SimNet.tcp_send(waiting, "WXYZ")
    expect wait_sent.sock.retx_pending to be yes
    set wait_closing to SimNet.tcp_close(wait_sent.sock)
    expect wait_closing.sock.state to be "fin_wait_1"
    expect wait_closing.sock.retx_pending to be yes

    set closing to SimNet.tcp_input(wait_closing.sock, loopback, loopback, 8096, 0, wait_closing.sock.rcv_nxt, wait_closing.sock.snd_una, tcp_fin + tcp_ack, "")
    expect closing.sock.state to be "closing"
    expect closing.sock.retx_pending to be yes

    set closing_tick to SimNet.tcp_tick(closing.sock, closing.sock.retx_deadline)
    expect closing_tick.fired to be "retransmit"
    expect closing_tick.sock.retx_pending to be yes

    set acked to SimNet.tcp_input(closing_tick.sock, loopback, loopback, 8096, 0, closing_tick.sock.rcv_nxt, closing_tick.sock.snd_nxt, tcp_ack, "")
    expect acked.sock.state to be "time_wait"
    expect acked.sock.retx_pending to be no
end

test "net: TCP receive window tracks buffer occupancy and rejects overflow"
    import SimNet
    set tcp_syn to 2
    set tcp_ack to 16
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set fill to ""
    repeat 1024 times
        set fill to fill + "A"
    end

    set client to SimNet.tcp_new(3800)
    set connected to SimNet.tcp_connect(client, loopback, 8094)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8094, 0, 7300, 3801, tcp_syn + tcp_ack, "")
    set client to established.sock
    expect client.state to be "established"

    set filled to SimNet.tcp_input(client, loopback, loopback, 8094, 0, client.rcv_nxt, client.snd_nxt, tcp_ack, fill)
    expect filled.ok to be yes
    expect length(filled.sock.rx) to be 1024
    expect filled.sock.rcv_wnd to be 0
    expect filled.sock.rcv_nxt to be 7301 + 1024

    set filled_rcv to filled.sock.rcv_nxt
    set overflow to SimNet.tcp_input(filled.sock, loopback, loopback, 8094, 0, filled_rcv, filled.sock.snd_nxt, tcp_ack, "BBBB")
    expect overflow.ok to be yes
    expect length(overflow.sock.rx) to be 1024
    expect overflow.sock.rcv_nxt to be filled_rcv
    expect overflow.sock.rcv_wnd to be 0

    set drained to SimNet.tcp_recv(overflow.sock)
    expect drained.ok to be yes
    expect drained.length to be 1024
    expect length(drained.sock.rx) to be 0
    expect drained.sock.rcv_wnd to be 1024
end

test "net: TCP sequence math wraps around with signed 32-bit deltas"
    import SimNet
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    expect SimNet.seq_lt(5, 10) to be yes
    expect SimNet.seq_lt(10, 5) to be no
    expect SimNet.seq_lt(4294967290, 5) to be yes
    expect SimNet.seq_gt(5, 4294967290) to be yes
    expect SimNet.seq_delta(5, 4294967290) to be 11

    set client to SimNet.tcp_new(4294967290)
    set connected to SimNet.tcp_connect(client, loopback, 8080)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 5000, 4294967291, 18, "")
    expect established.sock.state to be "established"
    set client to established.sock
    set client.snd_una to 4294967295
    set client.snd_nxt to 5

    set wrapped to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 5000, 3, 16, "")
    expect wrapped.ok to be yes
    expect wrapped.sock.snd_una to be 3
    set client to wrapped.sock

    set beyond to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 5000, 10, 16, "")
    expect beyond.ok to be no
    expect beyond.reason to be "ack_beyond"
    expect beyond.sock.snd_una to be 3
    set client to beyond.sock

    set client.rcv_nxt to 4294967295
    set stale_rst to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 4294967294, client.snd_nxt, 4, "")
    expect stale_rst.ok to be no
    expect stale_rst.reason to be "bad_rst"
    expect stale_rst.sock.state to be "established"
    set wrapped_rst to SimNet.tcp_input(stale_rst.sock, loopback, loopback, 8080, 0, 2, stale_rst.sock.snd_nxt, 4, "")
    expect wrapped_rst.ok to be yes
    expect wrapped_rst.sock.state to be "closed"
    expect wrapped_rst.sock.reset to be yes
end

test "net: TCP endpoint lookup ignores CLOSED sockets that would mask a listener"
    import SimNet
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set listener to SimNet.tcp_new(5000)
    set listening to SimNet.tcp_listen(listener, 9099, [])
    set listener to listening.sock

    set stale to SimNet.tcp_new(6000)
    set stale.state to "syn_received"
    set stale.local_ip to loopback
    set stale.remote_ip to loopback
    set stale.local_port to 9099
    set stale.remote_port to 41000
    set stale.rcv_nxt to 7001
    set stale.snd_nxt to 6000
    set stale.snd_una to 6000

    set live_lookup to SimNet.tcp_find([listener, stale], loopback, loopback, 41000, 9099)
    expect live_lookup.match to be stale
    expect live_lookup.listener to be listener

    set stale.state to "closed"
    set closed_lookup to SimNet.tcp_find([listener, stale], loopback, loopback, 41000, 9099)
    expect closed_lookup.match to be nothing
    expect closed_lookup.listener to be listener

    set syn to SimNet.tcp_dispatch([listener, stale], loopback, loopback, 41000, 9099, 7100, 0, 2, "")
    expect syn.ok to be yes
    expect syn.reason to be "syn_received"
    expect syn.child.state to be "syn_received"
    expect syn.child.iss to be 5001
end

test "net: UDP ephemeral allocation skips bound ports and reports exhaustion"
    import SimNet
    set sock to SimNet.udp_new(0)
    set first to SimNet.udp_ephemeral(sock, [], 40000)
    expect first.ok to be yes
    expect first.port to be 40000
    expect first.next to be 40001

    set second to SimNet.udp_ephemeral(SimNet.udp_new(0), [40000, 40001], 40000)
    expect second.ok to be yes
    expect second.port to be 40002
    expect second.next to be 40003

    set bound to SimNet.udp_ephemeral(SimNet.udp_new(0), [], 40000)
    set again to SimNet.udp_ephemeral(bound.sock, [], 40001)
    expect again.ok to be yes
    expect again.port to be 40000
    expect again.reason to be "bound"

    set exhausted to SimNet.udp_ephemeral_limit(SimNet.udp_new(0), [40000, 40001], 40000, 2)
    expect exhausted.ok to be no
    expect exhausted.reason to be "exhausted"
    expect exhausted.port to be 0

    set wrapped to SimNet.udp_ephemeral_limit(SimNet.udp_new(0), [], 60999, 5)
    expect wrapped.ok to be yes
    expect wrapped.port to be 60999
    expect wrapped.next to be 40000
end

test "net: TCP send enforces state, size and send-window bounds"
    import SimNet
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set client to SimNet.tcp_new(1000)
    set connected to SimNet.tcp_connect(client, loopback, 8080)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8080, 0, 5000, 1001, 18, "")
    set client to established.sock
    expect client.state to be "established"

    set client.snd_wnd to 0
    set zero to SimNet.tcp_send(client, "A")
    expect zero.ok to be no
    expect zero.reason to be "zero_window"

    set client.snd_wnd to 4
    set too_much to SimNet.tcp_send(client, "ABCDE")
    expect too_much.ok to be no
    expect too_much.reason to be "window_exceeded"
    set fits to SimNet.tcp_send(too_much.sock, "ABCD")
    expect fits.ok to be yes
    expect fits.sent to be 4
    set full to SimNet.tcp_send(fits.sock, "A")
    expect full.ok to be no
    expect full.reason to be "window_full"

    set sock to full.sock
    set sock.snd_nxt to sock.snd_una
    set sock.snd_wnd to 1024
    set big to ""
    repeat 1025 times
        set big to big + "x"
    end
    set oversized to SimNet.tcp_send(sock, big)
    expect oversized.ok to be no
    expect oversized.reason to be "too_large"
    set sock to SimNet.tcp_clear_retx(oversized.sock)
    set before_tx_count to sock.tx_count
    set before_snd_nxt to sock.snd_nxt
    set null to SimNet.tcp_send(sock, "")
    expect null.ok to be yes
    expect null.sent to be 0
    expect null.sock.retx_pending to be no
    expect null.sock.tx_count to be before_tx_count
    expect null.sock.snd_nxt to be before_snd_nxt

    set sock to null.sock
    set sock.state to "closed"
    set closed to SimNet.tcp_send(sock, "A")
    expect closed.ok to be no
    expect closed.reason to be "bad_state"
end

test "net: TCP send honors peer-advertised window updates"
    import SimNet
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set client to SimNet.tcp_new(8100)
    set connected to SimNet.tcp_connect(client, loopback, 8081)
    set client to connected.sock
    set established to SimNet.tcp_input(client, loopback, loopback, 8081, 0, 9000, 8101, 18, "", 0)
    expect established.ok to be yes
    expect established.sock.state to be "established"
    expect established.sock.snd_wnd to be 0
    set client to established.sock
    set before_snd_nxt to client.snd_nxt
    set before_tx_count to client.tx_count
    set blocked to SimNet.tcp_send(client, "A")
    expect blocked.ok to be no
    expect blocked.reason to be "zero_window"
    expect blocked.sock.snd_wnd to be 0
    expect blocked.sock.snd_nxt to be before_snd_nxt
    expect blocked.sock.tx_count to be before_tx_count

    set reopened_input to SimNet.tcp_input(blocked.sock, loopback, loopback, 8081, 0, blocked.sock.rcv_nxt, blocked.sock.snd_nxt, 16, "", 4)
    expect reopened_input.ok to be yes
    expect reopened_input.sock.snd_wnd to be 4
    set reopened to SimNet.tcp_send(reopened_input.sock, "ABCD")
    expect reopened.ok to be yes
    expect reopened.sent to be 4
    expect reopened.sock.snd_wnd to be 4
end

test "net: TCP retransmission backoff, exhaustion and close timers"
    import SimNet
    set loopback to SimNet.ipv4(127, 0, 0, 1)
    set client to SimNet.tcp_new(7000)
    set connected to SimNet.tcp_connect(client, loopback, 8080)
    set client to connected.sock
    expect client.retx_pending to be yes
    expect client.retx_rto to be 10

    set max_rto to 0
    repeat 9 times
        set now to client.retx_deadline
        set ticked to SimNet.tcp_tick(client, now)
        set client to ticked.sock
        if client.retx_rto > max_rto then
            set max_rto to client.retx_rto
        end
    end
    expect client.state to be "closed"
    expect client.reset to be yes
    expect client.retransmits to be 8
    expect client.retx_pending to be no
    expect max_rto to be 100

    set waiting to SimNet.tcp_new(1)
    set waiting.state to "time_wait"
    set waiting.time_wait_deadline to 200
    set at_199 to SimNet.tcp_tick(waiting, 199)
    expect at_199.sock.state to be "time_wait"
    set at_200 to SimNet.tcp_tick(at_199.sock, 200)
    expect at_200.sock.state to be "closed"

    set closing to ["fin_wait_2", "closing", "last_ack"]
    for each state in closing
        set sock to SimNet.tcp_new(2)
        set sock.state to state
        set sock.close_deadline to 50
        set early to SimNet.tcp_tick(sock, 49)
        expect early.sock.state to be state
        set expired to SimNet.tcp_tick(early.sock, 50)
        expect expired.sock.state to be "closed"
    end
end
