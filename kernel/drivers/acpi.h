#ifndef RBOS_DRIVERS_ACPI_H
#define RBOS_DRIVERS_ACPI_H

#include <stdint.h>

#define ACPI_TABLE_MAX_LENGTH (1024u * 1024u)

int acpi_init(void);
uint64_t acpi_find_table(const char *signature);
int acpi_selftest(void);
int acpi_ready(void);
int acpi_s5_found(void);
void acpi_poweroff(void);

#endif
