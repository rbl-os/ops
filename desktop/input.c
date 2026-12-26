#include "input.h"

#define KEY_ESC 1u
#define KEY_1 2u
#define KEY_0 11u
#define KEY_MINUS 12u
#define KEY_EQUAL 13u
#define KEY_BACKSPACE 14u
#define KEY_TAB 15u
#define KEY_Q 16u
#define KEY_P 25u
#define KEY_LEFTBRACE 26u
#define KEY_RIGHTBRACE 27u
#define KEY_ENTER 28u
#define KEY_A 30u
#define KEY_L 38u
#define KEY_SEMICOLON 39u
#define KEY_APOSTROPHE 40u
#define KEY_GRAVE 41u
#define KEY_LEFTSHIFT 42u
#define KEY_BACKSLASH 43u
#define KEY_Z 44u
#define KEY_M 50u
#define KEY_COMMA 51u
#define KEY_DOT 52u
#define KEY_SLASH 53u
#define KEY_RIGHTSHIFT 54u
#define KEY_SPACE 57u

#define REL_X 0u
#define REL_Y 1u
#define ABS_X 0u
#define ABS_Y 1u

#define BTN_LEFT 0x110u
#define BTN_RIGHT 0x111u
#define BTN_MIDDLE 0x112u

static const char number_plain[] = "1234567890-=";
static const char number_shift[] = "!@#$%^&*()_+";

static int clamp(int value, int minimum, int maximum)
{
    if (value < minimum) {
        return minimum;
    }
    if (value > maximum) {
        return maximum;
    }
    return value;
}

void desktop_input_init(struct desktop_input *input, int width, int height)
{
    input->x = width / 2;
    input->y = height / 2;
    input->width = width;
    input->height = height;
    input->left = 0;
    input->right = 0;
    input->middle = 0;
    input->shift = 0;
    input->events = 0;
    input->rel_events = 0;
    input->abs_events = 0;
    input->key_events = 0;
    input->button_events = 0;
}

char desktop_input_translate(uint16_t code, int shift)
{
    static const char row_q[] = "qwertyuiop";
    static const char row_a[] = "asdfghjkl";
    static const char row_z[] = "zxcvbnm";
    char value = 0;

    if (code >= KEY_1 && code <= KEY_EQUAL) {
        value = shift ? number_shift[code - KEY_1]
                      : number_plain[code - KEY_1];
        return value;
    }
    if (code >= KEY_Q && code <= KEY_P) {
        value = row_q[code - KEY_Q];
        return shift ? (char)(value - 'a' + 'A') : value;
    }
    if (code >= KEY_A && code <= KEY_L) {
        value = row_a[code - KEY_A];
        return shift ? (char)(value - 'a' + 'A') : value;
    }
    if (code >= KEY_Z && code <= KEY_M) {
        value = row_z[code - KEY_Z];
        return shift ? (char)(value - 'a' + 'A') : value;
    }

    switch (code) {
    case KEY_SPACE:
        return ' ';
    case KEY_ENTER:
        return '\n';
    case KEY_BACKSPACE:
        return '\b';
    case KEY_TAB:
        return '\t';
    case KEY_ESC:
        return 27;
    case KEY_LEFTBRACE:
        return shift ? '{' : '[';
    case KEY_RIGHTBRACE:
        return shift ? '}' : ']';
    case KEY_SEMICOLON:
        return shift ? ':' : ';';
    case KEY_APOSTROPHE:
        return shift ? '"' : '\'';
    case KEY_GRAVE:
        return shift ? '~' : '`';
    case KEY_BACKSLASH:
        return shift ? '|' : '\\';
    case KEY_COMMA:
        return shift ? '<' : ',';
    case KEY_DOT:
        return shift ? '>' : '.';
    case KEY_SLASH:
        return shift ? '?' : '/';
    default:
        return 0;
    }
}

static int is_button(uint16_t code)
{
    return code == BTN_LEFT || code == BTN_RIGHT || code == BTN_MIDDLE;
}

static void update_button(struct desktop_input *input, uint16_t code,
                          int32_t value)
{
    int pressed = value != 0;

    if (code == BTN_LEFT) {
        input->left = pressed;
    } else if (code == BTN_RIGHT) {
        input->right = pressed;
    } else if (code == BTN_MIDDLE) {
        input->middle = pressed;
    }
}

int desktop_input_process(struct desktop_input *input,
                          const struct virtio_input_event *event,
                          struct desktop_input_event *decoded)
{
    if (input == 0 || event == 0 || decoded == 0) {
        return 0;
    }

    decoded->kind = DESKTOP_INPUT_NONE;
    decoded->code = event->code;
    decoded->value = (int32_t)event->value;
    decoded->character = 0;

    if (event->type == VIRTIO_INPUT_EV_REL) {
        if (event->code == REL_X) {
            input->x += (int32_t)event->value;
        } else if (event->code == REL_Y) {
            input->y += (int32_t)event->value;
        } else {
            return 0;
        }
        input->x = clamp(input->x, 0, input->width - 1);
        input->y = clamp(input->y, 0, input->height - 1);
        input->events++;
        input->rel_events++;
        decoded->kind = DESKTOP_INPUT_MOVE;
        return 1;
    }

    if (event->type == VIRTIO_INPUT_EV_ABS) {
        uint32_t raw = event->value > 0x7FFFu ? 0x7FFFu : event->value;

        if (event->code == ABS_X) {
            input->x = (int)(((uint64_t)raw *
                              (uint64_t)(input->width - 1)) / 0x7FFFu);
        } else if (event->code == ABS_Y) {
            input->y = (int)(((uint64_t)raw *
                              (uint64_t)(input->height - 1)) / 0x7FFFu);
        } else {
            return 0;
        }
        input->x = clamp(input->x, 0, input->width - 1);
        input->y = clamp(input->y, 0, input->height - 1);
        input->events++;
        input->abs_events++;
        decoded->kind = DESKTOP_INPUT_MOVE;
        return 1;
    }

    if (event->type != VIRTIO_INPUT_EV_KEY) {
        return 0;
    }

    if (is_button(event->code)) {
        if (event->value == 0 || event->value == 1) {
            update_button(input, event->code, (int32_t)event->value);
            input->events++;
            input->button_events++;
            decoded->kind = DESKTOP_INPUT_BUTTON;
            return 1;
        }
        return 0;
    }

    if (event->code == KEY_LEFTSHIFT || event->code == KEY_RIGHTSHIFT) {
        input->shift = event->value != 0;
        input->events++;
        input->key_events++;
        decoded->kind = DESKTOP_INPUT_KEY;
        return 1;
    }

    if (event->value == 1 || event->value == 2) {
        input->events++;
        input->key_events++;
        decoded->kind = DESKTOP_INPUT_KEY;
        decoded->character = desktop_input_translate(event->code,
                                                     input->shift);
        return 1;
    }

    return 0;
}
