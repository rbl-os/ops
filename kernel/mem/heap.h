#ifndef RBOS_MEM_HEAP_H
#define RBOS_MEM_HEAP_H

#include <stddef.h>

int heap_init(size_t bytes);
void *kmalloc(size_t size);
void *kmalloc_aligned(size_t size, size_t alignment);
void *kzalloc(size_t size);
void kfree(void *memory);
int heap_pointer_valid(const void *memory, size_t minimum_size);
int heap_pointer_valid_exact(const void *memory, size_t expected_size);
size_t heap_free_space(void);
size_t heap_used_bytes(void);
size_t heap_peak_bytes(void);
void heap_test_fail_after(size_t successful_allocations);
void heap_test_fail_clear(void);

#endif
