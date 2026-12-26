#ifndef RBOS_SCHED_CHASE_LEV_H
#define RBOS_SCHED_CHASE_LEV_H

#include <stdint.h>
#include <stddef.h>

#define CL_DEFAULT_CAPACITY 32

struct cl_array {
    uint64_t size;
    void *data[];
};

struct cl_deque {
    uint64_t top;
    uint64_t bottom;
    struct cl_array *array;
    uint64_t push_ops;
    uint64_t pop_ops;
    uint64_t steal_ops;
    uint64_t steal_success;
};

int cl_init(struct cl_deque *deque, uint64_t capacity);
int cl_push(struct cl_deque *deque, void *item);
void *cl_pop(struct cl_deque *deque);
void *cl_steal(struct cl_deque *deque);
uint64_t cl_size(struct cl_deque *deque);
int cl_empty(struct cl_deque *deque);

#endif
