#include "desktop.h"

#include "compositor.h"
#include "input.h"
#include "memutil.h"
#include "sched.h"
#include "serial.h"
#include "terminal.h"
#include "usb_hid.h"
#include "virtio_gpu.h"
#include "virtio_input.h"

#define DESKTOP_MAX_WINDOWS 3
#define DESKTOP_TITLE_HEIGHT 24
#define DESKTOP_COMMAND_MAX 96
#define DESKTOP_TEXT_MAX 48

enum desktop_window_kind {
    DESKTOP_WINDOW_TERMINAL = 0,
    DESKTOP_WINDOW_SYSTEM = 1,
    DESKTOP_WINDOW_INPUT = 2
};

struct desktop_window {
    const char *title;
    struct desktop_rect rect;
    uint32_t accent;
    enum desktop_window_kind kind;
    int visible;
};

struct desktop_state {
    struct desktop_surface surface;
    struct desktop_terminal terminal;
    struct desktop_input input;
    struct desktop_window windows[DESKTOP_MAX_WINDOWS];
    int window_count;
    int dirty;
    int live_input_reported;
    int present_failed;
    char command[DESKTOP_COMMAND_MAX];
    uint32_t command_length;
    uint64_t frames;
    uint32_t checksum;
};

static struct desktop_state desktop;

struct desktop_text {
    char *buffer;
    uint32_t capacity;
    uint32_t length;
};

static void text_init(struct desktop_text *text, char *buffer,
                      uint32_t capacity)
{
    text->buffer = buffer;
    text->capacity = capacity;
    text->length = 0;
    if (capacity > 0) {
        buffer[0] = '\0';
    }
}

static void text_add(struct desktop_text *text, const char *value)
{
    if (value == 0) {
        return;
    }

    while (*value != '\0' && text->length + 1 < text->capacity) {
        text->buffer[text->length++] = *value++;
    }
    text->buffer[text->length] = '\0';
}

static void text_add_u32(struct desktop_text *text, uint32_t value)
{
    char digits[12];
    int index = 0;

    if (value == 0) {
        text_add(text, "0");
        return;
    }

    while (value != 0 && index < (int)sizeof(digits)) {
        digits[index++] = (char)('0' + (value % 10u));
        value /= 10u;
    }

    while (index > 0) {
        char single[2];

        single[0] = digits[--index];
        single[1] = '\0';
        text_add(text, single);
    }
}

static const char *skip_spaces(const char *value)
{
    while (*value == ' ' || *value == '\t') {
        ++value;
    }
    return value;
}

static int command_matches(const char *command, const char *name)
{
    command = skip_spaces(command);

    while (*name != '\0') {
        if (*command != *name) {
            return 0;
        }
        ++command;
        ++name;
    }

    return *command == '\0' || *command == ' ' || *command == '\t';
}

static void desktop_layout(struct desktop_state *state)
{
    int width = (int)state->surface.width;
    int height = (int)state->surface.height;
    int margin = width >= 480 ? 12 : 6;
    int top = 32 + margin;
    int usable_width = width - margin * 2;
    int usable_height = height - top - margin;

    if (usable_width < 200 || usable_height < 120) {
        state->window_count = 1;
        state->windows[0].title = "Terminal";
        state->windows[0].rect.x = 0;
        state->windows[0].rect.y = 0;
        state->windows[0].rect.width = width;
        state->windows[0].rect.height = height;
        state->windows[0].accent = DESKTOP_RGB(72, 187, 120);
        state->windows[0].kind = DESKTOP_WINDOW_TERMINAL;
        state->windows[0].visible = 1;
        return;
    }

    if (usable_width >= 420) {
        int left_width = (usable_width * 3) / 5;
        int right_width = usable_width - left_width - margin;
        int top_height = (usable_height - margin) / 2;
        int bottom_height = usable_height - top_height - margin;

        state->window_count = 3;
        state->windows[0].title = "Terminal Workspace";
        state->windows[0].rect.x = margin;
        state->windows[0].rect.y = top;
        state->windows[0].rect.width = left_width;
        state->windows[0].rect.height = usable_height;
        state->windows[0].accent = DESKTOP_RGB(72, 187, 120);
        state->windows[0].kind = DESKTOP_WINDOW_TERMINAL;
        state->windows[0].visible = 1;

        state->windows[1].title = "Compositor";
        state->windows[1].rect.x = margin + left_width + margin;
        state->windows[1].rect.y = top;
        state->windows[1].rect.width = right_width;
        state->windows[1].rect.height = top_height;
        state->windows[1].accent = DESKTOP_RGB(96, 165, 250);
        state->windows[1].kind = DESKTOP_WINDOW_SYSTEM;
        state->windows[1].visible = 1;

        state->windows[2].title = "Input Router";
        state->windows[2].rect.x = margin + left_width + margin;
        state->windows[2].rect.y = top + top_height + margin;
        state->windows[2].rect.width = right_width;
        state->windows[2].rect.height = bottom_height;
        state->windows[2].accent = DESKTOP_RGB(251, 191, 36);
        state->windows[2].kind = DESKTOP_WINDOW_INPUT;
        state->windows[2].visible = 1;
    } else {
        int terminal_height = (usable_height * 3) / 4;

        state->window_count = 2;
        state->windows[0].title = "Terminal Workspace";
        state->windows[0].rect.x = margin;
        state->windows[0].rect.y = top;
        state->windows[0].rect.width = usable_width;
        state->windows[0].rect.height = terminal_height;
        state->windows[0].accent = DESKTOP_RGB(72, 187, 120);
        state->windows[0].kind = DESKTOP_WINDOW_TERMINAL;
        state->windows[0].visible = 1;

        state->windows[1].title = "Compositor";
        state->windows[1].rect.x = margin;
        state->windows[1].rect.y = top + terminal_height + margin;
        state->windows[1].rect.width = usable_width;
        state->windows[1].rect.height = usable_height - terminal_height -
                                       margin;
        state->windows[1].accent = DESKTOP_RGB(96, 165, 250);
        state->windows[1].kind = DESKTOP_WINDOW_SYSTEM;
        state->windows[1].visible = 1;
    }
}

static void desktop_raise(struct desktop_state *state, int index)
{
    struct desktop_window window;

    if (index < 0 || index >= state->window_count ||
        index == state->window_count - 1) {
        return;
    }

    window = state->windows[index];
    for (int item = index; item + 1 < state->window_count; ++item) {
        state->windows[item] = state->windows[item + 1];
    }
    state->windows[state->window_count - 1] = window;
}

static int desktop_window_at(struct desktop_state *state, int x, int y)
{
    for (int index = state->window_count - 1; index >= 0; --index) {
        if (state->windows[index].visible != 0 &&
            desktop_rect_contains(&state->windows[index].rect, x, y) != 0) {
            return index;
        }
    }

    return -1;
}

static void desktop_execute_command(struct desktop_state *state)
{
    char *command = state->command;

    if (command_matches(command, "help")) {
        desktop_terminal_write(&state->terminal,
            "commands: help uname windows input clear about\n");
    } else if (command_matches(command, "uname")) {
        desktop_terminal_write(&state->terminal,
            "Redblue Sovereign OS rbos 0.1.0 x86_64\n");
    } else if (command_matches(command, "windows")) {
        char line[DESKTOP_TEXT_MAX];
        struct desktop_text text;

        text_init(&text, line, sizeof(line));
        text_add(&text, "windows=");
        text_add_u32(&text, (uint32_t)state->window_count);
        text_add(&text, " focused=");
        text_add(&text, state->windows[state->window_count - 1].title);
        text_add(&text, "\n");
        desktop_terminal_write(&state->terminal, line);
    } else if (command_matches(command, "input")) {
        char line[DESKTOP_TEXT_MAX];
        struct desktop_text text;

        text_init(&text, line, sizeof(line));
        text_add(&text, "cursor=");
        text_add_u32(&text, (uint32_t)state->input.x);
        text_add(&text, ",");
        text_add_u32(&text, (uint32_t)state->input.y);
        text_add(&text, " events=");
        text_add_u32(&text, state->input.events);
        text_add(&text, "\n");
        desktop_terminal_write(&state->terminal, line);
    } else if (command_matches(command, "clear")) {
        desktop_terminal_clear(&state->terminal);
    } else if (command_matches(command, "about")) {
        desktop_terminal_write(&state->terminal,
            "Layer 6b framebuffer compositor\n");
    } else {
        const char *trimmed = skip_spaces(command);

        if (*trimmed != '\0') {
            desktop_terminal_write(&state->terminal, "sh: ");
            desktop_terminal_write(&state->terminal, trimmed);
            desktop_terminal_write(&state->terminal, ": not found\n");
        }
    }
}

static void desktop_handle_key(struct desktop_state *state, char value)
{
    if (value == '\n') {
        desktop_terminal_putc(&state->terminal, '\n');
        desktop_execute_command(state);
        state->command_length = 0;
        state->command[0] = '\0';
        desktop_terminal_write(&state->terminal, "rbos# ");
        return;
    }

    if (value == '\b') {
        if (state->command_length > 0) {
            state->command_length--;
            state->command[state->command_length] = '\0';
            desktop_terminal_backspace(&state->terminal);
        }
        return;
    }

    if (value == 27) {
        while (state->command_length > 0) {
            state->command_length--;
            desktop_terminal_backspace(&state->terminal);
        }
        state->command[0] = '\0';
        return;
    }

    if (value == '\t') {
        value = ' ';
    }

    if (value >= 32 && value <= 126 &&
        state->command_length + 1 < sizeof(state->command)) {
        state->command[state->command_length++] = value;
        state->command[state->command_length] = '\0';
        desktop_terminal_putc(&state->terminal, value);
    }
}

static int desktop_route_event(struct desktop_state *state,
                               const struct virtio_input_event *event)
{
    struct desktop_input_event decoded;

    if (desktop_input_process(&state->input, event, &decoded) == 0) {
        return 0;
    }

    state->dirty = 1;

    if (decoded.kind == DESKTOP_INPUT_BUTTON &&
        decoded.code == 0x110u && decoded.value == 1) {
        int index = desktop_window_at(state, state->input.x, state->input.y);

        if (index >= 0) {
            desktop_raise(state, index);
        }
    } else if (decoded.kind == DESKTOP_INPUT_KEY &&
               decoded.character != 0) {
        desktop_handle_key(state, decoded.character);
    }

    return 1;
}

static void desktop_draw_topbar(struct desktop_state *state)
{
    struct desktop_surface *surface = &state->surface;

    desktop_fill_rect(surface, 0, 0, (int)surface->width, 32,
                      DESKTOP_RGB(16, 22, 34));
    desktop_fill_rect(surface, 0, 31, (int)surface->width, 1,
                      DESKTOP_RGB(72, 187, 120));
    desktop_fill_rect(surface, 10, 9, 14, 14, DESKTOP_RGB(72, 187, 120));
    desktop_draw_text(surface, 32, 12, "Redblue Sovereign OS",
                      DESKTOP_RGB(236, 244, 248), DESKTOP_TRANSPARENT, 1);
    desktop_draw_text(surface, (int)surface->width - 92, 12, "rbos 0.1.0",
                      DESKTOP_RGB(150, 170, 188), DESKTOP_TRANSPARENT, 1);
}

static void desktop_draw_system_pane(struct desktop_state *state,
                                     const struct desktop_window *window)
{
    struct desktop_surface *surface = &state->surface;
    int x = window->rect.x + 8;
    int y = window->rect.y + DESKTOP_TITLE_HEIGHT + 8;
    int width = window->rect.width - 16;
    char lines[6][DESKTOP_TEXT_MAX];
    struct desktop_text text;

    text_init(&text, lines[0], sizeof(lines[0]));
    text_add(&text, "FRAME ");
    text_add_u32(&text, (uint32_t)state->frames);
    text_init(&text, lines[1], sizeof(lines[1]));
    text_add(&text, "WINDOWS ");
    text_add_u32(&text, (uint32_t)state->window_count);
    text_init(&text, lines[2], sizeof(lines[2]));
    text_add(&text, "SIZE ");
    text_add_u32(&text, surface->width);
    text_add(&text, "x");
    text_add_u32(&text, surface->height);
    text_init(&text, lines[3], sizeof(lines[3]));
    text_add(&text, "CURSOR ");
    text_add_u32(&text, (uint32_t)state->input.x);
    text_add(&text, ",");
    text_add_u32(&text, (uint32_t)state->input.y);
    text_init(&text, lines[4], sizeof(lines[4]));
    text_add(&text, "CHK ");
    text_add_u32(&text, state->checksum & 0xFFFFu);
    text_init(&text, lines[5], sizeof(lines[5]));
    text_add(&text, "STATUS ONLINE");

    (void)width;
    for (int index = 0; index < 6; ++index) {
        desktop_draw_text(surface, x, y + index * 13, lines[index],
                          DESKTOP_RGB(206, 220, 234), DESKTOP_TRANSPARENT, 1);
    }
}

static void desktop_draw_input_pane(struct desktop_state *state,
                                    const struct desktop_window *window)
{
    struct desktop_surface *surface = &state->surface;
    int x = window->rect.x + 8;
    int y = window->rect.y + DESKTOP_TITLE_HEIGHT + 8;
    char lines[7][DESKTOP_TEXT_MAX];
    struct desktop_text text;

    text_init(&text, lines[0], sizeof(lines[0]));
    text_add(&text, "POINTER ");
    text_add_u32(&text, (uint32_t)state->input.x);
    text_add(&text, ",");
    text_add_u32(&text, (uint32_t)state->input.y);
    text_init(&text, lines[1], sizeof(lines[1]));
    text_add(&text, "LEFT ");
    text_add_u32(&text, (uint32_t)state->input.left);
    text_add(&text, " SHIFT ");
    text_add_u32(&text, (uint32_t)state->input.shift);
    text_init(&text, lines[2], sizeof(lines[2]));
    text_add(&text, "REL ");
    text_add_u32(&text, state->input.rel_events);
    text_init(&text, lines[3], sizeof(lines[3]));
    text_add(&text, "ABS ");
    text_add_u32(&text, state->input.abs_events);
    text_init(&text, lines[4], sizeof(lines[4]));
    text_add(&text, "KEY ");
    text_add_u32(&text, state->input.key_events);
    text_init(&text, lines[5], sizeof(lines[5]));
    text_add(&text, "BTN ");
    text_add_u32(&text, state->input.button_events);
    text_init(&text, lines[6], sizeof(lines[6]));
    text_add(&text, "DEVICE ");
    text_add(&text, virtio_input_ready() ? "READY" : "ABSENT");

    for (int index = 0; index < 7; ++index) {
        desktop_draw_text(surface, x, y + index * 13, lines[index],
                          DESKTOP_RGB(226, 232, 240), DESKTOP_TRANSPARENT, 1);
    }
}

static void desktop_draw_window(struct desktop_state *state, int index)
{
    struct desktop_surface *surface = &state->surface;
    const struct desktop_window *window = &state->windows[index];
    int focused = index == state->window_count - 1;
    int content_x;
    int content_y;
    int content_width;
    int content_height;
    uint32_t body = DESKTOP_RGB(20, 26, 38);

    if (window->visible == 0) {
        return;
    }

    desktop_fill_rect(surface, window->rect.x + 5, window->rect.y + 5,
                      window->rect.width, window->rect.height,
                      DESKTOP_RGB(4, 7, 12));
    desktop_fill_rect(surface, window->rect.x, window->rect.y,
                      window->rect.width, window->rect.height, body);
    desktop_stroke_rect(surface, window->rect.x, window->rect.y,
                        window->rect.width, window->rect.height,
                        focused ? window->accent : DESKTOP_RGB(54, 66, 82));
    desktop_fill_rect(surface, window->rect.x, window->rect.y,
                      window->rect.width, DESKTOP_TITLE_HEIGHT,
                      focused ? window->accent : DESKTOP_RGB(38, 48, 64));
    desktop_draw_text(surface, window->rect.x + 8,
                      window->rect.y + 8, window->title,
                      DESKTOP_RGB(248, 250, 252), DESKTOP_TRANSPARENT, 1);
    desktop_fill_rect(surface, window->rect.x + 8,
                      window->rect.y + DESKTOP_TITLE_HEIGHT - 3,
                      window->rect.width - 16, 2,
                      focused ? DESKTOP_RGB(248, 250, 252)
                              : DESKTOP_RGB(64, 78, 96));

    content_x = window->rect.x + 6;
    content_y = window->rect.y + DESKTOP_TITLE_HEIGHT + 4;
    content_width = window->rect.width - 12;
    content_height = window->rect.height - DESKTOP_TITLE_HEIGHT - 10;

    if (window->kind == DESKTOP_WINDOW_TERMINAL) {
        desktop_terminal_render(&state->terminal, surface, content_x,
                                content_y, content_width, content_height,
                                focused);
    } else if (window->kind == DESKTOP_WINDOW_SYSTEM) {
        desktop_draw_system_pane(state, window);
    } else {
        desktop_draw_input_pane(state, window);
    }
}

static void desktop_draw_background(struct desktop_state *state)
{
    struct desktop_surface *surface = &state->surface;

    for (uint32_t row = 0; row < surface->height; ++row) {
        uint32_t shade = (row * 24u) / (surface->height == 0 ? 1
                                                             : surface->height);
        uint32_t color = DESKTOP_RGB(12 + shade / 3, 18 + shade / 2,
                                     30 + shade / 2);

        desktop_fill_rect(surface, 0, (int)row, (int)surface->width, 1, color);
    }

    for (int x = 0; x < (int)surface->width; x += 32) {
        desktop_fill_rect(surface, x, 32, 1, (int)surface->height - 32,
                          DESKTOP_RGB(20, 28, 42));
    }
    for (int y = 32; y < (int)surface->height; y += 32) {
        desktop_fill_rect(surface, 0, y, (int)surface->width, 1,
                          DESKTOP_RGB(20, 28, 42));
    }
}

static int desktop_render(struct desktop_state *state)
{
    int result;

    desktop_draw_background(state);
    desktop_draw_topbar(state);
    for (int index = 0; index < state->window_count; ++index) {
        desktop_draw_window(state, index);
    }
    desktop_draw_cursor(&state->surface, state->input.x, state->input.y, 1);
    state->checksum = desktop_checksum(&state->surface);
    state->frames++;

    result = virtio_gpu_present();
    if (result != 0 && state->present_failed == 0) {
        state->present_failed = 1;
        serial_puts("RBOS_L6_DESKTOP_PRESENT_FAIL\n");
    }

    return result;
}

static void desktop_fiber(void *arg)
{
    (void)arg;

    for (;;) {
        if (virtio_input_ready() != 0) {
            struct virtio_input_event event;

            for (;;) {
                int polled = virtio_input_poll_event(&event);

                if (polled != 1) {
                    break;
                }
                (void)desktop_route_event(&desktop, &event);
                if (desktop.live_input_reported == 0) {
                    desktop.live_input_reported = 1;
                    serial_puts("RBOS_L6_DESKTOP_INPUT_LIVE_OK TYPE=");
                    serial_write_hex(event.type);
                    serial_puts(" CODE=");
                    serial_write_hex(event.code);
                    serial_puts(" VALUE=");
                    serial_write_hex(event.value);
                    serial_puts("\n");
                }
            }
        }

        if (usb_hid_ready() != 0) {
            struct virtio_input_event event;

            for (;;) {
                int polled = usb_hid_poll_event(&event);

                if (polled != 1) {
                    break;
                }
                (void)desktop_route_event(&desktop, &event);
            }
        }

        if (desktop.dirty != 0) {
            desktop.dirty = 0;
            (void)desktop_render(&desktop);
        }

        sched_yield();
    }
}

static int desktop_selftest(struct desktop_state *state)
{
    struct virtio_input_event event;
    int start_x = state->input.x;
    int start_y = state->input.y;
    uint32_t start_row = state->terminal.row;
    uint32_t start_column = state->terminal.column;
    int expected_x = start_x + 23;
    int expected_y = start_y - 11;
    int ok = 1;

    if (expected_x >= state->input.width) {
        expected_x = state->input.width - 1;
    }
    if (expected_y < 0) {
        expected_y = 0;
    }

    memset(&event, 0, sizeof(event));
    event.type = VIRTIO_INPUT_EV_REL;
    event.code = 0;
    event.value = 23;
    (void)desktop_route_event(state, &event);
    event.code = 1;
    event.value = (uint32_t)(int32_t)-11;
    (void)desktop_route_event(state, &event);
    if (state->input.x != expected_x || state->input.y != expected_y) {
        ok = 0;
    }

    event.type = VIRTIO_INPUT_EV_KEY;
    event.code = 30;
    event.value = 1;
    (void)desktop_route_event(state, &event);
    if (state->terminal.column != start_column + 1 ||
        state->terminal.row != start_row) {
        ok = 0;
    }
    event.code = 14;
    (void)desktop_route_event(state, &event);
    if (state->terminal.column != start_column ||
        state->terminal.row != start_row) {
        ok = 0;
    }

    event.code = 0x110u;
    event.value = 1;
    (void)desktop_route_event(state, &event);
    event.value = 0;
    (void)desktop_route_event(state, &event);
    if (state->input.button_events != 2 || state->input.left != 0 ||
        state->windows[state->window_count - 1].kind !=
            DESKTOP_WINDOW_TERMINAL) {
        ok = 0;
    }

    state->input.x = start_x;
    state->input.y = start_y;
    state->input.events = 0;
    state->input.rel_events = 0;
    state->input.abs_events = 0;
    state->input.key_events = 0;
    state->input.button_events = 0;
    state->input.left = 0;
    state->input.right = 0;
    state->input.middle = 0;
    state->input.shift = 0;
    state->command_length = 0;
    state->command[0] = '\0';
    state->terminal.row = start_row;
    state->terminal.column = start_column;

    if (ok != 0) {
        serial_puts("RBOS_L6_DESKTOP_INPUT_ROUTE_OK\n");
    } else {
        serial_puts("RBOS_L6_DESKTOP_INPUT_ROUTE_FAIL\n");
    }

    return ok ? 0 : -1;
}

int desktop_ready(void)
{
    return desktop.surface.pixels != 0;
}

uint32_t desktop_frame_count(void)
{
    return (uint32_t)desktop.frames;
}

int desktop_boot(void)
{
    const struct virtio_gpu_framebuffer *framebuffer;
    int status;

    if (virtio_gpu_ready() == 0) {
        serial_puts("RBOS_L6_DESKTOP_ABSENT\n");
        return 1;
    }

    framebuffer = virtio_gpu_framebuffer();
    if (framebuffer == 0 || framebuffer->pixels == 0) {
        serial_puts("RBOS_L6_DESKTOP_ABSENT\n");
        return 1;
    }

    memset(&desktop, 0, sizeof(desktop));
    desktop_surface_init(&desktop.surface, framebuffer->pixels,
                         framebuffer->width, framebuffer->height,
                         framebuffer->pitch);
    desktop_input_init(&desktop.input, (int)framebuffer->width,
                       (int)framebuffer->height);
    desktop_terminal_init(&desktop.terminal);
    desktop_terminal_write(&desktop.terminal,
        "Redblue Sovereign OS\n");
    desktop_terminal_write(&desktop.terminal,
        "rbos 0.1.0 x86_64\n");
    desktop_terminal_write(&desktop.terminal,
        "Layer 6b framebuffer compositor\n\n");
    desktop_terminal_write(&desktop.terminal,
        "Terminal workspace online.\n");
    desktop_terminal_write(&desktop.terminal,
        "commands: help uname windows input clear about\n\n");
    desktop_terminal_write(&desktop.terminal, "rbos# ");
    desktop_layout(&desktop);
    desktop.dirty = 1;

    status = desktop_render(&desktop);
    if (status != 0) {
        serial_puts("RBOS_L6_DESKTOP_RENDER_FAIL\n");
        return -1;
    }

    serial_puts("RBOS_L6_DESKTOP_READY WIDTH=");
    serial_write_hex(framebuffer->width);
    serial_puts(" HEIGHT=");
    serial_write_hex(framebuffer->height);
    serial_puts(" WINDOWS=");
    serial_write_hex((uint64_t)desktop.window_count);
    serial_puts(" TERM_COLS=");
    serial_write_hex(DESKTOP_TERM_COLS);
    serial_puts(" TERM_ROWS=");
    serial_write_hex(DESKTOP_TERM_ROWS);
    serial_puts(" INPUT=");
    serial_write_hex(virtio_input_ready() ? 1u : 0u);
    serial_puts("\n");

    if (desktop_selftest(&desktop) != 0) {
        serial_puts("RBOS_L6_DESKTOP_SELFTEST_FAIL\n");
        return -1;
    }

    desktop.dirty = 0;
    status = desktop_render(&desktop);
    if (status != 0) {
        serial_puts("RBOS_L6_DESKTOP_RENDER_FAIL\n");
        return -1;
    }

    serial_puts("RBOS_L6_DESKTOP_OK WIDTH=");
    serial_write_hex(framebuffer->width);
    serial_puts(" HEIGHT=");
    serial_write_hex(framebuffer->height);
    serial_puts(" WINDOWS=");
    serial_write_hex((uint64_t)desktop.window_count);
    serial_puts(" FRAMES=");
    serial_write_hex(desktop.frames);
    serial_puts(" CHECKSUM=");
    serial_write_hex(desktop.checksum);
    serial_puts(" CURSOR=");
    serial_write_hex((uint64_t)(uint32_t)desktop.input.x);
    serial_puts(",");
    serial_write_hex((uint64_t)(uint32_t)desktop.input.y);
    serial_puts("\n");

    if (sched_spawn("desktop", SCHED_PRIORITY_NORMAL, 4, desktop_fiber,
                    0) < 0) {
        serial_puts("RBOS_L6_DESKTOP_SPAWN_FAIL\n");
        return -1;
    }

    serial_puts("RBOS_L6_DESKTOP_COMPOSITOR_OK\n");
    return 0;
}
