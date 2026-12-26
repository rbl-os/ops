#include "sh.h"

#include "coreutils.h"

#define SH_MAX_ARGS 24
#define SH_TOKEN_MAX 128
#define SH_LINE_MAX 256
#define SH_PROMPT "rbos# "

static int tokenize(char *line, char tokens[SH_MAX_ARGS][SH_TOKEN_MAX],
                    char **argv, int *out_argc)
{
    int argc = 0;
    size_t index = 0;

    while (line[index] != '\0') {
        size_t length = 0;
        int quote = 0;
        int started = 0;

        while (ul_isspace((int)(unsigned char)line[index])) {
            ++index;
        }
        if (line[index] == '\0' || line[index] == '#') {
            break;
        }
        if (argc >= SH_MAX_ARGS) {
            break;
        }

        while (line[index] != '\0') {
            char value = line[index];

            if (quote == 0 && ul_isspace((int)(unsigned char)value)) {
                break;
            }
            if (quote == 0 && value == '>') {
                break;
            }
            if (quote == 0 && (value == '"' || value == '\'')) {
                quote = value;
                started = 1;
                ++index;
                continue;
            }
            if (quote != 0 && value == quote) {
                quote = 0;
                ++index;
                continue;
            }
            if (value == '\\' && line[index + 1] != '\0') {
                ++index;
                value = line[index];
            }
            if (length + 1 < SH_TOKEN_MAX) {
                tokens[argc][length++] = value;
                started = 1;
            }
            ++index;
        }

        tokens[argc][length] = '\0';
        if (length > 0 || started != 0) {
            argv[argc] = tokens[argc];
            ++argc;
        }

        if (line[index] == '>') {
            if (argc >= SH_MAX_ARGS) {
                break;
            }
            tokens[argc][0] = '>';
            tokens[argc][1] = '\0';
            argv[argc] = tokens[argc];
            ++argc;
            ++index;
        }
    }

    argv[argc] = 0;
    *out_argc = argc;
    return 0;
}

int sh_run_line(struct ul_process *process, char *line)
{
    char tokens[SH_MAX_ARGS][SH_TOKEN_MAX];
    char *argv[SH_MAX_ARGS + 1];
    char redirect[VFS_PATH_MAX];
    int argc = 0;
    int has_redirect = 0;
    int descriptor = -1;
    int status;

    if (tokenize(line, tokens, argv, &argc) != 0 || argc == 0) {
        return 0;
    }

    for (int index = 0; index < argc; ++index) {
        if (ul_streq(argv[index], ">")) {
            if (index + 1 >= argc) {
                ul_err("redirection requires a file name");
                return 1;
            }
            ul_strncpy(redirect, argv[index + 1], sizeof(redirect));
            has_redirect = 1;
            argc = index;
            argv[argc] = 0;
            break;
        }
    }

    if (argc == 0) {
        ul_err("missing command");
        return 1;
    }

    if (ul_streq(argv[0], "exit")) {
        return -1;
    }

    if (ul_streq(argv[0], "cd")) {
        const char *target = argc > 1 ? argv[1] : "/";

        if (ul_chdir(target) != 0) {
            ul_err("cd: no such directory");
            return 1;
        }
        return 0;
    }

    if (has_redirect != 0) {
        char path[VFS_PATH_MAX];

        if (ul_join_path(process != 0 ? process->cwd : "/", redirect, path) !=
                0 ||
            ul_open_output(path, &descriptor) != 0) {
            ul_err("cannot open redirection target");
            return 1;
        }
        ul_set_stdout_fd(descriptor);
    }

    status = ul_coreutils_run(process, argv[0], argc, argv);
    if (status == -2) {
        ul_out_str(argv[0]);
        ul_out_line(": not found");
        status = 127;
    }

    if (descriptor >= 0) {
        (void)vfs_close(ul_vfs(), descriptor);
        ul_set_stdout_fd(-1);
    }

    return status;
}

int sh_run_script(struct ul_process *process, const char *script,
                  uint32_t length)
{
    char line[SH_LINE_MAX];
    uint32_t index = 0;
    int status = 0;

    while (index < length) {
        uint32_t used = 0;

        while (index < length && script[index] != '\n') {
            if (used + 1 < sizeof(line)) {
                line[used++] = script[index];
            }
            ++index;
        }
        if (index < length && script[index] == '\n') {
            ++index;
        }

        line[used] = '\0';
        if (used > 0 && line[used - 1] == '\r') {
            line[used - 1] = '\0';
        }

        status = sh_run_line(process, line);
        if (status == -1) {
            return 0;
        }
    }

    return status;
}

int sh_interactive(struct ul_process *process, uint64_t idle_ticks)
{
    char line[SH_LINE_MAX];

    for (;;) {
        size_t length = 0;
        int timed_out = 0;

        ul_out_str(SH_PROMPT);

        for (;;) {
            int value = ul_getc_timeout(idle_ticks);

            if (value < 0) {
                timed_out = 1;
                break;
            }
            if (value == '\r' || value == '\n') {
                ul_out_char('\n');
                break;
            }
            if (value == 127 || value == 8) {
                if (length > 0) {
                    --length;
                    ul_out_str("\b \b");
                }
                continue;
            }
            if (value == 3) {
                ul_out_str("^C\n");
                length = 0;
                break;
            }
            if (value == 4 && length == 0) {
                ul_out_char('\n');
                return 0;
            }
            if (value >= 32 && length + 1 < sizeof(line)) {
                line[length++] = (char)value;
                ul_out_char((char)value);
            }
        }

        line[length] = '\0';
        if (timed_out != 0) {
            ul_out_char('\n');
            return 0;
        }
        if (length == 0) {
            continue;
        }
        if (sh_run_line(process, line) == -1) {
            return 0;
        }
    }
}
