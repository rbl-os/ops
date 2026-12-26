#ifndef RBOS_NET_NET_H
#define RBOS_NET_NET_H

#include <stdint.h>
#include <stddef.h>

#define NET_MAC_LEN 6
#define NET_IPV4_LEN 4
#define NET_MTU 1500
#define NET_FRAME_MAX 1514
#define NET_ARP_ENTRIES 8

#define NET_IPPROTO_ICMP 1u
#define NET_IPPROTO_TCP 6u
#define NET_IPPROTO_UDP 17u

#define NET_ICMP_DATA_MAX 256
#define NET_ICMP_ECHO_REPLY 0u
#define NET_ICMP_ECHO_REQUEST 8u

#define NET_UDP_MAX_SOCKETS 4
#define NET_UDP_DGRAM_MAX (NET_MTU - 20u - 8u)
#define NET_UDP_QUEUE_DEPTH 4
#define NET_UDP_RECV_EMPTY (-2)

#define NET_TCP_MAX_SOCKETS 8
#define NET_TCP_RX_MAX 1024
#define NET_TCP_TX_MAX 1024
#define NET_TCP_RETX_MAX 8

enum net_tcp_state {
    NET_TCP_CLOSED = 0,
    NET_TCP_LISTEN,
    NET_TCP_SYN_SENT,
    NET_TCP_SYN_RECEIVED,
    NET_TCP_ESTABLISHED,
    NET_TCP_FIN_WAIT_1,
    NET_TCP_FIN_WAIT_2,
    NET_TCP_CLOSE_WAIT,
    NET_TCP_CLOSING,
    NET_TCP_LAST_ACK,
    NET_TCP_TIME_WAIT
};

struct net_udp_datagram {
    uint32_t src_ip;
    uint16_t src_port;
    uint16_t length;
    uint16_t original_length;
    uint8_t truncated;
    uint8_t data[NET_UDP_DGRAM_MAX];
};

struct net_udp_socket {
    int used;
    uint16_t local_port;
    struct net_udp_datagram queue[NET_UDP_QUEUE_DEPTH];
    uint32_t head;
    uint32_t tail;
    uint32_t count;
    uint32_t dropped;
};

struct net_tcp_retx {
    uint8_t used;
    uint8_t flags;
    uint16_t length;
    uint32_t seq;
    uint32_t ack;
    uint8_t data[NET_TCP_TX_MAX];
};

struct net_tcp_socket {
    int used;
    enum net_tcp_state state;
    uint32_t local_ip;
    uint32_t remote_ip;
    uint16_t local_port;
    uint16_t remote_port;
    uint32_t iss;
    uint32_t irs;
    uint32_t snd_nxt;
    uint32_t snd_una;
    uint32_t rcv_nxt;
    uint16_t snd_wnd;
    uint16_t rcv_wnd;
    uint8_t rx[NET_TCP_RX_MAX];
    uint32_t rx_len;
    int peer_closed;
    int reset;
    struct net_tcp_socket *pending_next;
    struct net_tcp_socket *pending_head;
    struct net_tcp_retx retx[NET_TCP_RETX_MAX];
    uint32_t retx_count;
    uint32_t retx_bytes;
    uint32_t retx_attempts;
    uint32_t retx_rto;
    uint64_t retx_deadline;
    uint64_t time_wait_deadline;
    uint64_t close_deadline;
};

struct net_stats {
    uint64_t arp_tx;
    uint64_t arp_rx;
    uint64_t arp_errors;
    uint64_t ip_tx;
    uint64_t ip_rx;
    uint64_t ip_checksum_errors;
    uint64_t ip_malformed;
    uint64_t ip_frag_dropped;
    uint64_t ip_foreign_dropped;
    uint64_t icmp_tx;
    uint64_t icmp_rx;
    uint64_t icmp_errors;
    uint64_t udp_tx;
    uint64_t udp_rx;
    uint64_t udp_dropped;
    uint64_t tcp_tx;
    uint64_t tcp_rx;
    uint64_t tcp_errors;
    uint64_t tcp_retransmits;
    uint64_t tcp_handshakes;
    uint64_t tcp_tx_bytes;
    uint64_t tcp_rx_bytes;
    uint64_t arp_evictions;
    uint64_t loopback_tx;
    uint64_t loopback_rx;
    uint64_t ip_arp_deferred;
    uint64_t ip_arp_flushed;
    uint64_t ip_arp_dropped;
};

int net_init(void);
int net_selftest(void);
void net_poll(void);
int net_link_up(void);
const uint8_t *net_mac(void);
uint32_t net_local_ip(void);
uint32_t net_gateway_ip(void);

uint32_t net_ipv4_addr(uint8_t a, uint8_t b, uint8_t c, uint8_t d);
void net_ipv4_format(uint32_t ip, char out[16]);

int net_arp_add(uint32_t ip, const uint8_t mac[NET_MAC_LEN]);
int net_arp_lookup(uint32_t ip, uint8_t mac[NET_MAC_LEN]);
int net_arp_request(uint32_t ip);
uint32_t net_arp_pending_count(void);
void net_arp_pending_expire(uint64_t now);

int net_input_frame(const uint8_t *frame, uint32_t length);

int net_icmp_send_echo(uint32_t ip, uint16_t id, uint16_t seq,
                       const void *data, uint32_t length);

struct net_udp_socket *net_udp_socket_alloc(void);
int net_udp_bind(struct net_udp_socket *socket, uint16_t port);
int net_udp_sendto(struct net_udp_socket *socket, uint32_t ip, uint16_t port,
                   const void *data, uint32_t length);
int net_udp_recvfrom(struct net_udp_socket *socket, void *buffer,
                     uint32_t capacity, uint32_t *from_ip,
                     uint16_t *from_port);
int net_udp_has_data(const struct net_udp_socket *socket);
void net_udp_socket_free(struct net_udp_socket *socket);

struct net_tcp_socket *net_tcp_socket_alloc(void);
int net_tcp_listen(struct net_tcp_socket *socket, uint16_t port);
int net_tcp_connect(struct net_tcp_socket *socket, uint32_t ip, uint16_t port);
struct net_tcp_socket *net_tcp_accept(struct net_tcp_socket *listener);
int net_tcp_send(struct net_tcp_socket *socket, const void *data,
                 uint32_t length);
int net_tcp_recv(struct net_tcp_socket *socket, void *buffer,
                 uint32_t capacity);
int net_tcp_peer_closed(const struct net_tcp_socket *socket);
int net_tcp_close(struct net_tcp_socket *socket);
enum net_tcp_state net_tcp_state(const struct net_tcp_socket *socket);
void net_tcp_socket_free(struct net_tcp_socket *socket);

const struct net_stats *net_get_stats(void);

#endif
