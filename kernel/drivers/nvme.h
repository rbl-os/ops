#ifndef RBOS_DRIVERS_NVME_H
#define RBOS_DRIVERS_NVME_H

#include <stdint.h>

#define NVME_SECTOR_SIZE 512u

int nvme_probe(void);
int nvme_selftest(void);
int nvme_ready(void);
uint64_t nvme_capacity(void);
uint32_t nvme_sector_size(void);
uint32_t nvme_page_size(void);
uint32_t nvme_queue_count(void);
uint32_t nvme_namespace_id(void);
uint32_t nvme_namespace_count(void);
uint32_t nvme_max_transfer(void);
/*
 * Buffers may be virtually contiguous even when the backing frames are not
 * physically contiguous; the driver resolves every data page through the
 * kernel page tables before building PRPs.
 *
 * A request that starts at an address which is not aligned to the controller
 * page size may not straddle a controller page boundary. Callers that cannot
 * guarantee this (for example the generic block layer) must bounce or split
 * such requests. Transfers larger than nvme_max_transfer() are split into
 * MDTS-sized chunks.
 */
int nvme_read(uint64_t lba, void *buffer, uint32_t block_count);
int nvme_write(uint64_t lba, const void *buffer, uint32_t block_count);
int nvme_flush(void);

#endif
