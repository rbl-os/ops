#ifndef RBOS_USERLAND_SH_H
#define RBOS_USERLAND_SH_H

#include "ulib.h"

int sh_run_script(struct ul_process *process, const char *script,
                  uint32_t length);
int sh_run_line(struct ul_process *process, char *line);
int sh_interactive(struct ul_process *process, uint64_t idle_ticks);

#endif
