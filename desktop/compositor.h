#ifndef RBOS_DESKTOP_COMPOSITOR_H
#define RBOS_DESKTOP_COMPOSITOR_H

#include <stdint.h>

#define DESKTOP_TRANSPARENT 0xFFFFFFFFu
#define DESKTOP_RGB(red, green, blue) \
    ((((uint32_t)(red) & 0xFFu) << 16) | \
     (((uint32_t)(green) & 0xFFu) << 8) | \
     ((uint32_t)(blue) & 0xFFu))

struct desktop_surface {
    uint8_t *pixels;
    uint32_t width;
    uint32_t height;
    uint32_t pitch;
};

struct desktop_rect {
    int x;
    int y;
    int width;
    int height;
};

void desktop_surface_init(struct desktop_surface *surface, uint8_t *pixels,
                          uint32_t width, uint32_t height, uint32_t pitch);
void desktop_clear(struct desktop_surface *surface, uint32_t color);
void desktop_fill_rect(struct desktop_surface *surface, int x, int y,
                       int width, int height, uint32_t color);
void desktop_stroke_rect(struct desktop_surface *surface, int x, int y,
                         int width, int height, uint32_t color);
void desktop_draw_char(struct desktop_surface *surface, int x, int y,
                       char value, uint32_t foreground, uint32_t background,
                       int scale);
void desktop_draw_text(struct desktop_surface *surface, int x, int y,
                       const char *text, uint32_t foreground,
                       uint32_t background, int scale);
void desktop_draw_cursor(struct desktop_surface *surface, int x, int y,
                         int scale);
uint32_t desktop_checksum(const struct desktop_surface *surface);
int desktop_rect_contains(const struct desktop_rect *rect, int x, int y);

#endif
