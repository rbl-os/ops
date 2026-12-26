#ifndef RBOS_USERLAND_COREUTILS_H
#define RBOS_USERLAND_COREUTILS_H

#include "ulib.h"

struct ul_command {
    const char *name;
    int (*run)(struct ul_process *process, int argc, char **argv);
    const char *help;
};

extern const struct ul_command ul_commands[];
extern const unsigned int ul_command_count;

int ul_coreutils_run(struct ul_process *process, const char *name, int argc,
                     char **argv);
void ul_coreutils_help(void);

#endif
