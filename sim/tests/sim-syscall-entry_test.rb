test "syscall-entry: ABI tables expose stable syscall numbers, arities, and errno names"
    import SimSyscall
    import SimFdTable
    expect ABI_VERSION to be 1
    expect SYSCALL_VECTOR to be 128
    expect SYSCALL_INSN_LEN to be 2
    expect MAX_ARGS to be 6
    expect MAX_FDS to be 256
    expect PAGE_SIZE to be 4096
    expect USER_BASE to be 4194304
    expect USER_LIMIT to be 268435456
    expect SimSyscall.reg_order(0) to be ["rdi", "rsi", "rdx", "r10", "r8", "r9"]
    expect SimSyscall.syscall_names(0) to be ["exit", "write", "read", "open", "close", "brk", "getpid", "gettid", "uname", "yield", "mmap", "munmap", "lseek", "dup", "dup2", "dup3", "fcntl", "exec"]
    expect SimSyscall.syscall_arities(0) to be [1, 3, 3, 3, 1, 1, 0, 0, 2, 0, 3, 2, 3, 1, 2, 3, 3, 0]
    expect SYS_EXIT to be 0
    expect SYS_WRITE to be 1
    expect SYS_READ to be 2
    expect SYS_OPEN to be 3
    expect SYS_CLOSE to be 4
    expect SYS_BRK to be 5
    expect SYS_MMAP to be 10
    expect SYS_LSEEK to be 12
    expect SimSyscall.syscall_name(1) to be "write"
    expect SimSyscall.syscall_name(12) to be "lseek"
    expect SYS_DUP to be 13
    expect SYS_DUP2 to be 14
    expect SYS_DUP3 to be 15
    expect SYS_FCNTL to be 16
    expect SYS_EXEC to be 17
    expect SimSyscall.syscall_name(13) to be "dup"
    expect SimSyscall.syscall_name(18) to be ""
    expect SimSyscall.syscall_name(-1) to be ""
    expect SimSyscall.syscall_number("open") to be 3
    expect SimSyscall.syscall_number("missing") to be -1
    expect SimSyscall.syscall_arity(SYS_WRITE) to be 3
    expect SimSyscall.syscall_arity(99) to be 0
    expect SimSyscall.errno_name(EBADF) to be "EBADF"
    expect SimSyscall.errno_name(EFAULT) to be "EFAULT"
    expect SimSyscall.errno_name(ENOSYS) to be "ENOSYS"
    expect SimSyscall.errno_name(999) to be ""
    expect ENOENT to be 2
    expect EINVAL to be 22
    expect SimSyscall.table_entry(SYS_READ).name to be "read"
    expect SimSyscall.table_entry(SYS_READ).arity to be 3
    expect length(SimSyscall.syscall_table(0)) to be 18
end

test "syscall-entry: new process state has running identity, stdio descriptors, and empty user memory"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new(41)
    expect s.kind to be "syscall_abi"
    expect s.abi_version to be ABI_VERSION
    expect s.pid to be 41
    expect s.tid to be 41
    expect s.state to be "running"
    expect s.exit_code to be 0
    expect s.entries to be 0
    expect s.syscalls to be 0
    expect s.returns to be 0
    expect s.program_break to be USER_BASE
    expect s.mmap_next to be USER_MMAP_BASE
    expect length(s.fds) to be MAX_FDS
    expect s.fds[0].open to be yes
    expect s.fds[0].kind to be "stdin"
    expect s.fds[1].kind to be "stdout"
    expect s.fds[2].kind to be "stderr"
    expect s.fds[3].open to be no
    expect length(s.files) to be 4
    expect s.memory.base to be USER_BASE
    expect s.memory.limit to be USER_LIMIT
    expect SimSyscall.mem_count(s.memory) to be 0
    set t to SimSyscall.state_new_tid(7, 9)
    expect t.pid to be 7
    expect t.tid to be 9
end

test "syscall-entry: frames marshal register arguments and advance past the syscall instruction"
    import SimSyscall
    import SimFdTable
    set f to SimSyscall.frame_new(0)
    expect f.vector to be SYSCALL_VECTOR
    expect f.cpl to be 3
    expect f.regs.rip to be USER_TEXT_BASE
    expect f.regs.rsp to be USER_STACK_TOP
    expect SimSyscall.frame_number(f) to be 0
    expect SimSyscall.frame_args(f) to be [0, 0, 0, 0, 0, 0]
    set f to SimSyscall.frame_with_syscall(SYS_WRITE, [1, 2, 3])
    expect SimSyscall.frame_number(f) to be SYS_WRITE
    expect SimSyscall.frame_args(f) to be [1, 2, 3, 0, 0, 0]
    expect f.regs.rdi to be 1
    expect f.regs.rsi to be 2
    expect f.regs.rdx to be 3
    set f to SimSyscall.frame_advance(f, 2)
    expect f.regs.rip to be USER_TEXT_BASE + 2
    expect f.rip to be USER_TEXT_BASE + 2
    set f to SimSyscall.frame_set_result(f, 17)
    expect SimSyscall.frame_result(f) to be 17
end

test "syscall-entry: user memory map validates bounds, overlap, write permission, and unmap"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(10)
    expect SimSyscall.mem_count(s.memory) to be 1
    expect s.memory.regions[0].base to be USER_BASE
    expect s.memory.regions[0].size to be PAGE_SIZE
    set w to SimSyscall.state_write_text(s, USER_BASE, "hi")
    expect w.ok to be yes
    expect w.written to be 2
    set r to SimSyscall.state_read_text(w.state, USER_BASE, 2)
    expect r.ok to be yes
    expect r.text to be "hi"
    expect r.state.memory.bytes_read to be 2
    expect r.state.memory.bytes_written to be 2
    set bad to SimSyscall.state_write_text(r.state, USER_BASE + PAGE_SIZE, "x")
    expect bad.ok to be no
    expect bad.reason to be "unmapped"
    expect bad.state.memory.faults to be 1
    set ro to SimSyscall.mem_new(0)
    set mapped to SimSyscall.mem_map(ro, USER_BASE, PAGE_SIZE, no, no, "ro")
    set ro to mapped.memory
    expect mapped.ok to be yes
    set rw to SimSyscall.mem_write(ro, USER_BASE, [1])
    expect rw.ok to be no
    expect rw.reason to be "read_only"
    set over to SimSyscall.mem_map(ro, USER_BASE + 16, PAGE_SIZE, yes, no, "x")
    expect over.ok to be no
    expect over.reason to be "overlap"
    set unaligned to SimSyscall.mem_map(ro, USER_BASE + PAGE_SIZE, 100, yes, no, "x")
    expect unaligned.ok to be yes
    expect unaligned.size to be PAGE_SIZE
    set ro to unaligned.memory
    set outside to SimSyscall.mem_map(ro, 1024, PAGE_SIZE, yes, no, "x")
    expect outside.ok to be no
    expect outside.reason to be "outside_user"
    set gone to SimSyscall.mem_unmap(ro, USER_BASE, PAGE_SIZE)
    expect gone.ok to be yes
    expect SimSyscall.mem_count(gone.memory) to be 1
    expect gone.memory.unmaps to be 1
    set missing to SimSyscall.mem_unmap(gone.memory, USER_BASE, PAGE_SIZE)
    expect missing.ok to be no
    expect missing.reason to be "unmapped"
end

test "syscall-entry: write copies user bytes to stdout and rejects bad descriptors or faulting buffers"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(20)
    set seeded to SimSyscall.state_write_text(s, USER_BASE, "hello")
    set s to seeded.state
    set r to SimSyscall.syscall_invoke(s, SYS_WRITE, [1, USER_BASE, 5])
    expect r.ok to be yes
    expect r.result to be 5
    expect r.state.console_out to be "hello"
    expect r.state.stdout_bytes to be 5
    expect r.state.write_bytes to be 5
    expect r.state.write_calls to be 1
    set zero to SimSyscall.syscall_invoke(r.state, SYS_WRITE, [1, USER_BASE, 0])
    expect zero.ok to be yes
    expect zero.result to be 0
    set err to SimSyscall.syscall_invoke(zero.state, SYS_WRITE, [2, USER_BASE, 5])
    expect err.ok to be yes
    expect err.result to be 5
    expect err.state.stderr_bytes to be 5
    set badfd to SimSyscall.syscall_invoke(err.state, SYS_WRITE, [99, USER_BASE, 1])
    expect badfd.ok to be no
    expect badfd.errno to be EBADF
    expect badfd.result to be -EBADF
    set notw to SimSyscall.syscall_invoke(badfd.state, SYS_WRITE, [0, USER_BASE, 1])
    expect notw.errno to be EBADF
    expect notw.reason to be "not_writable"
    set fault to SimSyscall.syscall_invoke(notw.state, SYS_WRITE, [1, USER_BASE + PAGE_SIZE, 1])
    expect fault.errno to be EFAULT
    expect fault.reason to be "unmapped"
    set neg to SimSyscall.syscall_invoke(fault.state, SYS_WRITE, [1, USER_BASE, -1])
    expect neg.errno to be EINVAL
    expect neg.reason to be "bad_length"
    expect SimSyscall.syscall_count(neg.state, SYS_WRITE) to be 7
    expect SimSyscall.errno_count(neg.state, EBADF) to be 2
    expect SimSyscall.errno_count(neg.state, EFAULT) to be 1
end

test "syscall-entry: read consumes console input and copies a bounded slice into user memory"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(30)
    set s.console_in to "abc"
    set r to SimSyscall.syscall_invoke(s, SYS_READ, [0, USER_BASE, 2])
    expect r.ok to be yes
    expect r.result to be 2
    expect r.state.console_reads to be 2
    expect r.state.read_bytes to be 2
    expect SimSyscall.state_read_text(r.state, USER_BASE, 2).text to be "ab"
    expect r.state.fds[0].offset to be 2
    set r2 to SimSyscall.syscall_invoke(r.state, SYS_READ, [0, USER_BASE + 8, 5])
    expect r2.result to be 1
    expect SimSyscall.state_read_text(r2.state, USER_BASE + 8, 1).text to be "c"
    set eof to SimSyscall.syscall_invoke(r2.state, SYS_READ, [0, USER_BASE, 4])
    expect eof.ok to be yes
    expect eof.result to be 0
    set badfd to SimSyscall.syscall_invoke(eof.state, SYS_READ, [99, USER_BASE, 1])
    expect badfd.errno to be EBADF
    set notr to SimSyscall.syscall_invoke(badfd.state, SYS_READ, [1, USER_BASE, 1])
    expect notr.errno to be EBADF
    expect notr.reason to be "not_readable"
    set nstate to notr.state
    set nstate.console_in to "zabc"
    set fault to SimSyscall.syscall_invoke(nstate, SYS_READ, [0, USER_BASE + PAGE_SIZE, 1])
    expect fault.errno to be EFAULT
    set neg to SimSyscall.syscall_invoke(fault.state, SYS_READ, [0, USER_BASE, -2])
    expect neg.errno to be EINVAL
    expect neg.reason to be "bad_length"
end

test "syscall-entry: open resolves absolute paths, reads files, seeks, and closes descriptors"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(40)
    set seeded to SimSyscall.state_write_text(s, USER_BASE, "/etc/motd")
    set s to seeded.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDONLY])
    expect o.ok to be yes
    expect o.result to be 3
    expect o.state.fds[3].kind to be "file"
    expect o.state.fds[3].path to be "/etc/motd"
    set r to SimSyscall.syscall_invoke(o.state, SYS_READ, [3, USER_BASE + 64, 5])
    expect r.ok to be yes
    expect r.result to be 5
    expect SimSyscall.state_read_text(r.state, USER_BASE + 64, 5).text to be "Redbl"
    expect r.state.fds[3].offset to be 5
    set seek to SimSyscall.syscall_invoke(r.state, SYS_LSEEK, [3, 0, SEEK_SET])
    expect seek.ok to be yes
    expect seek.result to be 0
    expect seek.state.fds[3].offset to be 0
    set seekend to SimSyscall.syscall_invoke(seek.state, SYS_LSEEK, [3, -2, SEEK_END])
    expect seekend.ok to be yes
    expect seekend.result to be 19
    set c to SimSyscall.syscall_invoke(seekend.state, SYS_CLOSE, [3])
    expect c.ok to be yes
    expect c.result to be 0
    expect c.state.fds[3].open to be no
    expect c.state.closed_fds to be 1
    set c2 to SimSyscall.syscall_invoke(c.state, SYS_CLOSE, [3])
    expect c2.errno to be EBADF
    set seeded2 to SimSyscall.state_write_text(c2.state, USER_BASE, "/nope")
    set noent to SimSyscall.syscall_invoke(seeded2.state, SYS_OPEN, [USER_BASE, 5, O_RDONLY])
    expect noent.errno to be ENOENT
    set seeded3 to SimSyscall.state_write_text(noent.state, USER_BASE, "/etc/motd")
    set acc to SimSyscall.syscall_invoke(seeded3.state, SYS_OPEN, [USER_BASE, 9, O_WRONLY])
    expect acc.errno to be EACCES
    set seeded4 to SimSyscall.state_write_text(acc.state, USER_BASE, "rel")
    set rel to SimSyscall.syscall_invoke(seeded4.state, SYS_OPEN, [USER_BASE, 3, O_RDONLY])
    expect rel.errno to be EINVAL
    expect rel.reason to be "relative_path"
end

test "syscall-entry: open creates writable files and drives append, truncate, and file reads"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(50)
    set p1 to SimSyscall.state_write_text(s, USER_BASE, "/tmp/new")
    set p2 to SimSyscall.state_write_text(p1.state, USER_BASE + 64, "/tmp/big")
    set s to p2.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 8, O_RDWR + O_CREAT])
    expect o.ok to be yes
    expect o.result to be 3
    expect o.state.files[4].path to be "/tmp/new"
    set wdata to SimSyscall.state_write_text(o.state, USER_BASE + 128, "hi")
    set w to SimSyscall.syscall_invoke(wdata.state, SYS_WRITE, [3, USER_BASE + 128, 2])
    expect w.result to be 2
    set seek to SimSyscall.syscall_invoke(w.state, SYS_LSEEK, [3, 0, SEEK_SET])
    set r to SimSyscall.syscall_invoke(seek.state, SYS_READ, [3, USER_BASE + 256, 2])
    expect r.result to be 2
    expect SimSyscall.state_read_text(r.state, USER_BASE + 256, 2).text to be "hi"
    set append to SimSyscall.syscall_invoke(r.state, SYS_OPEN, [USER_BASE, 8, O_WRONLY + O_APPEND])
    expect append.ok to be yes
    expect append.state.fds[append.result].offset to be 2
    set w2 to SimSyscall.syscall_invoke(append.state, SYS_WRITE, [append.result, USER_BASE + 128, 1])
    expect w2.result to be 1
    set trunc to SimSyscall.syscall_invoke(w2.state, SYS_OPEN, [USER_BASE, 8, O_WRONLY + O_TRUNC])
    expect trunc.ok to be yes
    set endlen to SimSyscall.syscall_invoke(trunc.state, SYS_LSEEK, [trunc.result, 0, SEEK_END])
    expect endlen.result to be 0
    set badwhence to SimSyscall.syscall_invoke(endlen.state, SYS_LSEEK, [3, 0, 9])
    expect badwhence.errno to be EINVAL
    expect badwhence.reason to be "bad_whence"
    set badwhence2 to SimSyscall.syscall_invoke(badwhence.state, SYS_LSEEK, [3, -1, SEEK_SET])
    expect badwhence2.errno to be EINVAL
    expect badwhence2.reason to be "bad_offset"
    set badseek to SimSyscall.syscall_invoke(badwhence2.state, SYS_LSEEK, [0, 0, SEEK_SET])
    expect badseek.errno to be ESPIPE
    expect badseek.reason to be "not_seekable"
end

test "syscall-entry: open rejects bad paths, oversized paths, bad access modes, and faulting buffers"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(60)
    set j to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 0, O_RDONLY])
    expect j.errno to be EINVAL
    expect j.reason to be "bad_path"
    set long to SimSyscall.syscall_invoke(j.state, SYS_OPEN, [USER_BASE, 257, O_RDONLY])
    expect long.errno to be ENAMETOOLONG
    expect long.reason to be "path_too_long"
    set mode to SimSyscall.syscall_invoke(long.state, SYS_OPEN, [USER_BASE, 8, 3])
    expect mode.errno to be EINVAL
    expect mode.reason to be "bad_access"
    set fault to SimSyscall.syscall_invoke(mode.state, SYS_OPEN, [USER_BASE + PAGE_SIZE, 8, O_RDONLY])
    expect fault.errno to be EFAULT
    set empty to SimSyscall.state_write_text(fault.state, USER_BASE, "")
    set emptyop to SimSyscall.syscall_invoke(empty.state, SYS_OPEN, [USER_BASE, 1, O_RDONLY])
    expect emptyop.errno to be EINVAL
end

test "syscall-entry: brk, mmap, and munmap enforce the user address window"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new(70)
    set b0 to SimSyscall.syscall_invoke(s, SYS_BRK, [0])
    expect b0.result to be USER_BASE
    set b1 to SimSyscall.syscall_invoke(b0.state, SYS_BRK, [USER_BASE + PAGE_SIZE])
    expect b1.ok to be yes
    expect b1.result to be USER_BASE + PAGE_SIZE
    expect b1.state.program_break to be USER_BASE + PAGE_SIZE
    set b2 to SimSyscall.syscall_invoke(b1.state, SYS_BRK, [USER_BASE - 1])
    expect b2.errno to be ENOMEM
    set m to SimSyscall.syscall_invoke(b2.state, SYS_MMAP, [0, 100, 0])
    expect m.ok to be yes
    expect m.result to be USER_MMAP_BASE
    expect m.state.mmap_next to be USER_MMAP_BASE + PAGE_SIZE
    expect SimSyscall.mem_count(m.state.memory) to be 1
    set m2 to SimSyscall.syscall_invoke(m.state, SYS_MMAP, [USER_BASE + PAGE_SIZE, 4096, 0])
    expect m2.ok to be yes
    expect m2.result to be USER_BASE + PAGE_SIZE
    expect SimSyscall.mem_count(m2.state.memory) to be 2
    set ov to SimSyscall.syscall_invoke(m2.state, SYS_MMAP, [USER_MMAP_BASE, 4096, 0])
    expect ov.errno to be ENOMEM
    expect ov.reason to be "overlap"
    set u to SimSyscall.syscall_invoke(ov.state, SYS_MUNMAP, [USER_MMAP_BASE, PAGE_SIZE])
    expect u.ok to be yes
    expect SimSyscall.mem_count(u.state.memory) to be 1
    set u2 to SimSyscall.syscall_invoke(u.state, SYS_MUNMAP, [USER_MMAP_BASE, PAGE_SIZE])
    expect u2.errno to be EINVAL
    expect u2.reason to be "unmapped"
    set badlen to SimSyscall.syscall_invoke(u2.state, SYS_MMAP, [0, 0, 0])
    expect badlen.errno to be EINVAL
    set badunmap to SimSyscall.syscall_invoke(badlen.state, SYS_MUNMAP, [USER_BASE, 0])
    expect badunmap.errno to be EINVAL
end

test "syscall-entry: identity, uname, yield, and exit update observable state"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_tid(12, 34)
    set pid to SimSyscall.syscall_invoke(s, SYS_GETPID, [])
    expect pid.result to be 12
    expect pid.state.getpid_calls to be 1
    set tid to SimSyscall.syscall_invoke(pid.state, SYS_GETTID, [])
    expect tid.result to be 34
    expect tid.state.gettid_calls to be 1
    set y to SimSyscall.syscall_invoke(tid.state, SYS_YIELD, [])
    expect y.ok to be yes
    expect y.result to be 0
    expect y.state.yields to be 1
    set ready to SimSyscall.state_new_ready(12)
    set u to SimSyscall.syscall_invoke(ready, SYS_UNAME, [USER_BASE, 10])
    expect u.ok to be yes
    expect u.result to be 10
    expect SimSyscall.state_read_text(u.state, USER_BASE, 10).text to be "RedblueOS "
    set u0 to SimSyscall.syscall_invoke(u.state, SYS_UNAME, [USER_BASE, 0])
    expect u0.result to be 0
    set un to SimSyscall.syscall_invoke(u0.state, SYS_UNAME, [USER_BASE, -1])
    expect un.errno to be EINVAL
    set uf to SimSyscall.syscall_invoke(un.state, SYS_UNAME, [USER_BASE + PAGE_SIZE, 4])
    expect uf.errno to be EFAULT
    set ex to SimSyscall.syscall_invoke(uf.state, SYS_EXIT, [300])
    expect ex.ok to be yes
    expect ex.result to be 44
    expect ex.state.state to be "exited"
    expect ex.state.exit_code to be 44
    expect ex.state.exits to be 1
    expect ex.state.exit_calls to be 1
end

test "syscall-entry: entry validates vector and privilege then advances return frames"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(80)
    set f to SimSyscall.frame_with_syscall(SYS_GETPID, [])
    set e to SimSyscall.entry(s, f)
    expect e.ok to be yes
    expect e.result to be 80
    expect e.name to be "getpid"
    expect e.frame.regs.rax to be 80
    expect e.frame.regs.rip to be USER_TEXT_BASE + SYSCALL_INSN_LEN
    expect e.state.entries to be 1
    expect e.state.returns to be 1
    expect e.state.syscalls to be 1
    set badv to SimSyscall.frame_new(0)
    set badv.vector to 0
    set ve to SimSyscall.trap_entry(e.state, badv)
    expect ve.ok to be no
    expect ve.errno to be EINVAL
    expect ve.reason to be "bad_vector"
    expect ve.state.faults to be 1
    set badc to SimSyscall.frame_with_syscall(SYS_GETPID, [])
    set badc.cpl to 0
    set ce to SimSyscall.enter(ve.state, badc)
    expect ce.ok to be no
    expect ce.errno to be EPERM
    expect ce.reason to be "privilege"
    expect ce.state.denied to be 1
    expect ce.frame.regs.rip to be USER_TEXT_BASE + SYSCALL_INSN_LEN
    set seeded to SimSyscall.state_write_text(ce.state, USER_BASE, "hey")
    set wf to SimSyscall.frame_with_syscall(SYS_WRITE, [1, USER_BASE, 3])
    set we to SimSyscall.syscall_entry(seeded.state, wf)
    expect we.ok to be yes
    expect we.result to be 3
    expect we.frame.regs.rax to be 3
    expect we.state.console_out to be "hey"
end

test "syscall-entry: dispatch records counters, errno history, audit, and stats for unknown calls"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(90)
    set u to SimSyscall.dispatch(s, 999, [])
    expect u.ok to be no
    expect u.errno to be ENOSYS
    expect u.reason to be "unknown_syscall"
    expect u.state.unknown to be 1
    expect u.state.errors to be 1
    expect u.state.last_number to be 999
    expect u.state.last_name to be ""
    expect u.state.last_errno to be ENOSYS
    expect SimSyscall.errno_count(u.state, ENOSYS) to be 1
    expect SimSyscall.audit_last(u.state).number to be 999
    expect SimSyscall.audit_last(u.state).errno to be ENOSYS
    expect SimSyscall.audit_last(u.state).seq to be 1
    set many to SimSyscall.call(u.state, SYS_GETPID, [1, 2, 3, 4, 5, 6, 7])
    expect many.errno to be EINVAL
    expect many.reason to be "too_many_args"
    expect many.state.last_argc to be 7
    set p to SimSyscall.syscall(many.state, SYS_GETPID, [])
    expect p.result to be 90
    expect SimSyscall.syscall_count(p.state, SYS_GETPID) to be 1
    expect length(p.state.errno_log) to be 2
    expect p.state.errno_log[0].name to be "ENOSYS"
    expect p.state.errno_log[1].name to be "EINVAL"
    set st to SimSyscall.stats(p.state)
    expect st.abi_version to be ABI_VERSION
    expect st.pid to be 90
    expect st.entries to be 0
    expect st.syscalls to be 3
    expect st.errors to be 2
    expect st.unknown to be 1
    expect st.last_name to be "getpid"
    expect st.audit to be 3
    expect st.memory_regions to be 1
end

test "syscall-entry: exit is terminal and later entry attempts are denied"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new(100)
    set ex to SimSyscall.syscall_invoke(s, SYS_EXIT, [7])
    expect ex.state.state to be "exited"
    expect ex.state.exit_code to be 7
    set f to SimSyscall.frame_with_syscall(SYS_GETPID, [])
    set denied to SimSyscall.entry(ex.state, f)
    expect denied.ok to be no
    expect denied.errno to be EPERM
    expect denied.reason to be "exited"
    expect denied.state.denied to be 1
    expect denied.state.entries to be 1
    expect denied.frame.regs.rax to be -EPERM
end
