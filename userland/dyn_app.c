#include <stdint.h>

extern volatile uint64_t lib_data;
extern int dl_greet(uint64_t value);

volatile uint64_t app_data = 0x8877665544332211ULL;
int (*app_fn)(uint64_t value) = dl_greet;
static volatile uint64_t app_internal = 0x0123456789ABCDEFULL;

int _start(void)
{
    uint64_t expected_a;
    uint64_t expected_b;

    if (lib_data != 0x1122334455667788ULL) {
        return -1;
    }

    lib_data = 0xAABBCCDDEEFF0011ULL;
    expected_a = 0x1234ULL ^ lib_data ^ 0xC0FFEE123456789AULL;
    if ((uint32_t)dl_greet(0x1234ULL) != (uint32_t)expected_a) {
        return -2;
    }

    expected_b = app_data ^ lib_data ^ 0xC0FFEE123456789AULL;
    if ((uint32_t)app_fn(app_data) != (uint32_t)expected_b) {
        return -3;
    }

    if (app_internal != 0x0123456789ABCDEFULL) {
        return -4;
    }

    return 0x52425344;
}
