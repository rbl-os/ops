test "mem: new mmu starts with an empty frame bitmap and page table"
    import SimMem
    set mmu to SimMem.new_mmu(64)
    expect mmu.frame_size to be PAGE_SIZE
    expect mmu.frame_count to be 64
    expect mmu.page_count to be 64
    expect mmu.virtual_size to be 64 * PAGE_SIZE
    expect SimMem.page_size_from_shift() to be PAGE_SIZE
    expect SimMem.page_offset_of(PAGE_SIZE + 7) to be 7
    expect SimMem.page_index_of(PAGE_SIZE + 7) to be 1
    expect mmu.free_count to be 64
    expect SimMem.frames_used(mmu) to be 0
    expect SimMem.frames_free(mmu) to be 64
    expect SimMem.bitmap_words_for(64) to be 2
    expect length(mmu.bitmap) to be 2
    expect mmu.bitmap[0] to be 0
    expect mmu.bitmap[1] to be 0
    expect mmu.page_table[0].present to be no
    expect mmu.page_table[63].present to be no
    expect length(mmu.tlb) to be 0
    expect mmu.allocs to be 0
    expect mmu.faults to be 0
    expect SimMem.make_mmu(8).frame_count to be 8
    expect SimMem.mmu_new(8).frame_count to be 8
    expect SimMem.new_mmu_default().frame_count to be 256
    expect SimMem.make_mmu_default().frame_count to be 256
end

test "mem: frame bitmap packs bits across word boundaries"
    import SimMem
    set mmu to SimMem.new_mmu(40)
    set zero to SimMem.frame_alloc(mmu)
    expect zero.ok to be yes
    expect zero.frame to be 0
    set mmu to zero.mmu
    set low to SimMem.frame_alloc_at(mmu, 31)
    expect low.ok to be yes
    set mmu to low.mmu
    set high to SimMem.frame_alloc_at(mmu, 32)
    expect high.ok to be yes
    set mmu to high.mmu
    expect SimMem.frame_used(mmu, 0) to be yes
    expect SimMem.frame_used(mmu, 1) to be no
    expect SimMem.frame_used(mmu, 31) to be yes
    expect SimMem.frame_used(mmu, 32) to be yes
    expect SimMem.frame_used(mmu, 33) to be no
    expect mmu.bitmap[0] to be 2147483649
    expect mmu.bitmap[1] to be 1
    expect mmu.free_count to be 37
    expect SimMem.frames_used(mmu) to be 3
end

test "mem: exhaustion, double free and invalid frame edges are refused"
    import SimMem
    set mmu to SimMem.new_mmu(4)
    for each i from 0 to 3
        set result to SimMem.frame_alloc(mmu)
        expect result.ok to be yes
        expect result.frame to be i
        set mmu to result.mmu
    end
    expect mmu.free_count to be 0
    set full to SimMem.frame_alloc(mmu)
    expect full.ok to be no
    expect full.frame to be -1
    expect full.reason to be "out_of_frames"
    expect full.mmu.free_count to be 0
    set mmu to full.mmu

    set freed to SimMem.frame_free(mmu, 2)
    expect freed.ok to be yes
    expect freed.frame to be 2
    expect freed.mmu.free_count to be 1
    set mmu to freed.mmu
    set again to SimMem.frame_free(mmu, 2)
    expect again.ok to be no
    expect again.reason to be "double_free"
    expect again.mmu.free_count to be 1
    expect again.mmu.frees to be 1
    expect SimMem.frame_used(again.mmu, 2) to be no
    set mmu to again.mmu

    set low to SimMem.frame_free(mmu, -1)
    expect low.ok to be no
    expect low.reason to be "bad_frame"
    set high to SimMem.frame_free(mmu, 4)
    expect high.ok to be no
    expect high.reason to be "bad_frame"
    set mmu to high.mmu

    set reused to SimMem.frame_alloc(mmu)
    expect reused.ok to be yes
    expect reused.frame to be 2
    expect reused.mmu.free_count to be 0
    set mmu to reused.mmu
    expect SimMem.frame_used(mmu, 2) to be yes
end

test "mem: allocated frame can be claimed at an explicit index only once"
    import SimMem
    set mmu to SimMem.new_mmu(8)
    set first to SimMem.frame_alloc_at(mmu, 5)
    expect first.ok to be yes
    set mmu to first.mmu
    set second to SimMem.frame_alloc_at(mmu, 5)
    expect second.ok to be no
    expect second.reason to be "already_allocated"
    set bad to SimMem.frame_alloc_at(mmu, 8)
    expect bad.ok to be no
    expect bad.reason to be "bad_frame"
    expect bad.mmu.free_count to be 7
end

test "mem: page translation maps virtual pages to physical frames"
    import SimMem
    set mmu to SimMem.new_mmu(16)
    set a to SimMem.frame_alloc_at(mmu, 3)
    set mmu to a.mmu
    set b to SimMem.frame_alloc_at(mmu, 7)
    set mmu to b.mmu
    set m1 to SimMem.map_page(mmu, 1, 3)
    expect m1.ok to be yes
    set mmu to m1.mmu
    set m2 to SimMem.map_page_readonly(mmu, 2, 7)
    expect m2.ok to be yes
    set mmu to m2.mmu

    set read1 to SimMem.translate_read(mmu, PAGE_SIZE + 5)
    expect read1.ok to be yes
    expect read1.paddr to be 3 * PAGE_SIZE + 5
    expect read1.frame to be 3
    expect read1.offset to be 5
    expect read1.tlb_hit to be no
    expect read1.mmu.tlb_misses to be 1
    set mmu to read1.mmu

    set read2 to SimMem.translate_read(mmu, PAGE_SIZE + 5)
    expect read2.ok to be yes
    expect read2.paddr to be 3 * PAGE_SIZE + 5
    expect read2.tlb_hit to be yes
    expect read2.mmu.tlb_hits to be 1
    expect read2.mmu.tlb_misses to be 1
    set mmu to read2.mmu

    set exec1 to SimMem.translate_exec(mmu, PAGE_SIZE + 2)
    expect exec1.ok to be yes
    expect exec1.paddr to be 3 * PAGE_SIZE + 2
    expect exec1.tlb_hit to be yes
    set mmu to exec1.mmu

    set write1 to SimMem.translate_write(mmu, PAGE_SIZE + 9)
    expect write1.ok to be yes
    expect write1.paddr to be 3 * PAGE_SIZE + 9
    expect write1.mmu.page_table[1].accessed to be yes
    expect write1.mmu.page_table[1].dirty to be yes
    set mmu to write1.mmu

    set ro to SimMem.translate_write(mmu, 2 * PAGE_SIZE + 1)
    expect ro.ok to be no
    expect ro.fault to be yes
    expect ro.reason to be "protection"
    expect ro.paddr to be -1
    expect ro.mmu.faults to be 1
end

test "mem: page faults cover absent, out of range and freed frames"
    import SimMem
    set mmu to SimMem.new_mmu(8)
    set absent to SimMem.translate_read(mmu, 0)
    expect absent.ok to be no
    expect absent.fault to be yes
    expect absent.reason to be "not_present"
    expect absent.paddr to be -1
    expect absent.mmu.faults to be 1
    set mmu to absent.mmu

    set below to SimMem.translate_read(mmu, -1)
    expect below.reason to be "out_of_range"
    expect below.mmu.faults to be 2
    set mmu to below.mmu

    set above to SimMem.translate_read(mmu, 8 * PAGE_SIZE)
    expect above.reason to be "out_of_range"
    expect above.mmu.faults to be 3
    set mmu to above.mmu

    set frame to SimMem.frame_alloc(mmu)
    set mmu to frame.mmu
    set mapped to SimMem.map_page(mmu, 0, 0)
    set mmu to mapped.mmu
    set cached to SimMem.translate_read(mmu, 0)
    expect cached.tlb_hit to be no
    set mmu to cached.mmu
    set freed to SimMem.frame_free(mmu, 0)
    expect freed.ok to be yes
    set mmu to freed.mmu
    set stale to SimMem.translate_read(mmu, 0)
    expect stale.ok to be no
    expect stale.reason to be "frame_not_allocated"
    expect stale.mmu.faults to be 4
    expect SimMem.tlb_size(stale.mmu) to be 0
end

test "mem: mapping validation and unmapping protect the page table"
    import SimMem
    set mmu to SimMem.new_mmu(4)
    set low to SimMem.map_page(mmu, -1, 0)
    expect low.ok to be no
    expect low.reason to be "bad_vpn"
    set high to SimMem.map_page(mmu, 4, 0)
    expect high.ok to be no
    expect high.reason to be "bad_vpn"
    set bad to SimMem.map_page(mmu, 0, 4)
    expect bad.ok to be no
    expect bad.reason to be "bad_frame"
    set unallocated to SimMem.map_page(mmu, 0, 0)
    expect unallocated.ok to be no
    expect unallocated.reason to be "frame_not_allocated"
    set mmu to unallocated.mmu

    set frame to SimMem.frame_alloc(mmu)
    set mmu to frame.mmu
    set mapped to SimMem.map_page(mmu, 0, 0)
    expect mapped.ok to be yes
    expect mapped.mmu.maps to be 1
    set mmu to mapped.mmu
    set duplicate to SimMem.map_page(mmu, 0, 0)
    expect duplicate.ok to be no
    expect duplicate.reason to be "already_mapped"
    set mmu to duplicate.mmu

    set unmapped to SimMem.unmap_page(mmu, 0)
    expect unmapped.ok to be yes
    expect unmapped.frame to be 0
    expect unmapped.mmu.unmaps to be 1
    expect unmapped.mmu.page_table[0].present to be no
    set mmu to unmapped.mmu
    set missing to SimMem.unmap_page(mmu, 0)
    expect missing.ok to be no
    expect missing.reason to be "not_mapped"
    set invalid to SimMem.unmap_page(mmu, 4)
    expect invalid.ok to be no
    expect invalid.reason to be "bad_vpn"
end

test "mem: protection changes invalidate cached translations"
    import SimMem
    set mmu to SimMem.new_mmu(8)
    set frame to SimMem.frame_alloc(mmu)
    set mmu to frame.mmu
    set mapped to SimMem.map_page(mmu, 0, 0)
    set mmu to mapped.mmu
    set read1 to SimMem.translate_read(mmu, 0)
    expect read1.ok to be yes
    set mmu to read1.mmu
    set read2 to SimMem.translate_read(mmu, 0)
    expect read2.tlb_hit to be yes
    set mmu to read2.mmu
    set protected to SimMem.protect_page(mmu, 0, no, no)
    expect protected.ok to be yes
    expect SimMem.tlb_size(protected.mmu) to be 0
    set mmu to protected.mmu
    set write1 to SimMem.translate_write(mmu, 0)
    expect write1.ok to be no
    expect write1.reason to be "protection"
    set bad to SimMem.protect_page(mmu, 8, yes, no)
    expect bad.ok to be no
    expect bad.reason to be "bad_vpn"
end

test "mem: unmap and flush invalidate the TLB"
    import SimMem
    set mmu to SimMem.new_mmu(8)
    set a to SimMem.frame_alloc(mmu)
    set mmu to a.mmu
    set b to SimMem.frame_alloc(mmu)
    set mmu to b.mmu
    set m1 to SimMem.map_page(mmu, 0, 0)
    set mmu to m1.mmu
    set t1 to SimMem.translate_read(mmu, 0)
    expect t1.ok to be yes
    set mmu to t1.mmu
    expect SimMem.tlb_size(mmu) to be 1

    set u to SimMem.unmap_page(mmu, 0)
    expect u.ok to be yes
    expect SimMem.tlb_size(u.mmu) to be 0
    set mmu to u.mmu
    set fault to SimMem.translate_read(mmu, 0)
    expect fault.ok to be no
    expect fault.reason to be "not_present"
    set mmu to fault.mmu

    set m2 to SimMem.map_page(mmu, 0, 1)
    set mmu to m2.mmu
    set t2 to SimMem.translate_read(mmu, 0)
    expect t2.ok to be yes
    expect t2.paddr to be PAGE_SIZE
    expect t2.tlb_hit to be no
    set mmu to t2.mmu
    set t3 to SimMem.translate_read(mmu, 0)
    expect t3.tlb_hit to be yes
    set mmu to t3.mmu

    set flushed to SimMem.tlb_flush(mmu)
    expect SimMem.tlb_size(flushed) to be 0
    expect flushed.tlb_flushes to be 1
    set mmu to flushed
    set t4 to SimMem.translate_read(mmu, 0)
    expect t4.tlb_hit to be no
    expect t4.ok to be yes
end

test "mem: TLB capacity evicts the oldest translation"
    import SimMem
    set mmu to SimMem.new_mmu(64)
    for each i from 0 to TLB_SIZE
        set frame to SimMem.frame_alloc_at(mmu, i)
        set mmu to frame.mmu
        set mapped to SimMem.map_page(mmu, i, i)
        set mmu to mapped.mmu
    end
    for each i from 0 to TLB_SIZE
        set translated to SimMem.translate_read(mmu, i * PAGE_SIZE)
        expect translated.ok to be yes
        set mmu to translated.mmu
    end
    expect SimMem.tlb_size(mmu) to be TLB_SIZE
    expect mmu.tlb_misses to be TLB_SIZE + 1
    set probe to SimMem.translate_read(mmu, 0)
    expect probe.tlb_hit to be no
    expect probe.ok to be yes
    expect probe.mmu.tlb_misses to be TLB_SIZE + 2
end

test "mem: bump arena allocates aligned blocks in constant time"
    import SimMem
    set arena to SimMem.arena_new(65536, 1024)
    expect arena.base to be 65536
    expect arena.size to be 1024
    expect arena.used to be 0
    expect arena.peak to be 0
    expect arena.alignment to be ARENA_ALIGN
    expect SimMem.arena_free_space(arena) to be 1024
    expect SimMem.arena_is_empty(arena) to be yes

    set a to SimMem.arena_alloc(arena, 1)
    expect a.ok to be yes
    expect a.offset to be 0
    expect a.address to be 65536
    expect a.size to be 1
    expect a.arena.used to be 1
    expect a.arena.peak to be 1
    set arena to a.arena

    set b to SimMem.arena_alloc(arena, 8)
    expect b.ok to be yes
    expect b.offset to be 8
    expect b.address to be 65544
    expect b.arena.used to be 16
    expect b.arena.peak to be 16
    set arena to b.arena

    set c to SimMem.arena_alloc(arena, 3)
    expect c.ok to be yes
    expect c.offset to be 16
    expect c.address to be 65552
    expect c.arena.used to be 19
    expect c.arena.peak to be 19
    set arena to c.arena
    expect SimMem.arena_used(arena) to be 19
    expect SimMem.arena_peak(arena) to be 19
    expect SimMem.arena_free_space(arena) to be 1005
end

test "mem: arena exhaustion and bad sizes leave the arena untouched"
    import SimMem
    set arena to SimMem.arena_new(0, 16)
    set big to SimMem.arena_alloc(arena, 17)
    expect big.ok to be no
    expect big.reason to be "out_of_memory"
    expect big.offset to be -1
    expect big.address to be -1
    expect big.arena.used to be 0
    expect big.arena.peak to be 0
    set arena to big.arena

    set negative to SimMem.arena_alloc(arena, -1)
    expect negative.ok to be no
    expect negative.reason to be "bad_size"
    expect negative.arena.used to be 0
    set arena to negative.arena

    set exact to SimMem.arena_alloc(arena, 16)
    expect exact.ok to be yes
    expect exact.offset to be 0
    expect exact.arena.used to be 16
    expect exact.arena.peak to be 16
    set arena to exact.arena

    set more to SimMem.arena_alloc(arena, 1)
    expect more.ok to be no
    expect more.reason to be "out_of_memory"
    expect more.arena.used to be 16
    expect more.arena.peak to be 16
end

test "mem: arena reset rewinds the bump pointer and reuses addresses"
    import SimMem
    set arena to SimMem.arena_new(4096, 256)
    set a to SimMem.arena_alloc(arena, 10)
    expect a.offset to be 0
    set arena to a.arena
    set b to SimMem.arena_alloc(arena, 10)
    expect b.offset to be 16
    expect b.arena.used to be 26
    expect b.arena.peak to be 26
    set arena to b.arena

    set arena to SimMem.arena_reset(arena)
    expect SimMem.arena_used(arena) to be 0
    expect SimMem.arena_peak(arena) to be 26
    expect SimMem.arena_free_space(arena) to be 256
    expect SimMem.arena_is_empty(arena) to be yes
    expect arena.resets to be 1
    expect arena.allocations to be 2

    set c to SimMem.arena_alloc(arena, 10)
    expect c.ok to be yes
    expect c.offset to be 0
    expect c.address to be 4096
    expect c.arena.used to be 10
    expect c.arena.peak to be 26
    expect c.arena.resets to be 1
    set arena to c.arena

    set zero to SimMem.arena_alloc(arena, 0)
    expect zero.ok to be yes
    expect zero.offset to be 16
    expect zero.arena.used to be 16
    expect zero.address to be 4112
end

test "mem: arena alignment can be configured per arena and per call"
    import SimMem
    set arena to SimMem.arena_new_aligned(0, 64, 16)
    expect arena.alignment to be 16
    set a to SimMem.arena_alloc(arena, 1)
    expect a.offset to be 0
    expect a.arena.used to be 1
    set arena to a.arena
    set b to SimMem.arena_alloc(arena, 1)
    expect b.offset to be 16
    expect b.arena.used to be 17
    set arena to b.arena
    set c to SimMem.arena_alloc_aligned(arena, 1, 32)
    expect c.offset to be 32
    expect c.arena.used to be 33
    set arena to c.arena
    set d to SimMem.arena_alloc_aligned(arena, 8, 0)
    expect d.offset to be 33
    expect d.arena.used to be 41
    set arena to d.arena
    set e to SimMem.arena_alloc_aligned(arena, 1, 16)
    expect e.offset to be 48
    expect e.arena.used to be 49
end
