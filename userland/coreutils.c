#include "coreutils.h"

static int resolve_path(struct ul_process *process, const char *path,
                        char *out)
{
    const char *base = process != 0 ? process->cwd : "/";

    return ul_join_path(base, path, out);
}

static void report_error(const char *command, const char *path)
{
    ul_err(command);
    ul_err(path);
}

static int cmd_echo(struct ul_process *process, int argc, char **argv)
{
    int newline = 1;
    int start = 1;

    (void)process;

    if (argc > 1 && ul_streq(argv[1], "-n")) {
        newline = 0;
        start = 2;
    }

    for (int index = start; index < argc; ++index) {
        if (index > start) {
            ul_out_char(' ');
        }
        ul_out_str(argv[index]);
    }
    if (newline != 0) {
        ul_out_char('\n');
    }

    return 0;
}

static int cmd_cat(struct ul_process *process, int argc, char **argv)
{
    char buffer[512];
    int status = 0;

    if (argc < 2) {
        report_error("cat:", "missing operand");
        return 1;
    }

    for (int index = 1; index < argc; ++index) {
        char path[VFS_PATH_MAX];
        int descriptor = -1;

        if (resolve_path(process, argv[index], path) != 0 ||
            vfs_open(ul_vfs(), path, VFS_O_READ, &descriptor) != 0) {
            report_error("cat:", argv[index]);
            status = 1;
            continue;
        }

        for (;;) {
            uint32_t length = 0;

            if (vfs_read_fd(ul_vfs(), descriptor, buffer, sizeof(buffer),
                            &length) != 0 ||
                length == 0) {
                break;
            }
            ul_out_write(buffer, length);
        }
        (void)vfs_close(ul_vfs(), descriptor);
    }

    return status;
}

static int cmd_ls(struct ul_process *process, int argc, char **argv)
{
    char path[VFS_PATH_MAX];
    struct vfs_dirent entries[32];
    uint32_t count = 0;
    uint32_t shown = 0;
    int long_format = 0;
    const char *target = ".";

    for (int index = 1; index < argc; ++index) {
        if (ul_streq(argv[index], "-l")) {
            long_format = 1;
        } else {
            target = argv[index];
        }
    }

    if (resolve_path(process, target, path) != 0) {
        report_error("ls:", target);
        return 1;
    }

    if (vfs_list(ul_vfs(), path, entries, 32, &count) != 0) {
        struct vfs_stat info;

        if (vfs_stat(ul_vfs(), path, &info) != 0) {
            report_error("ls:", target);
            return 1;
        }
        if (long_format != 0) {
            ul_out_char(info.type == VFS_NODE_DIR ? 'd' : '-');
            ul_out_char(' ');
            ul_out_size(info.size);
            ul_out_char(' ');
        }
        ul_out_str(target);
        if (info.type == VFS_NODE_DIR) {
            ul_out_char('/');
        }
        ul_out_char('\n');
        return 0;
    }

    if (count > 32) {
        shown = 32;
    } else {
        shown = count;
    }

    for (uint32_t index = 0; index < shown; ++index) {
        if (long_format != 0) {
            ul_out_char(entries[index].type == VFS_NODE_DIR ? 'd' : '-');
            ul_out_char(' ');
            ul_out_size(entries[index].size);
            ul_out_char(' ');
            ul_out_str(entries[index].name);
            if (entries[index].type == VFS_NODE_DIR) {
                ul_out_char('/');
            }
            ul_out_char('\n');
        } else {
            ul_out_str(entries[index].name);
            if (entries[index].type == VFS_NODE_DIR) {
                ul_out_char('/');
            }
            if (index + 1 < shown) {
                ul_out_str("  ");
            }
        }
    }
    if (long_format == 0) {
        ul_out_char('\n');
    }

    return 0;
}

static int cmd_pwd(struct ul_process *process, int argc, char **argv)
{
    (void)argc;
    (void)argv;

    ul_out_line(process != 0 ? process->cwd : "/");
    return 0;
}

static int cmd_mkdir(struct ul_process *process, int argc, char **argv)
{
    int parents = 0;
    int status = 0;
    int start = 1;

    if (argc > 1 && ul_streq(argv[1], "-p")) {
        parents = 1;
        start = 2;
    }
    if (start >= argc) {
        report_error("mkdir:", "missing operand");
        return 1;
    }

    for (int index = start; index < argc; ++index) {
        char path[VFS_PATH_MAX];

        if (resolve_path(process, argv[index], path) != 0) {
            status = 1;
            continue;
        }
        if (parents != 0) {
            if (vfs_mkdir_p(ul_vfs(), path, 0755u) != 0) {
                report_error("mkdir:", argv[index]);
                status = 1;
            }
        } else if (vfs_mkdir(ul_vfs(), path, 0755u) != 0) {
            report_error("mkdir:", argv[index]);
            status = 1;
        }
    }

    return status;
}

static int cmd_rm(struct ul_process *process, int argc, char **argv)
{
    int force = 0;
    int status = 0;
    int start = 1;

    if (argc > 1 && ul_streq(argv[1], "-f")) {
        force = 1;
        start = 2;
    }
    if (start >= argc) {
        report_error("rm:", "missing operand");
        return 1;
    }

    for (int index = start; index < argc; ++index) {
        char path[VFS_PATH_MAX];

        if (resolve_path(process, argv[index], path) != 0 ||
            vfs_unlink(ul_vfs(), path) != 0) {
            if (force == 0) {
                report_error("rm:", argv[index]);
                status = 1;
            }
        }
    }

    return status;
}

static int cmd_touch(struct ul_process *process, int argc, char **argv)
{
    int status = 0;

    if (argc < 2) {
        report_error("touch:", "missing operand");
        return 1;
    }

    for (int index = 1; index < argc; ++index) {
        char path[VFS_PATH_MAX];

        if (resolve_path(process, argv[index], path) != 0 ||
            vfs_create(ul_vfs(), path, 0644u) != 0) {
            report_error("touch:", argv[index]);
            status = 1;
        }
    }

    return status;
}

static int cmd_wc(struct ul_process *process, int argc, char **argv)
{
    int status = 0;

    if (argc < 2) {
        report_error("wc:", "missing operand");
        return 1;
    }

    for (int index = 1; index < argc; ++index) {
        char path[VFS_PATH_MAX];
        char buffer[512];
        uint64_t bytes = 0;
        uint64_t lines = 0;
        uint64_t words = 0;
        int in_word = 0;
        int descriptor = -1;

        if (resolve_path(process, argv[index], path) != 0 ||
            vfs_open(ul_vfs(), path, VFS_O_READ, &descriptor) != 0) {
            report_error("wc:", argv[index]);
            status = 1;
            continue;
        }

        for (;;) {
            uint32_t length = 0;

            if (vfs_read_fd(ul_vfs(), descriptor, buffer, sizeof(buffer),
                            &length) != 0 ||
                length == 0) {
                break;
            }

            for (uint32_t offset = 0; offset < length; ++offset) {
                char value = buffer[offset];

                bytes++;
                if (value == '\n') {
                    lines++;
                }
                if (ul_isspace((int)(unsigned char)value)) {
                    in_word = 0;
                } else if (in_word == 0) {
                    in_word = 1;
                    words++;
                }
            }
        }
        (void)vfs_close(ul_vfs(), descriptor);

        ul_out_size(lines);
        ul_out_char(' ');
        ul_out_size(words);
        ul_out_char(' ');
        ul_out_size(bytes);
        ul_out_char(' ');
        ul_out_line(argv[index]);
    }

    return status;
}

static int cmd_uname(struct ul_process *process, int argc, char **argv)
{
    (void)process;
    (void)argc;
    (void)argv;

    ul_out_line("Redblue Sovereign OS rbos 0.1.0 x86_64");
    return 0;
}

static int cmd_cp(struct ul_process *process, int argc, char **argv)
{
    char source[VFS_PATH_MAX];
    char destination[VFS_PATH_MAX];

    if (argc < 3) {
        report_error("cp:", "missing operand");
        return 1;
    }
    if (resolve_path(process, argv[1], source) != 0 ||
        resolve_path(process, argv[2], destination) != 0 ||
        ul_copy_file(source, destination) != 0) {
        report_error("cp:", argv[1]);
        return 1;
    }

    return 0;
}

static int cmd_mv(struct ul_process *process, int argc, char **argv)
{
    char source[VFS_PATH_MAX];
    char destination[VFS_PATH_MAX];

    if (argc < 3) {
        report_error("mv:", "missing operand");
        return 1;
    }
    if (resolve_path(process, argv[1], source) != 0 ||
        resolve_path(process, argv[2], destination) != 0 ||
        ul_copy_file(source, destination) != 0 ||
        vfs_unlink(ul_vfs(), source) != 0) {
        report_error("mv:", argv[1]);
        return 1;
    }

    return 0;
}

static int cmd_head(struct ul_process *process, int argc, char **argv)
{
    int count = 10;
    int start = 1;
    char path[VFS_PATH_MAX];
    char buffer[512];
    int descriptor = -1;
    int written = 0;

    if (argc > 2 && ul_streq(argv[1], "-n")) {
        count = ul_atoi(argv[2]);
        start = 3;
    }
    if (start >= argc) {
        report_error("head:", "missing operand");
        return 1;
    }
    if (count < 0) {
        count = 0;
    }

    if (resolve_path(process, argv[start], path) != 0 ||
        vfs_open(ul_vfs(), path, VFS_O_READ, &descriptor) != 0) {
        report_error("head:", argv[start]);
        return 1;
    }

    while (written < count) {
        uint32_t length = 0;

        if (vfs_read_fd(ul_vfs(), descriptor, buffer, sizeof(buffer),
                        &length) != 0 ||
            length == 0) {
            break;
        }

        for (uint32_t offset = 0; offset < length && written < count; ++offset) {
            ul_out_char(buffer[offset]);
            if (buffer[offset] == '\n') {
                written++;
            }
        }
    }
    (void)vfs_close(ul_vfs(), descriptor);

    return 0;
}

static int cmd_true(struct ul_process *process, int argc, char **argv)
{
    (void)process;
    (void)argc;
    (void)argv;
    return 0;
}

static int cmd_false(struct ul_process *process, int argc, char **argv)
{
    (void)process;
    (void)argc;
    (void)argv;
    return 1;
}

static int cmd_clear(struct ul_process *process, int argc, char **argv)
{
    (void)process;
    (void)argc;
    (void)argv;

    ul_out_str("\033[2J\033[H");
    return 0;
}

static int cmd_help(struct ul_process *process, int argc, char **argv)
{
    (void)process;
    (void)argc;
    (void)argv;

    ul_coreutils_help();
    return 0;
}

const struct ul_command ul_commands[] = {
    { "cat", cmd_cat, "print files to standard output" },
    { "clear", cmd_clear, "clear the terminal" },
    { "cp", cmd_cp, "copy a file" },
    { "echo", cmd_echo, "print arguments" },
    { "false", cmd_false, "return failure" },
    { "head", cmd_head, "print the first lines of a file" },
    { "help", cmd_help, "list userland commands" },
    { "ls", cmd_ls, "list directory entries" },
    { "mkdir", cmd_mkdir, "create directories" },
    { "mv", cmd_mv, "move a file" },
    { "pwd", cmd_pwd, "print the working directory" },
    { "rm", cmd_rm, "remove files" },
    { "touch", cmd_touch, "create empty files" },
    { "true", cmd_true, "return success" },
    { "uname", cmd_uname, "print system identity" },
    { "wc", cmd_wc, "count lines, words and bytes" }
};

const unsigned int ul_command_count =
    (unsigned int)(sizeof(ul_commands) / sizeof(ul_commands[0]));

int ul_coreutils_run(struct ul_process *process, const char *name, int argc,
                     char **argv)
{
    for (unsigned int index = 0; index < ul_command_count; ++index) {
        if (ul_streq(ul_commands[index].name, name)) {
            return ul_commands[index].run(process, argc, argv);
        }
    }

    return -2;
}

void ul_coreutils_help(void)
{
    ul_out_line("Sovereign userland commands:");

    for (unsigned int index = 0; index < ul_command_count; ++index) {
        ul_out_str("  ");
        ul_out_str(ul_commands[index].name);
        ul_out_str(" - ");
        ul_out_line(ul_commands[index].help);
    }
}
