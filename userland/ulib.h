#ifndef RBOS_USERLAND_ULIB_H
#define RBOS_USERLAND_ULIB_H

#include <stddef.h>
#include <stdint.h>

#include "vfs.h"

#define UL_MAX_PROCESSES 8
#define UL_CONSOLE_PATH "/dev/uart"
#define UL_INITRD_PATH "/initrd"
#define UL_RC_PATH "/initrd/etc/rc"

enum ul_process_state {
    UL_PROCESS_READY = 0,
    UL_PROCESS_RUNNING = 1,
    UL_PROCESS_EXITED = 2
};

struct ul_process {
    int used;
    int pid;
    int ppid;
    char name[16];
    char cwd[VFS_PATH_MAX];
    enum ul_process_state state;
    int exit_code;
};

int ul_runtime_init(void);
struct vfs *ul_vfs(void);

struct ul_process *ul_process_register(const char *name, int ppid);
struct ul_process *ul_process_current(void);
struct ul_process *ul_process_by_pid(int pid);
void ul_process_set_current(struct ul_process *process);
int ul_process_exit(struct ul_process *process, int code);

size_t ul_strlen(const char *text);
int ul_strcmp(const char *left, const char *right);
int ul_strncmp(const char *left, const char *right, size_t count);
int ul_streq(const char *left, const char *right);
char *ul_strcpy(char *destination, const char *source);
char *ul_strncpy(char *destination, const char *source, size_t capacity);
char *ul_strcat(char *destination, const char *source);
char *ul_strchr(const char *text, int value);
int ul_isspace(int value);
int ul_atoi(const char *text);

int ul_console_fd(void);
int ul_stdout_fd(void);
void ul_set_stdout_fd(int fd);
void ul_out_char(char value);
void ul_out_write(const char *text, size_t length);
void ul_out_str(const char *text);
void ul_out_line(const char *text);
void ul_out_hex(uint64_t value);
void ul_out_int(int value);
void ul_out_size(uint64_t value);
void ul_err(const char *text);
int ul_getc(void);
int ul_getc_timeout(uint64_t timeout_ticks);
uint64_t ul_ticks(void);
void ul_idle(void);
int ul_getrandom(void *buffer, size_t length, unsigned int flags);

int ul_read_text_file(const char *path, char *buffer, uint32_t capacity,
                      uint32_t *out_length);
int ul_write_text_file(const char *path, const char *text, uint32_t length);
int ul_copy_file(const char *source, const char *destination);
int ul_open_output(const char *path, int *out_fd);

const char *ul_cwd(void);
int ul_chdir(const char *path);
int ul_join_path(const char *base, const char *path, char *out);
int ul_path_is_abs(const char *path);

#endif
