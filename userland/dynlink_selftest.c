#include "dynlink_selftest.h"

#include "dlinker.h"
#include "uaccess.h"
#include "ulib.h"

#define DYNLINK_MAIN_PATH "/initrd/bin/dl_app.elf"
#define DYNLINK_LIBRARY_NAME "libgreet.so"
#define DYNLINK_EXPECTED_RESULT 0x52425344u

static int dynlink_fail(const char *stage)
{
    ul_out_str("RBOS_L6_DYN_LINKER_FAIL ");
    ul_out_line(stage);
    return -1;
}

static int dynlink_selftest_impl(void)
{
    static struct dl_context context;
    struct dl_object *main_object;
    struct dl_object *library;
    const struct dl_rela64 *jump_relocations;
    uint64_t resolved_address = 0;
    uint64_t slot_address;
    uint64_t pending_value;
    uint64_t relocated_value;
    uint64_t bound_value;
    int (*entry)(void);
    int result;

    if (dl_context_init(&context) != 0) {
        return dynlink_fail("init");
    }
    if (dl_load_main(&context, DYNLINK_MAIN_PATH) != 0) {
        return dynlink_fail("load");
    }
    if (context.main_index < 0 ||
        context.main_index >= context.object_count) {
        return dynlink_fail("main");
    }

    main_object = &context.objects[context.main_index];
    library = dl_find_object(&context, DYNLINK_LIBRARY_NAME);
    if (library == 0) {
        return dynlink_fail("needed");
    }
    if (main_object->needed_count == 0) {
        return dynlink_fail("no-needed");
    }
    if (main_object->dynamic_addr == 0 || main_object->jmprel == 0 ||
        main_object->pltrelsz < sizeof(struct dl_rela64) ||
        main_object->pltgot == 0) {
        return dynlink_fail("dynamic");
    }

    jump_relocations =
        (const struct dl_rela64 *)(uintptr_t)main_object->jmprel;
    if (DL_ELF64_R_TYPE(jump_relocations[0].r_info) != DL_R_JUMP_SLOT) {
        return dynlink_fail("plt-type");
    }
    if (dl_lookup(&context, "dl_greet", &resolved_address, 0) != 0) {
        return dynlink_fail("symbol");
    }

    slot_address = main_object->bias + jump_relocations[0].r_offset;
    pending_value = *(volatile uint64_t *)(uintptr_t)slot_address;

    ul_out_str("RBOS_L6_DYN_RELOC_PARSE_OK OBJECTS=");
    ul_out_size((uint64_t)context.object_count);
    ul_out_str(" ENTRY=");
    ul_out_hex(main_object->entry);
    ul_out_line("");

    ul_out_str("RBOS_L6_DYN_SHARED_LOAD_OK SONAME=");
    ul_out_str(library->soname);
    ul_out_str(" BASE=");
    ul_out_hex(library->bias);
    ul_out_str(" NEEDED=");
    ul_out_size((uint64_t)main_object->needed_count);
    ul_out_line("");

    if (dl_relocate_all(&context) != 0) {
        return dynlink_fail("relocate");
    }
    relocated_value = *(volatile uint64_t *)(uintptr_t)slot_address;
    if (relocated_value == resolved_address) {
        return dynlink_fail("eager-plt");
    }
    if (relocated_value != pending_value + main_object->bias) {
        return dynlink_fail("lazy-stub");
    }
    if (relocated_value < main_object->load_start ||
        relocated_value >= main_object->load_end) {
        return dynlink_fail("lazy-range");
    }
    if (main_object->lazy_plt == 0) {
        return dynlink_fail("lazy-flag");
    }

    ul_out_str("RBOS_L6_DYN_LAZY_PENDING_OK SLOT=");
    ul_out_hex(slot_address);
    ul_out_str(" VALUE=");
    ul_out_hex(relocated_value);
    ul_out_line("");

    ul_out_str("RBOS_L6_DYN_RELOC_OK COPIES=");
    ul_out_size((uint64_t)context.copies);
    ul_out_line("");

    entry = (int (*)(void))(uintptr_t)main_object->entry;
    result = entry();
    if ((uint32_t)result != DYNLINK_EXPECTED_RESULT) {
        ul_out_str("RBOS_L6_DYN_LINKER_FAIL result=");
        ul_out_hex((uint64_t)(uint32_t)result);
        ul_out_line("");
        return -1;
    }

    bound_value = *(volatile uint64_t *)(uintptr_t)slot_address;
    if (bound_value != resolved_address) {
        return dynlink_fail("lazy-got");
    }
    if (context.resolver_calls == 0) {
        return dynlink_fail("resolver");
    }

    ul_out_str("RBOS_L6_DYN_LAZY_BIND_OK RESOLVES=");
    ul_out_size((uint64_t)context.resolver_calls);
    ul_out_str(" GOT=");
    ul_out_hex(bound_value);
    ul_out_line("");

    if (dl_destroy(&context) != 0) {
        return dynlink_fail("destroy");
    }

    ul_out_line("RBOS_L6_DYN_LINKER_OK");
    return 0;
}

int dynlink_selftest(void)
{
    uint64_t flags = uaccess_user_enter();
    int result = dynlink_selftest_impl();

    uaccess_user_leave(flags);
    return result;
}
