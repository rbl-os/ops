#ifndef RBOS_DESKTOP_INPUT_H
#define RBOS_DESKTOP_INPUT_H

#include <stdint.h>

#include "virtio_input.h"

enum desktop_input_kind {
    DESKTOP_INPUT_NONE = 0,
    DESKTOP_INPUT_MOVE = 1,
    DESKTOP_INPUT_BUTTON = 2,
    DESKTOP_INPUT_KEY = 3
};

struct desktop_input {
    int x;
    int y;
    int width;
    int height;
    int left;
    int right;
    int middle;
    int shift;
    uint32_t events;
    uint32_t rel_events;
    uint32_t abs_events;
    uint32_t key_events;
    uint32_t button_events;
};

struct desktop_input_event {
    enum desktop_input_kind kind;
    uint16_t code;
    int32_t value;
    char character;
};

void desktop_input_init(struct desktop_input *input, int width, int height);
int desktop_input_process(struct desktop_input *input,
                          const struct virtio_input_event *event,
                          struct desktop_input_event *decoded);
char desktop_input_translate(uint16_t code, int shift);

#endif
