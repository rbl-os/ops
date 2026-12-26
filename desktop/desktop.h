#ifndef RBOS_DESKTOP_DESKTOP_H
#define RBOS_DESKTOP_DESKTOP_H

#include <stdint.h>

int desktop_boot(void);
int desktop_ready(void);
uint32_t desktop_frame_count(void);

#endif
