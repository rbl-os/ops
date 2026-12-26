#ifndef RBOS_MEM_UACCESS_H
#define RBOS_MEM_UACCESS_H

#include <stddef.h>
#include <stdint.h>

struct uaccess_stats {
    uint64_t copy_from;
    uint64_t copy_to;
    uint64_t rejected;
    uint64_t smap_probes;
};

int uaccess_init(void);
int uaccess_smap_supported(void);
int uaccess_smap_enabled(void);
int uaccess_smap_enable(void);
int uaccess_smap_disable(void);
int uaccess_smap_verify(void);
uint64_t uaccess_user_enter(void);
void uaccess_user_leave(uint64_t flags);
int copy_from_user(void *dst, const void *user_src, size_t length);
int copy_to_user(void *user_dst, const void *src, size_t length);
int uaccess_probe_recover(uint64_t *frame, uint64_t addr, uint64_t error_code);
const struct uaccess_stats *uaccess_get_stats(void);
int uaccess_selftest(void);

#endif
