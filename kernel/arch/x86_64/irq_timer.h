#ifndef RBOS_X86_64_IRQ_TIMER_H
#define RBOS_X86_64_IRQ_TIMER_H

#include <stdint.h>

#define IRQ_TIMER_HZ 100U
#define IRQ_TIMER_IRQ 0U

void irq_timer_account(uint64_t vector);
uint64_t irq_timer_ticks(void);
uint64_t irq_timer_irq_count(uint32_t irq);
void irq_timer_reset_counters(void);
int irq_timer_selftest(void);

#endif
