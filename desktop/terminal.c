#include "terminal.h"

#include "memutil.h"

#define TERM_CELL_WIDTH 8
#define TERM_CELL_HEIGHT 10
#define TERM_FG DESKTOP_RGB(214, 226, 238)
#define TERM_BG DESKTOP_RGB(12, 17, 23)
#define TERM_CURSOR DESKTOP_RGB(72, 187, 120)
#define TERM_CURSOR_TEXT DESKTOP_RGB(8, 14, 12)

static void terminal_scroll(struct desktop_terminal *terminal)
{
    for (uint32_t row = 1; row < DESKTOP_TERM_ROWS; ++row) {
        memcpy(terminal->cells[row - 1], terminal->cells[row],
               DESKTOP_TERM_COLS);
    }
    memset(terminal->cells[DESKTOP_TERM_ROWS - 1], ' ', DESKTOP_TERM_COLS);
    terminal->row = DESKTOP_TERM_ROWS - 1;
}

static void terminal_newline(struct desktop_terminal *terminal)
{
    terminal->column = 0;
    terminal->row++;
    if (terminal->row >= DESKTOP_TERM_ROWS) {
        terminal_scroll(terminal);
    }
}

void desktop_terminal_init(struct desktop_terminal *terminal)
{
    terminal->row = 0;
    terminal->column = 0;
    desktop_terminal_clear(terminal);
}

void desktop_terminal_clear(struct desktop_terminal *terminal)
{
    for (uint32_t row = 0; row < DESKTOP_TERM_ROWS; ++row) {
        memset(terminal->cells[row], ' ', DESKTOP_TERM_COLS);
    }
    terminal->row = 0;
    terminal->column = 0;
}

void desktop_terminal_putc(struct desktop_terminal *terminal, char value)
{
    if (value == '\n') {
        terminal_newline(terminal);
        return;
    }
    if (value == '\r') {
        terminal->column = 0;
        return;
    }
    if (value == '\b') {
        if (terminal->column > 0) {
            terminal->column--;
            terminal->cells[terminal->row][terminal->column] = ' ';
        }
        return;
    }
    if (value == '\t') {
        uint32_t spaces = 4u - (terminal->column % 4u);

        for (uint32_t index = 0; index < spaces; ++index) {
            desktop_terminal_putc(terminal, ' ');
        }
        return;
    }
    if ((unsigned char)value < 0x20 || (unsigned char)value > 0x7E) {
        value = '?';
    }

    terminal->cells[terminal->row][terminal->column] = value;
    terminal->column++;
    if (terminal->column >= DESKTOP_TERM_COLS) {
        terminal_newline(terminal);
    }
}

void desktop_terminal_write(struct desktop_terminal *terminal,
                            const char *text)
{
    if (text == 0) {
        return;
    }

    while (*text != '\0') {
        desktop_terminal_putc(terminal, *text++);
    }
}

void desktop_terminal_backspace(struct desktop_terminal *terminal)
{
    desktop_terminal_putc(terminal, '\b');
}

void desktop_terminal_render(const struct desktop_terminal *terminal,
                             struct desktop_surface *surface, int x, int y,
                             int width, int height, int focused)
{
    uint32_t columns;
    uint32_t rows;

    if (surface == 0 || terminal == 0 || width <= 0 || height <= 0) {
        return;
    }

    desktop_fill_rect(surface, x, y, width, height, TERM_BG);
    columns = (uint32_t)width / TERM_CELL_WIDTH;
    rows = (uint32_t)height / TERM_CELL_HEIGHT;
    if (columns > DESKTOP_TERM_COLS) {
        columns = DESKTOP_TERM_COLS;
    }
    if (rows > DESKTOP_TERM_ROWS) {
        rows = DESKTOP_TERM_ROWS;
    }

    for (uint32_t row = 0; row < rows; ++row) {
        for (uint32_t column = 0; column < columns; ++column) {
            char value = terminal->cells[row][column];

            if (value == ' ') {
                continue;
            }
            desktop_draw_char(surface, x + (int)column * TERM_CELL_WIDTH,
                              y + (int)row * TERM_CELL_HEIGHT, value, TERM_FG,
                              TERM_BG, 1);
        }
    }

    if (focused != 0 && terminal->row < rows &&
        terminal->column < columns) {
        int cursor_x = x + (int)terminal->column * TERM_CELL_WIDTH;
        int cursor_y = y + (int)terminal->row * TERM_CELL_HEIGHT;
        char value = terminal->cells[terminal->row][terminal->column];

        desktop_fill_rect(surface, cursor_x, cursor_y + TERM_CELL_HEIGHT - 2,
                          TERM_CELL_WIDTH, 2, TERM_CURSOR);
        if (value != ' ') {
            desktop_draw_char(surface, cursor_x, cursor_y, value,
                              TERM_CURSOR_TEXT, TERM_CURSOR, 1);
        }
    }
}
