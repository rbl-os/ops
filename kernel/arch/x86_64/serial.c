#include "serial.h"
#include "io.h"

#define COM1_BASE 0x3F8
#define UART_LSR 5
#define UART_LSR_DR 0x01
#define UART_LSR_THRE 0x20
#define UART_LSR_TEMT 0x40

static volatile int serial_lock_word;

void serial_lock(void)
{
    while (__atomic_exchange_n(&serial_lock_word, 1, __ATOMIC_ACQUIRE) != 0) {
        __asm__ volatile("pause" : : : "memory");
    }
}

void serial_unlock(void)
{
    __atomic_store_n(&serial_lock_word, 0, __ATOMIC_RELEASE);
}

void serial_init(void)
{
    outb(COM1_BASE + 1, 0x00);
    outb(COM1_BASE + 3, 0x80);
    outb(COM1_BASE + 0, 0x01);
    outb(COM1_BASE + 1, 0x00);
    outb(COM1_BASE + 3, 0x03);
    outb(COM1_BASE + 2, 0xC7);
    outb(COM1_BASE + 4, 0x0B);
}

static void serial_wait_tx(void)
{
    while ((inb(COM1_BASE + UART_LSR) & UART_LSR_THRE) == 0) {
    }
}

void serial_putc(char c)
{
    serial_wait_tx();
    if (c == '\n') {
        outb(COM1_BASE, '\r');
        serial_wait_tx();
    }
    outb(COM1_BASE, (uint8_t)c);
}

void serial_puts(const char *text)
{
    while (*text != '\0') {
        serial_putc(*text++);
    }
}

void serial_write_hex(uint64_t value)
{
    static const char digits[] = "0123456789abcdef";
    char buffer[16];
    int index = 0;

    if (value == 0) {
        serial_putc('0');
        return;
    }

    while (value != 0 && index < (int)sizeof(buffer)) {
        buffer[index++] = digits[value & 0xF];
        value >>= 4;
    }

    while (index > 0) {
        serial_putc(buffer[--index]);
    }
}

void serial_flush(void)
{
    while ((inb(COM1_BASE + UART_LSR) & UART_LSR_TEMT) == 0) {
    }
}

int serial_input_pending(void)
{
    return (inb(COM1_BASE + UART_LSR) & UART_LSR_DR) != 0;
}

int serial_try_getc(void)
{
    if (serial_input_pending() == 0) {
        return -1;
    }

    return (int)(uint8_t)inb(COM1_BASE);
}

int serial_getc(void)
{
    int value;

    while ((value = serial_try_getc()) < 0) {
        __asm__ volatile("pause");
    }

    return value;
}
