test "kheap-allocator: fixed size classes map requests to power of two slabs"
    import SimKheap
    expect SimKheap.class_count() to be 9
    expect SimKheap.class_sizes() to be [16, 32, 64, 128, 256, 512, 1024, 2048, 4096]
    expect MIN_SLOT to be 16
    expect MAX_SLOT to be 4096
    expect PAGE_SIZE to be 4096
    expect SimKheap.size_class_for(-1) to be -1
    expect SimKheap.size_class_for(0) to be 0
    expect SimKheap.size_class_for(1) to be 0
    expect SimKheap.size_class_for(16) to be 0
    expect SimKheap.size_class_for(17) to be 1
    expect SimKheap.size_class_for(32) to be 1
    expect SimKheap.size_class_for(33) to be 2
    expect SimKheap.size_class_for(1024) to be 6
    expect SimKheap.size_class_for(1025) to be 7
    expect SimKheap.size_class_for(4096) to be 8
    expect SimKheap.size_class_for(4097) to be -1
    expect SimKheap.align_up(0, 16) to be 0
    expect SimKheap.align_up(1, 16) to be 16
    expect SimKheap.align_up(16, 16) to be 16
    expect SimKheap.align_up(17, 16) to be 32
    expect SimKheap.align_up(33, 1) to be 33
end

test "kheap-allocator: new heap starts empty with one slab class per size"
    import SimKheap
    set heap to SimKheap.heap_new_default()
    expect heap.kind to be "slab_heap"
    expect heap.base to be 1048576
    expect heap.region_size to be 1048576
    expect heap.page_size to be 4096
    expect heap.next_base to be 1048576
    expect SimKheap.heap_page_count(heap) to be 0
    expect heap.grows to be 0
    expect heap.allocations to be 0
    expect heap.frees to be 0
    expect heap.failed_allocs to be 0
    expect heap.invalid_sizes to be 0
    expect heap.bad_frees to be 0
    expect heap.double_frees to be 0
    expect heap.bytes_used to be 0
    expect heap.peak_bytes to be 0
    expect SimKheap.heap_total_slots(heap) to be 0
    expect SimKheap.heap_used_slots(heap) to be 0
    expect SimKheap.heap_free_slots(heap) to be 0
    expect SimKheap.heap_is_empty(heap) to be yes
    expect SimKheap.heap_validate(heap).ok to be yes

    set class0 to SimKheap.heap_class_info(heap, 0)
    expect class0.slot_size to be 16
    expect class0.slots_per_page to be 256
    expect class0.page_count to be 0
    expect class0.total_slots to be 0
    expect class0.used to be 0
    expect class0.free to be 0

    set class8 to SimKheap.heap_class_info(heap, 8)
    expect class8.slot_size to be 4096
    expect class8.slots_per_page to be 1
    expect class8.page_count to be 0

    set stats to SimKheap.heap_stats(heap)
    expect stats.pages to be 0
    expect stats.pages_capacity to be 256
    expect stats.classes to be 9
    expect stats.total_slots to be 0
    expect stats.used_slots to be 0
    expect stats.free_slots to be 0
    expect SimKheap.heap_make(4096, 8192).region_size to be 8192
end

test "kheap-allocator: first allocation carves a slab page and returns an aligned slot"
    import SimKheap
    set heap to SimKheap.heap_new(1048576, 65536)
    set first to SimKheap.heap_alloc(heap, 1)
    expect first.ok to be yes
    expect first.address to be 1048576
    expect first.class_index to be 0
    expect first.slot_size to be 16
    expect first.page to be 0
    expect first.slot to be 0
    expect first.reason to be "ok"
    set heap to first.heap
    expect heap.grows to be 1
    expect SimKheap.heap_page_count(heap) to be 1
    expect heap.next_base to be 1052672
    expect heap.allocations to be 1
    expect heap.bytes_used to be 16
    expect heap.peak_bytes to be 16
    expect first.address mod 16 to be 0
    expect SimKheap.heap_validate(heap).ok to be yes

    set class0 to SimKheap.heap_class_info(heap, 0)
    expect class0.page_count to be 1
    expect class0.total_slots to be 256
    expect class0.used to be 1
    expect class0.free to be 255
    expect class0.grows to be 1

    set second to SimKheap.heap_alloc(heap, 16)
    expect second.ok to be yes
    expect second.address to be 1048592
    expect second.slot to be 1
    expect second.heap.allocations to be 2
    expect second.heap.bytes_used to be 32
    expect second.heap.grows to be 1
    set heap to second.heap

    set third to SimKheap.heap_alloc(heap, 17)
    expect third.ok to be yes
    expect third.class_index to be 1
    expect third.slot_size to be 32
    expect third.page to be 1
    expect third.slot to be 0
    expect third.address to be 1052672
    expect third.heap.grows to be 2
    expect third.heap.pages[1].base to be 1052672
    expect third.heap.pages[1].base mod 4096 to be 0
    expect SimKheap.heap_validate(third.heap).ok to be yes
end

test "kheap-allocator: slabs fill before growing and the next page is contiguous"
    import SimKheap
    set heap to SimKheap.heap_new(0, 8192)
    set last_address to -1
    for each i from 0 to 255
        set result to SimKheap.heap_alloc(heap, 8)
        expect result.ok to be yes
        expect result.class_index to be 0
        expect result.page to be 0
        expect result.slot to be i
        expect result.address to be i * 16
        set last_address to result.address
        set heap to result.heap
    end
    expect last_address to be 4080
    expect heap.grows to be 1
    expect SimKheap.heap_page_count(heap) to be 1
    expect SimKheap.heap_used_slots(heap) to be 256
    expect SimKheap.heap_free_slots(heap) to be 0

    set overflow to SimKheap.heap_alloc(heap, 8)
    expect overflow.ok to be yes
    expect overflow.page to be 1
    expect overflow.slot to be 0
    expect overflow.address to be 4096
    set heap to overflow.heap
    expect heap.grows to be 2
    expect SimKheap.heap_page_count(heap) to be 2
    expect heap.pages[1].base to be 4096
    expect SimKheap.heap_used_slots(heap) to be 257
    expect SimKheap.heap_free_slots(heap) to be 255
    expect SimKheap.heap_validate(heap).ok to be yes
end

test "kheap-allocator: freed slabs are reused before new pages are carved"
    import SimKheap
    set heap to SimKheap.heap_new(0, 65536)
    set a to SimKheap.heap_alloc(heap, 32)
    set heap to a.heap
    set b to SimKheap.heap_alloc(heap, 32)
    set heap to b.heap
    set c to SimKheap.heap_alloc(heap, 32)
    set heap to c.heap
    expect a.address to be 0
    expect b.address to be 32
    expect c.address to be 64
    expect heap.grows to be 1

    set freed to SimKheap.heap_free(heap, b.address)
    expect freed.ok to be yes
    expect freed.reason to be "ok"
    expect freed.heap.frees to be 1
    expect freed.heap.bytes_used to be 64
    set heap to freed.heap
    expect SimKheap.heap_used_slots(heap) to be 2

    set reused to SimKheap.heap_alloc(heap, 32)
    expect reused.ok to be yes
    expect reused.address to be b.address
    expect reused.page to be b.page
    expect reused.slot to be b.slot
    expect reused.heap.grows to be 1
    expect reused.heap.allocations to be 4
    set heap to reused.heap

    set freed_c to SimKheap.heap_free(heap, c.address)
    set heap to freed_c.heap
    set freed_a to SimKheap.heap_free(heap, a.address)
    set heap to freed_a.heap
    expect SimKheap.heap_used_slots(heap) to be 1
    expect SimKheap.heap_free_slots(heap) to be 127

    set reused_a to SimKheap.heap_alloc(heap, 32)
    expect reused_a.ok to be yes
    expect reused_a.address to be a.address
    expect reused_a.heap.grows to be 1
    expect SimKheap.heap_validate(reused_a.heap).ok to be yes
end

test "kheap-allocator: double free and invalid pointers are refused"
    import SimKheap
    set heap to SimKheap.heap_new(0, 65536)
    set first to SimKheap.heap_alloc(heap, 16)
    set heap to first.heap
    set freed to SimKheap.heap_free(heap, first.address)
    expect freed.ok to be yes
    set heap to freed.heap
    expect SimKheap.heap_used_slots(heap) to be 0

    set again to SimKheap.heap_free(heap, first.address)
    expect again.ok to be no
    expect again.reason to be "double_free"
    expect again.heap.double_frees to be 1
    expect again.heap.frees to be 1
    expect SimKheap.heap_used_slots(again.heap) to be 0
    set heap to again.heap

    set misaligned to SimKheap.heap_free(heap, first.address + 1)
    expect misaligned.ok to be no
    expect misaligned.reason to be "bad_pointer"
    expect misaligned.heap.bad_frees to be 1
    set heap to misaligned.heap

    set below to SimKheap.heap_free(heap, -1)
    expect below.ok to be no
    expect below.reason to be "bad_pointer"
    expect below.heap.bad_frees to be 2
    set heap to below.heap

    set above to SimKheap.heap_free(heap, 65536 * 4)
    expect above.ok to be no
    expect above.reason to be "bad_pointer"
    expect above.heap.bad_frees to be 3
    set heap to above.heap

    expect SimKheap.heap_validate(heap).ok to be yes
    set reused to SimKheap.heap_alloc(heap, 16)
    expect reused.ok to be yes
    expect reused.address to be first.address
    expect reused.heap.grows to be 1
end

test "kheap-allocator: size classes keep independent pages and free lists"
    import SimKheap
    set heap to SimKheap.heap_new(0, 65536)
    set small to SimKheap.heap_alloc(heap, 16)
    set heap to small.heap
    set large to SimKheap.heap_alloc(heap, 1024)
    set heap to large.heap
    expect small.class_index to be 0
    expect small.page to be 0
    expect small.address to be 0
    expect large.class_index to be 6
    expect large.page to be 1
    expect large.address to be 4096
    expect heap.grows to be 2

    set freed_small to SimKheap.heap_free(heap, small.address)
    set heap to freed_small.heap
    set class0 to SimKheap.heap_class_info(heap, 0)
    set class6 to SimKheap.heap_class_info(heap, 6)
    expect class0.used to be 0
    expect class0.free to be 256
    expect class6.used to be 1
    expect class6.free to be 3
    expect SimKheap.heap_page_count(heap) to be 2

    set large2 to SimKheap.heap_alloc(heap, 1000)
    expect large2.ok to be yes
    expect large2.class_index to be 6
    expect large2.page to be 1
    expect large2.slot to be 1
    expect large2.address to be 5120
    expect large2.heap.grows to be 2
    set heap to large2.heap

    set small2 to SimKheap.heap_alloc(heap, 1)
    expect small2.ok to be yes
    expect small2.class_index to be 0
    expect small2.page to be 0
    expect small2.slot to be 0
    expect small2.address to be 0
    expect small2.heap.grows to be 2
    expect SimKheap.heap_validate(small2.heap).ok to be yes
end

test "kheap-allocator: oversized and negative requests fail without touching slabs"
    import SimKheap
    set heap to SimKheap.heap_new(0, 4096)
    set large to SimKheap.heap_alloc(heap, 4097)
    expect large.ok to be no
    expect large.reason to be "too_large"
    expect large.address to be -1
    expect large.class_index to be -1
    expect large.heap.invalid_sizes to be 1
    expect large.heap.grows to be 0
    expect SimKheap.heap_page_count(large.heap) to be 0
    set heap to large.heap

    set negative to SimKheap.heap_alloc(heap, -1)
    expect negative.ok to be no
    expect negative.reason to be "bad_size"
    expect negative.heap.invalid_sizes to be 2
    expect negative.heap.grows to be 0
    set heap to negative.heap

    set zero to SimKheap.heap_alloc(heap, 0)
    expect zero.ok to be yes
    expect zero.class_index to be 0
    expect zero.slot_size to be 16
    expect zero.address to be 0
    expect zero.heap.grows to be 1
    set heap to zero.heap

    set full to SimKheap.heap_alloc(heap, 4096)
    expect full.ok to be no
    expect full.reason to be "out_of_memory"
    expect full.heap.failed_allocs to be 1
    expect full.heap.grows to be 1
    expect SimKheap.heap_page_count(full.heap) to be 1
    expect SimKheap.heap_validate(full.heap).ok to be yes
end

test "kheap-allocator: accounting tracks used and peak bytes across frees"
    import SimKheap
    set heap to SimKheap.heap_new(0, 65536)
    set a to SimKheap.heap_alloc(heap, 1)
    set heap to a.heap
    set b to SimKheap.heap_alloc(heap, 17)
    set heap to b.heap
    set c to SimKheap.heap_alloc(heap, 100)
    set heap to c.heap
    expect a.slot_size to be 16
    expect b.slot_size to be 32
    expect c.slot_size to be 128
    expect heap.bytes_used to be 176
    expect heap.peak_bytes to be 176
    expect SimKheap.heap_used_slots(heap) to be 3

    set freed to SimKheap.heap_free(heap, b.address)
    expect freed.heap.bytes_used to be 144
    expect freed.heap.peak_bytes to be 176
    expect freed.heap.frees to be 1
    set heap to freed.heap

    set d to SimKheap.heap_alloc(heap, 20)
    expect d.ok to be yes
    expect d.class_index to be 1
    expect d.address to be b.address
    expect d.heap.bytes_used to be 176
    expect d.heap.peak_bytes to be 176
    expect d.heap.grows to be 3
    set heap to d.heap

    set f1 to SimKheap.heap_free(heap, a.address)
    set heap to f1.heap
    set f2 to SimKheap.heap_free(heap, c.address)
    set heap to f2.heap
    set f3 to SimKheap.heap_free(heap, d.address)
    set heap to f3.heap
    expect heap.bytes_used to be 0
    expect heap.peak_bytes to be 176
    expect SimKheap.heap_used_slots(heap) to be 0
    expect SimKheap.heap_is_empty(heap) to be yes
    expect SimKheap.heap_validate(heap).ok to be yes
end

test "kheap-allocator: page and slot geometry stay aligned for every class"
    import SimKheap
    set heap to SimKheap.heap_new(1048576, 65536)
    set requests to [1, 17, 33, 65, 129, 257, 513, 1025, 2049]
    set index to 0
    for each request in requests
        set result to SimKheap.heap_alloc(heap, request)
        expect result.ok to be yes
        expect result.class_index to be index
        expect result.page to be index
        expect result.slot to be 0
        expect result.address mod result.slot_size to be 0
        expect result.heap.pages[index].base mod 4096 to be 0
        expect result.address to be result.heap.pages[index].base
        expect result.heap.classes[index].slots_per_page to be floor(4096 / result.slot_size)
        set heap to result.heap
        set index to index + 1
    end
    expect heap.grows to be 9
    expect SimKheap.heap_page_count(heap) to be 9
    expect SimKheap.heap_used_slots(heap) to be 9
    expect SimKheap.heap_total_slots(heap) to be 511
    expect SimKheap.heap_validate(heap).ok to be yes

    set stats to SimKheap.heap_stats(heap)
    expect stats.pages to be 9
    expect stats.grows to be 9
    expect stats.allocations to be 9
    expect stats.used_slots to be 9
    expect stats.free_slots to be 502
    expect stats.bytes_used to be 8176
    expect stats.peak_bytes to be 8176
end

test "kheap-allocator: kernel-style aliases drive the same slab heap"
    import SimKheap
    set heap to SimKheap.kheap_new(4096, 8192)
    expect heap.base to be 4096
    expect heap.region_size to be 8192
    expect SimKheap.new_heap(0, 4096).base to be 0
    expect SimKheap.make_heap(0, 4096).region_size to be 4096
    expect SimKheap.kheap_new_default().base to be 1048576
    set a to SimKheap.kheap_alloc(heap, 24)
    expect a.ok to be yes
    expect a.class_index to be 1
    expect a.slot_size to be 32
    expect a.address to be 4096
    set heap to a.heap
    set b to SimKheap.kheap_alloc(heap, 24)
    expect b.ok to be yes
    expect b.address to be 4128
    set heap to b.heap
    expect SimKheap.kheap_stats(heap).used_slots to be 2
    expect SimKheap.kheap_validate(heap).ok to be yes
    set freed to SimKheap.kheap_free(heap, a.address)
    expect freed.ok to be yes
    expect SimKheap.kheap_stats(freed.heap).used_slots to be 1
    expect SimKheap.kheap_validate(freed.heap).ok to be yes
end
