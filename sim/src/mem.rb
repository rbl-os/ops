module SimMem
    constant PAGE_SIZE to 4096
    constant PAGE_SHIFT to 12
    constant PAGE_MASK to 4095
    constant WORD_BITS to 32
    constant DEFAULT_FRAMES to 256
    constant TLB_SIZE to 16
    constant ARENA_ALIGN to 8
    constant ACCESS_READ to "read"
    constant ACCESS_WRITE to "write"
    constant ACCESS_EXEC to "exec"

    to page_size_from_shift()
        set v50_size to 1
        repeat PAGE_SHIFT times
            set v50_size to v50_size * 2
        end
        give back v50_size
    end

    to page_offset_of(v51_vaddr)
        give back v51_vaddr mod (PAGE_MASK + 1)
    end

    to page_index_of(v52_vaddr)
        give back floor(v52_vaddr / (PAGE_MASK + 1))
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

    to bitmap_words_for(v2_frame_count)
        if v2_frame_count <= 0 then
            give back 0
        end
        give back floor((v2_frame_count + WORD_BITS - 1) / WORD_BITS)
    end

    to bitmap_new(v3_frame_count)
        set v3_words to []
        repeat bitmap_words_for(v3_frame_count) times
            set v3_words to push(v3_words, 0)
        end
        give back v3_words
    end

    to bit_place(v4_bit_index)
        set v4_place to 1
        repeat v4_bit_index times
            set v4_place to v4_place * 2
        end
        give back v4_place
    end

    to bitmap_bit(v5_bitmap, v5_frame)
        set v5_word_index to floor(v5_frame / WORD_BITS)
        set v5_bit_index to v5_frame mod WORD_BITS
        set v5_place to bit_place(v5_bit_index)
        give back floor(v5_bitmap[v5_word_index] / v5_place) mod 2
    end

    to bitmap_with_bit(v6_bitmap, v6_frame, v6_set)
        set v6_word_index to floor(v6_frame / WORD_BITS)
        set v6_bit_index to v6_frame mod WORD_BITS
        set v6_place to bit_place(v6_bit_index)
        set v6_word to v6_bitmap[v6_word_index]
        set v6_bit to floor(v6_word / v6_place) mod 2
        if v6_set is yes then
            if v6_bit is 0 then
                set v6_word to v6_word + v6_place
            end
        else
            if v6_bit is 1 then
                set v6_word to v6_word - v6_place
            end
        end
        give back list_set(v6_bitmap, v6_word_index, v6_word)
    end

    to new_pte()
        give back {
            present: no,
            frame: -1,
            writable: no,
            user: no,
            dirty: no,
            accessed: no
        }
    end

    to page_table_new(v7_page_count)
        set v7_table to []
        repeat v7_page_count times
            set v7_table to push(v7_table, new_pte())
        end
        give back v7_table
    end

    to new_mmu(v8_frame_count)
        set v8_frames to v8_frame_count
        if v8_frames < 0 then
            set v8_frames to 0
        end
        give back {
            frame_size: PAGE_SIZE,
            frame_count: v8_frames,
            page_count: v8_frames,
            virtual_size: v8_frames * PAGE_SIZE,
            bitmap: bitmap_new(v8_frames),
            free_count: v8_frames,
            next_frame: 0,
            page_table: page_table_new(v8_frames),
            tlb: [],
            allocs: 0,
            frees: 0,
            maps: 0,
            unmaps: 0,
            faults: 0,
            tlb_hits: 0,
            tlb_misses: 0,
            tlb_flushes: 0
        }
    end

    to make_mmu(v9_frame_count)
        give back new_mmu(v9_frame_count)
    end

    to mmu_new(v10_frame_count)
        give back new_mmu(v10_frame_count)
    end

    to new_mmu_default()
        give back new_mmu(DEFAULT_FRAMES)
    end

    to make_mmu_default()
        give back new_mmu(DEFAULT_FRAMES)
    end

    to frame_valid(v11_mmu, v11_frame)
        if v11_frame < 0 then
            give back no
        end
        if v11_frame >= v11_mmu.frame_count then
            give back no
        end
        give back yes
    end

    to frame_used(v12_mmu, v12_frame)
        if frame_valid(v12_mmu, v12_frame) is no then
            give back no
        end
        if bitmap_bit(v12_mmu.bitmap, v12_frame) is 1 then
            give back yes
        end
        give back no
    end

    to frame_is_free(v13_mmu, v13_frame)
        if frame_valid(v13_mmu, v13_frame) is no then
            give back no
        end
        if bitmap_bit(v13_mmu.bitmap, v13_frame) is 0 then
            give back yes
        end
        give back no
    end

    to frame_mark(v14_mmu, v14_frame, v14_used)
        set v14_set to no
        if v14_used is yes then
            set v14_set to yes
        end
        set v14_mmu.bitmap to bitmap_with_bit(v14_mmu.bitmap, v14_frame, v14_set)
        give back v14_mmu
    end

    to frame_alloc(v15_mmu)
        if v15_mmu.free_count <= 0 then
            give back {ok: no, mmu: v15_mmu, frame: -1, reason: "out_of_frames"}
        end
        set v15_start to v15_mmu.next_frame
        if v15_start < 0 then
            set v15_start to 0
        end
        if v15_start >= v15_mmu.frame_count then
            set v15_start to 0
        end
        set v15_chosen to -1
        set v15_i to 0
        while v15_i < v15_mmu.frame_count and v15_chosen < 0
            set v15_candidate to (v15_start + v15_i) mod v15_mmu.frame_count
            if bitmap_bit(v15_mmu.bitmap, v15_candidate) is 0 then
                set v15_chosen to v15_candidate
            end
            set v15_i to v15_i + 1
        end
        if v15_chosen < 0 then
            give back {ok: no, mmu: v15_mmu, frame: -1, reason: "out_of_frames"}
        end
        set v15_mmu to frame_mark(v15_mmu, v15_chosen, yes)
        set v15_mmu.free_count to v15_mmu.free_count - 1
        set v15_mmu.next_frame to (v15_chosen + 1) mod v15_mmu.frame_count
        set v15_mmu.allocs to v15_mmu.allocs + 1
        give back {ok: yes, mmu: v15_mmu, frame: v15_chosen, reason: "ok"}
    end

    to frame_alloc_at(v16_mmu, v16_frame)
        if frame_valid(v16_mmu, v16_frame) is no then
            give back {ok: no, mmu: v16_mmu, frame: v16_frame, reason: "bad_frame"}
        end
        if bitmap_bit(v16_mmu.bitmap, v16_frame) is 1 then
            give back {ok: no, mmu: v16_mmu, frame: v16_frame, reason: "already_allocated"}
        end
        set v16_mmu to frame_mark(v16_mmu, v16_frame, yes)
        set v16_mmu.free_count to v16_mmu.free_count - 1
        set v16_mmu.allocs to v16_mmu.allocs + 1
        if v16_frame < v16_mmu.next_frame then
            set v16_mmu.next_frame to v16_frame
        end
        give back {ok: yes, mmu: v16_mmu, frame: v16_frame, reason: "ok"}
    end

    to frame_free(v17_mmu, v17_frame)
        if frame_valid(v17_mmu, v17_frame) is no then
            give back {ok: no, mmu: v17_mmu, frame: v17_frame, reason: "bad_frame"}
        end
        if bitmap_bit(v17_mmu.bitmap, v17_frame) is 0 then
            give back {ok: no, mmu: v17_mmu, frame: v17_frame, reason: "double_free"}
        end
        set v17_mmu to frame_mark(v17_mmu, v17_frame, no)
        set v17_mmu.free_count to v17_mmu.free_count + 1
        set v17_mmu.frees to v17_mmu.frees + 1
        if v17_frame < v17_mmu.next_frame then
            set v17_mmu.next_frame to v17_frame
        end
        give back {ok: yes, mmu: v17_mmu, frame: v17_frame, reason: "ok"}
    end

    to frame_count(v18_mmu)
        give back v18_mmu.frame_count
    end

    to frames_free(v19_mmu)
        give back v19_mmu.free_count
    end

    to frames_used(v20_mmu)
        give back v20_mmu.frame_count - v20_mmu.free_count
    end

    to vpn_valid(v21_mmu, v21_vpn)
        if v21_vpn < 0 then
            give back no
        end
        if v21_vpn >= v21_mmu.page_count then
            give back no
        end
        give back yes
    end

    to tlb_entry(v22_vpn, v22_frame, v22_writable, v22_user)
        give back {vpn: v22_vpn, frame: v22_frame, writable: v22_writable, user: v22_user}
    end

    to tlb_lookup(v23_mmu, v23_vpn)
        set v23_i to 0
        while v23_i < length(v23_mmu.tlb)
            if v23_mmu.tlb[v23_i].vpn is v23_vpn then
                give back {found: yes, entry: v23_mmu.tlb[v23_i], index: v23_i}
            end
            set v23_i to v23_i + 1
        end
        give back {found: no, entry: tlb_entry(-1, -1, no, no), index: -1}
    end

    to tlb_evict(v24_entries)
        set v24_out to []
        set v24_i to 0
        for each v24_entry in v24_entries
            if v24_i > 0 then
                set v24_out to push(v24_out, v24_entry)
            end
            set v24_i to v24_i + 1
        end
        give back v24_out
    end

    to tlb_insert(v25_mmu, v25_vpn, v25_frame, v25_writable, v25_user)
        set v25_entry to tlb_entry(v25_vpn, v25_frame, v25_writable, v25_user)
        set v25_out to []
        set v25_replaced to no
        for each v25_e in v25_mmu.tlb
            if v25_e.vpn is v25_vpn then
                set v25_out to push(v25_out, v25_entry)
                set v25_replaced to yes
            else
                set v25_out to push(v25_out, v25_e)
            end
        end
        if v25_replaced is no then
            if length(v25_out) >= TLB_SIZE then
                set v25_out to tlb_evict(v25_out)
            end
            set v25_out to push(v25_out, v25_entry)
        end
        set v25_mmu.tlb to v25_out
        give back v25_mmu
    end

    to tlb_invalidate(v26_mmu, v26_vpn)
        set v26_out to []
        for each v26_e in v26_mmu.tlb
            if v26_e.vpn is not v26_vpn then
                set v26_out to push(v26_out, v26_e)
            end
        end
        set v26_mmu.tlb to v26_out
        give back v26_mmu
    end

    to tlb_flush(v27_mmu)
        set v27_mmu.tlb to []
        set v27_mmu.tlb_flushes to v27_mmu.tlb_flushes + 1
        give back v27_mmu
    end

    to tlb_size(v28_mmu)
        give back length(v28_mmu.tlb)
    end

    to map_page_flags(v29_mmu, v29_vpn, v29_frame, v29_writable, v29_user)
        if vpn_valid(v29_mmu, v29_vpn) is no then
            give back {ok: no, mmu: v29_mmu, reason: "bad_vpn"}
        end
        if frame_valid(v29_mmu, v29_frame) is no then
            give back {ok: no, mmu: v29_mmu, reason: "bad_frame"}
        end
        if frame_used(v29_mmu, v29_frame) is no then
            give back {ok: no, mmu: v29_mmu, reason: "frame_not_allocated"}
        end
        set v29_old to v29_mmu.page_table[v29_vpn]
        if v29_old.present is yes then
            give back {ok: no, mmu: v29_mmu, reason: "already_mapped"}
        end
        set v29_pte to {
            present: yes,
            frame: v29_frame,
            writable: v29_writable,
            user: v29_user,
            dirty: no,
            accessed: no
        }
        set v29_mmu.page_table to list_set(v29_mmu.page_table, v29_vpn, v29_pte)
        set v29_mmu to tlb_invalidate(v29_mmu, v29_vpn)
        set v29_mmu.maps to v29_mmu.maps + 1
        give back {ok: yes, mmu: v29_mmu, reason: "ok"}
    end

    to map_page(v30_mmu, v30_vpn, v30_frame)
        give back map_page_flags(v30_mmu, v30_vpn, v30_frame, yes, no)
    end

    to map_page_readonly(v31_mmu, v31_vpn, v31_frame)
        give back map_page_flags(v31_mmu, v31_vpn, v31_frame, no, no)
    end

    to map_page_user(v32_mmu, v32_vpn, v32_frame)
        give back map_page_flags(v32_mmu, v32_vpn, v32_frame, yes, yes)
    end

    to protect_page(v33_mmu, v33_vpn, v33_writable, v33_user)
        if vpn_valid(v33_mmu, v33_vpn) is no then
            give back {ok: no, mmu: v33_mmu, reason: "bad_vpn"}
        end
        set v33_old to v33_mmu.page_table[v33_vpn]
        if v33_old.present is no then
            give back {ok: no, mmu: v33_mmu, reason: "not_mapped"}
        end
        set v33_pte to {
            present: yes,
            frame: v33_old.frame,
            writable: v33_writable,
            user: v33_user,
            dirty: v33_old.dirty,
            accessed: v33_old.accessed
        }
        set v33_mmu.page_table to list_set(v33_mmu.page_table, v33_vpn, v33_pte)
        set v33_mmu to tlb_invalidate(v33_mmu, v33_vpn)
        give back {ok: yes, mmu: v33_mmu, reason: "ok"}
    end

    to unmap_page(v34_mmu, v34_vpn)
        if vpn_valid(v34_mmu, v34_vpn) is no then
            give back {ok: no, mmu: v34_mmu, frame: -1, reason: "bad_vpn"}
        end
        set v34_old to v34_mmu.page_table[v34_vpn]
        if v34_old.present is no then
            give back {ok: no, mmu: v34_mmu, frame: -1, reason: "not_mapped"}
        end
        set v34_mmu.page_table to list_set(v34_mmu.page_table, v34_vpn, new_pte())
        set v34_mmu to tlb_invalidate(v34_mmu, v34_vpn)
        set v34_mmu.unmaps to v34_mmu.unmaps + 1
        give back {ok: yes, mmu: v34_mmu, frame: v34_old.frame, reason: "ok"}
    end

    to pte_touch(v35_mmu, v35_vpn, v35_access)
        set v35_old to v35_mmu.page_table[v35_vpn]
        set v35_dirty to v35_old.dirty
        if v35_access is ACCESS_WRITE then
            set v35_dirty to yes
        end
        set v35_pte to {
            present: v35_old.present,
            frame: v35_old.frame,
            writable: v35_old.writable,
            user: v35_old.user,
            dirty: v35_dirty,
            accessed: yes
        }
        set v35_mmu.page_table to list_set(v35_mmu.page_table, v35_vpn, v35_pte)
        give back v35_mmu
    end

    to translation_fault(v36_mmu, v36_reason)
        set v36_mmu.faults to v36_mmu.faults + 1
        give back {
            ok: no,
            mmu: v36_mmu,
            paddr: -1,
            frame: -1,
            offset: 0,
            fault: yes,
            reason: v36_reason,
            tlb_hit: no
        }
    end

    to translate(v37_mmu, v37_vaddr, v37_access)
        if v37_vaddr < 0 or v37_vaddr >= v37_mmu.virtual_size then
            give back translation_fault(v37_mmu, "out_of_range")
        end
        set v37_vpn to page_index_of(v37_vaddr)
        set v37_offset to page_offset_of(v37_vaddr)
        set v37_hit to tlb_lookup(v37_mmu, v37_vpn)
        if v37_hit.found is yes then
            set v37_entry to v37_hit.entry
            if frame_used(v37_mmu, v37_entry.frame) is no then
                set v37_mmu to tlb_invalidate(v37_mmu, v37_vpn)
                give back translation_fault(v37_mmu, "frame_not_allocated")
            end
            if v37_access is ACCESS_WRITE and v37_entry.writable is no then
                give back translation_fault(v37_mmu, "protection")
            end
            set v37_mmu.tlb_hits to v37_mmu.tlb_hits + 1
            set v37_mmu to pte_touch(v37_mmu, v37_vpn, v37_access)
            set v37_paddr to v37_entry.frame * PAGE_SIZE + v37_offset
            give back {
                ok: yes,
                mmu: v37_mmu,
                paddr: v37_paddr,
                frame: v37_entry.frame,
                offset: v37_offset,
                fault: no,
                reason: "tlb_hit",
                tlb_hit: yes
            }
        end
        set v37_pte to v37_mmu.page_table[v37_vpn]
        if v37_pte.present is no then
            set v37_mmu.tlb_misses to v37_mmu.tlb_misses + 1
            give back translation_fault(v37_mmu, "not_present")
        end
        if frame_valid(v37_mmu, v37_pte.frame) is no then
            set v37_mmu.tlb_misses to v37_mmu.tlb_misses + 1
            give back translation_fault(v37_mmu, "frame_not_allocated")
        end
        if frame_used(v37_mmu, v37_pte.frame) is no then
            set v37_mmu.tlb_misses to v37_mmu.tlb_misses + 1
            give back translation_fault(v37_mmu, "frame_not_allocated")
        end
        if v37_access is ACCESS_WRITE and v37_pte.writable is no then
            set v37_mmu.tlb_misses to v37_mmu.tlb_misses + 1
            give back translation_fault(v37_mmu, "protection")
        end
        set v37_mmu.tlb_misses to v37_mmu.tlb_misses + 1
        set v37_mmu to pte_touch(v37_mmu, v37_vpn, v37_access)
        set v37_mmu to tlb_insert(v37_mmu, v37_vpn, v37_pte.frame, v37_pte.writable, v37_pte.user)
        set v37_paddr to v37_pte.frame * PAGE_SIZE + v37_offset
        give back {
            ok: yes,
            mmu: v37_mmu,
            paddr: v37_paddr,
            frame: v37_pte.frame,
            offset: v37_offset,
            fault: no,
            reason: "ok",
            tlb_hit: no
        }
    end

    to translate_read(v38_mmu, v38_vaddr)
        give back translate(v38_mmu, v38_vaddr, ACCESS_READ)
    end

    to translate_write(v39_mmu, v39_vaddr)
        give back translate(v39_mmu, v39_vaddr, ACCESS_WRITE)
    end

    to translate_exec(v53_mmu, v53_vaddr)
        give back translate(v53_mmu, v53_vaddr, ACCESS_EXEC)
    end

    to align_up(v40_value, v40_alignment)
        if v40_alignment <= 1 then
            give back v40_value
        end
        set v40_remainder to v40_value mod v40_alignment
        if v40_remainder is 0 then
            give back v40_value
        end
        give back v40_value + v40_alignment - v40_remainder
    end

    to arena_new(v41_base, v41_size)
        set v41_arena to {
            base: v41_base,
            size: v41_size,
            used: 0,
            peak: 0,
            allocations: 0,
            resets: 0,
            alignment: ARENA_ALIGN
        }
        give back v41_arena
    end

    to arena_new_aligned(v42_base, v42_size, v42_alignment)
        set v42_arena to arena_new(v42_base, v42_size)
        set v42_arena.alignment to v42_alignment
        give back v42_arena
    end

    to arena_alloc(v43_arena, v43_size)
        if v43_size < 0 then
            give back {
                ok: no,
                arena: v43_arena,
                offset: -1,
                address: -1,
                size: v43_size,
                reason: "bad_size"
            }
        end
        set v43_start to align_up(v43_arena.used, v43_arena.alignment)
        set v43_finish to v43_start + v43_size
        if v43_finish > v43_arena.size then
            give back {
                ok: no,
                arena: v43_arena,
                offset: -1,
                address: -1,
                size: v43_size,
                reason: "out_of_memory"
            }
        end
        set v43_arena.used to v43_finish
        if v43_finish > v43_arena.peak then
            set v43_arena.peak to v43_finish
        end
        set v43_arena.allocations to v43_arena.allocations + 1
        give back {
            ok: yes,
            arena: v43_arena,
            offset: v43_start,
            address: v43_arena.base + v43_start,
            size: v43_size,
            reason: "ok"
        }
    end

    to arena_alloc_aligned(v44_arena, v44_size, v44_alignment)
        if v44_size < 0 then
            give back {
                ok: no,
                arena: v44_arena,
                offset: -1,
                address: -1,
                size: v44_size,
                reason: "bad_size"
            }
        end
        set v44_start to align_up(v44_arena.used, v44_alignment)
        set v44_finish to v44_start + v44_size
        if v44_finish > v44_arena.size then
            give back {
                ok: no,
                arena: v44_arena,
                offset: -1,
                address: -1,
                size: v44_size,
                reason: "out_of_memory"
            }
        end
        set v44_arena.used to v44_finish
        if v44_finish > v44_arena.peak then
            set v44_arena.peak to v44_finish
        end
        set v44_arena.allocations to v44_arena.allocations + 1
        give back {
            ok: yes,
            arena: v44_arena,
            offset: v44_start,
            address: v44_arena.base + v44_start,
            size: v44_size,
            reason: "ok"
        }
    end

    to arena_reset(v45_arena)
        set v45_arena.used to 0
        set v45_arena.resets to v45_arena.resets + 1
        give back v45_arena
    end

    to arena_free_space(v46_arena)
        give back v46_arena.size - v46_arena.used
    end

    to arena_used(v47_arena)
        give back v47_arena.used
    end

    to arena_peak(v48_arena)
        give back v48_arena.peak
    end

    to arena_is_empty(v49_arena)
        if v49_arena.used is 0 then
            give back yes
        end
        give back no
    end

    export all
end
