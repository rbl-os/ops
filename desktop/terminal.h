#ifndef RBOS_DESKTOP_TERMINAL_H
#define RBOS_DESKTOP_TERMINAL_H

#include "compositor.h"

#define DESKTOP_TERM_COLS 44
#define DESKTOP_TERM_ROWS 32

struct desktop_terminal {
    char cells[DESKTOP_TERM_ROWS][DESKTOP_TERM_COLS];
    uint32_t row;
    uint32_t column;
};

void desktop_terminal_init(struct desktop_terminal *terminal);
void desktop_terminal_clear(struct desktop_terminal *terminal);
void desktop_terminal_putc(struct desktop_terminal *terminal, char value);
void desktop_terminal_write(struct desktop_terminal *terminal,
                            const char *text);
void desktop_terminal_backspace(struct desktop_terminal *terminal);
void desktop_terminal_render(const struct desktop_terminal *terminal,
                             struct desktop_surface *surface, int x, int y,
                             int width, int height, int focused);

#endif
