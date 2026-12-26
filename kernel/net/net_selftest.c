#include "net.h"

#include "irq_timer.h"
#include "memutil.h"
#include "serial.h"

struct net_wait_ctx {
    uint32_t ip;
    struct net_tcp_socket *socket;
    struct net_tcp_socket *listener;
    struct net_tcp_socket *result;
};

static int net_selftest_fail(const char *stage)
{
    serial_puts("RBOS_L5_NET_FAIL ");
    serial_puts(stage);
    serial_puts("\n");
    serial_flush();
    return -1;
}

static void net_serial_mac(const uint8_t mac[NET_MAC_LEN])
{
    static const char digits[] = "0123456789abcdef";

    for (uint32_t index = 0; index < NET_MAC_LEN; ++index) {
        if (index != 0u) {
            serial_putc(':');
        }
        serial_putc(digits[(mac[index] >> 4) & 0xFu]);
        serial_putc(digits[mac[index] & 0xFu]);
    }
}

static void net_serial_ip(uint32_t ip)
{
    char text[16];

    net_ipv4_format(ip, text);
    serial_puts(text);
}

#define ST_ETH_IPV4 0x0800u
#define ST_IP_ICMP 1u
#define ST_IP_TCP 6u
#define ST_IP_UDP 17u
#define ST_TCP_FIN 0x01u
#define ST_TCP_SYN 0x02u
#define ST_TCP_RST 0x04u
#define ST_TCP_ACK 0x10u
#define ST_IP_OFFSET 14u
#define ST_L4_OFFSET 34u

struct st_eth_hdr {
    uint8_t dst[NET_MAC_LEN];
    uint8_t src[NET_MAC_LEN];
    uint16_t type;
} __attribute__((packed));

struct st_arp_hdr {
    uint16_t htype;
    uint16_t ptype;
    uint8_t hlen;
    uint8_t plen;
    uint16_t op;
    uint8_t sha[NET_MAC_LEN];
    uint32_t spa;
    uint8_t tha[NET_MAC_LEN];
    uint32_t tpa;
} __attribute__((packed));

struct st_ip_hdr {
    uint8_t version_ihl;
    uint8_t tos;
    uint16_t total_len;
    uint16_t id;
    uint16_t flags_frag;
    uint8_t ttl;
    uint8_t proto;
    uint16_t checksum;
    uint32_t src;
    uint32_t dst;
} __attribute__((packed));

struct st_udp_hdr {
    uint16_t src_port;
    uint16_t dst_port;
    uint16_t length;
    uint16_t checksum;
} __attribute__((packed));

struct st_tcp_hdr {
    uint16_t src_port;
    uint16_t dst_port;
    uint32_t seq;
    uint32_t ack;
    uint8_t data_offset;
    uint8_t flags;
    uint16_t window;
    uint16_t checksum;
    uint16_t urgent;
} __attribute__((packed));

struct st_icmp_hdr {
    uint8_t type;
    uint8_t code;
    uint16_t checksum;
    uint16_t id;
    uint16_t seq;
} __attribute__((packed));

#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
static uint16_t st_htons(uint16_t value)
{
    return __builtin_bswap16(value);
}

static uint32_t st_htonl(uint32_t value)
{
    return __builtin_bswap32(value);
}
#else
static uint16_t st_htons(uint16_t value)
{
    return value;
}

static uint32_t st_htonl(uint32_t value)
{
    return value;
}
#endif

static uint32_t st_sum(const uint8_t *data, uint32_t length, uint32_t sum)
{
    while (length >= 2u) {
        sum += ((uint32_t)data[0] << 8) | data[1];
        data += 2;
        length -= 2u;
    }
    if (length != 0u) {
        sum += (uint32_t)data[0] << 8;
    }

    return sum;
}

static uint16_t st_sum_finish(uint32_t sum)
{
    while ((sum >> 16) != 0u) {
        sum = (sum & 0xFFFFu) + (sum >> 16);
    }

    return (uint16_t)(~sum & 0xFFFFu);
}

static uint16_t st_checksum(const uint8_t *data, uint32_t length)
{
    return st_sum_finish(st_sum(data, length, 0));
}

static uint16_t st_l4_checksum(uint32_t src, uint32_t dst, uint8_t proto,
                               const uint8_t *segment, uint32_t length)
{
    uint8_t pseudo[12];
    uint32_t sum;

    memcpy(pseudo, &src, 4);
    memcpy(pseudo + 4, &dst, 4);
    pseudo[8] = 0;
    pseudo[9] = proto;
    pseudo[10] = (uint8_t)(length >> 8);
    pseudo[11] = (uint8_t)length;

    sum = st_sum(pseudo, sizeof(pseudo), 0);
    sum = st_sum(segment, length, sum);

    return st_sum_finish(sum);
}

static void st_finish_ipv4(uint8_t *frame, uint8_t proto, uint32_t src,
                           uint32_t dst, uint32_t payload_length,
                           uint16_t flags_frag)
{
    struct st_eth_hdr *eth = (struct st_eth_hdr *)frame;
    struct st_ip_hdr *ip = (struct st_ip_hdr *)(frame + ST_IP_OFFSET);

    memset(frame, 0, ST_IP_OFFSET);
    memset(ip, 0, sizeof(*ip));

    memcpy(eth->dst, net_mac(), NET_MAC_LEN);
    eth->src[0] = 0x02;
    eth->src[1] = 0x52;
    eth->src[2] = 0x42;
    eth->src[3] = 0x4F;
    eth->src[4] = 0x00;
    eth->src[5] = 0x02;
    eth->type = st_htons(ST_ETH_IPV4);

    ip->version_ihl = 0x45u;
    ip->total_len = st_htons((uint16_t)(sizeof(*ip) + payload_length));
    ip->id = st_htons(1);
    ip->flags_frag = st_htons(flags_frag);
    ip->ttl = 64;
    ip->proto = proto;
    ip->src = src;
    ip->dst = dst;
    ip->checksum = 0;
    ip->checksum = st_htons(st_checksum((const uint8_t *)ip, sizeof(*ip)));
}

static uint32_t st_build_udp(uint8_t *frame, uint32_t src, uint32_t dst,
                             uint16_t src_port, uint16_t dst_port,
                             const void *data, uint32_t length, int good)
{
    struct st_udp_hdr *udp = (struct st_udp_hdr *)(frame + ST_L4_OFFSET);
    uint32_t total = (uint32_t)sizeof(*udp) + length;
    uint16_t checksum;

    memset(udp, 0, sizeof(*udp));
    udp->src_port = st_htons(src_port);
    udp->dst_port = st_htons(dst_port);
    udp->length = st_htons((uint16_t)total);
    if (length != 0u && data != 0) {
        memcpy(frame + ST_L4_OFFSET + sizeof(*udp), data, length);
    }

    checksum = st_l4_checksum(src, dst, ST_IP_UDP,
                              frame + ST_L4_OFFSET, total);
    if (checksum == 0u) {
        checksum = 0xFFFFu;
    }
    if (good == 0) {
        checksum = (uint16_t)~checksum;
    }
    udp->checksum = st_htons(checksum);

    st_finish_ipv4(frame, ST_IP_UDP, src, dst, total, 0);
    return ST_L4_OFFSET + total;
}

static uint32_t st_build_tcp(uint8_t *frame, uint32_t src, uint32_t dst,
                             uint16_t src_port, uint16_t dst_port,
                             uint32_t seq, uint32_t ack, uint8_t flags,
                             const void *data, uint32_t length, int good)
{
    struct st_tcp_hdr *tcp = (struct st_tcp_hdr *)(frame + ST_L4_OFFSET);
    uint32_t total = (uint32_t)sizeof(*tcp) + length;
    uint16_t checksum;

    memset(tcp, 0, sizeof(*tcp));
    tcp->src_port = st_htons(src_port);
    tcp->dst_port = st_htons(dst_port);
    tcp->seq = st_htonl(seq);
    tcp->ack = st_htonl(ack);
    tcp->data_offset = 0x50u;
    tcp->flags = flags;
    tcp->window = st_htons(NET_TCP_RX_MAX);
    if (length != 0u && data != 0) {
        memcpy(frame + ST_L4_OFFSET + sizeof(*tcp), data, length);
    }

    checksum = st_l4_checksum(src, dst, ST_IP_TCP,
                              frame + ST_L4_OFFSET, total);
    if (checksum == 0u) {
        checksum = 0xFFFFu;
    }
    if (good == 0) {
        checksum = (uint16_t)~checksum;
    }
    tcp->checksum = st_htons(checksum);

    st_finish_ipv4(frame, ST_IP_TCP, src, dst, total, 0);
    return ST_L4_OFFSET + total;
}

static uint32_t st_tcp_with_window(uint8_t *frame, uint32_t src, uint32_t dst,
                                   uint32_t length, uint16_t window)
{
    struct st_tcp_hdr *tcp = (struct st_tcp_hdr *)(frame + ST_L4_OFFSET);
    uint16_t checksum;

    tcp->window = st_htons(window);
    tcp->checksum = 0;
    checksum = st_l4_checksum(src, dst, ST_IP_TCP, frame + ST_L4_OFFSET,
                              length - ST_L4_OFFSET);
    if (checksum == 0u) {
        checksum = 0xFFFFu;
    }
    tcp->checksum = st_htons(checksum);

    return length;
}

static uint32_t st_build_icmp(uint8_t *frame, uint32_t src, uint32_t dst,
                              uint8_t type, const void *data, uint32_t length,
                              int good)
{
    struct st_icmp_hdr *icmp = (struct st_icmp_hdr *)(frame + ST_L4_OFFSET);
    uint32_t total = (uint32_t)sizeof(*icmp) + length;
    uint16_t checksum;

    memset(icmp, 0, sizeof(*icmp));
    icmp->type = type;
    icmp->code = 0;
    icmp->id = st_htons(0x5242u);
    icmp->seq = st_htons(1u);
    if (length != 0u && data != 0) {
        memcpy(frame + ST_L4_OFFSET + sizeof(*icmp), data, length);
    }

    checksum = st_checksum(frame + ST_L4_OFFSET, total);
    if (good == 0) {
        checksum = (uint16_t)~checksum;
    }
    icmp->checksum = st_htons(checksum);

    st_finish_ipv4(frame, ST_IP_ICMP, src, dst, total, 0);
    return ST_L4_OFFSET + total;
}

static int st_expect(int condition, const char *stage)
{
    if (condition == 0) {
        return net_selftest_fail(stage);
    }

    return 0;
}

static int net_wait_arp(void *context)
{
    struct net_wait_ctx *wait = (struct net_wait_ctx *)context;
    uint8_t mac[NET_MAC_LEN];

    return net_arp_lookup(wait->ip, mac) == 0;
}

static int net_wait_established(void *context)
{
    struct net_wait_ctx *wait = (struct net_wait_ctx *)context;

    return net_tcp_state(wait->socket) == NET_TCP_ESTABLISHED;
}

static int net_wait_accept(void *context)
{
    struct net_wait_ctx *wait = (struct net_wait_ctx *)context;

    wait->result = net_tcp_accept(wait->listener);
    return wait->result != 0;
}

static int net_wait(int (*predicate)(void *), void *context, uint64_t ticks)
{
    uint64_t start = irq_timer_ticks();

    for (uint64_t spin = 0; spin < 20000000ULL; ++spin) {
        net_poll();
        if (predicate(context) != 0) {
            return 0;
        }
        if ((irq_timer_ticks() - start) >= ticks) {
            break;
        }
        __asm__ volatile("pause");
    }

    return -1;
}

static int net_recv_expect(struct net_tcp_socket *socket, const char *expected,
                           uint32_t length, const char *stage)
{
    uint8_t buffer[NET_TCP_RX_MAX];

    for (uint32_t attempt = 0; attempt < 128u; ++attempt) {
        int received;

        net_poll();
        received = net_tcp_recv(socket, buffer, sizeof(buffer));
        if (received > 0) {
            if ((uint32_t)received != length ||
                memcmp(buffer, expected, length) != 0) {
                return net_selftest_fail(stage);
            }
            return received;
        }
        if (received < 0) {
            return net_selftest_fail(stage);
        }
    }

    return net_selftest_fail(stage);
}

static int net_recv_eof(struct net_tcp_socket *socket, const char *stage)
{
    uint8_t buffer[64];

    for (uint32_t attempt = 0; attempt < 128u; ++attempt) {
        int received;

        net_poll();
        received = net_tcp_recv(socket, buffer, sizeof(buffer));
        if (received > 0) {
            return net_selftest_fail(stage);
        }
        if (received < 0) {
            return net_selftest_fail(stage);
        }
        if (net_tcp_peer_closed(socket) != 0) {
            return 0;
        }
    }

    return net_selftest_fail(stage);
}

static int net_test_arp(void)
{
    static const uint8_t cached_mac[NET_MAC_LEN] = {
        0x02, 0x52, 0x42, 0x4F, 0x00, 0x01
    };
    struct net_wait_ctx wait;
    uint8_t mac[NET_MAC_LEN];
    uint32_t probe_ip = net_ipv4_addr(192, 0, 2, 99);

    if (net_arp_add(probe_ip, cached_mac) != 0) {
        return net_selftest_fail("arp_cache_add");
    }
    if (net_arp_lookup(probe_ip, mac) != 0 ||
        memcmp(mac, cached_mac, NET_MAC_LEN) != 0) {
        return net_selftest_fail("arp_cache_lookup");
    }
    serial_puts("RBOS_L5_NET_ARP_CACHE_OK IP=");
    net_serial_ip(probe_ip);
    serial_puts("\n");

    wait.ip = net_gateway_ip();
    wait.socket = 0;
    wait.listener = 0;
    wait.result = 0;
    if (net_arp_request(wait.ip) != 0) {
        return net_selftest_fail("arp_request");
    }
    if (net_wait(net_wait_arp, &wait, 100u) != 0) {
        return net_selftest_fail("arp_reply");
    }
    if (net_arp_lookup(wait.ip, mac) != 0) {
        return net_selftest_fail("arp_reply_lookup");
    }

    serial_puts("RBOS_L5_NET_ARP_LINK_OK IP=");
    net_serial_ip(wait.ip);
    serial_puts(" MAC=");
    net_serial_mac(mac);
    serial_puts("\n");

    return 0;
}

static int net_test_udp(void)
{
    struct net_udp_socket *receiver;
    struct net_udp_socket *sender;
    static const char payload[] = "rbos-udp-loopback";
    uint8_t buffer[NET_UDP_DGRAM_MAX];
    uint32_t from_ip = 0;
    uint16_t from_port = 0;
    int received = 0;
    int result;

    receiver = net_udp_socket_alloc();
    sender = net_udp_socket_alloc();
    if (receiver == 0 || sender == 0) {
        return net_selftest_fail("udp_alloc");
    }
    if (net_udp_bind(receiver, 9000) != 0 ||
        net_udp_bind(sender, 9001) != 0) {
        return net_selftest_fail("udp_bind");
    }

    result = net_udp_sendto(sender, net_ipv4_addr(127, 0, 0, 1), 9000,
                            payload, sizeof(payload) - 1u);
    if (result != (int)(sizeof(payload) - 1u)) {
        return net_selftest_fail("udp_sendto");
    }

    for (uint32_t attempt = 0; attempt < 64u; ++attempt) {
        net_poll();
        received = net_udp_recvfrom(receiver, buffer, sizeof(buffer),
                                    &from_ip, &from_port);
        if (received > 0) {
            break;
        }
    }

    if (received != (int)(sizeof(payload) - 1u) ||
        memcmp(buffer, payload, sizeof(payload) - 1u) != 0 ||
        from_ip != net_ipv4_addr(127, 0, 0, 1) || from_port != 9001u) {
        return net_selftest_fail("udp_recvfrom");
    }

    serial_puts("RBOS_L5_NET_UDP_LOOPBACK_OK PORT=");
    serial_write_hex(9000);
    serial_puts(" LEN=");
    serial_write_hex((uint64_t)received);
    serial_puts(" FROM=");
    net_serial_ip(from_ip);
    serial_puts(":");
    serial_write_hex(from_port);
    serial_puts("\n");

    net_udp_socket_free(sender);
    net_udp_socket_free(receiver);

    return 0;
}

static int net_test_icmp(void)
{
    static const char payload[] = "rbos-icmp";
    const struct net_stats *stats = net_get_stats();
    uint64_t tx_before = stats->icmp_tx;
    uint64_t rx_before = stats->icmp_rx;
    int result;

    result = net_icmp_send_echo(net_ipv4_addr(127, 0, 0, 1), 0x5242u, 1u,
                                payload, sizeof(payload) - 1u);
    if (result != (int)(sizeof(payload) - 1u)) {
        return net_selftest_fail("icmp_send_echo");
    }

    for (uint32_t attempt = 0; attempt < 64u; ++attempt) {
        net_poll();
        if (stats->icmp_rx >= rx_before + 2u &&
            stats->icmp_tx >= tx_before + 2u) {
            break;
        }
    }

    if (stats->icmp_rx < rx_before + 2u ||
        stats->icmp_tx < tx_before + 2u) {
        return net_selftest_fail("icmp_echo_reply");
    }

    serial_puts("RBOS_L5_NET_ICMP_LOOPBACK_OK ID=");
    serial_write_hex(0x5242u);
    serial_puts(" RX=");
    serial_write_hex(stats->icmp_rx);
    serial_puts(" TX=");
    serial_write_hex(stats->icmp_tx);
    serial_puts("\n");

    return 0;
}

static int net_test_wan_ipv4(void)
{
    struct net_udp_socket *socket;
    static const char payload[] = "rbos-ipv4";
    int result;

    socket = net_udp_socket_alloc();
    if (socket == 0) {
        return net_selftest_fail("ipv4_alloc");
    }
    if (net_udp_bind(socket, 9002) != 0) {
        return net_selftest_fail("ipv4_bind");
    }

    result = net_udp_sendto(socket, net_gateway_ip(), 9, payload,
                            sizeof(payload) - 1u);
    if (result != (int)(sizeof(payload) - 1u)) {
        return net_selftest_fail("ipv4_sendto");
    }

    serial_puts("RBOS_L5_NET_IPV4_TX_OK DST=");
    net_serial_ip(net_gateway_ip());
    serial_puts(" LEN=");
    serial_write_hex((uint64_t)result);
    serial_puts("\n");

    net_udp_socket_free(socket);

    return 0;
}

static int net_test_tcp(void)
{
    struct net_tcp_socket *listener;
    struct net_tcp_socket *client;
    struct net_tcp_socket *server;
    struct net_wait_ctx wait;
    int received;
    int sent;

    listener = net_tcp_socket_alloc();
    client = net_tcp_socket_alloc();
    if (listener == 0 || client == 0) {
        return net_selftest_fail("tcp_alloc");
    }
    if (net_tcp_listen(listener, 8080) != 0) {
        return net_selftest_fail("tcp_listen");
    }
    if (net_tcp_connect(client, net_ipv4_addr(127, 0, 0, 1), 8080) != 0) {
        return net_selftest_fail("tcp_connect");
    }

    wait.ip = 0;
    wait.socket = client;
    wait.listener = listener;
    wait.result = 0;
    if (net_wait(net_wait_established, &wait, 100u) != 0) {
        return net_selftest_fail("tcp_handshake");
    }

    wait.result = 0;
    if (net_wait(net_wait_accept, &wait, 100u) != 0) {
        return net_selftest_fail("tcp_accept");
    }
    server = wait.result;
    if (net_tcp_state(server) != NET_TCP_ESTABLISHED) {
        return net_selftest_fail("tcp_server_state");
    }

    sent = net_tcp_send(client, "ping", 4);
    if (sent != 4) {
        return net_selftest_fail("tcp_client_send");
    }
    received = net_recv_expect(server, "ping", 4, "tcp_server_recv");
    if (received != 4) {
        return -1;
    }

    sent = net_tcp_send(server, "pong", 4);
    if (sent != 4) {
        return net_selftest_fail("tcp_server_send");
    }
    received = net_recv_expect(client, "pong", 4, "tcp_client_recv");
    if (received != 4) {
        return -1;
    }

    if (net_tcp_close(client) != 0) {
        return net_selftest_fail("tcp_client_close");
    }
    if (net_recv_eof(server, "tcp_server_eof") != 0) {
        return -1;
    }

    if (net_tcp_close(server) != 0) {
        return net_selftest_fail("tcp_server_close");
    }
    for (uint32_t attempt = 0; attempt < 16u; ++attempt) {
        net_poll();
    }

    serial_puts("RBOS_L5_NET_TCP_LOOPBACK_OK PORT=");
    serial_write_hex(8080);
    serial_puts(" CLIENT=");
    serial_write_hex((uint64_t)net_tcp_state(client));
    serial_puts(" SERVER=");
    serial_write_hex((uint64_t)net_tcp_state(server));
    serial_puts(" TX=");
    serial_write_hex(net_get_stats()->tcp_tx);
    serial_puts(" RX=");
    serial_write_hex(net_get_stats()->tcp_rx);
    serial_puts("\n");

    net_tcp_socket_free(client);
    net_tcp_socket_free(server);
    net_tcp_socket_free(listener);

    return 0;
}

static int net_test_edge_headers(void)
{
    uint8_t frame[NET_FRAME_MAX];
    uint8_t buffer[NET_UDP_DGRAM_MAX];
    const struct net_stats *stats = net_get_stats();
    static const uint8_t payload[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t foreign = net_ipv4_addr(192, 0, 2, 1);
    uint32_t broadcast = net_ipv4_addr(10, 0, 2, 255);
    uint32_t other_broadcast = net_ipv4_addr(10, 0, 3, 255);
    struct net_udp_socket *receiver;
    uint32_t from_ip = 0;
    uint16_t from_port = 0;
    uint32_t length;
    uint64_t before;
    int received;

    memset(frame, 0, sizeof(frame));
    if (st_expect(net_input_frame(frame, 10u) != 0, "edge_eth_trunc") != 0) {
        return -1;
    }

    memset(frame, 0, sizeof(frame));
    ((struct st_eth_hdr *)frame)->type = st_htons(ST_ETH_IPV4);
    if (st_expect(net_input_frame(frame, ST_IP_OFFSET + 10u) != 0,
                  "edge_ip_trunc") != 0) {
        return -1;
    }

    memset(frame + ST_L4_OFFSET, 0, 4);
    st_finish_ipv4(frame, ST_IP_UDP, loopback, loopback, 4, 0);
    if (st_expect(net_input_frame(frame, ST_L4_OFFSET + 4u) != 0,
                  "edge_udp_trunc") != 0) {
        return -1;
    }

    memset(frame + ST_L4_OFFSET, 0, 10);
    st_finish_ipv4(frame, ST_IP_TCP, loopback, loopback, 10, 0);
    before = stats->tcp_errors;
    if (st_expect(net_input_frame(frame, ST_L4_OFFSET + 10u) != 0,
                  "edge_tcp_trunc") != 0) {
        return -1;
    }
    if (st_expect(stats->tcp_errors == before + 1u,
                  "edge_tcp_trunc_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    frame[ST_IP_OFFSET + 10u] ^= 0xFFu;
    before = stats->ip_checksum_errors;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_checksum") != 0) {
        return -1;
    }
    if (st_expect(stats->ip_checksum_errors == before + 1u,
                  "edge_ip_checksum_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    frame[ST_L4_OFFSET + 6u] ^= 0xFFu;
    before = stats->udp_dropped;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_udp_checksum") != 0) {
        return -1;
    }
    if (st_expect(stats->udp_dropped == before + 1u,
                  "edge_udp_checksum_counter") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9400, 9401,
                          1, 0, ST_TCP_ACK, 0, 0, 1);
    frame[ST_L4_OFFSET + 16u] ^= 0xFFu;
    before = stats->tcp_errors;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_tcp_checksum") != 0) {
        return -1;
    }
    if (st_expect(stats->tcp_errors == before + 1u,
                  "edge_tcp_checksum_counter") != 0) {
        return -1;
    }

    length = st_build_icmp(frame, loopback, loopback, 8u,
                           payload, sizeof(payload), 1);
    frame[ST_L4_OFFSET + 2u] ^= 0xFFu;
    before = stats->icmp_errors;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_icmp_checksum") != 0) {
        return -1;
    }
    if (st_expect(stats->icmp_errors == before + 1u,
                  "edge_icmp_checksum_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    st_finish_ipv4(frame, ST_IP_UDP, loopback, loopback,
                   length - ST_L4_OFFSET, 0x2000u);
    before = stats->ip_frag_dropped;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_fragment") != 0) {
        return -1;
    }
    if (st_expect(stats->ip_frag_dropped == before + 1u,
                  "edge_ip_fragment_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, foreign, 9400, 9401,
                          payload, sizeof(payload), 1);
    before = stats->ip_foreign_dropped;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_foreign") != 0) {
        return -1;
    }
    if (st_expect(stats->ip_foreign_dropped == before + 1u,
                  "edge_ip_foreign_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    frame[ST_IP_OFFSET] = 0x35u;
    before = stats->ip_malformed;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_bad_version") != 0) {
        return -1;
    }
    if (st_expect(stats->ip_malformed == before + 1u,
                  "edge_ip_bad_version_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    frame[ST_IP_OFFSET] = 0x44u;
    before = stats->ip_malformed;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_bad_ihl") != 0) {
        return -1;
    }
    if (st_expect(stats->ip_malformed == before + 1u,
                  "edge_ip_bad_ihl_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    ((struct st_ip_hdr *)(frame + ST_IP_OFFSET))->total_len = st_htons(10u);
    before = stats->ip_malformed;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_total_short") != 0) {
        return -1;
    }
    if (st_expect(stats->ip_malformed == before + 1u,
                  "edge_ip_total_short_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    ((struct st_udp_hdr *)(frame + ST_L4_OFFSET))->length = st_htons(4u);
    before = stats->udp_dropped;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_udp_length_short") != 0) {
        return -1;
    }
    if (st_expect(stats->udp_dropped == before + 1u,
                  "edge_udp_length_short_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9400, 9401,
                          payload, sizeof(payload), 1);
    ((struct st_udp_hdr *)(frame + ST_L4_OFFSET))->length =
        st_htons((uint16_t)(length - ST_L4_OFFSET + 10u));
    before = stats->udp_dropped;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_udp_length_long") != 0) {
        return -1;
    }
    if (st_expect(stats->udp_dropped == before + 1u,
                  "edge_udp_length_long_counter") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9400, 9401,
                          1, 0, ST_TCP_ACK, 0, 0, 1);
    ((struct st_tcp_hdr *)(frame + ST_L4_OFFSET))->data_offset = 0x40u;
    before = stats->tcp_errors;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_tcp_bad_offset") != 0) {
        return -1;
    }
    if (st_expect(stats->tcp_errors == before + 1u,
                  "edge_tcp_bad_offset_counter") != 0) {
        return -1;
    }

    receiver = net_udp_socket_alloc();
    if (receiver == 0) {
        return net_selftest_fail("edge_broadcast_alloc");
    }
    if (net_udp_bind(receiver, 9401) != 0) {
        return net_selftest_fail("edge_broadcast_bind");
    }

    length = st_build_udp(frame, loopback, broadcast, 9400, 9401,
                          payload, sizeof(payload), 1);
    if (st_expect(net_input_frame(frame, length) == 0,
                  "edge_subnet_broadcast") != 0) {
        return -1;
    }
    received = net_udp_recvfrom(receiver, buffer, sizeof(buffer),
                                &from_ip, &from_port);
    if (st_expect(received == (int)sizeof(payload),
                  "edge_subnet_broadcast_recv") != 0 ||
        st_expect(memcmp(buffer, payload, sizeof(payload)) == 0,
                  "edge_subnet_broadcast_data") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, 0xFFFFFFFFu, 9400, 9401,
                          payload, sizeof(payload), 1);
    if (st_expect(net_input_frame(frame, length) == 0,
                  "edge_limited_broadcast") != 0) {
        return -1;
    }
    received = net_udp_recvfrom(receiver, buffer, sizeof(buffer),
                                &from_ip, &from_port);
    if (st_expect(received == (int)sizeof(payload),
                  "edge_limited_broadcast_recv") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, other_broadcast, 9400, 9401,
                          payload, sizeof(payload), 1);
    before = stats->ip_foreign_dropped;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_other_subnet_broadcast") != 0) {
        return -1;
    }
    if (st_expect(stats->ip_foreign_dropped == before + 1u,
                  "edge_other_subnet_broadcast_counter") != 0) {
        return -1;
    }

    net_udp_socket_free(receiver);

    return 0;
}

static int net_test_edge_arp(void)
{
    static const uint8_t mac[NET_MAC_LEN] = {
        0x02, 0x00, 0x00, 0x00, 0x00, 0x42
    };
    const struct net_stats *stats = net_get_stats();
    uint64_t before = stats->arp_evictions;
    uint8_t found[NET_MAC_LEN];
    uint8_t frame[NET_FRAME_MAX];
    struct st_eth_hdr *eth = (struct st_eth_hdr *)frame;
    struct st_arp_hdr *arp =
        (struct st_arp_hdr *)(frame + sizeof(struct st_eth_hdr));
    uint32_t newest = net_ipv4_addr(198, 51, 100, 9u);
    uint32_t probe = net_ipv4_addr(198, 51, 100, 200u);
    uint32_t total = (uint32_t)(sizeof(struct st_eth_hdr) +
                                sizeof(struct st_arp_hdr));

    for (uint32_t index = 0; index < 9u; ++index) {
        uint32_t ip = net_ipv4_addr(198, 51, 100, (uint8_t)(index + 1u));

        if (net_arp_add(ip, mac) != 0) {
            return net_selftest_fail("edge_arp_add");
        }
    }

    if (st_expect(stats->arp_evictions > before, "edge_arp_eviction") != 0) {
        return -1;
    }
    if (st_expect(net_arp_lookup(newest, found) == 0, "edge_arp_newest") != 0) {
        return -1;
    }

    memset(frame, 0, sizeof(frame));
    memcpy(eth->dst, net_mac(), NET_MAC_LEN);
    memcpy(eth->src, mac, NET_MAC_LEN);
    eth->type = st_htons(0x0806u);
    arp->htype = st_htons(1u);
    arp->ptype = st_htons(ST_ETH_IPV4);
    arp->hlen = NET_MAC_LEN;
    arp->plen = NET_IPV4_LEN;
    arp->op = st_htons(1u);
    memcpy(arp->sha, mac, NET_MAC_LEN);
    arp->spa = probe;
    arp->tpa = net_local_ip();

    before = stats->arp_errors;
    arp->hlen = (uint8_t)(NET_MAC_LEN - 1u);
    if (st_expect(net_input_frame(frame, total) != 0,
                  "edge_arp_hlen") != 0) {
        return -1;
    }
    if (st_expect(stats->arp_errors == before + 1u,
                  "edge_arp_hlen_counter") != 0) {
        return -1;
    }

    arp->hlen = NET_MAC_LEN;
    arp->plen = (uint8_t)(NET_IPV4_LEN - 1u);
    before = stats->arp_errors;
    if (st_expect(net_input_frame(frame, total) != 0,
                  "edge_arp_plen") != 0) {
        return -1;
    }
    if (st_expect(stats->arp_errors == before + 1u,
                  "edge_arp_plen_counter") != 0) {
        return -1;
    }

    arp->plen = NET_IPV4_LEN;
    arp->op = st_htons(3u);
    before = stats->arp_errors;
    if (st_expect(net_input_frame(frame, total) != 0,
                  "edge_arp_op") != 0) {
        return -1;
    }
    if (st_expect(stats->arp_errors == before + 1u,
                  "edge_arp_op_counter") != 0) {
        return -1;
    }
    if (st_expect(net_arp_lookup(probe, found) != 0,
                  "edge_arp_op_not_cached") != 0) {
        return -1;
    }

    before = stats->arp_errors;
    if (st_expect(net_input_frame(frame, total - 1u) != 0,
                  "edge_arp_short") != 0) {
        return -1;
    }
    if (st_expect(stats->arp_errors == before + 1u,
                  "edge_arp_short_counter") != 0) {
        return -1;
    }

    return 0;
}

static int net_test_edge_sockets(void)
{
    struct net_udp_socket *udp[NET_UDP_MAX_SOCKETS];
    struct net_tcp_socket *tcp[NET_TCP_MAX_SOCKETS];

    for (uint32_t index = 0; index < NET_UDP_MAX_SOCKETS; ++index) {
        udp[index] = net_udp_socket_alloc();
        if (udp[index] == 0) {
            return net_selftest_fail("edge_udp_exhaust");
        }
    }
    if (st_expect(net_udp_socket_alloc() == 0, "edge_udp_exhaust_alloc") != 0) {
        return -1;
    }
    for (uint32_t index = 0; index < NET_UDP_MAX_SOCKETS; ++index) {
        net_udp_socket_free(udp[index]);
    }

    for (uint32_t index = 0; index < NET_TCP_MAX_SOCKETS; ++index) {
        tcp[index] = net_tcp_socket_alloc();
        if (tcp[index] == 0) {
            return net_selftest_fail("edge_tcp_exhaust");
        }
    }
    if (st_expect(net_tcp_socket_alloc() == 0, "edge_tcp_exhaust_alloc") != 0) {
        return -1;
    }
    for (uint32_t index = 0; index < NET_TCP_MAX_SOCKETS; ++index) {
        net_tcp_socket_free(tcp[index]);
    }

    return 0;
}

static int net_test_edge_udp(void)
{
    struct net_udp_socket *receiver = net_udp_socket_alloc();
    struct net_udp_socket *sender = net_udp_socket_alloc();
    struct net_udp_socket *duplicate;
    uint8_t payload[NET_UDP_DGRAM_MAX];
    uint8_t buffer[NET_UDP_DGRAM_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t from_ip = 0;
    uint16_t from_port = 0;
    int received;

    if (receiver == 0 || sender == 0) {
        return net_selftest_fail("edge_udp_alloc");
    }
    if (net_udp_bind(receiver, 9200) != 0 ||
        net_udp_bind(sender, 9201) != 0) {
        return net_selftest_fail("edge_udp_bind");
    }

    memset(payload, 0x5A, sizeof(payload));
    if (st_expect(net_udp_sendto(sender, loopback, 9200, payload,
                                 NET_UDP_DGRAM_MAX) ==
                  (int)NET_UDP_DGRAM_MAX, "edge_udp_mtu_max") != 0) {
        return -1;
    }
    for (uint32_t attempt = 0; attempt < 64u; ++attempt) {
        net_poll();
        if (net_udp_has_data(receiver) != 0) {
            break;
        }
    }
    received = net_udp_recvfrom(receiver, buffer, sizeof(buffer),
                                &from_ip, &from_port);
    if (st_expect(received == (int)NET_UDP_DGRAM_MAX, "edge_udp_mtu_recv") != 0 ||
        st_expect(memcmp(buffer, payload, sizeof(payload)) == 0,
                  "edge_udp_mtu_data") != 0) {
        return -1;
    }

    if (st_expect(net_udp_sendto(sender, loopback, 9200, payload,
                                 NET_UDP_DGRAM_MAX + 1u) == -1,
                  "edge_udp_mtu_over") != 0) {
        return -1;
    }

    if (st_expect(net_udp_sendto(sender, loopback, 9200, 0, 0) == 0,
                  "edge_udp_zero_send") != 0) {
        return -1;
    }
    for (uint32_t attempt = 0; attempt < 64u; ++attempt) {
        net_poll();
        if (net_udp_has_data(receiver) != 0) {
            break;
        }
    }
    if (st_expect(net_udp_has_data(receiver) != 0, "edge_udp_zero_pending") != 0) {
        return -1;
    }
    received = net_udp_recvfrom(receiver, buffer, sizeof(buffer),
                                &from_ip, &from_port);
    if (st_expect(received == 0, "edge_udp_zero_recv") != 0 ||
        st_expect(net_udp_has_data(receiver) == 0, "edge_udp_zero_drained") != 0) {
        return -1;
    }
    if (st_expect(net_udp_recvfrom(receiver, buffer, sizeof(buffer),
                                   &from_ip, &from_port) == NET_UDP_RECV_EMPTY,
                  "edge_udp_empty_sentinel") != 0) {
        return -1;
    }

    {
        uint32_t dropped_before = receiver->dropped;

        for (uint32_t index = 0; index <= NET_UDP_QUEUE_DEPTH; ++index) {
            uint8_t marker = (uint8_t)('0' + index);

            if (st_expect(net_udp_sendto(sender, loopback, 9200,
                                         &marker, 1u) == 1,
                          "edge_udp_queue_send") != 0) {
                return -1;
            }
        }
        for (uint32_t attempt = 0; attempt < 64u; ++attempt) {
            net_poll();
        }
        if (st_expect(receiver->count == NET_UDP_QUEUE_DEPTH,
                      "edge_udp_queue_depth") != 0 ||
            st_expect(receiver->dropped == dropped_before + 1u,
                      "edge_udp_queue_drop") != 0) {
            return -1;
        }
        for (uint32_t index = 1; index <= NET_UDP_QUEUE_DEPTH; ++index) {
            uint8_t expected = (uint8_t)('0' + index);

            received = net_udp_recvfrom(receiver, buffer, sizeof(buffer),
                                        &from_ip, &from_port);
            if (st_expect(received == 1, "edge_udp_queue_recv") != 0 ||
                st_expect(buffer[0] == expected,
                          "edge_udp_queue_order") != 0) {
                return -1;
            }
        }
        if (st_expect(receiver->count == 0, "edge_udp_queue_empty") != 0) {
            return -1;
        }
    }

    if (st_expect(net_udp_bind(sender, 9201) == -1, "edge_udp_rebind") != 0) {
        return -1;
    }
    duplicate = net_udp_socket_alloc();
    if (duplicate == 0) {
        return net_selftest_fail("edge_udp_dup_alloc");
    }
    if (st_expect(net_udp_bind(duplicate, 9200) == -1,
                  "edge_udp_addr_in_use") != 0) {
        return -1;
    }

    net_udp_socket_free(duplicate);
    net_udp_socket_free(sender);
    net_udp_socket_free(receiver);

    return 0;
}

static int net_test_edge_tcp_handshake(void)
{
    struct net_tcp_socket *client = net_tcp_socket_alloc();
    uint8_t frame[NET_FRAME_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t iss;
    uint16_t client_port;
    uint32_t length;

    if (client == 0) {
        return net_selftest_fail("edge_tcp_hs_alloc");
    }
    if (net_tcp_connect(client, loopback, 9300) != 0) {
        return net_selftest_fail("edge_tcp_hs_connect");
    }
    iss = client->iss;
    client_port = client->local_port;

    length = st_build_tcp(frame, loopback, loopback, 9300, client_port,
                          5000, iss + 2u, ST_TCP_SYN | ST_TCP_ACK,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_SYN_SENT,
                  "edge_tcp_bad_synack") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9300, client_port,
                          5001, iss + 1u, ST_TCP_ACK, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_SYN_SENT,
                  "edge_tcp_early_ack") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9300, client_port,
                          5000, iss + 1u, ST_TCP_SYN | ST_TCP_ACK,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_good_synack") != 0 ||
        st_expect(client->rcv_nxt == 5001u, "edge_tcp_synack_seq") != 0) {
        return -1;
    }

    {
        uint32_t before = client->snd_una;

        length = st_build_tcp(frame, loopback, loopback, 9300, client_port,
                              5001, client->snd_nxt + 100u, ST_TCP_ACK,
                              0, 0, 1);
        net_input_frame(frame, length);
        if (st_expect(client->snd_una == before,
                      "edge_tcp_ack_beyond") != 0) {
            return -1;
        }
    }

    {
        uint32_t before = client->snd_una;

        length = st_build_tcp(frame, loopback, loopback, 9300, client_port,
                              5001, iss, ST_TCP_ACK, 0, 0, 1);
        net_input_frame(frame, length);
        if (st_expect(client->snd_una == before,
                      "edge_tcp_ack_stale") != 0) {
            return -1;
        }
    }

    net_poll();
    net_tcp_socket_free(client);

    return 0;
}

static int net_test_edge_tcp_syn_received(void)
{
    struct net_tcp_socket *listener = net_tcp_socket_alloc();
    struct net_tcp_socket *child;
    const struct net_stats *stats = net_get_stats();
    uint8_t frame[NET_FRAME_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint64_t before;
    uint32_t length;

    if (listener == 0) {
        return net_selftest_fail("edge_tcp_synr_alloc");
    }
    if (net_tcp_listen(listener, 9301) != 0) {
        return net_selftest_fail("edge_tcp_synr_listen");
    }

    before = stats->tcp_tx;
    length = st_build_tcp(frame, loopback, loopback, 41000, 9301,
                          7000, 0, ST_TCP_SYN, 0, 0, 1);
    net_input_frame(frame, length);
    child = listener->pending_head;
    if (st_expect(child != 0, "edge_tcp_synr_child") != 0 ||
        st_expect(child->state == NET_TCP_SYN_RECEIVED,
                  "edge_tcp_synr_state") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 41000, 9301,
                          7000, 0, ST_TCP_SYN, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(stats->tcp_tx >= before + 2u,
                  "edge_tcp_synr_reemit") != 0) {
        return -1;
    }

    if (st_expect(net_tcp_close(child) == 0, "edge_tcp_synr_close") != 0 ||
        st_expect(child->state == NET_TCP_CLOSED,
                  "edge_tcp_synr_closed") != 0) {
        return -1;
    }

    net_poll();
    net_tcp_socket_free(listener);

    return 0;
}

static int net_test_edge_tcp_fin(void)
{
    struct net_tcp_socket *client = net_tcp_socket_alloc();
    uint8_t frame[NET_FRAME_MAX];
    uint8_t buffer[4];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t iss;
    uint16_t client_port;
    uint32_t length;

    if (client == 0) {
        return net_selftest_fail("edge_tcp_fin_alloc");
    }
    if (net_tcp_connect(client, loopback, 9302) != 0) {
        return net_selftest_fail("edge_tcp_fin_connect");
    }
    iss = client->iss;
    client_port = client->local_port;

    length = st_build_tcp(frame, loopback, loopback, 9302, client_port,
                          6000, iss + 1u, ST_TCP_SYN | ST_TCP_ACK,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_fin_est") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9302, client_port,
                          client->rcv_nxt + 100u, client->snd_nxt,
                          ST_TCP_FIN | ST_TCP_ACK, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_fin_ooo_state") != 0 ||
        st_expect(client->peer_closed == 0,
                  "edge_tcp_fin_ooo_closed") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9302, client_port,
                          client->rcv_nxt, client->snd_nxt,
                          ST_TCP_FIN | ST_TCP_ACK, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_CLOSE_WAIT,
                  "edge_tcp_fin_state") != 0 ||
        st_expect(client->peer_closed != 0, "edge_tcp_fin_closed") != 0) {
        return -1;
    }

    if (st_expect(net_tcp_recv(client, buffer, sizeof(buffer)) == 0,
                  "edge_tcp_eof_zero") != 0 ||
        st_expect(net_tcp_peer_closed(client) != 0,
                  "edge_tcp_eof_helper") != 0) {
        return -1;
    }

    if (st_expect(net_tcp_close(client) == 0, "edge_tcp_fin_close") != 0 ||
        st_expect(client->state == NET_TCP_LAST_ACK,
                  "edge_tcp_last_ack") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9302, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_CLOSED,
                  "edge_tcp_last_ack_done") != 0) {
        return -1;
    }

    net_poll();
    net_tcp_socket_free(client);

    return 0;
}

static int net_test_edge_tcp_reset(void)
{
    static const char payload[4] = {'r', 'b', 'o', 's'};
    struct net_tcp_socket *client = net_tcp_socket_alloc();
    uint8_t frame[NET_FRAME_MAX];
    uint8_t buffer[4];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t iss;
    uint32_t closed_rcv;
    uint32_t saved_rcv;
    uint16_t client_port;
    uint32_t length;

    if (client == 0) {
        return net_selftest_fail("edge_tcp_rst_alloc");
    }
    if (net_tcp_connect(client, loopback, 9303) != 0) {
        return net_selftest_fail("edge_tcp_rst_connect");
    }
    iss = client->iss;
    client_port = client->local_port;

    length = st_build_tcp(frame, loopback, loopback, 9303, client_port,
                          6100, iss + 1u, ST_TCP_SYN | ST_TCP_ACK,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_rst_establish") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9303, client_port,
                          client->rcv_nxt - 1u, client->snd_nxt, ST_TCP_RST,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_rst_stale_state") != 0 ||
        st_expect(client->reset == 0, "edge_tcp_rst_stale_flag") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9303, client_port,
                          client->rcv_nxt + 100000u, client->snd_nxt,
                          ST_TCP_RST, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_rst_far_state") != 0 ||
        st_expect(client->reset == 0, "edge_tcp_rst_far_flag") != 0) {
        return -1;
    }

    saved_rcv = client->rcv_nxt;
    client->rcv_nxt = client->snd_nxt + 5000u;
    length = st_build_tcp(frame, loopback, loopback, 9303, client_port,
                          client->snd_nxt, client->snd_nxt, ST_TCP_RST,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_rst_snd_nxt_state") != 0 ||
        st_expect(client->reset == 0, "edge_tcp_rst_snd_nxt_flag") != 0) {
        return -1;
    }
    client->rcv_nxt = saved_rcv;

    length = st_build_tcp(frame, loopback, loopback, 9303, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_RST,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_CLOSED,
                  "edge_tcp_rst_state") != 0 ||
        st_expect(client->reset != 0, "edge_tcp_rst_flag") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_recv(client, buffer, sizeof(buffer)) == -1,
                  "edge_tcp_rst_recv") != 0) {
        return -1;
    }

    closed_rcv = client->rcv_nxt;
    length = st_build_tcp(frame, loopback, loopback, 9303, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          payload, sizeof(payload), 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_CLOSED,
                  "edge_tcp_closed_data_state") != 0 ||
        st_expect(client->rx_len == 0, "edge_tcp_closed_data_rx") != 0 ||
        st_expect(client->rcv_nxt == closed_rcv,
                  "edge_tcp_closed_data_seq") != 0) {
        return -1;
    }

    net_poll();
    net_tcp_socket_free(client);

    return 0;
}

static int net_test_edge_tcp_accept(void)
{
    struct net_tcp_socket *listener = net_tcp_socket_alloc();
    struct net_tcp_socket *first;
    struct net_tcp_socket *second;
    struct net_tcp_socket *accepted;
    uint8_t frame[NET_FRAME_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t length;

    if (listener == 0) {
        return net_selftest_fail("edge_tcp_accept_alloc");
    }
    if (net_tcp_listen(listener, 9304) != 0) {
        return net_selftest_fail("edge_tcp_accept_listen");
    }

    length = st_build_tcp(frame, loopback, loopback, 41010, 9304,
                          7000, 0, ST_TCP_SYN, 0, 0, 1);
    net_input_frame(frame, length);
    first = listener->pending_head;
    if (st_expect(first != 0, "edge_tcp_accept_first") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 41010, 9304,
                          7001, first->iss + 1u, ST_TCP_ACK, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(first->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_accept_est") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 41011, 9304,
                          8000, 0, ST_TCP_SYN, 0, 0, 1);
    net_input_frame(frame, length);
    second = listener->pending_head;
    if (st_expect(second != 0 && second != first,
                  "edge_tcp_accept_second") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 41011, 9304,
                          8001, 0, ST_TCP_RST, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(second->state == NET_TCP_CLOSED,
                  "edge_tcp_accept_reset") != 0) {
        return -1;
    }

    accepted = net_tcp_accept(listener);
    if (st_expect(accepted == first, "edge_tcp_accept_skip") != 0) {
        return -1;
    }

    net_poll();
    net_tcp_socket_free(accepted);
    net_tcp_socket_free(listener);

    return 0;
}

static int net_test_edge_ports(void)
{
    struct net_udp_socket *udp = net_udp_socket_alloc();
    struct net_tcp_socket *tcp = net_tcp_socket_alloc();
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);

    if (udp == 0 || tcp == 0) {
        return net_selftest_fail("edge_ports_alloc");
    }

    if (st_expect(net_udp_bind(udp, 0) == -1, "edge_udp_port_zero") != 0) {
        return -1;
    }
    if (st_expect(net_udp_bind(udp, 1) == 0, "edge_udp_port_one") != 0) {
        return -1;
    }
    net_udp_socket_free(udp);

    udp = net_udp_socket_alloc();
    if (udp == 0) {
        return net_selftest_fail("edge_ports_udp_realloc");
    }
    if (st_expect(net_udp_bind(udp, 65535) == 0,
                  "edge_udp_port_max") != 0) {
        return -1;
    }
    net_udp_socket_free(udp);

    if (st_expect(net_tcp_listen(tcp, 0) == -1,
                  "edge_tcp_listen_port_zero") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_listen(tcp, 1) == 0,
                  "edge_tcp_listen_port_one") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_close(tcp) == 0,
                  "edge_tcp_listen_port_close") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_listen(tcp, 65535) == 0,
                  "edge_tcp_listen_port_max") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_close(tcp) == 0,
                  "edge_tcp_listen_port_max_close") != 0) {
        return -1;
    }
    net_tcp_socket_free(tcp);

    tcp = net_tcp_socket_alloc();
    if (tcp == 0) {
        return net_selftest_fail("edge_ports_tcp_realloc");
    }
    if (st_expect(net_tcp_connect(tcp, loopback, 0) == -1,
                  "edge_tcp_connect_port_zero") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_connect(tcp, loopback, 65535) == 0,
                  "edge_tcp_connect_port_max") != 0) {
        return -1;
    }
    net_tcp_socket_free(tcp);

    return 0;
}

static int net_test_edge_tcp_rebind(void)
{
    struct net_tcp_socket *listener = net_tcp_socket_alloc();
    struct net_tcp_socket *other = net_tcp_socket_alloc();
    struct net_tcp_socket *client = net_tcp_socket_alloc();
    struct net_tcp_socket *rebinder;
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint16_t local_port;

    if (listener == 0 || other == 0 || client == 0) {
        return net_selftest_fail("edge_rebind_alloc");
    }

    if (net_tcp_listen(listener, 9400) != 0) {
        return net_selftest_fail("edge_rebind_listen");
    }
    if (st_expect(net_tcp_close(listener) == 0, "edge_rebind_close") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_listen(other, 9400) == 0,
                  "edge_rebind_relisten") != 0) {
        return -1;
    }
    net_tcp_close(other);
    net_tcp_socket_free(other);
    net_tcp_socket_free(listener);

    if (net_tcp_connect(client, loopback, 9410) != 0) {
        return net_selftest_fail("edge_rebind_connect");
    }
    local_port = client->local_port;
    if (st_expect(local_port != 0, "edge_rebind_local_port") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_close(client) == 0, "edge_rebind_client_close") != 0) {
        return -1;
    }

    rebinder = net_tcp_socket_alloc();
    if (rebinder == 0) {
        net_tcp_socket_free(client);
        return net_selftest_fail("edge_rebind_alloc_rebinder");
    }
    if (st_expect(net_tcp_listen(rebinder, local_port) == 0,
                  "edge_rebind_closed_port") != 0) {
        net_tcp_socket_free(rebinder);
        net_tcp_socket_free(client);
        return -1;
    }

    net_tcp_close(rebinder);
    net_poll();
    net_tcp_socket_free(rebinder);
    net_tcp_socket_free(client);

    return 0;
}

static int net_test_edge_tcp_window(void)
{
    static uint8_t payload[NET_TCP_RX_MAX];
    static uint8_t extra[64];
    const struct net_stats *stats = net_get_stats();
    struct net_tcp_socket *client = net_tcp_socket_alloc();
    uint8_t frame[NET_FRAME_MAX];
    uint8_t buffer[NET_TCP_RX_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t iss;
    uint32_t before_rcv;
    uint16_t client_port;
    uint32_t length;
    uint64_t before_tx;
    int received;

    if (client == 0) {
        return net_selftest_fail("edge_window_alloc");
    }
    if (net_tcp_connect(client, loopback, 9305) != 0) {
        return net_selftest_fail("edge_window_connect");
    }
    iss = client->iss;
    client_port = client->local_port;

    length = st_build_tcp(frame, loopback, loopback, 9305, client_port,
                          6600, iss + 1u, ST_TCP_SYN | ST_TCP_ACK,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_window_establish") != 0) {
        return -1;
    }

    memset(payload, 0x41, sizeof(payload));
    memset(extra, 0x42, sizeof(extra));
    length = st_build_tcp(frame, loopback, loopback, 9305, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          payload, sizeof(payload), 1);
    net_input_frame(frame, length);
    if (st_expect(client->rx_len == NET_TCP_RX_MAX,
                  "edge_window_fill_rx") != 0 ||
        st_expect(client->rcv_wnd == 0, "edge_window_zero_wnd") != 0 ||
        st_expect(client->rcv_nxt == 6601u + NET_TCP_RX_MAX,
                  "edge_window_rcv_nxt") != 0) {
        return -1;
    }

    before_rcv = client->rcv_nxt;
    length = st_build_tcp(frame, loopback, loopback, 9305, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          extra, sizeof(extra), 1);
    net_input_frame(frame, length);
    if (st_expect(client->rx_len == NET_TCP_RX_MAX,
                  "edge_window_overflow_rx") != 0 ||
        st_expect(client->rcv_nxt == before_rcv,
                  "edge_window_overflow_seq") != 0 ||
        st_expect(client->rx[0] == 0x41u &&
                  client->rx[NET_TCP_RX_MAX - 1u] == 0x41u,
                  "edge_window_no_corruption") != 0) {
        return -1;
    }

    before_tx = stats->tcp_tx;
    received = net_tcp_recv(client, buffer, sizeof(buffer));
    if (st_expect(received == NET_TCP_RX_MAX, "edge_window_drain") != 0 ||
        st_expect(client->rx_len == 0, "edge_window_drained") != 0 ||
        st_expect(client->rcv_wnd == NET_TCP_RX_MAX,
                  "edge_window_reopen") != 0 ||
        st_expect(stats->tcp_tx == before_tx + 1u,
                  "edge_window_update_ack") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9305, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          extra, sizeof(extra), 1);
    net_input_frame(frame, length);
    if (st_expect(client->rx_len == sizeof(extra),
                  "edge_window_after_drain_rx") != 0 ||
        st_expect(client->rcv_nxt == before_rcv + sizeof(extra),
                  "edge_window_after_drain_seq") != 0 ||
        st_expect(client->rcv_wnd == NET_TCP_RX_MAX - sizeof(extra),
                  "edge_window_after_drain_wnd") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9305, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          0, 0, 1);
    st_tcp_with_window(frame, loopback, loopback, length, 0);
    net_input_frame(frame, length);
    before_rcv = client->snd_nxt;
    if (st_expect(client->snd_wnd == 0, "edge_window_peer_zero") != 0 ||
        st_expect(net_tcp_send(client, extra, 1u) == -1,
                  "edge_window_peer_zero_send") != 0 ||
        st_expect(client->snd_nxt == before_rcv,
                  "edge_window_peer_zero_seq") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9305, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          0, 0, 1);
    st_tcp_with_window(frame, loopback, loopback, length, 4);
    net_input_frame(frame, length);
    if (st_expect(client->snd_wnd == 4, "edge_window_peer_reopen") != 0 ||
        st_expect(net_tcp_send(client, extra, 4u) == 4,
                  "edge_window_peer_send") != 0) {
        return -1;
    }

    net_poll();
    net_tcp_socket_free(client);

    return 0;
}

static int net_test_edge_tcp_time_wait(void)
{
    static const char payload[4] = {'d', 'a', 't', 'a'};
    struct net_tcp_socket *client = net_tcp_socket_alloc();
    uint8_t frame[NET_FRAME_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t iss;
    uint32_t time_wait_rcv;
    uint16_t client_port;
    uint32_t length;

    if (client == 0) {
        return net_selftest_fail("edge_time_wait_alloc");
    }
    if (net_tcp_connect(client, loopback, 9306) != 0) {
        return net_selftest_fail("edge_time_wait_connect");
    }
    iss = client->iss;
    client_port = client->local_port;

    length = st_build_tcp(frame, loopback, loopback, 9306, client_port,
                          6700, iss + 1u, ST_TCP_SYN | ST_TCP_ACK,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_ESTABLISHED,
                  "edge_time_wait_establish") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_close(client) == 0,
                  "edge_time_wait_close") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9306, client_port,
                          client->rcv_nxt, client->snd_nxt,
                          ST_TCP_FIN | ST_TCP_ACK, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_TIME_WAIT,
                  "edge_time_wait_state") != 0) {
        return -1;
    }

    time_wait_rcv = client->rcv_nxt;
    length = st_build_tcp(frame, loopback, loopback, 9306, client_port,
                          client->rcv_nxt, client->snd_nxt, ST_TCP_ACK,
                          payload, sizeof(payload), 1);
    net_input_frame(frame, length);
    if (st_expect(client->state == NET_TCP_TIME_WAIT,
                  "edge_time_wait_data_state") != 0 ||
        st_expect(client->rx_len == 0, "edge_time_wait_data_rx") != 0 ||
        st_expect(client->rcv_nxt == time_wait_rcv,
                  "edge_time_wait_data_seq") != 0) {
        return -1;
    }

    net_poll();
    net_tcp_socket_free(client);

    return 0;
}

static int net_test_edge_udp_ephemeral(void)
{
    struct net_udp_socket *first = net_udp_socket_alloc();
    struct net_udp_socket *second = net_udp_socket_alloc();
    struct net_udp_socket *reserved = net_udp_socket_alloc();
    static const char payload[] = "rbos-ephemeral";
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint16_t first_port;
    uint16_t reserved_port;
    uint16_t second_port;

    if (first == 0 || second == 0 || reserved == 0) {
        return net_selftest_fail("edge_udp_eph_alloc");
    }

    if (st_expect(net_udp_sendto(first, loopback, 9550, payload,
                                 sizeof(payload) - 1u) ==
                  (int)(sizeof(payload) - 1u),
                  "edge_udp_eph_first") != 0) {
        return -1;
    }
    first_port = first->local_port;
    if (st_expect(first_port >= 40000u && first_port <= 60999u,
                  "edge_udp_eph_range") != 0) {
        return -1;
    }

    reserved_port = (uint16_t)(first_port + 1u);
    if (reserved_port > 60999u) {
        reserved_port = 40000u;
    }
    if (st_expect(net_udp_bind(reserved, reserved_port) == 0,
                  "edge_udp_eph_reserve") != 0) {
        return -1;
    }

    if (st_expect(net_udp_sendto(second, loopback, 9551, payload,
                                 sizeof(payload) - 1u) ==
                  (int)(sizeof(payload) - 1u),
                  "edge_udp_eph_second") != 0) {
        return -1;
    }
    second_port = second->local_port;
    if (st_expect(second_port != 0 && second_port != first_port &&
                  second_port != reserved_port,
                  "edge_udp_eph_unique") != 0 ||
        st_expect(second->local_port != reserved->local_port,
                  "edge_udp_eph_no_collision") != 0) {
        return -1;
    }

    if (st_expect(net_udp_sendto(first, loopback, 0, payload,
                                 sizeof(payload) - 1u) == -1,
                  "edge_udp_eph_bad_dst") != 0 ||
        st_expect(net_udp_sendto(first, loopback, 9552, 0,
                                 sizeof(payload) - 1u) == -1,
                  "edge_udp_eph_null_data") != 0) {
        return -1;
    }

    net_udp_socket_free(reserved);
    net_udp_socket_free(second);
    net_udp_socket_free(first);

    return 0;
}

static int net_test_edge_tcp_closed_reuse(void)
{
    struct net_tcp_socket *listener = net_tcp_socket_alloc();
    struct net_tcp_socket *stale;
    struct net_tcp_socket *fresh;
    struct net_tcp_socket *accepted;
    uint8_t frame[NET_FRAME_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t length;

    if (listener == 0) {
        return net_selftest_fail("edge_tcp_reuse_alloc");
    }
    if (net_tcp_listen(listener, 9350) != 0) {
        return net_selftest_fail("edge_tcp_reuse_listen");
    }

    length = st_build_tcp(frame, loopback, loopback, 41100, 9350,
                          7100, 0, ST_TCP_SYN, 0, 0, 1);
    net_input_frame(frame, length);
    stale = listener->pending_head;
    if (st_expect(stale != 0 && stale->state == NET_TCP_SYN_RECEIVED,
                  "edge_tcp_reuse_stale_child") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 41100, 9350,
                          stale->rcv_nxt, stale->snd_nxt, ST_TCP_RST,
                          0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(stale->state == NET_TCP_CLOSED,
                  "edge_tcp_reuse_reset") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 41100, 9350,
                          7200, 0, ST_TCP_SYN, 0, 0, 1);
    net_input_frame(frame, length);
    fresh = listener->pending_head;
    if (st_expect(fresh != 0 && fresh != stale,
                  "edge_tcp_reuse_new_child") != 0 ||
        st_expect(fresh->state == NET_TCP_SYN_RECEIVED,
                  "edge_tcp_reuse_new_state") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 41100, 9350,
                          7201, fresh->iss + 1u, ST_TCP_ACK, 0, 0, 1);
    net_input_frame(frame, length);
    if (st_expect(fresh->state == NET_TCP_ESTABLISHED,
                  "edge_tcp_reuse_established") != 0) {
        return -1;
    }

    accepted = net_tcp_accept(listener);
    if (st_expect(accepted == fresh, "edge_tcp_reuse_accept") != 0) {
        return -1;
    }

    net_poll();
    net_tcp_socket_free(accepted);
    net_tcp_socket_free(listener);

    return 0;
}

static int net_test_edge_tcp_send(void)
{
    struct net_tcp_socket *socket = net_tcp_socket_alloc();
    uint8_t data[NET_TCP_TX_MAX + 1u];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);

    if (socket == 0) {
        return net_selftest_fail("edge_tcp_send_alloc");
    }
    memset(data, 0x5A, sizeof(data));

    socket->state = NET_TCP_ESTABLISHED;
    socket->local_ip = loopback;
    socket->remote_ip = loopback;
    socket->local_port = 9450;
    socket->remote_port = 9451;
    socket->iss = 1000u;
    socket->snd_nxt = 1000u;
    socket->snd_una = 1000u;
    socket->rcv_nxt = 2000u;
    socket->snd_wnd = 0;

    if (st_expect(net_tcp_send(socket, 0, 0u) == 0,
                  "edge_tcp_send_zero_length") != 0 ||
        st_expect(socket->retx_count == 0u,
                  "edge_tcp_send_zero_length_retx") != 0 ||
        st_expect(socket->retx_deadline == 0u,
                  "edge_tcp_send_zero_length_deadline") != 0 ||
        st_expect(socket->snd_nxt == 1000u,
                  "edge_tcp_send_zero_length_seq") != 0) {
        return -1;
    }

    if (st_expect(net_tcp_send(socket, data, 1u) == -1,
                  "edge_tcp_send_zero_window") != 0) {
        return -1;
    }

    socket->snd_wnd = 4u;
    if (st_expect(net_tcp_send(socket, data, 5u) == -1,
                  "edge_tcp_send_partial_window") != 0 ||
        st_expect(net_tcp_send(socket, data, 4u) == 4,
                  "edge_tcp_send_window_fit") != 0) {
        return -1;
    }
    if (st_expect(net_tcp_send(socket, data, 1u) == -1,
                  "edge_tcp_send_window_full") != 0) {
        return -1;
    }

    socket->snd_nxt = 1000u;
    socket->snd_una = 1000u;
    socket->snd_wnd = NET_TCP_RX_MAX;
    if (st_expect(net_tcp_send(socket, data, NET_TCP_TX_MAX + 1u) == -1,
                  "edge_tcp_send_oversize") != 0 ||
        st_expect(net_tcp_send(socket, 0, 1u) == -1,
                  "edge_tcp_send_null_data") != 0) {
        return -1;
    }

    socket->state = NET_TCP_LISTEN;
    if (st_expect(net_tcp_send(socket, data, 1u) == -1,
                  "edge_tcp_send_listen") != 0) {
        return -1;
    }
    socket->state = NET_TCP_CLOSED;
    if (st_expect(net_tcp_send(socket, data, 1u) == -1,
                  "edge_tcp_send_closed") != 0) {
        return -1;
    }

    socket->state = NET_TCP_ESTABLISHED;
    if (st_expect(net_tcp_send(socket, data, 4u) == 4,
                  "edge_tcp_send_ok") != 0) {
        return -1;
    }

    net_tcp_socket_free(socket);

    return 0;
}

static int net_test_edge_tcp_recv(void)
{
    struct net_tcp_socket *socket = net_tcp_socket_alloc();
    static uint8_t buffer[NET_TCP_RX_MAX];
    static uint8_t expected[NET_TCP_RX_MAX];
    int received;

    if (socket == 0) {
        return net_selftest_fail("edge_tcp_recv_alloc");
    }

    for (uint32_t index = 0; index < NET_TCP_RX_MAX; ++index) {
        expected[index] = (uint8_t)(index & 0xFFu);
        socket->rx[index] = expected[index];
    }
    socket->rx_len = NET_TCP_RX_MAX;
    socket->rcv_wnd = 0;

    received = net_tcp_recv(socket, buffer, 100u);
    if (st_expect(received == 100, "edge_tcp_recv_partial") != 0 ||
        st_expect(memcmp(buffer, expected, 100u) == 0,
                  "edge_tcp_recv_data") != 0 ||
        st_expect(socket->rx_len == NET_TCP_RX_MAX - 100u,
                  "edge_tcp_recv_remaining") != 0 ||
        st_expect(socket->rx[0] == expected[100],
                  "edge_tcp_recv_memmove") != 0 ||
        st_expect(socket->rcv_wnd == 100u,
                  "edge_tcp_recv_reopen") != 0) {
        return -1;
    }

    received = net_tcp_recv(socket, buffer, sizeof(buffer));
    if (st_expect(received == NET_TCP_RX_MAX - 100,
                  "edge_tcp_recv_drain") != 0 ||
        st_expect(socket->rx_len == 0, "edge_tcp_recv_drained") != 0 ||
        st_expect(socket->rcv_wnd == NET_TCP_RX_MAX,
                  "edge_tcp_recv_full_window") != 0) {
        return -1;
    }

    if (st_expect(net_tcp_recv(socket, buffer, sizeof(buffer)) == 0,
                  "edge_tcp_recv_empty") != 0 ||
        st_expect(net_tcp_recv(socket, 0, sizeof(buffer)) == -1,
                  "edge_tcp_recv_null") != 0 ||
        st_expect(net_tcp_recv(socket, buffer, 0) == -1,
                  "edge_tcp_recv_zero_capacity") != 0) {
        return -1;
    }

    socket->rx_len = 1u;
    socket->reset = 1;
    if (st_expect(net_tcp_recv(socket, buffer, sizeof(buffer)) == -1,
                  "edge_tcp_recv_reset") != 0) {
        return -1;
    }

    socket->reset = 0;
    net_tcp_socket_free(socket);

    return 0;
}

static int net_test_edge_malformed(void)
{
    static const uint8_t payload[8] = {1, 2, 3, 4, 5, 6, 7, 8};
    const struct net_stats *stats = net_get_stats();
    struct net_udp_socket *receiver = net_udp_socket_alloc();
    uint8_t frame[NET_FRAME_MAX];
    uint8_t buffer[NET_UDP_DGRAM_MAX];
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint32_t length;
    uint64_t before;
    int received;

    if (receiver == 0) {
        return net_selftest_fail("edge_malformed_alloc");
    }
    if (net_udp_bind(receiver, 9451) != 0) {
        return net_selftest_fail("edge_malformed_bind");
    }

    length = st_build_udp(frame, loopback, loopback, 9460, 9451,
                          payload, sizeof(payload), 1);
    ((struct st_ip_hdr *)(frame + ST_IP_OFFSET))->version_ihl = 0x4Fu;
    before = stats->ip_malformed;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_ihl_over_length") != 0 ||
        st_expect(stats->ip_malformed == before + 1u,
                  "edge_ip_ihl_over_length_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9460, 9451,
                          payload, sizeof(payload), 1);
    ((struct st_ip_hdr *)(frame + ST_IP_OFFSET))->total_len =
        st_htons((uint16_t)(length - ST_IP_OFFSET + 1u));
    before = stats->ip_malformed;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_ip_total_over_length") != 0 ||
        st_expect(stats->ip_malformed == before + 1u,
                  "edge_ip_total_over_length_counter") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9460, 9451,
                          1, 0, ST_TCP_ACK, 0, 0, 1);
    ((struct st_tcp_hdr *)(frame + ST_L4_OFFSET))->data_offset = 0x60u;
    before = stats->tcp_errors;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_tcp_offset_over_length") != 0 ||
        st_expect(stats->tcp_errors == before + 1u,
                  "edge_tcp_offset_over_length_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9460, 9452,
                          payload, sizeof(payload), 1);
    before = stats->udp_dropped;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_udp_unbound") != 0 ||
        st_expect(stats->udp_dropped == before + 1u,
                  "edge_udp_unbound_counter") != 0) {
        return -1;
    }

    length = st_build_tcp(frame, loopback, loopback, 9460, 9452,
                          1, 0, ST_TCP_ACK, 0, 0, 1);
    before = stats->tcp_rx;
    if (st_expect(net_input_frame(frame, length) != 0,
                  "edge_tcp_unbound") != 0 ||
        st_expect(stats->tcp_rx == before + 1u,
                  "edge_tcp_unbound_counter") != 0) {
        return -1;
    }

    length = st_build_udp(frame, loopback, loopback, 9460, 9451,
                          payload, sizeof(payload), 1);
    st_finish_ipv4(frame, ST_IP_UDP, loopback, loopback,
                   length - ST_L4_OFFSET, 0x4000u);
    if (st_expect(net_input_frame(frame, length) == 0,
                  "edge_ip_df_accept") != 0) {
        return -1;
    }
    received = net_udp_recvfrom(receiver, buffer, sizeof(buffer), 0, 0);
    if (st_expect(received == (int)sizeof(payload),
                  "edge_ip_df_recv") != 0 ||
        st_expect(memcmp(buffer, payload, sizeof(payload)) == 0,
                  "edge_ip_df_data") != 0) {
        return -1;
    }

    net_udp_socket_free(receiver);

    return 0;
}

static int net_test_edge_arp_pending(void)
{
    static const uint8_t reply_mac[NET_MAC_LEN] = {
        0x02, 0x52, 0x42, 0x4F, 0x11, 0x22
    };
    static const uint8_t tcp_reply_mac[NET_MAC_LEN] = {
        0x02, 0x52, 0x42, 0x4F, 0x33, 0x44
    };
    static const char payload[] = "rbos-arp-pending";
    const struct net_stats *stats = net_get_stats();
    struct net_udp_socket *udp = net_udp_socket_alloc();
    struct net_tcp_socket *tcp = net_tcp_socket_alloc();
    uint32_t udp_dst = net_ipv4_addr(10, 0, 2, 77);
    uint32_t tcp_dst = net_ipv4_addr(10, 0, 2, 88);
    uint8_t frame[NET_FRAME_MAX];
    uint8_t found[NET_MAC_LEN];
    struct st_eth_hdr *eth = (struct st_eth_hdr *)frame;
    struct st_arp_hdr *arp =
        (struct st_arp_hdr *)(frame + sizeof(struct st_eth_hdr));
    uint32_t total = (uint32_t)(sizeof(struct st_eth_hdr) +
                                sizeof(struct st_arp_hdr));
    uint64_t before_deferred;
    uint64_t before_flushed;
    uint64_t before_tx;
    uint64_t before_retx;
    int result;

    if (udp == 0 || tcp == 0) {
        return net_selftest_fail("edge_arp_pending_alloc");
    }

    net_arp_pending_expire(~(uint64_t)0);
    before_deferred = stats->ip_arp_deferred;
    result = net_udp_sendto(udp, udp_dst, 9, payload, sizeof(payload) - 1u);
    if (st_expect(result == (int)(sizeof(payload) - 1u),
                  "edge_arp_pending_queue_accept") != 0 ||
        st_expect(stats->ip_arp_deferred == before_deferred + 1u,
                  "edge_arp_pending_queue_count") != 0 ||
        st_expect(net_arp_lookup(udp_dst, found) != 0,
                  "edge_arp_pending_uncached") != 0) {
        return -1;
    }

    before_flushed = stats->ip_arp_flushed;
    memset(frame, 0, sizeof(frame));
    memcpy(eth->dst, net_mac(), NET_MAC_LEN);
    memcpy(eth->src, reply_mac, NET_MAC_LEN);
    eth->type = st_htons(0x0806u);
    arp->htype = st_htons(1u);
    arp->ptype = st_htons(ST_ETH_IPV4);
    arp->hlen = NET_MAC_LEN;
    arp->plen = NET_IPV4_LEN;
    arp->op = st_htons(2u);
    memcpy(arp->sha, reply_mac, NET_MAC_LEN);
    arp->spa = udp_dst;
    memcpy(arp->tha, net_mac(), NET_MAC_LEN);
    arp->tpa = net_local_ip();
    if (st_expect(net_input_frame(frame, total) == 0,
                  "edge_arp_pending_reply") != 0 ||
        st_expect(net_arp_lookup(udp_dst, found) == 0 &&
                  memcmp(found, reply_mac, NET_MAC_LEN) == 0,
                  "edge_arp_pending_cache") != 0 ||
        st_expect(stats->ip_arp_flushed == before_flushed + 1u,
                  "edge_arp_pending_flush") != 0) {
        return -1;
    }

    net_poll();
    before_tx = stats->ip_tx;
    result = net_udp_sendto(udp, udp_dst, 9, payload, sizeof(payload) - 1u);
    if (st_expect(result == (int)(sizeof(payload) - 1u),
                  "edge_arp_pending_resend") != 0 ||
        st_expect(stats->ip_tx == before_tx + 1u,
                  "edge_arp_pending_direct") != 0) {
        return -1;
    }

    before_deferred = stats->ip_arp_deferred;
    if (st_expect(net_tcp_connect(tcp, tcp_dst, 9) == 0,
                  "edge_arp_pending_tcp_connect") != 0 ||
        st_expect(tcp->state == NET_TCP_SYN_SENT,
                  "edge_arp_pending_tcp_state") != 0 ||
        st_expect(tcp->retx_count != 0u,
                  "edge_arp_pending_tcp_retx") != 0 ||
        st_expect(stats->ip_arp_deferred == before_deferred + 1u,
                  "edge_arp_pending_tcp_deferred") != 0) {
        return -1;
    }

    before_flushed = stats->ip_arp_flushed;
    memset(frame, 0, sizeof(frame));
    memcpy(eth->dst, net_mac(), NET_MAC_LEN);
    memcpy(eth->src, tcp_reply_mac, NET_MAC_LEN);
    eth->type = st_htons(0x0806u);
    arp->htype = st_htons(1u);
    arp->ptype = st_htons(ST_ETH_IPV4);
    arp->hlen = NET_MAC_LEN;
    arp->plen = NET_IPV4_LEN;
    arp->op = st_htons(2u);
    memcpy(arp->sha, tcp_reply_mac, NET_MAC_LEN);
    arp->spa = tcp_dst;
    memcpy(arp->tha, net_mac(), NET_MAC_LEN);
    arp->tpa = net_local_ip();
    if (st_expect(net_input_frame(frame, total) == 0,
                  "edge_arp_pending_tcp_reply") != 0 ||
        st_expect(net_arp_lookup(tcp_dst, found) == 0 &&
                  memcmp(found, tcp_reply_mac, NET_MAC_LEN) == 0,
                  "edge_arp_pending_tcp_cache") != 0 ||
        st_expect(stats->ip_arp_flushed == before_flushed + 1u,
                  "edge_arp_pending_tcp_flush") != 0) {
        return -1;
    }

    before_retx = stats->tcp_retransmits;
    tcp->retx_deadline = 0;
    net_poll();
    if (st_expect(stats->tcp_retransmits == before_retx + 1u,
                  "edge_arp_pending_tcp_retx_after_arp") != 0 ||
        st_expect(tcp->state == NET_TCP_SYN_SENT,
                  "edge_arp_pending_tcp_alive") != 0) {
        return -1;
    }

    net_tcp_socket_free(tcp);
    net_udp_socket_free(udp);

    return 0;
}

static int net_test_edge_arp_pending_lifecycle(void)
{
    static const char payload[] = "rbos-arp-life";
    static const char payload2[] = "rbos-arp-life-2";
    static const uint8_t reply_mac[NET_MAC_LEN] = {
        0x02, 0x52, 0x42, 0x4F, 0x66, 0x77
    };
    const struct net_stats *stats = net_get_stats();
    struct net_udp_socket *socket = net_udp_socket_alloc();
    uint32_t base_dst = net_ipv4_addr(10, 0, 2, 60);
    uint32_t overflow_dst = net_ipv4_addr(10, 0, 2, 64);
    uint32_t distinct_dst = net_ipv4_addr(10, 0, 2, 65);
    uint8_t frame[NET_FRAME_MAX];
    uint8_t found[NET_MAC_LEN];
    struct st_eth_hdr *eth = (struct st_eth_hdr *)frame;
    struct st_arp_hdr *arp =
        (struct st_arp_hdr *)(frame + sizeof(struct st_eth_hdr));
    uint32_t total = (uint32_t)(sizeof(struct st_eth_hdr) +
                                sizeof(struct st_arp_hdr));
    uint64_t before_dropped;
    uint64_t before_deferred;
    uint64_t before_flushed;
    uint32_t index;

    if (socket == 0) {
        return net_selftest_fail("edge_arp_life_alloc");
    }

    net_arp_pending_expire(~(uint64_t)0);
    before_dropped = stats->ip_arp_dropped;
    before_deferred = stats->ip_arp_deferred;

    if (st_expect(net_udp_sendto(socket, base_dst, 9, payload,
                                 sizeof(payload) - 1u) ==
                  (int)(sizeof(payload) - 1u),
                  "edge_arp_life_same_dst_first") != 0 ||
        st_expect(net_udp_sendto(socket, base_dst, 9, payload2,
                                 sizeof(payload2) - 1u) ==
                  (int)(sizeof(payload2) - 1u),
                  "edge_arp_life_same_dst_second") != 0 ||
        st_expect(net_arp_pending_count() == 2u,
                  "edge_arp_life_same_dst_count") != 0 ||
        st_expect(stats->ip_arp_deferred == before_deferred + 2u,
                  "edge_arp_life_same_dst_deferred") != 0 ||
        st_expect(stats->ip_arp_dropped == before_dropped,
                  "edge_arp_life_same_dst_drop") != 0) {
        return -1;
    }

    for (index = 1; index <= 2u; ++index) {
        uint32_t dst = net_ipv4_addr(10, 0, 2, (uint8_t)(60u + index));

        if (net_udp_sendto(socket, dst, 9, payload,
                           sizeof(payload) - 1u) !=
            (int)(sizeof(payload) - 1u)) {
            return net_selftest_fail("edge_arp_life_fill_send");
        }
    }
    if (st_expect(net_arp_pending_count() == 4u,
                  "edge_arp_life_queue_full") != 0 ||
        st_expect(stats->ip_arp_dropped == before_dropped,
                  "edge_arp_life_fill_drop") != 0) {
        return -1;
    }

    if (st_expect(net_udp_sendto(socket, overflow_dst, 9, payload,
                                 sizeof(payload) - 1u) == -1,
                  "edge_arp_life_overflow") != 0 ||
        st_expect(net_arp_pending_count() == 4u,
                  "edge_arp_life_overflow_count") != 0 ||
        st_expect(stats->ip_arp_dropped == before_dropped + 1u,
                  "edge_arp_life_overflow_drop") != 0) {
        return -1;
    }

    net_arp_pending_expire(~(uint64_t)0);
    if (st_expect(net_arp_pending_count() == 0u,
                  "edge_arp_life_expire_count") != 0 ||
        st_expect(stats->ip_arp_dropped == before_dropped + 5u,
                  "edge_arp_life_expire_drop") != 0) {
        return -1;
    }

    if (st_expect(net_udp_sendto(socket, overflow_dst, 9, payload,
                                 sizeof(payload) - 1u) ==
                  (int)(sizeof(payload) - 1u),
                  "edge_arp_life_recover_send") != 0 ||
        st_expect(net_arp_pending_count() == 1u,
                  "edge_arp_life_recover_count") != 0 ||
        st_expect(stats->ip_arp_dropped == before_dropped + 5u,
                  "edge_arp_life_recover_drop") != 0) {
        return -1;
    }

    net_arp_pending_expire(~(uint64_t)0);
    before_flushed = stats->ip_arp_flushed;
    if (st_expect(net_udp_sendto(socket, distinct_dst, 9, payload,
                                 sizeof(payload) - 1u) ==
                  (int)(sizeof(payload) - 1u),
                  "edge_arp_life_distinct_first") != 0 ||
        st_expect(net_udp_sendto(socket, distinct_dst, 9, payload2,
                                 sizeof(payload2) - 1u) ==
                  (int)(sizeof(payload2) - 1u),
                  "edge_arp_life_distinct_second") != 0 ||
        st_expect(net_arp_pending_count() == 2u,
                  "edge_arp_life_distinct_count") != 0 ||
        st_expect(stats->ip_arp_dropped == before_dropped + 6u,
                  "edge_arp_life_distinct_drop") != 0) {
        return -1;
    }

    memset(frame, 0, sizeof(frame));
    memcpy(eth->dst, net_mac(), NET_MAC_LEN);
    memcpy(eth->src, reply_mac, NET_MAC_LEN);
    eth->type = st_htons(0x0806u);
    arp->htype = st_htons(1u);
    arp->ptype = st_htons(ST_ETH_IPV4);
    arp->hlen = NET_MAC_LEN;
    arp->plen = NET_IPV4_LEN;
    arp->op = st_htons(2u);
    memcpy(arp->sha, reply_mac, NET_MAC_LEN);
    arp->spa = distinct_dst;
    memcpy(arp->tha, net_mac(), NET_MAC_LEN);
    arp->tpa = net_local_ip();
    if (st_expect(net_input_frame(frame, total) == 0,
                  "edge_arp_life_distinct_reply") != 0 ||
        st_expect(net_arp_lookup(distinct_dst, found) == 0 &&
                  memcmp(found, reply_mac, NET_MAC_LEN) == 0,
                  "edge_arp_life_distinct_cache") != 0 ||
        st_expect(stats->ip_arp_flushed == before_flushed + 2u,
                  "edge_arp_life_distinct_flush") != 0 ||
        st_expect(net_arp_pending_count() == 0u,
                  "edge_arp_life_distinct_drained") != 0) {
        return -1;
    }

    net_udp_socket_free(socket);

    return 0;
}

static int net_test_edge_gateway_route(void)
{
    static const uint8_t gateway_mac[NET_MAC_LEN] = {
        0x02, 0x52, 0x42, 0x4F, 0x55, 0x66
    };
    static const char payload[] = "rbos-gw-route";
    const struct net_stats *stats = net_get_stats();
    struct net_udp_socket *socket = net_udp_socket_alloc();
    uint32_t gateway = net_gateway_ip();
    uint32_t offlink = net_ipv4_addr(203, 0, 113, 9);
    uint8_t frame[NET_FRAME_MAX];
    uint8_t found[NET_MAC_LEN];
    uint8_t filling_mac[NET_MAC_LEN] = {
        0x02, 0x00, 0x00, 0x77, 0x00, 0x00
    };
    struct st_eth_hdr *eth = (struct st_eth_hdr *)frame;
    struct st_arp_hdr *arp =
        (struct st_arp_hdr *)(frame + sizeof(struct st_eth_hdr));
    uint32_t total = (uint32_t)(sizeof(struct st_eth_hdr) +
                                sizeof(struct st_arp_hdr));
    uint64_t before_deferred;
    uint64_t before_flushed;
    uint64_t before_tx;

    if (socket == 0) {
        return net_selftest_fail("edge_gw_alloc");
    }

    for (uint32_t index = 0; index < NET_ARP_ENTRIES * 2u; ++index) {
        filling_mac[NET_MAC_LEN - 1u] = (uint8_t)index;
        if (net_arp_add(net_ipv4_addr(172, 16, 0, (uint8_t)(index + 1u)),
                        filling_mac) != 0) {
            return net_selftest_fail("edge_gw_fill");
        }
    }
    if (st_expect(net_arp_lookup(gateway, found) != 0,
                  "edge_gw_evicted") != 0) {
        return -1;
    }

    net_arp_pending_expire(~(uint64_t)0);
    before_deferred = stats->ip_arp_deferred;
    if (st_expect(net_udp_sendto(socket, offlink, 9, payload,
                                 sizeof(payload) - 1u) ==
                  (int)(sizeof(payload) - 1u),
                  "edge_gw_send") != 0 ||
        st_expect(net_arp_pending_count() == 1u,
                  "edge_gw_pending") != 0 ||
        st_expect(stats->ip_arp_deferred == before_deferred + 1u,
                  "edge_gw_deferred") != 0 ||
        st_expect(net_arp_lookup(gateway, found) != 0,
                  "edge_gw_unresolved") != 0 ||
        st_expect(net_arp_lookup(offlink, found) != 0,
                  "edge_gw_not_direct") != 0) {
        return -1;
    }

    before_flushed = stats->ip_arp_flushed;
    memset(frame, 0, sizeof(frame));
    memcpy(eth->dst, net_mac(), NET_MAC_LEN);
    memcpy(eth->src, gateway_mac, NET_MAC_LEN);
    eth->type = st_htons(0x0806u);
    arp->htype = st_htons(1u);
    arp->ptype = st_htons(ST_ETH_IPV4);
    arp->hlen = NET_MAC_LEN;
    arp->plen = NET_IPV4_LEN;
    arp->op = st_htons(2u);
    memcpy(arp->sha, gateway_mac, NET_MAC_LEN);
    arp->spa = gateway;
    memcpy(arp->tha, net_mac(), NET_MAC_LEN);
    arp->tpa = net_local_ip();
    if (st_expect(net_input_frame(frame, total) == 0,
                  "edge_gw_reply") != 0 ||
        st_expect(net_arp_lookup(gateway, found) == 0 &&
                  memcmp(found, gateway_mac, NET_MAC_LEN) == 0,
                  "edge_gw_cache") != 0 ||
        st_expect(stats->ip_arp_flushed == before_flushed + 1u,
                  "edge_gw_flush") != 0 ||
        st_expect(net_arp_pending_count() == 0u,
                  "edge_gw_flushed_count") != 0) {
        return -1;
    }

    net_poll();
    before_tx = stats->ip_tx;
    if (st_expect(net_udp_sendto(socket, offlink, 9, payload,
                                 sizeof(payload) - 1u) ==
                  (int)(sizeof(payload) - 1u),
                  "edge_gw_direct_send") != 0 ||
        st_expect(stats->ip_tx == before_tx + 1u,
                  "edge_gw_direct_tx") != 0) {
        return -1;
    }

    net_udp_socket_free(socket);

    return 0;
}

static int net_test_edge_tcp_timers(void)
{
    const struct net_stats *stats = net_get_stats();
    struct net_tcp_socket *socket = net_tcp_socket_alloc();
    uint32_t loopback = net_ipv4_addr(127, 0, 0, 1);
    uint64_t retx_before;
    uint32_t max_rto = 0;
    uint32_t timeouts = 0;

    if (socket == 0) {
        return net_selftest_fail("edge_tcp_timers_alloc");
    }

    retx_before = stats->tcp_retransmits;
    if (net_tcp_connect(socket, loopback, 9351) != 0) {
        return net_selftest_fail("edge_tcp_timers_connect");
    }
    for (uint32_t attempt = 0; attempt < 9u; ++attempt) {
        socket->retx_deadline = 0;
        net_poll();
        if (socket->retx_rto > max_rto) {
            max_rto = socket->retx_rto;
        }
    }
    if (st_expect(socket->state == NET_TCP_CLOSED,
                  "edge_tcp_timers_retx_closed") != 0 ||
        st_expect(socket->reset != 0,
                  "edge_tcp_timers_retx_reset") != 0 ||
        st_expect(stats->tcp_retransmits == retx_before + 8u,
                  "edge_tcp_timers_retx_count") != 0 ||
        st_expect(max_rto == 100u, "edge_tcp_timers_rto_max") != 0) {
        return -1;
    }
    net_tcp_socket_free(socket);

    socket = net_tcp_socket_alloc();
    if (socket == 0) {
        return net_selftest_fail("edge_tcp_timers_time_wait_alloc");
    }
    socket->state = NET_TCP_TIME_WAIT;
    socket->time_wait_deadline = 0;
    net_poll();
    if (st_expect(socket->used == 0, "edge_tcp_timers_time_wait_free") != 0) {
        return -1;
    }
    timeouts++;

    socket = net_tcp_socket_alloc();
    if (socket == 0) {
        return net_selftest_fail("edge_tcp_timers_close_alloc");
    }
    {
        static const enum net_tcp_state closing[] = {
            NET_TCP_FIN_WAIT_2, NET_TCP_CLOSING, NET_TCP_LAST_ACK
        };
        uint64_t now = irq_timer_ticks();

        for (uint32_t index = 0;
             index < (uint32_t)(sizeof(closing) / sizeof(closing[0]));
             ++index) {
            socket->used = 1;
            socket->state = closing[index];
            socket->close_deadline = (now == 0u) ? 1u : now;
            socket->retx_count = 0;
            socket->retx_deadline = 0;
            net_poll();
            if (st_expect(socket->state == NET_TCP_CLOSED,
                          "edge_tcp_timers_close_state") != 0 ||
                st_expect(socket->close_deadline == 0,
                          "edge_tcp_timers_close_deadline") != 0) {
                return -1;
            }
            timeouts++;
        }
    }
    net_tcp_socket_free(socket);

    serial_puts("RBOS_L5_NET_TIMERS_OK RETX=");
    serial_write_hex(stats->tcp_retransmits);
    serial_puts(" TIMEOUT=");
    serial_write_hex(timeouts);
    serial_puts(" RTO=");
    serial_write_hex(max_rto);
    serial_puts("\n");

    return 0;
}

static int net_test_edge(void)
{
    const struct net_stats *stats = net_get_stats();

    if (net_test_edge_headers() != 0 ||
        net_test_edge_arp() != 0 ||
        net_test_edge_sockets() != 0 ||
        net_test_edge_udp() != 0 ||
        net_test_edge_udp_ephemeral() != 0 ||
        net_test_edge_ports() != 0 ||
        net_test_edge_tcp_rebind() != 0 ||
        net_test_edge_tcp_handshake() != 0 ||
        net_test_edge_tcp_syn_received() != 0 ||
        net_test_edge_tcp_fin() != 0 ||
        net_test_edge_tcp_reset() != 0 ||
        net_test_edge_tcp_window() != 0 ||
        net_test_edge_tcp_time_wait() != 0 ||
        net_test_edge_tcp_accept() != 0 ||
        net_test_edge_tcp_closed_reuse() != 0 ||
        net_test_edge_tcp_send() != 0 ||
        net_test_edge_tcp_recv() != 0 ||
        net_test_edge_malformed() != 0 ||
        net_test_edge_arp_pending() != 0 ||
        net_test_edge_arp_pending_lifecycle() != 0 ||
        net_test_edge_gateway_route() != 0 ||
        net_test_edge_tcp_timers() != 0) {
        return -1;
    }

    serial_puts("RBOS_L5_NET_EDGE_OK IPERR=");
    serial_write_hex(stats->ip_checksum_errors);
    serial_puts(" IPFRAG=");
    serial_write_hex(stats->ip_frag_dropped);
    serial_puts(" IPFOREIGN=");
    serial_write_hex(stats->ip_foreign_dropped);
    serial_puts(" IPMALFORMED=");
    serial_write_hex(stats->ip_malformed);
    serial_puts(" UDPDROP=");
    serial_write_hex(stats->udp_dropped);
    serial_puts(" TCPERR=");
    serial_write_hex(stats->tcp_errors);
    serial_puts(" ARPERR=");
    serial_write_hex(stats->arp_errors);
    serial_puts(" RETX=");
    serial_write_hex(stats->tcp_retransmits);
    serial_puts(" ARPEVICT=");
    serial_write_hex(stats->arp_evictions);
    serial_puts("\n");

    return 0;
}

int net_selftest(void)
{
    const struct net_stats *stats;

    if (net_init() != 0) {
        return net_selftest_fail("init");
    }

    if (net_link_up() == 0) {
        serial_puts("RBOS_L5_NET_ABSENT\n");
        serial_flush();
        return 0;
    }

    if (net_test_arp() != 0) {
        return -1;
    }
    if (net_test_wan_ipv4() != 0) {
        return -1;
    }
    if (net_test_icmp() != 0) {
        return -1;
    }
    if (net_test_udp() != 0) {
        return -1;
    }
    if (net_test_tcp() != 0) {
        return -1;
    }

    stats = net_get_stats();
    serial_puts("RBOS_L5_NET_POSITIVE_OK IPERR=");
    serial_write_hex(stats->ip_checksum_errors);
    serial_puts(" IPFRAG=");
    serial_write_hex(stats->ip_frag_dropped);
    serial_puts(" IPFOREIGN=");
    serial_write_hex(stats->ip_foreign_dropped);
    serial_puts(" UDPDROP=");
    serial_write_hex(stats->udp_dropped);
    serial_puts(" TCPERR=");
    serial_write_hex(stats->tcp_errors);
    serial_puts("\n");

    if (net_test_edge() != 0) {
        return -1;
    }

    serial_puts("RBOS_L5_NET_SELFTEST_ONLY\n");
    serial_puts("RBOS_L5_NET_SELFTEST_OK ARP=");
    serial_write_hex(stats->arp_rx);
    serial_puts(" IP=");
    serial_write_hex(stats->ip_rx);
    serial_puts(" ICMP=");
    serial_write_hex(stats->icmp_rx);
    serial_puts(" UDP=");
    serial_write_hex(stats->udp_rx);
    serial_puts(" TCP=");
    serial_write_hex(stats->tcp_rx);
    serial_puts(" LOOPBACK=");
    serial_write_hex(stats->loopback_rx);
    serial_puts(" IPERR=");
    serial_write_hex(stats->ip_checksum_errors);
    serial_puts(" UDPDROP=");
    serial_write_hex(stats->udp_dropped);
    serial_puts("\n");
    serial_flush();

    return 0;
}
