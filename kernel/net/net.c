#include "net.h"

#include "irq_timer.h"
#include "memutil.h"
#include "serial.h"
#include "virtio_net.h"

#define NET_ARP_PENDING 4
#define NET_ARP_PENDING_TICKS 200u
#define NET_LOOPBACK_QUEUE 8
#define NET_EPHEMERAL_BASE 40000u
#define NET_EPHEMERAL_MAX 60999u

#define NET_TCP_RTO_INITIAL 10u
#define NET_TCP_RTO_MAX 100u
#define NET_TCP_RETX_ATTEMPTS_MAX 8u
#define NET_TCP_TIME_WAIT_TICKS 200u
#define NET_TCP_CLOSE_TICKS 200u

#define NET_ETHERTYPE_IPV4 0x0800u
#define NET_ETHERTYPE_ARP 0x0806u

#define NET_TCP_FIN 0x01u
#define NET_TCP_SYN 0x02u
#define NET_TCP_RST 0x04u
#define NET_TCP_PSH 0x08u
#define NET_TCP_ACK 0x10u

#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
static uint16_t net_htons(uint16_t value)
{
    return __builtin_bswap16(value);
}

static uint16_t net_ntohs(uint16_t value)
{
    return __builtin_bswap16(value);
}

static uint32_t net_htonl(uint32_t value)
{
    return __builtin_bswap32(value);
}

static uint32_t net_ntohl(uint32_t value)
{
    return __builtin_bswap32(value);
}
#else
static uint16_t net_htons(uint16_t value)
{
    return value;
}

static uint16_t net_ntohs(uint16_t value)
{
    return value;
}

static uint32_t net_htonl(uint32_t value)
{
    return value;
}

static uint32_t net_ntohl(uint32_t value)
{
    return value;
}
#endif

struct net_eth_hdr {
    uint8_t dst[NET_MAC_LEN];
    uint8_t src[NET_MAC_LEN];
    uint16_t type;
} __attribute__((packed));

struct net_arp_hdr {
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

struct net_ipv4_hdr {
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

struct net_udp_hdr {
    uint16_t src_port;
    uint16_t dst_port;
    uint16_t length;
    uint16_t checksum;
} __attribute__((packed));

struct net_tcp_hdr {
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

struct net_icmp_hdr {
    uint8_t type;
    uint8_t code;
    uint16_t checksum;
    uint16_t id;
    uint16_t seq;
} __attribute__((packed));

struct net_arp_entry {
    int valid;
    uint32_t ip;
    uint8_t mac[NET_MAC_LEN];
};

struct net_arp_pending {
    int used;
    uint32_t dst;
    uint16_t length;
    uint64_t deadline;
    uint8_t packet[NET_MTU];
};

struct net_state {
    uint8_t mac[NET_MAC_LEN];
    uint32_t local_ip;
    uint32_t gateway_ip;
    uint32_t netmask;
    uint32_t loopback_ip;
    int ready;
    int link_up;
    struct net_arp_entry arp[NET_ARP_ENTRIES];
    uint32_t arp_next;
    struct net_arp_pending arp_pending[NET_ARP_PENDING];
    struct net_udp_socket udp[NET_UDP_MAX_SOCKETS];
    struct net_tcp_socket tcp[NET_TCP_MAX_SOCKETS];
    uint16_t ephemeral;
    uint32_t tcp_iss;
    uint16_t ip_id;
    struct net_stats stats;
    uint8_t loopback_buf[NET_LOOPBACK_QUEUE][NET_MTU];
    uint16_t loopback_len[NET_LOOPBACK_QUEUE];
    uint32_t loopback_head;
    uint32_t loopback_tail;
    uint32_t loopback_count;
};

static struct net_state net;

static int net_ethernet_input(const uint8_t *frame, uint32_t length);
static int net_ipv4_input(const uint8_t *packet, uint32_t length);
static int net_ipv4_send(uint32_t dst, uint8_t proto, const uint8_t *payload,
                         uint32_t length);
static int net_icmp_input(uint32_t src_ip, uint32_t dst_ip,
                          const uint8_t *message, uint32_t length);
static int net_udp_input(uint32_t src_ip, uint32_t dst_ip, const uint8_t *segment,
                         uint32_t length);
static int net_tcp_input(uint32_t src_ip, uint32_t dst_ip, const uint8_t *segment,
                         uint32_t length);
static int net_tcp_emit(struct net_tcp_socket *socket, uint8_t flags,
                        uint32_t seq, uint32_t ack, const uint8_t *data,
                        uint32_t length);
static int net_tcp_emit_tracked(struct net_tcp_socket *socket, uint8_t flags,
                                uint32_t seq, uint32_t ack,
                                const uint8_t *data, uint32_t length);
static void net_tcp_retx_clear(struct net_tcp_socket *socket);
static void net_tcp_retx_ack(struct net_tcp_socket *socket, uint32_t ack);
static void net_tcp_enter_time_wait(struct net_tcp_socket *socket);
static void net_tcp_poll_timers(void);
static void net_tcp_unlink_pending(struct net_tcp_socket *socket);
static void net_loopback_enqueue(const uint8_t *packet, uint32_t length);
static int net_arp_pending_enqueue(uint32_t dst, const uint8_t *packet,
                                   uint32_t length);
static void net_arp_flush_pending(uint32_t ip);

static uint32_t net_sum(const uint8_t *data, uint32_t length, uint32_t sum)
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

static uint16_t net_sum_finish(uint32_t sum)
{
    while ((sum >> 16) != 0u) {
        sum = (sum & 0xFFFFu) + (sum >> 16);
    }

    return (uint16_t)(~sum & 0xFFFFu);
}

static uint16_t net_checksum(const uint8_t *data, uint32_t length)
{
    return net_sum_finish(net_sum(data, length, 0));
}

static uint16_t net_l4_checksum(uint32_t src, uint32_t dst, uint8_t proto,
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

    sum = net_sum(pseudo, sizeof(pseudo), 0);
    sum = net_sum(segment, length, sum);

    return net_sum_finish(sum);
}

uint32_t net_ipv4_addr(uint8_t a, uint8_t b, uint8_t c, uint8_t d)
{
    uint32_t value = ((uint32_t)a << 24) | ((uint32_t)b << 16) |
                     ((uint32_t)c << 8) | (uint32_t)d;

    return net_htonl(value);
}

void net_ipv4_format(uint32_t ip, char out[16])
{
    const uint8_t *bytes = (const uint8_t *)&ip;
    uint32_t position = 0;

    for (uint32_t index = 0; index < 4; ++index) {
        uint8_t value = bytes[index];

        if (value >= 100u) {
            out[position++] = (char)('0' + value / 100u);
            value = (uint8_t)(value % 100u);
            out[position++] = (char)('0' + value / 10u);
            out[position++] = (char)('0' + value % 10u);
        } else if (value >= 10u) {
            out[position++] = (char)('0' + value / 10u);
            out[position++] = (char)('0' + value % 10u);
        } else {
            out[position++] = (char)('0' + value);
        }
        if (index != 3u) {
            out[position++] = '.';
        }
    }
    out[position] = '\0';
}

static void net_serial_ip(const char *label, uint32_t ip)
{
    char text[16];

    net_ipv4_format(ip, text);
    serial_puts(label);
    serial_puts(text);
}

int net_link_up(void)
{
    return net.link_up;
}

const uint8_t *net_mac(void)
{
    return net.mac;
}

uint32_t net_local_ip(void)
{
    return net.local_ip;
}

uint32_t net_gateway_ip(void)
{
    return net.gateway_ip;
}

const struct net_stats *net_get_stats(void)
{
    return &net.stats;
}

static int net_ipv4_transmit(uint32_t dst, const uint8_t *packet,
                             uint32_t total, const uint8_t mac[NET_MAC_LEN])
{
    uint8_t frame[NET_FRAME_MAX];
    struct net_eth_hdr *eth = (struct net_eth_hdr *)frame;

    (void)dst;
    if (total + sizeof(struct net_eth_hdr) > sizeof(frame)) {
        return -1;
    }
    memcpy(eth->dst, mac, NET_MAC_LEN);
    memcpy(eth->src, net.mac, NET_MAC_LEN);
    eth->type = net_htons(NET_ETHERTYPE_IPV4);
    memcpy(frame + sizeof(struct net_eth_hdr), packet, total);

    if (virtio_net_send(frame, total + sizeof(struct net_eth_hdr)) !=
        (int)(total + sizeof(struct net_eth_hdr))) {
        return -1;
    }

    return 0;
}

static int net_arp_pending_enqueue(uint32_t dst, const uint8_t *packet,
                                   uint32_t length)
{
    struct net_arp_pending *slot = 0;

    if (length > NET_MTU) {
        return -1;
    }

    for (uint32_t index = 0; index < NET_ARP_PENDING; ++index) {
        struct net_arp_pending *candidate = &net.arp_pending[index];

        if (candidate->used == 0 || candidate->dst != dst ||
            candidate->length != length) {
            continue;
        }
        if (memcmp(candidate->packet, packet, length) == 0) {
            candidate->deadline = irq_timer_ticks() + NET_ARP_PENDING_TICKS;
            return 0;
        }
    }
    for (uint32_t index = 0; index < NET_ARP_PENDING; ++index) {
        if (net.arp_pending[index].used == 0) {
            slot = &net.arp_pending[index];
            break;
        }
    }
    if (slot == 0) {
        net.stats.ip_arp_dropped++;
        return -1;
    }

    slot->used = 1;
    slot->dst = dst;
    slot->length = (uint16_t)length;
    slot->deadline = irq_timer_ticks() + NET_ARP_PENDING_TICKS;
    memcpy(slot->packet, packet, length);
    net.stats.ip_arp_deferred++;

    return 0;
}

uint32_t net_arp_pending_count(void)
{
    uint32_t count = 0;

    for (uint32_t index = 0; index < NET_ARP_PENDING; ++index) {
        if (net.arp_pending[index].used != 0) {
            count++;
        }
    }

    return count;
}

void net_arp_pending_expire(uint64_t now)
{
    for (uint32_t index = 0; index < NET_ARP_PENDING; ++index) {
        struct net_arp_pending *slot = &net.arp_pending[index];

        if (slot->used == 0 || now < slot->deadline) {
            continue;
        }
        slot->used = 0;
        slot->length = 0;
        slot->deadline = 0;
        net.stats.ip_arp_dropped++;
    }
}

static void net_arp_flush_pending(uint32_t ip)
{
    uint8_t mac[NET_MAC_LEN];

    if (net_arp_lookup(ip, mac) != 0) {
        return;
    }

    for (uint32_t index = 0; index < NET_ARP_PENDING; ++index) {
        struct net_arp_pending *slot = &net.arp_pending[index];

        if (slot->used == 0 || slot->dst != ip) {
            continue;
        }
        if (net_ipv4_transmit(slot->dst, slot->packet, slot->length, mac) ==
            0) {
            net.stats.ip_arp_flushed++;
            slot->used = 0;
            slot->deadline = 0;
        }
    }
}

int net_arp_add(uint32_t ip, const uint8_t mac[NET_MAC_LEN])
{
    uint32_t slot = NET_ARP_ENTRIES;

    if (mac == 0) {
        return -1;
    }

    for (uint32_t index = 0; index < NET_ARP_ENTRIES; ++index) {
        if (net.arp[index].valid != 0 && net.arp[index].ip == ip) {
            slot = index;
            break;
        }
    }
    if (slot == NET_ARP_ENTRIES) {
        for (uint32_t index = 0; index < NET_ARP_ENTRIES; ++index) {
            if (net.arp[index].valid == 0) {
                slot = index;
                break;
            }
        }
    }
    if (slot == NET_ARP_ENTRIES) {
        slot = net.arp_next % NET_ARP_ENTRIES;
        net.arp_next++;
        if (net.arp[slot].valid != 0) {
            net.stats.arp_evictions++;
        }
    }

    net.arp[slot].valid = 1;
    net.arp[slot].ip = ip;
    memcpy(net.arp[slot].mac, mac, NET_MAC_LEN);
    net_arp_flush_pending(ip);

    return 0;
}

int net_arp_lookup(uint32_t ip, uint8_t mac[NET_MAC_LEN])
{
    for (uint32_t index = 0; index < NET_ARP_ENTRIES; ++index) {
        if (net.arp[index].valid != 0 && net.arp[index].ip == ip) {
            if (mac != 0) {
                memcpy(mac, net.arp[index].mac, NET_MAC_LEN);
            }
            return 0;
        }
    }

    return -1;
}

static int net_arp_send(uint16_t op, uint32_t target_ip,
                        const uint8_t target_mac[NET_MAC_LEN])
{
    uint8_t frame[sizeof(struct net_eth_hdr) + sizeof(struct net_arp_hdr)];
    struct net_eth_hdr *eth = (struct net_eth_hdr *)frame;
    struct net_arp_hdr *arp =
        (struct net_arp_hdr *)(frame + sizeof(struct net_eth_hdr));

    if (net.link_up == 0) {
        return -1;
    }

    if (op == 1u) {
        memset(eth->dst, 0xFF, NET_MAC_LEN);
    } else if (target_mac != 0) {
        memcpy(eth->dst, target_mac, NET_MAC_LEN);
    } else {
        return -1;
    }
    memcpy(eth->src, net.mac, NET_MAC_LEN);
    eth->type = net_htons(NET_ETHERTYPE_ARP);

    arp->htype = net_htons(1);
    arp->ptype = net_htons(NET_ETHERTYPE_IPV4);
    arp->hlen = NET_MAC_LEN;
    arp->plen = NET_IPV4_LEN;
    arp->op = net_htons(op);
    memcpy(arp->sha, net.mac, NET_MAC_LEN);
    arp->spa = net.local_ip;
    if (target_mac != 0) {
        memcpy(arp->tha, target_mac, NET_MAC_LEN);
    } else {
        memset(arp->tha, 0, NET_MAC_LEN);
    }
    arp->tpa = target_ip;

    if (virtio_net_send(frame, sizeof(frame)) != (int)sizeof(frame)) {
        return -1;
    }
    net.stats.arp_tx++;

    return 0;
}

int net_arp_request(uint32_t ip)
{
    return net_arp_send(1, ip, 0);
}

static int net_arp_input(const uint8_t *frame, uint32_t length)
{
    const struct net_arp_hdr *arp;
    uint16_t op;

    if (length < sizeof(struct net_eth_hdr) + sizeof(struct net_arp_hdr)) {
        net.stats.arp_errors++;
        return -1;
    }

    arp = (const struct net_arp_hdr *)(frame + sizeof(struct net_eth_hdr));
    op = net_ntohs(arp->op);
    if (net_ntohs(arp->htype) != 1u ||
        net_ntohs(arp->ptype) != NET_ETHERTYPE_IPV4 ||
        arp->hlen != NET_MAC_LEN || arp->plen != NET_IPV4_LEN ||
        (op != 1u && op != 2u)) {
        net.stats.arp_errors++;
        return -1;
    }

    net_arp_add(arp->spa, arp->sha);
    net.stats.arp_rx++;

    if (op == 1u && arp->tpa == net.local_ip) {
        net_arp_send(2, arp->spa, arp->sha);
    }

    return 0;
}

int net_icmp_send_echo(uint32_t ip, uint16_t id, uint16_t seq,
                       const void *data, uint32_t length)
{
    uint8_t message[sizeof(struct net_icmp_hdr) + NET_ICMP_DATA_MAX];
    struct net_icmp_hdr *header = (struct net_icmp_hdr *)message;
    uint32_t total;

    if (length > NET_ICMP_DATA_MAX || (length != 0u && data == 0)) {
        return -1;
    }

    total = (uint32_t)sizeof(struct net_icmp_hdr) + length;
    memset(message, 0, sizeof(struct net_icmp_hdr));
    header->type = NET_ICMP_ECHO_REQUEST;
    header->code = 0;
    header->id = net_htons(id);
    header->seq = net_htons(seq);
    if (length != 0u) {
        memcpy(message + sizeof(struct net_icmp_hdr), data, length);
    }
    header->checksum = net_htons(net_checksum(message, total));

    if (net_ipv4_send(ip, NET_IPPROTO_ICMP, message, total) != 0) {
        return -1;
    }

    net.stats.icmp_tx++;
    return (int)length;
}

static int net_icmp_input(uint32_t src_ip, uint32_t dst_ip,
                          const uint8_t *message, uint32_t length)
{
    const struct net_icmp_hdr *header;
    uint8_t reply[sizeof(struct net_icmp_hdr) + NET_ICMP_DATA_MAX];
    struct net_icmp_hdr *reply_header = (struct net_icmp_hdr *)reply;

    if (length < sizeof(struct net_icmp_hdr) || length > sizeof(reply)) {
        net.stats.icmp_errors++;
        return -1;
    }

    header = (const struct net_icmp_hdr *)message;
    if (net_checksum(message, length) != 0u) {
        net.stats.icmp_errors++;
        return -1;
    }

    net.stats.icmp_rx++;

    if (header->type != NET_ICMP_ECHO_REQUEST || header->code != 0u) {
        return 0;
    }

    memcpy(reply, message, length);
    reply_header->type = NET_ICMP_ECHO_REPLY;
    reply_header->code = 0;
    reply_header->checksum = 0;
    reply_header->checksum = net_htons(net_checksum(reply, length));

    if (net_ipv4_send(src_ip, NET_IPPROTO_ICMP, reply, length) != 0) {
        return -1;
    }

    net.stats.icmp_tx++;
    (void)dst_ip;

    return 0;
}

static void net_loopback_enqueue(const uint8_t *packet, uint32_t length)
{
    uint32_t slot;

    if (length > NET_MTU) {
        return;
    }

    if (net.loopback_count >= NET_LOOPBACK_QUEUE) {
        net.loopback_head = (net.loopback_head + 1u) % NET_LOOPBACK_QUEUE;
        net.loopback_count--;
    }

    slot = net.loopback_tail;
    memcpy(net.loopback_buf[slot], packet, length);
    net.loopback_len[slot] = (uint16_t)length;
    net.loopback_tail = (net.loopback_tail + 1u) % NET_LOOPBACK_QUEUE;
    net.loopback_count++;
    net.stats.loopback_tx++;
}

static int net_ipv4_send(uint32_t dst, uint8_t proto, const uint8_t *payload,
                         uint32_t length)
{
    uint8_t packet[NET_MTU];
    struct net_ipv4_hdr *header = (struct net_ipv4_hdr *)packet;
    uint32_t total = (uint32_t)sizeof(struct net_ipv4_hdr) + length;
    uint32_t src_ip;
    uint8_t mac[NET_MAC_LEN];

    if (length > NET_MTU - sizeof(struct net_ipv4_hdr)) {
        return -1;
    }

    memset(packet, 0, sizeof(struct net_ipv4_hdr));
    header->version_ihl = 0x45u;
    header->tos = 0;
    header->total_len = net_htons((uint16_t)total);
    header->id = net_htons(net.ip_id++);
    header->flags_frag = 0;
    header->ttl = 64;
    header->proto = proto;
    header->checksum = 0;
    src_ip = (dst == net.loopback_ip) ? net.loopback_ip : net.local_ip;
    header->src = src_ip;
    header->dst = dst;
    if (length != 0u && payload != 0) {
        memcpy(packet + sizeof(struct net_ipv4_hdr), payload, length);
    }
    header->checksum = net_htons(net_checksum(packet,
                                             sizeof(struct net_ipv4_hdr)));

    net.stats.ip_tx++;

    if (dst == net.loopback_ip || dst == net.local_ip) {
        net_loopback_enqueue(packet, total);
        return 0;
    }

    if (net.link_up == 0) {
        return -1;
    }

    {
        uint32_t next_hop = dst;

        if ((dst & net.netmask) != (net.local_ip & net.netmask)) {
            next_hop = net.gateway_ip;
        }

        if (net_arp_lookup(next_hop, mac) != 0) {
            net_arp_request(next_hop);
            if (net_arp_pending_enqueue(next_hop, packet, total) == 0) {
                return 0;
            }
            return -1;
        }
    }

    return net_ipv4_transmit(dst, packet, total, mac);
}

static int net_ipv4_input(const uint8_t *packet, uint32_t length)
{
    const struct net_ipv4_hdr *header;
    uint32_t header_length;
    uint32_t total_length;

    if (length < sizeof(struct net_ipv4_hdr)) {
        net.stats.ip_malformed++;
        return -1;
    }

    header = (const struct net_ipv4_hdr *)packet;
    if ((header->version_ihl >> 4) != 4u) {
        net.stats.ip_malformed++;
        return -1;
    }

    header_length = (uint32_t)(header->version_ihl & 0x0Fu) * 4u;
    if (header_length < sizeof(struct net_ipv4_hdr) ||
        header_length > length) {
        net.stats.ip_malformed++;
        return -1;
    }

    total_length = net_ntohs(header->total_len);
    if (total_length < header_length || total_length > length) {
        net.stats.ip_malformed++;
        return -1;
    }

    if (net_checksum(packet, header_length) != 0u) {
        net.stats.ip_checksum_errors++;
        return -1;
    }

    {
        uint32_t broadcast = net.local_ip | (uint32_t)~net.netmask;

        if (header->dst != net.local_ip && header->dst != net.loopback_ip &&
            header->dst != 0xFFFFFFFFu && header->dst != broadcast) {
            net.stats.ip_foreign_dropped++;
            return -1;
        }
    }

    if ((net_ntohs(header->flags_frag) & 0x3FFFu) != 0u) {
        net.stats.ip_frag_dropped++;
        return -1;
    }

    net.stats.ip_rx++;

    switch (header->proto) {
    case NET_IPPROTO_ICMP:
        return net_icmp_input(header->src, header->dst, packet + header_length,
                              total_length - header_length);
    case NET_IPPROTO_UDP:
        return net_udp_input(header->src, header->dst, packet + header_length,
                             total_length - header_length);
    case NET_IPPROTO_TCP:
        return net_tcp_input(header->src, header->dst, packet + header_length,
                             total_length - header_length);
    default:
        return 0;
    }
}

static int net_ethernet_input(const uint8_t *frame, uint32_t length)
{
    const struct net_eth_hdr *eth;

    if (length < sizeof(struct net_eth_hdr)) {
        return -1;
    }

    eth = (const struct net_eth_hdr *)frame;
    switch (net_ntohs(eth->type)) {
    case NET_ETHERTYPE_ARP:
        return net_arp_input(frame, length);
    case NET_ETHERTYPE_IPV4:
        return net_ipv4_input(frame + sizeof(struct net_eth_hdr),
                              length - sizeof(struct net_eth_hdr));
    default:
        return 0;
    }
}

int net_input_frame(const uint8_t *frame, uint32_t length)
{
    if (frame == 0) {
        return -1;
    }

    return net_ethernet_input(frame, length);
}

void net_poll(void)
{
    uint8_t frame[NET_FRAME_MAX];

    if (net.ready == 0) {
        return;
    }

    for (uint32_t round = 0; round < 64u; ++round) {
        int progress = 0;

        if (net.link_up != 0) {
            for (uint32_t index = 0; index < 8u; ++index) {
                uint32_t length = 0;
                int received = virtio_net_receive(frame, sizeof(frame), &length);

                if (received <= 0) {
                    break;
                }
                net_ethernet_input(frame, (uint32_t)received);
                progress = 1;
            }
        }

        if (net.loopback_count != 0u) {
            uint8_t packet[NET_MTU];
            uint32_t slot = net.loopback_head;
            uint32_t length = net.loopback_len[slot];

            memcpy(packet, net.loopback_buf[slot], length);
            net.loopback_head = (slot + 1u) % NET_LOOPBACK_QUEUE;
            net.loopback_count--;
            net.stats.loopback_rx++;
            net_ipv4_input(packet, length);
            progress = 1;
        }

        if (progress == 0) {
            break;
        }
    }

    net_tcp_poll_timers();
    net_arp_pending_expire(irq_timer_ticks());
}

struct net_udp_socket *net_udp_socket_alloc(void)
{
    for (uint32_t index = 0; index < NET_UDP_MAX_SOCKETS; ++index) {
        if (net.udp[index].used == 0) {
            memset(&net.udp[index], 0, sizeof(net.udp[index]));
            net.udp[index].used = 1;
            return &net.udp[index];
        }
    }

    return 0;
}

static int net_udp_port_in_use_except(uint16_t port,
                                     const struct net_udp_socket *self)
{
    for (uint32_t index = 0; index < NET_UDP_MAX_SOCKETS; ++index) {
        if (&net.udp[index] != self && net.udp[index].used != 0 &&
            net.udp[index].local_port == port) {
            return 1;
        }
    }

    return 0;
}

int net_udp_bind(struct net_udp_socket *socket, uint16_t port)
{
    if (socket == 0 || socket->used == 0 || port == 0) {
        return -1;
    }
    if (socket->local_port != 0) {
        return -1;
    }
    if (net_udp_port_in_use_except(port, socket) != 0) {
        return -1;
    }

    socket->local_port = port;
    return 0;
}

static uint16_t net_udp_ephemeral(struct net_udp_socket *socket)
{
    if (socket->local_port != 0) {
        return socket->local_port;
    }

    if (net.ephemeral < NET_EPHEMERAL_BASE ||
        net.ephemeral > NET_EPHEMERAL_MAX) {
        net.ephemeral = NET_EPHEMERAL_BASE;
    }

    for (uint32_t attempt = 0; attempt < 20000u; ++attempt) {
        uint16_t candidate = net.ephemeral++;

        if (net.ephemeral > NET_EPHEMERAL_MAX) {
            net.ephemeral = NET_EPHEMERAL_BASE;
        }
        if (net_udp_port_in_use_except(candidate, socket) == 0) {
            socket->local_port = candidate;
            return candidate;
        }
    }

    return 0;
}

int net_udp_sendto(struct net_udp_socket *socket, uint32_t ip, uint16_t port,
                   const void *data, uint32_t length)
{
    uint8_t segment[sizeof(struct net_udp_hdr) + NET_UDP_DGRAM_MAX];
    struct net_udp_hdr *header = (struct net_udp_hdr *)segment;
    uint32_t total;
    uint32_t src_ip;
    uint16_t checksum;

    if (socket == 0 || socket->used == 0 || port == 0 ||
        length > NET_UDP_DGRAM_MAX || (length != 0u && data == 0)) {
        return -1;
    }

    if (net_udp_ephemeral(socket) == 0) {
        return -1;
    }
    total = (uint32_t)sizeof(struct net_udp_hdr) + length;
    memset(segment, 0, sizeof(struct net_udp_hdr));
    header->src_port = net_htons(socket->local_port);
    header->dst_port = net_htons(port);
    header->length = net_htons((uint16_t)total);
    header->checksum = 0;
    if (length != 0u) {
        memcpy(segment + sizeof(struct net_udp_hdr), data, length);
    }

    src_ip = (ip == net.loopback_ip) ? net.loopback_ip : net.local_ip;
    checksum = net_l4_checksum(src_ip, ip, NET_IPPROTO_UDP, segment, total);
    if (checksum == 0u) {
        checksum = 0xFFFFu;
    }
    header->checksum = net_htons(checksum);

    if (net_ipv4_send(ip, NET_IPPROTO_UDP, segment, total) != 0) {
        return -1;
    }

    net.stats.udp_tx++;
    return (int)length;
}

static int net_udp_input(uint32_t src_ip, uint32_t dst_ip,
                         const uint8_t *segment, uint32_t length)
{
    const struct net_udp_hdr *header;
    struct net_udp_socket *socket = 0;
    struct net_udp_datagram *datagram;
    uint32_t total;
    uint32_t payload_length;

    if (length < sizeof(struct net_udp_hdr)) {
        net.stats.udp_dropped++;
        return -1;
    }

    header = (const struct net_udp_hdr *)segment;
    total = net_ntohs(header->length);
    if (total < sizeof(struct net_udp_hdr) || total > length) {
        net.stats.udp_dropped++;
        return -1;
    }

    if (header->checksum != 0u) {
        if (net_l4_checksum(src_ip, dst_ip, NET_IPPROTO_UDP, segment, total) !=
            0u) {
            net.stats.udp_dropped++;
            return -1;
        }
    }

    for (uint32_t index = 0; index < NET_UDP_MAX_SOCKETS; ++index) {
        if (net.udp[index].used != 0 &&
            net.udp[index].local_port == net_ntohs(header->dst_port)) {
            socket = &net.udp[index];
            break;
        }
    }
    if (socket == 0) {
        net.stats.udp_dropped++;
        return -1;
    }

    payload_length = total - sizeof(struct net_udp_hdr);
    if (payload_length > NET_UDP_DGRAM_MAX) {
        net.stats.udp_dropped++;
        return -1;
    }

    datagram = &socket->queue[socket->tail];
    datagram->src_ip = src_ip;
    datagram->src_port = net_ntohs(header->src_port);
    datagram->length = (uint16_t)payload_length;
    datagram->original_length = (uint16_t)payload_length;
    datagram->truncated = 0;
    if (payload_length != 0u) {
        memcpy(datagram->data, segment + sizeof(struct net_udp_hdr),
               payload_length);
    }
    socket->tail = (socket->tail + 1u) % NET_UDP_QUEUE_DEPTH;
    if (socket->count == NET_UDP_QUEUE_DEPTH) {
        socket->head = (socket->head + 1u) % NET_UDP_QUEUE_DEPTH;
        socket->dropped++;
        net.stats.udp_dropped++;
    } else {
        socket->count++;
    }
    net.stats.udp_rx++;

    return 0;
}

int net_udp_has_data(const struct net_udp_socket *socket)
{
    if (socket == 0 || socket->used == 0) {
        return 0;
    }

    return socket->count != 0u;
}

int net_udp_recvfrom(struct net_udp_socket *socket, void *buffer,
                     uint32_t capacity, uint32_t *from_ip,
                     uint16_t *from_port)
{
    struct net_udp_datagram *datagram;
    uint32_t copied;

    if (socket == 0 || socket->used == 0 || buffer == 0 || capacity == 0) {
        return -1;
    }
    if (socket->count == 0) {
        return NET_UDP_RECV_EMPTY;
    }

    datagram = &socket->queue[socket->head];
    copied = datagram->length;
    if (copied > capacity) {
        copied = capacity;
    }
    memcpy(buffer, datagram->data, copied);
    if (from_ip != 0) {
        *from_ip = datagram->src_ip;
    }
    if (from_port != 0) {
        *from_port = datagram->src_port;
    }

    socket->head = (socket->head + 1u) % NET_UDP_QUEUE_DEPTH;
    socket->count--;

    return (int)copied;
}

void net_udp_socket_free(struct net_udp_socket *socket)
{
    if (socket != 0) {
        memset(socket, 0, sizeof(*socket));
    }
}

struct net_tcp_socket *net_tcp_socket_alloc(void)
{
    for (uint32_t index = 0; index < NET_TCP_MAX_SOCKETS; ++index) {
        if (net.tcp[index].used == 0) {
            memset(&net.tcp[index], 0, sizeof(net.tcp[index]));
            net.tcp[index].used = 1;
            net.tcp[index].state = NET_TCP_CLOSED;
            net.tcp[index].rcv_wnd = NET_TCP_RX_MAX;
            net.tcp[index].snd_wnd = NET_TCP_RX_MAX;
            net.tcp[index].retx_rto = NET_TCP_RTO_INITIAL;
            return &net.tcp[index];
        }
    }

    return 0;
}

static uint32_t net_tcp_next_iss(void)
{
    net.tcp_iss += 0x00010001u;
    if (net.tcp_iss == 0u) {
        net.tcp_iss = 0x00010000u;
    }

    return net.tcp_iss;
}

static int net_tcp_port_in_use_except(uint16_t port,
                                     const struct net_tcp_socket *self)
{
    for (uint32_t index = 0; index < NET_TCP_MAX_SOCKETS; ++index) {
        if (&net.tcp[index] != self && net.tcp[index].used != 0 &&
            net.tcp[index].state != NET_TCP_CLOSED &&
            net.tcp[index].local_port == port) {
            return 1;
        }
    }

    return 0;
}

static uint16_t net_tcp_ephemeral(struct net_tcp_socket *socket)
{
    if (socket->local_port != 0) {
        return socket->local_port;
    }

    if (net.ephemeral < NET_EPHEMERAL_BASE ||
        net.ephemeral > NET_EPHEMERAL_MAX) {
        net.ephemeral = NET_EPHEMERAL_BASE;
    }

    for (uint32_t attempt = 0; attempt < 20000u; ++attempt) {
        uint16_t candidate = net.ephemeral++;

        if (net.ephemeral > NET_EPHEMERAL_MAX) {
            net.ephemeral = NET_EPHEMERAL_BASE;
        }
        if (net_tcp_port_in_use_except(candidate, socket) == 0) {
            socket->local_port = candidate;
            return candidate;
        }
    }

    return 0;
}

int net_tcp_listen(struct net_tcp_socket *socket, uint16_t port)
{
    if (socket == 0 || socket->used == 0 || port == 0) {
        return -1;
    }
    if (socket->state != NET_TCP_CLOSED) {
        return -1;
    }
    if (net_tcp_port_in_use_except(port, socket) != 0) {
        return -1;
    }

    socket->local_port = port;
    socket->state = NET_TCP_LISTEN;
    socket->pending_head = 0;

    return 0;
}

int net_tcp_connect(struct net_tcp_socket *socket, uint32_t ip, uint16_t port)
{
    if (socket == 0 || socket->used == 0 || port == 0 ||
        socket->state != NET_TCP_CLOSED) {
        return -1;
    }

    net_tcp_ephemeral(socket);
    socket->local_ip = (ip == net.loopback_ip) ? net.loopback_ip : net.local_ip;
    socket->remote_ip = ip;
    socket->remote_port = port;
    socket->iss = net_tcp_next_iss();
    socket->snd_nxt = socket->iss;
    socket->snd_una = socket->iss;
    socket->rcv_nxt = 0;
    socket->state = NET_TCP_SYN_SENT;

    if (net_tcp_emit_tracked(socket, NET_TCP_SYN, socket->iss, 0, 0, 0) != 0) {
        socket->state = NET_TCP_CLOSED;
        return -1;
    }

    return 0;
}

static int net_tcp_emit(struct net_tcp_socket *socket, uint8_t flags,
                        uint32_t seq, uint32_t ack, const uint8_t *data,
                        uint32_t length)
{
    uint8_t segment[sizeof(struct net_tcp_hdr) + NET_TCP_TX_MAX];
    struct net_tcp_hdr *header = (struct net_tcp_hdr *)segment;
    uint32_t total = (uint32_t)sizeof(struct net_tcp_hdr) + length;
    uint16_t window;
    uint16_t checksum;

    if (length > NET_TCP_TX_MAX) {
        return -1;
    }

    if (socket->rx_len >= NET_TCP_RX_MAX) {
        window = 0;
    } else {
        window = (uint16_t)(NET_TCP_RX_MAX - socket->rx_len);
    }
    socket->rcv_wnd = window;

    memset(segment, 0, sizeof(struct net_tcp_hdr));
    header->src_port = net_htons(socket->local_port);
    header->dst_port = net_htons(socket->remote_port);
    header->seq = net_htonl(seq);
    header->ack = net_htonl(ack);
    header->data_offset = 0x50u;
    header->flags = flags;
    header->window = net_htons(window);
    header->checksum = 0;
    if (length != 0u && data != 0) {
        memcpy(segment + sizeof(struct net_tcp_hdr), data, length);
    }

    checksum = net_l4_checksum(socket->local_ip, socket->remote_ip,
                               NET_IPPROTO_TCP, segment, total);
    if (checksum == 0u) {
        checksum = 0xFFFFu;
    }
    header->checksum = net_htons(checksum);

    if (net_ipv4_send(socket->remote_ip, NET_IPPROTO_TCP, segment, total) !=
        0) {
        return -1;
    }

    net.stats.tcp_tx++;
    return 0;
}

static uint32_t net_tcp_span(uint8_t flags, uint16_t length)
{
    uint32_t span = length;

    if ((flags & NET_TCP_SYN) != 0u) {
        span++;
    }
    if ((flags & NET_TCP_FIN) != 0u) {
        span++;
    }

    return span;
}

static void net_tcp_retx_clear(struct net_tcp_socket *socket)
{
    for (uint32_t index = 0; index < NET_TCP_RETX_MAX; ++index) {
        socket->retx[index].used = 0;
    }
    socket->retx_count = 0;
    socket->retx_bytes = 0;
    socket->retx_attempts = 0;
    socket->retx_rto = NET_TCP_RTO_INITIAL;
    socket->retx_deadline = 0;
}

static void net_tcp_retx_enqueue(struct net_tcp_socket *socket, uint8_t flags,
                                 uint32_t seq, uint32_t ack,
                                 const uint8_t *data, uint32_t length)
{
    struct net_tcp_retx *entry = 0;

    for (uint32_t index = 0; index < NET_TCP_RETX_MAX; ++index) {
        if (socket->retx[index].used != 0 &&
            socket->retx[index].seq == seq &&
            socket->retx[index].flags == flags) {
            return;
        }
    }

    for (uint32_t index = 0; index < NET_TCP_RETX_MAX; ++index) {
        if (socket->retx[index].used == 0) {
            entry = &socket->retx[index];
            break;
        }
    }
    if (entry == 0) {
        return;
    }

    entry->used = 1;
    entry->flags = flags;
    entry->seq = seq;
    entry->ack = ack;
    entry->length = (uint16_t)length;
    if (length != 0u && data != 0) {
        memcpy(entry->data, data, length);
    }
    socket->retx_count++;
    socket->retx_bytes += length;
    socket->retx_attempts = 0;
    socket->retx_rto = NET_TCP_RTO_INITIAL;
    socket->retx_deadline = irq_timer_ticks() + socket->retx_rto;
}

static void net_tcp_retx_ack(struct net_tcp_socket *socket, uint32_t ack)
{
    for (uint32_t index = 0; index < NET_TCP_RETX_MAX; ++index) {
        struct net_tcp_retx *entry = &socket->retx[index];

        if (entry->used == 0) {
            continue;
        }
        if ((int32_t)(ack - (entry->seq +
                             net_tcp_span(entry->flags, entry->length))) >= 0) {
            entry->used = 0;
            if (socket->retx_count != 0u) {
                socket->retx_count--;
            }
            if (socket->retx_bytes >= entry->length) {
                socket->retx_bytes -= entry->length;
            } else {
                socket->retx_bytes = 0;
            }
        }
    }

    if (socket->retx_count == 0u) {
        socket->retx_deadline = 0;
        socket->retx_attempts = 0;
        socket->retx_rto = NET_TCP_RTO_INITIAL;
    } else {
        socket->retx_attempts = 0;
        socket->retx_rto = NET_TCP_RTO_INITIAL;
        socket->retx_deadline = irq_timer_ticks() + socket->retx_rto;
    }
}

static int net_tcp_emit_tracked(struct net_tcp_socket *socket, uint8_t flags,
                                uint32_t seq, uint32_t ack,
                                const uint8_t *data, uint32_t length)
{
    if (net_tcp_emit(socket, flags, seq, ack, data, length) != 0) {
        return -1;
    }

    net_tcp_retx_enqueue(socket, flags, seq, ack, data, length);
    return 0;
}

static void net_tcp_enter_time_wait(struct net_tcp_socket *socket)
{
    socket->state = NET_TCP_TIME_WAIT;
    socket->time_wait_deadline = irq_timer_ticks() + NET_TCP_TIME_WAIT_TICKS;
    net_tcp_retx_clear(socket);
}

static void net_tcp_poll_retx(struct net_tcp_socket *socket)
{
    struct net_tcp_retx *oldest = 0;
    uint64_t now = irq_timer_ticks();

    if (socket->retx_count == 0u || now < socket->retx_deadline) {
        return;
    }

    for (uint32_t index = 0; index < NET_TCP_RETX_MAX; ++index) {
        struct net_tcp_retx *entry = &socket->retx[index];

        if (entry->used == 0) {
            continue;
        }
        if (oldest == 0 || (int32_t)(entry->seq - oldest->seq) < 0) {
            oldest = entry;
        }
    }
    if (oldest == 0) {
        socket->retx_count = 0;
        socket->retx_bytes = 0;
        socket->retx_deadline = 0;
        return;
    }

    socket->retx_attempts++;
    if (socket->retx_attempts > NET_TCP_RETX_ATTEMPTS_MAX) {
        socket->state = NET_TCP_CLOSED;
        socket->reset = 1;
        net_tcp_retx_clear(socket);
        return;
    }

    if (net_tcp_emit(socket, oldest->flags, oldest->seq, oldest->ack,
                     oldest->data, oldest->length) == 0) {
        net.stats.tcp_retransmits++;
    }

    if (socket->retx_rto < NET_TCP_RTO_MAX) {
        socket->retx_rto *= 2u;
        if (socket->retx_rto > NET_TCP_RTO_MAX) {
            socket->retx_rto = NET_TCP_RTO_MAX;
        }
    }
    socket->retx_deadline = now + socket->retx_rto;
}

static void net_tcp_poll_timers(void)
{
    uint64_t now = irq_timer_ticks();

    for (uint32_t index = 0; index < NET_TCP_MAX_SOCKETS; ++index) {
        struct net_tcp_socket *socket = &net.tcp[index];

        if (socket->used == 0) {
            continue;
        }

        if (socket->state == NET_TCP_TIME_WAIT &&
            now >= socket->time_wait_deadline) {
            memset(socket, 0, sizeof(*socket));
            continue;
        }

        if (socket->close_deadline != 0u && now >= socket->close_deadline &&
            (socket->state == NET_TCP_FIN_WAIT_2 ||
             socket->state == NET_TCP_CLOSING ||
             socket->state == NET_TCP_LAST_ACK)) {
            socket->state = NET_TCP_CLOSED;
            socket->close_deadline = 0;
            net_tcp_retx_clear(socket);
        }

        net_tcp_poll_retx(socket);
    }
}

static struct net_tcp_socket *net_tcp_find(uint32_t src_ip, uint32_t dst_ip,
                                           uint16_t src_port, uint16_t dst_port,
                                           struct net_tcp_socket **listener_out)
{
    struct net_tcp_socket *listener = 0;

    if (listener_out != 0) {
        *listener_out = 0;
    }

    for (uint32_t index = 0; index < NET_TCP_MAX_SOCKETS; ++index) {
        struct net_tcp_socket *socket = &net.tcp[index];

        if (socket->used == 0) {
            continue;
        }
        if (socket->state == NET_TCP_LISTEN) {
            if (socket->local_port == dst_port) {
                listener = socket;
            }
            continue;
        }
        if (socket->state == NET_TCP_CLOSED) {
            continue;
        }
        if (socket->local_port == dst_port &&
            socket->remote_port == src_port &&
            socket->remote_ip == src_ip &&
            (socket->local_ip == dst_ip || socket->local_ip == 0u)) {
            return socket;
        }
    }

    if (listener_out != 0) {
        *listener_out = listener;
    }

    return 0;
}

static struct net_tcp_socket *net_tcp_create_child(
    struct net_tcp_socket *listener, uint32_t src_ip, uint32_t dst_ip,
    uint16_t src_port, uint16_t dst_port, uint32_t seq)
{
    struct net_tcp_socket *child = net_tcp_socket_alloc();

    if (child == 0) {
        return 0;
    }

    child->local_ip = dst_ip;
    child->remote_ip = src_ip;
    child->local_port = dst_port;
    child->remote_port = src_port;
    child->irs = seq;
    child->rcv_nxt = seq + 1u;
    child->iss = net_tcp_next_iss();
    child->snd_nxt = child->iss;
    child->snd_una = child->iss;
    child->state = NET_TCP_SYN_RECEIVED;
    child->pending_next = listener->pending_head;
    listener->pending_head = child;

    return child;
}

static int net_tcp_rst_acceptable(const struct net_tcp_socket *socket,
                                 uint8_t flags, uint32_t seq, uint32_t ack)
{
    if (socket->state == NET_TCP_SYN_SENT) {
        return ((flags & NET_TCP_ACK) != 0u) && ack == socket->iss + 1u;
    }

    if (socket->rcv_wnd == 0u) {
        return seq == socket->rcv_nxt;
    }

    return (int32_t)(seq - socket->rcv_nxt) >= 0 &&
           (uint32_t)(seq - socket->rcv_nxt) < socket->rcv_wnd;
}

static int net_tcp_input(uint32_t src_ip, uint32_t dst_ip,
                         const uint8_t *segment, uint32_t length)
{
    const struct net_tcp_hdr *header;
    struct net_tcp_socket *socket;
    struct net_tcp_socket *listener = 0;
    uint32_t header_length;
    uint32_t seq;
    uint32_t ack;
    uint32_t payload_length;
    uint16_t src_port;
    uint16_t dst_port;
    uint8_t flags;

    if (length < sizeof(struct net_tcp_hdr)) {
        net.stats.tcp_errors++;
        return -1;
    }

    header = (const struct net_tcp_hdr *)segment;
    header_length = (uint32_t)(header->data_offset >> 4) * 4u;
    if (header_length < sizeof(struct net_tcp_hdr) ||
        header_length > length) {
        net.stats.tcp_errors++;
        return -1;
    }

    if (net_l4_checksum(src_ip, dst_ip, NET_IPPROTO_TCP, segment, length) !=
        0u) {
        net.stats.tcp_errors++;
        return -1;
    }

    flags = header->flags;
    seq = net_ntohl(header->seq);
    ack = net_ntohl(header->ack);
    src_port = net_ntohs(header->src_port);
    dst_port = net_ntohs(header->dst_port);
    payload_length = length - header_length;
    net.stats.tcp_rx++;

    socket = net_tcp_find(src_ip, dst_ip, src_port, dst_port, &listener);

    if (socket == 0 && listener != 0 && (flags & NET_TCP_SYN) != 0 &&
        (flags & NET_TCP_ACK) == 0) {
        socket = net_tcp_create_child(listener, src_ip, dst_ip, src_port,
                                      dst_port, seq);
        if (socket == 0) {
            return -1;
        }
        net_tcp_emit_tracked(socket, NET_TCP_SYN | NET_TCP_ACK, socket->iss,
                             socket->rcv_nxt, 0, 0);
        return 0;
    }

    if (socket == 0) {
        return -1;
    }

    socket->snd_wnd = net_ntohs(header->window);

    if ((flags & NET_TCP_RST) != 0) {
        if (socket->state == NET_TCP_CLOSED) {
            return 0;
        }
        if (net_tcp_rst_acceptable(socket, flags, seq, ack) == 0) {
            return 0;
        }
        socket->reset = 1;
        socket->state = NET_TCP_CLOSED;
        net_tcp_retx_clear(socket);
        return 0;
    }

    if ((flags & NET_TCP_SYN) != 0) {
        if ((flags & NET_TCP_ACK) != 0) {
            if (socket->state != NET_TCP_SYN_SENT) {
                return 0;
            }
            if (ack != socket->iss + 1u) {
                return 0;
            }
            socket->irs = seq;
            socket->rcv_nxt = seq + 1u;
            socket->snd_una = ack;
            socket->snd_nxt = ack;
            socket->state = NET_TCP_ESTABLISHED;
            net_tcp_retx_ack(socket, ack);
            net.stats.tcp_handshakes++;
            net_tcp_emit(socket, NET_TCP_ACK, socket->snd_nxt, socket->rcv_nxt,
                         0, 0);
            return 0;
        }

        if (socket->state == NET_TCP_SYN_RECEIVED) {
            net_tcp_emit(socket, NET_TCP_SYN | NET_TCP_ACK, socket->iss,
                         socket->rcv_nxt, 0, 0);
        }
        return 0;
    }

    if ((flags & NET_TCP_ACK) == 0) {
        return 0;
    }

    if (socket->state == NET_TCP_SYN_RECEIVED) {
        if (ack != socket->iss + 1u) {
            return 0;
        }
        socket->snd_una = ack;
        socket->snd_nxt = ack;
        socket->state = NET_TCP_ESTABLISHED;
        net_tcp_retx_ack(socket, ack);
        net.stats.tcp_handshakes++;
    } else if (socket->state == NET_TCP_SYN_SENT) {
        return 0;
    } else if (socket->state != NET_TCP_CLOSED) {
        if ((int32_t)(ack - socket->snd_una) < 0) {
            return 0;
        }
        if ((int32_t)(ack - socket->snd_nxt) > 0) {
            return 0;
        }
        if ((int32_t)(ack - socket->snd_una) > 0) {
            socket->snd_una = ack;
            net_tcp_retx_ack(socket, ack);
        }

        if (socket->state == NET_TCP_FIN_WAIT_1 &&
            socket->snd_una == socket->snd_nxt) {
            if (socket->peer_closed != 0) {
                net_tcp_enter_time_wait(socket);
            } else {
                socket->state = NET_TCP_FIN_WAIT_2;
                socket->close_deadline =
                    irq_timer_ticks() + NET_TCP_CLOSE_TICKS;
            }
        } else if (socket->state == NET_TCP_CLOSING &&
                   socket->snd_una == socket->snd_nxt) {
            net_tcp_enter_time_wait(socket);
        } else if (socket->state == NET_TCP_LAST_ACK &&
                   socket->snd_una == socket->snd_nxt) {
            socket->state = NET_TCP_CLOSED;
            socket->close_deadline = 0;
            net_tcp_retx_clear(socket);
        }
    }

    if (socket->state == NET_TCP_CLOSED) {
        uint32_t response_ack = seq + payload_length;

        if ((flags & NET_TCP_FIN) != 0u) {
            response_ack++;
        }
        net_tcp_emit(socket, NET_TCP_RST | NET_TCP_ACK, ack, response_ack,
                     0, 0);
        return 0;
    }

    if (socket->state == NET_TCP_TIME_WAIT) {
        net_tcp_emit(socket, NET_TCP_ACK, socket->snd_nxt, socket->rcv_nxt,
                     0, 0);
        return 0;
    }

    if (payload_length != 0u) {
        if (seq == socket->rcv_nxt) {
            uint32_t space = NET_TCP_RX_MAX - socket->rx_len;
            uint32_t copied = payload_length;

            if (copied > space) {
                copied = space;
            }
            memcpy(socket->rx + socket->rx_len,
                   segment + header_length, copied);
            socket->rx_len += copied;
            socket->rcv_nxt += copied;
            net.stats.tcp_rx_bytes += copied;
            net_tcp_emit(socket, NET_TCP_ACK, socket->snd_nxt,
                         socket->rcv_nxt, 0, 0);
        } else {
            net_tcp_emit(socket, NET_TCP_ACK, socket->snd_nxt,
                         socket->rcv_nxt, 0, 0);
        }
    }

    if ((flags & NET_TCP_FIN) != 0) {
        if (seq + payload_length == socket->rcv_nxt) {
            socket->rcv_nxt++;
            socket->peer_closed = 1;
            net_tcp_emit(socket, NET_TCP_ACK, socket->snd_nxt,
                         socket->rcv_nxt, 0, 0);

            if (socket->state == NET_TCP_ESTABLISHED) {
                socket->state = NET_TCP_CLOSE_WAIT;
            } else if (socket->state == NET_TCP_FIN_WAIT_1) {
                if (socket->snd_una == socket->snd_nxt) {
                    net_tcp_enter_time_wait(socket);
                } else {
                    socket->state = NET_TCP_CLOSING;
                    socket->close_deadline =
                        irq_timer_ticks() + NET_TCP_CLOSE_TICKS;
                }
            } else if (socket->state == NET_TCP_FIN_WAIT_2) {
                net_tcp_enter_time_wait(socket);
            }
        } else {
            net_tcp_emit(socket, NET_TCP_ACK, socket->snd_nxt,
                         socket->rcv_nxt, 0, 0);
        }
    }

    return 0;
}

int net_tcp_send(struct net_tcp_socket *socket, const void *data,
                 uint32_t length)
{
    uint32_t seq;

    if (socket == 0 || socket->used == 0 || (length != 0u && data == 0)) {
        return -1;
    }
    if (socket->state != NET_TCP_ESTABLISHED &&
        socket->state != NET_TCP_CLOSE_WAIT) {
        return -1;
    }
    if (length > NET_TCP_TX_MAX) {
        return -1;
    }
    if (length == 0u) {
        return 0;
    }

    {
        uint32_t in_flight = socket->snd_nxt - socket->snd_una;

        if (socket->snd_wnd == 0u || in_flight >= socket->snd_wnd ||
            length > (uint32_t)socket->snd_wnd - in_flight) {
            return -1;
        }
    }

    seq = socket->snd_nxt;
    if (net_tcp_emit_tracked(socket, NET_TCP_PSH | NET_TCP_ACK, seq,
                             socket->rcv_nxt, (const uint8_t *)data,
                             length) != 0) {
        return -1;
    }

    socket->snd_nxt += length;
    net.stats.tcp_tx_bytes += length;

    return (int)length;
}

int net_tcp_recv(struct net_tcp_socket *socket, void *buffer, uint32_t capacity)
{
    uint32_t copied;
    uint16_t previous_wnd;

    if (socket == 0 || socket->used == 0 || buffer == 0 || capacity == 0) {
        return -1;
    }
    if (socket->reset != 0) {
        return -1;
    }
    if (socket->rx_len == 0) {
        return 0;
    }

    copied = socket->rx_len;
    if (copied > capacity) {
        copied = capacity;
    }
    memcpy(buffer, socket->rx, copied);
    if (copied < socket->rx_len) {
        memmove(socket->rx, socket->rx + copied, socket->rx_len - copied);
    }
    socket->rx_len -= copied;
    previous_wnd = socket->rcv_wnd;
    socket->rcv_wnd = (uint16_t)(NET_TCP_RX_MAX - socket->rx_len);

    if (socket->rcv_wnd > previous_wnd &&
        (socket->state == NET_TCP_ESTABLISHED ||
         socket->state == NET_TCP_CLOSE_WAIT ||
         socket->state == NET_TCP_FIN_WAIT_1 ||
         socket->state == NET_TCP_FIN_WAIT_2)) {
        net_tcp_emit(socket, NET_TCP_ACK, socket->snd_nxt, socket->rcv_nxt,
                     0, 0);
    }

    return (int)copied;
}

int net_tcp_peer_closed(const struct net_tcp_socket *socket)
{
    if (socket == 0 || socket->used == 0) {
        return 0;
    }

    return socket->peer_closed != 0;
}

struct net_tcp_socket *net_tcp_accept(struct net_tcp_socket *listener)
{
    struct net_tcp_socket *child;

    if (listener == 0 || listener->used == 0 ||
        listener->state != NET_TCP_LISTEN) {
        return 0;
    }

    while ((child = listener->pending_head) != 0) {
        if (child->used == 0 || child->reset != 0 ||
            child->state == NET_TCP_CLOSED) {
            listener->pending_head = child->pending_next;
            child->pending_next = 0;
            if (child->used != 0) {
                net_tcp_socket_free(child);
            }
            continue;
        }
        if (child->state != NET_TCP_ESTABLISHED) {
            return 0;
        }

        listener->pending_head = child->pending_next;
        child->pending_next = 0;
        return child;
    }

    return 0;
}

int net_tcp_close(struct net_tcp_socket *socket)
{
    if (socket == 0 || socket->used == 0) {
        return -1;
    }

    switch (socket->state) {
    case NET_TCP_CLOSED:
        return 0;
    case NET_TCP_LISTEN:
        while (socket->pending_head != 0) {
            struct net_tcp_socket *child = socket->pending_head;

            socket->pending_head = child->pending_next;
            child->pending_next = 0;
            net_tcp_socket_free(child);
        }
        socket->state = NET_TCP_CLOSED;
        return 0;
    case NET_TCP_SYN_SENT:
        socket->state = NET_TCP_CLOSED;
        net_tcp_retx_clear(socket);
        return 0;
    case NET_TCP_SYN_RECEIVED:
        net_tcp_emit(socket, NET_TCP_RST | NET_TCP_ACK, socket->snd_nxt,
                     socket->rcv_nxt, 0, 0);
        socket->state = NET_TCP_CLOSED;
        net_tcp_retx_clear(socket);
        return 0;
    case NET_TCP_ESTABLISHED:
        if (net_tcp_emit_tracked(socket, NET_TCP_FIN | NET_TCP_ACK,
                                 socket->snd_nxt, socket->rcv_nxt,
                                 0, 0) != 0) {
            return -1;
        }
        socket->snd_nxt++;
        socket->state = NET_TCP_FIN_WAIT_1;
        return 0;
    case NET_TCP_CLOSE_WAIT:
        if (net_tcp_emit_tracked(socket, NET_TCP_FIN | NET_TCP_ACK,
                                 socket->snd_nxt, socket->rcv_nxt,
                                 0, 0) != 0) {
            return -1;
        }
        socket->snd_nxt++;
        socket->state = NET_TCP_LAST_ACK;
        socket->close_deadline = irq_timer_ticks() + NET_TCP_CLOSE_TICKS;
        return 0;
    case NET_TCP_FIN_WAIT_1:
        return 0;
    case NET_TCP_FIN_WAIT_2:
    case NET_TCP_CLOSING:
    case NET_TCP_LAST_ACK:
        socket->close_deadline = irq_timer_ticks() + NET_TCP_CLOSE_TICKS;
        return 0;
    case NET_TCP_TIME_WAIT:
        socket->state = NET_TCP_CLOSED;
        net_tcp_retx_clear(socket);
        return 0;
    default:
        socket->state = NET_TCP_CLOSED;
        net_tcp_retx_clear(socket);
        return 0;
    }
}

enum net_tcp_state net_tcp_state(const struct net_tcp_socket *socket)
{
    if (socket == 0) {
        return NET_TCP_CLOSED;
    }

    return socket->state;
}

static void net_tcp_unlink_pending(struct net_tcp_socket *socket)
{
    for (uint32_t index = 0; index < NET_TCP_MAX_SOCKETS; ++index) {
        struct net_tcp_socket *owner = &net.tcp[index];
        struct net_tcp_socket *previous = 0;
        struct net_tcp_socket *current = owner->pending_head;

        while (current != 0) {
            if (current == socket) {
                if (previous != 0) {
                    previous->pending_next = current->pending_next;
                } else {
                    owner->pending_head = current->pending_next;
                }
                break;
            }
            previous = current;
            current = current->pending_next;
        }
    }
}

void net_tcp_socket_free(struct net_tcp_socket *socket)
{
    if (socket == 0) {
        return;
    }

    while (socket->pending_head != 0) {
        struct net_tcp_socket *child = socket->pending_head;

        socket->pending_head = child->pending_next;
        child->pending_next = 0;
        net_tcp_socket_free(child);
    }

    net_tcp_unlink_pending(socket);
    memset(socket, 0, sizeof(*socket));
}

int net_init(void)
{
    memset(&net, 0, sizeof(net));
    net.local_ip = net_ipv4_addr(10, 0, 2, 15);
    net.gateway_ip = net_ipv4_addr(10, 0, 2, 2);
    net.netmask = net_ipv4_addr(255, 255, 255, 0);
    net.loopback_ip = net_ipv4_addr(127, 0, 0, 1);
    net.tcp_iss = 0x00010000u;
    net.ephemeral = NET_EPHEMERAL_BASE;
    net.link_up = (virtio_net_ready() != 0) ? 1 : 0;

    if (net.link_up != 0) {
        virtio_net_mac(net.mac);
    } else {
        static const uint8_t fallback_mac[NET_MAC_LEN] = {
            0x02, 0x00, 0x00, 0x52, 0x42, 0x4F
        };
        memcpy(net.mac, fallback_mac, NET_MAC_LEN);
    }

    net.ready = 1;

    serial_puts("RBOS_L5_NET_INIT_OK LINK=");
    serial_write_hex(net.link_up ? 1u : 0u);
    net_serial_ip(" IP=", net.local_ip);
    net_serial_ip(" GW=", net.gateway_ip);
    serial_puts(" MAC=");
    for (uint32_t index = 0; index < NET_MAC_LEN; ++index) {
        static const char digits[] = "0123456789abcdef";

        if (index != 0u) {
            serial_putc(':');
        }
        serial_putc(digits[(net.mac[index] >> 4) & 0xFu]);
        serial_putc(digits[net.mac[index] & 0xFu]);
    }
    serial_puts("\n");

    return 0;
}
