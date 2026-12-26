#include "ulib.h"

#include "devfs.h"
#include "entropy.h"
#include "initrd.h"
#include "sched.h"
#include "tarfs.h"

static struct vfs runtime_vfs;
static struct ul_process processes[UL_MAX_PROCESSES];
static struct ul_process *current_process;
static int runtime_ready;
static int next_pid = 1;
static int console_descriptor = -1;
static int stdout_descriptor = -1;

static char *copy_text(char *destination, const char *source, size_t capacity)
{
    size_t index = 0;

    if (destination == 0 || capacity == 0) {
        return destination;
    }
    if (source != 0) {
        while (source[index] != '\0' && index + 1 < capacity) {
            destination[index] = source[index];
            ++index;
        }
    }
    destination[index] = '\0';
    return destination;
}

int ul_runtime_init(void)
{
    struct vfs_node *dev;
    struct vfs_node *initrd;

    if (runtime_ready != 0) {
        return 0;
    }

    vfs_init(&runtime_vfs, "userland");

    dev = devfs_create();
    if (dev == 0) {
        return -1;
    }
    if (vfs_mount(&runtime_vfs, "/dev", dev, "devfs", 1, devfs_ops()) != 0) {
        return -1;
    }
    vfs_node_release(dev);

    initrd = tarfs_create(rbos_initrd_tar, rbos_initrd_tar_len);
    if (initrd == 0) {
        return -1;
    }
    if (vfs_mount(&runtime_vfs, UL_INITRD_PATH, initrd, "tarfs", 0,
                  tarfs_ops()) != 0) {
        return -1;
    }
    vfs_node_release(initrd);

    if (vfs_mkdir_p(&runtime_vfs, "/tmp", 0755u) != 0) {
        return -1;
    }
    if (vfs_mkdir_p(&runtime_vfs, "/home", 0755u) != 0) {
        return -1;
    }

    if (vfs_open(&runtime_vfs, UL_CONSOLE_PATH, VFS_O_RDWR,
                 &console_descriptor) != 0) {
        return -1;
    }

    stdout_descriptor = -1;
    runtime_ready = 1;
    return 0;
}

struct vfs *ul_vfs(void)
{
    return &runtime_vfs;
}

struct ul_process *ul_process_register(const char *name, int ppid)
{
    for (uint32_t index = 0; index < UL_MAX_PROCESSES; ++index) {
        struct ul_process *process = &processes[index];

        if (process->used != 0) {
            continue;
        }

        process->used = 1;
        process->pid = next_pid++;
        process->ppid = ppid;
        process->state = UL_PROCESS_READY;
        process->exit_code = 0;
        copy_text(process->name, name, sizeof(process->name));
        copy_text(process->cwd, "/", sizeof(process->cwd));

        return process;
    }

    return 0;
}

struct ul_process *ul_process_current(void)
{
    return current_process;
}

struct ul_process *ul_process_by_pid(int pid)
{
    for (uint32_t index = 0; index < UL_MAX_PROCESSES; ++index) {
        if (processes[index].used != 0 && processes[index].pid == pid) {
            return &processes[index];
        }
    }

    return 0;
}

void ul_process_set_current(struct ul_process *process)
{
    current_process = process;
    if (process != 0) {
        process->state = UL_PROCESS_RUNNING;
    }
}

int ul_process_exit(struct ul_process *process, int code)
{
    if (process == 0) {
        return -1;
    }

    process->exit_code = code;
    process->state = UL_PROCESS_EXITED;
    if (process == current_process) {
        current_process = 0;
    }

    return code;
}

size_t ul_strlen(const char *text)
{
    size_t length = 0;

    if (text == 0) {
        return 0;
    }
    while (text[length] != '\0') {
        ++length;
    }

    return length;
}

int ul_strcmp(const char *left, const char *right)
{
    size_t index = 0;

    if (left == 0 || right == 0) {
        return left == right ? 0 : (left == 0 ? -1 : 1);
    }

    while (left[index] != '\0' && right[index] != '\0') {
        if (left[index] != right[index]) {
            return (int)(unsigned char)left[index] -
                   (int)(unsigned char)right[index];
        }
        ++index;
    }

    return (int)(unsigned char)left[index] -
           (int)(unsigned char)right[index];
}

int ul_strncmp(const char *left, const char *right, size_t count)
{
    size_t index = 0;

    if (left == 0 || right == 0) {
        return left == right ? 0 : (left == 0 ? -1 : 1);
    }

    while (index < count && left[index] != '\0' && right[index] != '\0') {
        if (left[index] != right[index]) {
            return (int)(unsigned char)left[index] -
                   (int)(unsigned char)right[index];
        }
        ++index;
    }

    if (index == count) {
        return 0;
    }

    return (int)(unsigned char)left[index] -
           (int)(unsigned char)right[index];
}

int ul_streq(const char *left, const char *right)
{
    return ul_strcmp(left, right) == 0;
}

char *ul_strcpy(char *destination, const char *source)
{
    return copy_text(destination, source, (size_t)-1);
}

char *ul_strncpy(char *destination, const char *source, size_t capacity)
{
    return copy_text(destination, source, capacity);
}

char *ul_strcat(char *destination, const char *source)
{
    size_t length = ul_strlen(destination);

    copy_text(destination + length, source, (size_t)-1);
    return destination;
}

char *ul_strchr(const char *text, int value)
{
    if (text == 0) {
        return 0;
    }

    while (*text != '\0') {
        if (*text == (char)value) {
            return (char *)text;
        }
        ++text;
    }

    return value == 0 ? (char *)text : 0;
}

int ul_isspace(int value)
{
    return value == ' ' || value == '\t' || value == '\r' || value == '\n';
}

int ul_atoi(const char *text)
{
    int sign = 1;
    int value = 0;

    if (text == 0) {
        return 0;
    }

    while (ul_isspace((int)(unsigned char)*text)) {
        ++text;
    }
    if (*text == '-') {
        sign = -1;
        ++text;
    } else if (*text == '+') {
        ++text;
    }

    while (*text >= '0' && *text <= '9') {
        value = value * 10 + (int)(*text - '0');
        ++text;
    }

    return value * sign;
}

int ul_console_fd(void)
{
    return console_descriptor;
}

int ul_stdout_fd(void)
{
    return stdout_descriptor;
}

void ul_set_stdout_fd(int fd)
{
    stdout_descriptor = fd;
}

void ul_out_write(const char *text, size_t length)
{
    uint32_t written = 0;
    int descriptor = stdout_descriptor >= 0 ? stdout_descriptor
                                            : console_descriptor;

    if (text == 0 || length == 0 || descriptor < 0) {
        return;
    }

    if (length > 0xFFFFFFFFu) {
        length = 0xFFFFFFFFu;
    }

    (void)vfs_write_fd(&runtime_vfs, descriptor, text, (uint32_t)length,
                       &written);
}

void ul_out_char(char value)
{
    ul_out_write(&value, 1);
}

void ul_out_str(const char *text)
{
    ul_out_write(text, ul_strlen(text));
}

void ul_out_line(const char *text)
{
    ul_out_str(text);
    ul_out_char('\n');
}

void ul_out_hex(uint64_t value)
{
    static const char digits[] = "0123456789abcdef";
    char buffer[16];
    int index = 0;

    if (value == 0) {
        ul_out_char('0');
        return;
    }

    while (value != 0 && index < (int)sizeof(buffer)) {
        buffer[index++] = digits[value & 0xFu];
        value >>= 4;
    }

    while (index > 0) {
        ul_out_char(buffer[--index]);
    }
}

void ul_out_size(uint64_t value)
{
    char buffer[24];
    int index = 0;

    if (value == 0) {
        ul_out_char('0');
        return;
    }

    while (value != 0 && index < (int)sizeof(buffer)) {
        buffer[index++] = (char)('0' + (value % 10u));
        value /= 10u;
    }

    while (index > 0) {
        ul_out_char(buffer[--index]);
    }
}

void ul_out_int(int value)
{
    if (value < 0) {
        ul_out_char('-');
        ul_out_size((uint64_t)(-(int64_t)value));
        return;
    }

    ul_out_size((uint64_t)value);
}

void ul_err(const char *text)
{
    int saved = stdout_descriptor;

    stdout_descriptor = -1;
    ul_out_str("sh: ");
    ul_out_line(text);
    stdout_descriptor = saved;
}

int ul_getc(void)
{
    uint8_t value = 0;
    uint32_t length = 0;

    if (console_descriptor < 0) {
        return -1;
    }
    if (vfs_read_fd(&runtime_vfs, console_descriptor, &value, 1, &length) !=
        0) {
        return -1;
    }
    if (length == 0) {
        return -1;
    }

    return (int)value;
}

uint64_t ul_ticks(void)
{
    return sched_ticks();
}

void ul_idle(void)
{
    sched_yield();
}

int ul_getc_timeout(uint64_t timeout_ticks)
{
    uint64_t start = ul_ticks();

    for (;;) {
        int value = ul_getc();

        if (value >= 0) {
            return value;
        }
        if (ul_ticks() - start >= timeout_ticks) {
            return -1;
        }
        ul_idle();
    }
}

int ul_getrandom(void *buffer, size_t length, unsigned int flags)
{
    uint64_t args[3];

    if (flags != 0) {
        return -1;
    }

    args[0] = (uint64_t)(uintptr_t)buffer;
    args[1] = (uint64_t)length;
    args[2] = 0;

    return (int)entropy_syscall_helper(SYS_GETRANDOM, args, 3);
}

int ul_read_text_file(const char *path, char *buffer, uint32_t capacity,
                      uint32_t *out_length)
{
    uint32_t length = 0;

    if (buffer == 0 || capacity == 0) {
        return -1;
    }

    if (vfs_read_file(&runtime_vfs, path, buffer, capacity - 1u, &length) !=
        0) {
        return -1;
    }

    buffer[length] = '\0';
    if (out_length != 0) {
        *out_length = length;
    }

    return 0;
}

int ul_write_text_file(const char *path, const char *text, uint32_t length)
{
    return vfs_write_file(&runtime_vfs, path, text, length);
}

int ul_copy_file(const char *source, const char *destination)
{
    char buffer[2048];
    uint32_t length = 0;

    if (ul_read_text_file(source, buffer, sizeof(buffer), &length) != 0) {
        return -1;
    }

    return ul_write_text_file(destination, buffer, length);
}

int ul_open_output(const char *path, int *out_fd)
{
    struct vfs_node *node;
    int descriptor = -1;

    if (path == 0 || out_fd == 0) {
        return -1;
    }
    if (vfs_open(&runtime_vfs, path, VFS_O_WRITE, &descriptor) != 0) {
        return -1;
    }

    node = vfs_lookup(&runtime_vfs, path);
    if (node != 0) {
        if (node->ops != 0 && node->ops->truncate != 0 &&
            node->ops->truncate(node, 0) != 0) {
            vfs_node_release(node);
            (void)vfs_close(&runtime_vfs, descriptor);
            return -1;
        }
        vfs_node_release(node);
    }

    *out_fd = descriptor;
    return 0;
}

const char *ul_cwd(void)
{
    if (current_process == 0) {
        return "/";
    }

    return current_process->cwd;
}

int ul_path_is_abs(const char *path)
{
    return path != 0 && path[0] == '/';
}

int ul_join_path(const char *base, const char *path, char *out)
{
    char combined[VFS_PATH_MAX * 2];

    if (out == 0) {
        return -1;
    }
    if (path == 0 || path[0] == '\0') {
        path = ".";
    }

    if (ul_path_is_abs(path) != 0) {
        return vfs_normalize_path(path, out);
    }

    copy_text(combined, base == 0 ? "/" : base, sizeof(combined));
    ul_strcat(combined, "/");
    ul_strcat(combined, path);

    return vfs_normalize_path(combined, out);
}

int ul_chdir(const char *path)
{
    char resolved[VFS_PATH_MAX];
    struct vfs_node *node;

    if (current_process == 0) {
        return -1;
    }
    if (path == 0 || path[0] == '\0') {
        path = "/";
    }
    if (ul_join_path(current_process->cwd, path, resolved) != 0) {
        return -1;
    }

    node = vfs_lookup(&runtime_vfs, resolved);
    if (node == 0 || node->type != VFS_NODE_DIR) {
        vfs_node_release(node);
        return -1;
    }

    copy_text(current_process->cwd, resolved, sizeof(current_process->cwd));
    vfs_node_release(node);
    return 0;
}
