module SimDrivers
    constant SECTOR_SIZE to 512
    constant VIRTQ_SIZE to 8
    constant DEFAULT_SECTORS to 128
    constant DESC_F_NEXT to 1
    constant DESC_F_WRITE to 2
    constant DESC_F_INDIRECT to 4
    constant VIRTIO_STATUS_ACK to 1
    constant VIRTIO_STATUS_DRIVER to 2
    constant VIRTIO_STATUS_DRIVER_OK to 4
    constant VIRTIO_STATUS_FEATURES_OK to 8
    constant VIRTIO_STATUS_FAILED to 128
    constant VIRTIO_ID_NET to 1
    constant VIRTIO_ID_BLOCK to 2
    constant VIRTIO_ID_CONSOLE to 3
    constant VIRTIO_ID_CLOCK to 4
    constant CLOCK_HZ to 1000000000
    constant DEFAULT_MTU to 1500
    constant NET_HEADER_SIZE to 14
    constant DEFAULT_MAC to "52:54:00:12:34:56"

    to list_set(v1_items, v1_index, v1_value)
        set v1_out to []
        set v1_i to 0
        for each v1_item in v1_items
            if v1_i is v1_index then
                set v1_out to push(v1_out, v1_value)
            else
                set v1_out to push(v1_out, v1_item)
            end
            set v1_i to v1_i + 1
        end
        give back v1_out
    end

    to list_remove_at(v2_items, v2_index)
        set v2_out to []
        set v2_i to 0
        for each v2_item in v2_items
            if v2_i is not v2_index then
                set v2_out to push(v2_out, v2_item)
            end
            set v2_i to v2_i + 1
        end
        give back v2_out
    end

    to clamp_positive(v3_value, v3_fallback)
        if v3_value <= 0 then
            give back v3_fallback
        end
        give back v3_value
    end

    to zero_bytes(v4_n)
        set v4_out to []
        repeat v4_n times
            set v4_out to push(v4_out, 0)
        end
        give back v4_out
    end

    to bytes_valid(v5_data)
        for each v5_b in v5_data
            if v5_b < 0 or v5_b > 255 then
                give back no
            end
        end
        give back yes
    end

    to descriptor_new(v6_addr, v6_len, v6_flags)
        give back {addr: v6_addr, len: v6_len, flags: v6_flags, next: 0, in_use: no}
    end

    to descriptors_new(v7_size)
        set v7_out to []
        repeat v7_size times
            set v7_out to push(v7_out, descriptor_new(0, 0, 0))
        end
        give back v7_out
    end

    to used_slots_new(v8_size)
        set v8_out to []
        repeat v8_size times
            set v8_out to push(v8_out, {id: 0, len: 0})
        end
        give back v8_out
    end

    to ring_new(v9_size)
        set v9_n to clamp_positive(v9_size, VIRTQ_SIZE)
        give back {
            kind: "virtq",
            size: v9_n,
            descs: descriptors_new(v9_n),
            next_desc: 0,
            num_free: v9_n,
            avail_flags: 0,
            avail_idx: 0,
            avail_ring: zero_bytes(v9_n),
            used_flags: 0,
            used_idx: 0,
            used_ring: used_slots_new(v9_n),
            last_avail: 0,
            last_used: 0,
            avail_wraps: 0,
            used_wraps: 0,
            allocs: 0,
            frees: 0,
            avail_pushes: 0,
            avail_pops: 0,
            used_pushes: 0,
            used_pops: 0
        }
    end

    to ring_new_default()
        give back ring_new(VIRTQ_SIZE)
    end

    to new_ring()
        give back ring_new(VIRTQ_SIZE)
    end

    to virtq_new(v10_size)
        give back ring_new(v10_size)
    end

    to descriptor_ring_new(v11_size)
        give back ring_new(v11_size)
    end

    to make_ring(v12_size)
        give back ring_new(v12_size)
    end

    to ring_size(v13_ring)
        give back v13_ring.size
    end

    to ring_free_count(v14_ring)
        give back v14_ring.num_free
    end

    to ring_full(v15_ring)
        if v15_ring.num_free <= 0 then
            give back yes
        end
        give back no
    end

    to desc_valid(v16_ring, v16_index)
        if v16_index < 0 then
            give back no
        end
        if v16_index >= v16_ring.size then
            give back no
        end
        give back yes
    end

    to desc_get(v17_ring, v17_index)
        if desc_valid(v17_ring, v17_index) is no then
            give back nothing
        end
        give back v17_ring.descs[v17_index]
    end

    to desc_alloc(v18_ring, v18_addr, v18_len, v18_flags)
        if v18_ring.num_free <= 0 then
            give back {ok: no, ring: v18_ring, index: -1, reason: "full"}
        end
        set v18_index to -1
        set v18_offset to 0
        while v18_offset < v18_ring.size and v18_index < 0
            set v18_candidate to (v18_ring.next_desc + v18_offset) mod v18_ring.size
            if v18_ring.descs[v18_candidate].in_use is no then
                set v18_index to v18_candidate
            end
            set v18_offset to v18_offset + 1
        end
        if v18_index < 0 then
            give back {ok: no, ring: v18_ring, index: -1, reason: "full"}
        end
        set v18_desc to {
            addr: v18_addr,
            len: v18_len,
            flags: v18_flags,
            next: 0,
            in_use: yes
        }
        set v18_ring.descs to list_set(v18_ring.descs, v18_index, v18_desc)
        set v18_ring.next_desc to (v18_index + 1) mod v18_ring.size
        set v18_ring.num_free to v18_ring.num_free - 1
        set v18_ring.allocs to v18_ring.allocs + 1
        give back {ok: yes, ring: v18_ring, index: v18_index, reason: "ok"}
    end

    to desc_free(v19_ring, v19_index)
        if desc_valid(v19_ring, v19_index) is no then
            give back {ok: no, ring: v19_ring, reason: "bad_index"}
        end
        if v19_ring.descs[v19_index].in_use is no then
            give back {ok: no, ring: v19_ring, reason: "not_allocated"}
        end
        set v19_ring.descs to list_set(v19_ring.descs, v19_index, descriptor_new(0, 0, 0))
        set v19_ring.num_free to v19_ring.num_free + 1
        set v19_ring.frees to v19_ring.frees + 1
        give back {ok: yes, ring: v19_ring, index: v19_index, reason: "ok"}
    end

    to desc_set_next(v20_ring, v20_index, v20_next)
        if desc_valid(v20_ring, v20_index) is no then
            give back {ok: no, ring: v20_ring, reason: "bad_index"}
        end
        set v20_desc to v20_ring.descs[v20_index]
        set v20_desc.next to v20_next
        if v20_desc.flags mod 2 is 0 then
            set v20_desc.flags to v20_desc.flags + DESC_F_NEXT
        end
        set v20_ring.descs to list_set(v20_ring.descs, v20_index, v20_desc)
        give back {ok: yes, ring: v20_ring, reason: "ok"}
    end

    to desc_clear_next(v21_ring, v21_index)
        if desc_valid(v21_ring, v21_index) is no then
            give back {ok: no, ring: v21_ring, reason: "bad_index"}
        end
        set v21_desc to v21_ring.descs[v21_index]
        if v21_desc.flags mod 2 is 1 then
            set v21_desc.flags to v21_desc.flags - DESC_F_NEXT
        end
        set v21_ring.descs to list_set(v21_ring.descs, v21_index, v21_desc)
        give back {ok: yes, ring: v21_ring, reason: "ok"}
    end

    to desc_chain(v22_ring, v22_indices)
        set v22_i to 0
        while v22_i < length(v22_indices)
            set v22_index to v22_indices[v22_i]
            if v22_i < length(v22_indices) - 1 then
                set v22_linked to desc_set_next(v22_ring, v22_index, v22_indices[v22_i + 1])
                set v22_ring to v22_linked.ring
            else
                set v22_cleared to desc_clear_next(v22_ring, v22_index)
                set v22_ring to v22_cleared.ring
            end
            set v22_i to v22_i + 1
        end
        give back {ok: yes, ring: v22_ring, reason: "ok"}
    end

    to desc_alloc_chain(v23_ring, v23_segments)
        set v23_indices to []
        set v23_ok to yes
        for each v23_segment in v23_segments
            set v23_alloc to desc_alloc(v23_ring, v23_segment.addr, v23_segment.len, v23_segment.flags)
            if v23_alloc.ok is no then
                set v23_ok to no
            else
                set v23_ring to v23_alloc.ring
                set v23_indices to push(v23_indices, v23_alloc.index)
            end
        end
        if v23_ok is no then
            for each v23_index in v23_indices
                set v23_freed to desc_free(v23_ring, v23_index)
                set v23_ring to v23_freed.ring
            end
            give back {ok: no, ring: v23_ring, head: -1, indices: [], reason: "full"}
        end
        set v23_chained to desc_chain(v23_ring, v23_indices)
        give back {
            ok: yes,
            ring: v23_chained.ring,
            head: v23_indices[0],
            indices: v23_indices,
            reason: "ok"
        }
    end

    to desc_free_chain(v24_ring, v24_indices)
        for each v24_index in v24_indices
            set v24_freed to desc_free(v24_ring, v24_index)
            set v24_ring to v24_freed.ring
        end
        give back {ok: yes, ring: v24_ring, reason: "ok"}
    end

    to ring_avail_push(v25_ring, v25_head)
        if v25_ring.avail_idx - v25_ring.last_avail >= v25_ring.size then
            give back {ok: no, ring: v25_ring, head: v25_head, reason: "full"}
        end
        set v25_slot to v25_ring.avail_idx mod v25_ring.size
        set v25_ring.avail_ring to list_set(v25_ring.avail_ring, v25_slot, v25_head)
        set v25_ring.avail_idx to v25_ring.avail_idx + 1
        set v25_ring.avail_pushes to v25_ring.avail_pushes + 1
        if v25_ring.avail_idx mod v25_ring.size is 0 then
            set v25_ring.avail_wraps to v25_ring.avail_wraps + 1
        end
        give back {ok: yes, ring: v25_ring, head: v25_head, reason: "ok"}
    end

    to ring_avail_pop(v26_ring)
        if v26_ring.last_avail >= v26_ring.avail_idx then
            give back {ok: no, ring: v26_ring, head: -1, index: -1, reason: "empty"}
        end
        set v26_slot to v26_ring.last_avail mod v26_ring.size
        set v26_head to v26_ring.avail_ring[v26_slot]
        set v26_index to v26_ring.last_avail
        set v26_ring.last_avail to v26_ring.last_avail + 1
        set v26_ring.avail_pops to v26_ring.avail_pops + 1
        give back {ok: yes, ring: v26_ring, head: v26_head, index: v26_index, reason: "ok"}
    end

    to ring_used_push(v27_ring, v27_id, v27_len)
        if v27_ring.used_idx - v27_ring.last_used >= v27_ring.size then
            give back {ok: no, ring: v27_ring, id: v27_id, reason: "full"}
        end
        set v27_slot to v27_ring.used_idx mod v27_ring.size
        set v27_ring.used_ring to list_set(v27_ring.used_ring, v27_slot, {id: v27_id, len: v27_len})
        set v27_ring.used_idx to v27_ring.used_idx + 1
        set v27_ring.used_pushes to v27_ring.used_pushes + 1
        if v27_ring.used_idx mod v27_ring.size is 0 then
            set v27_ring.used_wraps to v27_ring.used_wraps + 1
        end
        give back {ok: yes, ring: v27_ring, id: v27_id, reason: "ok"}
    end

    to ring_used_pop(v28_ring)
        if v28_ring.last_used >= v28_ring.used_idx then
            give back {ok: no, ring: v28_ring, id: -1, len: 0, index: -1, reason: "empty"}
        end
        set v28_slot to v28_ring.last_used mod v28_ring.size
        set v28_entry to v28_ring.used_ring[v28_slot]
        set v28_index to v28_ring.last_used
        set v28_ring.last_used to v28_ring.last_used + 1
        set v28_ring.used_pops to v28_ring.used_pops + 1
        give back {
            ok: yes,
            ring: v28_ring,
            id: v28_entry.id,
            len: v28_entry.len,
            index: v28_index,
            reason: "ok"
        }
    end

    to ring_avail_count(v29_ring)
        give back v29_ring.avail_idx - v29_ring.last_avail
    end

    to ring_used_count(v30_ring)
        give back v30_ring.used_idx - v30_ring.last_used
    end

    to ring_has_avail(v31_ring)
        if ring_avail_count(v31_ring) > 0 then
            give back yes
        end
        give back no
    end

    to ring_has_used(v32_ring)
        if ring_used_count(v32_ring) > 0 then
            give back yes
        end
        give back no
    end

    to avail_push(v33_ring, v33_head)
        give back ring_avail_push(v33_ring, v33_head)
    end

    to avail_pop(v34_ring)
        give back ring_avail_pop(v34_ring)
    end

    to used_push(v35_ring, v35_id, v35_len)
        give back ring_used_push(v35_ring, v35_id, v35_len)
    end

    to used_pop(v36_ring)
        give back ring_used_pop(v36_ring)
    end

    to block_new(v37_sectors)
        set v37_count to clamp_positive(v37_sectors, DEFAULT_SECTORS)
        set v37_storage to []
        repeat v37_count times
            set v37_storage to push(v37_storage, nothing)
        end
        give back {
            kind: "block",
            device_id: VIRTIO_ID_BLOCK,
            sector_size: SECTOR_SIZE,
            sector_count: v37_count,
            storage: v37_storage,
            queue: ring_new(VIRTQ_SIZE),
            status: 0,
            features: 0,
            reads: 0,
            writes: 0,
            bytes_read: 0,
            bytes_written: 0,
            errors: 0,
            last_reason: ""
        }
    end

    to block_new_default()
        give back block_new(DEFAULT_SECTORS)
    end

    to new_block(v38_sectors)
        give back block_new(v38_sectors)
    end

    to virtio_block_new(v39_sectors)
        give back block_new(v39_sectors)
    end

    to block_device_new(v40_sectors)
        give back block_new(v40_sectors)
    end

    to block_sector_size(v41_dev)
        give back v41_dev.sector_size
    end

    to block_capacity(v42_dev)
        give back v42_dev.sector_count
    end

    to block_capacity_bytes(v43_dev)
        give back v43_dev.sector_count * v43_dev.sector_size
    end

    to block_valid_sector(v44_dev, v44_lba)
        if v44_lba < 0 then
            give back no
        end
        if v44_lba >= v44_dev.sector_count then
            give back no
        end
        give back yes
    end

    to block_enable(v45_dev)
        set v45_dev.status to VIRTIO_STATUS_ACK + VIRTIO_STATUS_DRIVER + VIRTIO_STATUS_FEATURES_OK + VIRTIO_STATUS_DRIVER_OK
        give back {ok: yes, device: v45_dev, reason: "ok"}
    end

    to block_reset(v46_dev)
        set v46_dev.status to 0
        set v46_dev.queue to ring_new(VIRTQ_SIZE)
        set v46_dev.last_reason to "reset"
        give back {ok: yes, device: v46_dev, reason: "ok"}
    end

    to block_read(v47_dev, v47_lba)
        if block_valid_sector(v47_dev, v47_lba) is no then
            set v47_dev.errors to v47_dev.errors + 1
            set v47_dev.last_reason to "bad_sector"
            give back {
                ok: no,
                device: v47_dev,
                data: [],
                sector: v47_lba,
                reason: "bad_sector"
            }
        end
        set v47_stored to v47_dev.storage[v47_lba]
        set v47_data to v47_stored
        if v47_stored is nothing then
            set v47_data to zero_bytes(v47_dev.sector_size)
        end
        set v47_dev.reads to v47_dev.reads + 1
        set v47_dev.bytes_read to v47_dev.bytes_read + length(v47_data)
        set v47_dev.last_reason to "ok"
        give back {
            ok: yes,
            device: v47_dev,
            data: v47_data,
            sector: v47_lba,
            reason: "ok"
        }
    end

    to block_write(v48_dev, v48_lba, v48_data)
        if block_valid_sector(v48_dev, v48_lba) is no then
            set v48_dev.errors to v48_dev.errors + 1
            set v48_dev.last_reason to "bad_sector"
            give back {ok: no, device: v48_dev, written: 0, reason: "bad_sector"}
        end
        if length(v48_data) is not v48_dev.sector_size then
            set v48_dev.errors to v48_dev.errors + 1
            set v48_dev.last_reason to "bad_length"
            give back {ok: no, device: v48_dev, written: 0, reason: "bad_length"}
        end
        if bytes_valid(v48_data) is no then
            set v48_dev.errors to v48_dev.errors + 1
            set v48_dev.last_reason to "bad_byte"
            give back {ok: no, device: v48_dev, written: 0, reason: "bad_byte"}
        end
        set v48_dev.storage to list_set(v48_dev.storage, v48_lba, v48_data)
        set v48_dev.writes to v48_dev.writes + 1
        set v48_dev.bytes_written to v48_dev.bytes_written + length(v48_data)
        set v48_dev.last_reason to "ok"
        give back {
            ok: yes,
            device: v48_dev,
            written: length(v48_data),
            reason: "ok"
        }
    end

    to block_read_sector(v49_dev, v49_lba)
        give back block_read(v49_dev, v49_lba)
    end

    to block_write_sector(v50_dev, v50_lba, v50_data)
        give back block_write(v50_dev, v50_lba, v50_data)
    end

    to read_sector(v51_dev, v51_lba)
        give back block_read(v51_dev, v51_lba)
    end

    to write_sector(v52_dev, v52_lba, v52_data)
        give back block_write(v52_dev, v52_lba, v52_data)
    end

    to virtio_block_read(v53_dev, v53_lba)
        give back block_read(v53_dev, v53_lba)
    end

    to virtio_block_write(v54_dev, v54_lba, v54_data)
        give back block_write(v54_dev, v54_lba, v54_data)
    end

    to block_fill(v55_dev, v55_lba, v55_value)
        set v55_data to []
        repeat v55_dev.sector_size times
            set v55_data to push(v55_data, v55_value mod 256)
        end
        give back block_write(v55_dev, v55_lba, v55_data)
    end

    to block_zero(v56_dev, v56_lba)
        give back block_fill(v56_dev, v56_lba, 0)
    end

    to block_read_bytes(v57_dev, v57_lba, v57_count)
        if v57_count <= 0 then
            give back {ok: no, device: v57_dev, data: [], reason: "bad_count"}
        end
        if v57_lba < 0 or v57_lba + v57_count > v57_dev.sector_count then
            give back {ok: no, device: v57_dev, data: [], reason: "bad_sector"}
        end
        set v57_data to []
        set v57_i to 0
        while v57_i < v57_count
            set v57_read to block_read(v57_dev, v57_lba + v57_i)
            set v57_dev to v57_read.device
            for each v57_b in v57_read.data
                set v57_data to push(v57_data, v57_b)
            end
            set v57_i to v57_i + 1
        end
        give back {ok: yes, device: v57_dev, data: v57_data, reason: "ok"}
    end

    to block_write_bytes(v58_dev, v58_lba, v58_data)
        if length(v58_data) mod v58_dev.sector_size is not 0 then
            give back {ok: no, device: v58_dev, written: 0, reason: "bad_length"}
        end
        set v58_count to floor(length(v58_data) / v58_dev.sector_size)
        if v58_count <= 0 then
            give back {ok: no, device: v58_dev, written: 0, reason: "bad_length"}
        end
        if v58_lba < 0 or v58_lba + v58_count > v58_dev.sector_count then
            give back {ok: no, device: v58_dev, written: 0, reason: "bad_sector"}
        end
        set v58_written to 0
        set v58_i to 0
        while v58_i < v58_count
            set v58_chunk to []
            set v58_j to 0
            while v58_j < v58_dev.sector_size
                set v58_chunk to push(v58_chunk, v58_data[v58_i * v58_dev.sector_size + v58_j])
                set v58_j to v58_j + 1
            end
            set v58_result to block_write(v58_dev, v58_lba + v58_i, v58_chunk)
            if v58_result.ok is no then
                give back {ok: no, device: v58_result.device, written: v58_written, reason: v58_result.reason}
            end
            set v58_dev to v58_result.device
            set v58_written to v58_written + v58_result.written
            set v58_i to v58_i + 1
        end
        give back {ok: yes, device: v58_dev, written: v58_written, reason: "ok"}
    end

    to block_stats(v59_dev)
        give back {
            sectors: v59_dev.sector_count,
            sector_size: v59_dev.sector_size,
            reads: v59_dev.reads,
            writes: v59_dev.writes,
            bytes_read: v59_dev.bytes_read,
            bytes_written: v59_dev.bytes_written,
            errors: v59_dev.errors,
            queue_free: v59_dev.queue.num_free,
            last_reason: v59_dev.last_reason
        }
    end

    to block_submit_read(v60_dev, v60_lba)
        if block_valid_sector(v60_dev, v60_lba) is no then
            set v60_dev.errors to v60_dev.errors + 1
            give back {ok: no, device: v60_dev, data: [], descriptor: -1, reason: "bad_sector"}
        end
        set v60_alloc to desc_alloc(v60_dev.queue, v60_lba * v60_dev.sector_size, v60_dev.sector_size, DESC_F_WRITE)
        if v60_alloc.ok is no then
            set v60_dev.errors to v60_dev.errors + 1
            give back {ok: no, device: v60_dev, data: [], descriptor: -1, reason: "queue_full"}
        end
        set v60_dev.queue to v60_alloc.ring
        set v60_pushed to ring_avail_push(v60_dev.queue, v60_alloc.index)
        set v60_dev.queue to v60_pushed.ring
        set v60_popped to ring_avail_pop(v60_dev.queue)
        set v60_dev.queue to v60_popped.ring
        set v60_used to ring_used_push(v60_dev.queue, v60_popped.head, v60_dev.sector_size)
        set v60_dev.queue to v60_used.ring
        set v60_done to ring_used_pop(v60_dev.queue)
        set v60_dev.queue to v60_done.ring
        set v60_freed to desc_free(v60_dev.queue, v60_done.id)
        set v60_dev.queue to v60_freed.ring
        set v60_read to block_read(v60_dev, v60_lba)
        give back {
            ok: v60_read.ok,
            device: v60_read.device,
            data: v60_read.data,
            descriptor: v60_alloc.index,
            reason: v60_read.reason
        }
    end

    to block_submit_write(v61_dev, v61_lba, v61_data)
        if block_valid_sector(v61_dev, v61_lba) is no then
            set v61_dev.errors to v61_dev.errors + 1
            give back {ok: no, device: v61_dev, written: 0, descriptor: -1, reason: "bad_sector"}
        end
        if length(v61_data) is not v61_dev.sector_size then
            set v61_dev.errors to v61_dev.errors + 1
            give back {ok: no, device: v61_dev, written: 0, descriptor: -1, reason: "bad_length"}
        end
        set v61_alloc to desc_alloc(v61_dev.queue, v61_lba * v61_dev.sector_size, v61_dev.sector_size, 0)
        if v61_alloc.ok is no then
            set v61_dev.errors to v61_dev.errors + 1
            give back {ok: no, device: v61_dev, written: 0, descriptor: -1, reason: "queue_full"}
        end
        set v61_dev.queue to v61_alloc.ring
        set v61_pushed to ring_avail_push(v61_dev.queue, v61_alloc.index)
        set v61_dev.queue to v61_pushed.ring
        set v61_popped to ring_avail_pop(v61_dev.queue)
        set v61_dev.queue to v61_popped.ring
        set v61_used to ring_used_push(v61_dev.queue, v61_popped.head, v61_dev.sector_size)
        set v61_dev.queue to v61_used.ring
        set v61_done to ring_used_pop(v61_dev.queue)
        set v61_dev.queue to v61_done.ring
        set v61_freed to desc_free(v61_dev.queue, v61_done.id)
        set v61_dev.queue to v61_freed.ring
        set v61_write to block_write(v61_dev, v61_lba, v61_data)
        give back {
            ok: v61_write.ok,
            device: v61_write.device,
            written: v61_write.written,
            descriptor: v61_alloc.index,
            reason: v61_write.reason
        }
    end

    to console_new()
        give back {
            kind: "console",
            device_id: VIRTIO_ID_CONSOLE,
            out: [],
            rx: [],
            rx_index: 0,
            writes: 0,
            reads: 0,
            bytes_written: 0,
            bytes_read: 0,
            lines: 0
        }
    end

    to new_console()
        give back console_new()
    end

    to virtio_console_new()
        give back console_new()
    end

    to console_write_byte(v62_dev, v62_value)
        set v62_dev.out to push(v62_dev.out, floor(v62_value) mod 256)
        set v62_dev.writes to v62_dev.writes + 1
        set v62_dev.bytes_written to v62_dev.bytes_written + 1
        if floor(v62_value) mod 256 is 10 then
            set v62_dev.lines to v62_dev.lines + 1
        end
        give back v62_dev
    end

    to console_write(v63_dev, v63_text_)
        set v63_bytes to bytes_from_text(v63_text_)
        for each v63_b in v63_bytes
            set v63_dev to console_write_byte(v63_dev, v63_b)
        end
        give back {
            ok: yes,
            device: v63_dev,
            written: length(v63_bytes),
            reason: "ok"
        }
    end

    to console_output(v64_dev)
        give back bytes_text(v64_dev.out)
    end

    to console_drain(v65_dev)
        set v65_text to bytes_text(v65_dev.out)
        set v65_dev.out to []
        give back {ok: yes, device: v65_dev, text: v65_text, reason: "ok"}
    end

    to console_push_input(v66_dev, v66_text_)
        set v66_bytes to bytes_from_text(v66_text_)
        for each v66_b in v66_bytes
            set v66_dev.rx to push(v66_dev.rx, v66_b)
        end
        give back {ok: yes, device: v66_dev, pushed: length(v66_bytes), reason: "ok"}
    end

    to console_has_input(v67_dev)
        if v67_dev.rx_index < length(v67_dev.rx) then
            give back yes
        end
        give back no
    end

    to console_read(v68_dev)
        if v68_dev.rx_index >= length(v68_dev.rx) then
            give back {ok: no, device: v68_dev, value: 0, reason: "empty"}
        end
        set v68_value to v68_dev.rx[v68_dev.rx_index]
        set v68_dev.rx_index to v68_dev.rx_index + 1
        set v68_dev.reads to v68_dev.reads + 1
        set v68_dev.bytes_read to v68_dev.bytes_read + 1
        give back {ok: yes, device: v68_dev, value: v68_value, reason: "ok"}
    end

    to console_read_text(v69_dev, v69_count)
        set v69_text to []
        set v69_read to 0
        while v69_read < v69_count and console_has_input(v69_dev) is yes
            set v69_result to console_read(v69_dev)
            set v69_dev to v69_result.device
            set v69_text to push(v69_text, v69_result.value)
            set v69_read to v69_read + 1
        end
        give back {
            ok: yes,
            device: v69_dev,
            bytes: v69_text,
            text: bytes_text(v69_text),
            reason: "ok"
        }
    end

    to console_clear_output(v70_dev)
        set v70_dev.out to []
        give back v70_dev
    end

    to console_stats(v71_dev)
        give back {
            writes: v71_dev.writes,
            reads: v71_dev.reads,
            bytes_written: v71_dev.bytes_written,
            bytes_read: v71_dev.bytes_read,
            pending_output: length(v71_dev.out),
            pending_input: length(v71_dev.rx) - v71_dev.rx_index,
            lines: v71_dev.lines
        }
    end

    to clock_new(v72_hz)
        set v72_rate to clamp_positive(v72_hz, CLOCK_HZ)
        give back {
            kind: "clock",
            device_id: VIRTIO_ID_CLOCK,
            hz: v72_rate,
            ticks: 0,
            nanoseconds: 0,
            reads: 0,
            alarms: [],
            alarm_hits: 0,
            last_alarm: -1
        }
    end

    to clock_new_default()
        give back clock_new(CLOCK_HZ)
    end

    to new_clock()
        give back clock_new(CLOCK_HZ)
    end

    to virtio_clock_new(v73_hz)
        give back clock_new(v73_hz)
    end

    to clock_hz(v74_dev)
        give back v74_dev.hz
    end

    to clock_fire_alarms(v75_dev)
        set v75_out to []
        for each v75_alarm in v75_dev.alarms
            set v75_fired to v75_alarm.fired
            if v75_fired is no and v75_alarm.at <= v75_dev.nanoseconds then
                set v75_fired to yes
                set v75_dev.alarm_hits to v75_dev.alarm_hits + 1
                set v75_dev.last_alarm to v75_alarm.at
            end
            set v75_out to push(v75_out, {at: v75_alarm.at, fired: v75_fired})
        end
        set v75_dev.alarms to v75_out
        give back v75_dev
    end

    to clock_tick(v76_dev, v76_count)
        set v76_n to clamp_positive(v76_count, 1)
        set v76_dev.ticks to v76_dev.ticks + v76_n
        set v76_dev.nanoseconds to v76_dev.nanoseconds + floor(v76_n * 1000000000 / v76_dev.hz)
        set v76_dev to clock_fire_alarms(v76_dev)
        give back {
            ok: yes,
            device: v76_dev,
            ticks: v76_dev.ticks,
            nanoseconds: v76_dev.nanoseconds,
            reason: "ok"
        }
    end

    to clock_tick_once(v77_dev)
        give back clock_tick(v77_dev, 1)
    end

    to clock_advance_ns(v78_dev, v78_ns)
        if v78_ns < 0 then
            give back {ok: no, device: v78_dev, nanoseconds: v78_dev.nanoseconds, reason: "bad_ns"}
        end
        set v78_dev.nanoseconds to v78_dev.nanoseconds + v78_ns
        set v78_dev.ticks to v78_dev.ticks + floor(v78_ns * v78_dev.hz / 1000000000)
        set v78_dev to clock_fire_alarms(v78_dev)
        give back {
            ok: yes,
            device: v78_dev,
            ticks: v78_dev.ticks,
            nanoseconds: v78_dev.nanoseconds,
            reason: "ok"
        }
    end

    to clock_set_alarm(v79_dev, v79_at)
        if v79_at < v79_dev.nanoseconds then
            give back {ok: no, device: v79_dev, reason: "in_past"}
        end
        set v79_dev.alarms to push(v79_dev.alarms, {at: v79_at, fired: no})
        give back {ok: yes, device: v79_dev, index: length(v79_dev.alarms) - 1, reason: "ok"}
    end

    to clock_pending_alarms(v80_dev)
        set v80_count to 0
        for each v80_alarm in v80_dev.alarms
            if v80_alarm.fired is no then
                set v80_count to v80_count + 1
            end
        end
        give back v80_count
    end

    to clock_read(v81_dev)
        set v81_dev.reads to v81_dev.reads + 1
        give back {
            ok: yes,
            device: v81_dev,
            ticks: v81_dev.ticks,
            nanoseconds: v81_dev.nanoseconds,
            reason: "ok"
        }
    end

    to clock_now_ns(v82_dev)
        give back v82_dev.nanoseconds
    end

    to clock_now_us(v83_dev)
        give back floor(v83_dev.nanoseconds / 1000)
    end

    to clock_now_ms(v84_dev)
        give back floor(v84_dev.nanoseconds / 1000000)
    end

    to clock_seconds(v85_dev)
        give back floor(v85_dev.nanoseconds / 1000000000)
    end

    to clock_reset(v86_dev)
        set v86_dev.ticks to 0
        set v86_dev.nanoseconds to 0
        set v86_dev.alarms to []
        set v86_dev.alarm_hits to 0
        set v86_dev.last_alarm to -1
        give back v86_dev
    end

    to clock_stats(v87_dev)
        give back {
            hz: v87_dev.hz,
            ticks: v87_dev.ticks,
            nanoseconds: v87_dev.nanoseconds,
            reads: v87_dev.reads,
            alarms: length(v87_dev.alarms),
            pending_alarms: clock_pending_alarms(v87_dev),
            alarm_hits: v87_dev.alarm_hits,
            last_alarm: v87_dev.last_alarm
        }
    end

    to net_new(v88_mac)
        set v88_address to v88_mac
        if length(v88_address) is 0 then
            set v88_address to DEFAULT_MAC
        end
        give back {
            kind: "net",
            device_id: VIRTIO_ID_NET,
            mac: v88_address,
            mtu: DEFAULT_MTU,
            tx: [],
            rx: [],
            tx_frames: 0,
            rx_frames: 0,
            tx_bytes: 0,
            rx_bytes: 0,
            dropped: 0,
            loopback: no,
            status: 0
        }
    end

    to net_new_default()
        give back net_new(DEFAULT_MAC)
    end

    to new_net(v89_mac)
        give back net_new(v89_mac)
    end

    to virtio_net_new(v90_mac)
        give back net_new(v90_mac)
    end

    to net_mac(v91_dev)
        give back v91_dev.mac
    end

    to net_set_mac(v92_dev, v92_mac)
        if length(v92_mac) is 0 then
            give back {ok: no, device: v92_dev, reason: "bad_mac"}
        end
        set v92_dev.mac to v92_mac
        give back {ok: yes, device: v92_dev, reason: "ok"}
    end

    to net_mtu(v93_dev)
        give back v93_dev.mtu
    end

    to net_set_mtu(v94_dev, v94_mtu)
        if v94_mtu <= 0 then
            give back {ok: no, device: v94_dev, reason: "bad_mtu"}
        end
        set v94_dev.mtu to v94_mtu
        give back {ok: yes, device: v94_dev, reason: "ok"}
    end

    to net_set_loopback(v95_dev, v95_enabled)
        set v95_dev.loopback to v95_enabled
        give back {ok: yes, device: v95_dev, reason: "ok"}
    end

    to net_valid_frame(v96_dev, v96_frame)
        if length(v96_frame) > v96_dev.mtu + NET_HEADER_SIZE then
            give back no
        end
        if bytes_valid(v96_frame) is no then
            give back no
        end
        give back yes
    end

    to net_send(v97_dev, v97_frame)
        if net_valid_frame(v97_dev, v97_frame) is no then
            set v97_dev.dropped to v97_dev.dropped + 1
            give back {ok: no, device: v97_dev, length: 0, reason: "bad_frame"}
        end
        set v97_dev.tx to push(v97_dev.tx, v97_frame)
        set v97_dev.tx_frames to v97_dev.tx_frames + 1
        set v97_dev.tx_bytes to v97_dev.tx_bytes + length(v97_frame)
        if v97_dev.loopback is yes then
            set v97_dev.rx to push(v97_dev.rx, v97_frame)
            set v97_dev.rx_frames to v97_dev.rx_frames + 1
            set v97_dev.rx_bytes to v97_dev.rx_bytes + length(v97_frame)
        end
        give back {ok: yes, device: v97_dev, length: length(v97_frame), reason: "ok"}
    end

    to net_receive(v98_dev, v98_frame)
        if net_valid_frame(v98_dev, v98_frame) is no then
            set v98_dev.dropped to v98_dev.dropped + 1
            give back {ok: no, device: v98_dev, length: 0, reason: "bad_frame"}
        end
        set v98_dev.rx to push(v98_dev.rx, v98_frame)
        set v98_dev.rx_frames to v98_dev.rx_frames + 1
        set v98_dev.rx_bytes to v98_dev.rx_bytes + length(v98_frame)
        give back {ok: yes, device: v98_dev, length: length(v98_frame), reason: "ok"}
    end

    to net_push_rx(v99_dev, v99_frame)
        give back net_receive(v99_dev, v99_frame)
    end

    to net_has_rx(v100_dev)
        if length(v100_dev.rx) > 0 then
            give back yes
        end
        give back no
    end

    to net_recv(v101_dev)
        if length(v101_dev.rx) is 0 then
            give back {ok: no, device: v101_dev, frame: [], length: 0, reason: "empty"}
        end
        set v101_frame to v101_dev.rx[0]
        set v101_dev.rx to list_remove_at(v101_dev.rx, 0)
        give back {
            ok: yes,
            device: v101_dev,
            frame: v101_frame,
            length: length(v101_frame),
            reason: "ok"
        }
    end

    to net_receive_pending(v102_dev)
        give back net_recv(v102_dev)
    end

    to net_peek(v103_dev)
        if length(v103_dev.rx) is 0 then
            give back {ok: no, device: v103_dev, frame: [], reason: "empty"}
        end
        give back {ok: yes, device: v103_dev, frame: v103_dev.rx[0], reason: "ok"}
    end

    to net_tx_count(v104_dev)
        give back length(v104_dev.tx)
    end

    to net_rx_count(v105_dev)
        give back length(v105_dev.rx)
    end

    to net_stats(v106_dev)
        give back {
            mac: v106_dev.mac,
            mtu: v106_dev.mtu,
            tx_frames: v106_dev.tx_frames,
            rx_frames: v106_dev.rx_frames,
            tx_bytes: v106_dev.tx_bytes,
            rx_bytes: v106_dev.rx_bytes,
            tx_pending: length(v106_dev.tx),
            rx_pending: length(v106_dev.rx),
            dropped: v106_dev.dropped,
            loopback: v106_dev.loopback
        }
    end

    to net_loopback_send(v107_dev, v107_frame)
        set v107_dev.loopback to yes
        set v107_sent to net_send(v107_dev, v107_frame)
        set v107_result to v107_sent
        set v107_result_device to v107_result.device
        set v107_result_device.loopback to no
        set v107_result.device to v107_result_device
        give back v107_result
    end

    to machine_new(v108_sectors)
        give back {
            block: block_new(v108_sectors),
            console: console_new(),
            clock: clock_new(CLOCK_HZ),
            net: net_new(DEFAULT_MAC)
        }
    end

    to machine_new_default()
        give back machine_new(DEFAULT_SECTORS)
    end

    to machine_tick(v109_machine, v109_count)
        set v109_clock to clock_tick(v109_machine.clock, v109_count)
        set v109_machine.clock to v109_clock.device
        give back {ok: yes, machine: v109_machine, reason: "ok"}
    end

    to machine_stats(v110_machine)
        give back {
            block: block_stats(v110_machine.block),
            console: console_stats(v110_machine.console),
            clock: clock_stats(v110_machine.clock),
            net: net_stats(v110_machine.net)
        }
    end

    export all
end
