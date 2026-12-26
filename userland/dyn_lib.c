#include <stdint.h>

volatile uint64_t lib_data = 0x1122334455667788ULL;
static volatile uint64_t lib_internal = 0xC0FFEE123456789AULL;
volatile uint64_t *lib_ptr = (volatile uint64_t *)&lib_internal;

__attribute__((visibility("default"))) int dl_greet(uint64_t value)
{
    return (int)(value ^ lib_data ^ *lib_ptr);
}
