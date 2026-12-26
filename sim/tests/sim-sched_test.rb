test "sched: scheduler and tcb table start deterministic"
    import SimSched
    set s to SimSched.new_scheduler()
    expect s.worker_count to be DEFAULT_WORKERS
    expect s.quantum to be DEFAULT_QUANTUM
    expect s.current to be -1
    expect s.clock to be 0
    expect s.timer_ticks to be 0
    expect s.next_pid to be 1
    expect length(s.tasks) to be MAX_TASKS
    expect s.tasks[0] to be nothing
    expect s.tasks[MAX_TASKS - 1] to be nothing
    expect length(s.workers) to be DEFAULT_WORKERS
    expect length(s.workers[0].buckets) to be MAX_PRIORITIES
    expect s.workers[0].count to be 0
    expect SimSched.ready_count(s) to be 0
    expect SimSched.task_count(s) to be 0
    expect SimSched.active_task_count(s) to be 0
    expect SimSched.current_tid(s) to be -1
    expect SimSched.current_pid(s) to be -1
    expect SimSched.make_scheduler().worker_count to be DEFAULT_WORKERS
    expect SimSched.scheduler_new().worker_count to be DEFAULT_WORKERS
    set custom to SimSched.new_scheduler_with(2, 3)
    expect custom.worker_count to be 2
    expect custom.quantum to be 3
    expect length(custom.workers) to be 2
    expect SimSched.make_scheduler_with(1, 9).quantum to be 9
    expect SimSched.scheduler_new_with(3, 5).worker_count to be 3
end

test "sched: spawn fills tcb slots with stable pids and priorities"
    import SimSched
    set s to SimSched.new_scheduler_with(2, 4)
    set first to SimSched.spawn(s, "init", PRIORITY_NORMAL)
    expect first.ok to be yes
    expect first.tid to be 0
    expect first.pid to be 1
    expect first.reason to be "ok"
    set s to first.scheduler
    expect SimSched.current_tid(s) to be 0
    expect SimSched.current_pid(s) to be 1
    expect SimSched.task_state(s, 0) to be "running"
    expect SimSched.task_count(s) to be 1
    expect SimSched.active_task_count(s) to be 1

    set second to SimSched.spawn(s, "worker", PRIORITY_LOW)
    expect second.ok to be yes
    expect second.tid to be 1
    expect second.pid to be 2
    set s to second.scheduler
    expect SimSched.current_tid(s) to be 0
    expect SimSched.task_state(s, 1) to be "ready"
    expect SimSched.ready_count(s) to be 1
    expect SimSched.task_count(s) to be 2

    set tcb to SimSched.task_slot(s, 1)
    expect tcb.name to be "worker"
    expect tcb.pid to be 2
    expect tcb.priority to be PRIORITY_LOW
    expect tcb.quantum to be 4
    expect tcb.remaining to be 4
    expect tcb.worker to be 1
    expect SimSched.find_tid_by_pid(s, 1) to be 0
    expect SimSched.find_tid_by_pid(s, 2) to be 1
    expect SimSched.find_tid_by_pid(s, 99) to be -1
    expect SimSched.task_by_pid(s, 2).name to be "worker"
    expect SimSched.task_pid(s, 0) to be 1
    expect SimSched.task_state(s, 63) to be ""
end

test "sched: spawn rejects invalid priority and a full tcb table"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 4)
    set bad to SimSched.spawn(s, "bad", MAX_PRIORITIES)
    expect bad.ok to be no
    expect bad.reason to be "bad_priority"
    expect bad.tid to be -1
    set s to bad.scheduler
    set low to SimSched.spawn(s, "low", -1)
    expect low.ok to be no
    expect low.reason to be "bad_priority"

    set i to 0
    while i < MAX_TASKS
        set spawned to SimSched.spawn(s, "task", PRIORITY_NORMAL)
        expect spawned.ok to be yes
        set s to spawned.scheduler
        set i to i + 1
    end
    expect SimSched.task_count(s) to be MAX_TASKS
    set full to SimSched.spawn(s, "overflow", PRIORITY_NORMAL)
    expect full.ok to be no
    expect full.reason to be "table_full"
    expect full.tid to be -1
    expect full.scheduler.next_pid to be MAX_TASKS + 1
end

test "sched: context yield saves and restores register and pc state"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 4)
    set a to SimSched.spawn_with_context(s, "a", PRIORITY_NORMAL, SimSched.context_with(100, 1000, [1, 2, 3]))
    set s to a.scheduler
    expect s.cpu.pc to be 100
    expect s.cpu.sp to be 1000
    expect s.cpu.regs to be [1, 2, 3]
    expect s.cpu.tid to be 0
    set b to SimSched.spawn_with_context(s, "b", PRIORITY_NORMAL, SimSched.context_with(200, 2000, [4, 5]))
    set s to b.scheduler
    expect SimSched.current_tid(s) to be 0
    expect s.cpu.pc to be 100

    set s to SimSched.yield_current(s)
    expect SimSched.current_tid(s) to be 1
    expect s.cpu.pc to be 200
    expect s.cpu.sp to be 2000
    expect s.cpu.regs to be [4, 5]
    expect SimSched.task_slot(s, 0).context.pc to be 100
    expect SimSched.task_slot(s, 0).context.sp to be 1000
    expect SimSched.task_slot(s, 0).context.regs to be [1, 2, 3]
    expect SimSched.task_state(s, 0) to be "ready"

    set s to SimSched.yield_current(s)
    expect SimSched.current_tid(s) to be 0
    expect s.cpu.pc to be 100
    expect s.cpu.sp to be 1000
    expect s.cpu.regs to be [1, 2, 3]
    expect s.yields to be 2
    expect s.context_switches to be 3
end

test "sched: timer ticks preempt round robin at the quantum boundary"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 2)
    set a to SimSched.spawn(s, "a", PRIORITY_NORMAL)
    set s to a.scheduler
    set b to SimSched.spawn(s, "b", PRIORITY_NORMAL)
    set s to b.scheduler
    expect SimSched.current_tid(s) to be 0

    set s to SimSched.scheduler_tick(s)
    expect s.clock to be 1
    expect s.timer_ticks to be 1
    expect SimSched.current_tid(s) to be 0
    expect SimSched.task_slot(s, 0).cpu_ticks to be 1
    expect SimSched.task_slot(s, 0).remaining to be 1
    expect s.preemptions to be 0

    set s to SimSched.scheduler_tick(s)
    expect s.clock to be 2
    expect SimSched.current_tid(s) to be 1
    expect SimSched.task_slot(s, 0).cpu_ticks to be 2
    expect SimSched.task_slot(s, 0).state to be "ready"
    expect SimSched.task_slot(s, 0).remaining to be 2
    expect SimSched.task_state(s, 1) to be "running"
    expect s.preemptions to be 1

    set s to SimSched.scheduler_tick(s)
    set s to SimSched.scheduler_tick(s)
    expect SimSched.current_tid(s) to be 0
    expect SimSched.task_slot(s, 1).cpu_ticks to be 2
    expect s.preemptions to be 2
    expect SimSched.tick(s).clock to be 5
end

test "sched: higher priority wake preempts a running lower priority task"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 10)
    set low to SimSched.spawn(s, "low", PRIORITY_LOW)
    set s to low.scheduler
    expect SimSched.current_tid(s) to be 0
    set high to SimSched.spawn(s, "high", PRIORITY_HIGH)
    set s to high.scheduler
    expect SimSched.current_tid(s) to be 1
    expect SimSched.task_state(s, 0) to be "ready"
    expect SimSched.task_state(s, 1) to be "running"
    expect s.preemptions to be 1
    expect s.last_reason to be "priority"

    set s to SimSched.scheduler_run(s, 5)
    expect SimSched.current_tid(s) to be 1
    expect SimSched.task_slot(s, 1).cpu_ticks to be 5
    expect SimSched.task_slot(s, 0).cpu_ticks to be 0

    set ended to SimSched.terminate_task(s, 1)
    expect ended.ok to be yes
    set s to ended.scheduler
    expect SimSched.current_tid(s) to be 0
    expect SimSched.task_state(s, 0) to be "running"
    expect SimSched.task_state(s, 1) to be "terminated"
    expect s.terminated to be 1
end

test "sched: idle worker steals from a busy worker run queue"
    import SimSched
    set s to SimSched.new_scheduler_with(2, 4)
    set a to SimSched.spawn_on(s, "a", PRIORITY_NORMAL, 0)
    set s to a.scheduler
    set b to SimSched.spawn_on(s, "b", PRIORITY_NORMAL, 1)
    set s to b.scheduler
    set c to SimSched.spawn_on(s, "c", PRIORITY_NORMAL, 1)
    set s to c.scheduler
    expect SimSched.current_tid(s) to be 0
    expect s.workers[0].count to be 0
    expect s.workers[1].count to be 2

    set s to SimSched.block_current(s, "test")
    expect SimSched.current_tid(s) to be 1
    expect s.steals to be 1
    expect s.workers[0].steals to be 1
    expect s.workers[1].count to be 1
    expect s.workers[0].count to be 0
    expect SimSched.task_state(s, 0) to be "blocked"
    expect SimSched.task_state(s, 1) to be "running"
end

test "sched: sleeping tasks wake at their requested timer tick"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 4)
    set a to SimSched.spawn(s, "a", PRIORITY_NORMAL)
    set s to a.scheduler
    set s to SimSched.sleep_current(s, 2)
    expect SimSched.current_tid(s) to be -1
    expect SimSched.task_state(s, 0) to be "sleeping"
    expect SimSched.task_slot(s, 0).wake_tick to be 2
    expect s.sleeps to be 1

    set s to SimSched.scheduler_tick(s)
    expect s.clock to be 1
    expect SimSched.current_tid(s) to be -1
    expect SimSched.task_state(s, 0) to be "sleeping"

    set s to SimSched.scheduler_tick(s)
    expect s.clock to be 2
    expect SimSched.current_tid(s) to be 0
    expect SimSched.task_state(s, 0) to be "running"
    expect SimSched.task_slot(s, 0).wake_tick to be -1
    expect s.wakes to be 1
    expect SimSched.ready_count(s) to be 0
end

test "sched: block, wake, and terminate maintain queue and table invariants"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 4)
    set a to SimSched.spawn(s, "a", PRIORITY_NORMAL)
    set s to a.scheduler
    set b to SimSched.spawn(s, "b", PRIORITY_NORMAL)
    set s to b.scheduler
    expect SimSched.ready_count(s) to be 1

    set s to SimSched.block_current(s, "manual")
    expect SimSched.current_tid(s) to be 1
    expect SimSched.task_state(s, 0) to be "blocked"
    expect SimSched.task_slot(s, 0).block_reason to be "manual"
    expect SimSched.ready_count(s) to be 0

    set woke to SimSched.wake_task(s, 0)
    expect woke.ok to be yes
    set s to woke.scheduler
    expect SimSched.task_state(s, 0) to be "ready"
    expect SimSched.ready_count(s) to be 1
    expect s.wakes to be 1

    set ended to SimSched.terminate_task(s, 1)
    expect ended.ok to be yes
    set s to ended.scheduler
    expect SimSched.current_tid(s) to be 0
    expect SimSched.task_state(s, 1) to be "terminated"
    expect SimSched.active_task_count(s) to be 1
    expect SimSched.task_count(s) to be 2
    expect SimSched.ready_count(s) to be 0

    set again to SimSched.terminate_task(s, 1)
    expect again.ok to be no
    expect again.reason to be "already_terminated"
    set missing to SimSched.terminate_task(s, 99)
    expect missing.ok to be no
    expect missing.reason to be "bad_tid"
end

test "sched: task exit terminates the current task and dispatches the next"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 4)
    set a to SimSched.spawn(s, "a", PRIORITY_NORMAL)
    set s to a.scheduler
    set b to SimSched.spawn(s, "b", PRIORITY_NORMAL)
    set s to b.scheduler
    set ended to SimSched.task_exit(s)
    expect ended.ok to be yes
    expect ended.tid to be 0
    set s to ended.scheduler
    expect SimSched.current_tid(s) to be 1
    expect SimSched.task_state(s, 0) to be "terminated"
    expect s.terminated to be 1
    set none to SimSched.task_exit(SimSched.terminate_task(s, 1).scheduler)
    expect none.ok to be no
    expect none.reason to be "no_current"
end

test "sched: bounded queue rejects overflow and preserves FIFO order"
    import SimSched
    set q to SimSched.queue_new(2)
    expect q.capacity to be 2
    expect SimSched.queue_size(q) to be 0
    expect SimSched.queue_remaining(q) to be 2
    expect SimSched.queue_is_empty(q) to be yes
    expect SimSched.queue_is_full(q) to be no
    expect SimSched.make_queue(0).capacity to be 1
    expect SimSched.bounded_queue_new(-1).capacity to be 1

    set p1 to SimSched.queue_push(q, 10)
    expect p1.ok to be yes
    set q to p1.queue
    set p2 to SimSched.queue_push(q, 20)
    expect p2.ok to be yes
    set q to p2.queue
    expect SimSched.queue_size(q) to be 2
    expect SimSched.queue_is_full(q) to be yes
    expect SimSched.queue_peek(q).value to be 10

    set full to SimSched.queue_push(q, 30)
    expect full.ok to be no
    expect full.reason to be "full"
    expect SimSched.queue_size(full.queue) to be 2
    expect full.queue.full_count to be 1
    set q to full.queue

    set d1 to SimSched.queue_pop(q)
    expect d1.ok to be yes
    expect d1.value to be 10
    set q to d1.queue
    expect SimSched.queue_size(q) to be 1
    set p3 to SimSched.queue_push(q, 30)
    expect p3.ok to be yes
    set q to p3.queue

    set d2 to SimSched.queue_pop(q)
    expect d2.value to be 20
    set q to d2.queue
    set d3 to SimSched.queue_pop(q)
    expect d3.value to be 30
    set q to d3.queue
    set empty to SimSched.queue_pop(q)
    expect empty.ok to be no
    expect empty.reason to be "empty"
    expect empty.value to be nothing
    expect empty.queue.empty_count to be 1
    expect empty.queue.pushes to be 3
    expect empty.queue.pops to be 3
    expect SimSched.queue_clear(empty.queue).items to be []
end

test "sched: ipc queues are bounded and block a sender when full"
    import SimSched
    set s to SimSched.new_scheduler_with(2, 4)
    set sender to SimSched.spawn(s, "sender", PRIORITY_NORMAL)
    set s to sender.scheduler
    set opened to SimSched.ipc_open(s, "chan", 2)
    expect opened.ok to be yes
    expect opened.reason to be "ok"
    expect SimSched.channel_count(opened.scheduler) to be 1
    set s to opened.scheduler

    set a to SimSched.ipc_send(s, "chan", 1)
    expect a.ok to be yes
    expect a.reason to be "queued"
    expect a.blocked to be no
    set s to a.scheduler
    set b to SimSched.ipc_send(s, "chan", 2)
    expect b.ok to be yes
    expect b.reason to be "queued"
    set s to b.scheduler
    expect SimSched.ipc_queue_size(s, "chan") to be 2

    set c to SimSched.ipc_send(s, "chan", 3)
    expect c.ok to be no
    expect c.reason to be "full"
    expect c.blocked to be yes
    expect c.sender to be 0
    set s to c.scheduler
    expect SimSched.current_tid(s) to be -1
    expect SimSched.task_state(s, 0) to be "blocked_send"
    expect SimSched.task_slot(s, 0).ipc_pending to be 3
    expect SimSched.ipc_pending_senders(s, "chan") to be 1
    expect s.ipc_blocked to be 1

    set receiver to SimSched.spawn(s, "receiver", PRIORITY_NORMAL)
    set s to receiver.scheduler
    expect SimSched.current_tid(s) to be 1

    set r1 to SimSched.ipc_recv(s, "chan")
    expect r1.ok to be yes
    expect r1.value to be 1
    set s to r1.scheduler
    expect SimSched.task_state(s, 0) to be "ready"
    expect SimSched.task_slot(s, 0).ipc_pending to be nothing
    expect SimSched.ipc_pending_senders(s, "chan") to be 0
    expect SimSched.ipc_queue_size(s, "chan") to be 2
    expect s.ipc_wakes to be 1

    set r2 to SimSched.ipc_recv(s, "chan")
    expect r2.value to be 2
    set s to r2.scheduler
    set r3 to SimSched.ipc_recv(s, "chan")
    expect r3.value to be 3
    set s to r3.scheduler
    expect SimSched.ipc_queue_size(s, "chan") to be 0

    set r4 to SimSched.ipc_recv(s, "chan")
    expect r4.ok to be no
    expect r4.reason to be "empty"
    expect r4.blocked to be yes
    set s to r4.scheduler
    expect SimSched.task_state(s, 1) to be "blocked_recv"
    expect SimSched.ipc_pending_receivers(s, "chan") to be 1
    expect s.ipc_recv to be 3
end

test "sched: ipc delivers directly to a blocked receiver"
    import SimSched
    set s to SimSched.new_scheduler_with(2, 4)
    set receiver to SimSched.spawn(s, "receiver", PRIORITY_NORMAL)
    set s to receiver.scheduler
    set waiting to SimSched.ipc_recv(s, "direct")
    expect waiting.ok to be no
    expect waiting.blocked to be yes
    expect waiting.reason to be "empty"
    set s to waiting.scheduler
    expect SimSched.current_tid(s) to be -1
    expect SimSched.task_state(s, 0) to be "blocked_recv"
    expect SimSched.ipc_pending_receivers(s, "direct") to be 1

    set sender to SimSched.spawn(s, "sender", PRIORITY_HIGH)
    set s to sender.scheduler
    expect SimSched.current_tid(s) to be 1
    set sent to SimSched.ipc_send(s, "direct", "hello")
    expect sent.ok to be yes
    expect sent.delivered to be yes
    expect sent.reason to be "delivered"
    set s to sent.scheduler
    expect SimSched.task_state(s, 0) to be "ready"
    expect SimSched.ipc_pending_receivers(s, "direct") to be 0
    expect s.ipc_delivered to be 1

    set taken to SimSched.ipc_take_result(s, 0)
    expect taken.ok to be yes
    expect taken.value to be "hello"
    set s to taken.scheduler
    expect SimSched.task_slot(s, 0).ipc_result to be nothing
    set missing to SimSched.ipc_take_result(s, 0)
    expect missing.ok to be no
    expect missing.reason to be "no_result"
end

test "sched: ipc nowait operations never block the current task"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 4)
    set a to SimSched.spawn(s, "a", PRIORITY_NORMAL)
    set s to a.scheduler
    set s to SimSched.ipc_open(s, "n", 2).scheduler
    set p1 to SimSched.ipc_send_nowait(s, "n", 7)
    expect p1.ok to be yes
    set s to p1.scheduler
    set p2 to SimSched.ipc_send_nowait(s, "n", 8)
    expect p2.ok to be yes
    set s to p2.scheduler
    set p3 to SimSched.ipc_send_nowait(s, "n", 9)
    expect p3.ok to be no
    expect p3.reason to be "full"
    set s to p3.scheduler
    expect SimSched.current_tid(s) to be 0
    expect SimSched.task_state(s, 0) to be "running"

    set r1 to SimSched.ipc_recv_nowait(s, "n")
    expect r1.ok to be yes
    expect r1.value to be 7
    set s to r1.scheduler
    set p4 to SimSched.ipc_send_nowait(s, "n", 9)
    expect p4.ok to be yes
    set s to p4.scheduler
    set r2 to SimSched.ipc_recv_nowait(s, "n")
    expect r2.value to be 8
    set s to r2.scheduler
    set r3 to SimSched.ipc_recv_nowait(s, "n")
    expect r3.value to be 9
    set s to r3.scheduler
    set r4 to SimSched.ipc_recv_nowait(s, "n")
    expect r4.ok to be no
    expect r4.reason to be "empty"
    expect SimSched.current_tid(r4.scheduler) to be 0
end

test "sched: channels are opened once and auto-created on first use"
    import SimSched
    set s to SimSched.new_scheduler_with(1, 4)
    set first to SimSched.ipc_open(s, "boot", 3)
    expect first.ok to be yes
    expect first.channel.queue.capacity to be 3
    set s to first.scheduler
    set duplicate to SimSched.open_channel(s, "boot", 9)
    expect duplicate.ok to be no
    expect duplicate.reason to be "exists"
    expect duplicate.channel.queue.capacity to be 3
    expect SimSched.channel_count(duplicate.scheduler) to be 1

    set sent to SimSched.ipc_send(duplicate.scheduler, "auto", 1)
    expect sent.ok to be yes
    expect SimSched.channel_count(sent.scheduler) to be 2
    expect SimSched.ipc_queue_size(sent.scheduler, "auto") to be 1
    expect SimSched.ipc_queue_size(sent.scheduler, "missing") to be 0
    expect SimSched.ipc_pending_senders(sent.scheduler, "missing") to be 0
    expect SimSched.ipc_pending_receivers(sent.scheduler, "missing") to be 0
end

test "sched: long run keeps one current task and one tick per timer interrupt"
    import SimSched
    set s to SimSched.new_scheduler_with(2, 3)
    set names to ["a", "b", "c", "d"]
    set priorities to [PRIORITY_NORMAL, PRIORITY_NORMAL, PRIORITY_HIGH, PRIORITY_LOW]
    set i to 0
    while i < 4
        set spawned to SimSched.spawn(s, names[i], priorities[i])
        expect spawned.ok to be yes
        set s to spawned.scheduler
        set i to i + 1
    end
    set s to SimSched.scheduler_run(s, 20)
    expect s.clock to be 20
    expect s.timer_ticks to be 20
    expect s.created to be 4
    expect s.terminated to be 0
    expect SimSched.current_tid(s) to be 2
    set total to 0
    for each task in s.tasks
        if task is not nothing then
            set total to total + task.cpu_ticks
        end
    end
    expect total to be 20
    expect SimSched.task_slot(s, 2).cpu_ticks to be 20
    expect SimSched.task_slot(s, 2).priority to be PRIORITY_HIGH
    expect SimSched.scheduler_stats(s).clock to be 20
    expect SimSched.scheduler_stats(s).ready to be 3
end

test "sched: aliases expose the same scheduler operations"
    import SimSched
    set s to SimSched.make_scheduler_with(1, 2)
    set a to SimSched.spawn_task(s, "a", PRIORITY_NORMAL)
    set s to a.scheduler
    set b to SimSched.create_task(s, "b", PRIORITY_NORMAL)
    set s to b.scheduler
    set s to SimSched.task_yield(s)
    expect SimSched.current_tid(s) to be 1
    set s to SimSched.yield_task(s)
    expect SimSched.current_tid(s) to be 0
    set s to SimSched.run_ticks(s, 2)
    expect s.clock to be 2
    set sent to SimSched.send_message(s, "alias", 42)
    expect sent.ok to be yes
    set s to sent.scheduler
    set got to SimSched.receive_message(s, "alias")
    expect got.ok to be yes
    expect got.value to be 42
end
