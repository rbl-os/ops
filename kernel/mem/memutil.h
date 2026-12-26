#ifndef RBOS_MEM_MEMUTIL_H
#define RBOS_MEM_MEMUTIL_H

#include <stddef.h>

void *memset(void *dst, int value, size_t count);
void *memcpy(void *dst, const void *src, size_t count);
void *memmove(void *dst, const void *src, size_t count);
int memcmp(const void *left, const void *right, size_t count);

#endif
