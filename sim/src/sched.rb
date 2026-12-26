module SimSched
    constant MAX_TASKS to 64
    constant MAX_PRIORITIES to 8
    constant DEFAULT_QUANTUM to 4
    constant DEFAULT_WORKERS to 4
    constant DEFAULT_QUEUE_CAPACITY to 8
    constant PRIORITY_HIGH to 0
    constant PRIORITY_NORMAL to 4
    constant PRIORITY_LOW to 7
    constant STATE_READY to "ready"
    constant STATE_RUNNING to "running"
    constant STATE_BLOCKED to "blocked"
    constant STATE_BLOCKED_SEND to "blocked_send"
    constant STATE_BLOCKED_RECV to "blocked_recv"
    constant STATE_SLEEPING to "sleeping"
    constant STATE_TERMINATED to "terminated"

    to list_set(v001_items, v001_index, v001_value)
        set v001_out to []
        set v001_i to 0
        for each v001_item in v001_items
            if v001_i is v001_index then
                set v001_out to push(v001_out, v001_value)
            else
                set v001_out to push(v001_out, v001_item)
            end
            set v001_i to v001_i + 1
        end
        give back v001_out
    end

    to list_remove_at(v002_items, v002_index)
        set v002_out to []
        set v002_i to 0
        for each v002_item in v002_items
            if v002_i is not v002_index then
                set v002_out to push(v002_out, v002_item)
            end
            set v002_i to v002_i + 1
        end
        give back v002_out
    end

    to list_index_of(v003_items, v003_value)
        set v003_i to 0
        for each v003_item in v003_items
            if v003_item is v003_value then
                give back v003_i
            end
            set v003_i to v003_i + 1
        end
        give back -1
    end

    to clamp_positive(v004_value, v004_fallback)
        if v004_value <= 0 then
            give back v004_fallback
        end
        give back v004_value
    end

    to context_new()
        give back {pc: 0, sp: 0, regs: [], steps: 0, tid: -1}
    end

    to context_with(v006_pc, v006_sp, v006_regs)
        give back {pc: v006_pc, sp: v006_sp, regs: v006_regs, steps: 0, tid: -1}
    end

    to cpu_set_tid(v007_sched, v007_tid)
        set v007_ctx to v007_sched.cpu
        set v007_ctx.tid to v007_tid
        set v007_sched.cpu to v007_ctx
        give back v007_sched
    end

    to queue_new(v008_capacity)
        give back {
            capacity: clamp_positive(v008_capacity, 1),
            items: [],
            pushes: 0,
            pops: 0,
            full_count: 0,
            empty_count: 0
        }
    end

    to queue_size(v009_queue)
        give back length(v009_queue.items)
    end

    to queue_remaining(v010_queue)
        give back v010_queue.capacity - length(v010_queue.items)
    end

    to queue_is_empty(v011_queue)
        if length(v011_queue.items) is 0 then
            give back yes
        end
        give back no
    end

    to queue_is_full(v012_queue)
        if length(v012_queue.items) >= v012_queue.capacity then
            give back yes
        end
        give back no
    end

    to queue_peek(v013_queue)
        if length(v013_queue.items) is 0 then
            give back {ok: no, queue: v013_queue, value: nothing, reason: "empty"}
        end
        give back {ok: yes, queue: v013_queue, value: v013_queue.items[0], reason: "ok"}
    end

    to queue_push(v014_queue, v014_value)
        if queue_is_full(v014_queue) is yes then
            set v014_queue.full_count to v014_queue.full_count + 1
            give back {ok: no, queue: v014_queue, value: v014_value, reason: "full"}
        end
        set v014_queue.items to push(v014_queue.items, v014_value)
        set v014_queue.pushes to v014_queue.pushes + 1
        give back {ok: yes, queue: v014_queue, value: v014_value, reason: "ok"}
    end

    to queue_pop(v015_queue)
        if length(v015_queue.items) is 0 then
            set v015_queue.empty_count to v015_queue.empty_count + 1
            give back {ok: no, queue: v015_queue, value: nothing, reason: "empty"}
        end
        set v015_value to v015_queue.items[0]
        set v015_queue.items to list_remove_at(v015_queue.items, 0)
        set v015_queue.pops to v015_queue.pops + 1
        give back {ok: yes, queue: v015_queue, value: v015_value, reason: "ok"}
    end

    to queue_clear(v016_queue)
        set v016_queue.items to []
        give back v016_queue
    end

    to empty_buckets()
        set v017_buckets to []
        repeat MAX_PRIORITIES times
            set v017_buckets to push(v017_buckets, [])
        end
        give back v017_buckets
    end

    to new_worker(v018_worker_id)
        give back {
            id: v018_worker_id,
            buckets: empty_buckets(),
            count: 0,
            pushes: 0,
            pops: 0,
            steals: 0
        }
    end

    to worker_push(v019_worker, v019_tid, v019_priority)
        set v019_bucket to v019_worker.buckets[v019_priority]
        set v019_bucket to push(v019_bucket, v019_tid)
        set v019_worker.buckets to list_set(v019_worker.buckets, v019_priority, v019_bucket)
        set v019_worker.count to v019_worker.count + 1
        set v019_worker.pushes to v019_worker.pushes + 1
        give back v019_worker
    end

    to worker_pop_highest(v020_worker)
        set v020_priority to 0
        while v020_priority < MAX_PRIORITIES
            set v020_bucket to v020_worker.buckets[v020_priority]
            if length(v020_bucket) > 0 then
                set v020_tid to v020_bucket[0]
                set v020_bucket to list_remove_at(v020_bucket, 0)
                set v020_worker.buckets to list_set(v020_worker.buckets, v020_priority, v020_bucket)
                set v020_worker.count to v020_worker.count - 1
                set v020_worker.pops to v020_worker.pops + 1
                give back {ok: yes, worker: v020_worker, tid: v020_tid, priority: v020_priority}
            end
            set v020_priority to v020_priority + 1
        end
        give back {ok: no, worker: v020_worker, tid: -1, priority: -1}
    end

    to worker_remove(v021_worker, v021_tid)
        set v021_buckets to []
        set v021_removed to 0
        for each v021_bucket in v021_worker.buckets
            set v021_kept to []
            for each v021_item in v021_bucket
                if v021_item is v021_tid then
                    set v021_removed to v021_removed + 1
                else
                    set v021_kept to push(v021_kept, v021_item)
                end
            end
            set v021_buckets to push(v021_buckets, v021_kept)
        end
        set v021_worker.buckets to v021_buckets
        set v021_worker.count to v021_worker.count - v021_removed
        give back {worker: v021_worker, removed: v021_removed}
    end

    to empty_task_table()
        set v022_tasks to []
        repeat MAX_TASKS times
            set v022_tasks to push(v022_tasks, nothing)
        end
        give back v022_tasks
    end

    to new_scheduler_with(v023_worker_count, v023_quantum)
        set v023_workers_count to clamp_positive(v023_worker_count, 1)
        set v023_slice to clamp_positive(v023_quantum, DEFAULT_QUANTUM)
        set v023_workers to []
        set v023_i to 0
        while v023_i < v023_workers_count
            set v023_workers to push(v023_workers, new_worker(v023_i))
            set v023_i to v023_i + 1
        end
        give back {
            tasks: empty_task_table(),
            workers: v023_workers,
            worker_count: v023_workers_count,
            current: -1,
            current_worker: 0,
            cpu: context_new(),
            quantum: v023_slice,
            clock: 0,
            timer_ticks: 0,
            next_pid: 1,
            created: 0,
            terminated: 0,
            context_switches: 0,
            preemptions: 0,
            yields: 0,
            sleeps: 0,
            wakes: 0,
            steals: 0,
            ipc_sent: 0,
            ipc_recv: 0,
            ipc_blocked: 0,
            ipc_delivered: 0,
            ipc_wakes: 0,
            channels: [],
            last_reason: ""
        }
    end

    to new_scheduler()
        give back new_scheduler_with(DEFAULT_WORKERS, DEFAULT_QUANTUM)
    end

    to make_scheduler()
        give back new_scheduler()
    end

    to scheduler_new()
        give back new_scheduler()
    end

    to make_scheduler_with(v027_worker_count, v027_quantum)
        give back new_scheduler_with(v027_worker_count, v027_quantum)
    end

    to scheduler_new_with(v028_worker_count, v028_quantum)
        give back new_scheduler_with(v028_worker_count, v028_quantum)
    end

    to tcb_new(v029_tid, v029_pid, v029_name, v029_priority, v029_quantum, v029_context)
        give back {
            tid: v029_tid,
            pid: v029_pid,
            name: v029_name,
            priority: v029_priority,
            quantum: v029_quantum,
            remaining: v029_quantum,
            state: STATE_READY,
            context: v029_context,
            worker: -1,
            cpu_ticks: 0,
            total_ticks: 0,
            switches: 0,
            wake_tick: -1,
            block_reason: "",
            ipc_wait_channel: "",
            ipc_pending: nothing,
            ipc_result: nothing
        }
    end

    to task_slot(v030_sched, v030_tid)
        if v030_tid < 0 then
            give back nothing
        end
        if v030_tid >= MAX_TASKS then
            give back nothing
        end
        give back v030_sched.tasks[v030_tid]
    end

    to task_set(v031_sched, v031_tid, v031_task)
        set v031_sched.tasks to list_set(v031_sched.tasks, v031_tid, v031_task)
        give back v031_sched
    end

    to find_free_slot(v032_tasks)
        set v032_i to 0
        while v032_i < MAX_TASKS
            if v032_tasks[v032_i] is nothing then
                give back v032_i
            end
            set v032_i to v032_i + 1
        end
        give back -1
    end

    to task_valid(v033_sched, v033_tid)
        if task_slot(v033_sched, v033_tid) is nothing then
            give back no
        end
        give back yes
    end

    to find_tid_by_pid(v034_sched, v034_pid)
        set v034_i to 0
        while v034_i < MAX_TASKS
            set v034_task to v034_sched.tasks[v034_i]
            if v034_task is not nothing then
                if v034_task.pid is v034_pid then
                    give back v034_i
                end
            end
            set v034_i to v034_i + 1
        end
        give back -1
    end

    to task_by_pid(v035_sched, v035_pid)
        set v035_tid to find_tid_by_pid(v035_sched, v035_pid)
        give back task_slot(v035_sched, v035_tid)
    end

    to task_state(v036_sched, v036_tid)
        set v036_task to task_slot(v036_sched, v036_tid)
        if v036_task is nothing then
            give back ""
        end
        give back v036_task.state
    end

    to task_pid(v037_sched, v037_tid)
        set v037_task to task_slot(v037_sched, v037_tid)
        if v037_task is nothing then
            give back -1
        end
        give back v037_task.pid
    end

    to task_count(v038_sched)
        set v038_count to 0
        for each v038_task in v038_sched.tasks
            if v038_task is not nothing then
                set v038_count to v038_count + 1
            end
        end
        give back v038_count
    end

    to active_task_count(v039_sched)
        set v039_count to 0
        for each v039_task in v039_sched.tasks
            if v039_task is not nothing then
                if v039_task.state is not STATE_TERMINATED then
                    set v039_count to v039_count + 1
                end
            end
        end
        give back v039_count
    end

    to current_task(v040_sched)
        give back task_slot(v040_sched, v040_sched.current)
    end

    to current_tid(v041_sched)
        give back v041_sched.current
    end

    to current_pid(v042_sched)
        set v042_task to current_task(v042_sched)
        if v042_task is nothing then
            give back -1
        end
        give back v042_task.pid
    end

    to ready_count(v043_sched)
        set v043_total to 0
        for each v043_worker in v043_sched.workers
            set v043_total to v043_total + v043_worker.count
        end
        give back v043_total
    end

    to scheduler_set_worker(v044_sched, v044_index, v044_worker)
        set v044_sched.workers to list_set(v044_sched.workers, v044_index, v044_worker)
        give back v044_sched
    end

    to choose_worker(v045_sched)
        set v045_best to 0
        set v045_best_count to v045_sched.workers[0].count
        set v045_current to task_slot(v045_sched, v045_sched.current)
        if v045_current is not nothing then
            if v045_current.worker is 0 then
                set v045_best_count to v045_best_count + 1
            end
        end
        set v045_i to 1
        while v045_i < v045_sched.worker_count
            set v045_count to v045_sched.workers[v045_i].count
            if v045_current is not nothing then
                if v045_current.worker is v045_i then
                    set v045_count to v045_count + 1
                end
            end
            if v045_count < v045_best_count then
                set v045_best to v045_i
                set v045_best_count to v045_count
            end
            set v045_i to v045_i + 1
        end
        give back v045_best
    end

    to enqueue_task_on(v046_sched, v046_tid, v046_worker_index)
        set v046_task to task_slot(v046_sched, v046_tid)
        if v046_task is nothing then
            give back v046_sched
        end
        set v046_target to v046_worker_index
        if v046_target < 0 or v046_target >= v046_sched.worker_count then
            set v046_target to choose_worker(v046_sched)
        end
        set v046_worker to v046_sched.workers[v046_target]
        set v046_worker to worker_push(v046_worker, v046_tid, v046_task.priority)
        set v046_sched to scheduler_set_worker(v046_sched, v046_target, v046_worker)
        set v046_task.worker to v046_target
        set v046_sched to task_set(v046_sched, v046_tid, v046_task)
        give back v046_sched
    end

    to enqueue_task(v047_sched, v047_tid)
        give back enqueue_task_on(v047_sched, v047_tid, choose_worker(v047_sched))
    end

    to dequeue_local(v048_sched, v048_worker_index)
        set v048_worker to v048_sched.workers[v048_worker_index]
        set v048_picked to worker_pop_highest(v048_worker)
        set v048_sched to scheduler_set_worker(v048_sched, v048_worker_index, v048_picked.worker)
        give back {ok: v048_picked.ok, scheduler: v048_sched, tid: v048_picked.tid, priority: v048_picked.priority}
    end

    to steal_task(v049_sched, v049_thief_index)
        set v049_offset to 1
        while v049_offset < v049_sched.worker_count
            set v049_victim_index to (v049_thief_index + v049_offset) mod v049_sched.worker_count
            set v049_victim to v049_sched.workers[v049_victim_index]
            set v049_picked to worker_pop_highest(v049_victim)
            if v049_picked.ok is yes then
                set v049_sched to scheduler_set_worker(v049_sched, v049_victim_index, v049_picked.worker)
                set v049_thief to v049_sched.workers[v049_thief_index]
                set v049_thief.steals to v049_thief.steals + 1
                set v049_sched to scheduler_set_worker(v049_sched, v049_thief_index, v049_thief)
                set v049_sched.steals to v049_sched.steals + 1
                give back {
                    ok: yes,
                    scheduler: v049_sched,
                    tid: v049_picked.tid,
                    priority: v049_picked.priority,
                    victim: v049_victim_index
                }
            end
            set v049_offset to v049_offset + 1
        end
        give back {ok: no, scheduler: v049_sched, tid: -1, priority: -1, victim: -1}
    end

    to activate_task(v050_sched, v050_tid)
        set v050_task to task_slot(v050_sched, v050_tid)
        if v050_task is nothing then
            set v050_sched.current to -1
            set v050_sched to cpu_set_tid(v050_sched, -1)
            give back v050_sched
        end
        set v050_task.state to STATE_RUNNING
        if v050_task.remaining <= 0 then
            set v050_task.remaining to v050_task.quantum
        end
        set v050_task.switches to v050_task.switches + 1
        set v050_task.worker to v050_sched.current_worker
        set v050_sched to task_set(v050_sched, v050_tid, v050_task)
        set v050_sched.current to v050_tid
        set v050_sched.cpu to v050_task.context
        set v050_sched to cpu_set_tid(v050_sched, v050_tid)
        set v050_sched.context_switches to v050_sched.context_switches + 1
        give back v050_sched
    end

    to highest_ready_priority(v058_sched)
        set v058_w to 0
        while v058_w < v058_sched.worker_count
            set v058_worker to v058_sched.workers[v058_w]
            set v058_priority to 0
            while v058_priority < MAX_PRIORITIES
                if length(v058_worker.buckets[v058_priority]) > 0 then
                    give back v058_priority
                end
                set v058_priority to v058_priority + 1
            end
            set v058_w to v058_w + 1
        end
        give back -1
    end

    to select_next(v051_sched)
        if v051_sched.current >= 0 then
            give back v051_sched
        end
        set v051_worker_index to v051_sched.current_worker
        if v051_worker_index < 0 or v051_worker_index >= v051_sched.worker_count then
            set v051_worker_index to 0
        end
        set v051_priority to highest_ready_priority(v051_sched)
        if v051_priority < 0 then
            set v051_sched.current to -1
            set v051_sched to cpu_set_tid(v051_sched, -1)
            give back v051_sched
        end
        set v051_source to -1
        if length(v051_sched.workers[v051_worker_index].buckets[v051_priority]) > 0 then
            set v051_source to v051_worker_index
        else
            set v051_offset to 1
            while v051_offset < v051_sched.worker_count and v051_source < 0
                set v051_victim_index to (v051_worker_index + v051_offset) mod v051_sched.worker_count
                if length(v051_sched.workers[v051_victim_index].buckets[v051_priority]) > 0 then
                    set v051_source to v051_victim_index
                end
                set v051_offset to v051_offset + 1
            end
        end
        if v051_source < 0 then
            set v051_sched.current to -1
            set v051_sched to cpu_set_tid(v051_sched, -1)
            give back v051_sched
        end
        if v051_source is v051_worker_index then
            set v051_picked to dequeue_local(v051_sched, v051_worker_index)
            set v051_sched to v051_picked.scheduler
        else
            set v051_victim to v051_sched.workers[v051_source]
            set v051_popped to worker_pop_highest(v051_victim)
            set v051_sched to scheduler_set_worker(v051_sched, v051_source, v051_popped.worker)
            set v051_thief to v051_sched.workers[v051_worker_index]
            set v051_thief.steals to v051_thief.steals + 1
            set v051_sched to scheduler_set_worker(v051_sched, v051_worker_index, v051_thief)
            set v051_sched.steals to v051_sched.steals + 1
            set v051_picked to {ok: yes, scheduler: v051_sched, tid: v051_popped.tid, priority: v051_popped.priority}
            set v051_sched.current_worker to v051_worker_index
        end
        if v051_picked.ok is no then
            set v051_sched.current to -1
            set v051_sched to cpu_set_tid(v051_sched, -1)
            give back v051_sched
        end
        set v051_sched to activate_task(v051_sched, v051_picked.tid)
        give back v051_sched
    end

    to schedule(v052_sched)
        if v052_sched.current >= 0 then
            give back v052_sched
        end
        give back select_next(v052_sched)
    end

    to deschedule_current(v053_sched, v053_new_state)
        set v053_tid to v053_sched.current
        if v053_tid < 0 then
            set v053_sched to cpu_set_tid(v053_sched, -1)
            give back v053_sched
        end
        set v053_task to task_slot(v053_sched, v053_tid)
        if v053_task is not nothing then
            set v053_task.context to v053_sched.cpu
            set v053_ctx to v053_task.context
            set v053_ctx.tid to v053_tid
            set v053_task.context to v053_ctx
            set v053_task.state to v053_new_state
            set v053_task.worker to -1
            set v053_sched to task_set(v053_sched, v053_tid, v053_task)
        end
        set v053_sched.current to -1
        set v053_sched to cpu_set_tid(v053_sched, -1)
        give back v053_sched
    end

    to preempt_current(v054_sched, v054_reason)
        if v054_sched.current < 0 then
            give back v054_sched
        end
        set v054_tid to v054_sched.current
        set v054_task to task_slot(v054_sched, v054_tid)
        set v054_worker_index to v054_sched.current_worker
        if v054_task is not nothing then
            if v054_task.worker >= 0 then
                set v054_worker_index to v054_task.worker
            end
        end
        set v054_sched to deschedule_current(v054_sched, STATE_READY)
        set v054_task to task_slot(v054_sched, v054_tid)
        if v054_task is not nothing then
            set v054_task.remaining to v054_task.quantum
            set v054_sched to task_set(v054_sched, v054_tid, v054_task)
        end
        set v054_sched to enqueue_task_on(v054_sched, v054_tid, v054_worker_index)
        set v054_sched.preemptions to v054_sched.preemptions + 1
        set v054_sched.last_reason to v054_reason
        give back select_next(v054_sched)
    end

    to yield_current(v055_sched)
        if v055_sched.current < 0 then
            give back select_next(v055_sched)
        end
        set v055_tid to v055_sched.current
        set v055_task to task_slot(v055_sched, v055_tid)
        set v055_worker_index to v055_sched.current_worker
        if v055_task is not nothing then
            if v055_task.worker >= 0 then
                set v055_worker_index to v055_task.worker
            end
        end
        set v055_sched to deschedule_current(v055_sched, STATE_READY)
        set v055_task to task_slot(v055_sched, v055_tid)
        if v055_task is not nothing then
            set v055_task.remaining to v055_task.quantum
            set v055_sched to task_set(v055_sched, v055_tid, v055_task)
        end
        set v055_sched to enqueue_task_on(v055_sched, v055_tid, v055_worker_index)
        set v055_sched.yields to v055_sched.yields + 1
        give back select_next(v055_sched)
    end

    to task_yield(v056_sched)
        give back yield_current(v056_sched)
    end

    to yield_task(v057_sched)
        give back yield_current(v057_sched)
    end

    to maybe_preempt_higher(v059_sched)
        if v059_sched.current < 0 then
            give back v059_sched
        end
        set v059_task to task_slot(v059_sched, v059_sched.current)
        if v059_task is nothing then
            give back v059_sched
        end
        set v059_high to highest_ready_priority(v059_sched)
        if v059_high >= 0 and v059_high < v059_task.priority then
            give back preempt_current(v059_sched, "priority")
        end
        give back v059_sched
    end

    to wake_sleepers(v060_sched)
        set v060_i to 0
        while v060_i < MAX_TASKS
            set v060_task to v060_sched.tasks[v060_i]
            if v060_task is not nothing then
                if v060_task.state is STATE_SLEEPING then
                    if v060_task.wake_tick >= 0 and v060_task.wake_tick <= v060_sched.clock then
                        set v060_task.state to STATE_READY
                        set v060_task.wake_tick to -1
                        set v060_task.worker to -1
                        set v060_sched to task_set(v060_sched, v060_i, v060_task)
                        set v060_sched to enqueue_task(v060_sched, v060_i)
                        set v060_sched.wakes to v060_sched.wakes + 1
                    end
                end
            end
            set v060_i to v060_i + 1
        end
        give back v060_sched
    end

    to scheduler_tick(v061_sched)
        set v061_sched.clock to v061_sched.clock + 1
        set v061_sched.timer_ticks to v061_sched.timer_ticks + 1
        set v061_sched to wake_sleepers(v061_sched)
        if v061_sched.current < 0 then
            give back select_next(v061_sched)
        end
        set v061_tid to v061_sched.current
        set v061_task to task_slot(v061_sched, v061_tid)
        if v061_task is nothing then
            set v061_sched.current to -1
            give back select_next(v061_sched)
        end
        if v061_task.state is not STATE_RUNNING then
            set v061_sched.current to -1
            give back select_next(v061_sched)
        end
        set v061_task.cpu_ticks to v061_task.cpu_ticks + 1
        set v061_task.total_ticks to v061_task.total_ticks + 1
        set v061_task.remaining to v061_task.remaining - 1
        set v061_ctx to v061_sched.cpu
        set v061_ctx.steps to v061_ctx.steps + 1
        set v061_sched.cpu to v061_ctx
        set v061_task.context to v061_sched.cpu
        set v061_sched to task_set(v061_sched, v061_tid, v061_task)
        if v061_task.remaining <= 0 then
            give back preempt_current(v061_sched, "quantum")
        end
        give back maybe_preempt_higher(v061_sched)
    end

    to tick(v062_sched)
        give back scheduler_tick(v062_sched)
    end

    to scheduler_run(v063_sched, v063_ticks)
        set v063_remaining to v063_ticks
        while v063_remaining > 0
            set v063_sched to scheduler_tick(v063_sched)
            set v063_remaining to v063_remaining - 1
        end
        give back v063_sched
    end

    to run_ticks(v064_sched, v064_ticks)
        give back scheduler_run(v064_sched, v064_ticks)
    end

    to spawn_with_context_on(v065_sched, v065_name, v065_priority, v065_quantum, v065_context, v065_worker_index)
        if v065_priority < 0 or v065_priority >= MAX_PRIORITIES then
            give back {ok: no, scheduler: v065_sched, tid: -1, pid: -1, reason: "bad_priority"}
        end
        set v065_tid to find_free_slot(v065_sched.tasks)
        if v065_tid < 0 then
            give back {ok: no, scheduler: v065_sched, tid: -1, pid: -1, reason: "table_full"}
        end
        set v065_slice to v065_quantum
        if v065_slice <= 0 then
            set v065_slice to v065_sched.quantum
        end
        set v065_ctx to v065_context
        if v065_ctx is nothing then
            set v065_ctx to context_new()
        end
        set v065_pid to v065_sched.next_pid
        set v065_task to tcb_new(v065_tid, v065_pid, v065_name, v065_priority, v065_slice, v065_ctx)
        set v065_sched to task_set(v065_sched, v065_tid, v065_task)
        set v065_sched.next_pid to v065_pid + 1
        set v065_sched.created to v065_sched.created + 1
        set v065_sched to enqueue_task_on(v065_sched, v065_tid, v065_worker_index)
        if v065_sched.current < 0 then
            set v065_sched to select_next(v065_sched)
        else
            set v065_sched to maybe_preempt_higher(v065_sched)
        end
        give back {ok: yes, scheduler: v065_sched, tid: v065_tid, pid: v065_pid, reason: "ok"}
    end

    to spawn_with_context(v066_sched, v066_name, v066_priority, v066_context)
        give back spawn_with_context_on(v066_sched, v066_name, v066_priority, v066_sched.quantum, v066_context, -1)
    end

    to spawn(v067_sched, v067_name, v067_priority)
        give back spawn_with_context(v067_sched, v067_name, v067_priority, context_new())
    end

    to spawn_quantum(v068_sched, v068_name, v068_priority, v068_quantum)
        give back spawn_with_context_on(v068_sched, v068_name, v068_priority, v068_quantum, context_new(), -1)
    end

    to spawn_on(v069_sched, v069_name, v069_priority, v069_worker_index)
        give back spawn_with_context_on(v069_sched, v069_name, v069_priority, v069_sched.quantum, context_new(), v069_worker_index)
    end

    to spawn_task(v070_sched, v070_name, v070_priority)
        give back spawn(v070_sched, v070_name, v070_priority)
    end

    to create_task(v071_sched, v071_name, v071_priority)
        give back spawn(v071_sched, v071_name, v071_priority)
    end

    to remove_task_from_queues(v072_sched, v072_tid)
        set v072_w to 0
        while v072_w < v072_sched.worker_count
            set v072_worker to v072_sched.workers[v072_w]
            set v072_removed to worker_remove(v072_worker, v072_tid)
            set v072_sched to scheduler_set_worker(v072_sched, v072_w, v072_removed.worker)
            set v072_w to v072_w + 1
        end
        give back v072_sched
    end

    to remove_from_channels(v073_sched, v073_tid)
        set v073_channels to []
        for each v073_channel in v073_sched.channels
            set v073_senders to []
            for each v073_sender in v073_channel.senders
                if v073_sender is not v073_tid then
                    set v073_senders to push(v073_senders, v073_sender)
                end
            end
            set v073_receivers to []
            for each v073_receiver in v073_channel.receivers
                if v073_receiver is not v073_tid then
                    set v073_receivers to push(v073_receivers, v073_receiver)
                end
            end
            set v073_channel.senders to v073_senders
            set v073_channel.receivers to v073_receivers
            set v073_channels to push(v073_channels, v073_channel)
        end
        set v073_sched.channels to v073_channels
        give back v073_sched
    end

    to terminate_task(v074_sched, v074_tid)
        if v074_tid < 0 or v074_tid >= MAX_TASKS then
            give back {ok: no, scheduler: v074_sched, tid: v074_tid, reason: "bad_tid"}
        end
        set v074_task to task_slot(v074_sched, v074_tid)
        if v074_task is nothing then
            give back {ok: no, scheduler: v074_sched, tid: v074_tid, reason: "bad_tid"}
        end
        if v074_task.state is STATE_TERMINATED then
            give back {ok: no, scheduler: v074_sched, tid: v074_tid, reason: "already_terminated"}
        end
        set v074_was_current to no
        if v074_sched.current is v074_tid then
            set v074_sched to deschedule_current(v074_sched, STATE_TERMINATED)
            set v074_was_current to yes
        else
            set v074_sched to remove_task_from_queues(v074_sched, v074_tid)
            set v074_task to task_slot(v074_sched, v074_tid)
            if v074_task is not nothing then
                set v074_task.state to STATE_TERMINATED
                set v074_task.worker to -1
                set v074_sched to task_set(v074_sched, v074_tid, v074_task)
            end
        end
        set v074_sched to remove_from_channels(v074_sched, v074_tid)
        set v074_sched.terminated to v074_sched.terminated + 1
        if v074_was_current is yes then
            set v074_sched to select_next(v074_sched)
        end
        give back {ok: yes, scheduler: v074_sched, tid: v074_tid, reason: "ok"}
    end

    to task_exit(v075_sched)
        if v075_sched.current < 0 then
            give back {ok: no, scheduler: v075_sched, tid: -1, reason: "no_current"}
        end
        give back terminate_task(v075_sched, v075_sched.current)
    end

    to block_current(v076_sched, v076_reason)
        if v076_sched.current < 0 then
            give back v076_sched
        end
        set v076_tid to v076_sched.current
        set v076_sched to deschedule_current(v076_sched, STATE_BLOCKED)
        set v076_task to task_slot(v076_sched, v076_tid)
        if v076_task is not nothing then
            set v076_task.state to STATE_BLOCKED
            set v076_task.block_reason to v076_reason
            set v076_task.worker to -1
            set v076_sched to task_set(v076_sched, v076_tid, v076_task)
        end
        give back select_next(v076_sched)
    end

    to sleep_current(v077_sched, v077_ticks)
        if v077_sched.current < 0 then
            give back v077_sched
        end
        set v077_tid to v077_sched.current
        set v077_sched to deschedule_current(v077_sched, STATE_SLEEPING)
        set v077_task to task_slot(v077_sched, v077_tid)
        if v077_task is not nothing then
            set v077_task.state to STATE_SLEEPING
            set v077_task.wake_tick to v077_sched.clock + v077_ticks
            if v077_ticks <= 0 then
                set v077_task.wake_tick to v077_sched.clock
            end
            set v077_task.worker to -1
            set v077_sched to task_set(v077_sched, v077_tid, v077_task)
        end
        set v077_sched.sleeps to v077_sched.sleeps + 1
        give back select_next(v077_sched)
    end

    to task_sleep(v078_sched, v078_ticks)
        give back sleep_current(v078_sched, v078_ticks)
    end

    to wake_task(v079_sched, v079_tid)
        set v079_task to task_slot(v079_sched, v079_tid)
        if v079_task is nothing then
            give back {ok: no, scheduler: v079_sched, tid: v079_tid, reason: "bad_tid"}
        end
        if v079_task.state is STATE_BLOCKED or v079_task.state is STATE_BLOCKED_SEND or v079_task.state is STATE_BLOCKED_RECV or v079_task.state is STATE_SLEEPING then
            set v079_task.state to STATE_READY
            set v079_task.wake_tick to -1
            set v079_task.block_reason to ""
            set v079_task.worker to -1
            set v079_sched to task_set(v079_sched, v079_tid, v079_task)
            set v079_sched to enqueue_task(v079_sched, v079_tid)
            set v079_sched.wakes to v079_sched.wakes + 1
            if v079_sched.current < 0 then
                set v079_sched to select_next(v079_sched)
            else
                set v079_sched to maybe_preempt_higher(v079_sched)
            end
            give back {ok: yes, scheduler: v079_sched, tid: v079_tid, reason: "ok"}
        end
        give back {ok: no, scheduler: v079_sched, tid: v079_tid, reason: "not_blocked"}
    end

    to task_set_context(v080_sched, v080_tid, v080_context)
        set v080_task to task_slot(v080_sched, v080_tid)
        if v080_task is nothing then
            give back {ok: no, scheduler: v080_sched, reason: "bad_tid"}
        end
        set v080_task.context to v080_context
        set v080_sched to task_set(v080_sched, v080_tid, v080_task)
        if v080_sched.current is v080_tid then
            set v080_sched.cpu to v080_context
            set v080_sched to cpu_set_tid(v080_sched, v080_tid)
        end
        give back {ok: yes, scheduler: v080_sched, reason: "ok"}
    end

    to channel_new(v081_name, v081_capacity)
        give back {
            name: v081_name,
            queue: queue_new(v081_capacity),
            senders: [],
            receivers: []
        }
    end

    to channel_index(v082_sched, v082_name)
        set v082_i to 0
        for each v082_channel in v082_sched.channels
            if v082_channel.name is v082_name then
                give back v082_i
            end
            set v082_i to v082_i + 1
        end
        give back -1
    end

    to channel_count(v083_sched)
        give back length(v083_sched.channels)
    end

    to ipc_open(v084_sched, v084_name, v084_capacity)
        set v084_index to channel_index(v084_sched, v084_name)
        if v084_index >= 0 then
            give back {
                ok: no,
                scheduler: v084_sched,
                channel: v084_sched.channels[v084_index],
                index: v084_index,
                reason: "exists"
            }
        end
        set v084_channel to channel_new(v084_name, v084_capacity)
        set v084_sched.channels to push(v084_sched.channels, v084_channel)
        give back {
            ok: yes,
            scheduler: v084_sched,
            channel: v084_channel,
            index: length(v084_sched.channels) - 1,
            reason: "ok"
        }
    end

    to open_channel(v085_sched, v085_name, v085_capacity)
        give back ipc_open(v085_sched, v085_name, v085_capacity)
    end

    to ensure_channel(v086_sched, v086_name)
        set v086_index to channel_index(v086_sched, v086_name)
        if v086_index >= 0 then
            give back {
                ok: yes,
                scheduler: v086_sched,
                channel: v086_sched.channels[v086_index],
                index: v086_index,
                created: no
            }
        end
        set v086_channel to channel_new(v086_name, DEFAULT_QUEUE_CAPACITY)
        set v086_sched.channels to push(v086_sched.channels, v086_channel)
        give back {
            ok: yes,
            scheduler: v086_sched,
            channel: v086_channel,
            index: length(v086_sched.channels) - 1,
            created: yes
        }
    end

    to ipc_queue_size(v087_sched, v087_name)
        set v087_index to channel_index(v087_sched, v087_name)
        if v087_index < 0 then
            give back 0
        end
        give back queue_size(v087_sched.channels[v087_index].queue)
    end

    to ipc_pending_senders(v088_sched, v088_name)
        set v088_index to channel_index(v088_sched, v088_name)
        if v088_index < 0 then
            give back 0
        end
        give back length(v088_sched.channels[v088_index].senders)
    end

    to ipc_pending_receivers(v089_sched, v089_name)
        set v089_index to channel_index(v089_sched, v089_name)
        if v089_index < 0 then
            give back 0
        end
        give back length(v089_sched.channels[v089_index].receivers)
    end

    to ipc_send(v090_sched, v090_name, v090_value)
        set v090_ensured to ensure_channel(v090_sched, v090_name)
        set v090_sched to v090_ensured.scheduler
        set v090_index to v090_ensured.index
        set v090_channel to v090_sched.channels[v090_index]
        set v090_delivered to no
        while length(v090_channel.receivers) > 0 and v090_delivered is no
            set v090_receiver_tid to v090_channel.receivers[0]
            set v090_channel.receivers to list_remove_at(v090_channel.receivers, 0)
            set v090_receiver to task_slot(v090_sched, v090_receiver_tid)
            if v090_receiver is not nothing then
                if v090_receiver.state is STATE_BLOCKED_RECV then
                    set v090_receiver.ipc_result to v090_value
                    set v090_receiver.state to STATE_READY
                    set v090_receiver.ipc_wait_channel to ""
                    set v090_receiver.worker to -1
                    set v090_sched to task_set(v090_sched, v090_receiver_tid, v090_receiver)
                    set v090_sched to enqueue_task(v090_sched, v090_receiver_tid)
                    set v090_delivered to yes
                end
            end
        end
        if v090_delivered is yes then
            set v090_sched.channels to list_set(v090_sched.channels, v090_index, v090_channel)
            set v090_sched.ipc_sent to v090_sched.ipc_sent + 1
            set v090_sched.ipc_delivered to v090_sched.ipc_delivered + 1
            if v090_sched.current < 0 then
                set v090_sched to select_next(v090_sched)
            else
                set v090_sched to maybe_preempt_higher(v090_sched)
            end
            give back {
                ok: yes,
                scheduler: v090_sched,
                blocked: no,
                delivered: yes,
                reason: "delivered"
            }
        end
        set v090_pushed to queue_push(v090_channel.queue, v090_value)
        set v090_channel.queue to v090_pushed.queue
        if v090_pushed.ok is yes then
            set v090_sched.channels to list_set(v090_sched.channels, v090_index, v090_channel)
            set v090_sched.ipc_sent to v090_sched.ipc_sent + 1
            set v090_sched to maybe_preempt_higher(v090_sched)
            give back {
                ok: yes,
                scheduler: v090_sched,
                blocked: no,
                delivered: no,
                reason: "queued"
            }
        end
        set v090_sched.channels to list_set(v090_sched.channels, v090_index, v090_channel)
        if v090_sched.current >= 0 then
            set v090_sender_tid to v090_sched.current
            set v090_sender to task_slot(v090_sched, v090_sender_tid)
            if v090_sender is not nothing then
                if v090_sender.state is STATE_RUNNING then
                    set v090_sender.state to STATE_BLOCKED_SEND
                    set v090_sender.ipc_wait_channel to v090_name
                    set v090_sender.ipc_pending to v090_value
                    set v090_sender.worker to -1
                    set v090_sched to task_set(v090_sched, v090_sender_tid, v090_sender)
                    set v090_channel.senders to push(v090_channel.senders, v090_sender_tid)
                    set v090_sched.channels to list_set(v090_sched.channels, v090_index, v090_channel)
                    set v090_sched to deschedule_current(v090_sched, STATE_BLOCKED_SEND)
                    set v090_sched.ipc_blocked to v090_sched.ipc_blocked + 1
                    set v090_sched to select_next(v090_sched)
                    give back {
                        ok: no,
                        scheduler: v090_sched,
                        blocked: yes,
                        delivered: no,
                        sender: v090_sender_tid,
                        reason: "full"
                    }
                end
            end
        end
        give back {
            ok: no,
            scheduler: v090_sched,
            blocked: no,
            delivered: no,
            reason: "full"
        }
    end

    to ipc_send_nowait(v091_sched, v091_name, v091_value)
        set v091_ensured to ensure_channel(v091_sched, v091_name)
        set v091_sched to v091_ensured.scheduler
        set v091_index to v091_ensured.index
        set v091_channel to v091_sched.channels[v091_index]
        set v091_delivered to no
        while length(v091_channel.receivers) > 0 and v091_delivered is no
            set v091_receiver_tid to v091_channel.receivers[0]
            set v091_channel.receivers to list_remove_at(v091_channel.receivers, 0)
            set v091_receiver to task_slot(v091_sched, v091_receiver_tid)
            if v091_receiver is not nothing then
                if v091_receiver.state is STATE_BLOCKED_RECV then
                    set v091_receiver.ipc_result to v091_value
                    set v091_receiver.state to STATE_READY
                    set v091_receiver.ipc_wait_channel to ""
                    set v091_receiver.worker to -1
                    set v091_sched to task_set(v091_sched, v091_receiver_tid, v091_receiver)
                    set v091_sched to enqueue_task(v091_sched, v091_receiver_tid)
                    set v091_delivered to yes
                end
            end
        end
        if v091_delivered is yes then
            set v091_sched.channels to list_set(v091_sched.channels, v091_index, v091_channel)
            set v091_sched.ipc_sent to v091_sched.ipc_sent + 1
            set v091_sched.ipc_delivered to v091_sched.ipc_delivered + 1
            if v091_sched.current < 0 then
                set v091_sched to select_next(v091_sched)
            else
                set v091_sched to maybe_preempt_higher(v091_sched)
            end
            give back {ok: yes, scheduler: v091_sched, delivered: yes, reason: "delivered"}
        end
        set v091_pushed to queue_push(v091_channel.queue, v091_value)
        set v091_channel.queue to v091_pushed.queue
        set v091_sched.channels to list_set(v091_sched.channels, v091_index, v091_channel)
        if v091_pushed.ok is yes then
            set v091_sched.ipc_sent to v091_sched.ipc_sent + 1
            give back {ok: yes, scheduler: v091_sched, delivered: no, reason: "queued"}
        end
        give back {ok: no, scheduler: v091_sched, delivered: no, reason: "full"}
    end

    to service_senders(v092_sched, v092_name, v092_index)
        set v092_channel to v092_sched.channels[v092_index]
        set v092_moved to 0
        while length(v092_channel.senders) > 0 and queue_is_full(v092_channel.queue) is no
            set v092_sender_tid to v092_channel.senders[0]
            set v092_channel.senders to list_remove_at(v092_channel.senders, 0)
            set v092_sender to task_slot(v092_sched, v092_sender_tid)
            if v092_sender is not nothing then
                if v092_sender.state is STATE_BLOCKED_SEND then
                    if v092_sender.ipc_wait_channel is v092_name then
                        set v092_pushed to queue_push(v092_channel.queue, v092_sender.ipc_pending)
                        if v092_pushed.ok is yes then
                            set v092_channel.queue to v092_pushed.queue
                            set v092_sender.ipc_pending to nothing
                            set v092_sender.state to STATE_READY
                            set v092_sender.ipc_wait_channel to ""
                            set v092_sender.worker to -1
                            set v092_sched to task_set(v092_sched, v092_sender_tid, v092_sender)
                            set v092_sched to enqueue_task(v092_sched, v092_sender_tid)
                            set v092_moved to v092_moved + 1
                        end
                    end
                end
            end
        end
        set v092_sched.channels to list_set(v092_sched.channels, v092_index, v092_channel)
        set v092_sched.ipc_wakes to v092_sched.ipc_wakes + v092_moved
        if v092_sched.current < 0 then
            set v092_sched to select_next(v092_sched)
        else
            set v092_sched to maybe_preempt_higher(v092_sched)
        end
        give back v092_sched
    end

    to ipc_recv(v093_sched, v093_name)
        set v093_ensured to ensure_channel(v093_sched, v093_name)
        set v093_sched to v093_ensured.scheduler
        set v093_index to v093_ensured.index
        set v093_channel to v093_sched.channels[v093_index]
        set v093_popped to queue_pop(v093_channel.queue)
        set v093_channel.queue to v093_popped.queue
        if v093_popped.ok is yes then
            set v093_sched.channels to list_set(v093_sched.channels, v093_index, v093_channel)
            set v093_sched to service_senders(v093_sched, v093_name, v093_index)
            set v093_sched.ipc_recv to v093_sched.ipc_recv + 1
            give back {
                ok: yes,
                scheduler: v093_sched,
                value: v093_popped.value,
                blocked: no,
                reason: "ok"
            }
        end
        set v093_sched.channels to list_set(v093_sched.channels, v093_index, v093_channel)
        if v093_sched.current >= 0 then
            set v093_receiver_tid to v093_sched.current
            set v093_receiver to task_slot(v093_sched, v093_receiver_tid)
            if v093_receiver is not nothing then
                if v093_receiver.state is STATE_RUNNING then
                    set v093_receiver.state to STATE_BLOCKED_RECV
                    set v093_receiver.ipc_wait_channel to v093_name
                    set v093_receiver.worker to -1
                    set v093_sched to task_set(v093_sched, v093_receiver_tid, v093_receiver)
                    set v093_channel.receivers to push(v093_channel.receivers, v093_receiver_tid)
                    set v093_sched.channels to list_set(v093_sched.channels, v093_index, v093_channel)
                    set v093_sched to deschedule_current(v093_sched, STATE_BLOCKED_RECV)
                    set v093_sched.ipc_blocked to v093_sched.ipc_blocked + 1
                    set v093_sched to select_next(v093_sched)
                    give back {
                        ok: no,
                        scheduler: v093_sched,
                        blocked: yes,
                        receiver: v093_receiver_tid,
                        reason: "empty"
                    }
                end
            end
        end
        give back {
            ok: no,
            scheduler: v093_sched,
            blocked: no,
            reason: "empty"
        }
    end

    to ipc_recv_nowait(v094_sched, v094_name)
        set v094_ensured to ensure_channel(v094_sched, v094_name)
        set v094_sched to v094_ensured.scheduler
        set v094_index to v094_ensured.index
        set v094_channel to v094_sched.channels[v094_index]
        set v094_popped to queue_pop(v094_channel.queue)
        set v094_channel.queue to v094_popped.queue
        set v094_sched.channels to list_set(v094_sched.channels, v094_index, v094_channel)
        if v094_popped.ok is yes then
            set v094_sched to service_senders(v094_sched, v094_name, v094_index)
            set v094_sched.ipc_recv to v094_sched.ipc_recv + 1
            give back {ok: yes, scheduler: v094_sched, value: v094_popped.value, reason: "ok"}
        end
        give back {ok: no, scheduler: v094_sched, value: nothing, reason: "empty"}
    end

    to ipc_take_result(v095_sched, v095_tid)
        set v095_task to task_slot(v095_sched, v095_tid)
        if v095_task is nothing then
            give back {ok: no, scheduler: v095_sched, value: nothing, reason: "bad_tid"}
        end
        set v095_value to v095_task.ipc_result
        if v095_value is nothing then
            give back {ok: no, scheduler: v095_sched, value: nothing, reason: "no_result"}
        end
        set v095_task.ipc_result to nothing
        set v095_sched to task_set(v095_sched, v095_tid, v095_task)
        give back {ok: yes, scheduler: v095_sched, value: v095_value, reason: "ok"}
    end

    to send(v096_sched, v096_name, v096_value)
        give back ipc_send(v096_sched, v096_name, v096_value)
    end

    to recv(v097_sched, v097_name)
        give back ipc_recv(v097_sched, v097_name)
    end

    to send_message(v098_sched, v098_name, v098_value)
        give back ipc_send(v098_sched, v098_name, v098_value)
    end

    to receive_message(v099_sched, v099_name)
        give back ipc_recv(v099_sched, v099_name)
    end

    to make_queue(v100_capacity)
        give back queue_new(v100_capacity)
    end

    to bounded_queue_new(v101_capacity)
        give back queue_new(v101_capacity)
    end

    to scheduler_stats(v102_sched)
        give back {
            clock: v102_sched.clock,
            timer_ticks: v102_sched.timer_ticks,
            created: v102_sched.created,
            terminated: v102_sched.terminated,
            context_switches: v102_sched.context_switches,
            preemptions: v102_sched.preemptions,
            yields: v102_sched.yields,
            sleeps: v102_sched.sleeps,
            wakes: v102_sched.wakes,
            steals: v102_sched.steals,
            ipc_sent: v102_sched.ipc_sent,
            ipc_recv: v102_sched.ipc_recv,
            ipc_blocked: v102_sched.ipc_blocked,
            ipc_delivered: v102_sched.ipc_delivered,
            ipc_wakes: v102_sched.ipc_wakes,
            ready: ready_count(v102_sched),
            current: v102_sched.current
        }
    end

    export all
end
