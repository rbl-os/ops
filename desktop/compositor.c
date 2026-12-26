#include "compositor.h"

#include "font8x8.h"

static int clip_rect(const struct desktop_surface *surface, int *x, int *y,
                     int *width, int *height)
{
    int64_t left = *x;
    int64_t top = *y;
    int64_t right = left + *width;
    int64_t bottom = top + *height;

    if (left < 0) {
        left = 0;
    }
    if (top < 0) {
        top = 0;
    }
    if (right > (int64_t)surface->width) {
        right = surface->width;
    }
    if (bottom > (int64_t)surface->height) {
        bottom = surface->height;
    }
    if (right <= left || bottom <= top) {
        return 0;
    }

    *x = (int)left;
    *y = (int)top;
    *width = (int)(right - left);
    *height = (int)(bottom - top);
    return 1;
}

void desktop_surface_init(struct desktop_surface *surface, uint8_t *pixels,
                          uint32_t width, uint32_t height, uint32_t pitch)
{
    surface->pixels = pixels;
    surface->width = width;
    surface->height = height;
    surface->pitch = pitch;
}

void desktop_clear(struct desktop_surface *surface, uint32_t color)
{
    desktop_fill_rect(surface, 0, 0, (int)surface->width,
                      (int)surface->height, color);
}

void desktop_fill_rect(struct desktop_surface *surface, int x, int y,
                       int width, int height, uint32_t color)
{
    uint8_t *row;

    if (surface == 0 || surface->pixels == 0 || width <= 0 || height <= 0) {
        return;
    }
    if (clip_rect(surface, &x, &y, &width, &height) == 0) {
        return;
    }

    row = surface->pixels + (uint64_t)y * surface->pitch + (uint64_t)x * 4u;
    for (int line = 0; line < height; ++line) {
        uint32_t *pixel = (uint32_t *)row;

        for (int column = 0; column < width; ++column) {
            pixel[column] = color;
        }
        row += surface->pitch;
    }
}

void desktop_stroke_rect(struct desktop_surface *surface, int x, int y,
                         int width, int height, uint32_t color)
{
    if (width <= 0 || height <= 0) {
        return;
    }

    desktop_fill_rect(surface, x, y, width, 1, color);
    desktop_fill_rect(surface, x, y + height - 1, width, 1, color);
    desktop_fill_rect(surface, x, y, 1, height, color);
    desktop_fill_rect(surface, x + width - 1, y, 1, height, color);
}

static void draw_font_pixel(struct desktop_surface *surface, int x, int y,
                            int scale, uint32_t color)
{
    desktop_fill_rect(surface, x, y, scale, scale, color);
}

void desktop_draw_char(struct desktop_surface *surface, int x, int y,
                       char value, uint32_t foreground, uint32_t background,
                       int scale)
{
    const uint8_t *glyph;
    int index = (int)(unsigned char)value;

    if (scale <= 0) {
        scale = 1;
    }
    if (index < 32 || index > 126) {
        index = '?';
    }
    glyph = desktop_font8x8[index - 32];

    for (int row = 0; row < 8; ++row) {
        uint8_t bits = glyph[row];

        for (int column = 0; column < 8; ++column) {
            int set = (bits & (uint8_t)(0x80u >> column)) != 0;
            int px = x + column * scale;
            int py = y + row * scale;

            if (set != 0) {
                draw_font_pixel(surface, px, py, scale, foreground);
            } else if (background != DESKTOP_TRANSPARENT) {
                draw_font_pixel(surface, px, py, scale, background);
            }
        }
    }
}

void desktop_draw_text(struct desktop_surface *surface, int x, int y,
                       const char *text, uint32_t foreground,
                       uint32_t background, int scale)
{
    int origin = x;

    if (text == 0) {
        return;
    }
    if (scale <= 0) {
        scale = 1;
    }

    while (*text != '\0') {
        if (*text == '\n') {
            x = origin;
            y += 8 * scale;
            ++text;
            continue;
        }
        desktop_draw_char(surface, x, y, *text, foreground, background,
                          scale);
        x += 8 * scale;
        ++text;
    }
}

static int cursor_bit(int row, int column)
{
    static const uint16_t shape[18] = {
        0x8000u, 0xC000u, 0xE000u, 0xF000u, 0xF800u, 0xFC00u,
        0xFE00u, 0xFF00u, 0xFF80u, 0xFFC0u, 0xFFE0u, 0xFFF0u,
        0xFFF0u, 0xFF00u, 0xF300u, 0xE380u, 0xC180u, 0x81C0u
    };

    if (row < 0 || row >= 18 || column < 0 || column >= 16) {
        return 0;
    }

    return (shape[row] & (uint16_t)(0x8000u >> column)) != 0;
}

void desktop_draw_cursor(struct desktop_surface *surface, int x, int y,
                         int scale)
{
    if (scale <= 0) {
        scale = 1;
    }

    for (int row = 0; row < 18; ++row) {
        for (int column = 0; column < 16; ++column) {
            int border;
            uint32_t color;

            if (cursor_bit(row, column) == 0) {
                continue;
            }

            border = cursor_bit(row - 1, column) == 0 ||
                     cursor_bit(row + 1, column) == 0 ||
                     cursor_bit(row, column - 1) == 0 ||
                     cursor_bit(row, column + 1) == 0;
            color = border ? DESKTOP_RGB(8, 10, 14)
                           : DESKTOP_RGB(248, 250, 252);
            desktop_fill_rect(surface, x + column * scale,
                              y + row * scale, scale, scale, color);
        }
    }
}

uint32_t desktop_checksum(const struct desktop_surface *surface)
{
    uint32_t hash = 2166136261u;
    const uint8_t *data = surface->pixels;
    uint64_t length = (uint64_t)surface->pitch * surface->height;

    for (uint64_t index = 0; index < length; ++index) {
        hash ^= data[index];
        hash *= 16777619u;
    }

    return hash;
}

int desktop_rect_contains(const struct desktop_rect *rect, int x, int y)
{
    return x >= rect->x && y >= rect->y &&
           x < rect->x + rect->width && y < rect->y + rect->height;
}
