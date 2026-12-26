#include "memutil.h"

void *memset(void *dst, int value, size_t count)
{
    unsigned char *out = (unsigned char *)dst;

    for (size_t index = 0; index < count; ++index) {
        out[index] = (unsigned char)value;
    }

    return dst;
}

void *memcpy(void *dst, const void *src, size_t count)
{
    unsigned char *out = (unsigned char *)dst;
    const unsigned char *in = (const unsigned char *)src;

    for (size_t index = 0; index < count; ++index) {
        out[index] = in[index];
    }

    return dst;
}

void *memmove(void *dst, const void *src, size_t count)
{
    unsigned char *out = (unsigned char *)dst;
    const unsigned char *in = (const unsigned char *)src;

    if (out < in) {
        for (size_t index = 0; index < count; ++index) {
            out[index] = in[index];
        }
    } else if (out > in) {
        for (size_t index = count; index > 0; --index) {
            out[index - 1] = in[index - 1];
        }
    }

    return dst;
}

int memcmp(const void *left, const void *right, size_t count)
{
    const unsigned char *a = (const unsigned char *)left;
    const unsigned char *b = (const unsigned char *)right;

    for (size_t index = 0; index < count; ++index) {
        if (a[index] != b[index]) {
            return (int)a[index] - (int)b[index];
        }
    }

    return 0;
}
