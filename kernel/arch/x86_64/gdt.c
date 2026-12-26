#include "gdt.h"
#include "memutil.h"
#include "pmm.h"
#include "serial.h"
#include "uaccess.h"
#include "vmm.h"

#define GDT_ENTRY_COUNT 7
#define GDT_TSS_STACK_BYTES 16384
#define GDT_RING3_CODE_VIRT 0x0000010000000000ULL

struct tss_entry {
    uint32_t reserved0;
    uint64_t rsp0;
    uint64_t rsp1;
    uint64_t rsp2;
    uint64_t reserved1;
    uint64_t ist[7];
    uint64_t reserved2;
    uint16_t reserved3;
    uint16_t iomap_base;
} __attribute__((packed));

extern void gdt_flush(const struct gdt_pointer *pointer);
extern void tss_flush(uint16_t selector);
extern void ring3_gate(void);
extern void gdt_ring3_enter(uint64_t rip, uint64_t rsp);

uint64_t gdt_ring3_resume_rsp;
uint64_t gdt_ring3_resume_rip;

static struct gdt_entry gdt[GDT_ENTRY_COUNT] __attribute__((aligned(16)));
static struct gdt_pointer gdt_pointer;
static struct tss_entry tss __attribute__((aligned(16)));
static uint8_t tss_stack[GDT_TSS_STACK_BYTES] __attribute__((aligned(16)));
static uint64_t tss_stack_top;
static uint64_t ring3_user_va;
static uint64_t ring3_user_sp;
static uint64_t ring3_expected_rip;
static uint64_t ring3_stack_low;
static uint64_t ring3_stack_high;
static volatile uint32_t ring3_ok;
static volatile uint32_t ring3_fault_armed;
static uint64_t ring3_fault_recover_rip;
static uint64_t ring3_fault_recover_rsp;
static uint64_t ring3_fault_addr;
static uint64_t ring3_fault_error;
static uint32_t ring3_fault_hits;

#define GDT_FRAME_RIP 2U
#define GDT_FRAME_RSP 5U

static void gdt_set_entry(int index, uint32_t base, uint32_t limit,
                          uint8_t access, uint8_t granularity)
{
    gdt[index].base_low = (uint16_t)(base & 0xFFFF);
    gdt[index].base_middle = (uint8_t)((base >> 16) & 0xFF);
    gdt[index].base_high = (uint8_t)((base >> 24) & 0xFF);
    gdt[index].limit_low = (uint16_t)(limit & 0xFFFF);
    gdt[index].granularity = (uint8_t)(((limit >> 16) & 0x0F) | (granularity & 0xF0));
    gdt[index].access = access;
}

static void tss_init(void)
{
    uint64_t base = (uint64_t)(uintptr_t)&tss;
    uint64_t descriptor_high = (base >> 32) & 0xFFFFFFFFULL;

    memset(&tss, 0, sizeof(tss));

    tss_stack_top = (uint64_t)(uintptr_t)(tss_stack + sizeof(tss_stack));
    tss.rsp0 = tss_stack_top;
    tss.rsp1 = tss_stack_top;
    tss.rsp2 = tss_stack_top;
    tss.iomap_base = (uint16_t)sizeof(tss);

    gdt_set_entry(5, (uint32_t)(base & 0xFFFFFFFFULL),
                  (uint32_t)(sizeof(tss) - 1U), 0x89, 0x00);
    memcpy(&gdt[6], &descriptor_high, sizeof(descriptor_high));
}

void gdt_ap_load(void)
{
    gdt_flush(&gdt_pointer);
}

void gdt_init(void)
{
    gdt_set_entry(0, 0, 0, 0x00, 0x00);
    gdt_set_entry(1, 0, 0xFFFFF, 0x9A, 0xA0);
    gdt_set_entry(2, 0, 0xFFFFF, 0x92, 0xC0);
    gdt_set_entry(3, 0, 0xFFFFF, 0xF2, 0xC0);
    gdt_set_entry(4, 0, 0xFFFFF, 0xFA, 0xA0);

    tss_init();

    gdt_pointer.limit = (uint16_t)(sizeof(gdt) - 1);
    gdt_pointer.base = (uint64_t)(uintptr_t)&gdt[0];

    gdt_flush(&gdt_pointer);
    tss_flush(GDT_TSS_SELECTOR);
}

static int gdt_check_selectors(void)
{
    uint16_t cs;
    uint16_t ss;
    uint16_t tr;

    __asm__ volatile("mov %%cs, %0" : "=r"(cs));
    __asm__ volatile("mov %%ss, %0" : "=r"(ss));
    __asm__ volatile("str %0" : "=r"(tr));

    if (cs != GDT_KERNEL_CODE_SELECTOR || ss != GDT_KERNEL_DATA_SELECTOR) {
        return -1;
    }
    if (tr != GDT_TSS_SELECTOR) {
        return -1;
    }

    return 0;
}

static int gdt_check_descriptors(void)
{
    struct gdt_pointer loaded;
    uint64_t tss_base;
    uint64_t descriptor_high;
    uint32_t tss_limit;

    __asm__ volatile("sgdt %0" : "=m"(loaded));

    if (loaded.base != gdt_pointer.base || loaded.limit != gdt_pointer.limit) {
        return -1;
    }

    if ((gdt[1].access & 0x9A) != 0x9A ||
        (gdt[2].access & 0x92) != 0x92) {
        return -1;
    }

    if ((gdt[3].access & 0x60) != 0x60 ||
        (gdt[4].access & 0x60) != 0x60) {
        return -1;
    }

    if ((gdt[4].access & 0x18) != 0x18 ||
        (gdt[3].access & 0x18) != 0x10) {
        return -1;
    }

    if ((gdt[4].granularity & 0x20) == 0) {
        return -1;
    }

    memcpy(&descriptor_high, &gdt[6], sizeof(descriptor_high));

    tss_base = (uint64_t)gdt[5].base_low |
               ((uint64_t)gdt[5].base_middle << 16) |
               ((uint64_t)gdt[5].base_high << 24);
    tss_base |= ((descriptor_high & 0xFFFFFFFFULL) << 32);
    tss_limit = (uint32_t)gdt[5].limit_low |
                ((uint32_t)(gdt[5].granularity & 0x0F) << 16);

    if ((gdt[5].access & 0xFD) != 0x89) {
        return -1;
    }
    if (tss_base != (uint64_t)(uintptr_t)&tss) {
        return -1;
    }
    if (tss_limit != (uint32_t)(sizeof(tss) - 1U)) {
        return -1;
    }
    if (tss.rsp0 != tss_stack_top || tss.rsp0 == 0) {
        return -1;
    }
    if (tss.iomap_base != (uint16_t)sizeof(tss)) {
        return -1;
    }

    return 0;
}

void gdt_ring3_gate_c(uint64_t *frame)
{
    uintptr_t handler_sp = (uintptr_t)frame;
    uintptr_t stack_base = (uintptr_t)tss_stack;
    uintptr_t stack_end = (uintptr_t)(tss_stack + sizeof(tss_stack));
    uint64_t rip = frame[0];
    uint64_t cs = frame[1];
    uint64_t rsp = frame[3];
    uint64_t ss = frame[4];
    int ok = 1;

    if (cs != GDT_RING3_SELECTOR(GDT_USER_CODE_SELECTOR)) {
        ok = 0;
    }
    if (ss != GDT_RING3_SELECTOR(GDT_USER_DATA_SELECTOR)) {
        ok = 0;
    }
    if (rip != ring3_expected_rip) {
        ok = 0;
    }
    if (rsp < ring3_stack_low || rsp > ring3_stack_high) {
        ok = 0;
    }
    if (handler_sp < stack_base || handler_sp >= stack_end) {
        ok = 0;
    }

    ring3_ok = ok == 0 ? 0U : 1U;
}

static int gdt_ring3_selftest(void)
{
    uint64_t frame = pmm_alloc_frame();
    uint8_t *code;
    int ok;

    if (frame == 0) {
        return -1;
    }

    if (vmm_map_page(GDT_RING3_CODE_VIRT, frame,
                     VMM_FLAG_WRITABLE | VMM_FLAG_USER) != 0) {
        pmm_free_frame(frame);
        return -1;
    }

    code = (uint8_t *)(uintptr_t)GDT_RING3_CODE_VIRT;
    {
        uint64_t user_flags = uaccess_user_enter();

        memset(code, 0x90, VMM_PAGE_SIZE);
        code[0] = 0xCD;
        code[1] = 0x80;
        code[2] = 0xEB;
        code[3] = 0xFE;

        ring3_user_va = GDT_RING3_CODE_VIRT;
        ring3_user_sp = GDT_RING3_CODE_VIRT + VMM_PAGE_SIZE - 16U;
        ring3_expected_rip = GDT_RING3_CODE_VIRT + 2U;
        ring3_stack_low = GDT_RING3_CODE_VIRT;
        ring3_stack_high = GDT_RING3_CODE_VIRT + VMM_PAGE_SIZE;
        ring3_ok = 0;
        uaccess_user_leave(user_flags);
    }

    gdt_ring3_enter(GDT_RING3_CODE_VIRT, ring3_user_sp);

    ok = ring3_ok == 1U;

    vmm_unmap_page(GDT_RING3_CODE_VIRT);
    pmm_free_frame(frame);

    return ok == 0 ? -1 : 0;
}

static void emit_store_imm32(uint8_t *code, size_t *offset, uint64_t address,
                             uint32_t value)
{
    code[(*offset)++] = 0x48;
    code[(*offset)++] = 0xB8;
    memcpy(&code[*offset], &address, sizeof(address));
    *offset += sizeof(address);
    code[(*offset)++] = 0x48;
    code[(*offset)++] = 0xC7;
    code[(*offset)++] = 0x00;
    memcpy(&code[*offset], &value, sizeof(value));
    *offset += sizeof(value);
}

static void emit_load_imm64(uint8_t *code, size_t *offset, uint64_t value)
{
    code[(*offset)++] = 0x48;
    code[(*offset)++] = 0xB8;
    memcpy(&code[*offset], &value, sizeof(value));
    *offset += sizeof(value);
}

int gdt_ring3_fault_recover(uint64_t *frame, uint64_t addr,
                            uint64_t error_code)
{
    if (ring3_fault_armed == 0 || frame == 0) {
        return -1;
    }

    ring3_fault_addr = addr;
    ring3_fault_error = error_code;
    ring3_fault_hits++;

    frame[GDT_FRAME_RIP] = ring3_fault_recover_rip;
    frame[GDT_FRAME_RSP] = ring3_fault_recover_rsp;
    return 0;
}

int gdt_ring3_fault_probe(uint64_t target, int kind, uint64_t *fault_addr,
                          uint64_t *fault_error)
{
    uint64_t frame = pmm_alloc_frame();
    uint64_t code_virt = GDT_RING3_CODE_VIRT;
    uint64_t int_offset;
    uint8_t *code;
    size_t offset = 0;
    int ok;

    if (frame == 0) {
        return -1;
    }

    if (vmm_map_page(code_virt, frame,
                     VMM_FLAG_WRITABLE | VMM_FLAG_USER) != 0) {
        pmm_free_frame(frame);
        return -1;
    }

    code = (uint8_t *)(uintptr_t)code_virt;
    {
        uint64_t user_flags = uaccess_user_enter();

        memset(code, 0x90, VMM_PAGE_SIZE);

        if (kind == GDT_RING3_FAULT_WRITE) {
            emit_store_imm32(code, &offset, target, 0xFA017E5AU);
        } else if (kind == GDT_RING3_FAULT_READ) {
            emit_load_imm64(code, &offset, target);
            code[offset++] = 0x48;
            code[offset++] = 0x8B;
            code[offset++] = 0x00;
        } else if (kind == GDT_RING3_FAULT_FETCH) {
            if (vmm_nx_supported() == 0) {
                uaccess_user_leave(user_flags);
                vmm_unmap_page(code_virt);
                pmm_free_frame(frame);
                return -1;
            }
            emit_load_imm64(code, &offset, target);
            code[offset++] = 0xFF;
            code[offset++] = 0xE0;
        } else {
            uaccess_user_leave(user_flags);
            vmm_unmap_page(code_virt);
            pmm_free_frame(frame);
            return -1;
        }

        int_offset = offset;
        code[offset++] = 0xCD;
        code[offset++] = 0x80;
        code[offset++] = 0xEB;
        code[offset++] = 0xFE;

        ring3_user_va = code_virt;
        ring3_user_sp = code_virt + VMM_PAGE_SIZE - 16U;
        ring3_expected_rip = code_virt + int_offset + 2U;
        ring3_stack_low = code_virt;
        ring3_stack_high = code_virt + VMM_PAGE_SIZE;
        ring3_ok = 0;

        ring3_fault_recover_rip = code_virt + int_offset;
        ring3_fault_recover_rsp = ring3_user_sp;
        ring3_fault_addr = 0;
        ring3_fault_error = 0;
        ring3_fault_hits = 0;
        ring3_fault_armed = 1;
        uaccess_user_leave(user_flags);
    }

    gdt_ring3_enter(code_virt, ring3_user_sp);

    ring3_fault_armed = 0;
    ok = ring3_ok == 1U && ring3_fault_hits == 1U &&
         (ring3_fault_error & 4ULL) != 0 && ring3_fault_addr == target;

    if (fault_addr != 0) {
        *fault_addr = ring3_fault_addr;
    }
    if (fault_error != 0) {
        *fault_error = ring3_fault_error;
    }

    vmm_unmap_page(code_virt);
    pmm_free_frame(frame);

    return ok == 0 ? -1 : 0;
}

int gdt_ring3_demand_test(uint64_t data_virt)
{
    uint64_t frame = pmm_alloc_frame();
    uint64_t code_virt = GDT_RING3_CODE_VIRT;
    uint64_t int_offset;
    uint8_t *code;
    size_t offset = 0;
    int ok;

    if (frame == 0) {
        return -1;
    }

    if (vmm_map_page(code_virt, frame,
                     VMM_FLAG_WRITABLE | VMM_FLAG_USER) != 0) {
        pmm_free_frame(frame);
        return -1;
    }

    code = (uint8_t *)(uintptr_t)code_virt;
    {
        uint64_t user_flags = uaccess_user_enter();

        memset(code, 0x90, VMM_PAGE_SIZE);

        emit_store_imm32(code, &offset, data_virt, 0x5A5A5A5AU);
        emit_store_imm32(code, &offset, data_virt + VMM_PAGE_SIZE,
                         0x0A5A5A5AU);

        int_offset = offset;
        code[offset++] = 0xCD;
        code[offset++] = 0x80;
        code[offset++] = 0xEB;
        code[offset++] = 0xFE;

        ring3_user_va = code_virt;
        ring3_user_sp = code_virt + VMM_PAGE_SIZE - 16U;
        ring3_expected_rip = code_virt + int_offset + 2U;
        ring3_stack_low = code_virt;
        ring3_stack_high = code_virt + VMM_PAGE_SIZE;
        ring3_ok = 0;
        uaccess_user_leave(user_flags);
    }

    gdt_ring3_enter(code_virt, ring3_user_sp);

    ok = ring3_ok == 1U;

    vmm_unmap_page(code_virt);
    pmm_free_frame(frame);

    return ok == 0 ? -1 : 0;
}

int gdt_selftest(void)
{
    if (gdt_check_selectors() != 0 || gdt_check_descriptors() != 0) {
        serial_puts("RBOS_L1_GDT_DESCRIPTOR_FAIL\n");
        return -1;
    }

    serial_puts("RBOS_L1_GDT_DESCRIPTORS_OK\n");
    serial_puts("RBOS_L1_TSS_LOADED_OK SELECTOR=");
    serial_write_hex(GDT_TSS_SELECTOR);
    serial_puts(" RSP0=");
    serial_write_hex(tss.rsp0);
    serial_puts("\n");

    if (gdt_ring3_selftest() != 0) {
        serial_puts("RBOS_L1_GDT_RING3_FAIL\n");
        return -1;
    }

    serial_puts("RBOS_L1_GDT_RING3_OK CS=");
    serial_write_hex(GDT_RING3_SELECTOR(GDT_USER_CODE_SELECTOR));
    serial_puts(" SS=");
    serial_write_hex(GDT_RING3_SELECTOR(GDT_USER_DATA_SELECTOR));
    serial_puts("\n");
    serial_puts("RBOS_L1_GDT_TSS_OK\n");

    return 0;
}
