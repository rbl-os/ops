#ifndef RBOS_X86_64_SERIAL_H
#define RBOS_X86_64_SERIAL_H

#include <stdint.h>

void serial_lock(void);
void serial_unlock(void);
void serial_init(void);
void serial_putc(char c);
void serial_puts(const char *text);
void serial_write_hex(uint64_t value);
void serial_flush(void);

int serial_try_getc(void);
int serial_getc(void);
int serial_input_pending(void);

#endif
