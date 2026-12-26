module SimKheap
    constant DEFAULT_BASE to 1048576
    constant DEFAULT_REGION to 1048576
    constant PAGE_SIZE to 4096
    constant MIN_SLOT to 16
    constant MAX_SLOT to 4096

    to class_sizes()
        give back [16, 32, 64, 128, 256, 512, 1024, 2048, 4096]
    end

    to class_count()
        give back length(class_sizes())
    end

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

    to list_drop_last(v2_items)
        set v2_out to []
        set v2_i to 0
        set v2_limit to length(v2_items) - 1
        for each v2_item in v2_items
            if v2_i < v2_limit then
                set v2_out to push(v2_out, v2_item)
            end
            set v2_i to v2_i + 1
        end
        give back v2_out
    end

    to align_up(v3_value, v3_alignment)
        if v3_alignment <= 1 then
            give back v3_value
        end
        set v3_remainder to v3_value mod v3_alignment
        if v3_remainder is 0 then
            give back v3_value
        end
        give back v3_value + v3_alignment - v3_remainder
    end

    to size_class_for(v4_size)
        if v4_size < 0 then
            give back -1
        end
        set v4_need to v4_size
        if v4_need < 1 then
            set v4_need to 1
        end
        set v4_i to 0
        for each v4_slot in class_sizes()
            if v4_need <= v4_slot then
                give back v4_i
            end
            set v4_i to v4_i + 1
        end
        give back -1
    end

    to class_new(v5_index, v5_slot_size, v5_page_size)
        give back {
            index: v5_index,
            slot_size: v5_slot_size,
            slots_per_page: floor(v5_page_size / v5_slot_size),
            page_count: 0,
            total_slots: 0,
            used: 0,
            frees: 0,
            grows: 0
        }
    end

    to heap_new(v6_base, v6_region)
        set v6_page_size to PAGE_SIZE
        set v6_classes to []
        set v6_i to 0
        for each v6_slot in class_sizes()
            set v6_classes to push(v6_classes, class_new(v6_i, v6_slot, v6_page_size))
            set v6_i to v6_i + 1
        end
        give back {
            kind: "slab_heap",
            base: v6_base,
            limit: v6_base + v6_region,
            region_size: v6_region,
            page_size: v6_page_size,
            next_base: v6_base,
            classes: v6_classes,
            pages: [],
            allocations: 0,
            frees: 0,
            grows: 0,
            failed_allocs: 0,
            invalid_sizes: 0,
            bad_frees: 0,
            double_frees: 0,
            bytes_used: 0,
            peak_bytes: 0
        }
    end

    to heap_new_default()
        give back heap_new(DEFAULT_BASE, DEFAULT_REGION)
    end

    to heap_make(v7_base, v7_region)
        give back heap_new(v7_base, v7_region)
    end

    to heap_make_default()
        give back heap_new(DEFAULT_BASE, DEFAULT_REGION)
    end

    to heap_page_count(v8_heap)
        give back length(v8_heap.pages)
    end

    to heap_total_slots(v9_heap)
        set v9_total to 0
        for each v9_class in v9_heap.classes
            set v9_total to v9_total + v9_class.total_slots
        end
        give back v9_total
    end

    to heap_used_slots(v10_heap)
        set v10_total to 0
        for each v10_class in v10_heap.classes
            set v10_total to v10_total + v10_class.used
        end
        give back v10_total
    end

    to heap_free_slots(v11_heap)
        give back heap_total_slots(v11_heap) - heap_used_slots(v11_heap)
    end

    to heap_is_empty(v12_heap)
        if heap_used_slots(v12_heap) is 0 then
            give back yes
        end
        give back no
    end

    to heap_class_info(v13_heap, v13_index)
        set v13_class to v13_heap.classes[v13_index]
        give back {
            index: v13_class.index,
            slot_size: v13_class.slot_size,
            slots_per_page: v13_class.slots_per_page,
            page_count: v13_class.page_count,
            total_slots: v13_class.total_slots,
            used: v13_class.used,
            free: v13_class.total_slots - v13_class.used,
            frees: v13_class.frees,
            grows: v13_class.grows
        }
    end

    to heap_grow(v14_heap, v14_class_index)
        set v14_class to v14_heap.classes[v14_class_index]
        if v14_heap.next_base + v14_heap.page_size > v14_heap.limit then
            give back {ok: no, heap: v14_heap, page: -1, reason: "out_of_memory"}
        end
        set v14_slot_count to v14_class.slots_per_page
        set v14_free to []
        set v14_flags to []
        set v14_i to v14_slot_count - 1
        while v14_i >= 0
            set v14_free to push(v14_free, v14_i)
            set v14_flags to push(v14_flags, 0)
            set v14_i to v14_i - 1
        end
        set v14_page_index to length(v14_heap.pages)
        set v14_page to {
            index: v14_page_index,
            class_index: v14_class_index,
            base: v14_heap.next_base,
            slot_size: v14_class.slot_size,
            slot_count: v14_slot_count,
            used: 0,
            free_slots: v14_free,
            used_flags: v14_flags
        }
        set v14_heap.pages to push(v14_heap.pages, v14_page)
        set v14_heap.next_base to v14_heap.next_base + v14_heap.page_size
        set v14_class.page_count to v14_class.page_count + 1
        set v14_class.total_slots to v14_class.total_slots + v14_slot_count
        set v14_class.grows to v14_class.grows + 1
        set v14_heap.classes to list_set(v14_heap.classes, v14_class_index, v14_class)
        set v14_heap.grows to v14_heap.grows + 1
        give back {ok: yes, heap: v14_heap, page: v14_page_index, reason: "ok"}
    end

    to heap_alloc(v15_heap, v15_size)
        if v15_size < 0 then
            set v15_heap.invalid_sizes to v15_heap.invalid_sizes + 1
            give back {
                ok: no,
                heap: v15_heap,
                address: -1,
                class_index: -1,
                slot_size: 0,
                page: -1,
                slot: -1,
                reason: "bad_size"
            }
        end
        set v15_class_index to size_class_for(v15_size)
        if v15_class_index < 0 then
            set v15_heap.invalid_sizes to v15_heap.invalid_sizes + 1
            give back {
                ok: no,
                heap: v15_heap,
                address: -1,
                class_index: -1,
                slot_size: 0,
                page: -1,
                slot: -1,
                reason: "too_large"
            }
        end
        set v15_page_index to -1
        set v15_pi to 0
        for each v15_page in v15_heap.pages
            if v15_page_index < 0 then
                if v15_page.class_index is v15_class_index then
                    if length(v15_page.free_slots) > 0 then
                        set v15_page_index to v15_pi
                    end
                end
            end
            set v15_pi to v15_pi + 1
        end
        if v15_page_index < 0 then
            set v15_grown to heap_grow(v15_heap, v15_class_index)
            if v15_grown.ok is no then
                set v15_failed_heap to v15_grown.heap
                set v15_failed_heap.failed_allocs to v15_failed_heap.failed_allocs + 1
                give back {
                    ok: no,
                    heap: v15_failed_heap,
                    address: -1,
                    class_index: v15_class_index,
                    slot_size: v15_failed_heap.classes[v15_class_index].slot_size,
                    page: -1,
                    slot: -1,
                    reason: "out_of_memory"
                }
            end
            set v15_heap to v15_grown.heap
            set v15_page_index to v15_grown.page
        end
        set v15_page to v15_heap.pages[v15_page_index]
        set v15_free to v15_page.free_slots
        set v15_slot to v15_free[length(v15_free) - 1]
        set v15_page.free_slots to list_drop_last(v15_free)
        set v15_page.used_flags to list_set(v15_page.used_flags, v15_slot, 1)
        set v15_page.used to v15_page.used + 1
        set v15_heap.pages to list_set(v15_heap.pages, v15_page_index, v15_page)
        set v15_class to v15_heap.classes[v15_class_index]
        set v15_class.used to v15_class.used + 1
        set v15_heap.classes to list_set(v15_heap.classes, v15_class_index, v15_class)
        set v15_heap.allocations to v15_heap.allocations + 1
        set v15_heap.bytes_used to v15_heap.bytes_used + v15_class.slot_size
        if v15_heap.bytes_used > v15_heap.peak_bytes then
            set v15_heap.peak_bytes to v15_heap.bytes_used
        end
        give back {
            ok: yes,
            heap: v15_heap,
            address: v15_page.base + v15_slot * v15_page.slot_size,
            class_index: v15_class_index,
            slot_size: v15_class.slot_size,
            page: v15_page_index,
            slot: v15_slot,
            reason: "ok"
        }
    end

    to heap_page_for_address(v16_heap, v16_address)
        set v16_pi to 0
        for each v16_page in v16_heap.pages
            if v16_address >= v16_page.base and v16_address < v16_page.base + v16_heap.page_size then
                set v16_offset to v16_address - v16_page.base
                if v16_offset mod v16_page.slot_size is 0 then
                    set v16_slot to floor(v16_offset / v16_page.slot_size)
                    if v16_slot < v16_page.slot_count then
                        give back {found: yes, page: v16_pi, slot: v16_slot}
                    end
                end
            end
            set v16_pi to v16_pi + 1
        end
        give back {found: no, page: -1, slot: -1}
    end

    to heap_free(v17_heap, v17_address)
        set v17_locate to heap_page_for_address(v17_heap, v17_address)
        if v17_locate.found is no then
            set v17_heap.bad_frees to v17_heap.bad_frees + 1
            give back {ok: no, heap: v17_heap, address: v17_address, reason: "bad_pointer"}
        end
        set v17_page_index to v17_locate.page
        set v17_slot to v17_locate.slot
        set v17_page to v17_heap.pages[v17_page_index]
        if v17_page.used_flags[v17_slot] is 0 then
            set v17_heap.double_frees to v17_heap.double_frees + 1
            give back {ok: no, heap: v17_heap, address: v17_address, reason: "double_free"}
        end
        set v17_page.used_flags to list_set(v17_page.used_flags, v17_slot, 0)
        set v17_page.free_slots to push(v17_page.free_slots, v17_slot)
        set v17_page.used to v17_page.used - 1
        set v17_heap.pages to list_set(v17_heap.pages, v17_page_index, v17_page)
        set v17_class_index to v17_page.class_index
        set v17_class to v17_heap.classes[v17_class_index]
        set v17_class.used to v17_class.used - 1
        set v17_class.frees to v17_class.frees + 1
        set v17_heap.classes to list_set(v17_heap.classes, v17_class_index, v17_class)
        set v17_heap.frees to v17_heap.frees + 1
        set v17_heap.bytes_used to v17_heap.bytes_used - v17_page.slot_size
        give back {ok: yes, heap: v17_heap, address: v17_address, reason: "ok"}
    end

    to heap_stats(v19_heap)
        give back {
            kind: v19_heap.kind,
            base: v19_heap.base,
            region_end: v19_heap.limit,
            region_size: v19_heap.region_size,
            page_size: v19_heap.page_size,
            pages: length(v19_heap.pages),
            pages_capacity: floor(v19_heap.region_size / v19_heap.page_size),
            classes: length(v19_heap.classes),
            total_slots: heap_total_slots(v19_heap),
            used_slots: heap_used_slots(v19_heap),
            free_slots: heap_free_slots(v19_heap),
            allocations: v19_heap.allocations,
            frees: v19_heap.frees,
            grows: v19_heap.grows,
            failed_allocs: v19_heap.failed_allocs,
            invalid_sizes: v19_heap.invalid_sizes,
            bad_frees: v19_heap.bad_frees,
            double_frees: v19_heap.double_frees,
            bytes_used: v19_heap.bytes_used,
            peak_bytes: v19_heap.peak_bytes
        }
    end

    to heap_validate(v20_heap)
        set v20_used to 0
        set v20_pi to 0
        for each v20_page in v20_heap.pages
            set v20_flags to v20_page.used_flags
            set v20_count to 0
            set v20_i to 0
            while v20_i < v20_page.slot_count
                if v20_flags[v20_i] is 1 then
                    set v20_count to v20_count + 1
                end
                set v20_i to v20_i + 1
            end
            if v20_count is not v20_page.used then
                give back {ok: no, heap: v20_heap, page: v20_pi, reason: "used_mismatch"}
            end
            if length(v20_page.free_slots) + v20_page.used is not v20_page.slot_count then
                give back {ok: no, heap: v20_heap, page: v20_pi, reason: "free_mismatch"}
            end
            set v20_used to v20_used + v20_page.used
            set v20_pi to v20_pi + 1
        end
        if v20_used is not heap_used_slots(v20_heap) then
            give back {ok: no, heap: v20_heap, page: -1, reason: "class_mismatch"}
        end
        give back {ok: yes, heap: v20_heap, page: -1, reason: "ok"}
    end

    to new_heap(v21_base, v21_region)
        give back heap_new(v21_base, v21_region)
    end

    to make_heap(v22_base, v22_region)
        give back heap_new(v22_base, v22_region)
    end

    to kheap_new(v23_base, v23_region)
        give back heap_new(v23_base, v23_region)
    end

    to kheap_new_default()
        give back heap_new(DEFAULT_BASE, DEFAULT_REGION)
    end

    to kheap_alloc(v24_heap, v24_size)
        give back heap_alloc(v24_heap, v24_size)
    end

    to kheap_free(v25_heap, v25_address)
        give back heap_free(v25_heap, v25_address)
    end

    to kheap_stats(v26_heap)
        give back heap_stats(v26_heap)
    end

    to kheap_validate(v27_heap)
        give back heap_validate(v27_heap)
    end

    export all
end
