#include "userland.h"

#include "coreutils.h"
#include "desktop.h"
#include "dynlink_selftest.h"
#include "elf_selftest.h"
#include "mmap.h"
#include "sh.h"
#include "uaccess.h"
#include "ulib.h"

#define USERLAND_RC_CAPACITY 2048
#define USERLAND_IDLE_TICKS 500
#define USERLAND_DESKTOP_IDLE_TICKS 1500

static const char fallback_rc[] =
    "echo RBOS_L6_RC_BEGIN\n"
    "pwd\n"
    "uname\n"
    "ls /initrd\n"
    "cat /initrd/etc/motd\n"
    "mkdir -p /tmp/rbos\n"
    "echo sovereign userland online > /tmp/rbos/hello.txt\n"
    "cat /tmp/rbos/hello.txt\n"
    "wc /tmp/rbos/hello.txt\n"
    "ls -l /tmp/rbos\n"
    "cp /tmp/rbos/hello.txt /tmp/rbos/copy.txt\n"
    "cat /tmp/rbos/copy.txt\n"
    "mv /tmp/rbos/copy.txt /tmp/rbos/moved.txt\n"
    "cat /tmp/rbos/moved.txt\n"
    "rm /tmp/rbos/moved.txt\n"
    "touch /tmp/rbos/touch.txt\n"
    "head -n 1 /tmp/rbos/hello.txt\n"
    "ls /tmp/rbos\n"
    "echo RBOS_L6_COREUTILS_OK\n"
    "echo RBOS_L6_RC_END\n";

void userland_boot(void)
{
    char script[USERLAND_RC_CAPACITY];
    uint32_t length = 0;
    const char *source = "builtin";
    struct ul_process *init;
    struct ul_process *shell;
    int status;

    if (ul_runtime_init() != 0) {
        ul_out_line("RBOS_L6_INIT_FAIL runtime");
        return;
    }

    {
        struct mmap_space *space = mmap_current_space_get();
        uint8_t *page = 0;
        uint8_t random_bytes[32];
        uint64_t random_checksum = 0;
        int random_status = -1;

        if (space != 0) {
            page = (uint8_t *)mmap_anon(
                space, MMAP_PAGE_SIZE,
                MMAP_PROT_READ | MMAP_PROT_WRITE | MMAP_MAP_ANONYMOUS |
                    MMAP_MAP_PRIVATE);
        }
        if (page != 0) {
            random_status = ul_getrandom(page, sizeof(random_bytes), 0u);
            if (random_status == (int)sizeof(random_bytes) &&
                copy_from_user(random_bytes, page, sizeof(random_bytes)) != 0) {
                random_status = -1;
            }
            (void)mmap_unmap(space, page, MMAP_PAGE_SIZE);
        }

        if (random_status == (int)sizeof(random_bytes)) {
            for (uint32_t index = 0; index < sizeof(random_bytes); ++index) {
                random_checksum =
                    (random_checksum * 1099511628211ULL) ^
                    (uint64_t)random_bytes[index];
            }
            ul_out_str("RBOS_L6_GETRANDOM_OK BYTES=");
            ul_out_size((uint64_t)random_status);
            ul_out_str(" CHECKSUM=");
            ul_out_hex(random_checksum);
            ul_out_line("");
        } else {
            ul_out_line("RBOS_L6_GETRANDOM_FAIL");
        }
    }

    (void)elf_selftest();
    (void)dynlink_selftest();

    if (uaccess_smap_supported() != 0) {
        if (uaccess_smap_verify() == 0) {
            ul_out_line("RBOS_L6_VMGUARD_SMAP_LIFETIME_FAIL");
        } else {
            ul_out_line("RBOS_L6_VMGUARD_SMAP_LIFETIME_OK CR4_SMAP=1");
        }
    } else {
        ul_out_line("RBOS_L6_VMGUARD_SMAP_LIFETIME_SKIP");
    }

    init = ul_process_register("init", 0);
    if (init == 0) {
        ul_out_line("RBOS_L6_INIT_FAIL process");
        return;
    }
    ul_process_set_current(init);

    ul_out_str("RBOS_L6_INIT_OK PID=");
    ul_out_size((uint64_t)init->pid);
    ul_out_line("");

    ul_out_str("RBOS_L6_VFS_OK MOUNTS=");
    ul_out_size((uint64_t)ul_vfs()->stats.mounts);
    ul_out_line("");

    shell = ul_process_register("sh", init->pid);
    if (shell == 0) {
        ul_out_line("RBOS_L6_INIT_FAIL shell");
        ul_process_exit(init, 1);
        return;
    }

    if (ul_read_text_file(UL_RC_PATH, script, sizeof(script), &length) == 0) {
        source = "initrd";
    } else {
        ul_strncpy(script, fallback_rc, sizeof(script));
        length = (uint32_t)(sizeof(fallback_rc) - 1u);
    }

    ul_out_str("RBOS_L6_RC_SOURCE=");
    ul_out_line(source);
    ul_out_line("RBOS_L6_SH_RC_BEGIN");

    ul_process_set_current(shell);
    status = sh_run_script(shell, script, length);
    ul_process_set_current(init);

    ul_out_line("RBOS_L6_SH_RC_END");
    if (status == 0) {
        ul_out_line("RBOS_L6_COREUTILS_OK");
    } else {
        ul_out_str("RBOS_L6_COREUTILS_FAIL STATUS=");
        ul_out_int(status);
        ul_out_line("");
    }

    {
        int desktop_status = desktop_boot();
        uint64_t idle_ticks = desktop_status == 0
                                  ? USERLAND_DESKTOP_IDLE_TICKS
                                  : USERLAND_IDLE_TICKS;

        ul_out_line("RBOS_L6_SHELL_READY");
        ul_out_line("SHELL_READY");

        ul_process_set_current(shell);
        (void)sh_interactive(shell, idle_ticks);
    }
    ul_out_line("RBOS_L6_SHELL_EXIT");

    ul_process_exit(shell, 0);
    ul_process_set_current(init);
    ul_out_line("RBOS_L6_BOOT_OK");
    ul_process_exit(init, status);
}
