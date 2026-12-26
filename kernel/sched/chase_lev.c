#include "chase_lev.h"
#include "heap.h"

static struct cl_array *cl_array_alloc(uint64_t capacity)
{
    if (capacity < 2) {
        capacity = 2;
    }

    size_t bytes = sizeof(struct cl_array) + (size_t)capacity * sizeof(void *);
    struct cl_array *array = (struct cl_array *)kmalloc(bytes);

    if (array == 0) {
        return 0;
    }

    array->size = capacity;
    for (uint64_t index = 0; index < capacity; ++index) {
        array->data[index] = 0;
    }

    return array;
}

int cl_init(struct cl_deque *deque, uint64_t capacity)
{
    if (deque == 0) {
        return -1;
    }
    if (capacity < CL_DEFAULT_CAPACITY) {
        capacity = CL_DEFAULT_CAPACITY;
    }

    deque->top = 0;
    deque->bottom = 0;
    deque->push_ops = 0;
    deque->pop_ops = 0;
    deque->steal_ops = 0;
    deque->steal_success = 0;
    deque->array = cl_array_alloc(capacity);

    if (deque->array == 0) {
        return -1;
    }

    return 0;
}

static struct cl_array *cl_grow(struct cl_array *array,
                                uint64_t bottom,
                                uint64_t top)
{
    uint64_t new_capacity = array->size * 2;
    struct cl_array *grown = cl_array_alloc(new_capacity);

    if (grown == 0) {
        return 0;
    }

    for (uint64_t index = top; index < bottom; ++index) {
        grown->data[index % grown->size] = array->data[index % array->size];
    }

    return grown;
}

int cl_push(struct cl_deque *deque, void *item)
{
    if (deque == 0 || deque->array == 0) {
        return -1;
    }

    uint64_t bottom = __atomic_load_n(&deque->bottom, __ATOMIC_RELAXED);
    uint64_t top = __atomic_load_n(&deque->top, __ATOMIC_ACQUIRE);
    struct cl_array *array = __atomic_load_n(&deque->array, __ATOMIC_ACQUIRE);

    if (bottom - top > array->size - 1) {
        struct cl_array *grown = cl_grow(array, bottom, top);

        if (grown == 0) {
            return -1;
        }

        array = grown;
        __atomic_store_n(&deque->array, array, __ATOMIC_RELEASE);
    }

    array->data[bottom % array->size] = item;
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    __atomic_store_n(&deque->bottom, bottom + 1, __ATOMIC_RELAXED);
    deque->push_ops++;

    return 0;
}

void *cl_pop(struct cl_deque *deque)
{
    if (deque == 0 || deque->array == 0) {
        return 0;
    }

    uint64_t bottom = __atomic_load_n(&deque->bottom, __ATOMIC_RELAXED);

    if (bottom == 0) {
        return 0;
    }

    bottom--;
    __atomic_store_n(&deque->bottom, bottom, __ATOMIC_RELAXED);
    __atomic_thread_fence(__ATOMIC_SEQ_CST);

    uint64_t top = __atomic_load_n(&deque->top, __ATOMIC_ACQUIRE);
    struct cl_array *array = __atomic_load_n(&deque->array, __ATOMIC_ACQUIRE);

    if (top > bottom) {
        __atomic_store_n(&deque->bottom, top, __ATOMIC_RELAXED);
        return 0;
    }

    void *item = array->data[bottom % array->size];

    if (top == bottom) {
        if (__atomic_compare_exchange_n(&deque->top, &top, top + 1, 0,
                                        __ATOMIC_SEQ_CST,
                                        __ATOMIC_RELAXED) == 0) {
            item = 0;
        }

        __atomic_store_n(&deque->bottom, top + 1, __ATOMIC_RELAXED);
    }

    deque->pop_ops++;
    return item;
}

void *cl_steal(struct cl_deque *deque)
{
    if (deque == 0 || deque->array == 0) {
        return 0;
    }

    uint64_t top = __atomic_load_n(&deque->top, __ATOMIC_ACQUIRE);
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    uint64_t bottom = __atomic_load_n(&deque->bottom, __ATOMIC_ACQUIRE);

    deque->steal_ops++;

    if (top >= bottom) {
        return 0;
    }

    struct cl_array *array = __atomic_load_n(&deque->array, __ATOMIC_ACQUIRE);
    void *item = array->data[top % array->size];

    if (__atomic_compare_exchange_n(&deque->top, &top, top + 1, 0,
                                    __ATOMIC_SEQ_CST,
                                    __ATOMIC_RELAXED) == 0) {
        return 0;
    }

    deque->steal_success++;
    return item;
}

uint64_t cl_size(struct cl_deque *deque)
{
    if (deque == 0) {
        return 0;
    }

    uint64_t bottom = __atomic_load_n(&deque->bottom, __ATOMIC_ACQUIRE);
    uint64_t top = __atomic_load_n(&deque->top, __ATOMIC_ACQUIRE);

    if (bottom <= top) {
        return 0;
    }

    return bottom - top;
}

int cl_empty(struct cl_deque *deque)
{
    return cl_size(deque) == 0;
}
