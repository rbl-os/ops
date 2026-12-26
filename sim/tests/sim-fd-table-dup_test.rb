test "fd-table-dup: new tables bound their slot arrays and expose stable limits"
    import SimFdTable
    import SimFdTableTestHooks
    expect MAX_FDS to be 256
    expect FD_NONE to be -1
    expect F_DUPFD to be 0
    expect F_DUPFD_CLOEXEC to be 1030
    expect O_CLOEXEC to be 524288
    set t to SimFdTable.table_new(4)
    expect t.kind to be "fd_table"
    expect t.limit to be 4
    expect length(t.slots) to be 4
    expect length(t.ofds) to be 0
    expect t.slots[0] to be nothing
    expect t.open_count to be 0
    expect SimFdTable.table_open_count(t) to be 0
    set d to SimFdTable.table_new(0)
    expect d.ok to be no
    expect d.reason to be "bad_limit"
    expect d.errno to be EINVAL
    expect d.limit to be 0
    expect length(d.slots) to be 0
    set neg to SimFdTable.table_new(-7)
    expect neg.ok to be no
    expect neg.reason to be "bad_limit"
    expect neg.errno to be EINVAL
    expect neg.limit to be 0
end

test "fd-table-dup: open allocates the lowest free descriptor and validates access flags"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/etc/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    expect a.fd to be 0
    expect a.entry.path to be "/etc/a"
    expect a.entry.kind to be "file"
    expect a.entry.readable to be yes
    expect a.entry.writable to be yes
    expect a.entry.offset to be 0
    expect a.entry.refs to be 1
    set t to a.table
    set b to SimFdTable.table_open(t, "/etc/b", O_RDONLY + O_CREAT)
    expect b.ok to be yes
    expect b.fd to be 1
    expect b.entry.readable to be yes
    expect b.entry.writable to be no
    set t to b.table
    set c to SimFdTable.table_open(t, "/etc/c", O_WRONLY + O_CREAT)
    expect c.fd to be 2
    expect c.entry.readable to be no
    expect c.entry.writable to be yes
    set t to c.table
    expect SimFdTable.table_open_count(t) to be 3
    expect SimFdTable.table_ofd_count(t) to be 3
    set bad to SimFdTable.table_open(t, "/etc/bad", 3)
    expect bad.ok to be no
    expect bad.reason to be "bad_flags"
    expect bad.errno to be EINVAL
    expect SimFdTable.table_open_count(bad.table) to be 3
    set neg to SimFdTable.table_open(t, "/etc/bad", 0 - 1)
    expect neg.ok to be no
    expect neg.errno to be EINVAL
end

test "fd-table-dup: open honours O_CLOEXEC and append position"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set clo to SimFdTable.table_open(t, "/etc/clo", O_RDONLY + O_CLOEXEC + O_CREAT)
    expect clo.ok to be yes
    expect clo.entry.flags to be O_RDONLY + O_CREAT
    expect SimFdTable.open_cloexec(clo.entry.flags) to be no
    expect clo.table.slots[clo.fd].cloexec to be yes
    set t to clo.table
    set app to SimFdTable.table_open(t, "/var/log", O_WRONLY + O_APPEND + O_CREAT)
    expect app.ok to be yes
    expect app.entry.append to be yes
    set t to app.table
    set w1 to SimFdTable.table_write(t, app.fd, 7)
    expect w1.ok to be yes
    expect w1.offset to be 7
    set t to w1.table
    set w2 to SimFdTable.table_write(t, app.fd, 3)
    expect w2.offset to be 10
    expect w2.table.ofds[app.ofd_id].size to be 10
    expect w2.table.write_bytes to be 10
    set plain to SimFdTable.table_open(w2.table, "/tmp/plain", O_WRONLY + O_CREAT)
    expect plain.table.slots[plain.fd].cloexec to be no
end

test "fd-table-dup: dup shares one open file description and preserves independent descriptor flags"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/etc/a", O_RDWR + O_CREAT, 20)
    set t to o.table
    set d to SimFdTable.table_dup(t, o.fd)
    expect d.ok to be yes
    expect d.fd to be 1
    expect d.oldfd to be 0
    expect d.ofd_id to be o.ofd_id
    expect d.refs to be 2
    set t to d.table
    expect SimFdTable.table_open_count(t) to be 2
    expect SimFdTable.table_ofd_count(t) to be 1
    expect SimFdTable.table_refs(t, 0) to be 2
    expect SimFdTable.table_refs(t, 1) to be 2
    set c1 to SimFdTable.table_close(t, 0)
    expect c1.ok to be yes
    expect c1.refs to be 1
    set t to c1.table
    expect t.slots[0] to be nothing
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_refs(t, 1) to be 1
    set still to SimFdTable.table_get(t, 1)
    expect still.ok to be yes
    expect still.entry.path to be "/etc/a"
    set gone to SimFdTable.table_get(t, 0)
    expect gone.ok to be no
    expect gone.reason to be "bad_fd"
    set c2 to SimFdTable.table_close(t, 1)
    expect c2.ok to be yes
    expect c2.refs to be 0
    set t to c2.table
    expect SimFdTable.table_open_count(t) to be 0
    expect SimFdTable.table_ofd_count(t) to be 0
    expect SimFdTable.table_refs(t, 1) to be 0
end

test "fd-table-dup: duplicated descriptors share the open file offset"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/etc/data", O_RDWR + O_CREAT, 10)
    set t to o.table
    set d to SimFdTable.table_dup(t, 0)
    set t to d.table
    set r1 to SimFdTable.table_read(t, 0, 3)
    expect r1.ok to be yes
    expect r1.read to be 3
    expect r1.offset to be 3
    set t to r1.table
    set r2 to SimFdTable.table_read(t, 1, 4)
    expect r2.read to be 4
    expect r2.offset to be 7
    set t to r2.table
    expect SimFdTable.table_offset(t, 0) to be 7
    expect SimFdTable.table_offset(t, 1) to be 7
    set s to SimFdTable.table_lseek(t, 0, 0, SEEK_SET)
    expect s.ok to be yes
    expect s.offset to be 0
    set t to s.table
    set r3 to SimFdTable.table_read(t, 1, 2)
    expect r3.offset to be 2
    expect SimFdTable.table_offset(r3.table, 0) to be 2
    expect r3.table.ofds[o.ofd_id].reads to be 3
    expect r3.table.ofds[o.ofd_id].seeks to be 1
end

test "fd-table-dup: distinct opens keep independent offsets"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/etc/a", O_RDWR + O_CREAT, 10)
    set t to a.table
    set b to SimFdTable.table_open_sized(t, "/etc/a", O_RDWR + O_CREAT, 10)
    set t to b.table
    expect a.fd is not b.fd to be yes
    expect a.ofd_id is not b.ofd_id to be yes
    set ra to SimFdTable.table_read(t, a.fd, 4)
    set t to ra.table
    expect ra.offset to be 4
    expect SimFdTable.table_offset(t, b.fd) to be 0
    set rb to SimFdTable.table_read(t, b.fd, 2)
    expect rb.offset to be 2
    expect SimFdTable.table_offset(rb.table, a.fd) to be 4
end

test "fd-table-dup: F_DUPFD allocates at or above the requested minimum"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDONLY + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDONLY + O_CREAT)
    set t to b.table
    set c to SimFdTable.table_open(t, "/c", O_RDONLY + O_CREAT)
    set t to c.table
    set hi to SimFdTable.table_dup_min(t, 0, 5)
    expect hi.ok to be yes
    expect hi.fd to be 5
    set t to hi.table
    set low to SimFdTable.table_dup_min(t, 0, 2)
    expect low.ok to be yes
    expect low.fd to be 3
    set t to low.table
    set c3 to SimFdTable.table_close(t, 3)
    set t to c3.table
    set reuse to SimFdTable.table_dup_min(t, 0, 3)
    expect reuse.fd to be 3
    set bad_old to SimFdTable.table_dup_min(reuse.table, 99, 0)
    expect bad_old.ok to be no
    expect bad_old.errno to be EBADF
    set bad_min to SimFdTable.table_dup_min(reuse.table, 0, 0 - 1)
    expect bad_min.ok to be no
    expect bad_min.errno to be EINVAL
    set out to SimFdTable.table_dup_min(reuse.table, 0, 8)
    expect out.ok to be no
    expect out.errno to be EINVAL
    expect out.reason to be "bad_min_fd"
    set huge_min to SimFdTable.table_dup_min(reuse.table, 0, 9999)
    expect huge_min.ok to be no
    expect huge_min.errno to be EINVAL
end

test "fd-table-dup: descriptor exhaustion reports EMFILE without mutating the table"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(3)
    set a to SimFdTable.table_open(t, "/a", O_RDONLY + O_CREAT)
    set b to SimFdTable.table_open(a.table, "/b", O_RDONLY + O_CREAT)
    set c to SimFdTable.table_open(b.table, "/c", O_RDONLY + O_CREAT)
    expect c.fd to be 2
    set t to c.table
    set gen0 to SimFdTable.table_generation(t)
    set full to SimFdTable.table_open(t, "/d", O_RDONLY + O_CREAT)
    expect full.ok to be no
    expect full.errno to be EMFILE
    expect full.reason to be "emfile"
    expect SimFdTable.table_open_count(full.table) to be 3
    expect length(full.table.ofds) to be 3
    expect length(full.table.files) to be 3
    expect full.table.files[0].path to be "/a"
    expect full.table.files[1].path to be "/b"
    expect full.table.files[2].path to be "/c"
    expect length(full.table.free_ofd_ids) to be 0
    expect full.table.dup_count to be 0
    expect SimFdTable.table_generation(full.table) to be gen0
    expect full.table.slots[0] is not nothing to be yes
    expect full.table.slots[1] is not nothing to be yes
    expect full.table.slots[2] is not nothing to be yes
    expect full.table.ofds[0].refs to be 1
    expect full.table.ofds[1].refs to be 1
    expect full.table.ofds[2].refs to be 1
    set dup_full to SimFdTable.table_dup(t, 0)
    expect dup_full.ok to be no
    expect dup_full.errno to be EMFILE
    expect dup_full.reason to be "emfile"
    expect SimFdTable.table_refs(dup_full.table, 0) to be 1
    expect SimFdTable.table_open_count(dup_full.table) to be 3
    expect length(dup_full.table.ofds) to be 3
    expect length(dup_full.table.files) to be 3
    expect length(dup_full.table.free_ofd_ids) to be 0
    expect dup_full.table.dup_count to be 0
    expect SimFdTable.table_generation(dup_full.table) to be gen0
    expect dup_full.table.slots[0].ofd to be a.ofd_id
    expect dup_full.table.slots[1].ofd to be b.ofd_id
    expect dup_full.table.slots[2].ofd to be c.ofd_id
    set closed to SimFdTable.table_close(t, 1)
    set t to closed.table
    set reuse to SimFdTable.table_dup(t, 0)
    expect reuse.ok to be yes
    expect reuse.fd to be 1
    expect reuse.table.dup_count to be 1
end

test "fd-table-dup: dup2 replaces a target descriptor and closes it exactly once"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 5)
    set t to a.table
    set b to SimFdTable.table_open_sized(t, "/b", O_RDWR + O_CREAT, 9)
    set t to b.table
    expect SimFdTable.table_ofd_count(t) to be 2
    set d to SimFdTable.table_dup2(t, 0, 1)
    expect d.ok to be yes
    expect d.fd to be 1
    expect d.replaced to be yes
    expect d.ofd_id to be a.ofd_id
    expect d.refs to be 2
    set t to d.table
    expect SimFdTable.table_open_count(t) to be 2
    expect SimFdTable.table_ofd_count(t) to be 1
    expect SimFdTable.table_get(t, 1).entry.path to be "/a"
    expect SimFdTable.table_get(t, 1).entry.refs to be 2
    set w to SimFdTable.table_write(t, 1, 4)
    expect w.offset to be 4
    set t to w.table
    expect SimFdTable.table_offset(t, 0) to be 4
    expect SimFdTable.table_refs(t, 0) to be 2
    set c to SimFdTable.table_close(t, 0)
    set t to c.table
    expect SimFdTable.table_refs(t, 1) to be 1
    expect SimFdTable.table_get(t, 1).entry.open to be yes
    set same to SimFdTable.table_dup2(t, 1, 1)
    expect same.ok to be yes
    expect same.reason to be "same_fd"
    expect same.replaced to be no
    expect same.refs to be 1
    set t to same.table
    set bad_old to SimFdTable.table_dup2(t, 77, 1)
    expect bad_old.ok to be no
    expect bad_old.errno to be EBADF
    expect SimFdTable.table_refs(bad_old.table, 1) to be 1
    set bad_new to SimFdTable.table_dup2(t, 1, 77)
    expect bad_new.ok to be no
    expect bad_new.errno to be EBADF
    expect SimFdTable.table_refs(bad_new.table, 1) to be 1
end

test "fd-table-dup: dup2 over another descriptor of the same open file description balances references"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, 0)
    set t to d.table
    expect SimFdTable.table_refs(t, 0) to be 2
    set r to SimFdTable.table_dup2(t, 0, 1)
    expect r.ok to be yes
    expect r.replaced to be yes
    expect r.refs to be 2
    set t to r.table
    expect SimFdTable.table_refs(t, 0) to be 2
    expect SimFdTable.table_ofd_count(t) to be 1
    set c1 to SimFdTable.table_close(t, 0)
    set t to c1.table
    set c2 to SimFdTable.table_close(t, 1)
    expect c2.refs to be 0
    expect SimFdTable.table_ofd_count(c2.table) to be 0
end

test "fd-table-dup: dup3 enforces distinct descriptors and supports O_CLOEXEC"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup3(t, 0, 3, 0)
    expect d.ok to be yes
    expect d.fd to be 3
    expect d.refs to be 2
    expect d.table.slots[3].cloexec to be no
    set t to d.table
    set e to SimFdTable.table_dup3(t, 0, 4, O_CLOEXEC)
    expect e.ok to be yes
    expect e.fd to be 4
    expect e.refs to be 3
    expect e.table.slots[4].cloexec to be yes
    set t to e.table
    expect t.dup3_count to be 2
    set same to SimFdTable.table_dup3(t, 3, 3, 0)
    expect same.ok to be no
    expect same.errno to be EINVAL
    expect same.reason to be "same_fd"
    set bad_flags to SimFdTable.table_dup3(t, 0, 5, 1)
    expect bad_flags.ok to be no
    expect bad_flags.errno to be EINVAL
    expect bad_flags.reason to be "bad_flags"
    set bad_old to SimFdTable.table_dup3(t, 99, 5, 0)
    expect bad_old.ok to be no
    expect bad_old.errno to be EBADF
    set bad_new to SimFdTable.table_dup3(t, 0, 99, 0)
    expect bad_new.ok to be no
    expect bad_new.errno to be EBADF
    expect SimFdTable.table_refs(bad_new.table, 0) to be 3
end

test "fd-table-dup: descriptor close-on-exec flags are per descriptor and survive only where set"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CLOEXEC + O_CREAT)
    set t to a.table
    expect SimFdTable.table_get_cloexec(t, 0).cloexec to be yes
    set d to SimFdTable.table_dup(t, 0)
    set t to d.table
    expect SimFdTable.table_get_cloexec(t, 1).cloexec to be no
    set s1 to SimFdTable.table_set_cloexec(t, 1, yes)
    expect s1.cloexec to be yes
    set t to s1.table
    expect SimFdTable.table_get_cloexec(t, 0).cloexec to be yes
    set s2 to SimFdTable.table_set_cloexec(t, 0, no)
    expect s2.cloexec to be no
    set t to s2.table
    expect SimFdTable.table_get_cloexec(t, 0).cloexec to be no
    expect SimFdTable.table_get_cloexec(t, 1).cloexec to be yes
    set d2 to SimFdTable.table_dup2(t, 1, 2)
    expect d2.table.slots[2].cloexec to be no
    set d3 to SimFdTable.table_dup3(d2.table, 1, 3, O_CLOEXEC)
    expect d3.table.slots[3].cloexec to be yes
    set bad to SimFdTable.table_set_cloexec(d3.table, 99, yes)
    expect bad.ok to be no
    expect bad.errno to be EBADF
    set bad_get to SimFdTable.table_get_cloexec(d3.table, 99)
    expect bad_get.ok to be no
    expect bad_get.errno to be EBADF
end

test "fd-table-dup: closing every duplicated descriptor releases the shared open file description"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d1 to SimFdTable.table_dup(t, 0)
    set t to d1.table
    set d2 to SimFdTable.table_dup(t, 0)
    set t to d2.table
    expect SimFdTable.table_refs(t, 0) to be 3
    expect SimFdTable.table_ofd_count(t) to be 1
    set c1 to SimFdTable.table_close(t, 2)
    expect c1.refs to be 2
    expect SimFdTable.table_ofd_count(c1.table) to be 1
    set c2 to SimFdTable.table_close(c1.table, 1)
    expect c2.refs to be 1
    expect SimFdTable.table_ofd_count(c2.table) to be 1
    set c3 to SimFdTable.table_close(c2.table, 0)
    expect c3.refs to be 0
    expect SimFdTable.table_ofd_count(c3.table) to be 0
    expect c3.table.close_count to be 3
    set again to SimFdTable.table_close(c3.table, 0)
    expect again.ok to be no
    expect again.errno to be EBADF
end

test "fd-table-dup: access modes are enforced through duplicated descriptors"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set ro to SimFdTable.table_open(t, "/a", O_RDONLY + O_CREAT)
    set t to ro.table
    set dro to SimFdTable.table_dup(t, ro.fd)
    set t to dro.table
    set wr_bad to SimFdTable.table_write(t, dro.fd, 4)
    expect wr_bad.ok to be no
    expect wr_bad.errno to be EBADF
    expect wr_bad.reason to be "not_writable"
    set wo to SimFdTable.table_open(wr_bad.table, "/b", O_WRONLY + O_CREAT)
    set t to wo.table
    set rd_bad to SimFdTable.table_read(t, wo.fd, 4)
    expect rd_bad.ok to be no
    expect rd_bad.errno to be EBADF
    expect rd_bad.reason to be "not_readable"
    set rw to SimFdTable.table_open(rd_bad.table, "/c", O_RDWR + O_CREAT)
    set t to rw.table
    set wr to SimFdTable.table_write(t, rw.fd, 4)
    expect wr.ok to be yes
    set rd to SimFdTable.table_read(wr.table, rw.fd, 4)
    expect rd.ok to be yes
    expect rd.read to be 0
end

test "fd-table-dup: lseek applies shared-offset semantics and validates arguments"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 10)
    set t to a.table
    set d to SimFdTable.table_dup(t, 0)
    set t to d.table
    set endpos to SimFdTable.table_lseek(t, 1, 0 - 2, SEEK_END)
    expect endpos.ok to be yes
    expect endpos.offset to be 8
    set t to endpos.table
    set cur to SimFdTable.table_lseek(t, 0, 1, SEEK_CUR)
    expect cur.offset to be 9
    set t to cur.table
    set set0 to SimFdTable.table_lseek(t, 1, 0, SEEK_SET)
    expect set0.offset to be 0
    set t to set0.table
    expect SimFdTable.table_offset(t, 0) to be 0
    set neg to SimFdTable.table_lseek(t, 0, 0 - 1, SEEK_SET)
    expect neg.ok to be no
    expect neg.errno to be EINVAL
    expect SimFdTable.table_offset(neg.table, 1) to be 0
    set bad_whence to SimFdTable.table_lseek(t, 0, 0, 9)
    expect bad_whence.ok to be no
    expect bad_whence.errno to be EINVAL
    set bad_fd to SimFdTable.table_lseek(t, 99, 0, SEEK_SET)
    expect bad_fd.ok to be no
    expect bad_fd.errno to be EBADF
    set direct to SimFdTable.table_set_offset(t, 1, 6)
    expect direct.offset to be 6
    expect SimFdTable.table_offset(direct.table, 0) to be 6
    set bad_direct to SimFdTable.table_set_offset(direct.table, 1, 0 - 1)
    expect bad_direct.ok to be no
    expect bad_direct.errno to be EINVAL
end

test "fd-table-dup: writes through one descriptor extend the size seen by the duplicate"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, 0)
    set t to d.table
    set w to SimFdTable.table_write(t, 0, 6)
    expect w.offset to be 6
    set t to w.table
    expect SimFdTable.table_offset(t, 1) to be 6
    set r to SimFdTable.table_read(t, 1, 4)
    expect r.read to be 0
    expect r.offset to be 6
    set t to r.table
    set s to SimFdTable.table_lseek(t, 1, 0, SEEK_SET)
    set t to s.table
    set r2 to SimFdTable.table_read(t, 1, 4)
    expect r2.read to be 4
    expect r2.offset to be 4
    expect SimFdTable.table_offset(r2.table, 0) to be 4
end

test "fd-table-dup: open, close, dup, dup2, and dup3 bookkeeping is auditable"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, 0)
    set t to d.table
    set r2 to SimFdTable.table_dup2(t, 0, 2)
    set t to r2.table
    set r3 to SimFdTable.table_dup3(t, 0, 3, O_CLOEXEC)
    set t to r3.table
    expect t.dup_count to be 1
    expect t.dup2_count to be 1
    expect t.dup3_count to be 1
    set c to SimFdTable.table_close(t, 1)
    set t to c.table
    expect t.close_count to be 1
    expect t.open_count to be 3
    expect SimFdTable.table_ofd_count(t) to be 1
    expect SimFdTable.table_refs(t, 3) to be 3
end

test "fd-table-dup: compatibility aliases expose the same descriptor semantics"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.fdtable_new(5).limit to be 5
    expect SimFdTable.fdt_new(6).limit to be 6
    expect SimFdTable.new_fd_table(7).limit to be 7
    set t to SimFdTable.new_fd_table(8)
    set a to SimFdTable.fd_open(t, "/alias/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    expect a.entry.path to be "/alias/a"
    set t to a.table
    set b to SimFdTable.fd_alloc(t, "/alias/b", O_RDONLY + O_CREAT)
    expect b.fd to be 1
    set t to b.table
    set d to SimFdTable.fd_dup(t, a.fd)
    expect d.fd to be 2
    set t to d.table
    set g to SimFdTable.fd_get(t, 2)
    expect g.ok to be yes
    expect g.entry.path to be "/alias/a"
    expect g.record.cloexec to be no
    set s to SimFdTable.fd_set_cloexec(t, 2, yes)
    expect SimFdTable.fd_get_cloexec(s.table, 2).cloexec to be yes
    set t to s.table
    set d2 to SimFdTable.fd_dup2(t, a.fd, 4)
    expect d2.fd to be 4
    set t to d2.table
    set d3 to SimFdTable.fd_dup3(t, a.fd, 5, O_CLOEXEC)
    expect d3.fd to be 5
    expect d3.table.slots[5].cloexec to be yes
    set t to d3.table
    set off to SimFdTable.fd_set_offset(t, 5, 3)
    expect SimFdTable.fd_lseek(off.table, 4, 1, SEEK_CUR).offset to be 4
    set t to off.table
    set w to SimFdTable.fd_write(t, 5, 2)
    expect w.ok to be yes
    set rd to SimFdTable.fd_read(w.table, 5, 1)
    expect rd.ok to be yes
    set cl to SimFdTable.fd_close(rd.table, 2)
    expect cl.ok to be yes
    set dupmin to SimFdTable.fd_dup_min(cl.table, a.fd, 6)
    expect dupmin.fd to be 6
end

test "fd-table-dup: failures leave the reference count and open-descriptor accounting intact"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, 0)
    set t to d.table
    set before_refs to SimFdTable.table_refs(t, 0)
    set before_open to SimFdTable.table_open_count(t)
    set bad1 to SimFdTable.table_dup(t, 99)
    expect bad1.ok to be no
    expect SimFdTable.table_refs(bad1.table, 0) to be before_refs
    expect SimFdTable.table_open_count(bad1.table) to be before_open
    set bad2 to SimFdTable.table_dup_min(t, 99, 0)
    expect bad2.ok to be no
    expect SimFdTable.table_refs(bad2.table, 0) to be before_refs
    set bad3 to SimFdTable.table_dup2(t, 99, 0)
    expect bad3.ok to be no
    expect SimFdTable.table_open_count(bad3.table) to be before_open
    set bad4 to SimFdTable.table_dup2(t, 0, 99)
    expect bad4.ok to be no
    expect SimFdTable.table_open_count(bad4.table) to be before_open
    set bad5 to SimFdTable.table_dup3(t, 0, 0, 0)
    expect bad5.ok to be no
    expect SimFdTable.table_open_count(bad5.table) to be before_open
    expect SimFdTable.table_refs(bad5.table, 0) to be before_refs
    set bad6 to SimFdTable.table_close(t, 99)
    expect bad6.ok to be no
    expect SimFdTable.table_open_count(bad6.table) to be before_open
end

test "fd-table-dup: typed open file descriptions can be opened and duped directly"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_kind(t, "/dev/pipe", O_RDWR, "pipe", 0)
    expect o.ok to be yes
    expect o.fd to be 0
    expect o.ofd_id to be 0
    expect o.entry.kind to be "pipe"
    expect o.entry.path to be "/dev/pipe"
    set t to o.table
    set d to SimFdTable.table_dup(t, o.fd)
    expect d.ok to be yes
    expect d.fd to be 1
    expect d.refs to be 2
    expect SimFdTable.table_get(d.table, 0).entry.kind to be "pipe"
    expect SimFdTable.table_get(d.table, 1).entry.path to be "/dev/pipe"
    set bad_kind to SimFdTable.table_open_kind(d.table, "/dev/x", O_RDWR, "bogus", 0)
    expect bad_kind.ok to be no
    expect bad_kind.reason to be "bad_kind"
    expect bad_kind.errno to be EINVAL
    set bad_flags to SimFdTable.table_open_kind(d.table, "/dev/x", 3, "pipe", 0)
    expect bad_flags.ok to be no
    expect bad_flags.reason to be "bad_flags"
    expect bad_flags.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_flags.table) to be 2
    expect SimFdTable.table_ofd_count(bad_flags.table) to be 1
end

test "fd-table-dup: descriptor operations reject out-of-range and closed descriptors without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set neg to SimFdTable.table_get(t, 0 - 1)
    expect neg.ok to be no
    expect neg.reason to be "bad_fd"
    set high to SimFdTable.table_get(t, 99)
    expect high.ok to be no
    expect high.reason to be "bad_fd"
    expect SimFdTable.table_open_count(high.table) to be 1
    expect length(high.table.ofds) to be 1
    set closed to SimFdTable.table_close(t, 0)
    expect closed.ok to be yes
    expect SimFdTable.table_open_count(closed.table) to be 0
    set after_get to SimFdTable.table_get(closed.table, 0)
    expect after_get.ok to be no
    expect after_get.reason to be "bad_fd"
    set after_dup to SimFdTable.table_dup(closed.table, 0)
    expect after_dup.ok to be no
    expect after_dup.reason to be "bad_fd"
    expect after_dup.errno to be EBADF
    set after_close to SimFdTable.table_close(closed.table, 0)
    expect after_close.ok to be no
    expect after_close.reason to be "bad_fd"
    expect after_close.errno to be EBADF
    expect SimFdTable.table_open_count(after_close.table) to be 0
    expect length(after_close.table.slots) to be 8
    expect after_close.table.slots[1] to be nothing
end

test "fd-table-dup: dup2 over an occupied slot releases the old description without accounting drift"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set ins to SimFdTable.table_dup2(t, a.fd, b.fd)
    expect ins.ok to be yes
    expect ins.replaced to be yes
    set t to ins.table
    expect SimFdTable.table_open_count(t) to be 2
    expect SimFdTable.table_ofd_count(t) to be 1
    expect SimFdTable.table_refs(t, 0) to be 2
    expect SimFdTable.table_refs(t, 1) to be 2
    expect SimFdTable.table_get(t, 0).entry.path to be "/a"
    expect SimFdTable.table_get(t, 1).entry.path to be "/a"
    expect t.slots[0].ofd to be a.ofd_id
    expect t.slots[1].ofd to be a.ofd_id
    expect t.dup2_count to be 1
    set old to SimFdTable.ofd_get(t, b.ofd_id)
    expect old.ok to be no
    expect old.reason to be "closed"
    set c to SimFdTable.table_close(t, 1)
    expect c.ok to be yes
    expect c.refs to be 1
    expect SimFdTable.table_open_count(c.table) to be 1
    expect SimFdTable.table_ofd_count(c.table) to be 1
    set last to SimFdTable.table_close(c.table, 0)
    expect last.refs to be 0
    expect SimFdTable.table_open_count(last.table) to be 0
    expect SimFdTable.table_ofd_count(last.table) to be 0
end

test "fd-table-dup: closed open file descriptions are recycled and growth stays bounded"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set i to 0
    while i < 32
        set o to SimFdTable.table_open(t, "/cycle", O_RDWR + O_CREAT)
        expect o.ok to be yes
        expect o.ofd_id to be 0
        set t to o.table
        set n to length(t.ofds)
        expect n <= 4 to be yes
        expect SimFdTable.table_open_count(t) to be 1
        set c to SimFdTable.table_close(t, o.fd)
        expect c.ok to be yes
        set t to c.table
        expect SimFdTable.table_open_count(t) to be 0
        expect SimFdTable.table_ofd_count(t) to be 0
        set i to i + 1
    end
    set n2 to length(t.ofds)
    expect n2 to be 1
end

test "fd-table-dup: open file description creation is bounded by the table limit"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(2)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    expect b.ok to be yes
    set t to b.table
    set over to SimFdTable.table_open(t, "/c", O_RDWR + O_CREAT)
    expect over.ok to be no
    expect over.reason to be "emfile"
    expect over.errno to be EMFILE
    expect length(over.table.ofds) to be 2
    expect SimFdTable.table_open_count(over.table) to be 2
    set c to SimFdTable.table_close(over.table, a.fd)
    expect c.ok to be yes
    set reused to SimFdTable.table_open(c.table, "/reuse", O_RDWR + O_CREAT)
    expect reused.ok to be yes
    expect reused.fd to be 0
    expect reused.ofd_id to be a.ofd_id
    expect length(reused.table.ofds) to be 2
    expect SimFdTable.table_get(reused.table, 1).entry.path to be "/b"
end

test "fd-table-dup: sizes and I/O lengths are validated before mutation"
    import SimFdTable
    import SimFdTableTestHooks
    expect MAX_BYTES > 0 to be yes
    set t to SimFdTable.table_new(4)
    set neg_size to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 0 - 1)
    expect neg_size.ok to be no
    expect neg_size.reason to be "bad_size"
    expect neg_size.errno to be EINVAL
    expect SimFdTable.table_open_count(neg_size.table) to be 0
    expect length(neg_size.table.ofds) to be 0
    set big_size to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, MAX_BYTES + 1)
    expect big_size.ok to be no
    expect big_size.reason to be "bad_size"
    expect big_size.errno to be EINVAL
    expect SimFdTable.table_open_count(big_size.table) to be 0
    set bad_kind_size to SimFdTable.table_open_kind(t, "/a", O_RDWR, "file", 0 - 5)
    expect bad_kind_size.ok to be no
    expect bad_kind_size.reason to be "bad_size"
    expect bad_kind_size.errno to be EINVAL
    set bad_kind_big to SimFdTable.table_open_kind(t, "/a", O_RDWR, "file", MAX_BYTES + 1)
    expect bad_kind_big.ok to be no
    expect bad_kind_big.reason to be "bad_size"
    expect bad_kind_big.errno to be EINVAL
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set big_read to SimFdTable.table_read(t, 0, MAX_BYTES + 1)
    expect big_read.ok to be no
    expect big_read.reason to be "bad_length"
    expect big_read.errno to be EINVAL
    expect SimFdTable.table_offset(big_read.table, 0) to be 0
    set big_write to SimFdTable.table_write(t, 0, MAX_BYTES + 1)
    expect big_write.ok to be no
    expect big_write.reason to be "bad_length"
    expect big_write.errno to be EINVAL
    expect SimFdTable.table_offset(big_write.table, 0) to be 0
    set setmax to SimFdTable.table_set_offset(t, 0, MAX_BYTES)
    expect setmax.ok to be yes
    set over_write to SimFdTable.table_write(setmax.table, 0, 2)
    expect over_write.ok to be no
    expect over_write.reason to be "bad_length"
    expect over_write.errno to be EINVAL
    expect SimFdTable.table_offset(over_write.table, 0) to be MAX_BYTES
    expect SimFdTable.table_open_count(over_write.table) to be 1
end

test "fd-table-dup: open validates kind size path and flags before slot allocation on a full table"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(1)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set full to o.table
    set gen0 to SimFdTable.table_generation(full)
    set bad_size to SimFdTable.table_open_kind(full, "/x", O_RDONLY, "file", 0 - 1)
    expect bad_size.ok to be no
    expect bad_size.reason to be "bad_size"
    expect bad_size.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_size.table) to be 1
    expect length(bad_size.table.ofds) to be 1
    set bad_size_sized to SimFdTable.table_open_sized(full, "/x", O_RDONLY + O_CREAT, MAX_BYTES + 1)
    expect bad_size_sized.ok to be no
    expect bad_size_sized.reason to be "bad_size"
    expect bad_size_sized.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_size_sized.table) to be 1
    set both_open to SimFdTable.table_open_sized(SimFdTable.table_new(2), "relative", O_RDONLY + O_CREAT, 0 - 1)
    expect both_open.ok to be no
    expect both_open.reason to be "bad_size"
    expect both_open.errno to be EINVAL
    set both_kind to SimFdTable.table_open_kind(SimFdTable.table_new(2), "relative", 3, "bogus", 0 - 1)
    expect both_kind.ok to be no
    expect both_kind.reason to be "bad_flags"
    expect both_kind.errno to be EINVAL
    set bad_kind_full to SimFdTable.table_open_kind(full, "/x", O_RDONLY, "bogus", 0)
    expect bad_kind_full.ok to be no
    expect bad_kind_full.reason to be "bad_kind"
    expect bad_kind_full.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_kind_full.table) to be 1
    set bad_path_full to SimFdTable.table_open_kind(full, "relative", O_RDONLY, "file", 0)
    expect bad_path_full.ok to be no
    expect bad_path_full.reason to be "bad_path"
    expect bad_path_full.errno to be EINVAL
    set bad_flags_full to SimFdTable.table_open_kind(full, "/x", 3, "file", 0)
    expect bad_flags_full.ok to be no
    expect bad_flags_full.reason to be "bad_flags"
    expect bad_flags_full.errno to be EINVAL
    expect length(full.ofds) to be 1
    expect full.ofds[o.ofd_id].open to be yes
    set failures to [bad_size, bad_size_sized, bad_kind_full, bad_path_full, bad_flags_full]
    for each result in failures
        expect result.table.limit to be 1
        expect length(result.table.slots) to be 1
        expect result.table.slots[0] is not nothing to be yes
        expect result.table.slots[0].ofd to be o.ofd_id
        expect SimFdTable.table_open_count(result.table) to be 1
        expect length(result.table.ofds) to be 1
        expect result.table.ofds[o.ofd_id].open to be yes
        expect result.table.ofds[o.ofd_id].refs to be 1
        expect length(result.table.files) to be 1
        expect result.table.files[0].path to be "/a"
        expect result.table.files[0].size to be 4
        expect length(result.table.free_ofd_ids) to be 0
        expect result.table.dup_count to be 0
        expect SimFdTable.table_generation(result.table) to be gen0
    end
end

test "fd-table-dup: duplicating onto the same descriptor is idempotent and does not drift counts"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set same to SimFdTable.table_dup2(t, 0, 0)
    expect same.ok to be yes
    expect same.reason to be "same_fd"
    expect same.replaced to be no
    expect same.refs to be 1
    expect same.table.dup2_count to be 0
    set d to SimFdTable.table_dup(t, 0)
    expect d.ok to be yes
    expect d.fd to be 1
    expect d.refs to be 2
    set t to d.table
    set again to SimFdTable.table_dup2(t, 0, 1)
    expect again.ok to be yes
    expect again.replaced to be yes
    expect SimFdTable.table_refs(again.table, 0) to be 2
    expect SimFdTable.table_refs(again.table, 1) to be 2
    expect again.table.dup2_count to be 1
    expect SimFdTable.table_open_count(again.table) to be 2
    expect SimFdTable.table_ofd_count(again.table) to be 1
    set d3 to SimFdTable.table_dup3(again.table, 0, 1, O_CLOEXEC)
    expect d3.ok to be yes
    expect SimFdTable.table_refs(d3.table, 0) to be 2
    expect d3.table.slots[1].cloexec to be yes
    expect d3.table.slots[0].cloexec to be no
    expect d3.table.dup3_count to be 1
    set same3 to SimFdTable.table_dup3(d3.table, 0, 0, 0)
    expect same3.ok to be no
    expect same3.reason to be "same_fd"
    expect same3.errno to be EINVAL
    expect same3.table.dup3_count to be 1
end

test "fd-table-dup: lseek and set_offset reject offsets beyond MAX_BYTES"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 10)
    set t to o.table
    set bad_set to SimFdTable.table_set_offset(t, 0, MAX_BYTES + 1)
    expect bad_set.ok to be no
    expect bad_set.reason to be "bad_offset"
    expect bad_set.errno to be EINVAL
    expect SimFdTable.table_offset(bad_set.table, 0) to be 0
    set bad_seek to SimFdTable.table_lseek(t, 0, MAX_BYTES + 1, SEEK_SET)
    expect bad_seek.ok to be no
    expect bad_seek.reason to be "bad_offset"
    expect bad_seek.errno to be EINVAL
    expect SimFdTable.table_offset(bad_seek.table, 0) to be 0
    set ok_seek to SimFdTable.table_lseek(t, 0, MAX_BYTES, SEEK_SET)
    expect ok_seek.ok to be yes
    expect ok_seek.offset to be MAX_BYTES
end

test "fd-table-dup: write rejects count that would overflow offset bounds"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 0)
    set t to o.table
    set at_max to SimFdTable.table_set_offset(t, 0, MAX_BYTES - 2)
    expect at_max.ok to be yes
    set t to at_max.table
    set over to SimFdTable.table_write(t, 0, 4)
    expect over.ok to be no
    expect over.reason to be "bad_length"
    expect over.errno to be EINVAL
    expect SimFdTable.table_offset(over.table, 0) to be MAX_BYTES - 2
    expect SimFdTable.table_open_count(over.table) to be 1
end

test "fd-table-dup: dup2 and dup3 propagate bad target fd without mutating source"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to o.table
    set d2 to SimFdTable.table_dup2(t, 0, 99)
    expect d2.ok to be no
    expect d2.reason to be "bad_fd"
    expect d2.errno to be EBADF
    expect SimFdTable.table_refs(d2.table, 0) to be 1
    expect SimFdTable.table_open_count(d2.table) to be 1
    set d3 to SimFdTable.table_dup3(t, 0, 99, 0)
    expect d3.ok to be no
    expect d3.reason to be "bad_fd"
    expect d3.errno to be EBADF
    expect SimFdTable.table_refs(d3.table, 0) to be 1
    expect SimFdTable.table_open_count(d3.table) to be 1
end

test "fd-table-dup: open refuses when storage is exhausted and close recycles without growth"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(2)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set b to SimFdTable.table_open(a.table, "/b", O_RDWR + O_CREAT)
    expect b.ok to be yes
    set t to b.table
    expect length(t.ofds) to be 2
    expect SimFdTable.table_open_count(t) to be 2
    set r to SimFdTable.table_open(t, "/r", O_RDWR + O_CREAT)
    expect r.ok to be no
    expect r.reason to be "emfile"
    expect r.errno to be EMFILE
    expect length(r.table.ofds) to be 2
    expect SimFdTable.table_open_count(r.table) to be 2
    set rk to SimFdTable.table_open_kind(t, "/rk", O_RDWR, "pipe", 0)
    expect rk.ok to be no
    expect rk.reason to be "emfile"
    expect rk.errno to be EMFILE
    expect length(rk.table.ofds) to be 2
    expect SimFdTable.table_open_count(rk.table) to be 2
    set c to SimFdTable.table_close(t, 0)
    expect c.ok to be yes
    set n to SimFdTable.table_open_kind(c.table, "/rk", O_RDWR, "pipe", 0)
    expect n.ok to be yes
    expect n.fd to be 0
    expect n.ofd_id to be a.ofd_id
    expect n.entry.kind to be "pipe"
    expect length(n.table.ofds) to be 2
end

test "fd-table-dup: F_DUPFD_CLOEXEC allocates above the minimum and marks only the new descriptor"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup_min_flags(t, a.fd, 4, O_CLOEXEC)
    expect d.ok to be yes
    expect d.fd to be 4
    expect d.ofd_id to be a.ofd_id
    expect d.refs to be 2
    expect d.cloexec to be yes
    expect d.table.slots[4].cloexec to be yes
    expect d.table.slots[a.fd].cloexec to be no
    set t to d.table
    set plain to SimFdTable.table_dup_min_flags(t, a.fd, 0, 0)
    expect plain.ok to be yes
    expect plain.fd to be 1
    expect plain.cloexec to be no
    expect plain.table.slots[1].cloexec to be no
    expect SimFdTable.table_refs(plain.table, 4) to be 3
    expect SimFdTable.table_ofd_count(plain.table) to be 1
end

test "fd-table-dup: unsupported dup flags fail without mutating descriptor accounting"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set bad to SimFdTable.table_dup_min_flags(t, a.fd, 0, 1)
    expect bad.ok to be no
    expect bad.reason to be "bad_flags"
    expect bad.errno to be EINVAL
    expect SimFdTable.table_open_count(bad.table) to be 1
    expect SimFdTable.table_refs(bad.table, a.fd) to be 1
    expect SimFdTable.table_ofd_count(bad.table) to be 1
    expect bad.table.dup_count to be 0
    set bad_old to SimFdTable.table_dup_min_flags(t, 99, 0, O_CLOEXEC)
    expect bad_old.ok to be no
    expect bad_old.errno to be EBADF
    expect SimFdTable.table_refs(bad_old.table, a.fd) to be 1
end

test "fd-table-dup: F_DUPFD aliases preserve shared descriptions and close-on-exec flags"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.new_fd_table(8)
    set a to SimFdTable.fd_open(t, "/alias/dupfd", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set t to a.table
    set d to SimFdTable.fd_dupfd(t, a.fd, 3)
    expect d.ok to be yes
    expect d.fd to be 3
    expect d.ofd_id to be a.ofd_id
    set t to d.table
    set c to SimFdTable.fd_dupfd_cloexec(t, a.fd, 0)
    expect c.ok to be yes
    expect c.fd to be 1
    expect c.table.slots[1].cloexec to be yes
    set t to c.table
    set c2 to SimFdTable.fd_dup_cloexec(t, a.fd)
    expect c2.ok to be yes
    expect c2.fd to be 2
    expect c2.table.slots[2].cloexec to be yes
    set t to c2.table
    set w to SimFdTable.fd_write(t, 2, 5)
    expect w.ok to be yes
    expect SimFdTable.table_offset(w.table, 3) to be 5
    expect SimFdTable.table_refs(w.table, a.fd) to be 4
end

test "fd-table-dup: table limits require finite whole numbers within MAX_FDS"
    import SimFdTable
    import SimFdTableTestHooks
    set big to SimFdTable.table_new(MAX_FDS + 1)
    expect big.ok to be no
    expect big.reason to be "bad_limit"
    expect big.errno to be EINVAL
    expect big.limit to be 0
    expect length(big.slots) to be 0
    set frac to SimFdTable.table_new(3.5)
    expect frac.ok to be no
    expect frac.reason to be "bad_limit"
    expect frac.errno to be EINVAL
    expect frac.limit to be 0
    expect length(frac.slots) to be 0
    set huge to SimFdTable.table_new(1e308)
    expect huge.ok to be no
    expect huge.reason to be "bad_limit"
    expect huge.errno to be EINVAL
    expect huge.limit to be 0
    expect length(huge.slots) to be 0
    set huge_neg to SimFdTable.table_new(0 - 1e308)
    expect huge_neg.ok to be no
    expect huge_neg.reason to be "bad_limit"
    expect huge_neg.errno to be EINVAL
    expect huge_neg.limit to be 0
    expect length(huge_neg.slots) to be 0
    expect SimFdTable.is_whole_number(1e308) to be no
    expect SimFdTable.is_whole_number(0 - 1e308) to be no
    expect SimFdTable.is_whole_number(MAX_BYTES) to be yes
    expect SimFdTable.is_whole_number(MAX_BYTES + 1) to be no
    set exact to SimFdTable.table_new(MAX_FDS)
    expect exact.limit to be MAX_FDS
    expect length(exact.slots) to be MAX_FDS
    set tiny to SimFdTable.table_new(1)
    expect tiny.limit to be 1
    expect length(tiny.slots) to be 1
end

test "fd-table-dup: descriptor and numeric arguments reject fractional values"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set bad_read to SimFdTable.table_read(t, 0, 1.5)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_length"
    expect bad_read.errno to be EINVAL
    expect SimFdTable.table_offset(bad_read.table, 0) to be 0
    set bad_write to SimFdTable.table_write(t, 0, 1.5)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_length"
    expect bad_write.errno to be EINVAL
    expect SimFdTable.table_offset(bad_write.table, 0) to be 0
    set bad_offset to SimFdTable.table_set_offset(t, 0, 1.5)
    expect bad_offset.ok to be no
    expect bad_offset.reason to be "bad_offset"
    expect bad_offset.errno to be EINVAL
    set bad_seek to SimFdTable.table_lseek(t, 0, 1.5, SEEK_SET)
    expect bad_seek.ok to be no
    expect bad_seek.reason to be "bad_offset"
    expect bad_seek.errno to be EINVAL
    expect SimFdTable.table_offset(bad_seek.table, 0) to be 0
    set bad_size to SimFdTable.table_open_sized(t, "/b", O_RDWR + O_CREAT, 1.5)
    expect bad_size.ok to be no
    expect bad_size.reason to be "bad_size"
    expect bad_size.errno to be EINVAL
    set bad_kind_size to SimFdTable.table_open_kind(t, "/b", O_RDWR, "file", 1.5)
    expect bad_kind_size.ok to be no
    expect bad_kind_size.reason to be "bad_size"
    expect bad_kind_size.errno to be EINVAL
    set bad_min to SimFdTable.table_dup_min(t, 0, 2.5)
    expect bad_min.ok to be no
    expect bad_min.reason to be "bad_min_fd"
    expect bad_min.errno to be EINVAL
    set bad_get to SimFdTable.table_get(t, 0.5)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    set bad_dup2 to SimFdTable.table_dup2(t, 0, 1.5)
    expect bad_dup2.ok to be no
    expect bad_dup2.reason to be "bad_fd"
    expect bad_dup2.errno to be EBADF
    set bad_dup3 to SimFdTable.table_dup3(t, 0, 1.5, 0)
    expect bad_dup3.ok to be no
    expect bad_dup3.reason to be "bad_fd"
    expect bad_dup3.errno to be EBADF
    expect SimFdTable.table_open_count(bad_dup3.table) to be 1
    expect SimFdTable.table_offset(bad_dup3.table, 0) to be 0
    expect SimFdTable.table_refs(bad_dup3.table, 0) to be 1
end

test "fd-table-dup: invalid descriptors win over invalid length and offset arguments"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set bad_read to SimFdTable.table_read(t, 99, 0 - 1)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_fd"
    expect bad_read.errno to be EBADF
    set big_read to SimFdTable.table_read(t, 99, MAX_BYTES + 1)
    expect big_read.ok to be no
    expect big_read.reason to be "bad_fd"
    expect big_read.errno to be EBADF
    set frac_read to SimFdTable.table_read(t, 99, 0.5)
    expect frac_read.ok to be no
    expect frac_read.reason to be "bad_fd"
    expect frac_read.errno to be EBADF
    set bad_write to SimFdTable.table_write(t, 99, 0 - 1)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_fd"
    expect bad_write.errno to be EBADF
    set big_write to SimFdTable.table_write(t, 99, MAX_BYTES + 1)
    expect big_write.ok to be no
    expect big_write.reason to be "bad_fd"
    expect big_write.errno to be EBADF
    set bad_offset to SimFdTable.table_set_offset(t, 99, 0 - 1)
    expect bad_offset.ok to be no
    expect bad_offset.reason to be "bad_fd"
    expect bad_offset.errno to be EBADF
    set big_offset to SimFdTable.table_set_offset(t, 99, MAX_BYTES + 1)
    expect big_offset.ok to be no
    expect big_offset.reason to be "bad_fd"
    expect big_offset.errno to be EBADF
    set bad_seek to SimFdTable.table_lseek(t, 99, 0 - 1, SEEK_SET)
    expect bad_seek.ok to be no
    expect bad_seek.reason to be "bad_fd"
    expect bad_seek.errno to be EBADF
    expect SimFdTable.table_offset(bad_seek.table, 0) to be 0
    expect SimFdTable.table_open_count(bad_seek.table) to be 1
end

test "fd-table-dup: paths must be non-empty bounded text without control bytes"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set nil_path to SimFdTable.table_open(t, nothing, O_RDONLY + O_CREAT)
    expect nil_path.ok to be no
    expect nil_path.reason to be "bad_path"
    expect nil_path.errno to be EINVAL
    expect SimFdTable.table_open_count(nil_path.table) to be 0
    set empty to SimFdTable.table_open(t, "", O_RDONLY + O_CREAT)
    expect empty.ok to be no
    expect empty.reason to be "bad_path"
    expect empty.errno to be EINVAL
    set nul to SimFdTable.table_open(t, bytes_text([47, 0, 97]), O_RDONLY)
    expect nul.ok to be no
    expect nul.reason to be "bad_path"
    expect nul.errno to be EINVAL
    set newline to SimFdTable.table_open(t, "/a\nb", O_RDONLY + O_CREAT)
    expect newline.ok to be no
    expect newline.reason to be "bad_path"
    expect newline.errno to be EINVAL
    set ctrl to SimFdTable.table_open(t, bytes_text([47, 1, 97]), O_RDONLY)
    expect ctrl.ok to be no
    expect ctrl.reason to be "bad_path"
    expect ctrl.errno to be EINVAL
    set del to SimFdTable.table_open(t, bytes_text([47, 127, 97]), O_RDONLY)
    expect del.ok to be no
    expect del.reason to be "bad_path"
    expect del.errno to be EINVAL
    set long_path to "/"
    set i to 0
    while i < 300
        set long_path to long_path + "a"
        set i to i + 1
    end
    set long to SimFdTable.table_open(t, long_path, O_RDONLY + O_CREAT)
    expect long.ok to be no
    expect long.reason to be "bad_path"
    expect long.errno to be EINVAL
    set huge_path to "/"
    set i to 0
    while i < 4096
        set huge_path to huge_path + "a"
        set i to i + 1
    end
    set huge to SimFdTable.table_open(t, huge_path, O_RDONLY + O_CREAT)
    expect huge.ok to be no
    expect huge.reason to be "bad_path"
    expect huge.errno to be EINVAL
    expect SimFdTable.table_open_count(huge.table) to be 0
    expect length(huge.table.ofds) to be 0
    set bad_kind to SimFdTable.table_open_kind(t, nothing, O_RDWR, "file", 0)
    expect bad_kind.ok to be no
    expect bad_kind.reason to be "bad_path"
    expect bad_kind.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_kind.table) to be 0
    expect length(bad_kind.table.ofds) to be 0
    set ok to SimFdTable.table_open(t, "/valid", O_RDONLY + O_CREAT)
    expect ok.ok to be yes
    expect ok.entry.path to be "/valid"
end

test "fd-table-dup: open flags reject unknown bits and preserve O_CLOEXEC exactly"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set unknown to SimFdTable.table_open(t, "/a", 256)
    expect unknown.ok to be no
    expect unknown.reason to be "bad_flags"
    expect unknown.errno to be EINVAL
    set low_unknown to SimFdTable.table_open(t, "/a", 4)
    expect low_unknown.ok to be no
    expect low_unknown.reason to be "bad_flags"
    expect low_unknown.errno to be EINVAL
    set high to SimFdTable.table_open(t, "/a", FLAG_MAX + 1)
    expect high.ok to be no
    expect high.reason to be "bad_flags"
    expect high.errno to be EINVAL
    set huge to SimFdTable.table_open(t, "/a", MAX_BYTES)
    expect huge.ok to be no
    expect huge.reason to be "bad_flags"
    expect huge.errno to be EINVAL
    expect SimFdTable.open_cloexec(MAX_BYTES) to be no
    expect SimFdTable.open_cloexec(O_CLOEXEC + MAX_BYTES) to be no
    set frac to SimFdTable.table_open(t, "/a", 1.5)
    expect frac.ok to be no
    expect frac.reason to be "bad_flags"
    expect frac.errno to be EINVAL
    set bad_kind to SimFdTable.table_open_kind(t, "/a", 256, "file", 0)
    expect bad_kind.ok to be no
    expect bad_kind.reason to be "bad_flags"
    expect bad_kind.errno to be EINVAL
    set all_flags to O_RDWR + O_CLOEXEC + O_APPEND + O_CREAT + O_EXCL + O_TRUNC
    set ok to SimFdTable.table_open(t, "/a", all_flags)
    expect ok.ok to be yes
    expect ok.entry.flags to be all_flags - O_CLOEXEC
    expect ok.entry.append to be yes
    expect ok.entry.writable to be yes
    expect ok.table.slots[ok.fd].cloexec to be yes
    expect SimFdTable.open_cloexec(all_flags) to be yes
    expect SimFdTable.open_cloexec(O_RDWR + O_APPEND) to be no
    set bad_dup3 to SimFdTable.table_dup3(ok.table, ok.fd, 2, 1)
    expect bad_dup3.ok to be no
    expect bad_dup3.reason to be "bad_flags"
    expect bad_dup3.errno to be EINVAL
    set bad_dup to SimFdTable.table_dup_min_flags(ok.table, ok.fd, 0, 2)
    expect bad_dup.ok to be no
    expect bad_dup.reason to be "bad_flags"
    expect bad_dup.errno to be EINVAL
end

test "fd-table-dup: lseek validates delta types before applying whences"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 10)
    set t to o.table
    set nil_set to SimFdTable.table_lseek(t, 0, nothing, SEEK_SET)
    expect nil_set.ok to be no
    expect nil_set.reason to be "bad_offset"
    expect nil_set.errno to be EINVAL
    expect nil_set.offset to be -1
    expect SimFdTable.table_offset(nil_set.table, 0) to be 0
    set text_cur to SimFdTable.table_lseek(t, 0, "1", SEEK_CUR)
    expect text_cur.ok to be no
    expect text_cur.reason to be "bad_offset"
    expect text_cur.errno to be EINVAL
    expect SimFdTable.table_offset(text_cur.table, 0) to be 0
    set frac_end to SimFdTable.table_lseek(t, 0, 0.5, SEEK_END)
    expect frac_end.ok to be no
    expect frac_end.reason to be "bad_offset"
    expect frac_end.errno to be EINVAL
    expect SimFdTable.table_offset(frac_end.table, 0) to be 0
    set nil_bad_whence to SimFdTable.table_lseek(t, 0, nothing, 9)
    expect nil_bad_whence.ok to be no
    expect nil_bad_whence.reason to be "bad_whence"
    expect nil_bad_whence.errno to be EINVAL
    set frac_bad_fd to SimFdTable.table_lseek(t, 99, 1.5, SEEK_SET)
    expect frac_bad_fd.ok to be no
    expect frac_bad_fd.reason to be "bad_fd"
    expect frac_bad_fd.errno to be EBADF
    set ok to SimFdTable.table_lseek(t, 0, 4, SEEK_CUR)
    expect ok.ok to be yes
    expect ok.offset to be 4
end

test "fd-table-dup: set_cloexec rejects non-boolean values without changing descriptor flags"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CLOEXEC + O_CREAT)
    set t to o.table
    set bad_num to SimFdTable.table_set_cloexec(t, 0, 1)
    expect bad_num.ok to be no
    expect bad_num.reason to be "bad_cloexec"
    expect bad_num.errno to be EINVAL
    expect bad_num.cloexec to be yes
    expect SimFdTable.table_get_cloexec(bad_num.table, 0).cloexec to be yes
    set bad_text to SimFdTable.table_set_cloexec(t, 0, "yes")
    expect bad_text.ok to be no
    expect bad_text.reason to be "bad_cloexec"
    expect bad_text.errno to be EINVAL
    expect SimFdTable.table_get_cloexec(bad_text.table, 0).cloexec to be yes
    set bad_nil to SimFdTable.table_set_cloexec(t, 0, nothing)
    expect bad_nil.ok to be no
    expect bad_nil.reason to be "bad_cloexec"
    expect bad_nil.errno to be EINVAL
    expect SimFdTable.table_get_cloexec(bad_nil.table, 0).cloexec to be yes
    set bad_fd to SimFdTable.table_set_cloexec(t, 99, 1)
    expect bad_fd.ok to be no
    expect bad_fd.reason to be "bad_fd"
    expect bad_fd.errno to be EBADF
    set cleared to SimFdTable.table_set_cloexec(t, 0, no)
    expect cleared.ok to be yes
    expect cleared.cloexec to be no
    set restored to SimFdTable.table_set_cloexec(cleared.table, 0, yes)
    expect restored.ok to be yes
    expect restored.cloexec to be yes
end

test "fd-table-dup: close-on-exec flags reject invalid values without changing descriptors"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CLOEXEC + O_CREAT)
    set t to o.table
    set bad_open to SimFdTable.table_open(t, "/b", "bad")
    expect bad_open.ok to be no
    expect bad_open.reason to be "bad_flags"
    expect bad_open.errno to be EINVAL
    set bad_open_nil to SimFdTable.table_open(t, "/b", nothing)
    expect bad_open_nil.ok to be no
    expect bad_open_nil.reason to be "bad_flags"
    expect bad_open_nil.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_open_nil.table) to be 1
    set bad_dup3_text to SimFdTable.table_dup3(t, 0, 1, "O_CLOEXEC")
    expect bad_dup3_text.ok to be no
    expect bad_dup3_text.reason to be "bad_flags"
    expect bad_dup3_text.errno to be EINVAL
    set bad_dup3_nil to SimFdTable.table_dup3(t, 0, 1, nothing)
    expect bad_dup3_nil.ok to be no
    expect bad_dup3_nil.reason to be "bad_flags"
    expect bad_dup3_nil.errno to be EINVAL
    set bad_dupmin to SimFdTable.table_dup_min_flags(t, 0, 1, 1)
    expect bad_dupmin.ok to be no
    expect bad_dupmin.reason to be "bad_flags"
    expect bad_dupmin.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_dupmin.table) to be 1
    expect SimFdTable.table_refs(bad_dupmin.table, 0) to be 1
    set dup_clear to SimFdTable.table_dup_min_flags(t, 0, 1, 0)
    expect dup_clear.ok to be yes
    expect dup_clear.cloexec to be no
    expect dup_clear.table.slots[1].cloexec to be no
    expect dup_clear.table.slots[0].cloexec to be yes
    set dup_set to SimFdTable.table_dup3(dup_clear.table, 0, 2, O_CLOEXEC)
    expect dup_set.ok to be yes
    expect dup_set.table.slots[2].cloexec to be yes
    expect dup_set.table.slots[0].cloexec to be yes
    expect SimFdTable.table_refs(dup_set.table, 0) to be 3
end

test "fd-table-dup: detached descriptor views cannot mutate reference accounting"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set got to SimFdTable.table_get(t, 0)
    set v_ofd to got.ofd
    set v_ofd.refs to 999
    set v_ofd.open to no
    set v_ofd.path to "/forged"
    set v_slot to got.slot
    set v_slot.cloexec to yes
    set v_slot.ofd to 99
    set v_record to got.record
    set v_record.open to no
    set v_entry to got.entry
    set v_entry.refs to 777
    expect SimFdTable.table_get(t, 0).ok to be yes
    expect SimFdTable.table_get(t, 0).ofd.refs to be 1
    expect SimFdTable.table_get(t, 0).ofd.open to be yes
    expect SimFdTable.table_get(t, 0).ofd.path to be "/a"
    expect SimFdTable.table_get(t, 0).slot.cloexec to be no
    expect SimFdTable.table_get(t, 0).slot.ofd to be o.ofd_id
    expect SimFdTable.table_get(t, 0).record.open to be yes
    set closed_view to SimFdTable.table_close(t, 0)
    expect closed_view.ok to be yes
    expect closed_view.refs to be 0
    expect SimFdTable.table_ofd_count(closed_view.table) to be 0
    set gone to SimFdTable.ofd_get(closed_view.table, o.ofd_id)
    expect gone.ok to be no
    expect gone.reason to be "closed"
    expect gone.ofd.open to be no
    set forged_gone to gone.ofd
    set forged_gone.open to yes
    set forged_gone.refs to 5
    set again to SimFdTable.ofd_get(closed_view.table, o.ofd_id)
    expect again.ok to be no
    expect again.ofd.open to be no
    expect again.ofd.refs to be 0
    set reuse to SimFdTable.table_open(closed_view.table, "/reuse", O_RDWR + O_CREAT)
    expect reuse.ok to be yes
    expect reuse.ofd_id to be o.ofd_id
    expect reuse.table.ofds[reuse.ofd_id].refs to be 1
    expect reuse.table.ofds[reuse.ofd_id].open to be yes
end

test "fd-table-dup: paths reject parent-directory traversal segments"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set bare to SimFdTable.table_open(t, "..", O_RDONLY + O_CREAT)
    expect bare.ok to be no
    expect bare.reason to be "bad_path"
    expect bare.errno to be EINVAL
    set leading to SimFdTable.table_open(t, "/../etc/passwd", O_RDONLY + O_CREAT)
    expect leading.ok to be no
    expect leading.reason to be "bad_path"
    expect leading.errno to be EINVAL
    set middle to SimFdTable.table_open(t, "/a/../b", O_RDONLY + O_CREAT)
    expect middle.ok to be no
    expect middle.reason to be "bad_path"
    expect middle.errno to be EINVAL
    set trailing to SimFdTable.table_open(t, "/a/..", O_RDONLY + O_CREAT)
    expect trailing.ok to be no
    expect trailing.reason to be "bad_path"
    expect trailing.errno to be EINVAL
    set dotted to SimFdTable.table_open(t, "/a/..hidden", O_RDONLY + O_CREAT)
    expect dotted.ok to be yes
    set double_dotted to SimFdTable.table_open(dotted.table, "/a..b", O_RDONLY + O_CREAT)
    expect double_dotted.ok to be yes
    set triple to SimFdTable.table_open(double_dotted.table, "/a/.../b", O_RDONLY + O_CREAT)
    expect triple.ok to be yes
    expect SimFdTable.table_open_count(triple.table) to be 3
end

test "fd-table-dup: paths must be absolute and canonical and reject unicode line and format controls"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set relative to SimFdTable.table_open(t, "relative/path", O_RDONLY + O_CREAT)
    expect relative.ok to be no
    expect relative.reason to be "bad_path"
    expect relative.errno to be EINVAL
    set dot to SimFdTable.table_open(t, ".", O_RDONLY + O_CREAT)
    expect dot.ok to be no
    expect dot.reason to be "bad_path"
    set root_dot to SimFdTable.table_open(t, "/.", O_RDONLY + O_CREAT)
    expect root_dot.ok to be no
    expect root_dot.reason to be "bad_path"
    set trailing_dot to SimFdTable.table_open(t, "/a/.", O_RDONLY + O_CREAT)
    expect trailing_dot.ok to be no
    expect trailing_dot.reason to be "bad_path"
    set inner_dot to SimFdTable.table_open(t, "/a/./b", O_RDONLY + O_CREAT)
    expect inner_dot.ok to be no
    expect inner_dot.reason to be "bad_path"
    set leading_slash to SimFdTable.table_open(t, "//a", O_RDONLY + O_CREAT)
    expect leading_slash.ok to be no
    expect leading_slash.reason to be "bad_path"
    set inner_slash to SimFdTable.table_open(t, "/a//b", O_RDONLY + O_CREAT)
    expect inner_slash.ok to be no
    expect inner_slash.reason to be "bad_path"
    set trailing_slash to SimFdTable.table_open(t, "/a/", O_RDONLY + O_CREAT)
    expect trailing_slash.ok to be no
    expect trailing_slash.reason to be "bad_path"
    set parent to SimFdTable.table_open(t, "/a/../b", O_RDONLY + O_CREAT)
    expect parent.ok to be no
    expect parent.reason to be "bad_path"
    set line_sep to SimFdTable.table_open(t, bytes_text([47, 97, 226, 128, 168, 98]), O_RDONLY)
    expect line_sep.ok to be no
    expect line_sep.reason to be "bad_path"
    set para_sep to SimFdTable.table_open(t, bytes_text([47, 97, 226, 128, 169, 98]), O_RDONLY)
    expect para_sep.ok to be no
    expect para_sep.reason to be "bad_path"
    set zero_width to SimFdTable.table_open(t, bytes_text([47, 97, 226, 128, 139, 98]), O_RDONLY)
    expect zero_width.ok to be no
    expect zero_width.reason to be "bad_path"
    set left_mark to SimFdTable.table_open(t, bytes_text([47, 97, 226, 128, 142, 98]), O_RDONLY)
    expect left_mark.ok to be no
    expect left_mark.reason to be "bad_path"
    set bidi to SimFdTable.table_open(t, bytes_text([47, 97, 226, 128, 174, 98]), O_RDONLY)
    expect bidi.ok to be no
    expect bidi.reason to be "bad_path"
    set bom to SimFdTable.table_open(t, bytes_text([47, 97, 239, 187, 191, 98]), O_RDONLY)
    expect bom.ok to be no
    expect bom.reason to be "bad_path"
    set nel to SimFdTable.table_open(t, bytes_text([47, 97, 194, 133, 98]), O_RDONLY)
    expect nel.ok to be no
    expect nel.reason to be "bad_path"
    set unicode_fits to "/"
    set i to 0
    while i < 127
        set unicode_fits to unicode_fits + "é"
        set i to i + 1
    end
    set fits to SimFdTable.table_open(t, unicode_fits, O_RDONLY + O_CREAT)
    expect fits.ok to be yes
    set unicode_long to unicode_fits + "é"
    set too_long_bytes to SimFdTable.table_open(t, unicode_long, O_RDONLY + O_CREAT)
    expect too_long_bytes.ok to be no
    expect too_long_bytes.reason to be "bad_path"
    expect too_long_bytes.errno to be EINVAL
    set nfd_cafe to SimFdTable.table_open(t, bytes_text([47, 99, 97, 102, 101, 204, 129]), O_RDONLY + O_CREAT)
    expect nfd_cafe.ok to be no
    expect nfd_cafe.reason to be "bad_path"
    expect nfd_cafe.errno to be EINVAL
    set nfc_cafe to SimFdTable.table_open(t, bytes_text([47, 99, 97, 102, 195, 169]), O_RDONLY + O_CREAT)
    expect nfc_cafe.ok to be yes
    set nfd_again to SimFdTable.table_open(nfc_cafe.table, bytes_text([47, 99, 97, 102, 101, 204, 129]), O_RDONLY + O_CREAT)
    expect nfd_again.ok to be no
    expect nfd_again.reason to be "bad_path"
    expect length(nfd_again.table.files) to be 1
    set hangul_nfd to SimFdTable.table_open(nfd_again.table, bytes_text([47, 225, 132, 128, 225, 133, 161, 225, 134, 171]), O_RDONLY + O_CREAT)
    expect hangul_nfd.ok to be no
    expect hangul_nfd.reason to be "bad_path"
    set hangul_nfc to SimFdTable.table_open(hangul_nfd.table, bytes_text([47, 234, 176, 128]), O_RDONLY + O_CREAT)
    expect hangul_nfc.ok to be yes
    set angstrom to SimFdTable.table_open(hangul_nfc.table, bytes_text([47, 226, 132, 171]), O_RDONLY + O_CREAT)
    expect angstrom.ok to be no
    expect angstrom.reason to be "bad_path"
    set egyptian_control to SimFdTable.table_open(angstrom.table, bytes_text([47, 240, 147, 144, 176]), O_RDONLY)
    expect egyptian_control.ok to be no
    expect egyptian_control.reason to be "bad_path"
    set special_control to SimFdTable.table_open(egyptian_control.table, bytes_text([47, 239, 191, 176]), O_RDONLY)
    expect special_control.ok to be no
    expect special_control.reason to be "bad_path"
    set root to SimFdTable.table_open(special_control.table, "/", O_RDONLY + O_CREAT)
    expect root.ok to be no
    expect root.reason to be "bad_path"
    expect root.errno to be EINVAL
    set plain to SimFdTable.table_open(root.table, "/a/b", O_RDONLY + O_CREAT)
    expect plain.ok to be yes
    set unicode to SimFdTable.table_open(plain.table, "/héllo", O_RDONLY + O_CREAT)
    expect unicode.ok to be yes
    set triple to SimFdTable.table_open(unicode.table, "/a/.../b", O_RDONLY + O_CREAT)
    expect triple.ok to be yes
end

test "fd-table-dup: paths reject surrogate and noncharacter code points"
    import SimFdTable
    import SimFdTableTestHooks
    set low_surrogate to SimFdTable.utf8_next([237, 160, 128], 0)
    expect low_surrogate.cp to be -1
    set high_surrogate to SimFdTable.utf8_next([237, 191, 191], 0)
    expect high_surrogate.cp to be -1
    expect SimFdTable.unicode_forbidden(55296) to be yes
    expect SimFdTable.unicode_forbidden(57343) to be yes
    expect SimFdTable.unicode_forbidden(64976) to be yes
    expect SimFdTable.unicode_forbidden(65007) to be yes
    expect SimFdTable.unicode_forbidden(65534) to be yes
    expect SimFdTable.unicode_forbidden(65535) to be yes
    expect SimFdTable.unicode_forbidden(131070) to be yes
    expect SimFdTable.unicode_forbidden(55295) to be no
    expect SimFdTable.unicode_forbidden(57344) to be no
    expect SimFdTable.unicode_forbidden(64975) to be no
    expect SimFdTable.unicode_forbidden(65008) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 237, 160, 128, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 237, 191, 191, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 183, 144, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 183, 175, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 191, 190, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 191, 191, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 240, 159, 191, 190, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 237, 159, 191, 98]) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 238, 128, 128, 98]) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 183, 143, 98]) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 183, 176, 98]) to be no
    set t to SimFdTable.table_new(8)
    set before_surrogates to SimFdTable.table_open(t, bytes_text([47, 97, 237, 159, 191, 98]), O_RDONLY + O_CREAT)
    expect before_surrogates.ok to be yes
    set after_surrogates to SimFdTable.table_open(before_surrogates.table, bytes_text([47, 97, 238, 128, 128, 98]), O_RDONLY + O_CREAT)
    expect after_surrogates.ok to be yes
    set before_nonchar to SimFdTable.table_open(after_surrogates.table, bytes_text([47, 97, 239, 183, 143, 98]), O_RDONLY + O_CREAT)
    expect before_nonchar.ok to be yes
    set after_nonchar to SimFdTable.table_open(before_nonchar.table, bytes_text([47, 97, 239, 183, 176, 98]), O_RDONLY + O_CREAT)
    expect after_nonchar.ok to be yes
end

test "fd-table-dup: closing the last descriptor reclaims the open file description for reuse"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, a.fd)
    set t to d.table
    expect SimFdTable.table_refs(t, 0) to be 2
    set c1 to SimFdTable.table_close(t, 0)
    expect c1.ok to be yes
    expect c1.refs to be 1
    expect SimFdTable.table_ofd_count(c1.table) to be 1
    set c2 to SimFdTable.table_close(c1.table, 1)
    expect c2.ok to be yes
    expect c2.refs to be 0
    expect SimFdTable.table_ofd_count(c2.table) to be 0
    expect SimFdTable.table_open_count(c2.table) to be 0
    expect length(c2.table.free_ofd_ids) to be 1
    set gone to SimFdTable.ofd_get(c2.table, a.ofd_id)
    expect gone.ok to be no
    expect gone.reason to be "closed"
    set reopened to SimFdTable.table_open(c2.table, "/b", O_RDWR + O_CREAT)
    expect reopened.ok to be yes
    expect reopened.fd to be 0
    expect reopened.ofd_id to be a.ofd_id
    expect reopened.entry.path to be "/b"
    expect length(reopened.table.free_ofd_ids) to be 0
    expect SimFdTable.table_ofd_count(reopened.table) to be 1
end

test "fd-table-dup: close failures leave reference accounting and slots unchanged"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, a.fd)
    set t to d.table
    expect SimFdTable.table_refs(t, 0) to be 2
    set bad to SimFdTable.table_close(t, 99)
    expect bad.ok to be no
    expect bad.reason to be "bad_fd"
    expect bad.errno to be EBADF
    expect SimFdTable.table_refs(bad.table, 0) to be 2
    expect SimFdTable.table_open_count(bad.table) to be 2
    set bad_neg to SimFdTable.table_close(t, 0 - 1)
    expect bad_neg.ok to be no
    expect SimFdTable.table_refs(bad_neg.table, 0) to be 2
    set c1 to SimFdTable.table_close(t, 1)
    expect c1.ok to be yes
    expect c1.refs to be 1
    expect SimFdTable.table_open_count(c1.table) to be 1
    set double to SimFdTable.table_close(c1.table, 1)
    expect double.ok to be no
    expect double.reason to be "bad_fd"
    expect SimFdTable.table_refs(double.table, 0) to be 1
    set c2 to SimFdTable.table_close(c1.table, 0)
    expect c2.ok to be yes
    expect c2.refs to be 0
    expect SimFdTable.table_open_count(c2.table) to be 0
    expect SimFdTable.table_ofd_count(c2.table) to be 0
    expect SimFdTable.ofd_get(c2.table, a.ofd_id).reason to be "closed"
end

test "fd-table-dup: closed descriptions are recycled without unbounded table growth"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(2)
    set i to 0
    while i < 16
        set o to SimFdTable.table_open(t, "/cycle", O_RDWR + O_CREAT)
        expect o.ok to be yes
        expect o.fd to be 0
        expect o.ofd_id to be 0
        set t to o.table
        expect length(t.ofds) <= 2 to be yes
        expect SimFdTable.table_open_count(t) to be 1
        expect SimFdTable.table_ofd_count(t) to be 1
        set c to SimFdTable.table_close(t, o.fd)
        expect c.ok to be yes
        expect c.refs to be 0
        set t to c.table
        expect SimFdTable.table_open_count(t) to be 0
        expect SimFdTable.table_ofd_count(t) to be 0
        expect length(t.ofds) <= 1 to be yes
        expect length(t.free_ofd_ids) to be 1
        set i to i + 1
    end
    set gone to SimFdTable.ofd_get(t, 0)
    expect gone.ok to be no
    expect gone.reason to be "closed"
    set bad_id to SimFdTable.ofd_get(t, 99)
    expect bad_id.ok to be no
    expect bad_id.reason to be "bad_ofd"
end

test "fd-table-dup: dup2 and dup3 failures over an occupied target leave the old target intact"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set fault2 to SimFdTableTestHooks.table_fault_inject(t, "fault_install_old_dec")
    expect fault2.ok to be no
    expect fault2.reason to be "bad_fault"
    set inject2 to SimFdTableTestHooks.table_fault_inject(t, "install_old_dec")
    set d2 to SimFdTable.table_dup2(inject2.table, a.fd, b.fd)
    expect d2.ok to be no
    expect d2.reason to be "fault_install_old_dec"
    expect d2.errno to be EIO
    expect d2.table.slots[b.fd].ofd to be b.ofd_id
    expect SimFdTable.table_refs(d2.table, a.fd) to be 1
    expect SimFdTable.table_refs(d2.table, b.fd) to be 1
    expect SimFdTable.table_get(d2.table, b.fd).entry.path to be "/b"
    expect SimFdTable.table_get(d2.table, b.fd).reason to be "ok"
    expect d2.table.dup2_count to be 0
    expect length(d2.table.free_ofd_ids) to be 0
    set inject3 to SimFdTableTestHooks.table_fault_inject(d2.table, "install_old_dec")
    set d3 to SimFdTable.table_dup3(inject3.table, a.fd, b.fd, O_CLOEXEC)
    expect d3.ok to be no
    expect d3.reason to be "fault_install_old_dec"
    expect d3.errno to be EIO
    expect d3.table.slots[b.fd].ofd to be b.ofd_id
    expect SimFdTable.table_refs(d3.table, a.fd) to be 1
    expect SimFdTable.table_refs(d3.table, b.fd) to be 1
    expect SimFdTable.table_get(d3.table, b.fd).entry.path to be "/b"
    expect d3.table.dup3_count to be 0
    expect length(d3.table.free_ofd_ids) to be 0
    set bad_target to SimFdTable.table_dup2(d3.table, a.fd, 99)
    expect bad_target.ok to be no
    expect bad_target.reason to be "bad_fd"
    expect bad_target.errno to be EBADF
    expect bad_target.table.slots[b.fd].ofd to be b.ofd_id
end

test "fd-table-dup: descriptor and ofd reuse never overwrites live descriptions"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, a.fd)
    set t to d.table
    set c to SimFdTable.table_close(t, 0)
    expect c.ok to be yes
    expect c.refs to be 1
    set t to c.table
    expect length(t.free_ofd_ids) to be 0
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    expect b.ok to be yes
    expect b.fd to be 0
    expect b.ofd_id is not a.ofd_id to be yes
    expect b.ofd_id to be 1
    expect SimFdTable.table_get(b.table, 0).entry.path to be "/b"
    expect SimFdTable.table_get(b.table, 1).entry.path to be "/a"
    expect b.table.ofds[a.ofd_id].open to be yes
    expect b.table.ofds[a.ofd_id].path to be "/a"
    expect b.table.ofds[a.ofd_id].refs to be 1
    expect length(b.table.ofds) to be 2
    set c2 to SimFdTable.table_close(b.table, 0)
    expect c2.ok to be yes
    expect c2.refs to be 0
    expect SimFdTable.table_get(c2.table, 1).entry.path to be "/a"
    set c3 to SimFdTable.table_close(c2.table, 1)
    expect c3.refs to be 0
    expect SimFdTable.table_ofd_count(c3.table) to be 0
    set reuse to SimFdTable.table_open(c3.table, "/c", O_RDWR + O_CREAT)
    expect reuse.ok to be yes
    expect reuse.fd to be 0
    expect reuse.entry.path to be "/c"
    expect SimFdTable.table_open_count(reuse.table) to be 1
    expect SimFdTable.table_ofd_count(reuse.table) to be 1
end

test "fd-table-dup: oversized finite numeric arguments are rejected without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set bad_read to SimFdTable.table_read(t, 0, 1e308)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_length"
    expect bad_read.errno to be EINVAL
    expect SimFdTable.table_offset(bad_read.table, 0) to be 0
    set bad_write to SimFdTable.table_write(t, 0, 1e308)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_length"
    expect bad_write.errno to be EINVAL
    expect SimFdTable.table_offset(bad_write.table, 0) to be 0
    set bad_offset to SimFdTable.table_set_offset(t, 0, 1e308)
    expect bad_offset.ok to be no
    expect bad_offset.reason to be "bad_offset"
    expect bad_offset.errno to be EINVAL
    set bad_seek to SimFdTable.table_lseek(t, 0, 1e308, SEEK_SET)
    expect bad_seek.ok to be no
    expect bad_seek.reason to be "bad_offset"
    expect bad_seek.errno to be EINVAL
    set bad_size to SimFdTable.table_open_sized(t, "/b", O_RDWR + O_CREAT, 1e308)
    expect bad_size.ok to be no
    expect bad_size.reason to be "bad_size"
    expect bad_size.errno to be EINVAL
    set bad_kind_size to SimFdTable.table_open_kind(t, "/b", O_RDWR, "file", 1e308)
    expect bad_kind_size.ok to be no
    expect bad_kind_size.reason to be "bad_size"
    expect bad_kind_size.errno to be EINVAL
    set bad_min to SimFdTable.table_dup_min(t, 0, 1e308)
    expect bad_min.ok to be no
    expect bad_min.reason to be "bad_min_fd"
    expect bad_min.errno to be EINVAL
    set bad_get to SimFdTable.table_get(t, 1e308)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    set bad_dup2 to SimFdTable.table_dup2(t, 0, 1e308)
    expect bad_dup2.ok to be no
    expect bad_dup2.reason to be "bad_fd"
    expect bad_dup2.errno to be EBADF
    set bad_dup3 to SimFdTable.table_dup3(t, 0, 1e308, 0)
    expect bad_dup3.ok to be no
    expect bad_dup3.reason to be "bad_fd"
    expect bad_dup3.errno to be EBADF
    expect SimFdTable.table_open_count(bad_dup3.table) to be 1
    expect SimFdTable.table_offset(bad_dup3.table, 0) to be 0
    expect SimFdTable.table_refs(bad_dup3.table, 0) to be 1
end

test "fd-table-dup: descriptor helpers reject fractional, textual, nil, and oversized ids"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set frac to SimFdTable.table_dup_min(t, 0.5, 0)
    expect frac.ok to be no
    expect frac.reason to be "bad_fd"
    expect frac.errno to be EBADF
    set nil_id to SimFdTable.table_dup_min(t, nothing, 0)
    expect nil_id.ok to be no
    expect nil_id.reason to be "bad_fd"
    expect nil_id.errno to be EBADF
    set text_id to SimFdTable.table_dup_min(t, "0", 0)
    expect text_id.ok to be no
    expect text_id.reason to be "bad_fd"
    expect text_id.errno to be EBADF
    set huge_id to SimFdTable.table_dup_min(t, 1e308, 0)
    expect huge_id.ok to be no
    expect huge_id.reason to be "bad_fd"
    expect huge_id.errno to be EBADF
    set neg_id to SimFdTable.table_dup_min(t, 0 - 1, 0)
    expect neg_id.ok to be no
    expect neg_id.reason to be "bad_fd"
    expect neg_id.errno to be EBADF
    set bad_get to SimFdTable.table_get(t, nothing)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    set bad_dup2 to SimFdTable.table_dup2(t, 0, "1")
    expect bad_dup2.ok to be no
    expect bad_dup2.reason to be "bad_fd"
    expect bad_dup2.errno to be EBADF
    set bad_ofd to SimFdTable.ofd_get(t, 1e308)
    expect bad_ofd.ok to be no
    expect bad_ofd.reason to be "bad_ofd"
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_refs(t, 0) to be 1
end

test "fd-table-dup: kind metadata must be bounded safe allowlisted text"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set bads to [nothing, "", 7, ["file"], "file\npipe", "/etc/passwd", "bogus"]
    for each bad in bads
        set res to SimFdTable.table_open_kind(t, "/a", O_RDWR, bad, 0)
        expect res.ok to be no
        expect res.reason to be "bad_kind"
        expect res.errno to be EINVAL
        expect res.fd to be 0 - 1
        expect length(res.table.ofds) to be 0
        expect SimFdTable.table_open_count(res.table) to be 0
    end
    set long_kind to "x"
    set i to 0
    while i < 100
        set long_kind to long_kind + "x"
        set i to i + 1
    end
    set huge_kind to SimFdTable.table_open_kind(t, "/a", O_RDWR, long_kind, 0)
    expect huge_kind.ok to be no
    expect huge_kind.reason to be "bad_kind"
    expect huge_kind.errno to be EINVAL
    set file_kind to SimFdTable.table_open_kind(t, "/a", O_RDWR + O_CREAT, "file", 0)
    expect file_kind.ok to be yes
    expect file_kind.entry.kind to be "file"
    set pipe_kind to SimFdTable.table_open_kind(file_kind.table, "/b", O_RDWR, "pipe", 0)
    expect pipe_kind.ok to be yes
    expect pipe_kind.entry.kind to be "pipe"
    expect SimFdTable.table_get(pipe_kind.table, pipe_kind.fd).entry.kind to be "pipe"
end

test "fd-table-dup: paths reject newly covered default-ignorable code points"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.unicode_forbidden(847) to be yes
    expect SimFdTable.unicode_forbidden(4447) to be yes
    expect SimFdTable.unicode_forbidden(4448) to be yes
    expect SimFdTable.unicode_forbidden(6068) to be yes
    expect SimFdTable.unicode_forbidden(6069) to be yes
    expect SimFdTable.unicode_forbidden(6155) to be yes
    expect SimFdTable.unicode_forbidden(6156) to be yes
    expect SimFdTable.unicode_forbidden(6157) to be yes
    expect SimFdTable.unicode_forbidden(6158) to be yes
    expect SimFdTable.unicode_forbidden(6159) to be yes
    expect SimFdTable.unicode_forbidden(6160) to be no
    expect SimFdTable.unicode_forbidden(8288) to be yes
    expect SimFdTable.unicode_forbidden(8292) to be yes
    expect SimFdTable.unicode_forbidden(8293) to be yes
    expect SimFdTable.unicode_forbidden(8303) to be yes
    expect SimFdTable.unicode_forbidden(8304) to be no
    expect SimFdTable.unicode_forbidden(113664) to be no
    expect SimFdTable.unicode_forbidden(113823) to be no
    expect SimFdTable.unicode_forbidden(113824) to be yes
    expect SimFdTable.unicode_forbidden(113825) to be yes
    expect SimFdTable.unicode_forbidden(113826) to be yes
    expect SimFdTable.unicode_forbidden(113827) to be yes
    expect SimFdTable.unicode_forbidden(113828) to be no
    expect SimFdTable.unicode_forbidden(1114109) to be no
    expect SimFdTable.unicode_forbidden(1114111) to be yes
    expect SimFdTable.unicode_forbidden(1114112) to be yes
    expect SimFdTable.unicode_forbidden(2000000) to be yes
    expect SimFdTable.unicode_forbidden(MAX_BYTES) to be yes
    expect SimFdTable.unicode_forbidden(12644) to be yes
    expect SimFdTable.unicode_forbidden(65024) to be yes
    expect SimFdTable.unicode_forbidden(65039) to be yes
    expect SimFdTable.unicode_forbidden(65440) to be yes
    expect SimFdTable.unicode_forbidden(917506) to be yes
    expect SimFdTable.unicode_forbidden(917535) to be yes
    expect SimFdTable.unicode_forbidden(917760) to be yes
    expect SimFdTable.unicode_forbidden(917999) to be yes
    expect SimFdTable.unicode_forbidden(65023) to be no
    expect SimFdTable.unicode_forbidden(65040) to be no
    expect SimFdTable.unicode_forbidden(69821) to be yes
    expect SimFdTable.unicode_forbidden(69837) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 240, 145, 130, 189, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 240, 145, 131, 141, 98]) to be yes
    expect SimFdTable.unicode_forbidden(917504) to be yes
    expect SimFdTable.unicode_forbidden(917632) to be yes
    expect SimFdTable.unicode_forbidden(917759) to be yes
    expect SimFdTable.unicode_forbidden(918000) to be yes
    expect SimFdTable.unicode_forbidden(918527) to be yes
    expect SimFdTable.unicode_forbidden(921599) to be yes
    expect SimFdTable.unicode_forbidden(921600) to be no
    expect SimFdTable.unicode_forbidden(78895) to be no
    expect SimFdTable.unicode_forbidden(78896) to be yes
    expect SimFdTable.unicode_forbidden(78927) to be yes
    expect SimFdTable.unicode_forbidden(78943) to be yes
    expect SimFdTable.unicode_forbidden(78944) to be no
    expect SimFdTable.unicode_forbidden(65519) to be no
    expect SimFdTable.unicode_forbidden(65520) to be yes
    expect SimFdTable.unicode_forbidden(65528) to be yes
    expect SimFdTable.unicode_forbidden(65529) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 240, 147, 144, 176, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 240, 147, 145, 159, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 191, 176, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 191, 184, 98]) to be yes
    expect SimFdTable.path_is_nfc(bytes_from_text("/café")) to be yes
    expect SimFdTable.path_is_nfc([47, 99, 97, 102, 101, 204, 129]) to be no
    expect SimFdTable.path_is_nfc([47, 225, 132, 128, 225, 133, 161, 225, 134, 171]) to be no
    expect SimFdTable.unicode_combining(769) to be yes
    expect SimFdTable.unicode_combining(233) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 184, 128, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 184, 143, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 205, 143, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 225, 160, 141, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 225, 133, 159, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 227, 133, 164, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 239, 190, 160, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 243, 160, 128, 130, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 243, 160, 132, 128, 98]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 243, 160, 135, 175, 98]) to be yes
    set t to SimFdTable.table_new(8)
    set variation to SimFdTable.table_open(t, bytes_text([47, 97, 239, 184, 128, 98]), O_RDONLY)
    expect variation.ok to be no
    expect variation.reason to be "bad_path"
    expect variation.errno to be EINVAL
    set tag to SimFdTable.table_open(t, bytes_text([47, 97, 243, 160, 128, 130, 98]), O_RDONLY)
    expect tag.ok to be no
    expect tag.reason to be "bad_path"
    expect tag.errno to be EINVAL
    set filler to SimFdTable.table_open(t, bytes_text([47, 97, 227, 133, 164, 98]), O_RDONLY)
    expect filler.ok to be no
    expect filler.reason to be "bad_path"
    expect filler.errno to be EINVAL
    expect SimFdTable.path_has_forbidden_unicode([47, 104, 195, 169, 108, 108, 111]) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 243, 160, 128, 128]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 243, 160, 130, 128]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 243, 160, 131, 191]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 243, 160, 135, 176]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 243, 160, 191, 191]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 243, 161, 128, 128]) to be no
end

test "fd-table-dup: paths enforce true NFC normalization and combining classes"
    import SimFdTable
    import SimFdTableTestHooks
    // Full combining-class coverage includes astral marks and leaves standalone Hangul Jamo alone.
    expect SimFdTable.unicode_combining(769) to be yes
    expect SimFdTable.unicode_combining(119141) to be yes
    expect SimFdTable.unicode_combining(125252) to be yes
    expect SimFdTable.unicode_combining(4352) to be no
    expect SimFdTable.unicode_combining(4449) to be no
    expect SimFdTable.unicode_combining(4520) to be no
    expect SimFdTable.path_is_nfc(bytes_from_text("/café")) to be yes
    // NFD decompositions normalize to a different sequence and are rejected.
    expect SimFdTable.path_is_nfc([47, 99, 97, 102, 101, 204, 129]) to be no
    // Standalone astral combining marks that have no composition are already NFC.
    expect SimFdTable.path_is_nfc([47, 97, 240, 157, 133, 165, 98]) to be yes
    expect SimFdTable.path_is_nfc([47, 97, 240, 158, 165, 132, 98]) to be yes
    // Valid NFC filenames may contain combining marks from scripts with no canonical composition.
    expect SimFdTable.path_is_nfc([47, 224, 164, 149, 224, 165, 141, 98]) to be yes
    expect SimFdTable.path_is_nfc([47, 216, 168, 216, 177, 216, 168, 216, 167, 216, 161, 98]) to be yes
    // Standalone Hangul Jamo and precomposed syllables are valid NFC.
    expect SimFdTable.path_is_nfc([47, 225, 132, 128]) to be yes
    expect SimFdTable.path_is_nfc([47, 225, 133, 161]) to be yes
    expect SimFdTable.path_is_nfc([47, 225, 134, 168]) to be yes
    expect SimFdTable.path_is_nfc([47, 234, 176, 128]) to be yes
    // Hangul composition sequences L+V and LV+T are non-NFC.
    expect SimFdTable.path_is_nfc([47, 225, 132, 128, 225, 133, 161]) to be no
    expect SimFdTable.path_is_nfc([47, 225, 132, 128, 225, 133, 161, 225, 134, 168]) to be no
    expect SimFdTable.path_is_nfc([47, 234, 176, 128, 225, 134, 168]) to be no
    // Singleton canonical decompositions and composition exclusions are non-NFC.
    expect SimFdTable.path_is_nfc([47, 225, 189, 177]) to be no
    expect SimFdTable.path_is_nfc([47, 239, 164, 128]) to be no
    expect SimFdTable.path_is_nfc([47, 226, 132, 171]) to be no
    set t to SimFdTable.table_new(8)
    set astral_mark to SimFdTable.table_open(t, bytes_text([47, 97, 240, 157, 133, 165, 98]), O_RDONLY + O_CREAT)
    expect astral_mark.ok to be yes
    set standalone_jamo to SimFdTable.table_open(astral_mark.table, bytes_text([47, 225, 132, 128]), O_RDONLY + O_CREAT)
    expect standalone_jamo.ok to be yes
    set indic_name to SimFdTable.table_open(standalone_jamo.table, bytes_text([47, 224, 164, 149, 224, 165, 141, 98]), O_RDONLY + O_CREAT)
    expect indic_name.ok to be yes
    set arabic_name to SimFdTable.table_open(indic_name.table, bytes_text([47, 216, 168, 216, 177, 216, 168, 216, 167, 216, 161, 98]), O_RDONLY + O_CREAT)
    expect arabic_name.ok to be yes
    set composed_jamo to SimFdTable.table_open(arabic_name.table, bytes_text([47, 225, 132, 128, 225, 133, 161]), O_RDONLY + O_CREAT)
    expect composed_jamo.ok to be no
    expect composed_jamo.reason to be "bad_path"
    expect composed_jamo.errno to be EINVAL
    set singleton to SimFdTable.table_open(arabic_name.table, bytes_text([47, 225, 189, 177]), O_RDONLY + O_CREAT)
    expect singleton.ok to be no
    expect singleton.reason to be "bad_path"
    expect singleton.errno to be EINVAL
    set compatibility_ideograph to SimFdTable.table_open(arabic_name.table, bytes_text([47, 239, 164, 128]), O_RDONLY + O_CREAT)
    expect compatibility_ideograph.ok to be no
    expect compatibility_ideograph.reason to be "bad_path"
    expect compatibility_ideograph.errno to be EINVAL
end

test "fd-table-dup: free-list reuse skips live shared descriptions across close and open"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, a.fd)
    set t to d.table
    set c to SimFdTable.table_close(t, a.fd)
    expect c.ok to be yes
    expect c.refs to be 1
    set t to c.table
    expect SimFdTable.table_ofd_count(t) to be 1
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    expect b.ok to be yes
    expect b.ofd_id is not a.ofd_id to be yes
    expect b.table.ofds[a.ofd_id].open to be yes
    expect b.table.ofds[a.ofd_id].path to be "/a"
    expect b.table.ofds[a.ofd_id].refs to be 1
    expect b.table.ofds[b.ofd_id].path to be "/b"
    expect SimFdTable.table_get(b.table, d.fd).entry.path to be "/a"
    expect SimFdTable.table_get(b.table, b.fd).entry.path to be "/b"
    expect length(b.table.free_ofd_ids) to be 0
    set clear to SimFdTable.table_close(b.table, d.fd)
    expect clear.ok to be yes
    expect clear.refs to be 0
    expect SimFdTable.table_ofd_count(clear.table) to be 1
    expect SimFdTable.table_get(clear.table, b.fd).entry.path to be "/b"
    set reuse to SimFdTable.table_open(clear.table, "/c", O_RDWR + O_CREAT)
    expect reuse.ok to be yes
    expect reuse.ofd_id to be a.ofd_id
    expect reuse.table.ofds[reuse.ofd_id].path to be "/c"
    expect SimFdTable.table_get(reuse.table, b.fd).entry.path to be "/b"
end

test "fd-table-dup: repeated dup and close cycles keep free-list ids unique and bounded"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set i to 0
    while i < 8
        set a to SimFdTable.table_open(t, "/pinned", O_RDWR + O_CREAT)
        expect a.ok to be yes
        expect a.fd to be 0
        expect a.ofd_id to be 0
        set t to a.table
        set d to SimFdTable.table_dup(t, a.fd)
        expect d.ok to be yes
        expect d.fd to be 1
        set t to d.table
        set c1 to SimFdTable.table_close(t, 0)
        expect c1.ok to be yes
        expect c1.refs to be 1
        expect SimFdTable.table_ofd_count(c1.table) to be 1
        set c2 to SimFdTable.table_close(c1.table, 1)
        expect c2.ok to be yes
        expect c2.refs to be 0
        set t to c2.table
        expect SimFdTable.table_open_count(t) to be 0
        expect SimFdTable.table_ofd_count(t) to be 0
        expect length(t.free_ofd_ids) to be 1
        expect length(t.ofds) to be 1
        set i to i + 1
    end
    set fresh to SimFdTable.table_open(t, "/fresh", O_RDWR + O_CREAT)
    expect fresh.ok to be yes
    expect fresh.ofd_id to be 0
    expect fresh.entry.path to be "/fresh"
    expect length(fresh.table.free_ofd_ids) to be 0
    expect length(fresh.table.ofds) to be 1
end

test "fd-table-dup: audit counters saturate at MAX_BYTES"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.counter_inc(MAX_BYTES) to be MAX_BYTES
    expect SimFdTable.counter_add(MAX_BYTES, 1) to be MAX_BYTES
    expect SimFdTable.counter_add(MAX_BYTES - 5, 10) to be MAX_BYTES
    expect SimFdTable.counter_add(0, MAX_BYTES) to be MAX_BYTES
    expect SimFdTable.counter_add(5, 0 - 10) to be 0
    expect SimFdTable.counter_inc(1) to be 2
end

test "fd-table-dup: table audit counters reject overflow atomically"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 8)
    expect a.ok to be yes
    set t to a.table
    set base_gen to SimFdTable.table_generation(t)

    set t.dup_count to MAX_BYTES
    set bad_dup to SimFdTable.table_dup(t, a.fd)
    expect bad_dup.ok to be no
    expect bad_dup.reason to be "counter_overflow"
    expect bad_dup.errno to be EINVAL
    expect bad_dup.table.dup_count to be MAX_BYTES
    expect bad_dup.table.slots[1] to be nothing
    expect SimFdTable.table_refs(bad_dup.table, a.fd) to be 1
    expect SimFdTable.table_open_count(bad_dup.table) to be 1
    expect SimFdTable.table_generation(bad_dup.table) to be base_gen
    set t to a.table

    set t.dup2_count to MAX_BYTES
    set bad_dup2 to SimFdTable.table_dup2(t, a.fd, 2)
    expect bad_dup2.ok to be no
    expect bad_dup2.reason to be "counter_overflow"
    expect bad_dup2.errno to be EINVAL
    expect bad_dup2.table.dup2_count to be MAX_BYTES
    expect bad_dup2.table.slots[2] to be nothing
    expect SimFdTable.table_refs(bad_dup2.table, a.fd) to be 1
    expect SimFdTable.table_generation(bad_dup2.table) to be base_gen
    set t to a.table

    set t.dup3_count to MAX_BYTES
    set bad_dup3 to SimFdTable.table_dup3(t, a.fd, 2, O_CLOEXEC)
    expect bad_dup3.ok to be no
    expect bad_dup3.reason to be "counter_overflow"
    expect bad_dup3.errno to be EINVAL
    expect bad_dup3.table.dup3_count to be MAX_BYTES
    expect bad_dup3.table.slots[2] to be nothing
    expect SimFdTable.table_generation(bad_dup3.table) to be base_gen
    set t to a.table

    set t.close_count to MAX_BYTES
    set bad_close to SimFdTable.table_close(t, a.fd)
    expect bad_close.ok to be no
    expect bad_close.reason to be "counter_overflow"
    expect bad_close.errno to be EINVAL
    expect bad_close.table.close_count to be MAX_BYTES
    expect bad_close.table.slots[a.fd] is not nothing to be yes
    expect SimFdTable.table_open_count(bad_close.table) to be 1
    expect SimFdTable.table_generation(bad_close.table) to be base_gen
    set t to a.table

    set t.read_bytes to MAX_BYTES
    set bad_read to SimFdTable.table_read(t, a.fd, 1)
    expect bad_read.ok to be no
    expect bad_read.reason to be "counter_overflow"
    expect bad_read.errno to be EINVAL
    expect bad_read.table.read_bytes to be MAX_BYTES
    expect bad_read.table.ofds[a.ofd_id].reads to be 0
    expect SimFdTable.table_offset(bad_read.table, a.fd) to be 0
    expect SimFdTable.table_generation(bad_read.table) to be base_gen
    set t to a.table

    set t.write_bytes to MAX_BYTES
    set bad_write to SimFdTable.table_write(t, a.fd, 1)
    expect bad_write.ok to be no
    expect bad_write.reason to be "counter_overflow"
    expect bad_write.errno to be EINVAL
    expect bad_write.table.write_bytes to be MAX_BYTES
    expect bad_write.table.ofds[a.ofd_id].writes to be 0
    expect SimFdTable.table_offset(bad_write.table, a.fd) to be 0
    expect bad_write.table.files[0].size to be 8
    expect SimFdTable.table_generation(bad_write.table) to be base_gen
    set t to a.table

    set raw_reads to SimFdTable.ofd_view(a.table.ofds[a.ofd_id])
    set raw_reads.reads to MAX_BYTES
    set t_reads to a.table
    set t_reads.ofds to SimFdTable.list_set(t_reads.ofds, a.ofd_id, raw_reads)
    set bad_ofd_read to SimFdTable.table_read(t_reads, a.fd, 0)
    expect bad_ofd_read.ok to be no
    expect bad_ofd_read.reason to be "counter_overflow"
    expect bad_ofd_read.errno to be EINVAL
    expect bad_ofd_read.table.ofds[a.ofd_id].offset to be 0
    expect bad_ofd_read.table.ofds[a.ofd_id].reads to be MAX_BYTES
    expect bad_ofd_read.table.read_bytes to be 0

    set raw_writes to SimFdTable.ofd_view(a.table.ofds[a.ofd_id])
    set raw_writes.writes to MAX_BYTES
    set t_writes to a.table
    set t_writes.ofds to SimFdTable.list_set(t_writes.ofds, a.ofd_id, raw_writes)
    set bad_ofd_write to SimFdTable.table_write(t_writes, a.fd, 0)
    expect bad_ofd_write.ok to be no
    expect bad_ofd_write.reason to be "counter_overflow"
    expect bad_ofd_write.errno to be EINVAL
    expect bad_ofd_write.table.ofds[a.ofd_id].offset to be 0
    expect bad_ofd_write.table.ofds[a.ofd_id].writes to be MAX_BYTES
    expect bad_ofd_write.table.write_bytes to be 0

    set raw_seeks to SimFdTable.ofd_view(a.table.ofds[a.ofd_id])
    set raw_seeks.seeks to MAX_BYTES
    set t_seeks to a.table
    set t_seeks.ofds to SimFdTable.list_set(t_seeks.ofds, a.ofd_id, raw_seeks)
    set bad_lseek to SimFdTable.table_lseek(t_seeks, a.fd, 2, SEEK_SET)
    expect bad_lseek.ok to be no
    expect bad_lseek.reason to be "counter_overflow"
    expect bad_lseek.errno to be EINVAL
    expect bad_lseek.table.ofds[a.ofd_id].offset to be 0
    expect bad_lseek.table.ofds[a.ofd_id].seeks to be MAX_BYTES
    set bad_setoff to SimFdTable.table_set_offset(t_seeks, a.fd, 3)
    expect bad_setoff.ok to be no
    expect bad_setoff.reason to be "counter_overflow"
    expect bad_setoff.errno to be EINVAL
    expect bad_setoff.table.ofds[a.ofd_id].offset to be 0
    expect bad_setoff.table.ofds[a.ofd_id].seeks to be MAX_BYTES

    set adv_table to SimFdTable.table_open_sized(SimFdTable.table_new(4), "/adv", O_RDWR + O_CREAT, 4)
    set adv_base to adv_table.table
    set adv_base.read_bytes to MAX_BYTES
    set adv_gen to SimFdTable.table_generation(adv_base)
    set bad_adv to SimFdTable.table_advance_read(adv_base, adv_table.fd, 1)
    expect bad_adv.ok to be no
    expect bad_adv.reason to be "counter_overflow"
    expect bad_adv.errno to be EINVAL
    expect bad_adv.table.read_bytes to be MAX_BYTES
    expect bad_adv.table.ofds[adv_table.ofd_id].reads to be 0
    expect bad_adv.table.ofds[adv_table.ofd_id].offset to be 0
    expect SimFdTable.table_generation(bad_adv.table) to be adv_gen

    set sweept to SimFdTable.table_new(4)
    set sx to SimFdTable.table_open(sweept, "/sx", O_RDWR + O_CREAT + O_CLOEXEC)
    set sweept to sx.table
    set sy to SimFdTable.table_open(sweept, "/sy", O_RDWR + O_CREAT + O_CLOEXEC)
    set sweept to sy.table
    set sweept.close_count to MAX_BYTES - 1
    set sweep_gen to SimFdTable.table_generation(sweept)
    set bad_sweep to SimFdTable.table_sweep_cloexec(sweept)
    expect bad_sweep.ok to be no
    expect bad_sweep.reason to be "counter_overflow"
    expect bad_sweep.errno to be EINVAL
    expect bad_sweep.closed to be 0
    expect bad_sweep.table.close_count to be MAX_BYTES - 1
    expect SimFdTable.table_open_count(bad_sweep.table) to be 2
    expect bad_sweep.table.slots[sx.fd].cloexec to be yes
    expect bad_sweep.table.slots[sy.fd].cloexec to be yes
    expect SimFdTable.table_generation(bad_sweep.table) to be sweep_gen

    expect SimFdTable.counter_try_add(MAX_BYTES, 1).ok to be no
    expect SimFdTable.counter_try_inc(MAX_BYTES).reason to be "counter_overflow"
    expect SimFdTable.counter_try_dec(0).reason to be "counter_underflow"
    expect SimFdTable.counter_try_inc(MAX_BYTES - 1).value to be MAX_BYTES
    expect SimFdTable.counter_try_add(1, "x").reason to be "bad_counter"
end

test "fd-table-dup: dup and F_DUPFD variants share one description across all descriptors"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set d to SimFdTable.table_dup(t, a.fd)
    expect d.ok to be yes
    expect d.refs to be 2
    set t to d.table
    set m to SimFdTable.table_dup_min(t, a.fd, 4)
    expect m.ok to be yes
    expect m.fd to be 4
    expect m.refs to be 3
    set t to m.table
    set mf to SimFdTable.table_dup_min_flags(t, a.fd, 5, O_CLOEXEC)
    expect mf.ok to be yes
    expect mf.fd to be 5
    expect mf.refs to be 4
    expect mf.cloexec to be yes
    set t to mf.table
    expect SimFdTable.table_refs(t, 0) to be 4
    expect SimFdTable.table_refs(t, 1) to be 4
    expect SimFdTable.table_refs(t, 4) to be 4
    expect SimFdTable.table_refs(t, 5) to be 4
    expect SimFdTable.ofd_slot_ref_count(t, a.ofd_id) to be 4
    expect SimFdTable.table_ofd_count(t) to be 1
    expect SimFdTable.table_open_count(t) to be 4
    expect length(t.free_ofd_ids) to be 0
    set c to SimFdTable.table_close(t, 1)
    expect c.refs to be 3
    expect SimFdTable.ofd_slot_ref_count(c.table, a.ofd_id) to be 3
    expect SimFdTable.table_refs(c.table, 0) to be 3
end

test "fd-table-dup: dup2 and dup3 over occupied targets drop only the replaced slot reference"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set c to SimFdTable.table_open(t, "/c", O_RDWR + O_CREAT)
    set t to c.table
    expect SimFdTable.table_refs(t, 1) to be 1
    expect SimFdTable.table_refs(t, 2) to be 1
    set d2 to SimFdTable.table_dup2(t, a.fd, b.fd)
    expect d2.ok to be yes
    expect d2.replaced to be yes
    expect d2.refs to be 2
    set t to d2.table
    expect SimFdTable.table_get(t, b.fd).entry.path to be "/a"
    expect SimFdTable.table_refs(t, a.fd) to be 2
    expect SimFdTable.table_refs(t, b.fd) to be 2
    expect SimFdTable.ofd_get(t, b.ofd_id).reason to be "closed"
    expect SimFdTable.table_open_count(t) to be 3
    expect SimFdTable.table_ofd_count(t) to be 2
    expect d2.table.dup2_count to be 1
    set d3 to SimFdTable.table_dup3(t, a.fd, c.fd, O_CLOEXEC)
    expect d3.ok to be yes
    expect d3.replaced to be yes
    set t to d3.table
    expect SimFdTable.table_get(t, c.fd).entry.path to be "/a"
    expect t.slots[c.fd].cloexec to be yes
    expect SimFdTable.table_refs(t, a.fd) to be 3
    expect SimFdTable.table_refs(t, c.fd) to be 3
    expect SimFdTable.ofd_get(t, c.ofd_id).reason to be "closed"
    expect SimFdTable.table_open_count(t) to be 3
    expect SimFdTable.table_ofd_count(t) to be 1
    expect d3.table.dup3_count to be 1
    set bad_target to SimFdTable.table_dup2(d3.table, a.fd, 99)
    expect bad_target.ok to be no
    expect bad_target.reason to be "bad_fd"
    expect bad_target.errno to be EBADF
    expect SimFdTable.table_refs(bad_target.table, a.fd) to be 3
end

test "fd-table-dup: zero-length writes never extend the file or move the offset"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_WRONLY + O_CREAT, 10)
    set t to o.table
    set s to SimFdTable.table_set_offset(t, o.fd, 20)
    expect s.ok to be yes
    set w to SimFdTable.table_write(s.table, o.fd, 0)
    expect w.ok to be yes
    expect w.written to be 0
    expect w.offset to be 20
    expect w.table.ofds[o.ofd_id].size to be 10
    expect SimFdTable.table_offset(w.table, o.fd) to be 20
    expect w.table.write_bytes to be 0
    expect w.table.ofds[o.ofd_id].writes to be 1
    set app to SimFdTable.table_open(w.table, "/app", O_WRONLY + O_APPEND + O_CREAT)
    set t to app.table
    set aw to SimFdTable.table_write(t, app.fd, 0)
    expect aw.ok to be yes
    expect aw.offset to be 0
    expect aw.table.ofds[app.ofd_id].size to be 0
    expect aw.table.write_bytes to be 0
    expect aw.table.ofds[app.ofd_id].writes to be 1
end

test "fd-table-dup: zero-length reads and offset setters update audit counters consistently"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/audit", O_RDWR + O_CREAT, 5)
    set t to o.table
    set r to SimFdTable.table_read(t, o.fd, 0)
    expect r.ok to be yes
    expect r.read to be 0
    expect r.offset to be 0
    expect r.table.read_bytes to be 0
    expect r.table.ofds[o.ofd_id].reads to be 1
    set t to r.table
    set s to SimFdTable.table_set_offset(t, o.fd, 3)
    expect s.ok to be yes
    expect s.offset to be 3
    expect s.table.ofds[o.ofd_id].seeks to be 1
    set t to s.table
    set s2 to SimFdTable.table_set_offset(t, o.fd, 3)
    expect s2.ok to be yes
    expect s2.offset to be 3
    expect s2.table.ofds[o.ofd_id].seeks to be 2
    set w to SimFdTable.table_write(s2.table, o.fd, 0)
    expect w.ok to be yes
    expect w.written to be 0
    expect w.offset to be 3
    expect w.table.write_bytes to be 0
    expect w.table.ofds[o.ofd_id].writes to be 1
end

test "fd-table-dup: exported decoding helpers tolerate malformed input"
    import SimFdTable
    import SimFdTableTestHooks
    set not_list to SimFdTable.utf8_next("not-bytes", 0)
    expect not_list.cp to be -1
    set out_of_range to SimFdTable.utf8_next([65], 5)
    expect out_of_range.cp to be -1
    set negative to SimFdTable.utf8_next([65], 0 - 1)
    expect negative.cp to be -1
    set empty to SimFdTable.utf8_next([], 0)
    expect empty.cp to be -1
    set valid to SimFdTable.utf8_next([65, "x", 66], 0)
    expect valid.cp to be 65
    set mixed to SimFdTable.utf8_next([65, nothing, 66], 1)
    expect mixed.cp to be -1
    set truncated to SimFdTable.utf8_next([224, 128], 0)
    expect truncated.cp to be -1
    expect SimFdTable.unicode_forbidden("not-a-number") to be yes
    expect SimFdTable.unicode_forbidden(nothing) to be yes
    expect SimFdTable.path_has_forbidden_unicode("not-a-list") to be yes
    expect SimFdTable.path_has_forbidden_unicode(nothing) to be yes
    expect SimFdTable.path_has_forbidden_unicode([]) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 104, 195, 169, 108, 108, 111]) to be no
end

test "fd-table-dup: flag, access-mode, and integer validators reject malformed edge cases"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.valid_integer(0, 0, 10) to be yes
    expect SimFdTable.valid_integer(10, 0, 10) to be yes
    expect SimFdTable.valid_integer(0 - 1, 0, 10) to be no
    expect SimFdTable.valid_integer(11, 0, 10) to be no
    expect SimFdTable.valid_integer(2.5, 0, 10) to be no
    expect SimFdTable.valid_integer("2", 0, 10) to be no
    expect SimFdTable.valid_integer(nothing, 0, 10) to be no
    expect SimFdTable.valid_integer(0, 0, 0 - 1) to be no
    expect SimFdTable.flag_set(1, 1) to be yes
    expect SimFdTable.flag_set(0, 1) to be no
    expect SimFdTable.flag_set(3, 2) to be yes
    expect SimFdTable.flag_set(5, 4) to be yes
    expect SimFdTable.flag_set(0 - 1, 1) to be no
    expect SimFdTable.flag_set("1", 1) to be no
    expect SimFdTable.flag_set(1, 0) to be no
    expect SimFdTable.flag_set(1, FLAG_MAX + 1) to be no
    expect SimFdTable.flag_set(FLAG_MAX + 1, 1) to be no
    expect SimFdTable.access_mode(O_RDONLY) to be 0
    expect SimFdTable.access_mode(O_WRONLY) to be 1
    expect SimFdTable.access_mode(O_RDWR) to be 2
    expect SimFdTable.access_mode(O_RDWR + O_CLOEXEC) to be 2
    expect SimFdTable.access_mode(3) to be 3
    expect SimFdTable.flags_known(O_RDWR) to be yes
    expect SimFdTable.flags_known(O_RDONLY + O_CREAT + O_EXCL + O_TRUNC + O_APPEND + O_CLOEXEC) to be yes
    expect SimFdTable.flags_known(3) to be no
    expect SimFdTable.flags_known(4) to be no
    expect SimFdTable.flags_known(0 - 1) to be no
    expect SimFdTable.flags_known(FLAG_MAX + 1) to be no
    expect SimFdTable.flags_known("2") to be no
    expect SimFdTable.flags_valid(O_RDONLY) to be yes
    expect SimFdTable.flags_valid(O_WRONLY + O_APPEND + O_CLOEXEC) to be yes
    expect SimFdTable.flags_valid(3) to be no
    expect SimFdTable.flags_valid(4) to be no
    expect SimFdTable.flags_valid(0 - 1) to be no
    expect SimFdTable.flags_valid(1.5) to be no
    expect SimFdTable.flags_valid("2") to be no
    expect SimFdTable.flags_valid(FLAG_MAX + 1) to be no
    expect SimFdTable.fd_can_read(O_RDONLY) to be yes
    expect SimFdTable.fd_can_read(O_WRONLY) to be no
    expect SimFdTable.fd_can_read(O_RDWR) to be yes
    expect SimFdTable.fd_can_read(O_WRONLY + O_APPEND) to be no
    expect SimFdTable.fd_can_write(O_RDONLY) to be no
    expect SimFdTable.fd_can_write(O_WRONLY) to be yes
    expect SimFdTable.fd_can_write(O_RDWR) to be yes
    expect SimFdTable.fd_can_write(O_RDWR + O_CLOEXEC) to be yes
end

test "fd-table-dup: byte-level path predicates handle canonical and malformed segments"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.path_bytes_have_control([47, 97]) to be no
    expect SimFdTable.path_bytes_have_control([47, 97, 31]) to be yes
    expect SimFdTable.path_bytes_have_control([47, 97, 32]) to be no
    expect SimFdTable.path_bytes_have_control([127]) to be yes
    expect SimFdTable.path_bytes_have_control([]) to be no
    expect SimFdTable.path_has_dot_segment([47, 97, 47, 46, 47, 98]) to be yes
    expect SimFdTable.path_has_dot_segment([47, 97, 47, 46, 46, 47, 98]) to be yes
    expect SimFdTable.path_has_dot_segment([47, 46, 46]) to be yes
    expect SimFdTable.path_has_dot_segment([47, 97, 47, 46, 46, 98]) to be no
    expect SimFdTable.path_has_dot_segment([47, 97, 47, 46, 46, 46]) to be no
    expect SimFdTable.path_has_empty_segment([47, 97, 47, 47, 98]) to be yes
    expect SimFdTable.path_has_empty_segment([47, 97, 47]) to be yes
    expect SimFdTable.path_has_empty_segment([47, 47]) to be yes
    expect SimFdTable.path_has_empty_segment([47]) to be no
    expect SimFdTable.path_has_empty_segment([47, 97, 47, 98]) to be no
    expect SimFdTable.path_valid("/valid/path") to be yes
    expect SimFdTable.path_valid("relative/path") to be no
    expect SimFdTable.path_valid("") to be no
    expect SimFdTable.path_valid("/a/../b") to be no
    expect SimFdTable.path_valid("/a//b") to be no
    expect SimFdTable.path_valid(12) to be no
    expect SimFdTable.path_valid(nothing) to be no
    expect length(SimFdTable.list_trim_last([])) to be 0
    expect length(SimFdTable.list_trim_last([1])) to be 0
    set trimmed to SimFdTable.list_trim_last([1, 2, 3])
    expect length(trimmed) to be 2
    expect trimmed[0] to be 1
    expect trimmed[1] to be 2
    expect length(SimFdTable.empty_slots(0)) to be 0
    expect length(SimFdTable.empty_slots(0 - 1)) to be 0
    expect length(SimFdTable.empty_slots(1.5)) to be 0
    expect length(SimFdTable.empty_slots(MAX_FDS + 1)) to be 0
    set slots to SimFdTable.empty_slots(3)
    expect length(slots) to be 3
    expect slots[0] to be nothing
    expect slots[2] to be nothing
end

test "fd-table-dup: ofd_get, slot reference counts, and table_get views report live state"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_APPEND + O_CREAT, 12)
    set t to a.table
    set got to SimFdTable.table_get(t, a.fd)
    expect got.ok to be yes
    expect got.ofd.kind to be "file"
    expect got.ofd.path to be "/a"
    expect got.ofd.flags to be O_RDWR + O_APPEND + O_CREAT
    expect got.ofd.offset to be 0
    expect got.ofd.size to be 12
    expect got.ofd.refs to be 1
    expect got.ofd.open to be yes
    expect got.ofd.readable to be yes
    expect got.ofd.writable to be yes
    expect got.ofd.append to be yes
    expect got.ofd.reads to be 0
    expect got.ofd.writes to be 0
    expect got.ofd.seeks to be 0
    expect SimFdTable.ofd_slot_ref_count(t, a.ofd_id) to be 1
    set raw to SimFdTable.ofd_get(t, a.ofd_id)
    expect raw.ok to be yes
    expect raw.ofd.path to be "/a"
    expect raw.ofd.refs to be 1
    set d to SimFdTable.table_dup(t, a.fd)
    set t to d.table
    expect SimFdTable.ofd_slot_ref_count(t, a.ofd_id) to be 2
    expect SimFdTable.ofd_get(t, a.ofd_id).ofd.refs to be 2
    set c to SimFdTable.table_close(t, d.fd)
    expect SimFdTable.ofd_slot_ref_count(c.table, a.ofd_id) to be 1
    expect SimFdTable.ofd_get(c.table, a.ofd_id).ofd.refs to be 1
    set last to SimFdTable.table_close(c.table, a.fd)
    expect last.refs to be 0
    expect SimFdTable.ofd_slot_ref_count(last.table, a.ofd_id) to be 0
    set gone to SimFdTable.ofd_get(last.table, a.ofd_id)
    expect gone.ok to be no
    expect gone.reason to be "closed"
    expect SimFdTable.ofd_slot_ref_count(last.table, 99) to be 0
    set bad to SimFdTable.ofd_get(last.table, 99)
    expect bad.ok to be no
    expect bad.reason to be "bad_ofd"
end

test "fd-table-dup: fault-injected open cleanup keeps free-list ids unique and reusable"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set f1 to SimFdTableTestHooks.table_fault_inject(t, "open_install_fail")
    expect f1.ok to be yes
    set bad1 to SimFdTable.table_open(f1.table, "/bad1", O_RDWR + O_CREAT)
    expect bad1.ok to be no
    expect bad1.reason to be "fault_open_install"
    expect bad1.errno to be EIO
    expect SimFdTable.table_open_count(bad1.table) to be 1
    expect SimFdTable.table_ofd_count(bad1.table) to be 1
    expect length(bad1.table.ofds) to be 1
    expect length(bad1.table.free_ofd_ids) to be 0
    expect bad1.table.slots[1] to be nothing
    expect SimFdTable.table_get(bad1.table, 0).ok to be yes
    set f2 to SimFdTableTestHooks.table_fault_inject(bad1.table, "open_install_fail")
    set bad2 to SimFdTable.table_open(f2.table, "/bad2", O_RDWR + O_CREAT)
    expect bad2.ok to be no
    expect bad2.reason to be "fault_open_install"
    expect length(bad2.table.ofds) to be 1
    expect length(bad2.table.free_ofd_ids) to be 0
    expect SimFdTable.table_open_count(bad2.table) to be 1
    expect SimFdTable.table_ofd_count(bad2.table) to be 1
    set ok to SimFdTable.table_open(bad2.table, "/ok", O_RDWR + O_CREAT)
    expect ok.ok to be yes
    expect ok.fd to be 1
    expect ok.ofd_id to be 1
    expect length(ok.table.free_ofd_ids) to be 0
    expect SimFdTable.table_ofd_count(ok.table) to be 2
    expect SimFdTable.table_open_count(ok.table) to be 2
    set c to SimFdTable.table_close(ok.table, 1)
    expect c.ok to be yes
    expect length(c.table.free_ofd_ids) to be 1
    set c2 to SimFdTable.table_close(c.table, 0)
    expect length(c2.table.free_ofd_ids) to be 2
    expect c2.table.free_ofd_ids[0] to be 1
    expect c2.table.free_ofd_ids[1] to be 0
    set reuse to SimFdTable.table_open(c2.table, "/reuse", O_RDWR + O_CREAT)
    expect reuse.ok to be yes
    expect reuse.fd to be 0
    expect reuse.ofd_id to be 0
    expect length(reuse.table.free_ofd_ids) to be 1
end

test "fd-table-dup: slot allocator honours minimums and reports exhaustion without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set zero to SimFdTable.table_alloc_slot(t, 0)
    expect zero.ok to be yes
    expect zero.fd to be 0
    set high to SimFdTable.table_alloc_slot(t, 2)
    expect high.ok to be yes
    expect high.fd to be 2
    set out to SimFdTable.table_alloc_slot(t, 4)
    expect out.ok to be no
    expect out.fd to be 0 - 1
    expect out.reason to be "emfile"
    set empty to SimFdTable.table_new(2)
    set out_empty to SimFdTable.table_alloc_slot(empty, 2)
    expect out_empty.ok to be no
    expect out_empty.reason to be "emfile"
    set o0 to SimFdTable.table_open(empty, "/a", O_RDONLY + O_CREAT)
    set o1 to SimFdTable.table_open(o0.table, "/b", O_RDONLY + O_CREAT)
    set full to SimFdTable.table_alloc_slot(o1.table, 0)
    expect full.ok to be no
    expect full.reason to be "emfile"
    expect SimFdTable.table_open_count(o1.table) to be 2
    set fallback to SimFdTable.table_alloc_slot(SimFdTable.table_new(4), 0 - 1)
    expect fallback.ok to be no
    expect fallback.reason to be "bad_min_fd"
    expect fallback.errno to be EINVAL
end

test "fd-table-dup: typed open, close, and cloexec dup helpers preserve accounting"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set pipe to SimFdTable.table_open_kind(t, "/dev/pipe0", O_RDWR + O_APPEND, "pipe", 12)
    expect pipe.ok to be yes
    expect pipe.fd to be 0
    expect pipe.entry.kind to be "pipe"
    expect pipe.entry.path to be "/dev/pipe0"
    expect pipe.entry.size to be 0
    expect pipe.entry.append to be yes
    expect pipe.table.open_count to be 1
    set pipe_read to SimFdTable.table_read(pipe.table, pipe.fd, 12)
    expect pipe_read.ok to be yes
    expect pipe_read.read to be 0
    expect pipe_read.offset to be 0
    expect pipe_read.table.ofds[pipe.ofd_id].size to be 0
    expect pipe_read.table.read_bytes to be 0
    set pipe_write to SimFdTable.table_write(pipe_read.table, pipe.fd, 7)
    expect pipe_write.ok to be yes
    expect pipe_write.written to be 7
    expect pipe_write.offset to be 7
    expect pipe_write.table.ofds[pipe.ofd_id].size to be 0
    expect pipe_write.table.write_bytes to be 7
    expect length(pipe_write.table.files) to be 0
    set bad_path to SimFdTable.table_open_kind(pipe.table, "not/absolute", O_RDONLY, "file", 0)
    expect bad_path.ok to be no
    expect bad_path.reason to be "bad_path"
    expect bad_path.errno to be EINVAL
    expect length(bad_path.table.ofds) to be 1
    set bad_flags to SimFdTable.table_open_kind(pipe.table, "/x", 3, "file", 0)
    expect bad_flags.ok to be no
    expect bad_flags.reason to be "bad_flags"
    expect bad_flags.errno to be EINVAL
    set bad_size to SimFdTable.table_open_kind(pipe.table, "/x", O_RDONLY, "file", 0 - 1)
    expect bad_size.ok to be no
    expect bad_size.reason to be "bad_size"
    expect bad_size.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_size.table) to be 1
    set close1 to SimFdTable.table_close(pipe.table, pipe.fd)
    expect close1.ok to be yes
    expect close1.refs to be 0
    expect close1.ofd_id to be pipe.ofd_id
    expect SimFdTable.table_open_count(close1.table) to be 0
    expect SimFdTable.table_ofd_count(close1.table) to be 0
    expect close1.table.close_count to be 1
    set close_again to SimFdTable.table_close(close1.table, pipe.fd)
    expect close_again.ok to be no
    expect close_again.reason to be "bad_fd"
    expect close_again.errno to be EBADF
    expect close_again.table.close_count to be 1
    set close_bad to SimFdTable.table_close(close1.table, 99)
    expect close_bad.ok to be no
    expect close_bad.errno to be EBADF
    expect close_bad.table.close_count to be 1
    set t2 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t2, "/a", O_RDWR + O_CREAT)
    set d to SimFdTable.table_dup_cloexec(a.table, a.fd)
    expect d.ok to be yes
    expect d.fd to be 1
    expect d.oldfd to be 0
    expect d.refs to be 2
    expect d.cloexec to be yes
    expect SimFdTable.table_get_cloexec(d.table, 1).cloexec to be yes
    expect SimFdTable.table_get_cloexec(d.table, 0).cloexec to be no
    expect d.table.dup_count to be 1
    set d_bad to SimFdTable.table_dup_cloexec(d.table, 99)
    expect d_bad.ok to be no
    expect d_bad.errno to be EBADF
    expect d_bad.reason to be "bad_fd"
    set mf to SimFdTable.table_dup_min_flags(d.table, a.fd, 3, O_CLOEXEC)
    expect mf.ok to be yes
    expect mf.fd to be 3
    expect mf.cloexec to be yes
    expect SimFdTable.table_get_cloexec(mf.table, 3).cloexec to be yes
    expect mf.table.dup_count to be 2
    set mf_bad_flags to SimFdTable.table_dup_min_flags(mf.table, a.fd, 4, 1)
    expect mf_bad_flags.ok to be no
    expect mf_bad_flags.reason to be "bad_flags"
    expect mf_bad_flags.errno to be EINVAL
    expect mf_bad_flags.table.dup_count to be 2
    set mf_bad_min to SimFdTable.table_dup_min_flags(mf.table, a.fd, 99, O_CLOEXEC)
    expect mf_bad_min.ok to be no
    expect mf_bad_min.reason to be "bad_min_fd"
    expect mf_bad_min.errno to be EINVAL
    expect mf_bad_min.table.dup_count to be 2
    set alias to SimFdTable.fd_dup_min_flags(mf.table, a.fd, 5, O_CLOEXEC)
    expect alias.ok to be yes
    expect alias.fd to be 5
    expect alias.refs to be 4
    expect alias.table.slots[5].cloexec to be yes
    expect SimFdTable.table_get(alias.table, 5).record.cloexec to be yes
    set alias_bad to SimFdTable.fd_dup_min_flags(alias.table, a.fd, 6, 2)
    expect alias_bad.ok to be no
    expect alias_bad.reason to be "bad_flags"
    expect alias_bad.errno to be EINVAL
    set alias_bad_fd to SimFdTable.fd_dup_min_flags(alias.table, 99, 0, O_CLOEXEC)
    expect alias_bad_fd.ok to be no
    expect alias_bad_fd.errno to be EBADF
end

test "fd-table-dup: shared OFD flags never retain per-descriptor O_CLOEXEC"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CLOEXEC + O_CREAT)
    expect o.ok to be yes
    expect o.entry.flags to be O_RDWR + O_CREAT
    expect SimFdTable.open_cloexec(o.entry.flags) to be no
    set t to o.table
    set d to SimFdTable.table_dup(t, o.fd)
    expect d.ok to be yes
    expect d.table.slots[o.fd].cloexec to be yes
    expect d.table.slots[d.fd].cloexec to be no
    expect d.table.ofds[o.ofd_id].flags to be O_RDWR + O_CREAT
    set cleared to SimFdTable.table_set_cloexec(d.table, o.fd, no)
    expect cleared.ok to be yes
    expect cleared.cloexec to be no
    set got to SimFdTable.table_get(cleared.table, o.fd)
    expect got.entry.flags to be O_RDWR + O_CREAT
    expect SimFdTable.open_cloexec(got.entry.flags) to be no
    expect got.slot.cloexec to be no
    set reset to SimFdTable.table_set_cloexec(cleared.table, d.fd, yes)
    expect reset.ok to be yes
    expect SimFdTable.table_get(reset.table, d.fd).ofd.flags to be O_RDWR + O_CREAT
    expect SimFdTable.table_get(reset.table, d.fd).slot.cloexec to be yes
    set forged to SimFdTable.table_new(4)
    set fo to SimFdTable.table_open(forged, "/forged", O_RDWR + O_CREAT)
    set forged to fo.table
    set raw_ofd to forged.ofds[fo.ofd_id]
    set raw_ofd.flags to O_RDWR + O_CLOEXEC + O_CREAT
    set forged.ofds to SimFdTable.list_set(forged.ofds, fo.ofd_id, raw_ofd)
    set bad_forged to SimFdTable.table_get(forged, fo.fd)
    expect bad_forged.ok to be no
    expect bad_forged.reason to be "bad_table"
    expect bad_forged.errno to be EINVAL
end

test "fd-table-dup: table_get returned table is detached from its source"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 9)
    set t to o.table
    set got to SimFdTable.table_get(t, o.fd)
    expect got.ok to be yes
    set got_table to got.table
    set got_table.open_count to 99
    set got_table.dup_count to 77
    set got_table.slots to []
    set got_ofd to got_table.ofds[0]
    set got_ofd.refs to 555
    expect SimFdTable.table_open_count(t) to be 1
    expect t.open_count to be 1
    expect t.dup_count to be 0
    expect length(t.slots) to be 4
    expect t.ofds[0].refs to be 1
    set bad to SimFdTable.table_get(t, 99)
    expect bad.ok to be no
    set bad_table to bad.table
    set bad_table.open_count to 88
    expect SimFdTable.table_open_count(t) to be 1
    set closed to SimFdTable.table_close(t, o.fd)
    set gone to SimFdTable.table_get(closed.table, o.fd)
    expect gone.ok to be no
    set gone_table to gone.table
    set gone_table.open_count to 66
    expect SimFdTable.table_open_count(closed.table) to be 0
end

test "fd-table-dup: table_get and table_view return detached records"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 7)
    set t to o.table
    set view to SimFdTable.table_view(t)
    expect view.kind to be "fd_table"
    expect length(view.slots) to be 4
    expect length(view.ofds) to be 1
    expect length(view.files) to be 1
    expect view.ofds[0].path to be "/a"
    expect view.slots[0].ofd to be o.ofd_id
    expect view.files[0].path to be "/a"
    expect view.files[0].size to be 7
    set mut_ofd to view.ofds[0]
    set mut_ofd.refs to 999
    set mut_slot to view.slots[0]
    set mut_slot.cloexec to yes
    set mut_slot.ofd to 77
    set mut_file to view.files[0]
    set mut_file.size to 1234
    set mut_file.path to "/forged"
    set view.free_ofd_ids to push(view.free_ofd_ids, 9)
    set view.slots to []
    expect SimFdTable.table_get(t, o.fd).ofd.refs to be 1
    expect SimFdTable.table_get(t, o.fd).slot.cloexec to be no
    expect SimFdTable.table_get(t, o.fd).slot.ofd to be o.ofd_id
    expect SimFdTable.table_view(t).files[0].size to be 7
    expect SimFdTable.table_view(t).files[0].path to be "/a"
    expect length(SimFdTable.table_view(t).slots) to be 4
    expect length(SimFdTable.table_view(t).free_ofd_ids) to be 0
    set got to SimFdTable.table_get(t, o.fd)
    expect got.ok to be yes
    expect got.slot.open to be yes
    expect got.slot.cloexec to be no
    expect got.ofd.refs to be 1
    expect got.entry.path to be "/a"
    expect got.record.ofd to be o.ofd_id
    set got_ofd to got.ofd
    set got_ofd.open to no
    set got_ofd.refs to 777
    set got_entry to got.entry
    set got_entry.size to 999
    set got_slot to got.slot
    set got_slot.cloexec to yes
    set got_record to got.record
    set got_record.open to no
    set after to SimFdTable.table_get(t, o.fd)
    expect after.ok to be yes
    expect after.ofd.open to be yes
    expect after.ofd.refs to be 1
    expect after.ofd.size to be 7
    expect after.slot.cloexec to be no
    expect after.record.open to be yes
    set raw to SimFdTable.ofd_get(t, o.ofd_id)
    expect raw.ok to be yes
    set raw_ofd to raw.ofd
    set raw_ofd.refs to 888
    expect SimFdTable.table_get(t, o.fd).ofd.refs to be 1
    expect SimFdTable.table_open_count(t) to be 1
end

test "fd-table-dup: table_alloc_slot rejects malformed minimums without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set before_open to SimFdTable.table_open_count(t)
    set bads to [nothing, "", "0", 1.5, 0 - 1, 0 - 100, 0 - 0.5, MAX_BYTES + 1, 1e308]
    for each bad in bads
        set res to SimFdTable.table_alloc_slot(t, bad)
        expect res.ok to be no
        expect res.fd to be 0 - 1
        expect res.reason to be "bad_min_fd"
        expect res.errno to be EINVAL
        expect SimFdTable.table_open_count(res.table) to be before_open
        expect length(res.table.slots) to be 4
        expect res.table.slots[0] to be nothing
        expect length(res.table.ofds) to be 0
    end
    set huge to SimFdTable.table_alloc_slot(t, 4)
    expect huge.ok to be no
    expect huge.reason to be "emfile"
    expect huge.errno to be EMFILE
    set huge2 to SimFdTable.table_alloc_slot(t, MAX_BYTES)
    expect huge2.ok to be no
    expect huge2.reason to be "emfile"
    expect huge2.errno to be EMFILE
    set okmin to SimFdTable.table_alloc_slot(t, 3)
    expect okmin.ok to be yes
    expect okmin.fd to be 3
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to o.table
    set occupied to SimFdTable.table_alloc_slot(t, 0)
    expect occupied.ok to be yes
    expect occupied.fd to be 1
    expect SimFdTable.table_open_count(t) to be 1
end

test "fd-table-dup: reference counts reject overflow without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set fault to SimFdTableTestHooks.table_fault_inject(t, "slot_ref_inc_overflow")
    expect fault.ok to be yes
    set fd1 to SimFdTable.table_dup(fault.table, a.fd)
    expect fd1.ok to be no
    expect fd1.reason to be "ref_overflow"
    expect fd1.errno to be EBADF
    expect SimFdTable.table_refs(fd1.table, a.fd) to be 1
    expect fd1.table.dup_count to be 0
    expect SimFdTable.table_open_count(fd1.table) to be 1
    expect SimFdTable.table_ofd_count(fd1.table) to be 1
    expect length(fd1.table.free_ofd_ids) to be 0
    set fault2 to SimFdTableTestHooks.table_fault_inject(fd1.table, "ref_inc_overflow")
    expect fault2.ok to be yes
    set fd2 to SimFdTable.table_dup_min(fault2.table, a.fd, 2)
    expect fd2.ok to be no
    expect fd2.reason to be "ref_overflow"
    expect fd2.errno to be EBADF
    expect SimFdTable.table_refs(fd2.table, a.fd) to be 1
    expect fd2.table.dup_count to be 0
    expect fd2.table.slots[2] to be nothing
    expect fd2.table.open_count to be 1
    expect SimFdTable.table_ofd_count(fd2.table) to be 1
    expect length(fd2.table.free_ofd_ids) to be 0
    set view to SimFdTable.table_get(fd2.table, a.fd)
    set view_ofd to view.ofd
    set view_ofd.refs to MAX_BYTES
    expect SimFdTable.table_refs(fd2.table, a.fd) to be 1
    set healthy to SimFdTable.table_dup(fd2.table, a.fd)
    expect healthy.ok to be yes
    expect SimFdTable.table_refs(healthy.table, a.fd) to be 2
    expect healthy.table.dup_count to be 1
end

test "fd-table-dup: install fault injection rolls back refs slots and counters"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set f1 to SimFdTableTestHooks.table_fault_inject(t, "install_preflight")
    expect f1.ok to be yes
    set r1 to SimFdTable.table_dup(f1.table, a.fd)
    expect r1.ok to be no
    expect r1.reason to be "fault_install_preflight"
    expect r1.errno to be EIO
    expect SimFdTable.table_refs(r1.table, a.fd) to be 1
    expect SimFdTable.table_open_count(r1.table) to be 1
    expect SimFdTable.table_ofd_count(r1.table) to be 1
    expect r1.table.dup_count to be 0
    expect length(r1.table.free_ofd_ids) to be 0
    set f2 to SimFdTableTestHooks.table_fault_inject(r1.table, "install_slot_inc")
    set r2 to SimFdTable.table_dup(f2.table, a.fd)
    expect r2.ok to be no
    expect r2.reason to be "fault_install_slot_inc"
    expect r2.errno to be EIO
    expect SimFdTable.table_refs(r2.table, a.fd) to be 1
    expect SimFdTable.table_open_count(r2.table) to be 1
    expect SimFdTable.table_ofd_count(r2.table) to be 1
    expect r2.table.dup_count to be 0
    expect length(r2.table.free_ofd_ids) to be 0
    set t2 to SimFdTable.table_new(4)
    set b to SimFdTable.table_open(t2, "/b", O_RDWR + O_CREAT)
    set t2 to b.table
    set c to SimFdTable.table_open(t2, "/c", O_RDWR + O_CREAT)
    set t2 to c.table
    set before_open to SimFdTable.table_open_count(t2)
    set before_ofds to SimFdTable.table_ofd_count(t2)
    set before_free to length(t2.free_ofd_ids)
    set f3 to SimFdTableTestHooks.table_fault_inject(t2, "install_old_dec")
    set r3 to SimFdTable.table_dup2(f3.table, b.fd, c.fd)
    expect r3.ok to be no
    expect r3.reason to be "fault_install_old_dec"
    expect r3.errno to be EIO
    expect r3.table.slots[c.fd].ofd to be c.ofd_id
    expect SimFdTable.table_get(r3.table, c.fd).ok to be yes
    expect SimFdTable.table_get(r3.table, c.fd).entry.path to be "/c"
    expect SimFdTable.table_refs(r3.table, b.fd) to be 1
    expect SimFdTable.table_refs(r3.table, c.fd) to be 1
    expect SimFdTable.table_open_count(r3.table) to be before_open
    expect SimFdTable.table_ofd_count(r3.table) to be before_ofds
    expect r3.table.dup2_count to be 0
    expect length(r3.table.free_ofd_ids) to be before_free
    set dupok to SimFdTable.table_dup2(r3.table, b.fd, c.fd)
    expect dupok.ok to be yes
    expect dupok.table.dup2_count to be 1
    expect SimFdTable.table_get(dupok.table, c.fd).entry.path to be "/b"
    expect SimFdTable.table_refs(dupok.table, b.fd) to be 2
    expect dupok.table.slots[b.fd].ofd to be b.ofd_id
    expect dupok.table.slots[c.fd].ofd to be b.ofd_id
end

test "fd-table-dup: open cleanup and add faults leave accounting stable"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set badfault to SimFdTableTestHooks.table_fault_inject(t, "not_a_point")
    expect badfault.ok to be no
    expect badfault.reason to be "bad_fault"
    expect badfault.errno to be EINVAL
    set addfault to SimFdTableTestHooks.table_fault_inject(t, "add_ofd_fail")
    set radd to SimFdTable.table_open(addfault.table, "/new", O_RDWR + O_CREAT)
    expect radd.ok to be no
    expect radd.reason to be "fault_add_ofd"
    expect radd.errno to be EIO
    expect SimFdTable.table_open_count(radd.table) to be 1
    expect SimFdTable.table_ofd_count(radd.table) to be 1
    expect length(radd.table.free_ofd_ids) to be 0
    expect length(radd.table.ofds) to be 1
    expect length(radd.table.files) to be 1
    set openfault to SimFdTableTestHooks.table_fault_inject(radd.table, "open_install_fail")
    set ropen to SimFdTable.table_open(openfault.table, "/orphan", O_RDWR + O_CREAT)
    expect ropen.ok to be no
    expect ropen.reason to be "fault_open_install"
    expect ropen.errno to be EIO
    expect SimFdTable.table_open_count(ropen.table) to be 1
    expect SimFdTable.table_ofd_count(ropen.table) to be 1
    expect length(ropen.table.ofds) to be 1
    expect length(ropen.table.free_ofd_ids) to be 0
    expect ropen.table.slots[1] to be nothing
    expect length(ropen.table.files) to be 1
    set recovered to SimFdTable.table_open(ropen.table, "/recovered", O_RDWR + O_CREAT)
    expect recovered.ok to be yes
    expect recovered.fd to be 1
    expect recovered.table.ofds[recovered.ofd_id].path to be "/recovered"
    expect SimFdTable.table_open_count(recovered.table) to be 2
    expect length(recovered.table.free_ofd_ids) to be 0
    expect SimFdTable.table_ofd_count(recovered.table) to be 2
end

test "fd-table-dup: open flags create exclusively and truncate tracked files"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set created to SimFdTable.table_open(t, "/new", O_RDWR + O_CREAT + O_EXCL)
    expect created.ok to be yes
    expect created.fd to be 0
    expect created.entry.path to be "/new"
    expect created.entry.size to be 0
    expect length(created.table.files) to be 1
    expect created.table.files[0].path to be "/new"
    expect created.table.files[0].size to be 0
    set exclusive to SimFdTable.table_open(created.table, "/new", O_RDWR + O_CREAT + O_EXCL)
    expect exclusive.ok to be no
    expect exclusive.reason to be "exists"
    expect exclusive.errno to be EEXIST
    expect exclusive.fd to be 0 - 1
    expect SimFdTable.table_open_count(exclusive.table) to be 1
    expect SimFdTable.table_ofd_count(exclusive.table) to be 1
    expect length(exclusive.table.ofds) to be 1
    expect exclusive.table.slots[1] to be nothing
    expect length(exclusive.table.files) to be 1
    set reopen to SimFdTable.table_open(exclusive.table, "/new", O_RDWR + O_CREAT)
    expect reopen.ok to be yes
    expect reopen.fd to be 1
    expect SimFdTable.table_open_count(reopen.table) to be 2
    set t2 to SimFdTable.table_new(4)
    set sized to SimFdTable.table_open_sized(t2, "/data", O_RDWR + O_CREAT, 10)
    expect sized.ok to be yes
    expect sized.entry.size to be 10
    expect sized.table.files[0].path to be "/data"
    expect sized.table.files[0].size to be 10
    set w to SimFdTable.table_write(sized.table, sized.fd, 15)
    expect w.ok to be yes
    expect w.table.ofds[sized.ofd_id].size to be 15
    expect w.table.files[0].size to be 15
    set rotr to SimFdTable.table_open(w.table, "/data", O_RDONLY + O_TRUNC + O_CREAT)
    expect rotr.ok to be no
    expect rotr.reason to be "not_writable"
    expect rotr.errno to be EACCES
    expect SimFdTable.table_open_count(rotr.table) to be 1
    expect rotr.table.files[0].size to be 15
    set tr to SimFdTable.table_open(w.table, "/data", O_WRONLY + O_TRUNC + O_CREAT)
    expect tr.ok to be yes
    expect tr.fd to be 1
    expect tr.entry.size to be 0
    expect tr.table.ofds[sized.ofd_id].size to be 0
    expect SimFdTable.table_get(tr.table, sized.fd).ofd.size to be 0
    expect tr.table.files[0].size to be 0
    expect SimFdTable.table_open_count(tr.table) to be 2
    set again to SimFdTable.table_open(tr.table, "/data", O_RDWR + O_CREAT + O_EXCL)
    expect again.ok to be no
    expect again.reason to be "exists"
    expect again.errno to be EEXIST
    set fresh_trunc to SimFdTable.table_open(tr.table, "/fresh", O_WRONLY + O_TRUNC + O_CREAT)
    expect fresh_trunc.ok to be yes
    expect fresh_trunc.entry.size to be 0
    expect length(fresh_trunc.table.files) to be 2
end

test "fd-table-dup: symlink and root policy block escapes during open"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set setroot to SimFdTable.table_set_root(t, "/sandbox")
    expect setroot.ok to be yes
    expect setroot.root to be "/sandbox"
    expect setroot.table.root to be "/sandbox"
    set t to setroot.table
    set badroot to SimFdTable.table_set_root(t, "/outside")
    expect badroot.ok to be no
    expect badroot.reason to be "outside_root"
    expect badroot.errno to be EACCES
    expect badroot.table.root to be "/sandbox"
    set outside to SimFdTable.table_open(t, "/etc/passwd", O_RDONLY + O_CREAT)
    expect outside.ok to be no
    expect outside.reason to be "outside_root"
    expect outside.errno to be EACCES
    expect outside.fd to be 0 - 1
    set escaped to SimFdTable.table_open(t, "/sandbox/../../etc/passwd", O_RDONLY + O_CREAT)
    expect escaped.ok to be no
    expect escaped.reason to be "bad_path"
    expect escaped.errno to be EINVAL
    set epoch_before to t.policy_epoch
    set badlink to SimFdTable.table_add_symlink(t, "/sandbox/link", "relative")
    expect badlink.ok to be no
    expect badlink.reason to be "bad_path"
    expect badlink.errno to be EINVAL
    expect badlink.table.policy_epoch to be epoch_before
    set escapelink to SimFdTable.table_add_symlink(t, "/sandbox/link", "/etc/passwd")
    expect escapelink.ok to be no
    expect escapelink.reason to be "symlink_escape"
    expect escapelink.errno to be EACCES
    expect escapelink.table.policy_epoch to be epoch_before
    expect length(escapelink.table.symlinks) to be 0
    set link to SimFdTable.table_add_symlink(t, "/sandbox/link", "/sandbox/target")
    expect link.ok to be yes
    expect link.table.policy_epoch to be epoch_before + 1
    set t to link.table
    set blocked to SimFdTable.table_open(t, "/sandbox/link", O_RDONLY + O_CREAT)
    expect blocked.ok to be no
    expect blocked.reason to be "symlink"
    expect blocked.errno to be ELOOP
    set blocked_child to SimFdTable.table_open(t, "/sandbox/link/child", O_RDONLY + O_CREAT)
    expect blocked_child.ok to be no
    expect blocked_child.reason to be "symlink"
    expect blocked_child.errno to be ELOOP
    expect SimFdTable.table_open_count(blocked_child.table) to be 0
    expect length(blocked_child.table.ofds) to be 0
    set plain to SimFdTable.table_open(t, "/sandbox/plain", O_RDONLY + O_CREAT)
    expect plain.ok to be yes
    expect plain.entry.path to be "/sandbox/plain"
end

test "fd-table-dup: TOCTOU path swaps invalidate active descriptors until close"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set safe to SimFdTable.table_open_sized(t, "/file", O_RDWR + O_CREAT, 10)
    set t to safe.table
    set r1 to SimFdTable.table_read(t, safe.fd, 3)
    expect r1.ok to be yes
    expect r1.offset to be 3
    set t to r1.table
    set link to SimFdTable.table_add_symlink(t, "/file", "/etc/passwd")
    expect link.ok to be yes
    set t to link.table
    expect t.policy_epoch to be 1
    set after_read to SimFdTable.table_read(t, safe.fd, 2)
    expect after_read.ok to be no
    expect after_read.reason to be "path_changed"
    expect after_read.errno to be EACCES
    expect after_read.read to be 0
    expect after_read.offset to be 0 - 1
    expect SimFdTable.table_get(t, safe.fd).ofd.offset to be 3
    expect SimFdTable.table_get(t, safe.fd).ofd.reads to be 1
    expect after_read.table.read_bytes to be 3
    set after_write to SimFdTable.table_write(t, safe.fd, 2)
    expect after_write.ok to be no
    expect after_write.reason to be "path_changed"
    expect after_write.errno to be EACCES
    expect after_write.written to be 0
    expect after_write.offset to be 0 - 1
    expect SimFdTable.table_get(t, safe.fd).ofd.size to be 10
    expect SimFdTable.table_get(t, safe.fd).ofd.writes to be 0
    set after_lseek to SimFdTable.table_lseek(t, safe.fd, 1, SEEK_SET)
    expect after_lseek.ok to be no
    expect after_lseek.reason to be "path_changed"
    expect after_lseek.errno to be EACCES
    set after_set to SimFdTable.table_set_offset(t, safe.fd, 5)
    expect after_set.ok to be no
    expect after_set.reason to be "path_changed"
    expect after_set.errno to be EACCES
    expect after_set.offset to be 0 - 1
    expect SimFdTable.table_get(t, safe.fd).ofd.offset to be 3
    set closed to SimFdTable.table_close(t, safe.fd)
    expect closed.ok to be yes
    expect SimFdTable.table_open_count(closed.table) to be 0
end

test "fd-table-dup: mounts stay under root and detect loops"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set setroot to SimFdTable.table_set_root(t, "/sandbox")
    set t to setroot.table
    set before_epoch to t.policy_epoch
    set badmount to SimFdTable.table_add_mount(t, "/sandbox/m", "/outside")
    expect badmount.ok to be no
    expect badmount.reason to be "mount_escape"
    expect badmount.errno to be EACCES
    expect badmount.table.policy_epoch to be before_epoch
    set outmount to SimFdTable.table_add_mount(t, "/outside/m", "/sandbox/real")
    expect outmount.ok to be no
    expect outmount.reason to be "outside_root"
    expect outmount.errno to be EACCES
    set goodmount to SimFdTable.table_add_mount(t, "/sandbox/m", "/sandbox/real")
    expect goodmount.ok to be yes
    set t to goodmount.table
    set opened to SimFdTable.table_open(t, "/sandbox/m/file", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    expect opened.entry.path to be "/sandbox/real/file"
    expect opened.table.ofds[opened.ofd_id].guard_path to be "/sandbox/real/file"
    set o2 to opened.table
    set m1 to SimFdTable.table_add_mount(o2, "/sandbox/a", "/sandbox/b")
    set m2 to SimFdTable.table_add_mount(m1.table, "/sandbox/b", "/sandbox/a")
    set cyc to SimFdTable.table_open(m2.table, "/sandbox/a/x", O_RDONLY + O_CREAT)
    expect cyc.ok to be no
    expect cyc.reason to be "mount_loop"
    expect cyc.errno to be ELOOP
    set mismatch to SimFdTableTestHooks.table_fault_inject(m2.table, "bad")
    expect mismatch.ok to be no
    expect mismatch.reason to be "bad_fault"
    expect mismatch.table.policy_epoch is m2.table.policy_epoch to be yes
    set bump to SimFdTable.table_policy_bump(m2.table)
    expect bump.ok to be yes
    expect bump.table.policy_epoch to be m2.table.policy_epoch + 1
end

test "fd-table-dup: root symlinks and root mounts are rejected while narrowed roots enforce containment"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set link to SimFdTable.table_add_symlink(t, "/", "/sandbox")
    expect link.ok to be no
    expect link.reason to be "bad_path"
    expect link.errno to be EINVAL
    expect link.table.policy_epoch to be 0
    expect length(link.table.symlinks) to be 0
    set root_mount to SimFdTable.table_add_mount(link.table, "/", "/sandbox")
    expect root_mount.ok to be no
    expect root_mount.reason to be "bad_path"
    expect root_mount.errno to be EINVAL
    expect root_mount.table.policy_epoch to be 0
    expect length(root_mount.table.mounts) to be 0
    set usable to SimFdTable.table_open(root_mount.table, "/a/b", O_RDWR + O_CREAT)
    expect usable.ok to be yes
    expect SimFdTable.table_open_count(usable.table) to be 1
    set t2 to SimFdTable.table_new(8)
    set m to SimFdTable.table_add_mount(t2, "/sandbox/sub/m", "/outside")
    expect m.ok to be yes
    set root to SimFdTable.table_set_root(m.table, "/sandbox")
    expect root.ok to be no
    expect root.reason to be "root_escape"
    expect root.errno to be EACCES
    expect root.table.root to be "/"
    expect length(root.table.mounts) to be 1
    expect root.table.mounts[0].target to be "/outside"
    set root2 to SimFdTable.table_set_root(m.table, "/sandbox/sub")
    expect root2.ok to be no
    expect root2.reason to be "root_escape"
    expect root2.table.root to be "/"
    set t3 to SimFdTable.table_new(8)
    set inside_file to SimFdTable.table_open(t3, "/sandbox/a", O_RDWR + O_CREAT)
    set inside_link to SimFdTable.table_add_symlink(inside_file.table, "/sandbox/l", "/sandbox/t")
    set inside_mount to SimFdTable.table_add_mount(inside_link.table, "/sandbox/m", "/sandbox/real")
    set root3 to SimFdTable.table_set_root(inside_mount.table, "/sandbox")
    expect root3.ok to be yes
    expect root3.table.root to be "/sandbox"
    set escaped to SimFdTable.table_open(root3.table, "/etc/passwd", O_RDONLY + O_CREAT)
    expect escaped.ok to be no
    expect escaped.reason to be "outside_root"
    expect escaped.errno to be EACCES
    expect escaped.fd to be 0 - 1
    set badroot to SimFdTable.table_set_root(root3.table, "/")
    expect badroot.ok to be no
    expect badroot.reason to be "outside_root"
    expect badroot.table.root to be "/sandbox"
    set corrupt_file to root3.table
    set corrupt_file.files to push(corrupt_file.files, {path: "/outside/x", size: 1})
    expect SimFdTable.table_get(corrupt_file, 0).reason to be "bad_table"
    set corrupt_link to root3.table
    set corrupt_link.symlinks to push(corrupt_link.symlinks, {path: "/sandbox/bad", target: "/outside"})
    expect SimFdTable.table_get(corrupt_link, 0).reason to be "bad_table"
    set corrupt_mount to root3.table
    set corrupt_mount.mounts to push(corrupt_mount.mounts, {path: "/sandbox/badm", target: "/outside"})
    expect SimFdTable.table_get(corrupt_mount, 0).reason to be "bad_table"
end

test "fd-table-dup: non-file kinds never expose synthetic size-backed data"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set pipe to SimFdTable.table_open_kind(t, "/dev/pipe0", O_RDWR, "pipe", 12)
    expect pipe.ok to be yes
    set pr to SimFdTable.table_read(pipe.table, pipe.fd, 12)
    expect pr.ok to be yes
    expect pr.read to be 0
    expect pr.offset to be 0
    expect pr.table.ofds[pipe.ofd_id].size to be 0
    expect pr.table.read_bytes to be 0
    set pw to SimFdTable.table_write(pr.table, pipe.fd, 5)
    expect pw.ok to be yes
    expect pw.written to be 5
    expect pw.offset to be 5
    expect pw.table.ofds[pipe.ofd_id].size to be 0
    expect length(pw.table.files) to be 0
    set socket to SimFdTable.table_open_kind(pw.table, "/dev/sock0", O_RDWR, "socket", 9)
    expect socket.ok to be yes
    set sr to SimFdTable.table_read(socket.table, socket.fd, 9)
    expect sr.read to be 0
    expect sr.offset to be 0
    set sw to SimFdTable.table_write(sr.table, socket.fd, 4)
    expect sw.written to be 4
    expect sw.offset to be 4
    expect sw.table.ofds[socket.ofd_id].size to be 0
    expect length(sw.table.files) to be 0
    set nullo to SimFdTable.table_open_kind(sw.table, "/dev/null", O_RDWR, "null", 0)
    expect nullo.ok to be yes
    set nr to SimFdTable.table_read(nullo.table, nullo.fd, 8)
    expect nr.ok to be yes
    expect nr.read to be 0
    expect nr.offset to be 0
    set nw to SimFdTable.table_write(nr.table, nullo.fd, 8)
    expect nw.ok to be yes
    expect nw.written to be 8
    expect nw.offset to be 8
    expect nw.table.ofds[nullo.ofd_id].size to be 0
    set zero to SimFdTable.table_open_kind(nw.table, "/dev/zero", O_RDWR, "zero", 0)
    expect zero.ok to be yes
    set zr to SimFdTable.table_read(zero.table, zero.fd, 6)
    expect zr.ok to be yes
    expect zr.read to be 6
    expect zr.offset to be 6
    expect zr.table.ofds[zero.ofd_id].size to be 0
    set zw to SimFdTable.table_write(zr.table, zero.fd, 6)
    expect zw.ok to be yes
    expect zw.written to be 6
    expect zw.offset to be 12
    expect zw.table.ofds[zero.ofd_id].size to be 0
    set out to SimFdTable.table_open_kind(zw.table, "/dev/stdout", O_WRONLY, "stdout", 4)
    expect out.ok to be yes
    set ow to SimFdTable.table_write(out.table, out.fd, 3)
    expect ow.ok to be yes
    expect ow.written to be 3
    expect ow.offset to be 3
    expect ow.table.ofds[out.ofd_id].size to be 0
    expect length(ow.table.files) to be 0
    set out_read to SimFdTable.table_read(ow.table, out.fd, 3)
    expect out_read.ok to be no
    expect out_read.reason to be "not_readable"
    set stdin to SimFdTable.table_open_kind(ow.table, "/dev/stdin", O_RDONLY, "stdin", 7)
    expect stdin.ok to be yes
    set ir to SimFdTable.table_read(stdin.table, stdin.fd, 7)
    expect ir.ok to be yes
    expect ir.read to be 0
    expect ir.offset to be 0
    expect ir.table.ofds[stdin.ofd_id].size to be 0
    set iw to SimFdTable.table_write(ir.table, stdin.fd, 2)
    expect iw.ok to be no
    expect iw.reason to be "not_writable"
end

test "fd-table-dup: deterministic fuzz sequences preserve descriptor and ofd invariants"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(6)
    set paths to ["/f0", "/f1", "/f2"]
    set kinds to ["file", "pipe"]
    set i to 0
    while i < 64
        set op to i mod 7
        set fd_a to i mod 6
        set fd_b to (i + 3) mod 6
        set res to nothing
        if op is 0 then
            set flags to O_RDWR
            if i mod 4 is 0 then
                set flags to O_RDWR + O_CREAT + O_APPEND
            end
            if i mod 9 is 0 then
                set flags to O_RDWR + O_CREAT + O_TRUNC
            end
            set res to SimFdTable.table_open_kind(t, paths[i mod 3], flags, kinds[i mod 2], i mod 5)
        else if op is 1 then
            set res to SimFdTable.table_dup(t, fd_a)
        else if op is 2 then
            set res to SimFdTable.table_dup_min(t, fd_a, (i + 1) mod 6)
        else if op is 3 then
            set res to SimFdTable.table_dup2(t, fd_a, fd_b)
        else if op is 4 then
            set res to SimFdTable.table_close(t, fd_a)
        else if op is 5 then
            set delta to i mod 5 - 2
            set res to SimFdTable.table_lseek(t, fd_a, delta, i mod 3)
        else
            if i mod 2 is 0 then
                set res to SimFdTable.table_read(t, fd_a, i mod 4)
            else
                set res to SimFdTable.table_write(t, fd_a, i mod 4)
            end
        end
        set t to res.table
        set view to SimFdTable.table_view(t)
        set slots_open to 0
        for each s in view.slots
            if s is not nothing then
                set slots_open to slots_open + 1
                expect s.open to be yes
                expect s.ofd > 0 - 1 to be yes
                expect s.ofd < length(view.ofds) to be yes
            end
        end
        expect slots_open to be SimFdTable.table_open_count(t)
        set open_ofds to 0
        set sum_refs to 0
        for each ofd in view.ofds
            if ofd.open is yes then
                set open_ofds to open_ofds + 1
                expect ofd.refs > 0 to be yes
                expect SimFdTable.ofd_slot_ref_count(t, ofd.id) to be ofd.refs
                set sum_refs to sum_refs + ofd.refs
            else
                expect ofd.refs to be 0
                expect SimFdTable.ofd_slot_ref_count(t, ofd.id) to be 0
            end
        end
        expect open_ofds to be SimFdTable.table_ofd_count(t)
        expect sum_refs to be SimFdTable.table_open_count(t)
        expect length(view.ofds) <= 6 to be yes
        expect SimFdTable.table_open_count(t) <= 6 to be yes
        set seen to []
        for each fid in view.free_ofd_ids
            expect fid > 0 - 1 to be yes
            expect fid < length(view.ofds) to be yes
            set already to no
            for each sid in seen
                if sid is fid then
                    set already to yes
                end
            end
            expect already to be no
            set seen to push(seen, fid)
            expect view.ofds[fid].open to be no
            expect view.ofds[fid].refs to be 0
        end
        set i to i + 1
    end
    set final_view to SimFdTable.table_view(t)
    set final_refs to 0
    for each final_ofd in final_view.ofds
        if final_ofd.open is yes then
            expect final_ofd.refs > 0 to be yes
            set final_refs to final_refs + final_ofd.refs
        end
    end
    expect final_refs to be final_view.open_count
    expect final_view.open_count to be SimFdTable.table_open_count(t)
    expect SimFdTable.table_ofd_count(t) <= final_view.open_count to be yes
    expect SimFdTable.table_get(t, 999).reason to be "bad_fd"
end

test "fd-table-dup: independent opens share canonical file size for reads, SEEK_END, writes, and O_APPEND"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/share", O_RDWR + O_CREAT, 10)
    set t to a.table
    set b to SimFdTable.table_open(t, "/share", O_RDWR + O_APPEND + O_CREAT)
    expect b.ok to be yes
    expect b.entry.size to be 10
    set t to b.table
    set w1 to SimFdTable.table_write(t, a.fd, 5)
    expect w1.ok to be yes
    expect w1.offset to be 5
    set t to w1.table
    expect t.files[0].size to be 10
    expect SimFdTable.table_get(t, a.fd).ofd.size to be 10
    expect SimFdTable.table_get(t, b.fd).ofd.size to be 10
    expect SimFdTable.table_offset(t, b.fd) to be 0
    set w2 to SimFdTable.table_write(t, b.fd, 4)
    expect w2.ok to be yes
    expect w2.offset to be 14
    set t to w2.table
    expect t.files[0].size to be 14
    expect SimFdTable.table_get(t, a.fd).ofd.size to be 14
    expect SimFdTable.table_get(t, b.fd).ofd.size to be 14
    expect SimFdTable.table_offset(t, a.fd) to be 5
    set r1 to SimFdTable.table_read(t, a.fd, 4)
    expect r1.ok to be yes
    expect r1.read to be 4
    expect r1.offset to be 9
    set t to r1.table
    expect SimFdTable.table_get(t, b.fd).ofd.size to be 14
    set end_a to SimFdTable.table_lseek(t, a.fd, 0, SEEK_END)
    expect end_a.ok to be yes
    expect end_a.offset to be 14
    set c to SimFdTable.table_open(end_a.table, "/share", O_RDWR + O_APPEND + O_CREAT)
    expect c.entry.size to be 14
    set t to c.table
    set w3 to SimFdTable.table_write(t, c.fd, 3)
    expect w3.ok to be yes
    expect w3.offset to be 17
    set t to w3.table
    expect t.files[0].size to be 17
    expect SimFdTable.table_get(t, a.fd).ofd.size to be 17
    expect SimFdTable.table_get(t, b.fd).ofd.size to be 17
    set w4 to SimFdTable.table_write(t, b.fd, 2)
    expect w4.ok to be yes
    expect w4.offset to be 19
    set t to w4.table
    expect t.files[0].size to be 19
    expect SimFdTable.table_get(t, a.fd).ofd.size to be 19
    expect SimFdTable.table_get(t, c.fd).ofd.size to be 19
    set end_b to SimFdTable.table_lseek(t, b.fd, 0, SEEK_END)
    expect end_b.offset to be 19
    set seek_a to SimFdTable.table_lseek(end_b.table, a.fd, 5, SEEK_SET)
    expect seek_a.offset to be 5
    set r_before to SimFdTable.table_read(seek_a.table, a.fd, 100)
    expect r_before.read to be 14
    set tr to SimFdTable.table_open(r_before.table, "/share", O_WRONLY + O_TRUNC + O_CREAT)
    expect tr.ok to be yes
    expect tr.entry.size to be 0
    expect tr.table.files[0].size to be 0
    expect SimFdTable.table_get(tr.table, a.fd).ofd.size to be 0
    expect SimFdTable.table_get(tr.table, b.fd).ofd.size to be 0
    expect SimFdTable.table_get(tr.table, c.fd).ofd.size to be 0
    set r_zero to SimFdTable.table_read(tr.table, a.fd, 10)
    expect r_zero.ok to be yes
    expect r_zero.read to be 0
end

test "fd-table-dup: all dup variants reject revoked descriptions before any allocation or target mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set bump to SimFdTable.table_policy_bump(t)
    expect bump.ok to be yes
    set t to bump.table
    set refused_dup to SimFdTable.table_dup(t, a.fd)
    expect refused_dup.ok to be no
    expect refused_dup.reason to be "path_changed"
    expect refused_dup.errno to be EACCES
    expect refused_dup.fd to be 0 - 1
    set refused_min to SimFdTable.table_dup_min(t, a.fd, 3)
    expect refused_min.ok to be no
    expect refused_min.reason to be "path_changed"
    expect refused_min.errno to be EACCES
    expect refused_min.fd to be 0 - 1
    set refused_min_flags to SimFdTable.table_dup_min_flags(t, a.fd, 4, O_CLOEXEC)
    expect refused_min_flags.ok to be no
    expect refused_min_flags.reason to be "path_changed"
    expect refused_min_flags.errno to be EACCES
    set refused_cloexec to SimFdTable.table_dup_cloexec(t, a.fd)
    expect refused_cloexec.ok to be no
    expect refused_cloexec.reason to be "path_changed"
    expect refused_cloexec.errno to be EACCES
    set refused_dup2 to SimFdTable.table_dup2(t, a.fd, b.fd)
    expect refused_dup2.ok to be no
    expect refused_dup2.reason to be "path_changed"
    expect refused_dup2.errno to be EACCES
    expect refused_dup2.table.slots[b.fd].ofd to be b.ofd_id
    expect SimFdTable.table_get(refused_dup2.table, b.fd).entry.path to be "/b"
    set refused_dup3 to SimFdTable.table_dup3(t, a.fd, b.fd, O_CLOEXEC)
    expect refused_dup3.ok to be no
    expect refused_dup3.reason to be "path_changed"
    expect refused_dup3.errno to be EACCES
    expect refused_dup3.table.slots[b.fd].ofd to be b.ofd_id
    expect refused_dup3.table.slots[b.fd].cloexec to be no
    expect SimFdTable.table_get(refused_dup3.table, b.fd).entry.path to be "/b"
    set refused_same2 to SimFdTable.table_dup2(t, a.fd, a.fd)
    expect refused_same2.ok to be no
    expect refused_same2.reason to be "path_changed"
    expect refused_same2.errno to be EACCES
    set refused_same3 to SimFdTable.table_dup3(t, a.fd, a.fd, 0)
    expect refused_same3.ok to be no
    expect refused_same3.reason to be "same_fd"
    expect refused_same3.errno to be EINVAL
    set after to refused_same3.table
    expect SimFdTable.table_refs(after, a.fd) to be 1
    expect SimFdTable.table_refs(after, b.fd) to be 1
    expect SimFdTable.table_open_count(after) to be 2
    expect SimFdTable.table_ofd_count(after) to be 2
    expect after.dup_count to be 0
    expect after.dup2_count to be 0
    expect after.dup3_count to be 0
    expect after.slots[2] to be nothing
    expect after.slots[3] to be nothing
    expect after.slots[4] to be nothing
    expect length(after.free_ofd_ids) to be 0
    set t2 to SimFdTable.table_new(8)
    set file to SimFdTable.table_open(t2, "/file", O_RDWR + O_CREAT)
    set t2 to file.table
    set link to SimFdTable.table_add_symlink(t2, "/file", "/elsewhere")
    expect link.ok to be yes
    set refused_link to SimFdTable.table_dup(link.table, file.fd)
    expect refused_link.ok to be no
    expect refused_link.reason to be "path_changed"
    expect refused_link.errno to be EACCES
    expect SimFdTable.table_refs(refused_link.table, file.fd) to be 1
    expect refused_link.table.dup_count to be 0
    expect refused_link.table.slots[1] to be nothing
    set t3 to SimFdTable.table_new(8)
    set sandboxed to SimFdTable.table_open(t3, "/sandbox/a", O_RDWR + O_CREAT)
    set root to SimFdTable.table_set_root(sandboxed.table, "/sandbox")
    expect root.ok to be yes
    set refused_root to SimFdTable.table_dup_min(root.table, sandboxed.fd, 0)
    expect refused_root.ok to be no
    expect refused_root.reason to be "path_changed"
    expect refused_root.errno to be EACCES
    expect SimFdTable.table_refs(refused_root.table, sandboxed.fd) to be 1
    expect refused_root.table.slots[1] to be nothing
end

test "fd-table-dup: malformed numeric arguments are rejected across all descriptor APIs without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set target to SimFdTable.table_open(t, "/target", O_RDONLY + O_CREAT)
    set t to target.table
    set bads to [nothing, "", "0", "1", "NaN", "Infinity", yes, no, 1.5, 0 - 0.5, 0 - 1, MAX_BYTES + 1, 1e308, 0 - 1e308]
    for each bad in bads
        set bad_open_sized to SimFdTable.table_open_sized(t, "/bad", O_RDWR + O_CREAT, bad)
        expect bad_open_sized.ok to be no
        expect bad_open_sized.reason to be "bad_size"
        expect bad_open_sized.errno to be EINVAL
        expect bad_open_sized.fd to be 0 - 1
        expect SimFdTable.table_open_count(bad_open_sized.table) to be 2
        set bad_open_kind to SimFdTable.table_open_kind(t, "/bad", O_RDWR, "file", bad)
        expect bad_open_kind.ok to be no
        expect bad_open_kind.reason to be "bad_size"
        expect bad_open_kind.errno to be EINVAL
        expect SimFdTable.table_open_count(bad_open_kind.table) to be 2
        set bad_flags_open to SimFdTable.table_open(t, "/bad", bad)
        expect bad_flags_open.ok to be no
        expect bad_flags_open.reason to be "bad_flags"
        expect bad_flags_open.errno to be EINVAL
        expect SimFdTable.table_open_count(bad_flags_open.table) to be 2
        set bad_read to SimFdTable.table_read(t, o.fd, bad)
        expect bad_read.ok to be no
        expect bad_read.reason to be "bad_length"
        expect bad_read.errno to be EINVAL
        expect SimFdTable.table_offset(bad_read.table, o.fd) to be 0
        expect bad_read.table.read_bytes to be 0
        set bad_write to SimFdTable.table_write(t, o.fd, bad)
        expect bad_write.ok to be no
        expect bad_write.reason to be "bad_length"
        expect bad_write.errno to be EINVAL
        expect SimFdTable.table_offset(bad_write.table, o.fd) to be 0
        expect bad_write.table.write_bytes to be 0
        expect bad_write.table.files[0].size to be 4
        set bad_set to SimFdTable.table_set_offset(t, o.fd, bad)
        expect bad_set.ok to be no
        expect bad_set.reason to be "bad_offset"
        expect bad_set.errno to be EINVAL
        expect bad_set.offset to be 0 - 1
        expect SimFdTable.table_offset(bad_set.table, o.fd) to be 0
        set bad_seek to SimFdTable.table_lseek(t, o.fd, bad, SEEK_SET)
        expect bad_seek.ok to be no
        expect bad_seek.reason to be "bad_offset"
        expect bad_seek.errno to be EINVAL
        expect bad_seek.offset to be 0 - 1
        expect SimFdTable.table_offset(bad_seek.table, o.fd) to be 0
        set bad_min to SimFdTable.table_dup_min(t, o.fd, bad)
        expect bad_min.ok to be no
        expect bad_min.reason to be "bad_min_fd"
        expect bad_min.errno to be EINVAL
        expect bad_min.fd to be 0 - 1
        set bad_alloc to SimFdTable.table_alloc_slot(t, bad)
        expect bad_alloc.ok to be no
        expect bad_alloc.reason to be "bad_min_fd"
        expect bad_alloc.errno to be EINVAL
        set bad_old_dup to SimFdTable.table_dup(t, bad)
        expect bad_old_dup.ok to be no
        expect bad_old_dup.reason to be "bad_fd"
        expect bad_old_dup.errno to be EBADF
        set bad_old_min to SimFdTable.table_dup_min(t, bad, 0)
        expect bad_old_min.ok to be no
        expect bad_old_min.reason to be "bad_fd"
        expect bad_old_min.errno to be EBADF
        set bad_new_dup2 to SimFdTable.table_dup2(t, o.fd, bad)
        expect bad_new_dup2.ok to be no
        expect bad_new_dup2.reason to be "bad_fd"
        expect bad_new_dup2.errno to be EBADF
        set bad_old_dup2 to SimFdTable.table_dup2(t, bad, target.fd)
        expect bad_old_dup2.ok to be no
        expect bad_old_dup2.reason to be "bad_fd"
        expect bad_old_dup2.errno to be EBADF
        set bad_new_dup3 to SimFdTable.table_dup3(t, o.fd, bad, 0)
        expect bad_new_dup3.ok to be no
        expect bad_new_dup3.reason to be "bad_fd"
        expect bad_new_dup3.errno to be EBADF
        set bad_old_dup3 to SimFdTable.table_dup3(t, bad, target.fd, 0)
        expect bad_old_dup3.ok to be no
        expect bad_old_dup3.reason to be "bad_fd"
        expect bad_old_dup3.errno to be EBADF
        set bad_flags_min to SimFdTable.table_dup_min_flags(t, o.fd, 3, bad)
        expect bad_flags_min.ok to be no
        expect bad_flags_min.reason to be "bad_flags"
        expect bad_flags_min.errno to be EINVAL
        set bad_flags_dup3 to SimFdTable.table_dup3(t, o.fd, 3, bad)
        expect bad_flags_dup3.ok to be no
        expect bad_flags_dup3.reason to be "bad_flags"
        expect bad_flags_dup3.errno to be EINVAL
        set type_bad_min to SimFdTable.table_dup_min_flags(t, o.fd, 3, "0")
        expect type_bad_min.ok to be no
        expect type_bad_min.reason to be "bad_flags"
        set type_bad_dup3 to SimFdTable.table_dup3(t, o.fd, 3, "1030")
        expect type_bad_dup3.ok to be no
        expect type_bad_dup3.reason to be "bad_flags"
        set bool_bad_min to SimFdTable.table_dup_min_flags(t, o.fd, 3, yes)
        expect bool_bad_min.ok to be no
        expect bool_bad_min.reason to be "bad_flags"
        set bool_bad_dup3 to SimFdTable.table_dup3(t, o.fd, 3, nothing)
        expect bool_bad_dup3.ok to be no
        expect bool_bad_dup3.reason to be "bad_flags"
        expect SimFdTable.table_open_count(t) to be 2
        expect SimFdTable.table_ofd_count(t) to be 2
        expect SimFdTable.table_refs(t, o.fd) to be 1
        expect SimFdTable.table_refs(t, target.fd) to be 1
        expect SimFdTable.table_get(t, target.fd).entry.path to be "/target"
        expect t.slots[2] to be nothing
        expect t.slots[3] to be nothing
    end
    expect SimFdTable.is_whole_number("NaN") to be no
    expect SimFdTable.is_whole_number("Infinity") to be no
    expect SimFdTable.is_whole_number(yes) to be no
    expect SimFdTable.is_whole_number(no) to be no
    expect SimFdTable.valid_integer("NaN", 0, 10) to be no
end

test "fd-table-dup: distinct-path metadata persists after close"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set paths to ["/a", "/b", "/c"]
    for each path in paths
        set o to SimFdTable.table_open(t, path, O_RDWR + O_CREAT)
        expect o.ok to be yes
        set t to o.table
        set w to SimFdTable.table_write(t, o.fd, 3)
        expect w.ok to be yes
        set t to w.table
        set c to SimFdTable.table_close(t, o.fd)
        expect c.ok to be yes
        set t to c.table
    end
    expect length(t.files) to be 3
    expect t.files[0].path to be "/a"
    expect t.files[1].path to be "/b"
    expect t.files[2].path to be "/c"
    expect t.files[0].size to be 3
    set reopen to SimFdTable.table_open(t, "/b", O_RDWR)
    expect reopen.ok to be yes
    expect reopen.entry.size to be 3
    set excl to SimFdTable.table_open(reopen.table, "/b", O_RDWR + O_CREAT + O_EXCL)
    expect excl.ok to be no
    expect excl.reason to be "exists"
    expect excl.errno to be EEXIST
end
test "fd-table-dup: public table APIs reject nil and non-table records without trapping"
    import SimFdTable
    import SimFdTableTestHooks
    set bads to [nothing, 7, "fd_table", {kind: "not_fd_table"}, {kind: "fd_table"}]
    for each bad in bads
        set r1 to SimFdTable.table_alloc_slot(bad, 0)
        expect r1.ok to be no
        expect r1.reason to be "bad_table"
        expect r1.errno to be EINVAL
        set r2 to SimFdTable.table_get(bad, 0)
        expect r2.ok to be no
        expect r2.reason to be "bad_table"
        expect r2.errno to be EINVAL
        set r3 to SimFdTable.table_open(bad, "/x", O_RDONLY + O_CREAT)
        expect r3.ok to be no
        expect r3.reason to be "bad_table"
        expect r3.errno to be EINVAL
        set r4 to SimFdTable.table_add_symlink(bad, "/l", "/t")
        expect r4.ok to be no
        expect r4.reason to be "bad_table"
        expect r4.errno to be EINVAL
        set r5 to SimFdTable.table_add_mount(bad, "/m", "/t")
        expect r5.ok to be no
        expect r5.reason to be "bad_table"
        expect r5.errno to be EINVAL
        set r6 to SimFdTable.table_set_root(bad, "/")
        expect r6.ok to be no
        expect r6.reason to be "bad_table"
        set r7 to SimFdTable.table_policy_bump(bad)
        expect r7.ok to be no
        expect r7.reason to be "bad_table"
        expect SimFdTable.table_open_count(bad) to be 0
        expect SimFdTable.table_ofd_count(bad) to be 0
        expect length(SimFdTable.table_view(bad).slots) to be 0
        expect SimFdTable.ofd_get(bad, 0).ok to be no
        expect SimFdTable.ofd_slot_ref_count(bad, 0) to be 0
        expect SimFdTable.fd_open(bad, "/x", O_RDONLY).ok to be no
        expect SimFdTable.fd_close(bad, 0).ok to be no
        expect SimFdTable.fd_read(bad, 0, 1).ok to be no
        expect SimFdTable.fd_write(bad, 0, 1).ok to be no
    end
end

test "fd-table-dup: open enforces O_CREAT ENOENT and O_EXCL persistence"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set ro_miss to SimFdTable.table_open(t, "/missing", O_RDONLY)
    expect ro_miss.ok to be no
    expect ro_miss.reason to be "not_found"
    expect ro_miss.errno to be ENOENT
    expect length(ro_miss.table.files) to be 0
    expect length(ro_miss.table.ofds) to be 0
    expect ro_miss.table.open_count to be 0
    set wr_miss to SimFdTable.table_open(t, "/missing", O_WRONLY)
    expect wr_miss.ok to be no
    expect wr_miss.errno to be ENOENT
    set rw_miss to SimFdTable.table_open(t, "/missing", O_RDWR)
    expect rw_miss.ok to be no
    expect rw_miss.errno to be ENOENT
    set sized_miss to SimFdTable.table_open_sized(t, "/missing", O_RDWR, 9)
    expect sized_miss.ok to be no
    expect sized_miss.errno to be ENOENT
    set excl_miss to SimFdTable.table_open(t, "/missing", O_RDONLY + O_EXCL)
    expect excl_miss.ok to be no
    expect excl_miss.reason to be "not_found"
    expect excl_miss.errno to be ENOENT
    expect length(excl_miss.table.files) to be 0

    set created to SimFdTable.table_open(t, "/missing", O_RDONLY + O_CREAT)
    expect created.ok to be yes
    expect created.fd to be 0
    expect length(created.table.files) to be 1
    expect created.table.files[0].path to be "/missing"
    set t to created.table
    set excl_exist to SimFdTable.table_open(t, "/missing", O_RDONLY + O_CREAT + O_EXCL)
    expect excl_exist.ok to be no
    expect excl_exist.reason to be "exists"
    expect excl_exist.errno to be EEXIST
    expect SimFdTable.table_open_count(excl_exist.table) to be 1

    set excl_only to SimFdTable.table_open(t, "/missing", O_RDONLY + O_EXCL)
    expect excl_only.ok to be yes
    expect excl_only.fd to be 1
    set t to excl_only.table
    set rw to SimFdTable.table_open(t, "/missing", O_RDWR + O_CREAT)
    expect rw.ok to be yes
    expect rw.fd to be 2
    set t to rw.table
    set w to SimFdTable.table_write(t, rw.fd, 7)
    expect w.ok to be yes
    set t to w.table
    set c0 to SimFdTable.table_close(t, 0)
    set c1 to SimFdTable.table_close(c0.table, 1)
    set c2 to SimFdTable.table_close(c1.table, 2)
    expect c2.ok to be yes
    set t to c2.table
    expect length(t.files) to be 1
    expect t.files[0].path to be "/missing"
    expect t.files[0].size to be 7

    set reopened to SimFdTable.table_open(t, "/missing", O_RDWR)
    expect reopened.ok to be yes
    expect reopened.entry.size to be 7
    set excl_after_close to SimFdTable.table_open(reopened.table, "/missing", O_RDWR + O_CREAT + O_EXCL)
    expect excl_after_close.ok to be no
    expect excl_after_close.reason to be "exists"
    expect excl_after_close.errno to be EEXIST
    expect length(excl_after_close.table.files) to be 1
    set r to SimFdTable.table_read(reopened.table, reopened.fd, 2)
    expect r.ok to be yes
    expect r.read to be 2
end
test "fd-table-dup: mount aliases share canonical file identity for size, truncate, and append"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set m to SimFdTable.table_add_mount(t, "/alias", "/real")
    expect m.ok to be yes
    set t to m.table
    set direct to SimFdTable.table_open(t, "/real/file", O_RDWR + O_CREAT)
    expect direct.ok to be yes
    set t to direct.table
    set w1 to SimFdTable.table_write(t, direct.fd, 6)
    expect w1.ok to be yes
    set t to w1.table
    expect length(t.files) to be 1
    expect t.files[0].path to be "/real/file"
    expect t.files[0].size to be 6
    set alias to SimFdTable.table_open(t, "/alias/file", O_RDWR + O_APPEND + O_CREAT)
    expect alias.ok to be yes
    expect alias.entry.path to be "/real/file"
    expect alias.entry.size to be 6
    expect alias.table.ofds[alias.ofd_id].guard_path to be "/real/file"
    set t to alias.table
    set w2 to SimFdTable.table_write(t, alias.fd, 4)
    expect w2.ok to be yes
    expect w2.offset to be 10
    set t to w2.table
    expect t.files[0].size to be 10
    expect SimFdTable.table_get(t, direct.fd).ofd.size to be 10
    expect SimFdTable.table_get(t, alias.fd).ofd.size to be 10
    set trunc to SimFdTable.table_open(t, "/alias/file", O_WRONLY + O_TRUNC + O_CREAT)
    expect trunc.ok to be yes
    expect trunc.table.files[0].size to be 0
    expect SimFdTable.table_get(trunc.table, direct.fd).ofd.size to be 0
    expect SimFdTable.table_get(trunc.table, alias.fd).ofd.size to be 0
    set endseal to SimFdTable.table_lseek(trunc.table, direct.fd, 0, SEEK_END)
    expect endseal.ok to be yes
    expect endseal.offset to be 0
end

test "fd-table-dup: symlink and mount tables enforce caps while allowing replacement"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set i to 0
    while i < MAX_SYMLINKS
        set path to "/syms/" + "s"
        set j to 0
        while j < i
            set path to path + "s"
            set j to j + 1
        end
        set r to SimFdTable.table_add_symlink(t, path, "/target")
        expect r.ok to be yes
        set t to r.table
        set i to i + 1
    end
    expect length(t.symlinks) to be MAX_SYMLINKS
    set over to SimFdTable.table_add_symlink(t, "/syms/overflow", "/target")
    expect over.ok to be no
    expect over.errno to be ENOSPC
    expect length(over.table.symlinks) to be MAX_SYMLINKS
    set repl to SimFdTable.table_add_symlink(t, "/syms/s", "/other")
    expect repl.ok to be yes
    expect length(repl.table.symlinks) to be MAX_SYMLINKS
    set t2 to SimFdTable.table_new(8)
    set i to 0
    while i < MAX_MOUNTS
        set path to "/mnts/" + "m"
        set j to 0
        while j < i
            set path to path + "m"
            set j to j + 1
        end
        set target to "/tgts/" + "t"
        set j to 0
        while j < i
            set target to target + "t"
            set j to j + 1
        end
        set r to SimFdTable.table_add_mount(t2, path, target)
        expect r.ok to be yes
        set t2 to r.table
        set i to i + 1
    end
    expect length(t2.mounts) to be MAX_MOUNTS
    set mover to SimFdTable.table_add_mount(t2, "/mnts/overflow", "/tgts/x")
    expect mover.ok to be no
    expect mover.errno to be ENOSPC
    expect length(mover.table.mounts) to be MAX_MOUNTS
    set mrepl to SimFdTable.table_add_mount(t2, "/mnts/m", "/tgts/replaced")
    expect mrepl.ok to be yes
    expect length(mrepl.table.mounts) to be MAX_MOUNTS
    expect mrepl.table.mounts[0].path to be "/mnts/m"
    expect mrepl.table.mounts[0].target to be "/tgts/replaced"
    set mdup to SimFdTable.table_add_mount(mrepl.table, "/mnts/m", "/tgts/replaced")
    expect mdup.ok to be yes
    expect length(mdup.table.mounts) to be MAX_MOUNTS
end

test "fd-table-dup: exported path predicates fail closed on malformed byte lists"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.path_bytes_have_control(nothing) to be yes
    expect SimFdTable.path_bytes_have_control("47") to be yes
    expect SimFdTable.path_bytes_have_control(["x"]) to be yes
    expect SimFdTable.path_bytes_have_control([47, nothing]) to be yes
    expect SimFdTable.path_bytes_have_control([47, 256]) to be yes
    expect SimFdTable.path_bytes_have_control([47, 0 - 1]) to be yes
    expect SimFdTable.path_has_dot_segment(nothing) to be yes
    expect SimFdTable.path_has_dot_segment(["x"]) to be yes
    expect SimFdTable.path_has_dot_segment([47, nothing]) to be yes
    expect SimFdTable.path_has_dot_segment([47, 256]) to be yes
    expect SimFdTable.path_has_empty_segment(nothing) to be yes
    expect SimFdTable.path_has_empty_segment(["x"]) to be yes
    expect SimFdTable.path_has_empty_segment([47, nothing]) to be yes
    expect SimFdTable.path_has_empty_segment([47, 256]) to be yes
end

test "fd-table-dup: complete malformed table records are rejected without traps"
    import SimFdTable
    import SimFdTableTestHooks
    set bads to []

    set t1 to SimFdTable.table_new(1)
    set t1.slots to []
    set bads to push(bads, t1)

    set t2 to SimFdTable.table_new(1)
    set t2.slots to [7]
    set bads to push(bads, t2)

    set t3 to SimFdTable.table_new(1)
    set t3.slots to [{open: no, ofd: 0, cloexec: no}]
    set bads to push(bads, t3)

    set t4 to SimFdTable.table_new(1)
    set t4.slots to [{open: yes, ofd: 9, cloexec: no}]
    set bads to push(bads, t4)

    set t5 to SimFdTable.table_new(1)
    set opened5 to SimFdTable.table_open(t5, "/a", O_RDWR + O_CREAT)
    set forged5 to opened5.table
    set forged_ofd5 to forged5.ofds[0]
    set forged_ofd5.refs to 2
    set forged5.ofds to SimFdTable.list_set(forged5.ofds, 0, forged_ofd5)
    set bads to push(bads, forged5)

    set t6 to SimFdTable.table_new(1)
    set opened6 to SimFdTable.table_open(t6, "/a", O_RDWR + O_CREAT)
    set forged6 to opened6.table
    set forged_ofd6 to forged6.ofds[0]
    set forged_ofd6.open to no
    set forged6.ofds to SimFdTable.list_set(forged6.ofds, 0, forged_ofd6)
    set bads to push(bads, forged6)

    set t7 to SimFdTable.table_new(1)
    set opened7 to SimFdTable.table_open(t7, "/a", O_RDWR + O_CREAT)
    set forged7 to opened7.table
    set forged_ofd7 to forged7.ofds[0]
    set forged_ofd7.guard_path to "/../escape"
    set forged7.ofds to SimFdTable.list_set(forged7.ofds, 0, forged_ofd7)
    set bads to push(bads, forged7)

    set t8 to SimFdTable.table_new(1)
    set t8.root to "relative/root"
    set bads to push(bads, t8)

    set t9 to SimFdTable.table_new(1)
    set t9.open_count to 0 - 1
    set bads to push(bads, t9)

    set t10 to SimFdTable.table_new(1)
    set t10.dup_count to 1.5
    set bads to push(bads, t10)

    set t11 to SimFdTable.table_new(1)
    set closed_ofd11 to {id: 0, kind: "file", path: "/a", flags: O_RDONLY, offset: 0, size: 0, refs: 0, open: no, readable: yes, writable: no, append: no, reads: 0, writes: 0, seeks: 0, guard_root: "/", guard_epoch: 0, guard_path: "/a"}
    set t11.ofds to [closed_ofd11]
    set t11.free_ofd_ids to [0, 0]
    set bads to push(bads, t11)

    set t12 to SimFdTable.table_new(1)
    set t12.files to [{path: "relative/file", size: 0}]
    set bads to push(bads, t12)

    set t13 to SimFdTable.table_new(1)
    set t13.symlinks to [{path: "/l", target: "/../bad"}]
    set bads to push(bads, t13)

    set t14 to SimFdTable.table_new(1)
    set t14.mounts to [{path: "/m", target: "/../bad"}]
    set bads to push(bads, t14)

    set t15 to SimFdTable.table_new(1)
    set forged_ofd15 to {id: 4, kind: "file", path: "/a", flags: O_RDONLY, offset: 0, size: 0, refs: 0, open: no, readable: yes, writable: no, append: no, reads: 0, writes: 0, seeks: 0, guard_root: "/", guard_epoch: 0, guard_path: "/a"}
    set t15.ofds to [forged_ofd15]
    set t15.free_ofd_ids to [0]
    set bads to push(bads, t15)

    set t16 to SimFdTable.table_new(1)
    set orphan_ofd16 to {id: 0, kind: "file", path: "/a", flags: O_RDONLY, offset: 0, size: 0, refs: 0, open: yes, readable: yes, writable: no, append: no, reads: 0, writes: 0, seeks: 0, guard_root: "/", guard_epoch: 0, guard_path: "/a"}
    set t16.ofds to [orphan_ofd16]
    set bads to push(bads, t16)

    set t17 to SimFdTable.table_new(1)
    set t17.symlinks to [{path: "/", target: "/sandbox"}]
    set bads to push(bads, t17)

    set t18 to SimFdTable.table_new(1)
    set t18.mounts to [{path: "/", target: "/sandbox"}]
    set bads to push(bads, t18)

    for each bad in bads
        expect SimFdTable.table_get(bad, 0).reason to be "bad_table"
        set r_alloc to SimFdTable.table_alloc_slot(bad, 0)
        expect r_alloc.ok to be no
        expect r_alloc.reason to be "bad_table"
        expect r_alloc.errno to be EINVAL
        set r_get to SimFdTable.table_get(bad, 0)
        expect r_get.ok to be no
        expect r_get.reason to be "bad_table"
        expect r_get.errno to be EINVAL
        set r_open to SimFdTable.table_open(bad, "/x", O_RDONLY + O_CREAT)
        expect r_open.ok to be no
        expect r_open.reason to be "bad_table"
        set r_dup to SimFdTable.table_dup(bad, 0)
        expect r_dup.ok to be no
        set r_dup2 to SimFdTable.table_dup2(bad, 0, 1)
        expect r_dup2.ok to be no
        set r_dup3 to SimFdTable.table_dup3(bad, 0, 1, 0)
        expect r_dup3.ok to be no
        expect SimFdTable.ofd_get(bad, 0).ok to be no
        expect SimFdTable.table_open_count(bad) to be 0
        expect SimFdTable.table_ofd_count(bad) to be 0
        expect length(SimFdTable.table_view(bad).slots) to be 0
    end
    set valid to SimFdTable.table_new(2)
    set valid_open to SimFdTable.table_open(valid, "/ok", O_RDWR + O_CREAT)
    expect SimFdTable.table_get(valid_open.table, 0).ok to be yes
end

test "fd-table-dup: reference drift is rejected by validation and install paths"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set forged_high to o.table
    set high_ofd to forged_high.ofds[0]
    set high_ofd.refs to 2
    set forged_high.ofds to SimFdTable.list_set(forged_high.ofds, 0, high_ofd)
    set high_dup to SimFdTable.table_dup(forged_high, o.fd)
    expect high_dup.ok to be no
    expect high_dup.reason to be "bad_table"
    set high_dup2 to SimFdTable.table_dup2(forged_high, o.fd, 1)
    expect high_dup2.ok to be no
    expect high_dup2.reason to be "bad_table"
    set high_get to SimFdTable.table_get(forged_high, o.fd)
    expect high_get.ok to be no
    expect high_get.reason to be "bad_table"
    set forged_low to o.table
    set low_ofd to forged_low.ofds[0]
    set low_ofd.refs to 0
    set forged_low.ofds to SimFdTable.list_set(forged_low.ofds, 0, low_ofd)
    set low_dup to SimFdTable.table_dup(forged_low, o.fd)
    expect low_dup.ok to be no
    expect low_dup.reason to be "bad_table"
    set clean to SimFdTable.table_new(4)
    set clean_open to SimFdTable.table_open(clean, "/clean", O_RDWR + O_CREAT)
    set clean_dup to SimFdTable.table_dup(clean_open.table, 0)
    expect clean_dup.ok to be yes
    expect clean_dup.refs to be 2
    expect SimFdTable.table_get(clean_dup.table, 0).ok to be yes
end

test "fd-table-dup: dup2 and dup3 preserve persisted files when replacing descriptions"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set b to SimFdTable.table_open(a.table, "/b", O_RDWR + O_CREAT)
    expect length(b.table.files) to be 2
    set d2 to SimFdTable.table_dup2(b.table, a.fd, b.fd)
    expect d2.ok to be yes
    expect length(d2.table.files) to be 2
    expect d2.table.files[0].path to be "/a"
    expect d2.table.files[1].path to be "/b"
    expect SimFdTable.ofd_get(d2.table, b.ofd_id).reason to be "closed"
    expect length(d2.table.free_ofd_ids) to be 1
    expect SimFdTable.table_open_count(d2.table) to be 2
    set reopen_b to SimFdTable.table_open(d2.table, "/b", O_RDWR)
    expect reopen_b.ok to be yes

    set t2 to SimFdTable.table_new(8)
    set a2 to SimFdTable.table_open(t2, "/a2", O_RDWR + O_CREAT)
    set b2 to SimFdTable.table_open(a2.table, "/b2", O_RDWR + O_CREAT)
    set d3 to SimFdTable.table_dup3(b2.table, a2.fd, b2.fd, O_CLOEXEC)
    expect d3.ok to be yes
    expect length(d3.table.files) to be 2
    expect d3.table.files[0].path to be "/a2"
    expect d3.table.files[1].path to be "/b2"
    expect SimFdTable.ofd_get(d3.table, b2.ofd_id).reason to be "closed"
    expect length(d3.table.free_ofd_ids) to be 1

    set t3 to SimFdTable.table_new(8)
    set a3 to SimFdTable.table_open(t3, "/shared_a", O_RDWR + O_CREAT)
    set b3 to SimFdTable.table_open(a3.table, "/shared_b", O_RDWR + O_CREAT)
    set db to SimFdTable.table_dup(b3.table, b3.fd)
    expect length(db.table.files) to be 2
    set r1 to SimFdTable.table_dup2(db.table, a3.fd, b3.fd)
    expect r1.ok to be yes
    expect length(r1.table.files) to be 2
    expect SimFdTable.table_refs(r1.table, db.fd) to be 1
    set r2 to SimFdTable.table_dup3(r1.table, a3.fd, db.fd, 0)
    expect r2.ok to be yes
    expect length(r2.table.files) to be 2
    expect r2.table.files[0].path to be "/shared_a"
    expect r2.table.files[1].path to be "/shared_b"
    expect SimFdTable.ofd_get(r2.table, b3.ofd_id).reason to be "closed"
end
test "fd-table-dup: full file metadata rejects new creation without bypassing MAX_FILES"
    import SimFdTable
    import SimFdTableTestHooks
    set letters to ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p"]
    set files to []
    for each a in letters
        for each b in letters
            set files to push(files, {path: "/f/" + a + b, size: 0})
        end
    end
    expect length(files) to be MAX_FILES
    set t to SimFdTable.table_new(4)
    set t.files to files
    set o to SimFdTable.table_open(t, "/lazy", O_WRONLY + O_CREAT)
    expect o.ok to be no
    expect o.reason to be "too_many_files"
    expect o.errno to be ENOSPC
    expect o.fd to be -1
    expect length(o.table.files) to be MAX_FILES
    expect SimFdTable.table_open_count(o.table) to be 0
    set missing to SimFdTable.table_open(t, "/lazy", O_WRONLY)
    expect missing.ok to be no
    expect missing.reason to be "not_found"
    expect missing.errno to be ENOENT
    expect length(missing.table.files) to be MAX_FILES
    set existing to SimFdTable.table_open(t, "/f/aa", O_WRONLY)
    expect existing.ok to be yes
    expect length(existing.table.files) to be MAX_FILES
    set w to SimFdTable.table_write(existing.table, existing.fd, 4)
    expect w.ok to be yes
    expect w.written to be 4
    expect length(w.table.files) to be MAX_FILES
    expect w.table.files[0].path to be "/f/aa"
    expect w.table.files[0].size to be 4
end
test "fd-table-dup: forged open_count and missing closed OFD free entries fail validation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set forged_low to a.table
    set forged_low.open_count to 0
    expect SimFdTable.table_get(forged_low, a.fd).reason to be "bad_table"
    expect SimFdTable.table_dup(forged_low, a.fd).ok to be no
    expect SimFdTable.table_open(forged_low, "/b", O_RDONLY + O_CREAT).reason to be "bad_table"
    set forged_high to a.table
    set forged_high.open_count to 2
    expect SimFdTable.table_get(forged_high, a.fd).reason to be "bad_table"
    expect SimFdTable.table_close(forged_high, a.fd).ok to be no
    set t2 to SimFdTable.table_new(4)
    set b to SimFdTable.table_open(t2, "/b", O_RDWR + O_CREAT)
    set c to SimFdTable.table_close(b.table, b.fd)
    expect c.ok to be yes
    expect length(c.table.free_ofd_ids) to be 1
    set forged_free to c.table
    set forged_free.free_ofd_ids to []
    expect SimFdTable.table_get(forged_free, 0).reason to be "bad_table"
    expect SimFdTable.table_open(forged_free, "/next", O_RDWR + O_CREAT).reason to be "bad_table"
end

test "fd-table-dup: multibyte mount aliases resolve with byte-exact suffixes"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set m to SimFdTable.table_add_mount(t, "/mnt/é", "/réel")
    expect m.ok to be yes
    set o to SimFdTable.table_open(m.table, "/mnt/é/数据.txt", O_RDWR + O_CREAT)
    expect o.ok to be yes
    expect o.entry.path to be "/réel/数据.txt"
    expect o.table.ofds[o.ofd_id].guard_path to be "/réel/数据.txt"

    set t2 to SimFdTable.table_new(8)
    set m1 to SimFdTable.table_add_mount(t2, "/mnt/é", "/réel")
    set m2 to SimFdTable.table_add_mount(m1.table, "/mnt/é/子", "/autre/目录")
    expect m2.ok to be yes
    set nested to SimFdTable.table_open(m2.table, "/mnt/é/子/文件.txt", O_RDWR + O_CREAT)
    expect nested.ok to be yes
    expect nested.table.ofds[nested.ofd_id].guard_path to be "/autre/目录/文件.txt"
    set sibling to SimFdTable.table_open(m2.table, "/mnt/é2/x", O_RDWR + O_CREAT)
    expect sibling.ok to be yes
    expect sibling.table.ofds[sibling.ofd_id].guard_path to be "/mnt/é2/x"
end

test "fd-table-dup: saturated policy epochs are rejected and mutations never saturate"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set forged to a.table
    set forged.policy_epoch to MAX_BYTES
    expect SimFdTable.table_get(forged, a.fd).reason to be "bad_table"
    expect SimFdTable.table_add_mount(forged, "/m", "/r").reason to be "bad_table"
    expect SimFdTable.table_policy_bump(forged).reason to be "bad_table"

    set t2 to SimFdTable.table_new(4)
    set b to SimFdTable.table_open(t2, "/b", O_RDWR + O_CREAT)
    set near to b.table
    set near.policy_epoch to MAX_BYTES - 1
    expect SimFdTable.table_get(near, b.fd).ok to be yes
    set root_res to SimFdTable.table_set_root(near, "/sandbox")
    expect root_res.ok to be no
    expect root_res.reason to be "policy_epoch_exhausted"
    expect root_res.errno to be EINVAL
    expect root_res.table.root to be "/"
    expect root_res.table.policy_epoch to be MAX_BYTES - 1
    set link_res to SimFdTable.table_add_symlink(near, "/l", "/t")
    expect link_res.ok to be no
    expect link_res.reason to be "policy_epoch_exhausted"
    expect length(link_res.table.symlinks) to be 0
    expect link_res.table.policy_epoch to be MAX_BYTES - 1
    set mount_res to SimFdTable.table_add_mount(near, "/m", "/t")
    expect mount_res.ok to be no
    expect mount_res.reason to be "policy_epoch_exhausted"
    expect length(mount_res.table.mounts) to be 0
    expect mount_res.table.policy_epoch to be MAX_BYTES - 1
    set bump_res to SimFdTable.table_policy_bump(near)
    expect bump_res.ok to be no
    expect bump_res.reason to be "policy_epoch_exhausted"
    expect bump_res.table.policy_epoch to be MAX_BYTES - 1
    expect SimFdTable.table_get(bump_res.table, b.fd).ok to be yes

    set t3 to SimFdTable.table_new(4)
    set c to SimFdTable.table_open(t3, "/c", O_RDWR + O_CREAT)
    set almost to c.table
    set almost.policy_epoch to MAX_BYTES - 2
    set link_ok to SimFdTable.table_add_symlink(almost, "/l", "/t")
    expect link_ok.ok to be yes
    expect link_ok.table.policy_epoch to be MAX_BYTES - 1
    set bump_fail to SimFdTable.table_policy_bump(link_ok.table)
    expect bump_fail.ok to be no
    expect bump_fail.reason to be "policy_epoch_exhausted"
    expect bump_fail.table.policy_epoch to be MAX_BYTES - 1
end

test "fd-table-dup: malformed access and capability helpers are total"
    import SimFdTable
    import SimFdTableTestHooks
    set bads to [nothing, "0", "flags", [], ["O_RDONLY"], yes, no, 1.5, 0 - 1, FLAG_MAX + 1, MAX_BYTES, 1e308]
    for each bad in bads
        expect SimFdTable.access_mode(bad) to be 0 - 1
        expect SimFdTable.fd_can_read(bad) to be no
        expect SimFdTable.fd_can_write(bad) to be no
    end
    expect SimFdTable.access_mode(O_RDONLY) to be 0
    expect SimFdTable.access_mode(O_WRONLY) to be 1
    expect SimFdTable.access_mode(O_RDWR) to be 2
    expect SimFdTable.access_mode(O_RDWR + O_CREAT + O_CLOEXEC) to be 2
    expect SimFdTable.access_mode(FLAG_MAX) to be 3
    expect SimFdTable.fd_can_read(O_RDONLY) to be yes
    expect SimFdTable.fd_can_read(O_RDWR) to be yes
    expect SimFdTable.fd_can_read(O_WRONLY) to be no
    expect SimFdTable.fd_can_read(3) to be no
    expect SimFdTable.fd_can_write(O_WRONLY) to be yes
    expect SimFdTable.fd_can_write(O_RDWR) to be yes
    expect SimFdTable.fd_can_write(O_RDONLY) to be no
    expect SimFdTable.fd_can_write(3) to be no
end

test "fd-table-dup: public failures always carry deterministic errno"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(2)
    set missing to SimFdTable.table_open(t, "/missing", O_RDONLY)
    expect missing.ok to be no
    expect missing.errno to be ENOENT
    set badtable to SimFdTable.table_get(nothing, 0)
    expect badtable.reason to be "bad_table"
    expect badtable.errno to be EINVAL
    set badfd to SimFdTable.table_get(t, 9)
    expect badfd.reason to be "bad_fd"
    expect badfd.errno to be EBADF
    set empty_slot to SimFdTable.table_get(t, 0)
    expect empty_slot.reason to be "bad_fd"
    expect empty_slot.errno to be EBADF
    set badofd_table to SimFdTable.ofd_get(nothing, 0)
    expect badofd_table.ok to be no
    expect badofd_table.reason to be "bad_table"
    expect badofd_table.errno to be EINVAL
    set badofd to SimFdTable.ofd_get(t, 0)
    expect badofd.ok to be no
    expect badofd.reason to be "bad_ofd"
    expect badofd.errno to be EBADF
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set b to SimFdTable.table_open(a.table, "/b", O_RDWR + O_CREAT)
    set full to SimFdTable.table_open(b.table, "/full", O_RDWR + O_CREAT)
    expect full.ok to be no
    expect full.reason to be "emfile"
    expect full.errno to be EMFILE
    set allocfull to SimFdTable.table_alloc_slot(b.table, 0)
    expect allocfull.ok to be no
    expect allocfull.reason to be "emfile"
    expect allocfull.errno to be EMFILE
    set closed to SimFdTable.table_close(b.table, a.fd)
    expect closed.ok to be yes
    set closed_get to SimFdTable.ofd_get(closed.table, a.ofd_id)
    expect closed_get.ok to be no
    expect closed_get.reason to be "closed"
    expect closed_get.errno to be EBADF
    set reopen to SimFdTable.table_open(closed.table, "/c", O_RDWR + O_CREAT)
    expect reopen.ok to be yes
    set closed_b to SimFdTable.table_close(reopen.table, b.fd)
    expect closed_b.ok to be yes
    set dup_fault to SimFdTableTestHooks.table_fault_inject(closed_b.table, "ref_inc_overflow")
    set dup_fail to SimFdTable.table_dup(dup_fault.table, reopen.fd)
    expect dup_fail.ok to be no
    expect dup_fail.reason to be "ref_overflow"
    expect dup_fail.errno to be EBADF
    set sete to SimFdTable.table_set_cloexec(reopen.table, reopen.fd, "bad")
    expect sete.ok to be no
    expect sete.reason to be "bad_cloexec"
    expect sete.errno to be EINVAL
    set read_bad to SimFdTable.table_read(reopen.table, reopen.fd, 0 - 1)
    expect read_bad.ok to be no
    expect read_bad.reason to be "bad_length"
    expect read_bad.errno to be EINVAL
    set write_bad to SimFdTable.table_write(reopen.table, reopen.fd, "x")
    expect write_bad.ok to be no
    expect write_bad.reason to be "bad_length"
    expect write_bad.errno to be EINVAL
    set lseek_bad to SimFdTable.table_lseek(reopen.table, reopen.fd, 0, 99)
    expect lseek_bad.ok to be no
    expect lseek_bad.reason to be "bad_whence"
    expect lseek_bad.errno to be EINVAL
end

test "fd-table-dup: per-kind capability policy governs read write and seek"
    import SimFdTable
    import SimFdTableTestHooks
    set kinds to ["pipe", "dir", "dev", "tty", "stdin", "stdout", "stderr", "null", "zero", "socket"]
    set read_yes to ["file", "pipe", "dev", "tty", "stdin", "null", "zero", "socket"]
    set write_yes to ["file", "pipe", "dev", "tty", "stdout", "stderr", "null", "zero", "socket"]
    for each kind in kinds
        set t to SimFdTable.table_new(4)
        set open_mode to O_RDWR
        if kind is "dir" or kind is "stdin" then
            set open_mode to O_RDONLY
        end
        if kind is "stdout" or kind is "stderr" then
            set open_mode to O_WRONLY
        end
        set o to SimFdTable.table_open_kind(t, "/dev/node", open_mode, kind, 4)
        expect o.ok to be yes
        expect length(o.table.files) to be 0
        set expect_r to no
        for each k in read_yes
            if k is kind then
                set expect_r to yes
            end
        end
        set expect_w to no
        for each k in write_yes
            if k is kind then
                set expect_w to yes
            end
        end
        expect o.entry.readable to be expect_r
        expect o.entry.writable to be expect_w
        set seek_res to SimFdTable.table_lseek(o.table, o.fd, 0, SEEK_SET)
        expect seek_res.ok to be no
        expect seek_res.reason to be "not_seekable"
        expect seek_res.errno to be ESPIPE
        set setoff_res to SimFdTable.table_set_offset(o.table, o.fd, 1)
        expect setoff_res.ok to be no
        expect setoff_res.reason to be "not_seekable"
        expect setoff_res.errno to be ESPIPE
        set rd to SimFdTable.table_read(o.table, o.fd, 2)
        if expect_r is yes then
            expect rd.ok to be yes
            if kind is "zero" then
                expect rd.read to be 2
                expect rd.offset to be 2
            else
                expect rd.read to be 0
                expect rd.offset to be 0
            end
            expect rd.table.ofds[o.ofd_id].size to be 0
            expect length(rd.table.files) to be 0
        else
            expect rd.ok to be no
            expect rd.reason to be "not_readable"
            expect rd.errno to be EBADF
            expect length(rd.table.files) to be 0
        end
        set wr to SimFdTable.table_write(o.table, o.fd, 2)
        if expect_w is yes then
            expect wr.ok to be yes
            expect wr.written to be 2
            expect wr.offset to be 2
            expect length(wr.table.files) to be 0
        else
            expect wr.ok to be no
            expect wr.reason to be "not_writable"
            expect wr.errno to be EBADF
            expect length(wr.table.files) to be 0
        end
    end
    set ft to SimFdTable.table_new(4)
    set ro to SimFdTable.table_open_sized(ft, "/ro", O_RDONLY + O_CREAT, 4)
    expect ro.ok to be yes
    expect ro.entry.readable to be yes
    expect ro.entry.writable to be no
    set seek_ok to SimFdTable.table_lseek(ro.table, ro.fd, 1, SEEK_SET)
    expect seek_ok.ok to be yes
    expect seek_ok.offset to be 1
    set ro_read to SimFdTable.table_read(seek_ok.table, ro.fd, 2)
    expect ro_read.ok to be yes
    expect ro_read.read to be 2
    set ro_write to SimFdTable.table_write(seek_ok.table, ro.fd, 1)
    expect ro_write.ok to be no
    expect ro_write.reason to be "not_writable"
    expect ro_write.errno to be EBADF
    set wo to SimFdTable.table_open_sized(ro_read.table, "/wo", O_WRONLY + O_CREAT, 0)
    expect wo.ok to be yes
    expect wo.entry.readable to be no
    expect wo.entry.writable to be yes
    set wo_read to SimFdTable.table_read(wo.table, wo.fd, 1)
    expect wo_read.ok to be no
    expect wo_read.reason to be "not_readable"
    expect wo_read.errno to be EBADF
    set wo_write to SimFdTable.table_write(wo.table, wo.fd, 3)
    expect wo_write.ok to be yes
    expect wo_write.written to be 3
end

test "fd-table-dup: snapshots reject aliasing across mutating operations and faults"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 6)
    set t to o.table
    set snap0 to SimFdTable.table_view(t)
    set raw_ofd to t.ofds[o.ofd_id]
    set raw_slot to t.slots[o.fd]
    expect raw_ofd.refs to be 1
    expect raw_slot.cloexec to be no
    set cl to SimFdTable.table_set_cloexec(t, o.fd, yes)
    expect cl.ok to be yes
    expect raw_slot.cloexec to be no
    expect snap0.slots[o.fd].cloexec to be no
    expect cl.table.slots[o.fd].cloexec to be yes
    set d to SimFdTable.table_dup(t, o.fd)
    expect d.ok to be yes
    expect raw_ofd.refs to be 1
    expect snap0.ofds[o.ofd_id].refs to be 1
    expect d.table.ofds[o.ofd_id].refs to be 2
    set t to d.table
    set l to SimFdTable.table_lseek(t, o.fd, 3, SEEK_SET)
    expect l.ok to be yes
    expect raw_ofd.offset to be 0
    expect snap0.ofds[o.ofd_id].offset to be 0
    expect l.table.ofds[o.ofd_id].offset to be 3
    set t to l.table
    set r to SimFdTable.table_read(t, o.fd, 2)
    expect r.ok to be yes
    expect raw_ofd.offset to be 0
    expect raw_ofd.reads to be 0
    expect snap0.ofds[o.ofd_id].reads to be 0
    expect snap0.ofds[o.ofd_id].offset to be 0
    set t to r.table
    set w to SimFdTable.table_write(t, o.fd, 5)
    expect w.ok to be yes
    expect raw_ofd.offset to be 0
    expect raw_ofd.writes to be 0
    expect raw_ofd.size to be 6
    expect snap0.files[0].size to be 6
    expect snap0.ofds[o.ofd_id].size to be 6
    set t to w.table
    set before_close to SimFdTable.table_view(t)
    set before_ofd to t.ofds[o.ofd_id]
    set before_slot to t.slots[o.fd]
    set c to SimFdTable.table_close(t, o.fd)
    expect c.ok to be yes
    expect before_slot.open to be yes
    expect before_ofd.refs to be 2
    expect c.table.slots[o.fd] to be nothing
    expect before_close.slots[o.fd].open to be yes
    expect before_close.ofds[o.ofd_id].refs to be 2
    expect snap0.slots[o.fd].open to be yes

    set t2 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t2, "/a", O_RDWR + O_CREAT, 5)
    set b to SimFdTable.table_open_sized(a.table, "/b", O_RDWR + O_CREAT, 5)
    set base to SimFdTable.table_view(b.table)
    set base_a_ofd to b.table.ofds[a.ofd_id]
    set base_b_ofd to b.table.ofds[b.ofd_id]
    set base_b_slot to b.table.slots[b.fd]
    set faulty to SimFdTableTestHooks.table_fault_inject(b.table, "install_old_dec")
    expect faulty.ok to be yes
    set dupfail to SimFdTable.table_dup2(faulty.table, a.fd, b.fd)
    expect dupfail.ok to be no
    expect dupfail.reason to be "fault_install_old_dec"
    expect dupfail.errno to be EIO
    expect base_a_ofd.refs to be 1
    expect base_b_ofd.refs to be 1
    expect base_b_slot.ofd to be b.ofd_id
    expect base.ofds[a.ofd_id].refs to be 1
    expect base.ofds[b.ofd_id].refs to be 1
    expect base.slots[b.fd].ofd to be b.ofd_id
    set after_fail to SimFdTable.table_view(dupfail.table)
    expect after_fail.ofds[a.ofd_id].refs to be 1
    expect after_fail.ofds[b.ofd_id].refs to be 1
    expect after_fail.slots[b.fd].ofd to be b.ofd_id
    expect after_fail.slots[a.fd].ofd to be a.ofd_id
    expect after_fail.open_count to be 2
    expect after_fail.dup2_count to be 0
    expect length(after_fail.free_ofd_ids) to be 0

    set t3 to SimFdTable.table_new(8)
    set keep to SimFdTable.table_open_sized(t3, "/keep", O_RDWR + O_CREAT, 3)
    set base3 to SimFdTable.table_view(keep.table)
    set ofail to SimFdTableTestHooks.table_fault_inject(keep.table, "open_install_fail")
    expect ofail.ok to be yes
    set open_fail to SimFdTable.table_open_sized(ofail.table, "/new", O_RDWR + O_CREAT, 4)
    expect open_fail.ok to be no
    expect open_fail.reason to be "fault_open_install"
    expect open_fail.errno to be EIO
    expect base3.files[0].path to be "/keep"
    expect length(base3.files) to be 1
    expect SimFdTable.table_open_count(open_fail.table) to be 1
    expect SimFdTable.table_ofd_count(open_fail.table) to be 1
    expect open_fail.table.slots[0].ofd to be keep.ofd_id
    expect open_fail.table.slots[1] to be nothing
    expect length(open_fail.table.files) to be 1
    expect open_fail.table.files[0].path to be "/keep"
    expect open_fail.table.files[0].size to be 3
    expect length(open_fail.table.ofds) to be 1
    expect length(open_fail.table.free_ofd_ids) to be 0
end

test "fd-table-dup: dup3 validates newfd type and range before same-fd comparison"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set bads to [0.5, 0 - 0.5, "0", nothing, yes, MAX_BYTES + 1, 1e308]
    for each bad in bads
        set r3 to SimFdTable.table_dup3(t, 0, bad, 0)
        expect r3.ok to be no
        expect r3.reason to be "bad_fd"
        expect r3.errno to be EBADF
        expect r3.fd to be 0 - 1
        expect SimFdTable.table_open_count(r3.table) to be 1
        expect SimFdTable.table_refs(r3.table, 0) to be 1
        expect r3.table.slots[1] to be nothing
        set r2 to SimFdTable.table_dup2(t, 0, bad)
        expect r2.ok to be no
        expect r2.reason to be "bad_fd"
        expect r2.errno to be EBADF
        expect r2.fd to be 0 - 1
    end
    set same2 to SimFdTable.table_dup2(t, 0, 0)
    expect same2.ok to be yes
    expect same2.reason to be "same_fd"
    expect SimFdTable.table_refs(same2.table, 0) to be 1
    set same3 to SimFdTable.table_dup3(t, 0, 0, 0)
    expect same3.ok to be no
    expect same3.reason to be "same_fd"
    expect same3.errno to be EINVAL
    expect SimFdTable.table_refs(same3.table, 0) to be 1
end

test "fd-table-dup: dup_min_flags installs cloexec atomically and rolls back preflight faults"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set base to SimFdTable.table_view(t)
    set f1 to SimFdTableTestHooks.table_fault_inject(t, "install_preflight")
    expect f1.ok to be yes
    set d1 to SimFdTable.table_dup_min_flags(f1.table, 0, 2, O_CLOEXEC)
    expect d1.ok to be no
    expect d1.reason to be "fault_install_preflight"
    expect d1.errno to be EIO
    expect SimFdTable.table_open_count(d1.table) to be 1
    expect SimFdTable.table_refs(d1.table, 0) to be 1
    expect d1.table.slots[2] to be nothing
    expect d1.table.dup_count to be 0
    expect d1.table.ofds[0].refs to be base.ofds[0].refs
    set f2 to SimFdTableTestHooks.table_fault_inject(t, "install_slot_inc")
    set d2 to SimFdTable.table_dup_min_flags(f2.table, 0, 2, O_CLOEXEC)
    expect d2.ok to be no
    expect d2.reason to be "fault_install_slot_inc"
    expect d2.errno to be EIO
    expect d2.table.slots[2] to be nothing
    expect d2.table.dup_count to be 0
    expect SimFdTable.table_refs(d2.table, 0) to be 1
    set okdup to SimFdTable.table_dup_min_flags(t, 0, 2, O_CLOEXEC)
    expect okdup.ok to be yes
    expect okdup.cloexec to be yes
    expect okdup.fd to be 2
    expect okdup.table.slots[2].cloexec to be yes
    expect okdup.table.ofds[0].refs to be 2
    expect okdup.table.dup_count to be 1
    set plain to SimFdTable.table_dup_min(okdup.table, 0, 3)
    expect plain.ok to be yes
    expect plain.table.slots[3].cloexec to be no
    expect plain.table.ofds[0].refs to be 3
end

test "fd-table-dup: same-fd dup paths enforce reference invariants before fast-path return"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set forged_high to a.table
    set ofd_high to forged_high.ofds[0]
    set ofd_high.refs to 2
    set forged_high.ofds to SimFdTable.list_set(forged_high.ofds, 0, ofd_high)
    set same_dup2 to SimFdTable.table_dup2(forged_high, 0, 0)
    expect same_dup2.ok to be no
    expect same_dup2.table.slots[0].cloexec to be no
    expect SimFdTable.table_get(forged_high, 0).reason to be "bad_table"
    set forged_low to a.table
    set ofd_low to forged_low.ofds[0]
    set ofd_low.refs to 0
    set forged_low.ofds to SimFdTable.list_set(forged_low.ofds, 0, ofd_low)
    set same_dup3 to SimFdTable.table_dup3(forged_low, 0, 0, 0)
    expect same_dup3.ok to be no
    expect SimFdTable.table_get(forged_low, 0).reason to be "bad_table"
    set current to SimFdTable.table_get(a.table, 0)
    expect current.ok to be yes
    set same_ok to SimFdTable.table_dup3(a.table, 0, 0, O_CLOEXEC)
    expect same_ok.ok to be no
    expect same_ok.reason to be "same_fd"
    expect SimFdTable.table_refs(a.table, 0) to be 1
    expect a.table.slots[0].cloexec to be no
end

test "fd-table-dup: non-backed descriptors track shared offsets and reject capacity overflow"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set z to SimFdTable.table_open_kind(t, "/dev/zero", O_RDWR, "zero", 0)
    expect z.ok to be yes
    set d to SimFdTable.table_dup(z.table, z.fd)
    expect d.ok to be yes
    set r1 to SimFdTable.table_read(d.table, z.fd, 3)
    expect r1.ok to be yes
    expect r1.read to be 3
    expect r1.offset to be 3
    expect SimFdTable.table_offset(r1.table, d.fd) to be 3
    set r2 to SimFdTable.table_read(r1.table, d.fd, 4)
    expect r2.ok to be yes
    expect r2.read to be 4
    expect r2.offset to be 7
    expect SimFdTable.table_offset(r2.table, z.fd) to be 7
    set w to SimFdTable.table_write(r2.table, d.fd, 5)
    expect w.ok to be yes
    expect w.written to be 5
    expect w.offset to be 12
    expect SimFdTable.table_offset(w.table, z.fd) to be 12
    expect w.table.read_bytes to be 7
    expect w.table.write_bytes to be 5
    expect length(w.table.files) to be 0
    set near to w.table
    set old_ofd to near.ofds[z.ofd_id]
    set raw to {id: old_ofd.id, kind: old_ofd.kind, path: old_ofd.path, flags: old_ofd.flags, offset: MAX_BYTES - 1, size: old_ofd.size, refs: old_ofd.refs, open: old_ofd.open, readable: old_ofd.readable, writable: old_ofd.writable, append: old_ofd.append, reads: old_ofd.reads, writes: old_ofd.writes, seeks: old_ofd.seeks, guard_root: old_ofd.guard_root, guard_epoch: old_ofd.guard_epoch, guard_path: old_ofd.guard_path}
    set near.ofds to SimFdTable.list_set(near.ofds, z.ofd_id, raw)
    set big_r to SimFdTable.table_read(near, z.fd, 2)
    expect big_r.ok to be no
    expect big_r.reason to be "bad_length"
    expect big_r.errno to be EINVAL
    expect SimFdTable.table_offset(near, z.fd) to be MAX_BYTES - 1
    expect near.read_bytes to be 7
    set big_w to SimFdTable.table_write(near, d.fd, 2)
    expect big_w.ok to be no
    expect big_w.reason to be "bad_length"
    expect big_w.errno to be EINVAL
    expect SimFdTable.table_offset(near, d.fd) to be MAX_BYTES - 1
    expect near.write_bytes to be 5
    set one to SimFdTable.table_read(near, z.fd, 1)
    expect one.ok to be yes
    expect one.read to be 1
    expect one.offset to be MAX_BYTES
    expect SimFdTable.table_offset(one.table, d.fd) to be MAX_BYTES
end

test "fd-table-dup: adversarial raw table corruption is rejected across mutating APIs"
    import SimFdTable
    import SimFdTableTestHooks
    set bads to []

    set t_limit_frac to SimFdTable.table_new(4)
    set t_limit_frac.limit to 2.5
    set bads to push(bads, t_limit_frac)

    set t_limit_text to SimFdTable.table_new(4)
    set t_limit_text.limit to "4"
    set bads to push(bads, t_limit_text)

    set t_limit_zero to SimFdTable.table_new(4)
    set t_limit_zero.limit to 0
    set bads to push(bads, t_limit_zero)

    set t_limit_huge to SimFdTable.table_new(4)
    set t_limit_huge.limit to MAX_FDS + 1
    set bads to push(bads, t_limit_huge)

    set t_open_under to SimFdTable.table_new(2)
    set o_open_under to SimFdTable.table_open(t_open_under, "/a", O_RDWR + O_CREAT)
    set t_open_under to o_open_under.table
    set t_open_under.open_count to 0
    set bads to push(bads, t_open_under)

    set t_slot_frac to SimFdTable.table_new(2)
    set o_slot_frac to SimFdTable.table_open(t_slot_frac, "/a", O_RDWR + O_CREAT)
    set t_slot_frac to o_slot_frac.table
    set s_slot_frac to t_slot_frac.slots[0]
    set s_slot_frac.ofd to 0.5
    set t_slot_frac.slots to SimFdTable.list_set(t_slot_frac.slots, 0, s_slot_frac)
    set bads to push(bads, t_slot_frac)

    set t_slot_clo to SimFdTable.table_new(2)
    set o_slot_clo to SimFdTable.table_open(t_slot_clo, "/a", O_RDWR + O_CREAT)
    set t_slot_clo to o_slot_clo.table
    set s_slot_clo to t_slot_clo.slots[0]
    set s_slot_clo.cloexec to 1
    set t_slot_clo.slots to SimFdTable.list_set(t_slot_clo.slots, 0, s_slot_clo)
    set bads to push(bads, t_slot_clo)

    set t_flags_frac to SimFdTable.table_new(2)
    set o_flags_frac to SimFdTable.table_open(t_flags_frac, "/a", O_RDWR + O_CREAT)
    set t_flags_frac to o_flags_frac.table
    set ofd_flags_frac to t_flags_frac.ofds[0]
    set ofd_flags_frac.flags to 1.5
    set t_flags_frac.ofds to SimFdTable.list_set(t_flags_frac.ofds, 0, ofd_flags_frac)
    set bads to push(bads, t_flags_frac)

    set t_flags_text to SimFdTable.table_new(2)
    set o_flags_text to SimFdTable.table_open(t_flags_text, "/a", O_RDWR + O_CREAT)
    set t_flags_text to o_flags_text.table
    set ofd_flags_text to t_flags_text.ofds[0]
    set ofd_flags_text.flags to "524288"
    set t_flags_text.ofds to SimFdTable.list_set(t_flags_text.ofds, 0, ofd_flags_text)
    set bads to push(bads, t_flags_text)

    set t_free_dup to SimFdTable.table_new(2)
    set o_free_dup to SimFdTable.table_open(t_free_dup, "/a", O_RDWR + O_CREAT)
    set c_free_dup to SimFdTable.table_close(o_free_dup.table, o_free_dup.fd)
    set t_free_dup to c_free_dup.table
    set t_free_dup.free_ofd_ids to [0, 0]
    set bads to push(bads, t_free_dup)

    set t_free_stale to SimFdTable.table_new(2)
    set o_free_stale to SimFdTable.table_open(t_free_stale, "/a", O_RDWR + O_CREAT)
    set c_free_stale to SimFdTable.table_close(o_free_stale.table, o_free_stale.fd)
    set t_free_stale to c_free_stale.table
    set t_free_stale.free_ofd_ids to [7]
    set bads to push(bads, t_free_stale)

    set t_free_open to SimFdTable.table_new(2)
    set o_free_open to SimFdTable.table_open(t_free_open, "/a", O_RDWR + O_CREAT)
    set t_free_open to o_free_open.table
    set t_free_open.free_ofd_ids to [0]
    set bads to push(bads, t_free_open)

    for each bad in bads
        set r_get to SimFdTable.table_get(bad, 0)
        expect r_get.ok to be no
        expect r_get.reason to be "bad_table"
        expect r_get.errno to be EINVAL
        set r_close to SimFdTable.table_close(bad, 0)
        expect r_close.ok to be no
        expect r_close.reason to be "bad_table"
        set r_dup to SimFdTable.table_dup(bad, 0)
        expect r_dup.ok to be no
        expect r_dup.reason to be "bad_table"
        set r_dup_min to SimFdTable.table_dup_min_flags(bad, 0, 1, 0)
        expect r_dup_min.ok to be no
        expect r_dup_min.reason to be "bad_table"
        set r_dup2 to SimFdTable.table_dup2(bad, 0, 1)
        expect r_dup2.ok to be no
        expect r_dup2.reason to be "bad_table"
        set r_dup3 to SimFdTable.table_dup3(bad, 0, 1, 0)
        expect r_dup3.ok to be no
        expect r_dup3.reason to be "bad_table"
        set r_read to SimFdTable.table_read(bad, 0, 1)
        expect r_read.ok to be no
        expect r_read.reason to be "bad_table"
        set r_write to SimFdTable.table_write(bad, 0, 1)
        expect r_write.ok to be no
        expect r_write.reason to be "bad_table"
        set r_seek to SimFdTable.table_lseek(bad, 0, 0, SEEK_SET)
        expect r_seek.ok to be no
        expect r_seek.reason to be "bad_table"
        set r_setoff to SimFdTable.table_set_offset(bad, 0, 0)
        expect r_setoff.ok to be no
        expect r_setoff.reason to be "bad_table"
        set r_setclo to SimFdTable.table_set_cloexec(bad, 0, yes)
        expect r_setclo.ok to be no
        expect r_setclo.reason to be "bad_table"
        set r_getclo to SimFdTable.table_get_cloexec(bad, 0)
        expect r_getclo.ok to be no
        expect r_getclo.reason to be "bad_table"
        expect SimFdTable.table_open_count(bad) to be 0
        expect SimFdTable.table_ofd_count(bad) to be 0
    end
end

test "fd-table-dup: kind capability helpers are total and enforce per-kind policy"
    import SimFdTable
    import SimFdTableTestHooks
    expect FD_CLOEXEC to be 1
    expect MAX_PATH to be 256
    expect FAULT_MAX to be 64
    expect SimFdTable.kind_valid("file") to be yes
    expect SimFdTable.kind_valid("pipe") to be yes
    expect SimFdTable.kind_valid("") to be no
    expect SimFdTable.kind_valid(nothing) to be no
    expect SimFdTable.kind_valid(7) to be no
    set long_kind to "file"
    set i to 0
    while i < 40
        set long_kind to long_kind + "x"
        set i to i + 1
    end
    expect SimFdTable.kind_valid(long_kind) to be no
    expect SimFdTable.kind_seekable("file") to be yes
    expect SimFdTable.kind_seekable("pipe") to be no
    expect SimFdTable.kind_seekable(nothing) to be no
    expect SimFdTable.kind_backed("file") to be yes
    expect SimFdTable.kind_backed("dev") to be no
    expect SimFdTable.kind_backed(7) to be no
    expect SimFdTable.kind_readable("file") to be yes
    expect SimFdTable.kind_readable("stdin") to be yes
    expect SimFdTable.kind_readable("stdout") to be no
    expect SimFdTable.kind_readable("dir") to be no
    expect SimFdTable.kind_readable("bogus") to be no
    expect SimFdTable.kind_readable(nothing) to be no
    expect SimFdTable.kind_writable("file") to be yes
    expect SimFdTable.kind_writable("stdout") to be yes
    expect SimFdTable.kind_writable("stdin") to be no
    expect SimFdTable.kind_writable("none") to be no
    expect SimFdTable.kind_writable("bogus") to be no
    expect SimFdTable.kind_can_read("file", O_RDONLY) to be yes
    expect SimFdTable.kind_can_read("file", O_WRONLY) to be no
    expect SimFdTable.kind_can_read("dir", O_RDWR) to be no
    expect SimFdTable.kind_can_read("file", 3) to be no
    expect SimFdTable.kind_can_write("file", O_WRONLY) to be yes
    expect SimFdTable.kind_can_write("file", O_RDONLY) to be no
    expect SimFdTable.kind_can_write("stdin", O_RDWR) to be no
    expect SimFdTable.kind_can_write("file", nothing) to be no
end

test "fd-table-dup: stale snapshots are rejected for all mutating operations"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 5)
    expect o.ok to be yes
    set t to o.table
    set gen0 to SimFdTable.table_generation(t)
    set snap to SimFdTable.table_view(t)
    expect snap.view to be yes
    expect SimFdTable.table_is_view(snap) to be yes
    expect SimFdTable.table_is_snapshot(snap) to be yes
    expect snap.generation to be gen0
    expect SimFdTable.table_generation(snap) to be gen0
    expect SimFdTable.table_get(snap, o.fd).reason to be "stale_snapshot"
    expect SimFdTable.table_get(snap, o.fd).errno to be EACCES
    set r_close to SimFdTable.table_close(snap, o.fd)
    expect r_close.ok to be no
    expect r_close.reason to be "stale_snapshot"
    expect r_close.errno to be EACCES
    set r_dup to SimFdTable.table_dup(snap, o.fd)
    expect r_dup.ok to be no
    expect r_dup.reason to be "stale_snapshot"
    expect r_dup.errno to be EACCES
    set r_dup2 to SimFdTable.table_dup2(snap, o.fd, 3)
    expect r_dup2.reason to be "stale_snapshot"
    expect r_dup2.errno to be EACCES
    set r_dup3 to SimFdTable.table_dup3(snap, o.fd, 3, 0)
    expect r_dup3.reason to be "stale_snapshot"
    expect r_dup3.errno to be EACCES
    set r_open to SimFdTable.table_open(snap, "/b", O_RDWR + O_CREAT)
    expect r_open.reason to be "stale_snapshot"
    expect r_open.errno to be EACCES
    set r_lseek to SimFdTable.table_lseek(snap, o.fd, 1, SEEK_SET)
    expect r_lseek.reason to be "stale_snapshot"
    expect r_lseek.errno to be EACCES
    set r_read to SimFdTable.table_read(snap, o.fd, 1)
    expect r_read.reason to be "stale_snapshot"
    expect r_read.errno to be EACCES
    set r_write to SimFdTable.table_write(snap, o.fd, 1)
    expect r_write.reason to be "stale_snapshot"
    expect r_write.errno to be EACCES
    set r_fdflag to SimFdTable.table_set_cloexec(snap, o.fd, yes)
    expect r_fdflag.reason to be "stale_snapshot"
    expect r_fdflag.errno to be EACCES
    set r_status to SimFdTable.table_set_status_flags(snap, o.fd, O_APPEND)
    expect r_status.reason to be "stale_snapshot"
    expect r_status.errno to be EACCES
    set r_advance to SimFdTable.table_advance_read(snap, o.fd, 1)
    expect r_advance.reason to be "stale_snapshot"
    expect r_advance.errno to be EACCES
    set r_sweep to SimFdTable.table_sweep_cloexec(snap)
    expect r_sweep.reason to be "stale_snapshot"
    expect r_sweep.errno to be EACCES
    set r_sync to SimFdTable.table_sync_file(snap, "/a", 99)
    expect r_sync.reason to be "stale_snapshot"
    expect r_sync.errno to be EACCES
    set r_fault to SimFdTableTestHooks.table_fault_inject(snap, "open_install_fail")
    expect r_fault.reason to be "stale_snapshot"
    expect r_fault.errno to be EACCES
    set r_root to SimFdTable.table_set_root(snap, "/sandbox")
    expect r_root.reason to be "stale_snapshot"
    expect r_root.errno to be EACCES
    set r_sym to SimFdTable.table_add_symlink(snap, "/l", "/t")
    expect r_sym.reason to be "stale_snapshot"
    expect r_sym.errno to be EACCES
    set r_mnt to SimFdTable.table_add_mount(snap, "/m", "/t")
    expect r_mnt.reason to be "stale_snapshot"
    expect r_mnt.errno to be EACCES
    set r_bump to SimFdTable.table_policy_bump(snap)
    expect r_bump.reason to be "stale_snapshot"
    expect r_bump.errno to be EACCES
    expect SimFdTable.table_generation(t) to be gen0
    expect SimFdTable.table_get(t, o.fd).ok to be yes
    set closed to SimFdTable.table_close(t, o.fd)
    expect closed.ok to be yes
    expect SimFdTable.table_generation(closed.table) to be gen0 + 1
    expect SimFdTable.table_get(closed.table, o.fd).ok to be no
    expect SimFdTable.table_get(snap, o.fd).reason to be "stale_snapshot"
    set revive to SimFdTable.table_dup(snap, o.fd)
    expect revive.ok to be no
    expect revive.reason to be "stale_snapshot"
    expect revive.errno to be EACCES
    set reopen to SimFdTable.table_open(snap, "/a", O_RDONLY)
    expect reopen.ok to be no
    expect reopen.reason to be "stale_snapshot"
    expect reopen.errno to be EACCES
    expect SimFdTable.table_get(closed.table, o.fd).ok to be no
end

test "fd-table-dup: reserved none kind and forged non-file sizes are rejected"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.kind_valid("none") to be no
    set t to SimFdTable.table_new(8)
    set none_open to SimFdTable.table_open_kind(t, "/none", O_RDWR + O_CREAT, "none", 0)
    expect none_open.ok to be no
    expect none_open.reason to be "bad_kind"
    expect none_open.errno to be EINVAL
    expect length(none_open.table.files) to be 0
    expect SimFdTable.table_open_count(none_open.table) to be 0
    set none_add to SimFdTable.table_open_kind(t, "/none", O_RDWR, "none", 0)
    expect none_add.ok to be no
    expect none_add.reason to be "bad_kind"
    expect none_add.errno to be EINVAL
    set good_none to SimFdTable.table_open_sized(t, "/node", O_RDWR + O_CREAT, 3)
    expect good_none.ok to be yes
    set bad_none to good_none.table
    set rec_none to bad_none.ofds[good_none.ofd_id]
    set rec_none.kind to "none"
    set bad_none.ofds to SimFdTable.list_set(bad_none.ofds, good_none.ofd_id, rec_none)
    set get_none to SimFdTable.table_get(bad_none, good_none.fd)
    expect get_none.ok to be no
    expect get_none.reason to be "bad_table"
    expect get_none.errno to be EINVAL
    set close_none to SimFdTable.table_close(bad_none, good_none.fd)
    expect close_none.ok to be no
    expect close_none.reason to be "bad_table"
    expect close_none.errno to be EINVAL
    set dup_none to SimFdTable.table_dup(bad_none, good_none.fd)
    expect dup_none.ok to be no
    expect dup_none.reason to be "bad_table"
    expect dup_none.errno to be EINVAL

    set pipe_bad_flags to SimFdTable.table_open_kind(t, "/pipe", O_RDWR + O_CREAT, "pipe", 17)
    expect pipe_bad_flags.ok to be no
    expect pipe_bad_flags.reason to be "bad_flags"
    expect pipe_bad_flags.errno to be EINVAL
    expect length(pipe_bad_flags.table.files) to be 0
    set pipe_open to SimFdTable.table_open_kind(t, "/pipe", O_RDWR, "pipe", 17)
    expect pipe_open.ok to be yes
    expect pipe_open.entry.size to be 0
    expect pipe_open.ofd.size to be 0
    expect length(pipe_open.table.files) to be 0
    set dev_add to SimFdTable.table_open_kind(pipe_open.table, "/devx", O_RDWR, "dev", 9)
    expect dev_add.ok to be yes
    expect dev_add.ofd.size to be 0
    set synced to SimFdTable.table_sync_file(pipe_open.table, "/pipe", 12)
    expect synced.ok to be no
    expect synced.reason to be "kind_conflict"
    expect synced.errno to be EEXIST
    expect length(synced.table.files) to be 0
    expect synced.table.policy_epoch to be pipe_open.table.policy_epoch
    expect SimFdTable.table_generation(synced.table) to be SimFdTable.table_generation(pipe_open.table)
    expect SimFdTable.table_get(synced.table, pipe_open.fd).ok to be yes
    expect SimFdTable.table_get(synced.table, pipe_open.fd).ofd.size to be 0
    set backed to SimFdTable.table_open_sized(dev_add.table, "/backed", O_RDWR + O_CREAT, 3)
    expect backed.ok to be yes
    set synced to SimFdTable.table_sync_file(backed.table, "/backed", 12)
    expect synced.ok to be yes
    expect length(synced.table.files) to be 1
    expect SimFdTable.table_get(synced.table, backed.fd).ofd.size to be 12
    set synced_ofd to synced.table.ofds[pipe_open.ofd_id]
    set synced_ofd.size to 4
    set synced_bad to synced.table
    set synced_bad.ofds to SimFdTable.list_set(synced_bad.ofds, pipe_open.ofd_id, synced_ofd)
    set get_sync_bad to SimFdTable.table_get(synced_bad, pipe_open.fd)
    expect get_sync_bad.ok to be no
    expect get_sync_bad.reason to be "bad_table"
    expect get_sync_bad.errno to be EINVAL

    set kinds to ["pipe", "dir", "dev", "tty", "stdin", "stdout", "stderr", "null", "zero", "socket"]
    for each kind in kinds
        set fl to O_RDWR
        if kind is "dir" or kind is "stdin" then
            set fl to O_RDONLY
        end
        if kind is "stdout" or kind is "stderr" then
            set fl to O_WRONLY
        end
        set opened to SimFdTable.table_open_kind(t, "/kind-" + kind, fl, kind, 11)
        expect opened.ok to be yes
        expect opened.entry.size to be 0
        set forged_size to opened.table
        set raw_kind to forged_size.ofds[opened.ofd_id]
        set raw_kind.size to 5
        set forged_size.ofds to SimFdTable.list_set(forged_size.ofds, opened.ofd_id, raw_kind)
        set checked to SimFdTable.table_get(forged_size, opened.fd)
        expect checked.ok to be no
        expect checked.reason to be "bad_table"
        expect checked.errno to be EINVAL
        set forged_write to SimFdTable.table_write(forged_size, opened.fd, 1)
        expect forged_write.ok to be no
        expect forged_write.reason to be "bad_table"
        expect forged_write.errno to be EINVAL
    end
end
test "syscall/fd-table integration: dup family shares descriptions and enforces rules"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(101)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/dup")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 8, O_RDWR + O_CREAT])
    expect o.ok to be yes
    expect o.result to be 3
    set s to o.state
    set d to SimSyscall.state_write_text(s, USER_BASE + 128, "hello")
    set s to d.state
    set w to SimSyscall.syscall_invoke(s, SYS_WRITE, [3, USER_BASE + 128, 5])
    expect w.ok to be yes
    expect w.result to be 5
    set s to w.state
    set d1 to SimSyscall.syscall_invoke(s, SYS_DUP, [3])
    expect d1.ok to be yes
    expect d1.result to be 4
    set s to d1.state
    set g3 to SimFdTable.table_get(s.fd_table, 3)
    set g4 to SimFdTable.table_get(s.fd_table, 4)
    expect g3.ok to be yes
    expect g4.ok to be yes
    expect g3.ofd.id to be g4.ofd.id
    expect g3.ofd.refs to be 2
    expect SimFdTable.table_offset(s.fd_table, 4) to be 5
    set l to SimSyscall.syscall_invoke(s, SYS_LSEEK, [4, 0, SEEK_SET])
    expect l.ok to be yes
    expect l.result to be 0
    set s to l.state
    set r to SimSyscall.syscall_invoke(s, SYS_READ, [3, USER_BASE + 256, 2])
    expect r.ok to be yes
    expect r.result to be 2
    expect SimSyscall.state_read_text(r.state, USER_BASE + 256, 2).text to be "he"
    expect SimFdTable.table_offset(r.state.fd_table, 4) to be 2
    set s to r.state
    set d2res to SimSyscall.syscall_invoke(s, SYS_DUP2, [4, 10])
    expect d2res.ok to be yes
    expect d2res.result to be 10
    set s to d2res.state
    expect SimFdTable.table_get(s.fd_table, 10).ofd.refs to be 3
    expect SimFdTable.table_offset(s.fd_table, 10) to be 2
    set same2 to SimSyscall.syscall_invoke(s, SYS_DUP2, [3, 3])
    expect same2.ok to be yes
    expect same2.result to be 3
    expect SimFdTable.table_get(same2.state.fd_table, 3).ofd.refs to be 3
    set bad3 to SimSyscall.syscall_invoke(same2.state, SYS_DUP3, [3, 3, 0])
    expect bad3.ok to be no
    expect bad3.errno to be EINVAL
    expect bad3.reason to be "same_fd"
    set badflags to SimSyscall.syscall_invoke(bad3.state, SYS_DUP3, [3, 7, 123])
    expect badflags.ok to be no
    expect badflags.errno to be EINVAL
    expect badflags.reason to be "bad_flags"
    set d3 to SimSyscall.syscall_invoke(badflags.state, SYS_DUP3, [3, 11, O_CLOEXEC])
    expect d3.ok to be yes
    expect d3.result to be 11
    set s to d3.state
    expect SimFdTable.table_get(s.fd_table, 11).slot.cloexec to be yes
    expect SimFdTable.table_get(s.fd_table, 11).ofd.refs to be 4
    set dclear to SimSyscall.syscall_invoke(s, SYS_DUP, [3])
    expect dclear.ok to be yes
    expect dclear.result to be 5
    expect SimFdTable.table_get(dclear.state.fd_table, 5).slot.cloexec to be no
    expect SimFdTable.table_get(dclear.state.fd_table, 5).ofd.refs to be 5
    set before_gen to SimFdTable.table_generation(dclear.state.fd_table)
    set inv to SimSyscall.syscall_invoke(dclear.state, SYS_DUP, [99])
    expect inv.ok to be no
    expect inv.errno to be EBADF
    expect SimFdTable.table_generation(inv.state.fd_table) to be before_gen
    set inv2 to SimSyscall.syscall_invoke(inv.state, SYS_DUP2, [3, 999])
    expect inv2.ok to be no
    expect inv2.errno to be EBADF
    expect SimFdTable.table_generation(inv2.state.fd_table) to be before_gen
end

test "syscall/fd-table integration: fcntl manages cloexec status flags and dup minimums"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(102)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/etc/motd")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDONLY])
    expect o.ok to be yes
    expect o.result to be 3
    set s to o.state
    set gfd0 to SimSyscall.syscall_invoke(s, SYS_FCNTL, [3, F_GETFD, 0])
    expect gfd0.ok to be yes
    expect gfd0.result to be 0
    set sfd to SimSyscall.syscall_invoke(gfd0.state, SYS_FCNTL, [3, F_SETFD, FD_CLOEXEC])
    expect sfd.ok to be yes
    expect sfd.result to be 0
    set gfd1 to SimSyscall.syscall_invoke(sfd.state, SYS_FCNTL, [3, F_GETFD, 0])
    expect gfd1.result to be FD_CLOEXEC
    set gfl0 to SimSyscall.syscall_invoke(gfd1.state, SYS_FCNTL, [3, F_GETFL, 0])
    expect gfl0.result to be O_RDONLY
    set sfl to SimSyscall.syscall_invoke(gfl0.state, SYS_FCNTL, [3, F_SETFL, O_RDONLY + O_APPEND])
    expect sfl.ok to be no
    expect sfl.errno to be EBADF
    expect sfl.reason to be "not_writable"
    set gfl1 to SimSyscall.syscall_invoke(sfl.state, SYS_FCNTL, [3, F_GETFL, 0])
    expect gfl1.result to be O_RDONLY
    set badfl to SimSyscall.syscall_invoke(gfl1.state, SYS_FCNTL, [3, F_SETFL, O_CLOEXEC])
    expect badfl.ok to be no
    expect badfl.errno to be EINVAL
    expect badfl.reason to be "bad_flags"
    set dmin to SimSyscall.syscall_invoke(badfl.state, SYS_FCNTL, [3, F_DUPFD, 7])
    expect dmin.ok to be yes
    expect dmin.result to be 7
    expect SimFdTable.table_get(dmin.state.fd_table, 7).slot.cloexec to be no
    expect SimFdTable.table_get(dmin.state.fd_table, 7).ofd.refs to be 2
    expect SimSyscall.syscall_invoke(dmin.state, SYS_FCNTL, [7, F_GETFL, 0]).result to be O_RDONLY
    set dclo to SimSyscall.syscall_invoke(dmin.state, SYS_FCNTL, [3, F_DUPFD_CLOEXEC, 8])
    expect dclo.ok to be yes
    expect dclo.result to be 8
    expect SimFdTable.table_get(dclo.state.fd_table, 8).slot.cloexec to be yes
    expect SimFdTable.table_get(dclo.state.fd_table, 8).ofd.refs to be 3
    set dlow to SimSyscall.syscall_invoke(dclo.state, SYS_FCNTL, [3, F_DUPFD, 2])
    expect dlow.ok to be yes
    expect dlow.result to be 4
    set dhi to SimSyscall.syscall_invoke(dlow.state, SYS_FCNTL, [3, F_DUPFD, 300])
    expect dhi.ok to be no
    expect dhi.errno to be EINVAL
    set badcmd to SimSyscall.syscall_invoke(dhi.state, SYS_FCNTL, [3, 999, 0])
    expect badcmd.ok to be no
    expect badcmd.errno to be EINVAL
    expect badcmd.reason to be "bad_cmd"
    set badfd to SimSyscall.syscall_invoke(badcmd.state, SYS_FCNTL, [99, F_GETFD, 0])
    expect badfd.ok to be no
    expect badfd.errno to be EBADF
    set badarg to SimSyscall.syscall_invoke(badfd.state, SYS_FCNTL, [3, F_SETFD, -1])
    expect badarg.ok to be no
    expect badarg.errno to be EINVAL
    expect badarg.reason to be "bad_args"
end

test "syscall/fd-table integration: exec sweeps only CLOEXEC descriptors"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(103)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/etc/motd")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDONLY])
    expect o.result to be 3
    set s to o.state
    set sf to SimSyscall.syscall_invoke(s, SYS_FCNTL, [3, F_SETFD, FD_CLOEXEC])
    expect sf.ok to be yes
    set s to sf.state
    set dup1 to SimSyscall.syscall_invoke(s, SYS_DUP, [3])
    expect dup1.result to be 4
    set s to dup1.state
    set dup3r to SimSyscall.syscall_invoke(s, SYS_DUP3, [3, 7, O_CLOEXEC])
    expect dup3r.result to be 7
    set s to dup3r.state
    expect SimFdTable.table_get(s.fd_table, 3).ofd.refs to be 3
    expect SimFdTable.table_get(s.fd_table, 3).slot.cloexec to be yes
    expect SimFdTable.table_get(s.fd_table, 4).slot.cloexec to be no
    expect SimFdTable.table_get(s.fd_table, 7).slot.cloexec to be yes
    set ex to SimSyscall.syscall_invoke(s, SYS_EXEC, [])
    expect ex.ok to be yes
    expect ex.result to be 0
    expect ex.state.exec_calls to be 1
    expect ex.state.exec_closed to be 2
    expect ex.state.closed_fds to be 2
    expect SimFdTable.table_get(ex.state.fd_table, 3).ok to be no
    expect SimFdTable.table_get(ex.state.fd_table, 7).ok to be no
    expect SimFdTable.table_get(ex.state.fd_table, 4).ok to be yes
    expect SimFdTable.table_get(ex.state.fd_table, 4).ofd.refs to be 1
    expect ex.state.fds[3].open to be no
    expect ex.state.fds[7].open to be no
    expect ex.state.fds[4].open to be yes
    set ex2 to SimSyscall.syscall_invoke(ex.state, SYS_EXEC, [])
    expect ex2.ok to be yes
    expect ex2.state.exec_closed to be 0
    expect ex2.state.closed_fds to be 2
    expect SimFdTable.table_get(ex2.state.fd_table, 4).ok to be yes
end

test "syscall/fd-table integration: open policy check and EMFILE failures are atomic"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(104)
    set kp to SimSyscall.state_write_text(s, USER_BASE, "/tmp/keep")
    set s to kp.state
    set ko to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDWR + O_CREAT])
    expect ko.result to be 3
    set s to ko.state
    set kd to SimSyscall.state_write_text(s, USER_BASE + 128, "abc")
    set s to kd.state
    set kw to SimSyscall.syscall_invoke(s, SYS_WRITE, [3, USER_BASE + 128, 3])
    expect kw.result to be 3
    set s to kw.state
    set kc to SimSyscall.syscall_invoke(s, SYS_CLOSE, [3])
    expect kc.ok to be yes
    set s to kc.state
    expect length(s.files) to be 5
    expect length(s.files[4].data) to be 3
    set mp to SimSyscall.state_write_text(s, USER_BASE, "/etc/motd")
    set s to mp.state
    set small to SimFdTable.table_new(4)
    for each sf in s.files
        if sf.kind is "file" then
            set ssync to SimFdTable.table_sync_file(small, sf.path, length(sf.data))
            if ssync.ok is yes then
                set small to ssync.table
            end
        end
    end
    set sin to SimFdTable.table_open_kind(small, "/dev/stdin", O_RDONLY, "stdin", 0)
    set small to sin.table
    set sout to SimFdTable.table_open_kind(small, "/dev/stdout", O_WRONLY, "stdout", 0)
    set small to sout.table
    set serr to SimFdTable.table_open_kind(small, "/dev/stderr", O_WRONLY, "stderr", 0)
    set small to serr.table
    set s to SimSyscall.state_sync_table(s, small)
    set fo to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDONLY])
    expect fo.ok to be yes
    expect fo.result to be 3
    set s to fo.state
    set before_count to length(s.files)
    set before_len to length(s.files[4].data)
    set before_gen to SimFdTable.table_generation(s.fd_table)
    set lp to SimSyscall.state_write_text(s, USER_BASE + 256, "/tmp/leak")
    set s to lp.state
    set failcreate to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE + 256, 9, O_RDWR + O_CREAT])
    expect failcreate.ok to be no
    expect failcreate.errno to be EMFILE
    expect length(failcreate.state.files) to be before_count
    expect SimFdTable.table_generation(failcreate.state.fd_table) to be before_gen
    set tp to SimSyscall.state_write_text(failcreate.state, USER_BASE + 256, "/tmp/keep")
    set ts to tp.state
    set failtrunc to SimSyscall.syscall_invoke(ts, SYS_OPEN, [USER_BASE + 256, 9, O_WRONLY + O_TRUNC])
    expect failtrunc.ok to be no
    expect failtrunc.errno to be EMFILE
    expect length(failtrunc.state.files) to be before_count
    expect length(failtrunc.state.files[4].data) to be before_len
    expect failtrunc.state.files[4].data[0] to be 97
    expect failtrunc.state.files[4].data[1] to be 98
    expect failtrunc.state.files[4].data[2] to be 99
    set table_size to -1
    for each ff in failtrunc.state.fd_table.files
        if ff.path is "/tmp/keep" then
            set table_size to ff.size
        end
    end
    expect table_size to be 3

    set pol_st to SimSyscall.state_new_ready(105)
    set refused_root to SimFdTable.table_set_root(pol_st.fd_table, "/sandbox")
    expect refused_root.ok to be no
    expect refused_root.reason to be "root_escape"
    expect refused_root.errno to be EACCES
    expect refused_root.table.root to be "/"
    set pol_base to SimFdTable.table_new(8)
    set pol_root to SimFdTable.table_set_root(pol_base, "/sandbox")
    expect pol_root.ok to be yes
    set pol_st to SimSyscall.state_sync_table(pol_st, pol_root.table)
    set pol_p to SimSyscall.state_write_text(pol_st, USER_BASE, "/etc/motd")
    set pol_st to pol_p.state
    set outside to SimSyscall.syscall_invoke(pol_st, SYS_OPEN, [USER_BASE, 9, O_RDONLY + O_CREAT])
    expect outside.ok to be no
    expect outside.errno to be EACCES
    expect outside.reason to be "outside_root"
    expect length(outside.state.files) to be 4

    set bad_st to SimSyscall.state_new_ready(106)
    set bad_p to SimSyscall.state_write_text(bad_st, USER_BASE, "/a//b")
    set bad_st to bad_p.state
    set badpath to SimSyscall.syscall_invoke(bad_st, SYS_OPEN, [USER_BASE, 5, O_RDWR + O_CREAT])
    expect badpath.ok to be no
    expect badpath.errno to be EINVAL
    expect badpath.reason to be "bad_path"
    expect length(badpath.state.files) to be 4

    set sym_st to SimSyscall.state_new_ready(107)
    set slres to SimFdTable.table_add_symlink(sym_st.fd_table, "/link", "/etc")
    expect slres.ok to be yes
    set sym_st.fd_table to slres.table
    set sym_p to SimSyscall.state_write_text(sym_st, USER_BASE, "/link/motd")
    set sym_st to sym_p.state
    set symopen to SimSyscall.syscall_invoke(sym_st, SYS_OPEN, [USER_BASE, 10, O_RDWR + O_CREAT])
    expect symopen.ok to be no
    expect symopen.errno to be ELOOP
    expect symopen.reason to be "symlink"
    expect length(symopen.state.files) to be 4
end

test "syscall/fd-table integration: stale snapshots and legacy fds cannot bypass canonical checks"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(108)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/etc/motd")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDONLY])
    expect o.result to be 3
    set s to o.state
    set gen0 to SimFdTable.table_generation(s.fd_table)
    set snap to SimFdTable.table_view(s.fd_table)
    set c to SimSyscall.syscall_invoke(s, SYS_CLOSE, [3])
    expect c.ok to be yes
    expect SimFdTable.table_generation(c.state.fd_table) to be gen0 + 1
    set evil to c.state
    set evil.fd_table to snap
    set edup to SimSyscall.syscall_invoke(evil, SYS_DUP, [3])
    expect edup.ok to be no
    expect edup.errno to be EACCES
    expect edup.reason to be "stale_snapshot"
    set eclose to SimSyscall.syscall_invoke(evil, SYS_CLOSE, [0])
    expect eclose.ok to be no
    expect eclose.errno to be EACCES
    expect eclose.reason to be "stale_snapshot"
    set eexec to SimSyscall.syscall_invoke(evil, SYS_EXEC, [])
    expect eexec.ok to be no
    expect eexec.errno to be EACCES
    expect eexec.reason to be "stale_snapshot"
    set ep to SimSyscall.state_write_text(evil, USER_BASE, "/etc/motd")
    set evil2 to ep.state
    set eopen to SimSyscall.syscall_invoke(evil2, SYS_OPEN, [USER_BASE, 9, O_RDONLY + O_CREAT])
    expect eopen.ok to be no
    expect eopen.errno to be EACCES
    expect eopen.reason to be "stale_snapshot"
    expect length(eopen.state.files) to be 4
    set etable to SimFdTable.table_open(snap, "/x", O_RDONLY + O_CREAT)
    expect etable.ok to be no
    expect etable.reason to be "stale_snapshot"
    expect etable.errno to be EACCES

    set live to SimSyscall.state_new_ready(109)
    set lp to SimSyscall.state_write_text(live, USER_BASE, "/etc/motd")
    set live to lp.state
    set lo to SimSyscall.syscall_invoke(live, SYS_OPEN, [USER_BASE, 9, O_RDONLY])
    expect lo.result to be 3
    set st_live to lo.state
    set rec to st_live.fds[3]
    set rec.open to no
    set rec.path to "/forged"
    set st_live.fds to SimSyscall.list_set(st_live.fds, 3, rec)
    set lr to SimSyscall.syscall_invoke(st_live, SYS_READ, [3, USER_BASE + 128, 5])
    expect lr.ok to be yes
    expect lr.result to be 5
    expect SimSyscall.state_read_text(lr.state, USER_BASE + 128, 5).text to be "Redbl"
    expect lr.state.fds[3].open to be yes
    expect lr.state.fds[3].path to be "/etc/motd"

    set base to SimFdTable.table_new(8)
    set po to SimFdTable.table_open_kind(base, "/p", O_RDWR, "pipe", 0)
    expect po.ok to be yes
    set bad_none to po.table
    set raw_none to bad_none.ofds[po.ofd_id]
    set raw_none.kind to "none"
    set bad_none.ofds to SimFdTable.list_set(bad_none.ofds, po.ofd_id, raw_none)
    set st_none to SimSyscall.state_new_ready(110)
    set st_none.fd_table to bad_none
    set r_none to SimSyscall.syscall_invoke(st_none, SYS_DUP, [po.fd])
    expect r_none.ok to be no
    expect r_none.errno to be EINVAL
    expect r_none.reason to be "bad_table"
    set bad_size to po.table
    set raw_size to bad_size.ofds[po.ofd_id]
    set raw_size.size to 9
    set bad_size.ofds to SimFdTable.list_set(bad_size.ofds, po.ofd_id, raw_size)
    set st_size to SimSyscall.state_new_ready(111)
    set st_size.fd_table to bad_size
    set ssize to SimSyscall.state_write_text(st_size, USER_BASE, "x")
    set st_size to ssize.state
    set r_size to SimSyscall.syscall_invoke(st_size, SYS_WRITE, [po.fd, USER_BASE, 1])
    expect r_size.ok to be no
    expect r_size.errno to be EINVAL
    expect r_size.reason to be "bad_table"
end

test "fd-table-dup: table_sync_file enforces root mount and symlink policy atomically"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_new(8)
    set rooted to SimFdTable.table_set_root(base, "/sandbox")
    expect rooted.ok to be yes
    set t to rooted.table
    set gen0 to SimFdTable.table_generation(t)
    set outside to SimFdTable.table_sync_file(t, "/etc/passwd", 4)
    expect outside.ok to be no
    expect outside.reason to be "outside_root"
    expect outside.errno to be EACCES
    expect length(outside.table.files) to be 0
    expect SimFdTable.table_generation(outside.table) to be gen0

    set link_res to SimFdTable.table_add_symlink(t, "/sandbox/link", "/sandbox/target")
    expect link_res.ok to be yes
    set t to link_res.table
    set seed to SimFdTable.table_sync_file(t, "/sandbox/target", 9)
    expect seed.ok to be yes
    expect length(seed.table.files) to be 1
    expect seed.table.files[0].path to be "/sandbox/target"
    expect seed.table.files[0].size to be 9
    set gen1 to SimFdTable.table_generation(seed.table)
    set via_link to SimFdTable.table_sync_file(seed.table, "/sandbox/link", 11)
    expect via_link.ok to be no
    expect via_link.reason to be "symlink"
    expect via_link.errno to be ELOOP
    expect length(via_link.table.files) to be 1
    expect via_link.table.files[0].size to be 9
    expect SimFdTable.table_generation(via_link.table) to be gen1

    set mount_res to SimFdTable.table_add_mount(seed.table, "/sandbox/m", "/sandbox/real")
    expect mount_res.ok to be yes
    set via_mount to SimFdTable.table_sync_file(mount_res.table, "/sandbox/m/file", 7)
    expect via_mount.ok to be yes
    expect length(via_mount.table.files) to be 2
    expect via_mount.table.files[1].path to be "/sandbox/real/file"
    expect via_mount.table.files[1].size to be 7
    set update_mount to SimFdTable.table_sync_file(via_mount.table, "/sandbox/m/file", 12)
    expect update_mount.ok to be yes
    expect length(update_mount.table.files) to be 2
    expect update_mount.table.files[1].path to be "/sandbox/real/file"
    expect update_mount.table.files[1].size to be 12

    set corrupt_mount to mount_res.table
    set corrupt_mount.mounts to [{path: "/sandbox/m", target: "/outside"}]
    set corrupt_gen to SimFdTable.table_generation(corrupt_mount)
    set corrupt_sync to SimFdTable.table_sync_file(corrupt_mount, "/sandbox/m/file", 1)
    expect corrupt_sync.ok to be no
    expect corrupt_sync.reason to be "bad_table"
    expect corrupt_sync.errno to be EINVAL
    expect length(corrupt_sync.table.files) to be 1
    expect SimFdTable.table_generation(corrupt_sync.table) to be corrupt_gen
end

test "fd-table-dup: root narrowing rejects out-of-root files and symlink targets atomically"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_new(8)
    set synced to SimFdTable.table_sync_file(base, "/outside/x", 3)
    expect synced.ok to be yes
    set t to synced.table
    set gen0 to SimFdTable.table_generation(t)
    set narrow_file to SimFdTable.table_set_root(t, "/sandbox")
    expect narrow_file.ok to be no
    expect narrow_file.reason to be "root_escape"
    expect narrow_file.errno to be EACCES
    expect narrow_file.table.root to be "/"
    expect narrow_file.table.files[0].path to be "/outside/x"
    expect SimFdTable.table_generation(narrow_file.table) to be gen0

    set link_res to SimFdTable.table_add_symlink(t, "/sandbox/l", "/outside/t")
    expect link_res.ok to be yes
    set t2 to link_res.table
    set gen1 to SimFdTable.table_generation(t2)
    set narrow_link to SimFdTable.table_set_root(t2, "/sandbox")
    expect narrow_link.ok to be no
    expect narrow_link.reason to be "root_escape"
    expect narrow_link.errno to be EACCES
    expect narrow_link.table.root to be "/"
    expect length(narrow_link.table.symlinks) to be 1
    expect narrow_link.table.symlinks[0].target to be "/outside/t"
    expect SimFdTable.table_generation(narrow_link.table) to be gen1

    set good_base to SimFdTable.table_new(8)
    set good_file to SimFdTable.table_sync_file(good_base, "/sandbox/ok", 2)
    set good_link to SimFdTable.table_add_symlink(good_file.table, "/sandbox/l", "/sandbox/t")
    set good_mount to SimFdTable.table_add_mount(good_link.table, "/sandbox/m", "/sandbox/real")
    set narrowed to SimFdTable.table_set_root(good_mount.table, "/sandbox")
    expect narrowed.ok to be yes
    expect narrowed.root to be "/sandbox"
    expect narrowed.table.root to be "/sandbox"
    expect narrowed.table.files[0].path to be "/sandbox/ok"
    expect narrowed.table.symlinks[0].target to be "/sandbox/t"
    expect narrowed.table.mounts[0].target to be "/sandbox/real"
end

test "fd-table-dup: symlink target escapes are rejected without replacing confined links"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(4)
    set rooted to SimFdTable.table_set_root(t0, "/sandbox")
    set t to rooted.table
    set good to SimFdTable.table_add_symlink(t, "/sandbox/l", "/sandbox/t")
    expect good.ok to be yes
    set gen0 to SimFdTable.table_generation(good.table)
    set escape to SimFdTable.table_add_symlink(good.table, "/sandbox/l", "/etc/passwd")
    expect escape.ok to be no
    expect escape.reason to be "symlink_escape"
    expect escape.errno to be EACCES
    expect length(escape.table.symlinks) to be 1
    expect escape.table.symlinks[0].path to be "/sandbox/l"
    expect escape.table.symlinks[0].target to be "/sandbox/t"
    expect escape.table.policy_epoch to be good.table.policy_epoch
    expect SimFdTable.table_generation(escape.table) to be gen0
    set escape_sibling to SimFdTable.table_add_symlink(good.table, "/sandbox/l2", "/etc")
    expect escape_sibling.ok to be no
    expect escape_sibling.reason to be "symlink_escape"
    expect escape_sibling.errno to be EACCES
    expect length(escape_sibling.table.symlinks) to be 1
    expect SimFdTable.table_generation(escape_sibling.table) to be gen0
end

test "fd-table-dup: kind and flag combinations are validated coherently"
    import SimFdTable
    import SimFdTableTestHooks
    set kinds to ["pipe", "dir", "dev", "tty", "stdin", "stdout", "stderr", "null", "zero", "socket"]
    set extras to [O_CREAT, O_EXCL, O_TRUNC]
    for each kind in kinds
        set base_flags to O_RDWR
        if kind is "dir" or kind is "stdin" then
            set base_flags to O_RDONLY
        end
        if kind is "stdout" or kind is "stderr" then
            set base_flags to O_WRONLY
        end
        for each extra in extras
            set t to SimFdTable.table_new(4)
            set rejected to SimFdTable.table_open_kind(t, "/node", base_flags + extra, kind, 9)
            expect rejected.ok to be no
            expect rejected.reason to be "bad_flags"
            expect rejected.errno to be EINVAL
            expect rejected.fd to be 0 - 1
            expect rejected.ofd to be nothing
            expect rejected.entry to be nothing
            expect length(rejected.table.files) to be 0
            expect length(rejected.table.ofds) to be 0
            expect SimFdTable.table_open_count(rejected.table) to be 0
            expect SimFdTable.table_generation(rejected.table) to be 0
        end
        set raw_add to SimFdTable.table_open_kind(t, "/node", base_flags + O_CREAT, kind, 0)
        expect raw_add.ok to be no
        expect raw_add.reason to be "bad_flags"
        expect raw_add.errno to be EINVAL
        expect length(raw_add.table.ofds) to be 0
    end

    set ft to SimFdTable.table_new(4)
    set sized to SimFdTable.table_open_sized(ft, "/data", O_RDWR + O_CREAT, 5)
    expect sized.ok to be yes
    set gen0 to SimFdTable.table_generation(sized.table)
    set rotr to SimFdTable.table_open(sized.table, "/data", O_RDONLY + O_TRUNC)
    expect rotr.ok to be no
    expect rotr.reason to be "not_writable"
    expect rotr.errno to be EACCES
    expect rotr.table.files[0].size to be 5
    expect SimFdTable.table_open_count(rotr.table) to be 1
    expect SimFdTable.table_generation(rotr.table) to be gen0
    set dirtr to SimFdTable.table_open_kind(sized.table, "/dir", O_WRONLY + O_TRUNC, "dir", 0)
    expect dirtr.ok to be no
    expect dirtr.reason to be "bad_flags"
    expect dirtr.errno to be EINVAL
    expect length(dirtr.table.files) to be 1
    expect SimFdTable.table_generation(dirtr.table) to be gen0
    set excl to SimFdTable.table_open(sized.table, "/data", O_RDONLY + O_CREAT + O_EXCL)
    expect excl.ok to be no
    expect excl.reason to be "exists"
    expect excl.errno to be EEXIST
    set create_only to SimFdTable.table_open(SimFdTable.table_new(4), "/fresh", O_RDONLY + O_CREAT)
    expect create_only.ok to be yes
    expect create_only.table.slots[0].cloexec to be no
    set raw_rotr to SimFdTable.table_open(SimFdTable.table_new(4), "/raw", O_RDONLY + O_TRUNC)
    expect raw_rotr.ok to be no
    expect raw_rotr.reason to be "not_found"
    expect raw_rotr.errno to be ENOENT
    expect length(raw_rotr.table.ofds) to be 0
end

test "fd-table-dup: table_get_cloexec returns a detached readonly snapshot"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(4)
    set opened to SimFdTable.table_open(t0, "/a", O_RDWR + O_CLOEXEC + O_CREAT)
    expect opened.ok to be yes
    set got to SimFdTable.table_get_cloexec(opened.table, opened.fd)
    expect got.ok to be yes
    expect got.cloexec to be yes
    expect SimFdTable.table_is_view(got.table) to be no
    expect SimFdTable.table_generation(got.table) to be SimFdTable.table_generation(opened.table)
    set got_slot to got.table.slots[0]
    set got_slot.cloexec to no
    set got_table to got.table
    set got_table.slots to SimFdTable.list_set(got_table.slots, 0, got_slot)
    expect opened.table.slots[0].cloexec to be yes
    expect SimFdTable.table_get_cloexec(opened.table, opened.fd).cloexec to be yes
    set chained to SimFdTable.table_set_cloexec(got.table, got.fd, no)
    expect chained.ok to be yes
    expect chained.cloexec to be no
    expect chained.table.slots[0].cloexec to be no
    expect opened.table.slots[0].cloexec to be yes
    set changed to SimFdTable.table_set_cloexec(opened.table, opened.fd, no)
    expect changed.ok to be yes
    expect changed.cloexec to be no
    set duped to SimFdTable.table_dup(changed.table, opened.fd)
    expect duped.ok to be yes
    expect duped.fd to be 1
    expect SimFdTable.table_open_count(duped.table) to be 2
    set closed to SimFdTable.table_close(duped.table, opened.fd)
    expect closed.ok to be yes
    expect SimFdTable.table_open_count(closed.table) to be 1
    set bad to SimFdTable.table_get_cloexec(opened.table, 99)
    expect bad.ok to be no
    expect bad.reason to be "bad_fd"
    expect bad.errno to be EBADF
    expect SimFdTable.table_is_view(bad.table) to be no
    expect SimFdTable.table_generation(bad.table) to be SimFdTable.table_generation(opened.table)
    set bad_copy to bad.table
    set bad_copy.slots to SimFdTable.list_set(bad_copy.slots, 0, nothing)
    expect opened.table.slots[0] is not nothing to be yes
end

test "fd-table-dup: failure paths preserve full table state on full tables"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(2)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set b to SimFdTable.table_open(a.table, "/b", O_RDWR + O_CREAT)
    expect b.ok to be yes
    set full to b.table
    set gen0 to SimFdTable.table_generation(full)
    set full_open to SimFdTable.table_open(full, "/c", O_RDWR + O_CREAT)
    set full_dup to SimFdTable.table_dup(full, a.fd)
    set bad_size_full to SimFdTable.table_open_kind(full, "/x", O_RDONLY, "file", 0 - 1)
    set bad_kind_full to SimFdTable.table_open_kind(full, "/x", O_RDONLY, "bogus", 0)
    set bad_path_full to SimFdTable.table_open_kind(full, "relative", O_RDONLY, "file", 0)
    set bad_flags_full to SimFdTable.table_open_kind(full, "/x", 3, "file", 0)
    set bad_kind_flags_full to SimFdTable.table_open_kind(full, "/x", O_RDONLY + O_CREAT, "pipe", 0)
    set bad_dup_flags to SimFdTable.table_dup_min_flags(full, a.fd, 0, 1)
    set bad_dup3_fd to SimFdTable.table_dup3(full, a.fd, 2, 0)
    expect full_open.ok to be no
    expect full_open.reason to be "emfile"
    expect full_open.errno to be EMFILE
    expect full_dup.ok to be no
    expect full_dup.reason to be "emfile"
    expect full_dup.errno to be EMFILE
    expect bad_size_full.reason to be "bad_size"
    expect bad_size_full.errno to be EINVAL
    expect bad_kind_full.reason to be "bad_kind"
    expect bad_kind_full.errno to be EINVAL
    expect bad_path_full.reason to be "bad_path"
    expect bad_path_full.errno to be EINVAL
    expect bad_flags_full.reason to be "bad_flags"
    expect bad_flags_full.errno to be EINVAL
    expect bad_kind_flags_full.reason to be "bad_flags"
    expect bad_kind_flags_full.errno to be EINVAL
    expect bad_dup_flags.reason to be "bad_flags"
    expect bad_dup_flags.errno to be EINVAL
    expect bad_dup3_fd.reason to be "bad_fd"
    expect bad_dup3_fd.errno to be EBADF
    set failures to [full_open, full_dup, bad_size_full, bad_kind_full, bad_path_full, bad_flags_full, bad_kind_flags_full, bad_dup_flags, bad_dup3_fd]
    for each result in failures
        expect result.ok to be no
        expect result.table.limit to be 2
        expect length(result.table.slots) to be 2
        expect result.table.slots[0] is not nothing to be yes
        expect result.table.slots[1] is not nothing to be yes
        expect result.table.slots[0].ofd to be a.ofd_id
        expect result.table.slots[1].ofd to be b.ofd_id
        expect SimFdTable.table_open_count(result.table) to be 2
        expect length(result.table.ofds) to be 2
        expect result.table.ofds[0].refs to be 1
        expect result.table.ofds[1].refs to be 1
        expect result.table.dup_count to be 0
        expect result.table.dup2_count to be 0
        expect result.table.dup3_count to be 0
        expect length(result.table.free_ofd_ids) to be 0
        expect length(result.table.files) to be 2
        expect result.table.files[0].path to be "/a"
        expect result.table.files[1].path to be "/b"
        expect SimFdTable.table_generation(result.table) to be gen0
    end
end

test "fd-table-dup: finite number validation rejects bool text and numeric strings"
    import SimFdTable
    import SimFdTableTestHooks
    set finite_bads to ["NaN", "nan", "NAN", "Infinity", "-Infinity", "+Infinity", "Inf", "+Inf", "-Inf", "inf", "+inf", "-inf", "+nan", "-nan", "1e309", "-1e309", "123", "0", "1.5", "", "yes", "null", yes, no, nothing, [], {}]
    for each bad in finite_bads
        expect SimFdTable.is_finite_number(bad) to be no
        expect SimFdTable.is_whole_number(bad) to be no
        expect SimFdTable.valid_integer(bad, 0, 10) to be no
    end
    expect SimFdTable.is_finite_number(0) to be yes
    expect SimFdTable.is_finite_number(1.5) to be yes
    expect SimFdTable.is_finite_number(0 - 1.5) to be yes
    expect SimFdTable.is_finite_number(1e308) to be yes
    expect SimFdTable.is_finite_number(1.7e308) to be yes
    expect SimFdTable.is_finite_number(0 - 1e308) to be yes
    expect SimFdTable.is_finite_number(MAX_BYTES) to be yes
    expect SimFdTable.is_finite_number(MAX_BYTES + 1) to be yes
    set whole_bads to ["NaN", "Infinity", "-Infinity", "+Infinity", "Inf", "-Inf", "123", "1.5", yes, no, nothing, 1.5, 1e308, 0 - 1e308, MAX_BYTES + 1]
    for each bad in whole_bads
        expect SimFdTable.is_whole_number(bad) to be no
        expect SimFdTable.valid_integer(bad, 0, 10) to be no
    end
    expect SimFdTable.is_whole_number(0 - 1) to be yes
    expect SimFdTable.valid_integer(0 - 1, 0, 10) to be no
    expect SimFdTable.valid_integer(5, 10, 0) to be no
    expect SimFdTable.valid_integer(5, 0, 10) to be yes
    set t to SimFdTable.table_new(4)
    set size_bads to ["NaN", "Infinity", "+Infinity", "-Infinity", "+Inf", "-Inf", "42", "1.5", "1e309", yes, no, nothing, 1.5, 1e308, 0 - 1e308, MAX_BYTES + 1, 0 - 1]
    for each bad in size_bads
        set res to SimFdTable.table_open_sized(t, "/x", O_RDONLY + O_CREAT, bad)
        expect res.ok to be no
        expect res.reason to be "bad_size"
        expect res.errno to be EINVAL
        expect length(res.table.files) to be 0
        expect SimFdTable.table_generation(res.table) to be 0
    end
    set sync_bad to SimFdTable.table_sync_file(t, "/x", "NaN")
    expect sync_bad.ok to be no
    expect sync_bad.reason to be "bad_size"
    expect sync_bad.errno to be EINVAL
    expect length(sync_bad.table.files) to be 0
    expect SimFdTable.table_generation(sync_bad.table) to be 0
end

test "fd-table-dup: dup result shapes include cloexec and preserve allocation errno"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(4)
    set opened to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    set mf to SimFdTable.table_dup_min_flags(opened.table, opened.fd, 2, O_CLOEXEC)
    expect mf.ok to be yes
    expect mf.cloexec to be yes
    expect mf.table.slots[2].cloexec to be yes
    set d3 to SimFdTable.table_dup3(mf.table, opened.fd, 3, 0)
    expect d3.ok to be yes
    expect d3.cloexec to be no
    expect d3.table.slots[3].cloexec to be no
    set d3c to SimFdTable.table_dup3(mf.table, opened.fd, 3, O_CLOEXEC)
    expect d3c.ok to be yes
    expect d3c.cloexec to be yes
    expect d3c.table.slots[3].cloexec to be yes
    set bad_mf_type to SimFdTable.table_dup_min_flags(opened.table, opened.fd, 2, "NaN")
    expect bad_mf_type.ok to be no
    expect bad_mf_type.reason to be "bad_flags"
    expect bad_mf_type.errno to be EINVAL
    expect bad_mf_type.cloexec to be no
    set bad_d3_type to SimFdTable.table_dup3(opened.table, opened.fd, 2, "Infinity")
    expect bad_d3_type.ok to be no
    expect bad_d3_type.reason to be "bad_flags"
    expect bad_d3_type.errno to be EINVAL
    expect bad_d3_type.cloexec to be no
    set bad_mf_old to SimFdTable.table_dup_min_flags(opened.table, 99, 2, O_CLOEXEC)
    expect bad_mf_old.ok to be no
    expect bad_mf_old.reason to be "bad_fd"
    expect bad_mf_old.errno to be EBADF
    expect bad_mf_old.cloexec to be no
    set bad_d3_old to SimFdTable.table_dup3(opened.table, 99, 2, O_CLOEXEC)
    expect bad_d3_old.ok to be no
    expect bad_d3_old.reason to be "bad_fd"
    expect bad_d3_old.errno to be EBADF
    expect bad_d3_old.cloexec to be yes
    set snap to SimFdTable.table_view(opened.table)
    set stale_min to SimFdTable.table_dup_min_flags(snap, opened.fd, 0, 0)
    expect stale_min.ok to be no
    expect stale_min.reason to be "stale_snapshot"
    expect stale_min.errno to be EACCES
    set stale_plain to SimFdTable.table_dup_min(snap, opened.fd, 0)
    expect stale_plain.ok to be no
    expect stale_plain.reason to be "stale_snapshot"
    expect stale_plain.errno to be EACCES
    set bad_table_min to SimFdTable.table_dup_min_flags(nothing, opened.fd, 0, O_CLOEXEC)
    expect bad_table_min.ok to be no
    expect bad_table_min.reason to be "bad_table"
    expect bad_table_min.errno to be EINVAL
    expect bad_table_min.cloexec to be no
end

test "fd-table-dup: confinement hardening covers mounts forged symlinks and all access modes"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_new(8)
    set mount_res to SimFdTable.table_add_mount(base, "/m", "/outside/real")
    expect mount_res.ok to be yes
    set gen0 to SimFdTable.table_generation(mount_res.table)
    set narrow_mount to SimFdTable.table_set_root(mount_res.table, "/sandbox")
    expect narrow_mount.ok to be no
    expect narrow_mount.reason to be "root_escape"
    expect narrow_mount.errno to be EACCES
    expect narrow_mount.table.root to be "/"
    expect length(narrow_mount.table.mounts) to be 1
    expect narrow_mount.table.mounts[0].path to be "/m"
    expect narrow_mount.table.mounts[0].target to be "/outside/real"
    expect SimFdTable.table_generation(narrow_mount.table) to be gen0

    set rooted to SimFdTable.table_set_root(SimFdTable.table_new(8), "/sandbox")
    expect rooted.ok to be yes
    set forged to rooted.table
    set forged.symlinks to [{path: "/sandbox/l", target: "/etc/passwd"}]
    set gen1 to SimFdTable.table_generation(forged)
    set sync_forged to SimFdTable.table_sync_file(forged, "/sandbox/l", 1)
    expect sync_forged.ok to be no
    expect sync_forged.reason to be "bad_table"
    expect sync_forged.errno to be EINVAL
    expect length(sync_forged.table.files) to be 0
    expect SimFdTable.table_generation(sync_forged.table) to be gen1

    set hostile to rooted.table
    set sync_outside to SimFdTable.table_sync_file(hostile, "/etc/x", 1)
    expect sync_outside.ok to be no
    expect sync_outside.reason to be "outside_root"
    expect sync_outside.errno to be EACCES
    expect length(sync_outside.table.files) to be 0
    set sync_link_out to SimFdTable.table_add_symlink(hostile, "/sandbox/l", "/etc/passwd")
    expect sync_link_out.ok to be no
    expect sync_link_out.reason to be "symlink_escape"
    expect sync_link_out.errno to be EACCES

    set kinds to ["dir", "pipe", "stdin"]
    set modes to [O_RDONLY, O_WRONLY, O_RDWR]
    set extras to [O_CREAT, O_EXCL, O_TRUNC, O_CREAT + O_EXCL, O_WRONLY + O_TRUNC]
    for each kind in kinds
        set t to SimFdTable.table_new(2)
        for each mode in modes
            for each extra in extras
                set open_bad to SimFdTable.table_open_kind(t, "/node", mode + extra, kind, 0)
                expect open_bad.ok to be no
                expect open_bad.reason to be "bad_flags"
                expect open_bad.errno to be EINVAL
                expect open_bad.fd to be 0 - 1
                expect open_bad.ofd to be nothing
                expect open_bad.entry to be nothing
                expect length(open_bad.table.files) to be 0
                expect length(open_bad.table.ofds) to be 0
                expect SimFdTable.table_open_count(open_bad.table) to be 0
                expect SimFdTable.table_generation(open_bad.table) to be 0
            end
        end
    end
end

test "fd-table-dup: chained errors return detached views and full-table dup minimums stay atomic"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(2)
    set a to SimFdTable.table_open_sized(t0, "/a", O_RDWR + O_CREAT, 3)
    set b to SimFdTable.table_open(a.table, "/b", O_RDWR + O_CREAT)
    set full to b.table
    set gen0 to SimFdTable.table_generation(full)
    set bad_get to SimFdTable.table_get_cloexec(full, 99)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    expect bad_get.errno to be EBADF
    expect SimFdTable.table_is_view(bad_get.table) to be no
    set chain_copy to SimFdTable.table_dup2(bad_get.table, 0, 1)
    expect chain_copy.ok to be yes
    expect chain_copy.fd to be 1
    expect SimFdTable.table_generation(full) to be gen0
    expect SimFdTable.table_refs(full, 0) to be 1
    expect SimFdTable.table_refs(chain_copy.table, 0) to be 2
    expect SimFdTable.table_generation(chain_copy.table) to be gen0 + 1
    set chain_dup to SimFdTable.table_dup2(full, 0, 1)
    expect chain_dup.ok to be yes
    expect chain_dup.fd to be 1
    expect chain_dup.replaced to be yes
    expect chain_dup.refs to be 2
    set min_full to SimFdTable.table_dup_min_flags(full, 0, 0, O_CLOEXEC)
    expect min_full.ok to be no
    expect min_full.reason to be "emfile"
    expect min_full.errno to be EMFILE
    expect min_full.cloexec to be no
    expect min_full.fd to be 0 - 1
    expect length(min_full.table.slots) to be 2
    expect min_full.table.slots[0].ofd to be a.ofd_id
    expect min_full.table.slots[0].cloexec to be no
    expect min_full.table.slots[1].ofd to be b.ofd_id
    expect min_full.table.slots[1].cloexec to be no
    expect SimFdTable.table_open_count(min_full.table) to be 2
    expect min_full.table.ofds[0].refs to be 1
    expect min_full.table.ofds[1].refs to be 1
    expect min_full.table.dup_count to be 0
    expect length(min_full.table.free_ofd_ids) to be 0
    expect length(min_full.table.files) to be 2
    expect SimFdTable.table_generation(min_full.table) to be gen0
    set min_bad_table to SimFdTable.table_dup_min(nothing, 0, 0)
    expect min_bad_table.ok to be no
    expect min_bad_table.reason to be "bad_table"
    expect min_bad_table.errno to be EINVAL
    set min_stale to SimFdTable.table_dup_min(SimFdTable.table_view(full), 0, 0)
    expect min_stale.ok to be no
    expect min_stale.reason to be "stale_snapshot"
    expect min_stale.errno to be EACCES
end

test "fd-table-dup: path_policy_check rejects malformed tables paths symlinks and mount loops"
    import SimFdTable
    import SimFdTableTestHooks
    set bad_table to SimFdTable.path_policy_check(nothing, "/ok")
    expect bad_table.ok to be no
    expect bad_table.path to be "/ok"
    expect bad_table.reason to be "bad_table"
    expect bad_table.errno to be EINVAL

    set base to SimFdTable.table_new(4)
    set invalid_path to SimFdTable.path_policy_check(base, "relative")
    expect invalid_path.ok to be no
    expect invalid_path.path to be "relative"
    expect invalid_path.reason to be "bad_path"
    expect invalid_path.errno to be EINVAL
    set empty_path to SimFdTable.path_policy_check(base, "")
    expect empty_path.ok to be no
    expect empty_path.reason to be "bad_path"
    set traversal to SimFdTable.path_policy_check(base, "/a/../b")
    expect traversal.ok to be no
    expect traversal.reason to be "bad_path"

    set rooted to SimFdTable.table_set_root(base, "/sandbox")
    expect rooted.ok to be yes
    set t to rooted.table
    set outside to SimFdTable.path_policy_check(t, "/outside/file")
    expect outside.ok to be no
    expect outside.path to be "/outside/file"
    expect outside.reason to be "outside_root"
    expect outside.errno to be EACCES
    set sibling to SimFdTable.path_policy_check(t, "/sandbox2/file")
    expect sibling.ok to be no
    expect sibling.reason to be "outside_root"
    set contained to SimFdTable.path_policy_check(t, "/sandbox/file")
    expect contained.ok to be yes
    expect contained.path to be "/sandbox/file"
    expect contained.reason to be "ok"
    expect contained.errno to be 0
    set root_itself to SimFdTable.path_policy_check(t, "/sandbox")
    expect root_itself.ok to be yes
    expect root_itself.path to be "/sandbox"

    set linked to SimFdTable.table_add_symlink(t, "/sandbox/l", "/sandbox/target")
    expect linked.ok to be yes
    set t2 to linked.table
    set direct_link to SimFdTable.path_policy_check(t2, "/sandbox/l")
    expect direct_link.ok to be no
    expect direct_link.path to be "/sandbox/l"
    expect direct_link.reason to be "symlink"
    expect direct_link.errno to be ELOOP
    set nested_link to SimFdTable.path_policy_check(t2, "/sandbox/l/child")
    expect nested_link.ok to be no
    expect nested_link.reason to be "symlink"
    expect nested_link.errno to be ELOOP
    set link_sibling to SimFdTable.path_policy_check(t2, "/sandbox/l2/child")
    expect link_sibling.ok to be yes
    expect link_sibling.path to be "/sandbox/l2/child"

    set mounted to SimFdTable.table_add_mount(t2, "/sandbox/m", "/sandbox/real")
    expect mounted.ok to be yes
    set t3 to mounted.table
    set via_mount to SimFdTable.path_policy_check(t3, "/sandbox/m/deep/file")
    expect via_mount.ok to be yes
    expect via_mount.path to be "/sandbox/real/deep/file"
    expect via_mount.reason to be "ok"
    expect via_mount.errno to be 0
    set mount_root to SimFdTable.path_policy_check(t3, "/sandbox/m")
    expect mount_root.ok to be yes
    expect mount_root.path to be "/sandbox/real"

    set loopy to SimFdTable.table_add_mount(SimFdTable.table_new(4), "/m", "/n")
    expect loopy.ok to be yes
    set loopy2 to SimFdTable.table_add_mount(loopy.table, "/n", "/m")
    expect loopy2.ok to be yes
    set loop_res to SimFdTable.path_policy_check(loopy2.table, "/m/x")
    expect loop_res.ok to be no
    expect loop_res.reason to be "mount_loop"
    expect loop_res.errno to be ELOOP
end


test "fd-table-dup: failed non-file open rolls back allocation exactly and remains operable"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(2)
    set p to SimFdTable.table_open_kind(t, "/pipe", O_RDWR, "pipe", 0)
    expect p.ok to be yes
    expect p.fd to be 0
    expect p.ofd_id to be 0
    set t to p.table
    set before_epoch to t.policy_epoch
    set inj to SimFdTableTestHooks.table_fault_inject(t, "open_install_fail")
    expect inj.ok to be yes
    set before_gen to SimFdTable.table_generation(inj.table)
    set failed to SimFdTable.table_open_kind(inj.table, "/next", O_RDWR, "pipe", 0)
    expect failed.ok to be no
    expect failed.reason to be "fault_open_install"
    expect failed.errno to be EIO
    expect failed.fd to be 0 - 1
    expect length(failed.table.ofds) to be 1
    expect length(failed.table.free_ofd_ids) to be 0
    expect failed.table.ofds[0].path to be "/pipe"
    expect failed.table.ofds[0].open to be yes
    expect failed.table.ofds[0].refs to be 1
    expect failed.table.slots[0].ofd to be 0
    expect failed.table.slots[1] to be nothing
    expect SimFdTable.table_open_count(failed.table) to be 1
    expect SimFdTable.table_ofd_count(failed.table) to be 1
    expect length(failed.table.files) to be 0
    expect SimFdTable.table_generation(failed.table) to be before_gen
    expect failed.table.policy_epoch to be before_epoch
    expect SimFdTable.table_get(failed.table, 0).ofd.path to be "/pipe"
    set ok to SimFdTable.table_open_kind(failed.table, "/ok", O_RDWR, "pipe", 0)
    expect ok.ok to be yes
    expect ok.fd to be 1
    expect ok.ofd_id to be 1
    expect length(ok.table.ofds) to be 2
    expect length(ok.table.free_ofd_ids) to be 0
end

test "fd-table-dup: root narrowing rejects live non-file OFDs outside the new root"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set p to SimFdTable.table_open_kind(t, "/outside/p", O_RDWR, "pipe", 0)
    expect p.ok to be yes
    set t to p.table
    set gen0 to SimFdTable.table_generation(t)
    set epoch0 to t.policy_epoch
    set narrow to SimFdTable.table_set_root(t, "/inside")
    expect narrow.ok to be no
    expect narrow.reason to be "root_escape"
    expect narrow.errno to be EACCES
    expect narrow.table.root to be "/"
    expect narrow.table.policy_epoch to be epoch0
    expect SimFdTable.table_generation(narrow.table) to be gen0
    expect length(narrow.table.ofds) to be 1
    expect narrow.table.ofds[0].path to be "/outside/p"
end

test "fd-table-dup: state validation rejects open OFDs with escaped paths or inconsistent guards"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_set_root(SimFdTable.table_new(4), "/sandbox")
    set t to base.table
    set a to SimFdTable.table_open(t, "/sandbox/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set base_gen to SimFdTable.table_generation(a.table)
    set base_epoch to a.table.policy_epoch

    set bad_path to a.table
    set raw_path to bad_path.ofds[a.ofd_id]
    set raw_path.path to "/outside/a"
    set raw_path.guard_path to "/sandbox/a"
    set bad_path.ofds to SimFdTable.list_set(bad_path.ofds, a.ofd_id, raw_path)
    expect SimFdTable.table_get(bad_path, a.fd).reason to be "bad_table"

    set bad_guard to a.table
    set raw_guard to bad_guard.ofds[a.ofd_id]
    set raw_guard.guard_path to "/outside/a"
    set bad_guard.ofds to SimFdTable.list_set(bad_guard.ofds, a.ofd_id, raw_guard)
    expect SimFdTable.table_get(bad_guard, a.fd).reason to be "bad_table"

    // Both identities can be clean and under the root yet still disagree; the
    // open OFD must bind guard_path to its canonical path.
    set split_guard to a.table
    set raw_split to split_guard.ofds[a.ofd_id]
    set raw_split.guard_path to "/sandbox/b"
    set split_guard.ofds to SimFdTable.list_set(split_guard.ofds, a.ofd_id, raw_split)
    expect SimFdTable.table_get(split_guard, a.fd).reason to be "bad_table"
    expect SimFdTable.table_sync_file(split_guard, "/sandbox/a", 4).reason to be "bad_table"
    expect SimFdTable.table_open(split_guard, "/sandbox/c", O_RDWR + O_CREAT).reason to be "bad_table"

    set bad_epoch to a.table
    set raw_epoch to bad_epoch.ofds[a.ofd_id]
    set raw_epoch.guard_epoch to base_epoch + 1
    set bad_epoch.ofds to SimFdTable.list_set(bad_epoch.ofds, a.ofd_id, raw_epoch)
    expect SimFdTable.table_get(bad_epoch, a.fd).reason to be "bad_table"

    set bad_root to a.table
    set raw_root to bad_root.ofds[a.ofd_id]
    set raw_root.guard_root to "/"
    set bad_root.ofds to SimFdTable.list_set(bad_root.ofds, a.ofd_id, raw_root)
    expect SimFdTable.table_get(bad_root, a.fd).reason to be "bad_table"

    set good to a.table
    expect SimFdTable.table_get(good, a.fd).ok to be yes
    expect SimFdTable.table_generation(good) to be base_gen
    set narrowed to SimFdTable.table_set_root(SimFdTable.table_new(4), "/sandbox")
    expect narrowed.ok to be yes
    set ok_desc to SimFdTable.table_open(narrowed.table, "/sandbox/file", O_RDWR + O_CREAT)
    expect ok_desc.ok to be yes
    set stale_ok to SimFdTable.table_get(ok_desc.table, ok_desc.fd)
    expect stale_ok.ok to be yes
end

test "fd-table-dup: dup3 validates flags then descriptors before same-fd and preserves state"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to o.table
    set gen0 to SimFdTable.table_generation(t)
    for each badfd in [99, 0 - 1, 0 - 99]
        set res to SimFdTable.table_dup3(t, badfd, badfd, 0)
        expect res.ok to be no
        expect res.reason to be "bad_fd"
        expect res.errno to be EBADF
        expect res.fd to be -1
        expect res.ofd_id to be -1
        expect res.cloexec to be no
        expect SimFdTable.table_generation(res.table) to be gen0
        expect res.table.dup3_count to be 0
        expect SimFdTable.table_open_count(res.table) to be 1
        expect SimFdTable.table_refs(res.table, 0) to be 1
    end
    for each badfd in [1.5, 0 - 0.5, 1e308, nothing, "0", "NaN", "Infinity", yes, no]
        set res to SimFdTable.table_dup3(t, badfd, badfd, 0)
        expect res.ok to be no
        expect res.reason to be "bad_fd"
        expect res.errno to be EBADF
        expect res.fd to be -1
        expect res.ofd_id to be -1
        expect res.cloexec to be no
        expect SimFdTable.table_generation(res.table) to be gen0
        expect res.table.dup3_count to be 0
        expect SimFdTable.table_open_count(res.table) to be 1
        expect SimFdTable.table_refs(res.table, 0) to be 1
    end
    set closed_fd to SimFdTable.table_close(t, 0)
    expect closed_fd.ok to be yes
    set closed_same to SimFdTable.table_dup3(closed_fd.table, 0, 0, 0)
    expect closed_same.ok to be no
    expect closed_same.reason to be "bad_fd"
    expect closed_same.errno to be EBADF
    expect SimFdTable.table_generation(closed_same.table) to be gen0 + 1
    set removed_same to SimFdTable.table_dup3(closed_fd.table, 1, 1, 0)
    expect removed_same.ok to be no
    expect removed_same.reason to be "bad_fd"
    expect removed_same.errno to be EBADF
    expect SimFdTable.table_generation(removed_same.table) to be gen0 + 1
    set t to o.table
    set proposal to SimFdTable.table_dup3(t, 99, 2, 7)
    expect proposal.ok to be no
    expect proposal.reason to be "bad_flags"
    expect proposal.errno to be EINVAL
    expect SimFdTable.table_generation(proposal.table) to be gen0
    set bad_flags to SimFdTable.table_dup3(t, 99, 99, 7)
    expect bad_flags.ok to be no
    expect bad_flags.reason to be "bad_flags"
    expect bad_flags.errno to be EINVAL
    set closed_bad_flags to SimFdTable.table_dup3(t, 99, 2, 7)
    expect closed_bad_flags.ok to be no
    expect closed_bad_flags.reason to be "bad_flags"
    expect closed_bad_flags.errno to be EINVAL
    set same_bad_flags to SimFdTable.table_dup3(t, 0, 0, 7)
    expect same_bad_flags.ok to be no
    expect same_bad_flags.reason to be "bad_flags"
    expect same_bad_flags.errno to be EINVAL
    set same_type_bad_flags to SimFdTable.table_dup3(t, 0, 0, "0")
    expect same_type_bad_flags.ok to be no
    expect same_type_bad_flags.reason to be "bad_flags"
    expect same_type_bad_flags.errno to be EINVAL
    set closed_bad_fd to SimFdTable.table_dup3(t, 99, 2, 0)
    expect closed_bad_fd.ok to be no
    expect closed_bad_fd.reason to be "bad_fd"
    expect closed_bad_fd.errno to be EBADF
    set malformed_old_fd to SimFdTable.table_dup3(t, 1.5, 2, 0)
    expect malformed_old_fd.ok to be no
    expect malformed_old_fd.reason to be "bad_fd"
    expect malformed_old_fd.errno to be EBADF
    set malformed_new_fd to SimFdTable.table_dup3(t, 0, "1", 0)
    expect malformed_new_fd.ok to be no
    expect malformed_new_fd.reason to be "bad_fd"
    expect malformed_new_fd.errno to be EBADF
    expect SimFdTable.table_generation(malformed_new_fd.table) to be gen0
    set valid_old_bad_flags to SimFdTable.table_dup3(t, 0, 2, 7)
    expect valid_old_bad_flags.ok to be no
    expect valid_old_bad_flags.reason to be "bad_flags"
    expect valid_old_bad_flags.errno to be EINVAL
    set valid_same to SimFdTable.table_dup3(t, 0, 0, 0)
    expect valid_same.ok to be no
    expect valid_same.reason to be "same_fd"
    expect valid_same.errno to be EINVAL
    expect valid_same.table.slots[0].cloexec to be no
    expect valid_same.table.dup3_count to be 0
    expect SimFdTable.table_generation(valid_same.table) to be gen0
    set valid_same_cloexec to SimFdTable.table_dup3(t, 0, 0, O_CLOEXEC)
    expect valid_same_cloexec.ok to be no
    expect valid_same_cloexec.reason to be "same_fd"
    expect valid_same_cloexec.errno to be EINVAL
    expect valid_same_cloexec.cloexec to be yes
    expect valid_same_cloexec.table.slots[0].cloexec to be no
    expect valid_same_cloexec.table.dup3_count to be 0
    expect SimFdTable.table_generation(valid_same_cloexec.table) to be gen0
    set bad_dup2_equal to SimFdTable.table_dup2(t, 99, 99)
    expect bad_dup2_equal.ok to be no
    expect bad_dup2_equal.reason to be "bad_fd"
    expect bad_dup2_equal.errno to be EBADF
    set bad_dup2_type_equal to SimFdTable.table_dup2(t, 1.5, 1.5)
    expect bad_dup2_type_equal.ok to be no
    expect bad_dup2_type_equal.reason to be "bad_fd"
    expect bad_dup2_type_equal.errno to be EBADF
    set bad_dup2_new_equal to SimFdTable.table_dup2(t, 0, 99)
    expect bad_dup2_new_equal.ok to be no
    expect bad_dup2_new_equal.reason to be "bad_fd"
    expect bad_dup2_new_equal.errno to be EBADF
    set dup2_equal to SimFdTable.table_dup2(t, 0, 0)
    expect dup2_equal.ok to be yes
    expect dup2_equal.reason to be "same_fd"
    expect dup2_equal.replaced to be no
    expect dup2_equal.table.dup2_count to be 0
    expect dup2_equal.table.slots[0].cloexec to be no
    expect SimFdTable.table_generation(dup2_equal.table) to be gen0
    set snap to SimFdTable.table_view(t)
    set stale_eq to SimFdTable.table_dup3(snap, 99, 99, 0)
    expect stale_eq.ok to be no
    expect stale_eq.reason to be "stale_snapshot"
    expect stale_eq.errno to be EACCES
end

test "fd-table-dup: dup3 same-fd precedes revoked guard while distinct paths enforce it"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(6)
    set opened to SimFdTable.table_open_sized(t0, "/sandbox/held", O_RDWR + O_CREAT, 8)
    expect opened.ok to be yes
    set t to opened.table
    set dupped to SimFdTable.table_dup(t, opened.fd)
    set t to dupped.table
    set narrowed to SimFdTable.table_set_root(t, "/sandbox")
    expect narrowed.ok to be yes
    set t to narrowed.table
    set gen0 to SimFdTable.table_generation(t)
    expect SimFdTable.table_read(t, 1, 1).reason to be "path_changed"
    set same3 to SimFdTable.table_dup3(t, 1, 1, O_CLOEXEC)
    expect same3.ok to be no
    expect same3.reason to be "same_fd"
    expect same3.errno to be EINVAL
    expect same3.fd to be -1
    expect same3.cloexec to be yes
    expect same3.table.slots[1].cloexec to be no
    expect same3.table.slots[2] to be nothing
    expect same3.table.dup3_count to be 0
    expect SimFdTable.table_generation(same3.table) to be gen0
    expect SimFdTable.table_refs(same3.table, 1) to be 2
    set same_bad_flags to SimFdTable.table_dup3(t, 1, 1, 7)
    expect same_bad_flags.ok to be no
    expect same_bad_flags.reason to be "bad_flags"
    expect same_bad_flags.errno to be EINVAL
    set same_unopened to SimFdTable.table_dup3(t, 5, 5, 0)
    expect same_unopened.ok to be no
    expect same_unopened.reason to be "bad_fd"
    expect same_unopened.errno to be EBADF
    set guarded3 to SimFdTable.table_dup3(t, 1, 2, O_CLOEXEC)
    expect guarded3.ok to be no
    expect guarded3.reason to be "path_changed"
    expect guarded3.errno to be EACCES
    expect guarded3.table.slots[2] to be nothing
    expect guarded3.table.dup3_count to be 0
    expect SimFdTable.table_generation(guarded3.table) to be gen0
    expect SimFdTable.table_refs(guarded3.table, 1) to be 2
    set same2 to SimFdTable.table_dup2(t, 1, 1)
    expect same2.ok to be no
    expect same2.reason to be "path_changed"
    expect same2.errno to be EACCES
    expect same2.table.slots[1].cloexec to be no
    expect same2.table.dup2_count to be 0
    expect SimFdTable.table_generation(same2.table) to be gen0
    expect SimFdTable.table_refs(same2.table, 1) to be 2
end

test "fd-table-dup: views reject every dup and flag mutator with stale_snapshot"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to o.table
    set gen0 to SimFdTable.table_generation(t)
    set snap to SimFdTable.table_view(t)
    set r_set to SimFdTable.table_set_cloexec(snap, 0, yes)
    expect r_set.ok to be no
    expect r_set.reason to be "stale_snapshot"
    expect r_set.errno to be EACCES
    set r_min to SimFdTable.table_dup_min(snap, 0, 1)
    expect r_min.ok to be no
    expect r_min.reason to be "stale_snapshot"
    expect r_min.errno to be EACCES
    set r_minf to SimFdTable.table_dup_min_flags(snap, 0, 1, O_CLOEXEC)
    expect r_minf.ok to be no
    expect r_minf.reason to be "stale_snapshot"
    expect r_minf.errno to be EACCES
    set r_d2 to SimFdTable.table_dup2(snap, 0, 1)
    expect r_d2.ok to be no
    expect r_d2.reason to be "stale_snapshot"
    expect r_d2.errno to be EACCES
    set r_d3 to SimFdTable.table_dup3(snap, 0, 1, 0)
    expect r_d3.ok to be no
    expect r_d3.reason to be "stale_snapshot"
    expect r_d3.errno to be EACCES
    set r_seek to SimFdTable.table_lseek(snap, 0, 1, SEEK_SET)
    expect r_seek.ok to be no
    expect r_seek.reason to be "stale_snapshot"
    expect r_seek.errno to be EACCES
    set r_off to SimFdTable.table_set_offset(snap, 0, 1)
    expect r_off.ok to be no
    expect r_off.reason to be "stale_snapshot"
    expect r_off.errno to be EACCES
    set current to SimFdTable.table_get(t, 0)
    expect current.ok to be yes
    expect current.slot.cloexec to be no
    expect SimFdTable.table_offset(t, 0) to be 0
    expect SimFdTable.table_generation(t) to be gen0
    expect SimFdTable.table_open_count(t) to be 1
    expect t.dup_count to be 0
    expect t.dup2_count to be 0
    expect t.dup3_count to be 0
end

test "fd-table-dup: sweep_cloexec rolls back partial closes and consumes injected faults"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(6)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set c to SimFdTable.table_open(t, "/c", O_RDWR + O_CREAT)
    set t to c.table
    set s0 to SimFdTable.table_set_cloexec(t, 0, yes)
    set t to s0.table
    set s2 to SimFdTable.table_set_cloexec(t, 2, yes)
    set t to s2.table
    set gen0 to SimFdTable.table_generation(t)
    set swept to SimFdTable.table_sweep_cloexec(t)
    expect swept.ok to be yes
    expect swept.closed to be 2
    expect swept.table.close_count to be 2
    expect SimFdTable.table_open_count(swept.table) to be 1
    expect SimFdTable.table_ofd_count(swept.table) to be 1
    expect swept.table.slots[0] to be nothing
    expect swept.table.slots[2] to be nothing
    expect swept.table.slots[1] is not nothing to be yes
    expect SimFdTable.table_generation(swept.table) to be gen0 + 2

    set t2 to SimFdTable.table_new(6)
    set x to SimFdTable.table_open(t2, "/x", O_RDWR + O_CREAT)
    set t2 to x.table
    set y to SimFdTable.table_open(t2, "/y", O_RDWR + O_CREAT)
    set t2 to y.table
    set sx to SimFdTable.table_set_cloexec(t2, 0, yes)
    set t2 to sx.table
    set sy to SimFdTable.table_set_cloexec(t2, 1, yes)
    set t2 to sy.table
    set injected to SimFdTableTestHooks.table_fault_inject(t2, "sweep_close_partial_fail")
    expect injected.ok to be yes
    set gen_before to SimFdTable.table_generation(injected.table)
    set partial to SimFdTable.table_sweep_cloexec(injected.table)
    expect partial.ok to be no
    expect partial.reason to be "fault_sweep_close_partial"
    expect partial.errno to be EIO
    expect partial.closed to be 0
    expect partial.table.close_count to be 0
    expect SimFdTable.table_open_count(partial.table) to be 2
    expect partial.table.slots[0] is not nothing to be yes
    expect partial.table.slots[0].cloexec to be yes
    expect partial.table.slots[1] is not nothing to be yes
    expect partial.table.slots[1].cloexec to be yes
    expect partial.table.fault_next to be ""
    expect SimFdTable.table_generation(partial.table) to be gen_before
    expect SimFdTable.table_refs(partial.table, 0) to be 1
    expect SimFdTable.table_refs(partial.table, 1) to be 1
    expect length(partial.table.free_ofd_ids) to be 0
    set resumed to SimFdTable.table_sweep_cloexec(partial.table)
    expect resumed.ok to be yes
    expect resumed.closed to be 2
    expect resumed.table.close_count to be 2
    expect SimFdTable.table_open_count(resumed.table) to be 0
end

test "fd-table-dup: table_new rejects every malformed capacity without clamping"
    import SimFdTable
    import SimFdTableTestHooks
    set bads to [nothing, "", "4", "NaN", "Infinity", yes, no, 0, 0 - 1, 0 - 7, 1.5, 0 - 0.5, 1e308, 0 - 1e308, MAX_FDS + 1, MAX_FDS + 1000, MAX_BYTES + 1, 9007199254740992]
    for each bad in bads
        set nt to SimFdTable.table_new(bad)
        expect nt.ok to be no
        expect nt.kind to be "fd_table"
        expect nt.limit to be 0
        expect length(nt.slots) to be 0
        expect length(nt.ofds) to be 0
        expect nt.reason to be "bad_limit"
        expect nt.errno to be EINVAL
        expect SimFdTable.table_open(nt, "/x", O_RDONLY + O_CREAT).reason to be "bad_table"
    end
end

test "fd-table-dup: lseek and dup_min reject malformed and overflowing numeric arguments"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 10)
    set t to o.table
    set gen0 to SimFdTable.table_generation(t)
    for each bad_delta in [nothing, "", "1", yes, no, 1.5, 0 - 0.5, 1e308, 0 - 1e308, MAX_BYTES + 1, 0 - MAX_BYTES - 1]
        set r to SimFdTable.table_lseek(t, 0, bad_delta, SEEK_SET)
        expect r.ok to be no
        expect r.reason to be "bad_offset"
        expect r.errno to be EINVAL
        expect SimFdTable.table_offset(r.table, 0) to be 0
        expect SimFdTable.table_generation(r.table) to be gen0
    end
    for each bad_whence in [nothing, "", "0", yes, no, 1.5, 99, 0 - 1, 1e308]
        set r to SimFdTable.table_lseek(t, 0, 0, bad_whence)
        expect r.ok to be no
        expect r.reason to be "bad_whence"
        expect r.errno to be EINVAL
    end
    set under to SimFdTable.table_lseek(t, 0, 0 - 11, SEEK_END)
    expect under.ok to be no
    expect under.reason to be "bad_offset"
    expect under.errno to be EINVAL
    expect SimFdTable.table_offset(under.table, 0) to be 0
    set hneg to SimFdTable.table_lseek(t, 0, 0 - MAX_BYTES, SEEK_CUR)
    expect hneg.ok to be no
    expect hneg.reason to be "bad_offset"
    expect hneg.errno to be EINVAL
    set setmax to SimFdTable.table_set_offset(t, 0, MAX_BYTES)
    expect setmax.ok to be yes
    set over_cur to SimFdTable.table_lseek(setmax.table, 0, 1, SEEK_CUR)
    expect over_cur.ok to be no
    expect over_cur.reason to be "bad_offset"
    expect over_cur.errno to be EINVAL
    expect SimFdTable.table_offset(over_cur.table, 0) to be MAX_BYTES
    for each bad_min in [nothing, "", "1", yes, no, 1.5, 0 - 1, 1e308, MAX_BYTES + 1]
        set dm to SimFdTable.table_dup_min(t, 0, bad_min)
        expect dm.ok to be no
        expect dm.reason to be "bad_min_fd"
        expect dm.errno to be EINVAL
        expect SimFdTable.table_generation(dm.table) to be gen0
        expect dm.table.dup_count to be 0
        expect SimFdTable.table_refs(dm.table, 0) to be 1
    end
end

test "fd-table-dup: failed dup paths preserve complete table state under mutation and faults"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set base to SimFdTable.table_view(t)
    set gen0 to SimFdTable.table_generation(t)
    set bad_results to [
        SimFdTable.table_dup(t, 99),
        SimFdTable.table_dup_min(t, 99, 0),
        SimFdTable.table_dup_min(t, 0, 0 - 1),
        SimFdTable.table_dup2(t, 99, 0),
        SimFdTable.table_dup2(t, 0, 99),
        SimFdTable.table_dup2(t, 0, 0),
        SimFdTable.table_dup3(t, 99, 2, 0),
        SimFdTable.table_dup3(t, 0, 99, 0),
        SimFdTable.table_dup3(t, 0, 0, 0),
        SimFdTable.table_dup3(t, 0, 2, 1),
        SimFdTable.table_set_cloexec(t, 0, "yes"),
        SimFdTable.table_sweep_cloexec(t),
        SimFdTable.table_close(t, 99)
    ]
    for each res in bad_results
        if res.ok is no then
            expect res.table.limit to be base.limit
            expect length(res.table.slots) to be length(base.slots)
            expect res.table.open_count to be base.open_count
            expect res.table.dup_count to be base.dup_count
            expect res.table.dup2_count to be base.dup2_count
            expect res.table.dup3_count to be base.dup3_count
            expect res.table.close_count to be base.close_count
            expect length(res.table.ofds) to be length(base.ofds)
            expect length(res.table.free_ofd_ids) to be length(base.free_ofd_ids)
            expect SimFdTable.table_generation(res.table) to be gen0
            expect SimFdTable.table_ofd_count(res.table) to be 2
            expect res.table.slots[0].ofd to be a.ofd_id
            expect res.table.slots[1].ofd to be b.ofd_id
            expect res.table.slots[2] to be nothing
            expect res.table.slots[0].cloexec to be no
            expect res.table.slots[1].cloexec to be no
        end
    end
    set f1 to SimFdTableTestHooks.table_fault_inject(t, "install_preflight")
    set r1 to SimFdTable.table_dup(f1.table, 0)
    expect r1.ok to be no
    expect r1.reason to be "fault_install_preflight"
    expect r1.errno to be EIO
    expect r1.table.slots[2] to be nothing
    expect r1.table.dup_count to be 0
    expect SimFdTable.table_refs(r1.table, 0) to be 1
    expect SimFdTable.table_refs(r1.table, 1) to be 1
    expect length(r1.table.free_ofd_ids) to be 0
    expect r1.table.close_count to be 0
    set gen1 to SimFdTable.table_generation(f1.table)
    expect SimFdTable.table_generation(r1.table) to be gen1
    set f2 to SimFdTableTestHooks.table_fault_inject(t, "install_slot_inc")
    set r2 to SimFdTable.table_dup_min_flags(f2.table, 0, 3, O_CLOEXEC)
    expect r2.ok to be no
    expect r2.reason to be "fault_install_slot_inc"
    expect r2.errno to be EIO
    expect r2.table.slots[3] to be nothing
    expect r2.table.dup_count to be 0
    expect SimFdTable.table_refs(r2.table, 0) to be 1
    expect length(r2.table.free_ofd_ids) to be 0
    set f3 to SimFdTableTestHooks.table_fault_inject(t, "install_old_dec")
    set r3 to SimFdTable.table_dup2(f3.table, 0, 1)
    expect r3.ok to be no
    expect r3.reason to be "fault_install_old_dec"
    expect r3.errno to be EIO
    expect r3.table.dup2_count to be 0
    expect r3.table.slots[0].ofd to be a.ofd_id
    expect r3.table.slots[1].ofd to be b.ofd_id
    expect r3.table.ofds[a.ofd_id].refs to be 1
    expect r3.table.ofds[b.ofd_id].refs to be 1
    expect r3.table.ofds[b.ofd_id].open to be yes
    expect length(r3.table.free_ofd_ids) to be 0
    set f4 to SimFdTableTestHooks.table_fault_inject(t, "install_slot_inc")
    set r4 to SimFdTable.table_dup3(f4.table, 0, 2, O_CLOEXEC)
    expect r4.ok to be no
    expect r4.reason to be "fault_install_slot_inc"
    expect r4.errno to be EIO
    expect r4.cloexec to be yes
    expect r4.table.dup3_count to be 0
    expect r4.table.slots[2] to be nothing
    expect SimFdTable.table_refs(r4.table, 0) to be 1
    expect SimFdTable.table_refs(r4.table, 1) to be 1
    expect length(r4.table.free_ofd_ids) to be 0
end

test "fd-table-dup: mount aliases keep canonical OFD identity across dup, IO, and policy shifts"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set m to SimFdTable.table_add_mount(t, "/alias", "/real")
    expect m.ok to be yes
    set before_open to m.table
    set epoch0 to before_open.policy_epoch
    set opened to SimFdTable.table_open_sized(m.table, "/alias/dir/file", O_RDWR + O_CREAT, 3)
    expect opened.ok to be yes
    expect opened.entry.path to be "/real/dir/file"
    expect opened.ofd.path to be "/real/dir/file"
    expect opened.table.ofds[opened.ofd_id].path to be "/real/dir/file"
    expect opened.table.ofds[opened.ofd_id].guard_path to be "/real/dir/file"
    expect opened.table.files[0].path to be "/real/dir/file"
    expect SimFdTable.table_get(opened.table, opened.fd).ofd.path to be "/real/dir/file"
    expect before_open.policy_epoch to be epoch0
    expect length(before_open.files) to be 0
    set duped to SimFdTable.table_dup(opened.table, opened.fd)
    expect duped.ok to be yes
    expect SimFdTable.table_get(duped.table, duped.fd).ofd.path to be "/real/dir/file"
    expect duped.table.ofds[duped.ofd_id].path to be "/real/dir/file"
    expect duped.table.ofds[duped.ofd_id].guard_path to be "/real/dir/file"
    set w to SimFdTable.table_write(duped.table, duped.fd, 5)
    expect w.ok to be yes
    expect w.written to be 5
    set direct to SimFdTable.table_open(w.table, "/real/dir/file", O_RDONLY + O_CREAT)
    expect direct.ok to be yes
    expect direct.entry.path to be "/real/dir/file"
    expect direct.entry.size to be 5
    set rd to SimFdTable.table_read(direct.table, direct.fd, 10)
    expect rd.ok to be yes
    expect rd.read to be 5
    expect opened.table.ofds[opened.ofd_id].size to be 3
    expect opened.table.ofds[opened.ofd_id].writes to be 0
    set read_table to rd.table
    set epoch_before_link to read_table.policy_epoch
    set link to SimFdTable.table_add_symlink(read_table, "/alias/link", "/real/dir/file")
    expect link.ok to be yes
    expect read_table.policy_epoch to be epoch_before_link
    expect length(read_table.symlinks) to be 0
    set blocked to SimFdTable.table_open(link.table, "/alias/link", O_RDONLY)
    expect blocked.ok to be no
    expect blocked.reason to be "symlink"
    expect blocked.errno to be ELOOP
    set stale to SimFdTable.table_read(link.table, direct.fd, 1)
    expect stale.ok to be no
    expect stale.reason to be "path_changed"
    expect stale.errno to be EACCES
    set read_got to SimFdTable.table_get(read_table, direct.fd)
    expect read_got.ofd.offset to be 5
end

test "fd-table-dup: copy-on-write preserves pre-call tables and raw records on success and failure"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set opened to SimFdTable.table_open_sized(t0, "/a", O_RDWR + O_CREAT, 6)
    expect opened.ok to be yes
    set t to opened.table
    set raw_slot to t.slots[opened.fd]
    set raw_ofd to t.ofds[opened.ofd_id]
    set raw_file to t.files[0]
    set gen0 to SimFdTable.table_generation(t)
    set cl to SimFdTable.table_set_cloexec(t, opened.fd, yes)
    expect cl.ok to be yes
    expect t.slots[opened.fd].cloexec to be no
    expect raw_slot.cloexec to be no
    expect cl.table.slots[opened.fd].cloexec to be yes
    expect SimFdTable.table_generation(t) to be gen0
    expect SimFdTable.table_generation(cl.table) to be gen0 + 1
    set d to SimFdTable.table_dup(t, opened.fd)
    expect d.ok to be yes
    expect t.ofds[opened.ofd_id].refs to be 1
    expect raw_ofd.refs to be 1
    expect d.table.ofds[opened.ofd_id].refs to be 2
    expect t.open_count to be 1
    set l to SimFdTable.table_lseek(t, opened.fd, 3, SEEK_SET)
    expect l.ok to be yes
    expect t.ofds[opened.ofd_id].offset to be 0
    expect raw_ofd.offset to be 0
    expect l.table.ofds[opened.ofd_id].offset to be 3
    set w to SimFdTable.table_write(d.table, opened.fd, 4)
    expect w.ok to be yes
    expect d.table.ofds[opened.ofd_id].writes to be 0
    expect d.table.ofds[opened.ofd_id].offset to be 0
    expect d.table.files[0].size to be 6
    expect w.table.ofds[opened.ofd_id].writes to be 1
    expect w.table.ofds[opened.ofd_id].offset to be 4
    expect t.files[0].size to be 6
    expect raw_file.size to be 6
    expect raw_file.path to be "/a"
    set closed to SimFdTable.table_close(t, opened.fd)
    expect closed.ok to be yes
    expect t.slots[opened.fd] is not nothing to be yes
    expect t.open_count to be 1
    expect closed.table.slots[opened.fd] to be nothing
    expect closed.table.open_count to be 0
    expect t.slots[opened.fd].ofd to be opened.ofd_id
    set bad to SimFdTable.table_dup(t, 99)
    expect bad.ok to be no
    expect t.ofds[opened.ofd_id].refs to be 1
    expect t.open_count to be 1
    expect SimFdTable.table_generation(t) to be gen0
    set inj to SimFdTableTestHooks.table_fault_inject(t, "install_preflight")
    expect inj.ok to be yes
    expect t.fault_next to be ""
    expect inj.table.fault_next to be "install_preflight"
    set faulted_dup to SimFdTable.table_dup(inj.table, opened.fd)
    expect faulted_dup.ok to be no
    expect faulted_dup.reason to be "fault_install_preflight"
    expect inj.table.fault_next to be "install_preflight"
    expect inj.table.slots[1] to be nothing
    expect inj.table.ofds[opened.ofd_id].refs to be 1
    expect t.fault_next to be ""
end

test "fd-table-dup: fault rollback paths leave prior tables and raw aliases untouched"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t0, "/a", O_RDWR + O_CREAT, 4)
    set b to SimFdTable.table_open_sized(a.table, "/b", O_RDWR + O_CREAT, 4)
    set base to b.table
    set base_gen to SimFdTable.table_generation(base)
    set base_a to base.ofds[a.ofd_id]
    set base_b to base.ofds[b.ofd_id]
    set base_slot to base.slots[b.fd]
    set inj to SimFdTableTestHooks.table_fault_inject(base, "install_old_dec")
    expect inj.ok to be yes
    expect base.fault_next to be ""
    set failed to SimFdTable.table_dup2(inj.table, a.fd, b.fd)
    expect failed.ok to be no
    expect failed.reason to be "fault_install_old_dec"
    expect failed.errno to be EIO
    expect base.ofds[a.ofd_id].refs to be 1
    expect base.ofds[b.ofd_id].refs to be 1
    expect base_a.refs to be 1
    expect base_b.refs to be 1
    expect base_slot.ofd to be b.ofd_id
    expect base.slots[b.fd].ofd to be b.ofd_id
    expect base.open_count to be 2
    expect base.dup2_count to be 0
    expect length(base.free_ofd_ids) to be 0
    expect SimFdTable.table_generation(base) to be base_gen
    expect inj.table.fault_next to be "install_old_dec"
    expect failed.table.ofds[a.ofd_id].refs to be 1
    expect failed.table.ofds[b.ofd_id].refs to be 1
    expect failed.table.slots[b.fd].ofd to be b.ofd_id
    expect failed.table.slots[a.fd].ofd to be a.ofd_id
    expect failed.table.open_count to be 2

    set keep0 to SimFdTable.table_new(8)
    set keep to SimFdTable.table_open_sized(keep0, "/keep", O_RDWR + O_CREAT, 3)
    set keep_table to keep.table
    set keep_gen to SimFdTable.table_generation(keep_table)
    set ofail to SimFdTableTestHooks.table_fault_inject(keep_table, "open_install_fail")
    set ofail_table to ofail.table
    set open_fail to SimFdTable.table_open_sized(ofail.table, "/new", O_RDWR + O_CREAT, 5)
    expect open_fail.ok to be no
    expect open_fail.reason to be "fault_open_install"
    expect open_fail.errno to be EIO
    expect keep_table.files[0].path to be "/keep"
    expect length(keep_table.files) to be 1
    expect length(keep_table.ofds) to be 1
    expect keep_table.slots[1] to be nothing
    expect keep_table.fault_next to be ""
    expect SimFdTable.table_generation(keep_table) to be keep_gen
    expect ofail_table.fault_next to be "open_install_fail"
    expect length(ofail_table.files) to be 1
    expect length(ofail_table.ofds) to be 1
    expect ofail_table.slots[1] to be nothing
    expect open_fail.table.files[0].path to be "/keep"
    expect SimFdTable.table_open_count(open_fail.table) to be 1
    expect length(open_fail.table.ofds) to be 1
    expect length(open_fail.table.free_ofd_ids) to be 0

    set addfault to SimFdTableTestHooks.table_fault_inject(keep_table, "add_ofd_fail")
    set add_table to addfault.table
    set add_fail to SimFdTable.table_open(add_table, "/new2", O_RDWR + O_CREAT)
    expect add_fail.ok to be no
    expect add_fail.reason to be "fault_add_ofd"
    expect add_fail.errno to be EIO
    expect add_table.fault_next to be "add_ofd_fail"
    expect length(add_table.ofds) to be 1
    expect add_table.slots[1] to be nothing
    expect keep_table.files[0].path to be "/keep"
    expect length(keep_table.ofds) to be 1
    expect keep_table.fault_next to be ""
end

test "fd-table-dup: legacy dupfd aliases enforce descriptor and minimum validation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set t to a.table
    for each bad in [nothing, "2", yes, 1.5, 0 - 1]
        set r1 to SimFdTable.fd_dupfd(t, 99, bad)
        expect r1.ok to be no
        expect r1.errno to be EBADF
        expect SimFdTable.table_refs(r1.table, a.fd) to be 1
        set r2 to SimFdTable.fd_dupfd(t, a.fd, bad)
        expect r2.ok to be no
        expect r2.reason to be "bad_min_fd"
        expect r2.errno to be EINVAL
        set r3 to SimFdTable.fd_dupfd_cloexec(t, a.fd, bad)
        expect r3.ok to be no
        expect r3.reason to be "bad_min_fd"
        expect r3.errno to be EINVAL
        expect SimFdTable.table_refs(r3.table, a.fd) to be 1
    end
    set nf to SimFdTable.fd_dupfd_cloexec(t, a.fd, 99)
    expect nf.ok to be no
    expect nf.errno to be EINVAL
    expect nf.reason to be "bad_min_fd"
    set d to SimFdTable.fd_dupfd(t, a.fd, 2)
    expect d.ok to be yes
    expect d.fd to be 2
    expect d.table.slots[2].cloexec to be no
    set dc to SimFdTable.fd_dupfd_cloexec(d.table, a.fd, 3)
    expect dc.ok to be yes
    expect dc.fd to be 3
    expect dc.table.slots[3].cloexec to be yes
    set d2 to SimFdTable.fd_dup_cloexec(dc.table, 99)
    expect d2.ok to be no
    expect d2.errno to be EBADF
    set fill to SimFdTable.table_open(dc.table, "/fill", O_RDONLY + O_CREAT)
    expect fill.fd to be 1
    set d3 to SimFdTable.fd_dup_cloexec(fill.table, a.fd)
    expect d3.ok to be no
    expect d3.errno to be EMFILE
    expect SimFdTable.table_refs(d3.table, a.fd) to be 3
end

test "fd-table-dup: status flag and advance_read helpers reject malformed edges"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 5)
    expect o.ok to be yes
    set t to o.table
    set gen0 to SimFdTable.table_generation(t)
    for each bad in [nothing, "append", yes, 0 - 1, O_CLOEXEC, O_APPEND + O_TRUNC, 9999999]
        set r to SimFdTable.table_set_status_flags(t, o.fd, bad)
        expect r.ok to be no
        expect SimFdTable.table_generation(t) to be gen0
        expect r.reason to be "bad_flags"
        expect r.errno to be EINVAL
    end
    set bad_fd to SimFdTable.table_set_status_flags(t, 99, O_APPEND)
    expect bad_fd.ok to be no
    expect bad_fd.reason to be "bad_fd"
    expect bad_fd.errno to be EBADF
    set app to SimFdTable.table_set_status_flags(t, o.fd, O_APPEND)
    expect app.ok to be yes
    expect SimFdTable.table_get(app.table, o.fd).ofd.append to be yes
    set cleared to SimFdTable.table_set_status_flags(app.table, o.fd, 0)
    expect cleared.ok to be yes
    expect SimFdTable.table_get(cleared.table, o.fd).ofd.append to be no
    set closed to SimFdTable.table_close(cleared.table, o.fd)
    set gone to SimFdTable.table_advance_read(closed.table, o.fd, 1)
    expect gone.ok to be no
    expect gone.reason to be "bad_fd"
    expect gone.errno to be EBADF
    set t2 to SimFdTable.table_new(4)
    set ro to SimFdTable.table_open_sized(t2, "/ro", O_RDONLY + O_CREAT, 5)
    set wo to SimFdTable.table_open_sized(ro.table, "/wo", O_WRONLY + O_CREAT, 5)
    for each bad_count in [nothing, "1", yes, 0 - 1, 1.5, MAX_BYTES + 1]
        set bad_len to SimFdTable.table_advance_read(wo.table, ro.fd, bad_count)
        expect bad_len.ok to be no
        expect bad_len.reason to be "bad_length"
        expect bad_len.errno to be EINVAL
    end
    set no_read to SimFdTable.table_advance_read(wo.table, wo.fd, 1)
    expect no_read.ok to be no
    expect no_read.reason to be "not_readable"
    expect no_read.errno to be EBADF
    set ok_read to SimFdTable.table_advance_read(wo.table, ro.fd, 2)
    expect ok_read.ok to be yes
    expect ok_read.offset to be 2
    expect SimFdTable.table_offset(ok_read.table, ro.fd) to be 2
    set over to SimFdTable.table_advance_read(SimFdTable.table_set_offset(ok_read.table, ro.fd, MAX_BYTES).table, ro.fd, 1)
    expect over.ok to be no
    expect over.reason to be "bad_length"
    expect over.errno to be EINVAL
    expect SimFdTable.table_offset(over.table, ro.fd) to be MAX_BYTES
    expect SimFdTable.table_is_snapshot(nothing) to be yes
    expect SimFdTable.table_is_snapshot(ro.table) to be no
end

test "fd-table-dup: ofd release helpers reject busy closed malformed and stale tables"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set live to SimFdTable.table_open(t, "/live", O_RDWR + O_CREAT)
    expect live.ok to be yes
    set t to live.table
    set busy to SimFdTable.table_ofd_release(t, live.ofd_id)
    expect busy.ok to be no
    expect busy.reason to be "in_use"
    expect busy.errno to be EBADF
    expect SimFdTable.table_refs(t, live.fd) to be 1
    set bad_id to SimFdTable.table_ofd_release(t, 99)
    expect bad_id.ok to be no
    expect bad_id.reason to be "bad_ofd"
    expect bad_id.errno to be EBADF
    set snap to SimFdTable.table_view(t)
    set stale to SimFdTable.table_ofd_release(snap, 0)
    expect stale.ok to be no
    expect stale.reason to be "stale_snapshot"
    expect stale.errno to be EACCES
    set bad_tbl to SimFdTable.table_ofd_release(nothing, 0)
    expect bad_tbl.ok to be no
    expect bad_tbl.reason to be "bad_table"
    set closed to SimFdTable.table_close(t, live.fd)
    set gone to SimFdTable.table_ofd_release(closed.table, live.ofd_id)
    expect gone.ok to be no
    expect gone.reason to be "closed"
    expect gone.errno to be EBADF
    set alias_busy to SimFdTable.fd_ofd_release(t, live.ofd_id)
    expect alias_busy.ok to be no
    expect alias_busy.reason to be "in_use"
    set bad_alias to SimFdTable.fd_ofd_release(nothing, 0)
    expect bad_alias.ok to be no
    expect bad_alias.reason to be "bad_table"
end

test "fd-table-dup: counter helpers clamp overflow and negative deltas"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.counter_inc(MAX_BYTES) to be MAX_BYTES
    expect SimFdTable.counter_inc(0 - 1) to be 0
    expect SimFdTable.counter_add(MAX_BYTES, 5) to be MAX_BYTES
    expect SimFdTable.counter_add(3, 0 - 10) to be 0
    expect SimFdTable.counter_add("bad", 4) to be 4
    expect SimFdTable.counter_add(4, "bad") to be 4
    expect SimFdTable.counter_add(1.5, 2) to be 2
end

test "fd-table-dup: public open paths enforce policy existence and accounting"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set gen0 to SimFdTable.table_generation(t)
    set missing to SimFdTable.table_open(t, "/missing", O_RDWR)
    expect missing.ok to be no
    expect missing.reason to be "not_found"
    expect missing.errno to be ENOENT
    expect length(missing.table.ofds) to be 0
    expect SimFdTable.table_generation(missing.table) to be gen0
    set root to SimFdTable.table_set_root(t, "/sandbox")
    expect root.ok to be yes
    set escaped to SimFdTable.table_open(root.table, "/outside/file", O_RDWR + O_CREAT)
    expect escaped.ok to be no
    expect escaped.reason to be "outside_root"
    expect escaped.errno to be EACCES
    expect length(escaped.table.ofds) to be 0
    set link to SimFdTable.table_add_symlink(root.table, "/sandbox/link", "/sandbox/real")
    expect link.ok to be yes
    set via_link to SimFdTable.table_open(link.table, "/sandbox/link", O_RDWR + O_CREAT)
    expect via_link.ok to be no
    expect via_link.reason to be "symlink"
    expect via_link.errno to be ELOOP
    set opened to SimFdTable.table_open(t, "/created", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    expect length(opened.table.files) to be 1
    expect opened.table.files[0].path to be "/created"
    expect opened.table.ofds[opened.ofd_id].refs to be 1
    expect SimFdTable.table_generation(opened.table) to be gen0 + 1
    expect SimFdTable.table_open_count(opened.table) to be 1
    expect SimFdTable.table_refs(opened.table, opened.fd) to be 1
    set exists to SimFdTable.table_open(opened.table, "/created", O_RDWR + O_CREAT + O_EXCL)
    expect exists.ok to be no
    expect exists.reason to be "exists"
    expect exists.errno to be EEXIST
    set pwrite to SimFdTable.table_open(t, "/write", O_RDWR + O_CREAT)
    expect pwrite.ok to be yes
    set forged to pwrite.table
    set forged.files to []
    set before_gen to SimFdTable.table_generation(forged)
    set bad_write to SimFdTable.table_write(forged, pwrite.fd, 4)
    expect bad_write.ok to be no
    expect bad_write.reason to be "not_found"
    expect bad_write.errno to be ENOENT
    expect length(bad_write.table.files) to be 0
    expect SimFdTable.table_generation(bad_write.table) to be before_gen
end

test "fd-table-dup: exclusive path kind binding and canonical open identity"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set m to SimFdTable.table_add_mount(t, "/alias", "/real")
    expect m.ok to be yes
    set opened to SimFdTable.table_open(m.table, "/alias/file", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    expect opened.entry.path to be "/real/file"
    expect opened.ofd.path to be "/real/file"
    expect SimFdTable.table_get(opened.table, opened.fd).entry.path to be "/real/file"
    set conflict to SimFdTable.table_open_kind(opened.table, "/real/file", O_RDWR, "pipe", 0)
    expect conflict.ok to be no
    expect conflict.reason to be "kind_conflict"
    expect conflict.errno to be EEXIST
    expect SimFdTable.table_open_count(conflict.table) to be 1
    expect length(conflict.table.ofds) to be 1
    set conflict_alias to SimFdTable.table_open_kind(opened.table, "/alias/file", O_RDWR, "null", 0)
    expect conflict_alias.ok to be no
    expect conflict_alias.reason to be "kind_conflict"
    expect conflict_alias.errno to be EEXIST
    set p to SimFdTable.table_open_kind(t, "/pipe", O_RDWR, "pipe", 0)
    expect p.ok to be yes
    expect p.entry.path to be "/pipe"
    set file_attempt to SimFdTable.table_open(p.table, "/pipe", O_RDWR + O_CREAT)
    expect file_attempt.ok to be no
    expect file_attempt.reason to be "kind_conflict"
    expect file_attempt.errno to be EEXIST
    expect SimFdTable.table_open_count(file_attempt.table) to be 1
    set socket_attempt to SimFdTable.table_open_kind(p.table, "/pipe", O_RDWR, "socket", 0)
    expect socket_attempt.ok to be no
    expect socket_attempt.reason to be "kind_conflict"
    expect socket_attempt.errno to be EEXIST
    set raw_pipe to SimFdTable.table_open_kind(p.table, "/pipe", O_RDWR, "null", 0)
    expect raw_pipe.ok to be no
    expect raw_pipe.reason to be "kind_conflict"
    expect raw_pipe.errno to be EEXIST
    set direct_add to SimFdTable.table_open(p.table, "/pipe", O_RDWR + O_CREAT)
    expect direct_add.ok to be no
    expect direct_add.reason to be "kind_conflict"
    expect direct_add.errno to be EEXIST
end

test "fd-table-dup: successful lookups return detached continuation tables"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set opened to SimFdTable.table_open(t, "/io", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    set got to SimFdTable.table_get(opened.table, opened.fd)
    expect got.ok to be yes
    expect SimFdTable.table_is_view(got.table) to be no
    expect SimFdTable.table_is_snapshot(got.table) to be no
    expect SimFdTable.table_refs(got.table, opened.fd) to be 1
    expect SimFdTable.table_generation(got.table) to be SimFdTable.table_generation(opened.table)
    set w to SimFdTable.table_write(got.table, opened.fd, 4)
    expect w.ok to be yes
    expect w.written to be 4
    expect w.offset to be 4
    expect SimFdTable.table_offset(opened.table, opened.fd) to be 0
    expect opened.table.write_bytes to be 0
    set gotc to SimFdTable.table_get_cloexec(opened.table, opened.fd)
    expect gotc.ok to be yes
    expect SimFdTable.table_is_view(gotc.table) to be no
    set changed to SimFdTable.table_set_cloexec(gotc.table, opened.fd, yes)
    expect changed.ok to be yes
    expect changed.cloexec to be yes
    expect opened.table.slots[opened.fd].cloexec to be no
    set bad_get to SimFdTable.table_get(opened.table, 99)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    expect bad_get.errno to be EBADF
    expect SimFdTable.table_is_view(bad_get.table) to be no
    set chained to SimFdTable.table_write(bad_get.table, opened.fd, 2)
    expect chained.ok to be yes
    expect chained.written to be 2
    expect opened.table.write_bytes to be 0
    set snap to SimFdTable.table_view(opened.table)
    set stale_write to SimFdTable.table_write(snap, opened.fd, 1)
    expect stale_write.ok to be no
    expect stale_write.reason to be "stale_snapshot"
    expect stale_write.errno to be EACCES
    expect SimFdTable.table_get(snap, opened.fd).reason to be "stale_snapshot"
end

test "fd-table-dup: generation saturation blocks mutations before state changes"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(6)
    set a to SimFdTable.table_open(t0, "/base", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set b to SimFdTable.table_open(a.table, "/extra", O_RDWR + O_CREAT + O_CLOEXEC)
    expect b.ok to be yes
    set c to SimFdTable.table_open(b.table, "/extra2", O_RDWR + O_CREAT + O_CLOEXEC)
    expect c.ok to be yes
    set d to SimFdTable.table_dup(c.table, a.fd)
    expect d.ok to be yes
    set sat to d.table
    set sat.generation to MAX_BYTES - 1
    set before_open_count to sat.open_count
    set before_close_count to sat.close_count
    set before_files to length(sat.files)
    set before_gen to SimFdTable.table_generation(sat)
    set results to [
        SimFdTable.table_open(sat, "/new", O_RDWR + O_CREAT),
        SimFdTable.table_open(sat, "/base", O_RDWR),
        SimFdTable.table_open_kind(sat, "/p", O_RDWR, "pipe", 0),
        SimFdTable.table_close(sat, a.fd),
        SimFdTable.table_dup(sat, a.fd),
        SimFdTable.table_dup_min(sat, a.fd, 4),
        SimFdTable.table_dup2(sat, a.fd, b.fd),
        SimFdTable.table_dup3(sat, a.fd, 4, 0),
        SimFdTable.table_set_cloexec(sat, a.fd, yes),
        SimFdTable.table_set_status_flags(sat, a.fd, O_APPEND),
        SimFdTable.table_set_offset(sat, a.fd, 5),
        SimFdTable.table_lseek(sat, a.fd, 1, SEEK_SET),
        SimFdTable.table_read(sat, a.fd, 2),
        SimFdTable.table_write(sat, a.fd, 2),
        SimFdTable.table_advance_read(sat, a.fd, 2),
        SimFdTable.table_sweep_cloexec(sat),
        SimFdTable.table_sync_file(sat, "/base", 5),
        SimFdTableTestHooks.table_fault_inject(sat, "add_ofd_fail"),
        SimFdTable.table_add_symlink(sat, "/link", "/base"),
        SimFdTable.table_add_mount(sat, "/mnt", "/base"),
        SimFdTable.table_set_root(sat, "/"),
        SimFdTable.table_policy_bump(sat)
    ]
    for each res in results
        expect res.ok to be no
        expect res.reason to be "generation_exhausted"
        expect res.errno to be EINVAL
        expect SimFdTable.table_generation(res.table) to be before_gen
    end
    expect SimFdTable.table_generation(sat) to be before_gen
    expect sat.open_count to be before_open_count
    expect sat.close_count to be before_close_count
    expect length(sat.files) to be before_files
    expect sat.slots[a.fd] is not nothing to be yes
    expect sat.slots[b.fd] is not nothing to be yes
    expect sat.slots[c.fd].cloexec to be yes
    expect length(sat.symlinks) to be 0
    expect length(sat.mounts) to be 0
end

test "fd-table-dup: saturated generation blocks open and sweep atomically"
    import SimFdTable
    import SimFdTableTestHooks
    set psat to SimFdTable.table_new(4)
    set psat.generation to MAX_BYTES - 1
    set inst to SimFdTable.table_open(psat, "/pending", O_RDWR + O_CREAT)
    expect inst.ok to be no
    expect inst.reason to be "generation_exhausted"
    expect inst.errno to be EINVAL
    expect inst.table.generation to be MAX_BYTES - 1
    expect SimFdTable.table_open_count(inst.table) to be 0
    expect length(inst.table.files) to be 0
    expect length(inst.table.ofds) to be 0
    set rt to SimFdTable.table_new(2)
    set ro to SimFdTable.table_open(rt, "/release", O_RDWR + O_CREAT)
    set rc to SimFdTable.table_close(ro.table, ro.fd)
    set closed_sat to rc.table
    set closed_sat.generation to MAX_BYTES - 1
    set rel to SimFdTable.table_ofd_release(closed_sat, ro.ofd_id)
    expect rel.ok to be no
    expect rel.reason to be "generation_exhausted"
    expect rel.errno to be EINVAL
    expect rel.table.ofds[ro.ofd_id].open to be no
    expect length(rel.table.free_ofd_ids) to be 1
    set s to SimFdTable.table_new(4)
    set s1 to SimFdTable.table_open(s, "/one", O_RDWR + O_CREAT + O_CLOEXEC)
    set s2 to SimFdTable.table_open(s1.table, "/two", O_RDWR + O_CREAT + O_CLOEXEC)
    set two to s2.table
    set two.generation to MAX_BYTES - 2
    set swept to SimFdTable.table_sweep_cloexec(two)
    expect swept.ok to be no
    expect swept.reason to be "generation_exhausted"
    expect swept.errno to be EINVAL
    expect swept.closed to be 0
    expect SimFdTable.table_open_count(swept.table) to be 2
    expect swept.table.close_count to be 0
    expect SimFdTable.table_generation(swept.table) to be MAX_BYTES - 2
    expect swept.table.slots[s1.fd].cloexec to be yes
    expect swept.table.slots[s2.fd].cloexec to be yes
    set one to SimFdTable.table_new(4)
    set o1 to SimFdTable.table_open(one, "/only", O_RDWR + O_CREAT + O_CLOEXEC)
    set one_sat to o1.table
    set one_sat.generation to MAX_BYTES - 2
    set swept_ok to SimFdTable.table_sweep_cloexec(one_sat)
    expect swept_ok.ok to be yes
    expect swept_ok.closed to be 1
    expect SimFdTable.table_generation(swept_ok.table) to be MAX_BYTES - 1
end


test "fd-table-dup: byte and utf8 predicate inputs are capped at MAX_PATH"
    import SimFdTable
    set big to []
    set i to 0
    while i < MAX_PATH + 20
        set big to push(big, 97)
        set i to i + 1
    end
    expect length(big) > MAX_PATH to be yes
    expect SimFdTable.path_bytes_have_control(big) to be yes
    expect SimFdTable.path_has_dot_segment(big) to be yes
    expect SimFdTable.path_has_empty_segment(big) to be yes
    expect SimFdTable.path_has_forbidden_unicode(big) to be yes
    expect SimFdTable.path_is_nfc(big) to be no
    expect SimFdTable.utf8_next(big, 0).cp to be -1
    expect SimFdTable.utf8_next(big, 0).next to be 0
    expect SimFdTable.path_valid(bytes_text(big)) to be no
end

test "syscall/fd-table integration: guard corruption and malformed capacities fail atomically"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(112)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/a")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 6, O_RDWR + O_CREAT])
    expect o.ok to be yes
    expect o.result to be 3
    set s to o.state
    set gen0 to SimFdTable.table_generation(s.fd_table)
    set opened to SimFdTable.table_get(s.fd_table, 3)
    expect opened.ok to be yes
    set forged to s.fd_table
    set before_refs to SimFdTable.table_get(forged, 3).ofd.refs
    set raw to forged.ofds[opened.ofd.id]
    expect raw.path to be "/tmp/a"
    set raw.guard_path to "/tmp/b"
    set forged.ofds to SimFdTable.list_set(forged.ofds, opened.ofd.id, raw)
    set evil to s
    set evil.fd_table to forged
    set before_open to forged.open_count
    set before_dup to forged.dup_count
    set dup_bad to SimSyscall.syscall_invoke(evil, SYS_DUP, [3])
    expect dup_bad.ok to be no
    expect dup_bad.errno to be EINVAL
    expect dup_bad.reason to be "bad_table"
    expect evil.fd_table.generation to be gen0
    expect evil.fd_table.open_count to be before_open
    expect evil.fd_table.dup_count to be before_dup
    expect evil.fd_table.ofds[opened.ofd.id].refs to be before_refs
    expect evil.fd_table.slots[4] to be nothing
    set bads to [nothing, "", "4", yes, no, 0, 0 - 1, 1.5, 1e308, MAX_FDS + 1]
    for each bad in bads
        set badtbl to SimFdTable.table_new(bad)
        expect badtbl.ok to be no
        expect badtbl.limit to be 0
        set bad_state to s
        set bad_state.fd_table to badtbl
        set br to SimSyscall.syscall_invoke(bad_state, SYS_OPEN, [USER_BASE, 6, O_RDWR + O_CREAT])
        expect br.ok to be no
        expect br.errno to be EINVAL
        expect br.reason to be "bad_table"
    end
end

test "syscall/fd-table integration: valid NFC combining names open while NFD is rejected"
    import SimSyscall
    import SimFdTable
    set s to SimSyscall.state_new_ready(114)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/café")
    set s to p.state
    set cafe to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 10, O_RDWR + O_CREAT])
    expect cafe.ok to be yes
    expect cafe.result to be 3
    set s to cafe.state
    set p to SimSyscall.state_write_text(s, USER_BASE, bytes_text([47, 116, 109, 112, 47, 224, 164, 149, 224, 165, 141, 98]))
    set s to p.state
    set indic to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 12, O_RDWR + O_CREAT])
    expect indic.ok to be yes
    expect indic.result to be 4
    set s to indic.state
    set p to SimSyscall.state_write_text(s, USER_BASE, bytes_text([47, 116, 109, 112, 47, 216, 168, 216, 177, 216, 168, 216, 167, 216, 161, 98]))
    set s to p.state
    set arabic to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 16, O_RDWR + O_CREAT])
    expect arabic.ok to be yes
    expect arabic.result to be 5
    set s to arabic.state
    set p to SimSyscall.state_write_text(s, USER_BASE, bytes_text([47, 116, 109, 112, 47, 99, 97, 102, 101, 204, 129]))
    set s to p.state
    set nfd to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 11, O_RDWR + O_CREAT])
    expect nfd.ok to be no
    expect nfd.errno to be EINVAL
    expect nfd.reason to be "bad_path"
    set p to SimSyscall.state_write_text(s, USER_BASE, bytes_text([47, 116, 109, 112, 47, 225, 132, 128, 225, 133, 161]))
    set s to p.state
    set jamo to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 11, O_RDWR + O_CREAT])
    expect jamo.ok to be no
    expect jamo.errno to be EINVAL
    expect jamo.reason to be "bad_path"
end

test "syscall/fd-table integration: dup fcntl close and exec failures leave state atomic"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(115)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/roll")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 8, O_RDWR + O_CREAT])
    expect o.ok to be yes
    expect o.result to be 3
    set s to o.state
    set d to SimSyscall.syscall_invoke(s, SYS_DUP, [3])
    expect d.ok to be yes
    expect d.result to be 4
    set base to d.state
    set f1 to SimFdTableTestHooks.table_fault_inject(base.fd_table, "install_preflight")
    expect f1.ok to be yes
    set evil1 to base
    set evil1.fd_table to f1.table
    set refs0 to SimFdTable.table_get(evil1.fd_table, 3).ofd.refs
    set open0 to evil1.fd_table.open_count
    set dup0 to evil1.fd_table.dup_count
    set r1 to SimSyscall.syscall_invoke(evil1, SYS_DUP, [3])
    expect r1.ok to be no
    expect r1.errno to be EIO
    expect r1.reason to be "fault_install_preflight"
    expect r1.state.fd_table.open_count to be open0
    expect r1.state.fd_table.dup_count to be dup0
    expect SimFdTable.table_get(r1.state.fd_table, 3).ofd.refs to be refs0
    expect SimFdTable.table_get(r1.state.fd_table, 5).ok to be no
    set f2 to SimFdTableTestHooks.table_fault_inject(base.fd_table, "install_preflight")
    set evil2 to base
    set evil2.fd_table to f2.table
    set r2 to SimSyscall.syscall_invoke(evil2, SYS_DUP2, [3, 6])
    expect r2.ok to be no
    expect r2.errno to be EIO
    expect r2.reason to be "fault_install_preflight"
    expect r2.state.fd_table.open_count to be open0
    expect SimFdTable.table_get(r2.state.fd_table, 6).ok to be no
    set f3 to SimFdTableTestHooks.table_fault_inject(base.fd_table, "install_slot_inc")
    set evil3 to base
    set evil3.fd_table to f3.table
    set r3 to SimSyscall.syscall_invoke(evil3, SYS_DUP3, [3, 7, O_CLOEXEC])
    expect r3.ok to be no
    expect r3.errno to be EIO
    expect r3.reason to be "fault_install_slot_inc"
    expect r3.state.fd_table.open_count to be open0
    expect r3.state.fd_table.dup3_count to be base.fd_table.dup3_count
    expect SimFdTable.table_get(r3.state.fd_table, 7).ok to be no
    set gen0 to SimFdTable.table_generation(base.fd_table)
    set badfl to SimSyscall.syscall_invoke(base, SYS_FCNTL, [3, F_SETFL, O_CLOEXEC])
    expect badfl.ok to be no
    expect badfl.errno to be EINVAL
    expect badfl.reason to be "bad_flags"
    expect badfl.state.fd_table.generation to be gen0
    expect SimFdTable.table_get(badfl.state.fd_table, 3).slot.cloexec to be no
    expect SimFdTable.table_get(badfl.state.fd_table, 3).ofd.append to be no
    set badarg to SimSyscall.syscall_invoke(base, SYS_FCNTL, [3, F_SETFD, 0 - 1])
    expect badarg.ok to be no
    expect badarg.errno to be EINVAL
    expect badarg.state.fd_table.generation to be gen0
    set cbad to SimSyscall.syscall_invoke(base, SYS_CLOSE, [99])
    expect cbad.ok to be no
    expect cbad.errno to be EBADF
    expect cbad.state.fd_table.generation to be gen0
    expect SimFdTable.table_get(cbad.state.fd_table, 3).ok to be yes
    set clo to SimSyscall.syscall_invoke(base, SYS_FCNTL, [3, F_SETFD, FD_CLOEXEC])
    expect clo.ok to be yes
    set clo_state to clo.state
    set forged to clo_state.fd_table
    set got3 to SimFdTable.table_get(forged, 3)
    set exrefs to got3.ofd.refs
    set raw3 to forged.ofds[got3.ofd.id]
    set raw3.guard_path to "/tmp/other"
    set forged.ofds to SimFdTable.list_set(forged.ofds, got3.ofd.id, raw3)
    set evil_ex to clo_state
    set evil_ex.fd_table to forged
    set before_ex_open to forged.open_count
    set exbad to SimSyscall.syscall_invoke(evil_ex, SYS_EXEC, [])
    expect exbad.ok to be no
    expect exbad.errno to be EINVAL
    expect exbad.reason to be "bad_table"
    expect evil_ex.fd_table.ofds[got3.ofd.id].refs to be exrefs
    expect evil_ex.fd_table.open_count to be before_ex_open
    expect evil_ex.fd_table.slots[3] is not nothing to be yes
end

test "fd-table-dup: table_sync_file and table_write enforce kind and root invariants atomically"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set pipe to SimFdTable.table_open_kind(t, "/node", O_RDWR, "pipe", 5)
    expect pipe.ok to be yes
    set gen0 to SimFdTable.table_generation(pipe.table)
    set epoch0 to pipe.table.policy_epoch
    set synced to SimFdTable.table_sync_file(pipe.table, "/node", 9)
    expect synced.ok to be no
    expect synced.reason to be "kind_conflict"
    expect synced.errno to be EEXIST
    expect length(synced.table.files) to be 0
    expect SimFdTable.table_generation(synced.table) to be gen0
    expect synced.table.policy_epoch to be epoch0
    expect SimFdTable.table_get(synced.table, pipe.fd).ok to be yes
    expect SimFdTable.table_get(synced.table, pipe.fd).ofd.size to be 0

    set forged to synced.table
    set forged.files to [{path: "/node", size: 3}]
    set forged_gen to forged.generation
    set bad_get to SimFdTable.table_get(forged, pipe.fd)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_table"
    expect bad_get.errno to be EINVAL
    set bad_sync to SimFdTable.table_sync_file(forged, "/other", 1)
    expect bad_sync.ok to be no
    expect bad_sync.reason to be "bad_table"
    expect bad_sync.errno to be EINVAL
    expect length(bad_sync.table.files) to be 1
    expect bad_sync.table.generation to be forged_gen
    set bad_write to SimFdTable.table_write(forged, pipe.fd, 2)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_table"
    expect bad_write.errno to be EINVAL
    expect bad_write.table.generation to be forged_gen

    set rooted_base to SimFdTable.table_set_root(SimFdTable.table_new(4), "/sandbox")
    set rooted to rooted_base.table
    set out_forged to rooted
    set out_forged.files to [{path: "/outside/leak", size: 1}]
    set out_gen to out_forged.generation
    set out_sync to SimFdTable.table_sync_file(out_forged, "/sandbox/ok", 2)
    expect out_sync.ok to be no
    expect out_sync.reason to be "bad_table"
    expect out_sync.errno to be EINVAL
    expect length(out_sync.table.files) to be 1
    expect out_sync.table.files[0].path to be "/outside/leak"
    expect out_sync.table.generation to be out_gen
    set out_pipe to SimFdTable.table_open_kind(rooted, "/sandbox/node", O_RDWR, "pipe", 0)
    set out_write_forged to out_pipe.table
    set out_write_forged.files to [{path: "/outside/leak", size: 1}]
    set out_write_gen to out_write_forged.generation
    set out_write to SimFdTable.table_write(out_write_forged, out_pipe.fd, 3)
    expect out_write.ok to be no
    expect out_write.reason to be "bad_table"
    expect out_write.errno to be EINVAL
    expect out_write.table.generation to be out_write_gen
    expect out_write.table.files[0].path to be "/outside/leak"
    set okfile to SimFdTable.table_open(rooted, "/sandbox/ok", O_RDWR + O_CREAT)
    expect okfile.ok to be yes
    set ok_sync to SimFdTable.table_sync_file(okfile.table, "/sandbox/ok", 7)
    expect ok_sync.ok to be yes
    expect length(ok_sync.table.files) to be 1
    expect ok_sync.table.files[0].path to be "/sandbox/ok"
    expect ok_sync.table.files[0].size to be 7
    expect SimFdTable.table_get(ok_sync.table, okfile.fd).ofd.size to be 7
end

test "fd-table-dup: stale open OFDs stay root-bound across policy epochs"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set across to SimFdTable.table_open_sized(t0, "/sandbox/file", O_RDWR + O_CREAT, 10)
    expect across.ok to be yes
    set t to across.table
    set old_epoch to t.policy_epoch
    set narrowed to SimFdTable.table_set_root(t, "/sandbox")
    expect narrowed.ok to be yes
    set t to narrowed.table
    expect t.root to be "/sandbox"
    expect t.policy_epoch to be old_epoch + 1
    expect t.ofds[across.ofd_id].guard_root to be "/sandbox"
    expect t.ofds[across.ofd_id].guard_epoch to be old_epoch
    set got to SimFdTable.table_get(t, across.fd)
    expect got.ok to be yes
    expect got.ofd.guard_root to be "/sandbox"
    expect got.ofd.guard_epoch to be old_epoch
    set r to SimFdTable.table_read(t, across.fd, 1)
    expect r.ok to be no
    expect r.reason to be "path_changed"
    expect r.errno to be EACCES
    set w to SimFdTable.table_write(t, across.fd, 1)
    expect w.ok to be no
    expect w.reason to be "path_changed"
    expect w.errno to be EACCES
    set seek to SimFdTable.table_lseek(t, across.fd, 0, SEEK_SET)
    expect seek.ok to be no
    expect seek.reason to be "path_changed"
    expect seek.errno to be EACCES
    set setoff to SimFdTable.table_set_offset(t, across.fd, 2)
    expect setoff.ok to be no
    expect setoff.reason to be "path_changed"
    expect setoff.errno to be EACCES
    set adv to SimFdTable.table_advance_read(t, across.fd, 1)
    expect adv.ok to be no
    expect adv.reason to be "path_changed"
    expect adv.errno to be EACCES
    set status to SimFdTable.table_set_status_flags(t, across.fd, O_APPEND)
    expect status.ok to be no
    expect status.reason to be "path_changed"
    expect status.errno to be EACCES
    set d to SimFdTable.table_dup(t, across.fd)
    expect d.ok to be no
    expect d.reason to be "path_changed"
    expect d.errno to be EACCES
    set d2 to SimFdTable.table_dup2(t, across.fd, 3)
    expect d2.ok to be no
    expect d2.reason to be "path_changed"
    expect d2.errno to be EACCES
    expect d2.table.slots[3] to be nothing
    set d3 to SimFdTable.table_dup3(t, across.fd, 4, O_CLOEXEC)
    expect d3.ok to be no
    expect d3.reason to be "path_changed"
    expect d3.errno to be EACCES
    expect d3.table.slots[4] to be nothing
    expect SimFdTable.table_refs(t, across.fd) to be 1
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_generation(t) to be narrowed.table.generation

    set forged to t
    set raw to forged.ofds[across.ofd_id]
    set raw.guard_root to "/"
    set forged.ofds to SimFdTable.list_set(forged.ofds, across.ofd_id, raw)
    expect SimFdTable.table_get(forged, across.fd).reason to be "bad_table"
    expect SimFdTable.table_sync_file(forged, "/sandbox/file", 4).reason to be "bad_table"
    expect SimFdTable.table_open(forged, "/sandbox/other", O_RDWR + O_CREAT).reason to be "bad_table"
    expect SimFdTable.table_dup(forged, across.fd).reason to be "bad_table"
end

test "fd-table-dup: exported aliases and predicates fail closed on invalid inputs"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.is_fd_table(nothing) to be no
    expect SimFdTable.is_fd_table({kind: "fd_table"}) to be no
    set base to SimFdTable.table_new(4)
    expect SimFdTable.is_fd_table(base) to be yes
    set opened to SimFdTable.fd_open(base, "/alias", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    set t to opened.table
    set gen0 to SimFdTable.table_generation(t)
    expect SimFdTable.is_fd_table(t) to be yes

    set rooted_base to SimFdTable.table_set_root(SimFdTable.table_new(4), "/sandbox")
    set rooted_open to SimFdTable.table_open(rooted_base.table, "/sandbox/a", O_RDWR + O_CREAT)
    expect SimFdTable.is_fd_table(rooted_open.table) to be yes
    set forged_root to rooted_open.table
    set raw_root to forged_root.ofds[rooted_open.ofd_id]
    set raw_root.guard_root to "/"
    set forged_root.ofds to SimFdTable.list_set(forged_root.ofds, rooted_open.ofd_id, raw_root)
    expect SimFdTable.is_fd_table(forged_root) to be no

    expect SimFdTable.table_generation_saturated(nothing) to be no
    expect SimFdTable.table_generation_saturated({generation: "1"}) to be no
    expect SimFdTable.table_generation_saturated({generation: MAX_BYTES - 2}) to be no
    expect SimFdTable.table_generation_saturated({generation: MAX_BYTES - 1}) to be yes
    expect SimFdTable.table_generation_saturated({generation: MAX_BYTES}) to be yes

    set bad_news to [
        SimFdTable.fdtable_new(0),
        SimFdTable.fdt_new(0),
        SimFdTable.new_fd_table(0),
        SimFdTable.fdtable_new(nothing),
        SimFdTable.fdt_new(MAX_FDS + 1),
        SimFdTable.new_fd_table("4")
    ]
    for each bad_new in bad_news
        expect bad_new.ok to be no
        expect bad_new.limit to be 0
        expect bad_new.reason to be "bad_limit"
        expect bad_new.errno to be EINVAL
    end

    set bad_alloc to SimFdTable.fd_alloc(t, "relative", O_RDWR)
    expect bad_alloc.ok to be no
    expect bad_alloc.reason to be "bad_path"
    expect bad_alloc.errno to be EINVAL
    expect bad_alloc.table.open_count to be 1
    expect SimFdTable.table_generation(bad_alloc.table) to be gen0
    set bad_open to SimFdTable.fd_open(t, "/badflags", FLAG_MAX + 1)
    expect bad_open.ok to be no
    expect bad_open.reason to be "bad_flags"
    expect bad_open.errno to be EINVAL
    expect SimFdTable.table_generation(bad_open.table) to be gen0

    set bad_get to SimFdTable.fd_get(t, 99)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    expect bad_get.errno to be EBADF
    set bad_close to SimFdTable.fd_close(t, 99)
    expect bad_close.ok to be no
    expect bad_close.reason to be "bad_fd"
    expect bad_close.errno to be EBADF
    set bad_dup_results to [
        SimFdTable.fd_dup(t, 99),
        SimFdTable.fd_dup_min(t, 99, 0),
        SimFdTable.fd_dup_min_flags(t, 99, 0, 0),
        SimFdTable.fd_dupfd(t, 99, 0),
        SimFdTable.fd_dupfd_cloexec(t, 99, 0),
        SimFdTable.fd_dup_cloexec(t, 99),
        SimFdTable.fd_dup2(t, 99, 2),
        SimFdTable.fd_get_cloexec(t, 99)
    ]
    for each bad_dup in bad_dup_results
        expect bad_dup.ok to be no
        expect bad_dup.reason to be "bad_fd"
        expect bad_dup.errno to be EBADF
        expect bad_dup.table.open_count to be 1
        expect SimFdTable.table_generation(bad_dup.table) to be gen0
    end
    set bad_dup3 to SimFdTable.fd_dup3(t, 99, 99, 0)
    expect bad_dup3.ok to be no
    expect bad_dup3.reason to be "bad_fd"
    expect bad_dup3.errno to be EBADF
    set bad_flags_dup3 to SimFdTable.fd_dup3(t, opened.fd, 2, 7)
    expect bad_flags_dup3.ok to be no
    expect bad_flags_dup3.reason to be "bad_flags"
    expect bad_flags_dup3.errno to be EINVAL

    set bad_clo to SimFdTable.fd_set_cloexec(t, opened.fd, 1)
    expect bad_clo.ok to be no
    expect bad_clo.reason to be "bad_cloexec"
    expect bad_clo.errno to be EINVAL
    expect SimFdTable.table_generation(bad_clo.table) to be gen0
    set bad_off to SimFdTable.fd_set_offset(t, opened.fd, 0 - 1)
    expect bad_off.ok to be no
    expect bad_off.reason to be "bad_offset"
    expect bad_off.errno to be EINVAL
    set bad_whence to SimFdTable.fd_lseek(t, opened.fd, 0, 9)
    expect bad_whence.ok to be no
    expect bad_whence.reason to be "bad_whence"
    expect bad_whence.errno to be EINVAL
    set bad_read to SimFdTable.fd_read(t, opened.fd, 0 - 1)
    expect bad_read.ok to be no
    expect bad_read.reason to be "bad_length"
    expect bad_read.errno to be EINVAL
    set bad_write to SimFdTable.fd_write(t, opened.fd, 0 - 1)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_length"
    expect bad_write.errno to be EINVAL
    set bad_release to SimFdTable.fd_ofd_release(t, 99)
    expect bad_release.ok to be no
    expect bad_release.reason to be "bad_ofd"
    expect bad_release.errno to be EBADF
    expect SimFdTable.table_generation(bad_release.table) to be gen0
end

test "fd-table-dup: sync and file-add invariants hold across canonical mount aliases and closed OFDs"
    import SimFdTable
    import SimFdTableTestHooks
    set mounted to SimFdTable.table_add_mount(SimFdTable.table_new(8), "/alias", "/real")
    expect mounted.ok to be yes
    set opened to SimFdTable.table_open_kind(mounted.table, "/alias/node", O_RDWR, "pipe", 5)
    expect opened.ok to be yes
    expect opened.ofd.path to be "/real/node"
    expect opened.ofd.guard_path to be "/real/node"
    expect length(opened.table.files) to be 0
    set gen0 to SimFdTable.table_generation(opened.table)
    set alias_sync to SimFdTable.table_sync_file(opened.table, "/alias/node", 9)
    expect alias_sync.ok to be no
    expect alias_sync.reason to be "kind_conflict"
    expect alias_sync.errno to be EEXIST
    expect length(alias_sync.table.files) to be 0
    expect SimFdTable.table_generation(alias_sync.table) to be gen0
    set direct_sync to SimFdTable.table_sync_file(opened.table, "/real/node", 9)
    expect direct_sync.ok to be no
    expect direct_sync.reason to be "kind_conflict"
    expect length(direct_sync.table.files) to be 0
    expect SimFdTable.table_generation(direct_sync.table) to be gen0

    set closed to SimFdTable.table_close(opened.table, opened.fd)
    expect closed.ok to be yes
    set closed_gen to SimFdTable.table_generation(closed.table)
    set closed_sync to SimFdTable.table_sync_file(closed.table, "/alias/node", 4)
    expect closed_sync.ok to be yes
    expect length(closed_sync.table.files) to be 1
    expect closed_sync.table.files[0].path to be "/real/node"
    expect closed_sync.table.files[0].size to be 4
    expect SimFdTable.table_generation(closed_sync.table) to be closed_gen + 1
    expect SimFdTable.is_fd_table(closed_sync.table) to be yes
    set bad_write to SimFdTable.table_write(closed_sync.table, opened.fd, 1)
    expect bad_write.ok to be no
    expect bad_write.reason to be "bad_fd"
    expect bad_write.errno to be EBADF
    expect closed.table.generation to be closed_gen
    expect length(closed.table.files) to be 0
end

test "fd-table-dup: table_sync_file synchronizes existing open OFDs and rejects malformed inputs"
    import SimFdTable
    import SimFdTableTestHooks
    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/orphan", O_RDWR + O_CREAT, 3)
    expect opened.ok to be yes
    set forged to opened.table
    set forged.files to []
    set gen0 to SimFdTable.table_generation(forged)
    expect SimFdTable.is_fd_table(forged) to be yes

    set view to SimFdTable.table_view(forged)
    set vres to SimFdTable.table_sync_file(view, "/orphan", 5)
    expect vres.ok to be no
    expect vres.reason to be "stale_snapshot"
    expect vres.errno to be EACCES
    expect vres.table.generation to be gen0

    set bad_path to SimFdTable.table_sync_file(forged, "relative", 5)
    expect bad_path.ok to be no
    expect bad_path.reason to be "bad_path"
    expect bad_path.errno to be EINVAL
    set bad_size to SimFdTable.table_sync_file(forged, "/orphan", 0 - 1)
    expect bad_size.ok to be no
    expect bad_size.reason to be "bad_size"
    expect bad_size.errno to be EINVAL
    expect length(bad_size.table.files) to be 0
    expect bad_size.table.generation to be gen0

    set sat to forged
    set sat.generation to MAX_BYTES - 1
    set sat_res to SimFdTable.table_sync_file(sat, "/orphan", 5)
    expect sat_res.ok to be no
    expect sat_res.reason to be "generation_exhausted"
    expect sat_res.errno to be EINVAL
    expect length(sat_res.table.files) to be 0
    expect sat_res.table.generation to be MAX_BYTES - 1

    set synced to SimFdTable.table_sync_file(forged, "/orphan", 7)
    expect synced.ok to be yes
    expect length(synced.table.files) to be 1
    expect synced.table.files[0].path to be "/orphan"
    expect synced.table.files[0].size to be 7
    expect synced.table.ofds[opened.ofd_id].size to be 7
    expect SimFdTable.table_generation(synced.table) to be gen0 + 1
    expect SimFdTable.is_fd_table(synced.table) to be yes
    set read_back to SimFdTable.table_read(synced.table, opened.fd, 10)
    expect read_back.ok to be yes
    expect read_back.read to be 7
    expect read_back.table.ofds[opened.ofd_id].size to be 7
end

test "fd-table-dup: policy epoch shifts uniformly invalidate stale OFDs without poisoning state"
    import SimFdTable
    import SimFdTableTestHooks
    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/sandbox/file", O_RDWR + O_CREAT, 4)
    expect opened.ok to be yes
    set narrowed to SimFdTable.table_set_root(opened.table, "/sandbox")
    expect narrowed.ok to be yes
    set t to narrowed.table
    expect t.root to be "/sandbox"
    set epoch0 to t.policy_epoch
    set bumped to SimFdTable.table_policy_bump(t)
    expect bumped.ok to be yes
    expect bumped.policy_epoch to be epoch0 + 1
    set t to bumped.table
    set gen_bump to SimFdTable.table_generation(t)
    expect SimFdTable.table_read(t, opened.fd, 1).reason to be "path_changed"
    expect SimFdTable.table_write(t, opened.fd, 1).reason to be "path_changed"
    expect SimFdTable.table_lseek(t, opened.fd, 0, SEEK_SET).reason to be "path_changed"
    expect SimFdTable.table_dup(t, opened.fd).reason to be "path_changed"
    expect SimFdTable.table_dup2(t, opened.fd, 3).reason to be "path_changed"
    expect SimFdTable.table_dup3(t, opened.fd, 4, O_CLOEXEC).reason to be "path_changed"
    set clo to SimFdTable.table_set_cloexec(t, opened.fd, yes)
    expect clo.ok to be yes
    expect clo.cloexec to be yes
    expect SimFdTable.table_set_status_flags(t, opened.fd, O_APPEND).reason to be "path_changed"
    expect SimFdTable.table_advance_read(t, opened.fd, 1).reason to be "path_changed"
    expect SimFdTable.table_generation(t) to be gen_bump
    expect SimFdTable.is_fd_table(t) to be yes

    set linked to SimFdTable.table_add_symlink(t, "/sandbox/link", "/sandbox/file")
    expect linked.ok to be yes
    set t to linked.table
    expect SimFdTable.table_write(t, opened.fd, 1).reason to be "path_changed"
    expect SimFdTable.table_dup(t, opened.fd).reason to be "path_changed"
    set mounted to SimFdTable.table_add_mount(t, "/sandbox/m", "/sandbox/file")
    expect mounted.ok to be yes
    set t to mounted.table
    expect SimFdTable.table_read(t, opened.fd, 1).reason to be "path_changed"
    expect SimFdTable.table_lseek(t, opened.fd, 0, SEEK_END).reason to be "path_changed"
    expect SimFdTable.is_fd_table(t) to be yes
    expect SimFdTable.table_sync_file(t, "/sandbox/link", 6).reason to be "symlink"
    set alias_sync to SimFdTable.table_sync_file(t, "/sandbox/m", 6)
    expect alias_sync.ok to be yes
    expect alias_sync.table.files[0].path to be "/sandbox/file"
    expect alias_sync.table.files[0].size to be 6
    expect alias_sync.table.ofds[opened.ofd_id].size to be 6
    expect SimFdTable.table_sync_file(alias_sync.table, "/sandbox/file", 8).ok to be yes

    set forged to t
    set raw to forged.ofds[opened.ofd_id]
    set raw.guard_root to "/"
    set forged.ofds to SimFdTable.list_set(forged.ofds, opened.ofd_id, raw)
    expect SimFdTable.is_fd_table(forged) to be no
    expect SimFdTable.table_sync_file(forged, "/sandbox/file", 8).reason to be "bad_table"
end

test "fd-table-dup: compatibility dup aliases isolate cloexec and reject full tables without mutation"
    import SimFdTable
    set t0 to SimFdTable.fdtable_new(3)
    set opened to SimFdTable.fd_alloc(t0, "/alias/0", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    expect opened.fd to be 0
    set sized to SimFdTable.table_sync_file(opened.table, "/alias/0", 8)
    expect sized.ok to be yes
    set t to sized.table
    set c1 to SimFdTable.fd_dup_cloexec(t, 0)
    expect c1.ok to be yes
    expect c1.fd to be 1
    expect c1.refs to be 2
    expect SimFdTable.fd_get_cloexec(c1.table, 1).cloexec to be yes
    expect SimFdTable.fd_get_cloexec(c1.table, 0).cloexec to be no
    set c2 to SimFdTable.fd_dupfd_cloexec(c1.table, 0, 2)
    expect c2.ok to be yes
    expect c2.fd to be 2
    expect c2.refs to be 3
    expect c2.table.slots[2].cloexec to be yes
    set gen0 to SimFdTable.table_generation(c2.table)

    set full_dup to SimFdTable.fd_dup(c2.table, 0)
    expect full_dup.ok to be no
    expect full_dup.reason to be "emfile"
    expect full_dup.errno to be EMFILE
    expect SimFdTable.table_generation(full_dup.table) to be gen0
    expect SimFdTable.table_refs(full_dup.table, 0) to be 3
    expect SimFdTable.table_open_count(full_dup.table) to be 3
    set full_min to SimFdTable.fd_dup_min(c2.table, 0, 0)
    expect full_min.ok to be no
    expect full_min.errno to be EMFILE
    set bad_min to SimFdTable.fd_dupfd(c2.table, 0, 3)
    expect bad_min.ok to be no
    expect bad_min.reason to be "bad_min_fd"
    expect bad_min.errno to be EINVAL
    set bad_clo_min to SimFdTable.fd_dupfd_cloexec(c2.table, 0, 99)
    expect bad_clo_min.ok to be no
    expect bad_clo_min.reason to be "bad_min_fd"
    set bad_flags to SimFdTable.fd_dup_min_flags(c2.table, 0, 0, 7)
    expect bad_flags.ok to be no
    expect bad_flags.reason to be "bad_flags"
    expect bad_flags.errno to be EINVAL
    expect SimFdTable.table_generation(bad_flags.table) to be gen0
    expect SimFdTable.table_open_count(bad_flags.table) to be 3

    set set_clo to SimFdTable.fd_set_cloexec(c2.table, 0, yes)
    expect set_clo.ok to be yes
    expect SimFdTable.fd_get_cloexec(set_clo.table, 0).cloexec to be yes
    set bad_set to SimFdTable.fd_set_cloexec(set_clo.table, 0, 1)
    expect bad_set.ok to be no
    expect bad_set.reason to be "bad_cloexec"
    expect bad_set.cloexec to be yes

    set w to SimFdTable.fd_write(bad_set.table, 0, 4)
    expect w.ok to be yes
    expect SimFdTable.fd_lseek(w.table, 1, 0, SEEK_CUR).offset to be 4
    set r to SimFdTable.fd_read(w.table, 2, 2)
    expect r.ok to be yes
    expect r.read to be 2
    expect SimFdTable.table_offset(r.table, 0) to be 6
    set s to SimFdTable.fd_set_offset(r.table, 2, 0)
    expect s.ok to be yes
    expect SimFdTable.table_offset(s.table, 1) to be 0
    set bad_s to SimFdTable.fd_set_offset(s.table, 2, 0 - 1)
    expect bad_s.ok to be no
    expect bad_s.reason to be "bad_offset"
    expect SimFdTable.fd_get(bad_s.table, 0).ok to be yes
    set bad_r to SimFdTable.fd_read(bad_s.table, 0, 0 - 1)
    expect bad_r.ok to be no
    expect bad_r.reason to be "bad_length"
    set bad_w to SimFdTable.fd_write(bad_r.table, 0, 0 - 1)
    expect bad_w.ok to be no
    expect bad_w.reason to be "bad_length"

    set cl1 to SimFdTable.fd_close(bad_w.table, 1)
    expect cl1.ok to be yes
    expect SimFdTable.table_refs(cl1.table, 0) to be 2
    set busy to SimFdTable.fd_ofd_release(cl1.table, opened.ofd_id)
    expect busy.ok to be no
    expect busy.reason to be "in_use"
    expect busy.errno to be EBADF
    set next_open to SimFdTable.fd_alloc(cl1.table, "/alias/1", O_RDWR + O_CREAT)
    expect next_open.ok to be yes
    expect next_open.fd to be 1
    set cl2 to SimFdTable.fd_close(next_open.table, 2)
    expect cl2.ok to be yes
    expect SimFdTable.table_refs(cl2.table, 0) to be 1
    set cl3 to SimFdTable.fd_close(cl2.table, 0)
    expect cl3.ok to be yes
    expect SimFdTable.table_ofd_count(cl3.table) to be 1
    set released to SimFdTable.fd_ofd_release(cl3.table, opened.ofd_id)
    expect released.ok to be no
    expect released.reason to be "closed"
    expect released.errno to be EBADF
    expect released.ofd.open to be no
    expect released.ofd.refs to be 0
    expect released.table.ofds[opened.ofd_id].open to be no
    expect SimFdTable.table_ofd_count(released.table) to be 1
end

test "fd-table-dup: dup3 same-descriptor EINVAL precedes revoked guard and preserves state"
    import SimFdTable
    set t0 to SimFdTable.table_new(6)
    set opened to SimFdTable.table_open_sized(t0, "/sandbox/held", O_RDWR + O_CREAT, 8)
    expect opened.ok to be yes
    set t to opened.table
    set dupped to SimFdTable.table_dup(t, opened.fd)
    set t to dupped.table
    set narrowed to SimFdTable.table_set_root(t, "/sandbox")
    expect narrowed.ok to be yes
    set t to narrowed.table
    expect SimFdTable.table_read(t, 1, 1).reason to be "path_changed"
    expect SimFdTable.table_get(t, 0).reason to be "ok"

    set same_dup3 to SimFdTable.table_dup3(t, 1, 1, O_CLOEXEC)
    expect same_dup3.ok to be no
    expect same_dup3.reason to be "same_fd"
    expect same_dup3.errno to be EINVAL
    expect same_dup3.fd to be -1
    expect same_dup3.ofd_id to be -1
    expect same_dup3.table.slots[1].cloexec to be no
    expect SimFdTable.table_generation(same_dup3.table) to be SimFdTable.table_generation(t)
    expect SimFdTable.table_refs(same_dup3.table, 1) to be 2

    set same_dup2 to SimFdTable.table_dup2(t, 1, 1)
    expect same_dup2.ok to be no
    expect same_dup2.reason to be "path_changed"
    expect same_dup2.errno to be EACCES
    expect same_dup2.fd to be -1
    expect same_dup2.table.slots[1].cloexec to be no
    expect SimFdTable.table_refs(same_dup2.table, 1) to be 2

    set guarded_dup3 to SimFdTable.table_dup3(t, 1, 2, O_CLOEXEC)
    expect guarded_dup3.ok to be no
    expect guarded_dup3.reason to be "path_changed"
    expect guarded_dup3.errno to be EACCES
    expect guarded_dup3.table.slots[2] to be nothing
    set guarded_min to SimFdTable.table_dup_min(t, 1, 2)
    expect guarded_min.ok to be no
    expect guarded_min.reason to be "path_changed"
    set c1 to SimFdTable.table_close(t, 1)
    expect c1.ok to be yes
    expect c1.refs to be 1
    expect SimFdTable.table_ofd_count(c1.table) to be 1
    expect SimFdTable.table_refs(c1.table, 0) to be 1
    expect c1.table.close_count to be 1
    set c0 to SimFdTable.table_close(c1.table, 0)
    expect c0.refs to be 0
    expect SimFdTable.table_ofd_count(c0.table) to be 0
end

test "fd-table-dup: invalid flag failures on dup3 and dup_min_flags return detached tables"
    import SimFdTable
    set t0 to SimFdTable.table_new(4)
    set opened to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    set t to opened.table
    set gen0 to SimFdTable.table_generation(t)
    set raw to t

    set bad_min to SimFdTable.table_dup_min_flags(t, opened.fd, 1, 7)
    expect bad_min.ok to be no
    expect bad_min.reason to be "bad_flags"
    expect bad_min.errno to be EINVAL
    expect bad_min.cloexec to be no
    expect SimFdTable.is_fd_table(bad_min.table) to be yes
    set bad_min_table to bad_min.table
    set bad_min_table.generation to MAX_BYTES - 1
    expect t.generation to be gen0
    expect raw.generation to be gen0
    expect t.slots[1] to be nothing

    set bad_dup3 to SimFdTable.table_dup3(t, opened.fd, 2, 7)
    expect bad_dup3.ok to be no
    expect bad_dup3.reason to be "bad_flags"
    expect bad_dup3.errno to be EINVAL
    expect bad_dup3.cloexec to be no
    expect SimFdTable.is_fd_table(bad_dup3.table) to be yes
    set bad_dup3_table to bad_dup3.table
    set bad_dup3_table.generation to MAX_BYTES - 1
    expect t.generation to be gen0
    expect raw.generation to be gen0
    expect t.slots[2] to be nothing

    set bad_alias to SimFdTable.fd_dup_min_flags(t, opened.fd, 1, "O_CLOEXEC")
    expect bad_alias.ok to be no
    expect bad_alias.reason to be "bad_flags"
    set bad_alias_table to bad_alias.table
    set bad_alias_table.generation to MAX_BYTES - 1
    expect t.generation to be gen0

    set ok_min to SimFdTable.table_dup_min_flags(t, opened.fd, 1, O_CLOEXEC)
    expect ok_min.ok to be yes
    expect ok_min.cloexec to be yes
    expect t.slots[1] to be nothing
    expect SimFdTable.table_refs(ok_min.table, 0) to be 2
end

test "fd-table-dup: sweep_cloexec and sync_file preserve shared descriptions across mount aliases"
    import SimFdTable
    set t0 to SimFdTable.table_add_mount(SimFdTable.table_new(8), "/alias", "/real")
    expect t0.ok to be yes
    set opened to SimFdTable.table_open(t0.table, "/alias/f", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    expect opened.entry.path to be "/real/f"
    set t to opened.table
    set c1 to SimFdTable.table_dup3(t, opened.fd, 1, O_CLOEXEC)
    expect c1.ok to be yes
    set c2 to SimFdTable.table_dup(c1.table, opened.fd)
    expect c2.ok to be yes
    set c3 to SimFdTable.table_dup_min_flags(c2.table, opened.fd, 4, O_CLOEXEC)
    expect c3.ok to be yes
    expect SimFdTable.table_refs(c3.table, opened.fd) to be 4
    expect SimFdTable.table_open_count(c3.table) to be 4
    expect SimFdTable.table_ofd_count(c3.table) to be 1

    set w to SimFdTable.table_write(c3.table, 1, 5)
    expect w.ok to be yes
    expect w.offset to be 5
    expect SimFdTable.table_offset(w.table, 2) to be 5
    set synced to SimFdTable.table_sync_file(w.table, "/alias/f", 9)
    expect synced.ok to be yes
    expect length(synced.table.files) to be 1
    expect synced.table.files[0].path to be "/real/f"
    expect synced.table.files[0].size to be 9
    expect synced.table.ofds[opened.ofd_id].size to be 9
    set r to SimFdTable.table_read(synced.table, 2, 9)
    expect r.ok to be yes
    expect r.read to be 4
    expect r.offset to be 9

    set gen_before to SimFdTable.table_generation(r.table)
    set swept to SimFdTable.table_sweep_cloexec(r.table)
    expect swept.ok to be yes
    expect swept.closed to be 2
    expect swept.table.slots[1] to be nothing
    expect swept.table.slots[4] to be nothing
    expect swept.table.slots[0].ofd to be opened.ofd_id
    expect swept.table.slots[2].ofd to be opened.ofd_id
    expect SimFdTable.table_refs(swept.table, 0) to be 2
    expect SimFdTable.table_open_count(swept.table) to be 2
    expect SimFdTable.table_ofd_count(swept.table) to be 1
    expect SimFdTable.table_generation(swept.table) to be gen_before + 2
    expect SimFdTable.is_fd_table(swept.table) to be yes
    expect SimFdTable.table_offset(swept.table, 0) to be 9

    set again to SimFdTable.table_sweep_cloexec(swept.table)
    expect again.ok to be yes
    expect again.closed to be 0
    expect SimFdTable.table_generation(again.table) to be SimFdTable.table_generation(swept.table)
    set c0 to SimFdTable.table_close(again.table, 0)
    set c2close to SimFdTable.table_close(c0.table, 2)
    expect c2close.refs to be 0
    expect SimFdTable.table_ofd_count(c2close.table) to be 0
    expect length(c2close.table.files) to be 1
    set post_sync to SimFdTable.table_sync_file(c2close.table, "/alias/f", 3)
    expect post_sync.ok to be yes
    expect post_sync.table.files[0].path to be "/real/f"
    expect post_sync.table.files[0].size to be 3
end

test "fd-table-dup: root narrowing and policy bumps invalidate symlink and mount aliases atomically"
    import SimFdTable
    set t0 to SimFdTable.table_new(8)
    set linked to SimFdTable.table_add_symlink(t0, "/sandbox/link", "/sandbox/file")
    expect linked.ok to be yes
    set mounted to SimFdTable.table_add_mount(linked.table, "/sandbox/mnt", "/sandbox/real")
    expect mounted.ok to be yes
    set opened to SimFdTable.table_open(mounted.table, "/sandbox/file", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    set dupped to SimFdTable.table_dup(opened.table, opened.fd)
    set t to dupped.table
    expect SimFdTable.table_refs(t, opened.fd) to be 2

    set link_policy to SimFdTable.path_policy_check(t, "/sandbox/link")
    expect link_policy.ok to be no
    expect link_policy.reason to be "symlink"
    expect link_policy.errno to be ELOOP
    set mnt_policy to SimFdTable.path_policy_check(t, "/sandbox/mnt/x")
    expect mnt_policy.ok to be yes
    expect mnt_policy.path to be "/sandbox/real/x"

    set narrowed to SimFdTable.table_set_root(t, "/sandbox")
    expect narrowed.ok to be yes
    expect narrowed.table.root to be "/sandbox"
    expect narrowed.table.policy_epoch to be t.policy_epoch + 1
    expect SimFdTable.table_read(narrowed.table, 0, 1).reason to be "path_changed"
    expect SimFdTable.table_dup(narrowed.table, 1).reason to be "path_changed"
    expect SimFdTable.table_write(narrowed.table, 1, 1).reason to be "path_changed"
    expect SimFdTable.table_refs(narrowed.table, 0) to be 2
    expect SimFdTable.table_open_count(narrowed.table) to be 2
    expect SimFdTable.table_ofd_count(narrowed.table) to be 1

    set bad_link to SimFdTable.table_add_symlink(narrowed.table, "/sandbox/escape", "/outside")
    expect bad_link.ok to be no
    expect bad_link.reason to be "symlink_escape"
    expect bad_link.errno to be EACCES
    set bad_mnt to SimFdTable.table_add_mount(narrowed.table, "/sandbox/escape", "/outside")
    expect bad_mnt.ok to be no
    expect bad_mnt.reason to be "mount_escape"
    expect bad_mnt.errno to be EACCES
    expect SimFdTable.table_generation(bad_mnt.table) to be SimFdTable.table_generation(narrowed.table)

    set bumped to SimFdTable.table_policy_bump(narrowed.table)
    expect bumped.ok to be yes
    expect bumped.policy_epoch to be narrowed.table.policy_epoch + 1
    expect SimFdTable.table_get(bumped.table, 0).reason to be "ok"
    set forged to bumped.table
    set raw to forged.symlinks[0]
    set raw.target to "/outside"
    set forged.symlinks to SimFdTable.list_set(forged.symlinks, 0, raw)
    expect SimFdTable.is_fd_table(forged) to be no
    expect SimFdTable.path_policy_check(forged, "/sandbox/link").reason to be "bad_table"
    expect SimFdTable.table_policy_bump(forged).reason to be "bad_table"
    expect SimFdTable.table_dup(forged, 0).reason to be "bad_table"
    expect SimFdTable.table_sync_file(forged, "/sandbox/file", 4).reason to be "bad_table"
end

test "fd-table-dup: fd_dup2 and fd_dup3 replacement aliases preserve shared descriptions and reject invalid targets"
    import SimFdTable
    set t0 to SimFdTable.fdt_new(4)
    expect t0.limit to be 4
    set opened to SimFdTable.fd_open(t0, "/dup2/a", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    set sized to SimFdTable.table_sync_file(opened.table, "/dup2/a", 6)
    expect sized.ok to be yes
    set other to SimFdTable.fd_open(sized.table, "/dup2/b", O_RDWR + O_CREAT)
    expect other.ok to be yes
    set t to other.table
    set gen0 to SimFdTable.table_generation(t)

    set same2 to SimFdTable.fd_dup2(t, 0, 0)
    expect same2.ok to be yes
    expect same2.reason to be "same_fd"
    expect same2.replaced to be no
    expect same2.refs to be 1
    expect SimFdTable.table_generation(same2.table) to be gen0
    expect same2.table.slots[0].cloexec to be no

    set bad_target to SimFdTable.fd_dup2(t, 0, 99)
    expect bad_target.ok to be no
    expect bad_target.reason to be "bad_fd"
    expect bad_target.errno to be EBADF
    expect SimFdTable.table_generation(bad_target.table) to be gen0
    expect SimFdTable.table_refs(bad_target.table, 0) to be 1
    expect SimFdTable.table_refs(bad_target.table, 1) to be 1

    set bad_same3 to SimFdTable.fd_dup3(t, 0, 0, 0)
    expect bad_same3.ok to be no
    expect bad_same3.reason to be "same_fd"
    expect bad_same3.errno to be EINVAL
    expect SimFdTable.table_generation(bad_same3.table) to be gen0

    set dupped to SimFdTable.fd_dup2(t, 0, 1)
    expect dupped.ok to be yes
    expect dupped.replaced to be yes
    expect dupped.refs to be 2
    expect dupped.table.slots[1].ofd to be opened.ofd_id
    expect dupped.table.slots[1].cloexec to be no
    expect dupped.table.ofds[other.ofd_id].open to be no
    expect dupped.table.ofds[other.ofd_id].refs to be 0
    expect SimFdTable.table_open_count(dupped.table) to be 2
    expect SimFdTable.table_ofd_count(dupped.table) to be 1
    expect SimFdTable.table_refs(dupped.table, 0) to be 2
    expect SimFdTable.table_refs(dupped.table, 1) to be 2
    set shared to SimFdTable.fd_dup3(dupped.table, 0, 2, O_CLOEXEC)
    expect shared.ok to be yes
    expect shared.cloexec to be yes
    expect shared.table.slots[2].cloexec to be yes
    expect SimFdTable.table_refs(shared.table, 1) to be 3
    expect SimFdTable.table_ofd_count(shared.table) to be 1
    set w to SimFdTable.fd_write(shared.table, 2, 5)
    expect w.ok to be yes
    expect SimFdTable.table_offset(w.table, 0) to be 5
    set r to SimFdTable.fd_read(w.table, 1, 2)
    expect r.ok to be yes
    expect r.read to be 1
    expect SimFdTable.table_offset(r.table, 0) to be 6
    set s to SimFdTable.fd_lseek(r.table, 1, 2, SEEK_SET)
    expect s.ok to be yes
    expect s.offset to be 2
    expect SimFdTable.table_offset(s.table, 2) to be 2
    set bad_whence to SimFdTable.fd_lseek(s.table, 1, 0, 9)
    expect bad_whence.ok to be no
    expect bad_whence.reason to be "bad_whence"
    expect bad_whence.errno to be EINVAL
    expect SimFdTable.fd_get(bad_whence.table, 99).reason to be "bad_fd"
    expect SimFdTable.fd_set_cloexec(bad_whence.table, 99, yes).reason to be "bad_fd"
    expect SimFdTable.fd_read(bad_whence.table, 99, 1).reason to be "bad_fd"
    set bad_open to SimFdTable.fd_open(bad_whence.table, "", O_RDWR)
    expect bad_open.ok to be no
    expect bad_open.reason to be "bad_path"
    expect bad_open.errno to be EINVAL
end

test "fd-table-dup: adversarial path traversal backslash control and malformed UTF-8"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set bads to [
        "/a/../../b",
        "/a/..//b",
        "//..",
        "/..//",
        "/a/./../b",
        "/a\\b",
        "/a\\..\\b",
        bytes_text([47, 97, 92, 98]),
        bytes_text([47, 97, 0, 98]),
        bytes_text([47, 97, 9, 98]),
        bytes_text([47, 97, 10, 98]),
        bytes_text([47, 97, 13, 98]),
        bytes_text([47, 97, 127, 98]),
        bytes_text([47, 195, 169, 0, 98])
    ]
    for each bad in bads
        expect SimFdTable.path_valid(bad) to be no
        set res to SimFdTable.table_open(t, bad, O_RDONLY + O_CREAT)
        expect res.ok to be no
        expect res.reason to be "bad_path"
        expect res.errno to be EINVAL
        expect SimFdTable.table_open_count(res.table) to be 0
        expect length(res.table.files) to be 0
        expect length(res.table.ofds) to be 0
    end
    set raw_bads to [
        [47, 97, 195],
        [47, 97, 226, 130],
        [47, 97, 128],
        [47, 97, 192, 175],
        [47, 97, 192, 128],
        [47, 97, 224, 128, 128],
        [47, 97, 237, 160, 128],
        [47, 97, 237, 191, 191],
        [47, 97, 244, 144, 128, 128],
        [47, 97, 245, 128, 128, 128],
        [47, 97, 248, 136, 128, 128, 128],
        [47, 97, 300, 98]
    ]
    for each raw in raw_bads
        expect SimFdTable.path_is_nfc(raw) to be no
        expect SimFdTable.path_has_forbidden_unicode(raw) to be yes
        expect SimFdTable.utf8_next(raw, 2).cp to be 0 - 1
    end
    expect SimFdTable.path_has_backslash([47, 97, 92, 98]) to be yes
    expect SimFdTable.path_has_backslash([47, 97, 98]) to be no
    expect SimFdTable.path_has_backslash("bad") to be yes
    expect SimFdTable.path_has_backslash(nothing) to be yes
    expect SimFdTable.path_has_backslash([47, 97, nothing]) to be yes
    expect SimFdTable.path_has_backslash([47, 97, 256]) to be yes
    expect SimFdTable.path_has_backslash([47, 97, 0 - 1]) to be yes
    set huge_backslash to []
    set hi to 0
    while hi < MAX_PATH + 1
        set huge_backslash to push(huge_backslash, 97)
        set hi to hi + 1
    end
    expect SimFdTable.path_has_backslash(huge_backslash) to be yes
    set emoji_path to bytes_text([47, 240, 159, 152, 128])
    expect SimFdTable.path_valid(emoji_path) to be yes
    set emoji to SimFdTable.table_open(t, emoji_path, O_RDONLY + O_CREAT)
    expect emoji.ok to be yes
    expect SimFdTable.table_open_count(emoji.table) to be 1
end

test "fd-table-dup: MAX_PATH enforces exact byte and codepoint boundaries"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set p255 to "/"
    set i to 0
    while i < 254
        set p255 to p255 + "a"
        set i to i + 1
    end
    set p256 to p255 + "a"
    set p257 to p256 + "a"
    expect length(p255) to be 255
    expect length(p256) to be 256
    expect length(p257) to be 257
    expect SimFdTable.path_valid(p255) to be yes
    expect SimFdTable.path_valid(p256) to be yes
    expect SimFdTable.path_valid(p257) to be no
    set o255 to SimFdTable.table_open(t, p255, O_RDONLY + O_CREAT)
    expect o255.ok to be yes
    set o256 to SimFdTable.table_open(o255.table, p256, O_RDONLY + O_CREAT)
    expect o256.ok to be yes
    set o257 to SimFdTable.table_open(o256.table, p257, O_RDONLY + O_CREAT)
    expect o257.ok to be no
    expect o257.reason to be "bad_path"
    expect o257.errno to be EINVAL
    expect length(o257.table.files) to be 2
    expect SimFdTable.table_open_count(o257.table) to be 2

    set m255 to "/"
    set i to 0
    while i < 127
        set m255 to m255 + "é"
        set i to i + 1
    end
    expect SimFdTable.path_valid(m255) to be yes
    set m256 to "/a"
    set i to 0
    while i < 127
        set m256 to m256 + "é"
        set i to i + 1
    end
    expect SimFdTable.path_valid(m256) to be yes
    set m257 to "/"
    set i to 0
    while i < 128
        set m257 to m257 + "é"
        set i to i + 1
    end
    expect SimFdTable.path_valid(m257) to be no
    set bytes255 to SimFdTable.table_open(o257.table, m255, O_RDONLY + O_CREAT)
    expect bytes255.ok to be yes
    set bytes256 to SimFdTable.table_open(bytes255.table, m256, O_RDONLY + O_CREAT)
    expect bytes256.ok to be yes
    set bytes257 to SimFdTable.table_open(bytes256.table, m257, O_RDONLY + O_CREAT)
    expect bytes257.ok to be no
    expect bytes257.reason to be "bad_path"
    expect bytes257.errno to be EINVAL

    set long_bytes to []
    set i to 0
    while i < 257
        set long_bytes to push(long_bytes, 47)
        set i to i + 1
    end
    expect SimFdTable.path_is_nfc(long_bytes) to be no
    expect SimFdTable.path_bytes_have_control(long_bytes) to be yes
    expect SimFdTable.path_bytes_have_control([47, 97]) to be no
    expect SimFdTable.path_bytes_have_control([47, 97, 256]) to be yes
end

test "fd-table-dup: root prefix security rejects escapes symlink cycles mount loops and prefix confusion"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set setroot to SimFdTable.table_set_root(t, "/root")
    expect setroot.ok to be yes
    set t to setroot.table
    set out2 to SimFdTable.table_open(t, "/root2/x", O_RDWR + O_CREAT)
    expect out2.ok to be no
    expect out2.reason to be "outside_root"
    expect out2.errno to be EACCES
    expect length(out2.table.files) to be 0
    set exact to SimFdTable.table_open(t, "/root", O_RDWR + O_CREAT)
    expect exact.ok to be yes
    set child to SimFdTable.table_open(exact.table, "/root/child", O_RDWR + O_CREAT)
    expect child.ok to be yes
    set escape to SimFdTable.table_open(child.table, "/root/../root/child", O_RDWR + O_CREAT)
    expect escape.ok to be no
    expect escape.reason to be "bad_path"
    expect escape.errno to be EINVAL
    set rootout to SimFdTable.table_set_root(child.table, "/root2")
    expect rootout.ok to be no
    expect rootout.reason to be "outside_root"
    expect rootout.errno to be EACCES
    expect rootout.table.root to be "/root"
    set narrow to SimFdTable.table_set_root(child.table, "/root/sub")
    expect narrow.ok to be no
    expect narrow.reason to be "root_escape"
    expect narrow.errno to be EACCES
    expect narrow.table.root to be "/root"
    set badset to SimFdTable.table_set_root(child.table, "/root/../etc")
    expect badset.ok to be no
    expect badset.reason to be "bad_path"
    expect badset.errno to be EINVAL

    set s to SimFdTable.table_new(8)
    set jr to SimFdTable.table_set_root(s, "/jail")
    expect jr.ok to be yes
    set s to jr.table
    set l1 to SimFdTable.table_add_symlink(s, "/jail/a", "/jail/b")
    expect l1.ok to be yes
    set s to l1.table
    set l2 to SimFdTable.table_add_symlink(s, "/jail/b", "/jail/c")
    expect l2.ok to be yes
    set s to l2.table
    set l3 to SimFdTable.table_add_symlink(s, "/jail/self", "/jail/self")
    expect l3.ok to be yes
    set s to l3.table
    set l4 to SimFdTable.table_add_symlink(s, "/jail/x", "/jail/y")
    expect l4.ok to be yes
    set s to l4.table
    set l5 to SimFdTable.table_add_symlink(s, "/jail/y", "/jail/x")
    expect l5.ok to be yes
    set s to l5.table
    set gen_before to SimFdTable.table_generation(s)
    set ep_before to s.policy_epoch
    set op_a to SimFdTable.table_open(s, "/jail/a/child", O_RDONLY + O_CREAT)
    expect op_a.ok to be no
    expect op_a.reason to be "symlink"
    expect op_a.errno to be ELOOP
    expect op_a.table.fault_next to be ""
    set op_self to SimFdTable.table_open(s, "/jail/self", O_RDONLY + O_CREAT)
    expect op_self.ok to be no
    expect op_self.reason to be "symlink"
    expect op_self.errno to be ELOOP
    set op_loop to SimFdTable.table_open(s, "/jail/x/child", O_RDONLY + O_CREAT)
    expect op_loop.ok to be no
    expect op_loop.reason to be "symlink"
    expect op_loop.errno to be ELOOP
    expect SimFdTable.table_open_count(op_loop.table) to be 0
    expect length(op_loop.table.ofds) to be 0
    expect length(op_loop.table.files) to be 0
    expect SimFdTable.table_generation(op_loop.table) to be gen_before
    set prefix_ok to SimFdTable.table_open(s, "/jail/ab/child", O_RDONLY + O_CREAT)
    expect prefix_ok.ok to be yes
    set esc_link to SimFdTable.table_add_symlink(prefix_ok.table, "/jail/esc", "/jail2/t")
    expect esc_link.ok to be no
    expect esc_link.reason to be "symlink_escape"
    expect esc_link.errno to be EACCES
    expect esc_link.table.policy_epoch to be ep_before
    expect length(esc_link.table.symlinks) to be 5
    set out_link to SimFdTable.table_add_symlink(prefix_ok.table, "/jail2/l", "/jail/t")
    expect out_link.ok to be no
    expect out_link.reason to be "outside_root"
    expect out_link.errno to be EACCES
    set bs_path to bytes_text([47, 106, 97, 105, 108, 92, 108])
    set bs_link to SimFdTable.table_add_symlink(prefix_ok.table, bs_path, "/jail/t")
    expect bs_link.ok to be no
    expect bs_link.reason to be "bad_path"
    expect bs_link.errno to be EINVAL
    set bs_target to bytes_text([47, 106, 97, 105, 108, 92, 116])
    set bs_tlink to SimFdTable.table_add_symlink(prefix_ok.table, "/jail/bl", bs_target)
    expect bs_tlink.ok to be no
    expect bs_tlink.reason to be "bad_path"
    expect bs_tlink.errno to be EINVAL
    expect SimFdTable.table_add_symlink(prefix_ok.table, "/", "/jail/t").ok to be no
    expect SimFdTable.table_add_symlink(prefix_ok.table, "/jail/root-target", "/jail").ok to be yes

    set m to SimFdTable.table_new(8)
    set mr to SimFdTable.table_set_root(m, "/jail")
    set m to mr.table
    set m1 to SimFdTable.table_add_mount(m, "/jail/m1", "/jail/m2")
    expect m1.ok to be yes
    set m to m1.table
    set m2 to SimFdTable.table_add_mount(m, "/jail/m2", "/jail/m1")
    expect m2.ok to be yes
    set m to m2.table
    set mgen to SimFdTable.table_generation(m)
    set loopchk to SimFdTable.path_policy_check(m, "/jail/m1/x")
    expect loopchk.ok to be no
    expect loopchk.reason to be "mount_loop"
    expect loopchk.errno to be ELOOP
    set openloop to SimFdTable.table_open(m, "/jail/m1/x", O_RDONLY + O_CREAT)
    expect openloop.ok to be no
    expect openloop.reason to be "mount_loop"
    expect openloop.errno to be ELOOP
    expect openloop.table.fault_next to be ""
    expect SimFdTable.table_open_count(openloop.table) to be 0
    expect length(openloop.table.files) to be 0
    expect SimFdTable.table_generation(openloop.table) to be mgen
    set selfm to SimFdTable.table_add_mount(openloop.table, "/jail/selfm", "/jail/selfm")
    expect selfm.ok to be yes
    set selfchk to SimFdTable.path_policy_check(selfm.table, "/jail/selfm/x")
    expect selfchk.ok to be yes
    expect selfchk.path to be "/jail/selfm/x"
    set realm to SimFdTable.table_add_mount(selfm.table, "/jail/real", "/jail/store")
    expect realm.ok to be yes
    set m to realm.table
    set rawfile to SimFdTable.table_open(m, "/jail/realfile", O_RDWR + O_CREAT)
    expect rawfile.ok to be yes
    expect rawfile.entry.path to be "/jail/realfile"
    set mapped to SimFdTable.table_open(rawfile.table, "/jail/real/data", O_RDWR + O_CREAT)
    expect mapped.ok to be yes
    expect mapped.entry.path to be "/jail/store/data"
    expect mapped.table.ofds[mapped.ofd_id].path to be "/jail/store/data"
    set mappedgen to SimFdTable.table_generation(mapped.table)
    set badmnt to SimFdTable.table_add_mount(mapped.table, "/jail/m3", "/jail2/t")
    expect badmnt.ok to be no
    expect badmnt.reason to be "mount_escape"
    expect badmnt.errno to be EACCES
    expect length(badmnt.table.mounts) to be length(mapped.table.mounts)
    expect SimFdTable.table_generation(badmnt.table) to be mappedgen
    set outmnt to SimFdTable.table_add_mount(mapped.table, "/jail2/m", "/jail/t")
    expect outmnt.ok to be no
    expect outmnt.reason to be "outside_root"
    expect outmnt.errno to be EACCES
    set bsmnt to SimFdTable.table_add_mount(mapped.table, bytes_text([47, 106, 97, 105, 108, 92, 109]), "/jail/t")
    expect bsmnt.ok to be no
    expect bsmnt.reason to be "bad_path"
    expect bsmnt.errno to be EINVAL
    set dotmnt to SimFdTable.table_add_mount(mapped.table, "/jail/m4", "/jail/../etc")
    expect dotmnt.ok to be no
    expect dotmnt.reason to be "bad_path"
    expect dotmnt.errno to be EINVAL
    expect SimFdTable.table_add_mount(mapped.table, "/", "/jail/t").ok to be no
end

test "fd-table-dup: every audit counter accepts MAX_BYTES boundary and rejects overflow atomically"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set t.dup_count to MAX_BYTES - 1
    set d1 to SimFdTable.table_dup(t, a.fd)
    expect d1.ok to be yes
    expect d1.table.dup_count to be MAX_BYTES
    set gen1 to SimFdTable.table_generation(d1.table)
    set d2 to SimFdTable.table_dup(d1.table, a.fd)
    expect d2.ok to be no
    expect d2.reason to be "counter_overflow"
    expect d2.errno to be EINVAL
    expect d2.table.dup_count to be MAX_BYTES
    expect d2.table.slots[2] to be nothing
    expect SimFdTable.table_refs(d2.table, a.fd) to be 2
    expect SimFdTable.table_generation(d2.table) to be gen1

    set t2 to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/a", O_RDWR + O_CREAT, 4)
    set t2 to t2.table
    set t2.dup2_count to MAX_BYTES - 1
    set dd2 to SimFdTable.table_dup2(t2, 0, 2)
    expect dd2.ok to be yes
    expect dd2.table.dup2_count to be MAX_BYTES
    set gen2 to SimFdTable.table_generation(dd2.table)
    set dd2x to SimFdTable.table_dup2(dd2.table, 0, 3)
    expect dd2x.ok to be no
    expect dd2x.reason to be "counter_overflow"
    expect dd2x.table.slots[3] to be nothing
    expect SimFdTable.table_refs(dd2x.table, 0) to be 2
    expect SimFdTable.table_generation(dd2x.table) to be gen2

    set t3 to SimFdTable.table_open(SimFdTable.table_new(8), "/a", O_RDWR + O_CREAT)
    set t3 to t3.table
    set t3.dup3_count to MAX_BYTES - 1
    set dd3 to SimFdTable.table_dup3(t3, 0, 2, O_CLOEXEC)
    expect dd3.ok to be yes
    expect dd3.table.dup3_count to be MAX_BYTES
    set gen3 to SimFdTable.table_generation(dd3.table)
    set dd3x to SimFdTable.table_dup3(dd3.table, 0, 3, O_CLOEXEC)
    expect dd3x.ok to be no
    expect dd3x.reason to be "counter_overflow"
    expect dd3x.table.slots[3] to be nothing
    expect dd3x.table.dup3_count to be MAX_BYTES
    expect SimFdTable.table_refs(dd3x.table, 0) to be 2
    expect SimFdTable.table_generation(dd3x.table) to be gen3

    set c0 to SimFdTable.table_new(8)
    set ca to SimFdTable.table_open(c0, "/a", O_RDWR + O_CREAT)
    set cb to SimFdTable.table_open(ca.table, "/b", O_RDWR + O_CREAT)
    set ct to cb.table
    set ct.close_count to MAX_BYTES - 1
    set c1 to SimFdTable.table_close(ct, ca.fd)
    expect c1.ok to be yes
    expect c1.table.close_count to be MAX_BYTES
    set cgen to SimFdTable.table_generation(c1.table)
    set c2 to SimFdTable.table_close(c1.table, cb.fd)
    expect c2.ok to be no
    expect c2.reason to be "counter_overflow"
    expect c2.table.close_count to be MAX_BYTES
    expect c2.table.slots[cb.fd] is not nothing to be yes
    expect SimFdTable.table_open_count(c2.table) to be 1
    expect SimFdTable.table_refs(c2.table, cb.fd) to be 1
    expect SimFdTable.table_generation(c2.table) to be cgen

    set r0 to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/r", O_RDWR + O_CREAT, 8)
    set rt to r0.table
    set rt.read_bytes to MAX_BYTES - 1
    set r1 to SimFdTable.table_read(rt, 0, 1)
    expect r1.ok to be yes
    expect r1.read to be 1
    expect r1.table.read_bytes to be MAX_BYTES
    expect r1.table.ofds[0].reads to be 1
    expect SimFdTable.table_offset(r1.table, 0) to be 1
    set rgen to SimFdTable.table_generation(r1.table)
    set r2 to SimFdTable.table_read(r1.table, 0, 1)
    expect r2.ok to be no
    expect r2.reason to be "counter_overflow"
    expect r2.table.read_bytes to be MAX_BYTES
    expect r2.table.ofds[0].reads to be 1
    expect SimFdTable.table_offset(r2.table, 0) to be 1
    expect SimFdTable.table_generation(r2.table) to be rgen

    set w0 to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/w", O_RDWR + O_CREAT, 4)
    set wt to w0.table
    set wt.write_bytes to MAX_BYTES - 1
    set w1 to SimFdTable.table_write(wt, 0, 1)
    expect w1.ok to be yes
    expect w1.table.write_bytes to be MAX_BYTES
    expect w1.table.ofds[0].writes to be 1
    expect SimFdTable.table_offset(w1.table, 0) to be 1
    expect w1.table.files[0].size to be 4
    set wgen to SimFdTable.table_generation(w1.table)
    set w2 to SimFdTable.table_write(w1.table, 0, 1)
    expect w2.ok to be no
    expect w2.reason to be "counter_overflow"
    expect w2.table.write_bytes to be MAX_BYTES
    expect w2.table.ofds[0].writes to be 1
    expect SimFdTable.table_offset(w2.table, 0) to be 1
    expect w2.table.files[0].size to be 4
    expect SimFdTable.table_generation(w2.table) to be wgen

    set ro0 to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/ro", O_RDWR + O_CREAT, 4)
    set rot to ro0.table
    set ro_raw to SimFdTable.ofd_view(rot.ofds[0])
    set ro_raw.reads to MAX_BYTES - 1
    set rot.ofds to SimFdTable.list_set(rot.ofds, 0, ro_raw)
    set ro1 to SimFdTable.table_read(rot, 0, 0)
    expect ro1.ok to be yes
    expect ro1.table.ofds[0].reads to be MAX_BYTES
    expect ro1.table.read_bytes to be 0
    set rogen to SimFdTable.table_generation(ro1.table)
    set ro2 to SimFdTable.table_read(ro1.table, 0, 0)
    expect ro2.ok to be no
    expect ro2.reason to be "counter_overflow"
    expect ro2.table.ofds[0].reads to be MAX_BYTES
    expect SimFdTable.table_offset(ro2.table, 0) to be 0
    expect SimFdTable.table_generation(ro2.table) to be rogen

    set wo0 to SimFdTable.table_open(SimFdTable.table_new(8), "/wo", O_RDWR + O_CREAT)
    set wot to wo0.table
    set wo_raw to SimFdTable.ofd_view(wot.ofds[0])
    set wo_raw.writes to MAX_BYTES - 1
    set wot.ofds to SimFdTable.list_set(wot.ofds, 0, wo_raw)
    set wo1 to SimFdTable.table_write(wot, 0, 0)
    expect wo1.ok to be yes
    expect wo1.table.ofds[0].writes to be MAX_BYTES
    expect wo1.table.write_bytes to be 0
    set wogen to SimFdTable.table_generation(wo1.table)
    set wo2 to SimFdTable.table_write(wo1.table, 0, 0)
    expect wo2.ok to be no
    expect wo2.reason to be "counter_overflow"
    expect wo2.table.ofds[0].writes to be MAX_BYTES
    expect SimFdTable.table_offset(wo2.table, 0) to be 0
    expect SimFdTable.table_generation(wo2.table) to be wogen

    set se0 to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/se", O_RDWR + O_CREAT, 8)
    set stbl to se0.table
    set se_raw to SimFdTable.ofd_view(stbl.ofds[0])
    set se_raw.seeks to MAX_BYTES - 1
    set stbl.ofds to SimFdTable.list_set(stbl.ofds, 0, se_raw)
    set se1 to SimFdTable.table_lseek(stbl, 0, 1, SEEK_SET)
    expect se1.ok to be yes
    expect se1.table.ofds[0].seeks to be MAX_BYTES
    expect SimFdTable.table_offset(se1.table, 0) to be 1
    set sogen to SimFdTable.table_generation(se1.table)
    set se2 to SimFdTable.table_lseek(se1.table, 0, 2, SEEK_SET)
    expect se2.ok to be no
    expect se2.reason to be "counter_overflow"
    expect se2.table.ofds[0].seeks to be MAX_BYTES
    expect SimFdTable.table_offset(se2.table, 0) to be 1
    expect SimFdTable.table_generation(se2.table) to be sogen
    set se3 to SimFdTable.table_set_offset(se1.table, 0, 3)
    expect se3.ok to be no
    expect se3.reason to be "counter_overflow"
    expect se3.table.ofds[0].seeks to be MAX_BYTES
    expect SimFdTable.table_offset(se3.table, 0) to be 1
    expect SimFdTable.table_generation(se3.table) to be sogen

    expect SimFdTable.table_open(SimFdTable.table_new(8), "/a", O_RDWR + O_CREAT).ok to be yes
end

test "fd-table-dup: fault injection leaves counters slots refs and generation intact"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_open(SimFdTable.table_new(8), "/a", O_RDWR + O_CREAT)
    set bt to base.table
    for each point in ["install_preflight", "install_slot_inc"]
        set inj to SimFdTableTestHooks.table_fault_inject(bt, point)
        expect inj.ok to be yes
        set base_gen to SimFdTable.table_generation(inj.table)
        set res to SimFdTable.table_dup(inj.table, base.fd)
        expect res.ok to be no
        expect res.errno to be EIO
        expect res.table.fault_next to be ""
        expect res.table.slots[0] is not nothing to be yes
        expect res.table.slots[1] to be nothing
        expect SimFdTable.table_refs(res.table, 0) to be 1
        expect SimFdTable.table_open_count(res.table) to be 1
        expect res.table.dup_count to be 0
        expect length(res.table.files) to be 1
        expect length(res.table.free_ofd_ids) to be 0
        expect SimFdTable.table_generation(res.table) to be base_gen
        set retry to SimFdTable.table_dup(res.table, base.fd)
        expect retry.ok to be yes
        expect retry.fd to be 1
        expect SimFdTable.table_refs(retry.table, 0) to be 2
        expect retry.table.dup_count to be 1
    end

    set two to SimFdTable.table_open(base.table, "/b", O_RDWR + O_CREAT)
    set tt to two.table
    set inj_old to SimFdTableTestHooks.table_fault_inject(tt, "install_old_dec")
    set old_gen to SimFdTable.table_generation(inj_old.table)
    set dup_old to SimFdTable.table_dup2(inj_old.table, base.fd, two.fd)
    expect dup_old.ok to be no
    expect dup_old.reason to be "fault_install_old_dec"
    expect dup_old.errno to be EIO
    expect dup_old.table.slots[two.fd].ofd to be two.ofd_id
    expect SimFdTable.table_refs(dup_old.table, base.fd) to be 1
    expect SimFdTable.table_refs(dup_old.table, two.fd) to be 1
    expect SimFdTable.table_open_count(dup_old.table) to be 2
    expect dup_old.table.dup2_count to be 0
    expect length(dup_old.table.files) to be 2
    expect length(dup_old.table.free_ofd_ids) to be 0
    expect dup_old.table.fault_next to be ""
    expect SimFdTable.table_generation(dup_old.table) to be old_gen
    set retry_old to SimFdTable.table_dup2(dup_old.table, base.fd, two.fd)
    expect retry_old.ok to be yes
    expect retry_old.replaced to be yes
    expect retry_old.table.slots[two.fd].ofd to be base.ofd_id
    expect SimFdTable.table_refs(retry_old.table, base.fd) to be 2
    expect retry_old.table.dup2_count to be 1

    for each point in ["open_install_fail", "add_ofd_fail"]
        set inj_open to SimFdTableTestHooks.table_fault_inject(base.table, point)
        set open_gen to SimFdTable.table_generation(inj_open.table)
        set opened to SimFdTable.table_open(inj_open.table, "/fault", O_RDWR + O_CREAT)
        expect opened.ok to be no
        expect opened.errno to be EIO
        expect opened.table.fault_next to be ""
        expect opened.table.slots[1] to be nothing
        expect SimFdTable.table_open_count(opened.table) to be 1
        expect SimFdTable.table_refs(opened.table, base.fd) to be 1
        expect length(opened.table.ofds) to be 1
        expect length(opened.table.files) to be 1
        expect length(opened.table.free_ofd_ids) to be 0
        expect opened.table.dup_count to be 0
        expect opened.table.close_count to be 0
        expect SimFdTable.table_generation(opened.table) to be open_gen
        set retry_open to SimFdTable.table_open(opened.table, "/fault", O_RDWR + O_CREAT)
        expect retry_open.ok to be yes
        expect retry_open.fd to be 1
        expect retry_open.ofd_id to be 1
        expect SimFdTable.table_open_count(retry_open.table) to be 2
    end

    for each point in ["ref_inc_overflow", "slot_ref_inc_overflow"]
        set inj_ref to SimFdTableTestHooks.table_fault_inject(base.table, point)
        set ref_gen to SimFdTable.table_generation(inj_ref.table)
        set dup_ref to SimFdTable.table_dup(inj_ref.table, base.fd)
        expect dup_ref.ok to be no
        expect dup_ref.reason to be "ref_overflow"
        expect dup_ref.errno to be EBADF
        expect dup_ref.table.fault_next to be ""
        expect dup_ref.table.slots[1] to be nothing
        expect SimFdTable.table_refs(dup_ref.table, 0) to be 1
        expect SimFdTable.table_open_count(dup_ref.table) to be 1
        expect dup_ref.table.dup_count to be 0
        expect length(dup_ref.table.free_ofd_ids) to be 0
        expect SimFdTable.table_generation(dup_ref.table) to be ref_gen
        set retry_ref to SimFdTable.table_dup(dup_ref.table, base.fd)
        expect retry_ref.ok to be yes
        expect retry_ref.fd to be 1
    end
end

test "fd-table-dup: forged OFD flag-kind and trunc invariants reject state before dup"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_new(4)
    set p to SimFdTable.table_open_kind(base, "/pipe", O_RDWR, "pipe", 0)
    expect p.ok to be yes
    set fpipe to SimFdTable.table_open(SimFdTable.table_new(4), "/file", O_RDWR + O_CREAT)
    expect fpipe.ok to be yes

    set forged_pipe_creat to p.table
    set rpc to forged_pipe_creat.ofds[p.ofd_id]
    set rpc.flags to rpc.flags + O_CREAT
    set forged_pipe_creat.ofds to SimFdTable.list_set(forged_pipe_creat.ofds, p.ofd_id, rpc)

    set forged_pipe_excl to p.table
    set rpe to forged_pipe_excl.ofds[p.ofd_id]
    set rpe.flags to rpe.flags + O_EXCL
    set forged_pipe_excl.ofds to SimFdTable.list_set(forged_pipe_excl.ofds, p.ofd_id, rpe)

    set forged_pipe_trunc to p.table
    set rpt to forged_pipe_trunc.ofds[p.ofd_id]
    set rpt.flags to rpt.flags + O_TRUNC
    set forged_pipe_trunc.ofds to SimFdTable.list_set(forged_pipe_trunc.ofds, p.ofd_id, rpt)

    set forged_ro_trunc to fpipe.table
    set rrt to forged_ro_trunc.ofds[fpipe.ofd_id]
    set rrt.flags to O_RDONLY + O_TRUNC
    set rrt.readable to yes
    set rrt.writable to no
    set rrt.append to no
    set forged_ro_trunc.ofds to SimFdTable.list_set(forged_ro_trunc.ofds, fpipe.ofd_id, rrt)

    set bad_tables to [forged_pipe_creat, forged_pipe_excl, forged_pipe_trunc, forged_ro_trunc]
    for each bad_table in bad_tables
        expect SimFdTable.is_fd_table(bad_table) to be no
        set d to SimFdTable.table_dup(bad_table, 0)
        expect d.ok to be no
        expect d.reason to be "bad_table"
        expect d.errno to be EINVAL
        set d2 to SimFdTable.table_dup2(bad_table, 0, 2)
        expect d2.ok to be no
        expect d2.reason to be "bad_table"
        expect d2.errno to be EINVAL
        set d3 to SimFdTable.table_dup3(bad_table, 0, 2, O_CLOEXEC)
        expect d3.ok to be no
        expect d3.reason to be "bad_table"
        expect d3.errno to be EINVAL
        set op to SimFdTable.table_open(bad_table, "/new", O_RDONLY + O_CREAT)
        expect op.ok to be no
        expect op.reason to be "bad_table"
        expect op.errno to be EINVAL
        set mut to d.table
        set mut.files to [{path: "/mutated", size: 99}]
        set mut.ofds to []
        if bad_table is forged_ro_trunc then
            expect length(bad_table.files) to be 1
        else
            expect length(bad_table.files) to be 0
        end
        expect length(bad_table.ofds) to be 1
        if bad_table is not forged_ro_trunc then
            expect bad_table.ofds[0].path to be "/pipe"
        else
            expect bad_table.ofds[0].path to be "/file"
        end
    end

    set valid_trunc to SimFdTable.table_open_sized(SimFdTable.table_new(4), "/w", O_WRONLY + O_CREAT + O_TRUNC, 3)
    expect valid_trunc.ok to be yes
    expect SimFdTable.is_fd_table(valid_trunc.table) to be yes
    set okdup to SimFdTable.table_dup(valid_trunc.table, valid_trunc.fd)
    expect okdup.ok to be yes
end

test "fd-table-dup: adversarial traversal Unicode controls non-NFC and symlink or mount escapes"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set bad_paths to [
        "/a/./b",
        "/./a",
        "/a/..",
        "/..",
        "/a//b",
        "/a/",
        "/a/b/../c",
        "/a/./",
        bytes_text([47, 97, 92, 98]),
        bytes_text([47, 99, 97, 102, 101, 204, 129]),
        bytes_text([47, 97, 226, 128, 174, 98]),
        bytes_text([47, 97, 226, 128, 142, 98]),
        bytes_text([47, 97, 239, 187, 191, 98]),
        bytes_text([47, 97, 194, 173, 98]),
        bytes_text([47, 97, 194, 133, 98]),
        bytes_text([47, 97, 226, 128, 168, 98]),
        bytes_text([47, 97, 226, 129, 166, 98])
    ]
    for each bad in bad_paths
        expect SimFdTable.path_valid(bad) to be no
        set res to SimFdTable.table_open(t, bad, O_RDONLY + O_CREAT)
        expect res.ok to be no
        expect res.reason to be "bad_path"
        expect res.errno to be EINVAL
        expect SimFdTable.table_open_count(res.table) to be 0
        set mut to res.table
        set mut.files to [{path: "/mutated", size: 1}]
        expect length(t.files) to be 0
    end
    set nfc to bytes_text([47, 99, 97, 102, 195, 169])
    expect SimFdTable.path_is_nfc([47, 99, 97, 102, 195, 169]) to be yes
    expect SimFdTable.path_has_forbidden_unicode([47, 99, 97, 102, 195, 169]) to be no
    expect SimFdTable.path_valid(nfc) to be yes
    expect SimFdTable.path_is_nfc([47, 99, 97, 102, 101, 204, 129]) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 226, 128, 174]) to be yes

    set rooted to SimFdTable.table_set_root(t, "/root")
    expect rooted.ok to be yes
    set rt to rooted.table
    set linked to SimFdTable.table_add_symlink(rt, "/root/link", "/root/target")
    expect linked.ok to be yes
    set lpol to SimFdTable.path_policy_check(linked.table, "/root/link")
    expect lpol.ok to be no
    expect lpol.reason to be "symlink"
    expect lpol.errno to be ELOOP
    set badlink to SimFdTable.table_add_symlink(linked.table, "/root/evil", "/outside")
    expect badlink.ok to be no
    expect badlink.reason to be "symlink_escape"
    expect badlink.errno to be EACCES
    set mounted to SimFdTable.table_add_mount(linked.table, "/root/m", "/root/real")
    expect mounted.ok to be yes
    set mpol to SimFdTable.path_policy_check(mounted.table, "/root/m/x")
    expect mpol.ok to be yes
    expect mpol.path to be "/root/real/x"
    set badmount to SimFdTable.table_add_mount(mounted.table, "/root/m2", "/outside")
    expect badmount.ok to be no
    expect badmount.reason to be "mount_escape"
    expect badmount.errno to be EACCES
    set traversalmount to SimFdTable.table_add_mount(mounted.table, "/root/m3", "/root/../outside")
    expect traversalmount.ok to be no
    expect traversalmount.reason to be "bad_path"
    expect traversalmount.errno to be EINVAL
    set outpol to SimFdTable.path_policy_check(mounted.table, "/outside/x")
    expect outpol.ok to be no
    expect outpol.reason to be "outside_root"
    expect outpol.errno to be EACCES
end

test "fd-table-dup: numeric edge values negative zero and full-table saturation across dup helpers"
    import SimFdTable
    import SimFdTableTestHooks
    set nz to 0 - 0.0
    expect SimFdTable.is_finite_number(nz) to be yes
    expect SimFdTable.is_whole_number(nz) to be yes
    expect SimFdTable.valid_integer(nz, 0, 4) to be yes
    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(4), "/a", O_RDWR + O_CREAT, 4)
    expect opened.ok to be yes
    set t to opened.table
    expect SimFdTable.table_get(t, nz).ok to be yes
    set zoff to SimFdTable.table_set_offset(t, 0, nz)
    expect zoff.ok to be yes
    expect zoff.offset to be 0
    set zseek to SimFdTable.table_lseek(t, 0, nz, SEEK_SET)
    expect zseek.ok to be yes
    expect zseek.offset to be 0
    set zmin to SimFdTable.table_dup_min(t, 0, nz)
    expect zmin.ok to be yes
    expect zmin.fd to be 1
    expect zmin.fd >= nz to be yes

    set numeric_bads to [nothing, "", "NaN", "Infinity", "-Infinity", "+Infinity", "nan", "inf", yes, no, 1.5, 0 - 0.5, 0 - 1, MAX_BYTES + 1, 1e308, 0 - 1e308]
    for each bad in numeric_bads
        set m1 to SimFdTable.table_dup_min(t, 0, bad)
        expect m1.ok to be no
        expect m1.reason to be "bad_min_fd"
        expect m1.errno to be EINVAL
        set m2 to SimFdTable.table_dup_min_flags(t, 0, bad, O_CLOEXEC)
        expect m2.ok to be no
        expect m2.reason to be "bad_min_fd"
        expect m2.errno to be EINVAL
        set m3 to SimFdTable.fd_dupfd(t, 0, bad)
        expect m3.ok to be no
        expect m3.reason to be "bad_min_fd"
        expect m3.errno to be EINVAL
        set m4 to SimFdTable.fd_dupfd_cloexec(t, 0, bad)
        expect m4.ok to be no
        expect m4.reason to be "bad_min_fd"
        expect m4.errno to be EINVAL
        set a1 to SimFdTable.table_alloc_slot(t, bad)
        expect a1.ok to be no
        expect a1.reason to be "bad_min_fd"
        expect a1.errno to be EINVAL
        set g1 to SimFdTable.table_get(t, bad)
        expect g1.ok to be no
        expect g1.reason to be "bad_fd"
        expect g1.errno to be EBADF
        set u1 to SimFdTable.table_dup(t, bad)
        expect u1.ok to be no
        expect u1.reason to be "bad_fd"
        expect u1.errno to be EBADF
        set d2 to SimFdTable.table_dup2(t, 0, bad)
        expect d2.ok to be no
        expect d2.reason to be "bad_fd"
        expect d2.errno to be EBADF
        set d2o to SimFdTable.table_dup2(t, bad, 1)
        expect d2o.ok to be no
        expect d2o.reason to be "bad_fd"
        expect d2o.errno to be EBADF
        set d3 to SimFdTable.table_dup3(t, 0, bad, O_CLOEXEC)
        expect d3.ok to be no
        expect d3.reason to be "bad_fd"
        expect d3.errno to be EBADF
        set d3o to SimFdTable.table_dup3(t, bad, 1, O_CLOEXEC)
        expect d3o.ok to be no
        expect d3o.reason to be "bad_fd"
        expect d3o.errno to be EBADF
        set mut to m1.table
        set mut.files to [{path: "/mutated", size: 1}]
        set mut.slots to []
        expect length(t.files) to be 1
        expect length(t.slots) to be 4
        expect SimFdTable.table_open_count(t) to be 1
        expect SimFdTable.table_refs(t, 0) to be 1
    end

    set full0 to SimFdTable.table_new(1)
    set fullopen to SimFdTable.table_open(full0, "/full", O_RDONLY + O_CREAT)
    expect fullopen.ok to be yes
    set full to fullopen.table
    set f1 to SimFdTable.table_dup_min(full, 0, 0)
    expect f1.ok to be no
    expect f1.reason to be "emfile"
    expect f1.errno to be EMFILE
    set f2 to SimFdTable.fd_dupfd(full, 0, 0)
    expect f2.ok to be no
    expect f2.reason to be "emfile"
    expect f2.errno to be EMFILE
    set f3 to SimFdTable.fd_dupfd_cloexec(full, 0, 0)
    expect f3.ok to be no
    expect f3.reason to be "emfile"
    expect f3.errno to be EMFILE
    set f4 to SimFdTable.table_alloc_slot(full, 0)
    expect f4.ok to be no
    expect f4.reason to be "emfile"
    expect f4.errno to be EMFILE
    expect SimFdTable.table_open_count(full) to be 1
    expect SimFdTable.table_refs(full, 0) to be 1
end

test "fd-table-dup: O_APPEND writes at EOF after seeking through original and duplicate"
    import SimFdTable
    import SimFdTableTestHooks
    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/log", O_RDWR + O_APPEND + O_CREAT, 10)
    expect opened.ok to be yes
    set dupped to SimFdTable.table_dup(opened.table, opened.fd)
    expect dupped.ok to be yes
    set dfd to dupped.fd
    set t to dupped.table
    expect t.ofds[opened.ofd_id].append to be yes
    expect t.ofds[opened.ofd_id].size to be 10
    set seek0 to SimFdTable.table_lseek(t, opened.fd, 0, SEEK_SET)
    expect seek0.ok to be yes
    expect SimFdTable.table_offset(seek0.table, opened.fd) to be 0
    expect SimFdTable.table_offset(seek0.table, dfd) to be 0
    set w1 to SimFdTable.table_write(seek0.table, opened.fd, 4)
    expect w1.ok to be yes
    expect w1.written to be 4
    expect w1.offset to be 14
    expect w1.table.files[0].size to be 14
    expect w1.table.ofds[opened.ofd_id].size to be 14
    expect SimFdTable.table_offset(w1.table, opened.fd) to be 14
    expect SimFdTable.table_offset(w1.table, dfd) to be 14
    set seek_dup0 to SimFdTable.table_lseek(w1.table, dfd, 0, SEEK_SET)
    expect seek_dup0.ok to be yes
    expect SimFdTable.table_offset(seek_dup0.table, opened.fd) to be 0
    expect SimFdTable.table_offset(seek_dup0.table, dfd) to be 0
    set w2 to SimFdTable.table_write(seek_dup0.table, dfd, 3)
    expect w2.ok to be yes
    expect w2.written to be 3
    expect w2.offset to be 17
    expect w2.table.files[0].size to be 17
    expect w2.table.ofds[opened.ofd_id].size to be 17
    expect SimFdTable.table_offset(w2.table, opened.fd) to be 17
    expect SimFdTable.table_offset(w2.table, dfd) to be 17
    set maxo to SimFdTable.table_open_sized(SimFdTable.table_new(4), "/max", O_RDWR + O_APPEND + O_CREAT, MAX_BYTES)
    expect maxo.ok to be yes
    set over to SimFdTable.table_write(maxo.table, maxo.fd, 1)
    expect over.ok to be no
    expect over.reason to be "bad_length"
    expect over.errno to be EINVAL
    expect SimFdTable.table_offset(over.table, maxo.fd) to be 0
    expect over.table.ofds[maxo.ofd_id].size to be MAX_BYTES
    expect over.table.files[0].size to be MAX_BYTES
end

test "fd-table-dup: lseek pre-addition checks reject SEEK_CUR and SEEK_END overflow and underflow"
    import SimFdTable
    import SimFdTableTestHooks
    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(4), "/big", O_RDWR + O_CREAT, MAX_BYTES)
    expect opened.ok to be yes
    set t to opened.table
    set gen0 to SimFdTable.table_generation(t)
    set negmax to 0 - MAX_BYTES
    set end_max to SimFdTable.table_lseek(t, 0, MAX_BYTES, SEEK_END)
    expect end_max.ok to be no
    expect end_max.reason to be "bad_offset"
    expect end_max.errno to be EINVAL
    expect SimFdTable.table_offset(end_max.table, 0) to be 0
    set end_at_max to SimFdTable.table_lseek(t, 0, 0, SEEK_END)
    expect end_at_max.ok to be yes
    expect end_at_max.offset to be MAX_BYTES
    expect SimFdTable.table_offset(end_at_max.table, 0) to be MAX_BYTES
    set end_over to SimFdTable.table_lseek(end_at_max.table, 0, 1, SEEK_END)
    expect end_over.ok to be no
    expect end_over.reason to be "bad_offset"
    expect end_over.errno to be EINVAL
    expect end_over.offset to be -1
    expect SimFdTable.table_offset(end_over.table, 0) to be MAX_BYTES
    expect SimFdTable.table_generation(end_over.table) to be gen0 + 1
    set end_to_zero to SimFdTable.table_lseek(end_at_max.table, 0, negmax, SEEK_END)
    expect end_to_zero.ok to be yes
    expect end_to_zero.offset to be 0
    expect SimFdTable.table_offset(end_to_zero.table, 0) to be 0
    set cur_over to SimFdTable.table_lseek(end_at_max.table, 0, 1, SEEK_CUR)
    expect cur_over.ok to be no
    expect cur_over.reason to be "bad_offset"
    expect cur_over.errno to be EINVAL
    expect SimFdTable.table_offset(cur_over.table, 0) to be MAX_BYTES
    expect SimFdTable.table_generation(cur_over.table) to be gen0 + 1
    set cur_to_zero to SimFdTable.table_lseek(end_at_max.table, 0, negmax, SEEK_CUR)
    expect cur_to_zero.ok to be yes
    expect cur_to_zero.offset to be 0
    expect SimFdTable.table_offset(cur_to_zero.table, 0) to be 0
    set cur_under to SimFdTable.table_lseek(end_to_zero.table, 0, 0 - 1, SEEK_CUR)
    expect cur_under.ok to be no
    expect cur_under.reason to be "bad_offset"
    expect cur_under.errno to be EINVAL
    expect SimFdTable.table_offset(cur_under.table, 0) to be 0
    set cur_huge_under to SimFdTable.table_lseek(end_to_zero.table, 0, negmax, SEEK_CUR)
    expect cur_huge_under.ok to be no
    expect cur_huge_under.reason to be "bad_offset"
    expect cur_huge_under.errno to be EINVAL
    set set_high to SimFdTable.table_set_offset(end_at_max.table, 0, MAX_BYTES - 1)
    expect set_high.ok to be yes
    expect set_high.offset to be MAX_BYTES - 1
    set cur_to_max to SimFdTable.table_lseek(set_high.table, 0, 1, SEEK_CUR)
    expect cur_to_max.ok to be yes
    expect cur_to_max.offset to be MAX_BYTES
    set cur_over_small to SimFdTable.table_lseek(cur_to_max.table, 0, 1, SEEK_CUR)
    expect cur_over_small.ok to be no
    expect cur_over_small.reason to be "bad_offset"
    expect cur_over_small.errno to be EINVAL
    expect SimFdTable.table_offset(cur_over_small.table, 0) to be MAX_BYTES
end

test "fd-table-dup: NaN Infinity and negative MAX_BYTES numeric edges are rejected across public entry points"
    import SimFdTable
    import SimFdTableTestHooks
    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/a", O_RDWR + O_CREAT, 10)
    expect opened.ok to be yes
    set t to opened.table
    set negmax to 0 - MAX_BYTES
    set bads to ["NaN", "+Infinity", "-Infinity", negmax]
    for each bad in bads
        set nt to SimFdTable.table_new(bad)
        expect nt.ok to be no
        expect nt.reason to be "bad_limit"
        expect nt.errno to be EINVAL
        set os to SimFdTable.table_open_sized(t, "/bad", O_RDWR + O_CREAT, bad)
        expect os.ok to be no
        expect os.reason to be "bad_size"
        expect os.errno to be EINVAL
        set ok to SimFdTable.table_open_kind(t, "/bad", O_RDWR, "file", bad)
        expect ok.ok to be no
        expect ok.reason to be "bad_size"
        expect ok.errno to be EINVAL
        set sy to SimFdTable.table_sync_file(t, "/a", bad)
        expect sy.ok to be no
        expect sy.reason to be "bad_size"
        expect sy.errno to be EINVAL
        set rd to SimFdTable.table_read(t, opened.fd, bad)
        expect rd.ok to be no
        expect rd.reason to be "bad_length"
        expect rd.errno to be EINVAL
        set wr to SimFdTable.table_write(t, opened.fd, bad)
        expect wr.ok to be no
        expect wr.reason to be "bad_length"
        expect wr.errno to be EINVAL
        set adv to SimFdTable.table_advance_read(t, opened.fd, bad)
        expect adv.ok to be no
        expect adv.reason to be "bad_length"
        expect adv.errno to be EINVAL
        set so to SimFdTable.table_set_offset(t, opened.fd, bad)
        expect so.ok to be no
        expect so.reason to be "bad_offset"
        expect so.errno to be EINVAL
        set ls to SimFdTable.table_lseek(t, opened.fd, bad, SEEK_SET)
        expect ls.ok to be no
        expect ls.reason to be "bad_offset"
        expect ls.errno to be EINVAL
        set dm to SimFdTable.table_dup_min(t, opened.fd, bad)
        expect dm.ok to be no
        expect dm.reason to be "bad_min_fd"
        expect dm.errno to be EINVAL
        set al to SimFdTable.table_alloc_slot(t, bad)
        expect al.ok to be no
        expect al.reason to be "bad_min_fd"
        expect al.errno to be EINVAL
        set gd to SimFdTable.table_get(t, bad)
        expect gd.ok to be no
        expect gd.reason to be "bad_fd"
        expect gd.errno to be EBADF
        set d2new to SimFdTable.table_dup2(t, opened.fd, bad)
        expect d2new.ok to be no
        expect d2new.reason to be "bad_fd"
        expect d2new.errno to be EBADF
        set d2old to SimFdTable.table_dup2(t, bad, 2)
        expect d2old.ok to be no
        expect d2old.reason to be "bad_fd"
        expect d2old.errno to be EBADF
        set d3new to SimFdTable.table_dup3(t, opened.fd, bad, 0)
        expect d3new.ok to be no
        expect d3new.reason to be "bad_fd"
        expect d3new.errno to be EBADF
        set d3old to SimFdTable.table_dup3(t, bad, 2, 0)
        expect d3old.ok to be no
        expect d3old.reason to be "bad_fd"
        expect d3old.errno to be EBADF
        set dup_old to SimFdTable.table_dup(t, bad)
        expect dup_old.ok to be no
        expect dup_old.reason to be "bad_fd"
        expect dup_old.errno to be EBADF
        set cls to SimFdTable.table_close(t, bad)
        expect cls.ok to be no
        expect cls.reason to be "bad_fd"
        expect cls.errno to be EBADF
        set clx to SimFdTable.table_set_cloexec(t, bad, yes)
        expect clx.ok to be no
        expect clx.reason to be "bad_fd"
        expect clx.errno to be EBADF
        set ins to SimFdTable.table_install(t, bad, opened.ofd_id, no)
        expect ins.ok to be no
        expect ins.reason to be "bad_fd"
        expect ins.errno to be EBADF
        set sf to SimFdTable.table_set_status_flags(t, opened.fd, bad)
        expect sf.ok to be no
        expect sf.reason to be "bad_flags"
        expect sf.errno to be EINVAL
        set ao to SimFdTable.table_add_ofd(t, "file", "/bad2", O_RDWR + O_CREAT, bad)
        expect ao.ok to be no
        expect ao.reason to be "bad_size"
        expect ao.errno to be EINVAL
        set mf to SimFdTable.table_dup_min_flags(t, opened.fd, 2, bad)
        expect mf.ok to be no
        expect mf.reason to be "bad_flags"
        expect mf.errno to be EINVAL
        set d3f to SimFdTable.table_dup3(t, opened.fd, 2, bad)
        expect d3f.ok to be no
        expect d3f.reason to be "bad_flags"
        expect d3f.errno to be EINVAL
        set badf to SimFdTable.table_dup_min_flags(t, opened.fd, bad, 0)
        expect badf.ok to be no
        expect badf.reason to be "bad_min_fd"
        expect badf.errno to be EINVAL
    end
    for each special in ["NaN", "+Infinity", "-Infinity"]
        expect SimFdTable.is_finite_number(special) to be no
        expect SimFdTable.is_whole_number(special) to be no
        expect SimFdTable.valid_integer(special, 0, MAX_BYTES) to be no
    end
    expect SimFdTable.is_whole_number(negmax) to be yes
    expect SimFdTable.valid_integer(negmax, 0, MAX_BYTES) to be no
    expect SimFdTable.table_open_count(t) to be 1
    expect length(t.files) to be 1
    expect SimFdTable.table_refs(t, opened.fd) to be 1
end

test "fd-table-dup: lseek SEEK_CUR and SEEK_END reject overflow and underflow around MAX_BYTES"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 10)
    set t to o.table
    set at_max to SimFdTable.table_lseek(t, 0, MAX_BYTES, SEEK_SET)
    expect at_max.ok to be yes
    expect at_max.offset to be MAX_BYTES
    set t to at_max.table
    set over_cur to SimFdTable.table_lseek(t, 0, 1, SEEK_CUR)
    expect over_cur.ok to be no
    expect over_cur.reason to be "bad_offset"
    expect over_cur.errno to be EINVAL
    expect SimFdTable.table_offset(over_cur.table, 0) to be MAX_BYTES
    set over_end to SimFdTable.table_lseek(over_cur.table, 0, MAX_BYTES, SEEK_END)
    expect over_end.ok to be no
    expect over_end.reason to be "bad_offset"
    expect over_end.errno to be EINVAL
    expect SimFdTable.table_offset(over_end.table, 0) to be MAX_BYTES
    set back_to_zero to SimFdTable.table_lseek(t, 0, 0 - MAX_BYTES, SEEK_CUR)
    expect back_to_zero.ok to be yes
    expect back_to_zero.offset to be 0
    set t to back_to_zero.table
    set under_cur to SimFdTable.table_lseek(t, 0, 0 - 1, SEEK_CUR)
    expect under_cur.ok to be no
    expect under_cur.reason to be "bad_offset"
    expect under_cur.errno to be EINVAL
    expect SimFdTable.table_offset(under_cur.table, 0) to be 0
    set under_end to SimFdTable.table_lseek(t, 0, 0 - 11, SEEK_END)
    expect under_end.ok to be no
    expect under_end.reason to be "bad_offset"
    expect under_end.errno to be EINVAL
    expect SimFdTable.table_offset(under_end.table, 0) to be 0
    set end_ok to SimFdTable.table_lseek(t, 0, 0 - 10, SEEK_END)
    expect end_ok.ok to be yes
    expect end_ok.offset to be 0
    set t to end_ok.table
    set set_over to SimFdTable.table_lseek(t, 0, MAX_BYTES + 1, SEEK_SET)
    expect set_over.ok to be no
    expect set_over.reason to be "bad_offset"
    expect SimFdTable.table_offset(set_over.table, 0) to be 0
end

test "fd-table-dup: NaN and Infinity numeric arguments are rejected without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.is_finite_number(nothing) to be no
    expect SimFdTable.is_whole_number("NaN") to be no
    expect SimFdTable.is_whole_number("+Infinity") to be no
    expect SimFdTable.is_whole_number("-Infinity") to be no
    expect SimFdTable.is_finite_number("NaN") to be no
    expect SimFdTable.is_finite_number("+Infinity") to be no
    expect SimFdTable.is_finite_number("-Infinity") to be no
    expect SimFdTable.is_whole_number(0 - MAX_BYTES) to be yes
    expect SimFdTable.is_finite_number(1e308) to be yes
    expect SimFdTable.is_whole_number(1e308) to be no
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 4)
    set t to o.table
    set bads_num to [1e308, 0 - 1e308, 0 - MAX_BYTES, MAX_BYTES + 1, 1.5, 0 - 0.5]
    for each badn in bads_num
        set bad_read to SimFdTable.table_read(t, 0, badn)
        expect bad_read.ok to be no
        expect bad_read.reason to be "bad_length"
        expect bad_read.errno to be EINVAL
        set bad_write to SimFdTable.table_write(t, 0, badn)
        expect bad_write.ok to be no
        expect bad_write.reason to be "bad_length"
        set bad_seek to SimFdTable.table_lseek(t, 0, badn, SEEK_SET)
        expect bad_seek.ok to be no
        expect bad_seek.reason to be "bad_offset"
        set bad_set to SimFdTable.table_set_offset(t, 0, badn)
        expect bad_set.ok to be no
        expect bad_set.reason to be "bad_offset"
        set bad_size to SimFdTable.table_open_sized(t, "/badn", O_RDWR + O_CREAT, badn)
        expect bad_size.ok to be no
        expect bad_size.reason to be "bad_size"
        set bad_kind to SimFdTable.table_open_kind(t, "/badk", O_RDWR, "file", badn)
        expect bad_kind.ok to be no
        expect bad_kind.reason to be "bad_size"
    end
    set bad_min_negmax to SimFdTable.table_dup_min(t, 0, 0 - MAX_BYTES)
    expect bad_min_negmax.ok to be no
    expect bad_min_negmax.reason to be "bad_min_fd"
    expect bad_min_negmax.errno to be EINVAL
    set bad_min_huge to SimFdTable.table_dup_min(t, 0, 1e308)
    expect bad_min_huge.ok to be no
    expect bad_min_huge.reason to be "bad_min_fd"
    set bad_fd_negmax to SimFdTable.table_get(t, 0 - MAX_BYTES)
    expect bad_fd_negmax.ok to be no
    expect bad_fd_negmax.reason to be "bad_fd"
    set bad_dup_negmax to SimFdTable.table_dup(t, 0 - MAX_BYTES)
    expect bad_dup_negmax.ok to be no
    expect bad_dup_negmax.reason to be "bad_fd"
    set bad_close_negmax to SimFdTable.table_close(t, 0 - MAX_BYTES)
    expect bad_close_negmax.ok to be no
    expect bad_close_negmax.reason to be "bad_fd"
    set bad_dup2_negmax to SimFdTable.table_dup2(t, 0 - MAX_BYTES, 1)
    expect bad_dup2_negmax.ok to be no
    expect bad_dup2_negmax.reason to be "bad_fd"
    set bad_dup2_new_huge to SimFdTable.table_dup2(t, 0, 1e308)
    expect bad_dup2_new_huge.ok to be no
    expect bad_dup2_new_huge.reason to be "bad_fd"
    set bad_dup3_negmax to SimFdTable.table_dup3(t, 0, 0 - MAX_BYTES, 0)
    expect bad_dup3_negmax.ok to be no
    expect bad_dup3_negmax.reason to be "bad_fd"
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_refs(t, 0) to be 1
    expect SimFdTable.table_offset(t, 0) to be 0
end

test "fd-table-dup: O_TRUNC O_EXCL and O_RDONLY|O_TRUNC semantics are enforced without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/a", O_RDWR + O_CREAT, 10)
    expect a.ok to be yes
    set t to a.table
    set d to SimFdTable.table_dup(t, a.fd)
    expect d.ok to be yes
    set t to d.table
    set ro_trunc to SimFdTable.table_open(t, "/a", O_RDONLY + O_TRUNC)
    expect ro_trunc.ok to be no
    expect ro_trunc.reason to be "not_writable"
    expect ro_trunc.errno to be EACCES
    expect SimFdTable.table_open_count(ro_trunc.table) to be 2
    expect SimFdTable.table_refs(ro_trunc.table, 0) to be 2
    expect ro_trunc.table.files[0].size to be 10
    expect SimFdTable.table_get(ro_trunc.table, 0).ofd.size to be 10
    set excl_existing to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT + O_EXCL)
    expect excl_existing.ok to be no
    expect excl_existing.reason to be "exists"
    expect excl_existing.errno to be EEXIST
    expect SimFdTable.table_open_count(excl_existing.table) to be 2
    expect SimFdTable.table_refs(excl_existing.table, 0) to be 2
    set trunc to SimFdTable.table_open(t, "/a", O_WRONLY + O_TRUNC)
    expect trunc.ok to be yes
    expect trunc.fd to be 2
    expect trunc.entry.size to be 0
    set t to trunc.table
    expect t.files[0].size to be 0
    expect SimFdTable.table_get(t, 0).ofd.size to be 0
    expect SimFdTable.table_get(t, 1).ofd.size to be 0
    expect SimFdTable.table_offset(t, 0) to be 0
    expect SimFdTable.table_offset(t, 1) to be 0
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT + O_EXCL)
    expect b.ok to be yes
    expect b.entry.path to be "/b"
    set t to b.table
    set b2 to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT + O_EXCL)
    expect b2.ok to be no
    expect b2.reason to be "exists"
    expect b2.errno to be EEXIST
    expect SimFdTable.table_open_count(b2.table) to be 4
end

test "fd-table-dup: O_TRUNC on non-file or non-backed kinds is rejected before mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set p to SimFdTable.table_open_kind(t, "/pipe", O_RDWR, "pipe", 0)
    expect p.ok to be yes
    set t to p.table
    set trunc_pipe to SimFdTable.table_open_kind(t, "/pipe2", O_RDWR + O_TRUNC, "pipe", 0)
    expect trunc_pipe.ok to be no
    expect trunc_pipe.reason to be "bad_flags"
    expect trunc_pipe.errno to be EINVAL
    expect SimFdTable.table_open_count(trunc_pipe.table) to be 1
    expect SimFdTable.table_ofd_count(trunc_pipe.table) to be 1
end

test "fd-table-dup: fault injection rolls back open and dup2 without refcount or slot drift"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    expect b.ok to be yes
    set t to b.table
    set gen0 to SimFdTable.table_generation(t)
    set refs0 to SimFdTable.table_refs(t, 0)
    set refs1 to SimFdTable.table_refs(t, 1)
    set open0 to SimFdTable.table_open_count(t)
    set ofd0 to SimFdTable.table_ofd_count(t)

    set inj1 to SimFdTableTestHooks.table_fault_inject(t, "add_ofd_fail")
    expect inj1.ok to be yes
    set r1 to SimFdTable.table_open(inj1.table, "/c", O_RDWR + O_CREAT)
    expect r1.ok to be no
    expect r1.reason to be "fault_add_ofd"
    expect r1.errno to be EIO
    expect SimFdTable.table_open_count(r1.table) to be open0
    expect SimFdTable.table_ofd_count(r1.table) to be ofd0
    expect SimFdTable.table_refs(r1.table, 0) to be refs0
    expect SimFdTable.table_refs(r1.table, 1) to be refs1
    expect r1.table.slots[2] to be nothing

    set inj2 to SimFdTableTestHooks.table_fault_inject(t, "open_install_fail")
    expect inj2.ok to be yes
    set r2 to SimFdTable.table_open(inj2.table, "/c", O_RDWR + O_CREAT)
    expect r2.ok to be no
    expect r2.reason to be "fault_open_install"
    expect r2.errno to be EIO
    expect SimFdTable.table_open_count(r2.table) to be open0
    expect SimFdTable.table_ofd_count(r2.table) to be ofd0
    expect SimFdTable.table_refs(r2.table, 0) to be refs0
    expect r2.table.slots[2] to be nothing
    expect length(r2.table.free_ofd_ids) to be 0

    set inj3 to SimFdTableTestHooks.table_fault_inject(t, "install_preflight")
    expect inj3.ok to be yes
    set r3 to SimFdTable.table_dup2(inj3.table, 0, 1)
    expect r3.ok to be no
    expect r3.reason to be "fault_install_preflight"
    expect r3.errno to be EIO
    expect SimFdTable.table_refs(r3.table, 0) to be refs0
    expect SimFdTable.table_refs(r3.table, 1) to be refs1
    expect SimFdTable.table_get(r3.table, 1).entry.path to be "/b"
    expect SimFdTable.table_open_count(r3.table) to be open0
    expect SimFdTable.table_ofd_count(r3.table) to be ofd0

    set inj4 to SimFdTableTestHooks.table_fault_inject(t, "install_slot_inc")
    expect inj4.ok to be yes
    set r4 to SimFdTable.table_dup2(inj4.table, 0, 1)
    expect r4.ok to be no
    expect r4.reason to be "fault_install_slot_inc"
    expect r4.errno to be EIO
    expect SimFdTable.table_refs(r4.table, 0) to be refs0
    expect SimFdTable.table_refs(r4.table, 1) to be refs1
    expect SimFdTable.table_get(r4.table, 1).entry.path to be "/b"

    set inj5 to SimFdTableTestHooks.table_fault_inject(t, "install_old_dec")
    expect inj5.ok to be yes
    set r5 to SimFdTable.table_dup2(inj5.table, 0, 1)
    expect r5.ok to be no
    expect r5.reason to be "fault_install_old_dec"
    expect r5.errno to be EIO
    expect SimFdTable.table_refs(r5.table, 0) to be refs0
    expect SimFdTable.table_refs(r5.table, 1) to be refs1
    expect SimFdTable.table_get(r5.table, 1).entry.path to be "/b"
    expect SimFdTable.table_get(r5.table, 0).entry.path to be "/a"

    set inj6 to SimFdTableTestHooks.table_fault_inject(t, "ref_inc_overflow")
    expect inj6.ok to be yes
    set r6 to SimFdTable.table_dup(inj6.table, 0)
    expect r6.ok to be no
    expect r6.reason to be "ref_overflow"
    expect r6.errno to be EBADF
    expect SimFdTable.table_refs(r6.table, 0) to be refs0
    expect SimFdTable.table_open_count(r6.table) to be open0
    expect SimFdTable.table_ofd_count(r6.table) to be ofd0

    set inj7 to SimFdTableTestHooks.table_fault_inject(t, "slot_ref_inc_overflow")
    expect inj7.ok to be yes
    set r7 to SimFdTable.table_dup(inj7.table, 0)
    expect r7.ok to be no
    expect r7.reason to be "ref_overflow"
    expect r7.errno to be EBADF
    expect SimFdTable.table_refs(r7.table, 0) to be refs0
    expect SimFdTable.table_open_count(r7.table) to be open0
end

test "fd-table-dup: fault injection does not mutate original table snapshot"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set snap to t
    set inj to SimFdTableTestHooks.table_fault_inject(t, "add_ofd_fail")
    expect inj.ok to be yes
    set r to SimFdTable.table_open(inj.table, "/b", O_RDWR + O_CREAT)
    expect r.ok to be no
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_open_count(snap) to be 1
    expect SimFdTable.table_get(t, 0).ok to be yes
    expect SimFdTable.table_get(snap, 0).ok to be yes
    expect snap.generation to be t.generation
end

test "fd-table-dup: snapshot isolation keeps earlier tables unchanged after dup close and dup2"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    set t1 to a.table
    set d to SimFdTable.table_dup(t1, 0)
    set t2 to d.table
    set w to SimFdTable.table_write(t2, 0, 5)
    set t3 to w.table
    set c to SimFdTable.table_close(t3, 1)
    set t4 to c.table
    set d2 to SimFdTable.table_dup2(t4, 0, 3)
    set t5 to d2.table

    expect SimFdTable.table_open_count(t1) to be 1
    expect SimFdTable.table_refs(t1, 0) to be 1
    expect SimFdTable.table_get(t1, 1).ok to be no
    expect SimFdTable.table_offset(t1, 0) to be 0

    expect SimFdTable.table_open_count(t2) to be 2
    expect SimFdTable.table_refs(t2, 0) to be 2
    expect SimFdTable.table_refs(t2, 1) to be 2
    expect SimFdTable.table_offset(t2, 0) to be 0

    expect SimFdTable.table_offset(t3, 0) to be 5
    expect SimFdTable.table_offset(t3, 1) to be 5
    expect SimFdTable.table_refs(t3, 0) to be 2

    expect SimFdTable.table_open_count(t4) to be 1
    expect SimFdTable.table_get(t4, 1).ok to be no
    expect SimFdTable.table_refs(t4, 0) to be 1
    expect SimFdTable.table_offset(t4, 0) to be 5

    expect SimFdTable.table_open_count(t5) to be 2
    expect SimFdTable.table_refs(t5, 0) to be 2
    expect SimFdTable.table_refs(t5, 3) to be 2
    expect SimFdTable.table_get(t5, 3).entry.path to be "/a"

    // original snapshots remain intact
    expect SimFdTable.table_open_count(t1) to be 1
    expect SimFdTable.table_get(t1, 3).ok to be no
    expect SimFdTable.table_refs(t2, 1) to be 2
end

test "fd-table-dup: snapshot isolation for dup3 cloexec and offset mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    set t1 to a.table
    set d3 to SimFdTable.table_dup3(t1, 0, 4, O_CLOEXEC)
    expect d3.ok to be yes
    set t2 to d3.table
    set s to SimFdTable.table_set_offset(t2, 4, 7)
    expect s.ok to be yes
    set t3 to s.table
    set cflag to SimFdTable.table_set_cloexec(t3, 0, yes)
    expect cflag.ok to be yes
    set t4 to cflag.table

    expect SimFdTable.table_get_cloexec(t1, 0).cloexec to be no
    expect SimFdTable.table_get(t1, 4).ok to be no
    expect SimFdTable.table_offset(t1, 0) to be 0

    expect SimFdTable.table_get_cloexec(t2, 4).cloexec to be yes
    expect SimFdTable.table_get_cloexec(t2, 0).cloexec to be no
    expect SimFdTable.table_offset(t2, 0) to be 0

    expect SimFdTable.table_offset(t3, 0) to be 7
    expect SimFdTable.table_offset(t3, 4) to be 7
    expect SimFdTable.table_get_cloexec(t3, 0).cloexec to be no

    expect SimFdTable.table_get_cloexec(t4, 0).cloexec to be yes
    expect SimFdTable.table_get_cloexec(t4, 4).cloexec to be yes
    expect SimFdTable.table_get_cloexec(t2, 0).cloexec to be no
end

test "fd-table-dup: utf8 decoder rejects overlong, stray continuation, surrogate, and out-of-range sequences"
    import SimFdTable
    import SimFdTableTestHooks
    set overlongs to [
        [192, 175],
        [192, 174],
        [193, 191],
        [224, 128, 175],
        [224, 128, 174],
        [240, 128, 128, 175],
        [240, 128, 128, 174]
    ]
    for each seq in overlongs
        set dec to SimFdTable.utf8_next(seq, 0)
        expect dec.cp to be -1
        expect dec.next to be 1
    end
    for each seq in [[128], [191], [65, 128], [65, 191]]
        set idx to 0
        if length(seq) is 2 then
            set idx to 1
        end
        set dec to SimFdTable.utf8_next(seq, idx)
        expect dec.cp to be -1
    end
    for each seq in [[194, 65], [224, 128, 65], [240, 128, 128, 65], [237, 160, 128], [244, 144, 128, 128], [193, 191]]
        set dec to SimFdTable.utf8_next(seq, 0)
        expect dec.cp to be -1
    end
    set max_cp to SimFdTable.utf8_next([244, 143, 191, 191], 0)
    expect max_cp.cp to be 1114111
    expect max_cp.next to be 4
    set two to SimFdTable.utf8_next([195, 169], 0)
    expect two.cp to be 233
    expect two.next to be 2
end

test "fd-table-dup: overlong slash and dot encodings fail closed in byte path policy checks"
    import SimFdTable
    import SimFdTableTestHooks
    set bad_bytes to [
        [47, 192, 175],
        [47, 192, 174, 47, 97],
        [47, 97, 224, 128, 174, 47],
        [47, 97, 240, 128, 128, 174, 47],
        [47, 97, 244, 144, 128, 128, 47]
    ]
    for each bad in bad_bytes
        expect SimFdTable.path_has_dot_segment(bad) to be yes
        expect SimFdTable.path_has_empty_segment(bad) to be yes
        expect SimFdTable.path_has_forbidden_unicode(bad) to be yes
        expect SimFdTable.path_is_nfc(bad) to be no
    end
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/a/../b")) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/café")) to be no
    expect SimFdTable.path_valid("/café") to be yes
    expect SimFdTable.path_valid("/a/../b") to be no
end

test "fd-table-dup: advance_read clamps to backing EOF and ignores non-backed readable streams"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set f to SimFdTable.table_open_sized(t, "/f", O_RDWR + O_CREAT, 5)
    expect f.ok to be yes
    set t to f.table
    set r to SimFdTable.table_advance_read(t, f.fd, 10)
    expect r.ok to be yes
    expect r.read to be 5
    expect r.offset to be 5
    expect SimFdTable.table_offset(r.table, f.fd) to be 5
    expect r.table.read_bytes to be 5
    expect r.table.ofds[f.ofd_id].reads to be 1
    set eof to SimFdTable.table_advance_read(r.table, f.fd, 3)
    expect eof.ok to be yes
    expect eof.read to be 0
    expect eof.offset to be 5
    expect eof.table.read_bytes to be 5
    expect eof.table.ofds[f.ofd_id].reads to be 2
    set pipe to SimFdTable.table_open_kind(eof.table, "/p", O_RDWR, "pipe", 0)
    expect pipe.ok to be yes
    set pr to SimFdTable.table_advance_read(pipe.table, pipe.fd, 4)
    expect pr.ok to be yes
    expect pr.read to be 0
    expect pr.offset to be 0
    expect pr.table.read_bytes to be 5
    expect pr.table.ofds[pipe.ofd_id].offset to be 0
    set nul to SimFdTable.table_open_kind(pr.table, "/dev/null", O_RDWR, "null", 0)
    expect nul.ok to be yes
    set nr to SimFdTable.table_advance_read(nul.table, nul.fd, 4)
    expect nr.ok to be yes
    expect nr.read to be 0
    expect nr.offset to be 0
    expect nr.table.read_bytes to be 5
    set zero to SimFdTable.table_open_kind(nr.table, "/dev/zero", O_RDWR, "zero", 0)
    expect zero.ok to be yes
    set zr to SimFdTable.table_advance_read(zero.table, zero.fd, 3)
    expect zr.ok to be yes
    expect zr.read to be 3
    expect zr.offset to be 3
    expect zr.table.read_bytes to be 8
    expect zr.table.ofds[zero.ofd_id].offset to be 3
end

test "fd-table-dup: dup_min_flags failures report cloexec no instead of mutating error metadata"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(2)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set bad_old to SimFdTable.table_dup_min_flags(t, 99, 1, O_CLOEXEC)
    expect bad_old.ok to be no
    expect bad_old.cloexec to be no
    expect bad_old.fd to be -1
    expect SimFdTable.table_refs(bad_old.table, a.fd) to be 1
    set bad_min to SimFdTable.table_dup_min_flags(t, a.fd, 99, O_CLOEXEC)
    expect bad_min.ok to be no
    expect bad_min.cloexec to be no
    expect bad_min.fd to be -1
    expect SimFdTable.table_refs(bad_min.table, a.fd) to be 1
    set full to SimFdTable.table_new(1)
    set only to SimFdTable.table_open(full, "/only", O_RDWR + O_CREAT)
    set existing_slot to SimFdTable.table_get(only.table, only.fd)
    expect existing_slot.ok to be yes
    set bad_full to SimFdTable.table_dup_min_flags(only.table, only.fd, 0, O_CLOEXEC)
    expect bad_full.ok to be no
    expect bad_full.cloexec to be no
    expect SimFdTable.table_refs(bad_full.table, only.fd) to be 1
    expect SimFdTable.table_refs(only.table, only.fd) to be 1
    expect SimFdTable.table_generation(bad_full.table) to be SimFdTable.table_generation(only.table)
end

test "fd-table-dup: generation CAS rejects stale close and dup2 commits atomically"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set base_gen to SimFdTable.table_generation(t)
    set closed to SimFdTable.table_close_cas(t, a.fd, base_gen)
    expect closed.ok to be yes
    expect SimFdTable.table_generation(closed.table) to be base_gen + 1
    expect SimFdTable.table_get(closed.table, a.fd).ok to be no
    set stale_close to SimFdTable.table_close_cas(closed.table, b.fd, base_gen)
    expect stale_close.ok to be no
    expect stale_close.reason to be "stale_generation"
    expect stale_close.errno to be 116
    expect stale_close.table.slots[a.fd] to be nothing
    expect SimFdTable.table_get(stale_close.table, b.fd).ok to be yes
    expect SimFdTable.table_refs(stale_close.table, b.fd) to be 1
    expect SimFdTable.table_generation(stale_close.table) to be base_gen + 1
    set bad_gen to SimFdTable.table_close_cas(closed.table, b.fd, "0")
    expect bad_gen.ok to be no
    expect bad_gen.reason to be "bad_generation"
    expect bad_gen.errno to be EINVAL
    set ok_close to SimFdTable.table_close_cas(closed.table, b.fd, base_gen + 1)
    expect ok_close.ok to be yes
    expect SimFdTable.table_open_count(ok_close.table) to be 0
    expect SimFdTable.table_generation(ok_close.table) to be base_gen + 2
    set t2 to SimFdTable.table_new(8)
    set oa to SimFdTable.table_open(t2, "/a", O_RDWR + O_CREAT)
    set ob to SimFdTable.table_open(oa.table, "/b", O_RDWR + O_CREAT)
    set oc to SimFdTable.table_open(ob.table, "/c", O_RDWR + O_CREAT)
    set t2 to oc.table
    set g2 to SimFdTable.table_generation(t2)
    set d2 to SimFdTable.table_dup2_cas(t2, oa.fd, oc.fd, g2)
    expect d2.ok to be yes
    expect d2.replaced to be yes
    expect SimFdTable.table_get(d2.table, oc.fd).entry.path to be "/a"
    expect SimFdTable.table_generation(d2.table) to be g2 + 1
    set stale_dup2 to SimFdTable.table_dup2_cas(d2.table, ob.fd, oc.fd, g2)
    expect stale_dup2.ok to be no
    expect stale_dup2.reason to be "stale_generation"
    expect stale_dup2.errno to be 116
    expect SimFdTable.table_get(stale_dup2.table, oc.fd).entry.path to be "/a"
    expect SimFdTable.table_get(stale_dup2.table, ob.fd).entry.path to be "/b"
    expect SimFdTable.table_refs(stale_dup2.table, ob.fd) to be 1
    expect SimFdTable.table_generation(stale_dup2.table) to be g2 + 1
    set stale_d3 to SimFdTable.table_dup3_cas(d2.table, ob.fd, 4, O_CLOEXEC, g2)
    expect stale_d3.ok to be no
    expect stale_d3.reason to be "stale_generation"
    expect stale_d3.errno to be 116
    expect stale_d3.table.slots[4] to be nothing
    expect SimFdTable.table_generation(stale_d3.table) to be g2 + 1
end

test "fd-table-dup: dup3 validates flags before guard and closed-descriptor checks"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/sandbox/a", O_RDWR + O_CREAT)
    set t to a.table
    set closed to SimFdTable.table_close(t, a.fd)
    expect closed.ok to be yes
    set bad_flags_closed to SimFdTable.table_dup3(closed.table, a.fd, 2, 7)
    expect bad_flags_closed.ok to be no
    expect bad_flags_closed.reason to be "bad_flags"
    expect bad_flags_closed.errno to be EINVAL
    set bad_flags_closed_nil to SimFdTable.table_dup3(closed.table, a.fd, 2, nothing)
    expect bad_flags_closed_nil.ok to be no
    expect bad_flags_closed_nil.reason to be "bad_flags"
    expect bad_flags_closed_nil.errno to be EINVAL
    set out_of_range_bad_flags to SimFdTable.table_dup3(closed.table, 99, 2, 7)
    expect out_of_range_bad_flags.ok to be no
    expect out_of_range_bad_flags.reason to be "bad_flags"
    expect out_of_range_bad_flags.errno to be EINVAL
    set t1 to SimFdTable.table_new(8)
    set sandboxed to SimFdTable.table_open(t1, "/sandbox/a", O_RDWR + O_CREAT)
    set rooted to SimFdTable.table_set_root(sandboxed.table, "/sandbox")
    expect rooted.ok to be yes
    set revoked_bad_flags to SimFdTable.table_dup3(rooted.table, sandboxed.fd, 2, 7)
    expect revoked_bad_flags.ok to be no
    expect revoked_bad_flags.reason to be "bad_flags"
    expect revoked_bad_flags.errno to be EINVAL
    set revoked_good_flags to SimFdTable.table_dup3(rooted.table, sandboxed.fd, 2, O_CLOEXEC)
    expect revoked_good_flags.ok to be no
    expect revoked_good_flags.reason to be "path_changed"
    expect revoked_good_flags.errno to be EACCES
end

test "fd-table-dup: path predicates reject ASCII controls and bounded malformed inputs directly"
    import SimFdTable
    import SimFdTableTestHooks
    for each ctrl in [0, 1, 9, 10, 13, 31, 127]
        expect SimFdTable.path_has_forbidden_unicode([47, 97, ctrl, 98]) to be yes
        expect SimFdTable.unicode_forbidden(ctrl) to be yes
    end
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 32, 98]) to be no
    expect SimFdTable.unicode_forbidden(32) to be no
    expect SimFdTable.unicode_forbidden(126) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, 92, 98]) to be no
    expect SimFdTable.path_has_forbidden_unicode([47, 97, nothing]) to be yes
    expect SimFdTable.path_has_backslash([47, 97, 92, 98]) to be yes
    expect SimFdTable.path_has_backslash("bad") to be yes
    expect SimFdTable.path_has_backslash(nothing) to be yes
    expect SimFdTable.path_has_backslash([47, 97, 256]) to be yes
    expect SimFdTable.path_has_backslash([47, 97, nothing]) to be yes
    set huge to []
    set i to 0
    while i < MAX_PATH + 1
        set huge to push(huge, 97)
        set i to i + 1
    end
    expect SimFdTable.path_has_backslash(huge) to be yes
    expect SimFdTable.path_has_dot_segment(huge) to be yes
    expect SimFdTable.path_has_forbidden_unicode(huge) to be yes
end

test "fd-table-dup: dot-segment predicate rejects backslash and mixed separators"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/a\\..\\b")) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("..\\")) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/..\\a")) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/a\\../b")) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/a\\..")) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("\\..\\")) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/a\\b")) to be yes
    expect SimFdTable.path_has_dot_segment(nothing) to be yes
    expect SimFdTable.path_has_dot_segment([47, 97, nothing]) to be yes
    expect SimFdTable.path_has_dot_segment(bytes_from_text("/a/b")) to be no
    expect SimFdTable.path_valid("/a\\..\\b") to be no
    expect SimFdTable.path_valid("/a\\b") to be no
end

test "fd-table-dup: counter_add clamps negative corrupt counters and rejects NaN Infinity and fractions"
    import SimFdTable
    import SimFdTableTestHooks
    expect SimFdTable.counter_add(0 - 1, 5) to be 0
    expect SimFdTable.counter_add(0 - MAX_BYTES, 1) to be 0
    expect SimFdTable.counter_add(0 - 5, 0 - 3) to be 0
    expect SimFdTable.counter_inc(0 - 1) to be 0
    expect SimFdTable.counter_add(7, "NaN") to be 7
    expect SimFdTable.counter_add(7, "Infinity") to be 7
    expect SimFdTable.counter_add("NaN", 5) to be 5
    expect SimFdTable.counter_add("Infinity", 5) to be 5
    expect SimFdTable.counter_add(nothing, 5) to be 5
    expect SimFdTable.counter_add(7, nothing) to be 7
    expect SimFdTable.counter_add(7, 1.5) to be 7
    expect SimFdTable.counter_add(0 - 1, MAX_BYTES) to be 0
    expect SimFdTable.counter_add(MAX_BYTES, 0 - MAX_BYTES) to be 0
end

test "fd-table-dup: root prefix handling rejects root symlink and mount records without containment bypass"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set root_pol to SimFdTable.path_policy_check(t, "/")
    expect root_pol.ok to be yes
    expect root_pol.path to be "/"
    set root_link to SimFdTable.table_add_symlink(t, "/", "/sandbox")
    expect root_link.ok to be no
    expect root_link.reason to be "bad_path"
    expect root_link.errno to be EINVAL
    expect length(root_link.table.symlinks) to be 0
    expect root_link.table.policy_epoch to be 0
    expect SimFdTable.table_generation(root_link.table) to be 0
    set root_mount to SimFdTable.table_add_mount(t, "/", "/sandbox")
    expect root_mount.ok to be no
    expect root_mount.reason to be "bad_path"
    expect root_mount.errno to be EINVAL
    expect length(root_mount.table.mounts) to be 0
    expect root_mount.table.policy_epoch to be 0
    expect SimFdTable.table_generation(root_mount.table) to be 0
    set child_link to SimFdTable.table_add_symlink(t, "/link", "/")
    expect child_link.ok to be yes
    set link_pol to SimFdTable.path_policy_check(child_link.table, "/link/child")
    expect link_pol.ok to be no
    expect link_pol.reason to be "symlink"
    expect link_pol.errno to be ELOOP
    set child_mount to SimFdTable.table_add_mount(t, "/mnt", "/")
    expect child_mount.ok to be yes
    set mount_pol to SimFdTable.path_policy_check(child_mount.table, "/mnt/sub/file")
    expect mount_pol.ok to be yes
    expect mount_pol.path to be "/sub/file"
    set rooted to SimFdTable.table_set_root(t, "/sandbox")
    expect rooted.ok to be yes
    set rooted_bad_link to SimFdTable.table_add_symlink(rooted.table, "/", "/sandbox/target")
    expect rooted_bad_link.ok to be no
    expect rooted_bad_link.reason to be "bad_path"
    expect rooted_bad_link.errno to be EINVAL
    set rooted_bad_mount to SimFdTable.table_add_mount(rooted.table, "/", "/sandbox/target")
    expect rooted_bad_mount.ok to be no
    expect rooted_bad_mount.reason to be "bad_path"
    expect rooted_bad_mount.errno to be EINVAL
    set forged_link to SimFdTable.table_new(4)
    set forged_link.symlinks to [{path: "/", target: "/etc"}]
    set forged_link_pol to SimFdTable.path_policy_check(forged_link, "/etc/passwd")
    expect forged_link_pol.ok to be no
    expect forged_link_pol.reason to be "bad_table"
    expect forged_link_pol.errno to be EINVAL
    expect SimFdTable.table_get(forged_link, 0).reason to be "bad_table"
    set forged_mount to SimFdTable.table_new(4)
    set forged_mount.mounts to [{path: "/", target: "/etc"}]
    set forged_mount_pol to SimFdTable.path_policy_check(forged_mount, "/etc/passwd")
    expect forged_mount_pol.ok to be no
    expect forged_mount_pol.reason to be "bad_table"
    expect forged_mount_pol.errno to be EINVAL
    set opened to SimFdTable.table_open(t, "/root-file", O_RDWR + O_CREAT)
    expect opened.ok to be yes
end

test "fd-table-dup: sweep_cloexec handles shared OFDs last-reference close stale views and counter saturation"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set o to SimFdTable.table_open(t0, "/shared", O_RDWR + O_CREAT)
    expect o.ok to be yes
    set d to SimFdTable.table_dup(o.table, o.fd)
    expect d.ok to be yes
    set t to d.table
    set clo to SimFdTable.table_set_cloexec(t, o.fd, yes)
    expect clo.ok to be yes
    set gen0 to SimFdTable.table_generation(clo.table)
    set swept1 to SimFdTable.table_sweep_cloexec(clo.table)
    expect swept1.ok to be yes
    expect swept1.closed to be 1
    expect swept1.table.close_count to be 1
    expect SimFdTable.table_open_count(swept1.table) to be 1
    expect SimFdTable.table_ofd_count(swept1.table) to be 1
    expect swept1.table.slots[o.fd] to be nothing
    expect swept1.table.slots[d.fd] is not nothing to be yes
    expect SimFdTable.table_get(swept1.table, d.fd).ofd.refs to be 1
    expect swept1.table.ofds[o.ofd_id].open to be yes
    expect SimFdTable.table_generation(swept1.table) to be gen0 + 1
    set clo2 to SimFdTable.table_set_cloexec(swept1.table, d.fd, yes)
    set gen1 to SimFdTable.table_generation(clo2.table)
    set swept2 to SimFdTable.table_sweep_cloexec(clo2.table)
    expect swept2.ok to be yes
    expect swept2.closed to be 1
    expect swept2.table.close_count to be 2
    expect SimFdTable.table_open_count(swept2.table) to be 0
    expect SimFdTable.table_ofd_count(swept2.table) to be 0
    expect swept2.table.ofds[o.ofd_id].open to be no
    expect swept2.table.ofds[o.ofd_id].refs to be 0
    expect length(swept2.table.free_ofd_ids) to be 1
    expect SimFdTable.table_generation(swept2.table) to be gen1 + 1

    set t1 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t1, "/pair", O_RDWR + O_CREAT)
    set dup to SimFdTable.table_dup(a.table, a.fd)
    set ac to SimFdTable.table_set_cloexec(dup.table, a.fd, yes)
    set dc to SimFdTable.table_set_cloexec(ac.table, dup.fd, yes)
    expect dc.ok to be yes
    set gen_pair to SimFdTable.table_generation(dc.table)
    set swept_pair to SimFdTable.table_sweep_cloexec(dc.table)
    expect swept_pair.ok to be yes
    expect swept_pair.closed to be 2
    expect swept_pair.table.close_count to be 2
    expect SimFdTable.table_open_count(swept_pair.table) to be 0
    expect SimFdTable.table_ofd_count(swept_pair.table) to be 0
    expect swept_pair.table.ofds[a.ofd_id].refs to be 0
    expect swept_pair.table.ofds[a.ofd_id].open to be no
    expect SimFdTable.table_generation(swept_pair.table) to be gen_pair + 2

    set t2 to SimFdTable.table_new(4)
    set so to SimFdTable.table_open(t2, "/stale", O_RDWR + O_CREAT + O_CLOEXEC)
    set snap to SimFdTable.table_view(so.table)
    set gen_stale to SimFdTable.table_generation(so.table)
    set stale_sweep to SimFdTable.table_sweep_cloexec(snap)
    expect stale_sweep.ok to be no
    expect stale_sweep.reason to be "stale_snapshot"
    expect stale_sweep.errno to be EACCES
    expect stale_sweep.closed to be 0
    expect stale_sweep.table.slots[so.fd].cloexec to be yes
    expect SimFdTable.table_generation(stale_sweep.table) to be gen_stale

    set t3 to SimFdTable.table_new(4)
    set sat_o to SimFdTable.table_open(t3, "/sat", O_RDWR + O_CREAT + O_CLOEXEC)
    set sat to sat_o.table
    set sat.close_count to MAX_BYTES
    set gen_sat to SimFdTable.table_generation(sat)
    set overflow_sweep to SimFdTable.table_sweep_cloexec(sat)
    expect overflow_sweep.ok to be no
    expect overflow_sweep.reason to be "counter_overflow"
    expect overflow_sweep.errno to be EINVAL
    expect overflow_sweep.closed to be 0
    expect overflow_sweep.table.close_count to be MAX_BYTES
    expect SimFdTable.table_open_count(overflow_sweep.table) to be 1
    expect SimFdTable.table_generation(overflow_sweep.table) to be gen_sat

    set t4 to SimFdTable.table_new(4)
    set f1 to SimFdTable.table_open(t4, "/f1", O_RDWR + O_CREAT + O_CLOEXEC)
    set f2 to SimFdTable.table_open(f1.table, "/f2", O_RDWR + O_CREAT + O_CLOEXEC)
    set fault_tbl to SimFdTableTestHooks.table_fault_inject(f2.table, "sweep_close_partial_fail").table
    set fault_sweep to SimFdTable.table_sweep_cloexec(fault_tbl)
    expect fault_sweep.ok to be no
    expect fault_sweep.reason to be "fault_sweep_close_partial"
    expect fault_sweep.errno to be EIO
    expect fault_sweep.closed to be 0
    expect fault_sweep.table.fault_next to be ""
    expect fault_sweep.table.close_count to be 0
    expect SimFdTable.table_open_count(fault_sweep.table) to be 2
    expect fault_sweep.table.slots[f1.fd].cloexec to be yes
    expect fault_sweep.table.slots[f2.fd].cloexec to be yes
end

test "fd-table-dup: shared OFD status flags remain visible through duplicates and drive append placement"
    import SimFdTable
    import SimSyscall
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t0, "/append/shared", O_RDWR + O_CREAT, 6)
    expect o.ok to be yes
    set d to SimFdTable.table_dup(o.table, o.fd)
    expect d.ok to be yes
    set t to d.table
    expect SimFdTable.table_get(t, o.fd).ofd.append to be no
    expect SimFdTable.table_get(t, d.fd).ofd.append to be no
    set setapp to SimFdTable.table_set_status_flags(t, o.fd, O_APPEND)
    expect setapp.ok to be yes
    expect SimFdTable.flag_set(setapp.flags, O_APPEND) to be yes
    expect SimFdTable.table_get(setapp.table, o.fd).ofd.append to be yes
    expect SimFdTable.table_get(setapp.table, d.fd).ofd.append to be yes
    expect SimFdTable.flag_set(SimFdTable.table_get(setapp.table, d.fd).ofd.flags, O_APPEND) to be yes
    set w1 to SimFdTable.table_write(setapp.table, o.fd, 2)
    expect w1.ok to be yes
    expect w1.offset to be 8
    expect w1.table.ofds[o.ofd_id].size to be 8
    expect SimFdTable.table_offset(w1.table, d.fd) to be 8
    set clrapp to SimFdTable.table_set_status_flags(w1.table, d.fd, 0)
    expect clrapp.ok to be yes
    expect SimFdTable.flag_set(clrapp.flags, O_APPEND) to be no
    expect SimFdTable.table_get(clrapp.table, o.fd).ofd.append to be no
    expect SimFdTable.table_get(clrapp.table, d.fd).ofd.append to be no
    set seek0 to SimFdTable.table_lseek(clrapp.table, o.fd, 0, SEEK_SET)
    expect seek0.ok to be yes
    set w2 to SimFdTable.table_write(seek0.table, d.fd, 1)
    expect w2.ok to be yes
    expect w2.offset to be 1
    expect w2.table.ofds[o.ofd_id].size to be 8
    set setapp_dup to SimFdTable.table_set_status_flags(w2.table, d.fd, O_APPEND)
    expect setapp_dup.ok to be yes
    expect SimFdTable.table_get(setapp_dup.table, o.fd).ofd.append to be yes
    set w3 to SimFdTable.table_write(setapp_dup.table, o.fd, 3)
    expect w3.ok to be yes
    expect w3.offset to be 11
    expect w3.table.ofds[o.ofd_id].size to be 11
    expect SimFdTable.table_offset(w3.table, d.fd) to be 11

    set sys to SimSyscall.state_new_ready(205)
    set p to SimSyscall.state_write_text(sys, USER_BASE, "/etc/sharedfl")
    set sys to p.state
    set so to SimSyscall.syscall_invoke(sys, SYS_OPEN, [USER_BASE, 10, O_RDWR + O_CREAT])
    expect so.ok to be yes
    set f0 to so.result
    set dup_res to SimSyscall.syscall_invoke(so.state, SYS_DUP, [f0])
    expect dup_res.ok to be yes
    set f1 to dup_res.result
    expect f1 is not f0 to be yes
    set sf to SimSyscall.syscall_invoke(dup_res.state, SYS_FCNTL, [f0, F_SETFL, O_RDONLY + O_APPEND])
    expect sf.ok to be yes
    set gf0 to SimSyscall.syscall_invoke(sf.state, SYS_FCNTL, [f0, F_GETFL, 0])
    expect gf0.ok to be yes
    expect SimFdTable.flag_set(gf0.result, O_APPEND) to be yes
    set gf1 to SimSyscall.syscall_invoke(sf.state, SYS_FCNTL, [f1, F_GETFL, 0])
    expect gf1.ok to be yes
    expect SimFdTable.flag_set(gf1.result, O_APPEND) to be yes
    set cf to SimSyscall.syscall_invoke(sf.state, SYS_FCNTL, [f1, F_SETFL, O_RDONLY])
    expect cf.ok to be yes
    set cg0 to SimSyscall.syscall_invoke(cf.state, SYS_FCNTL, [f0, F_GETFL, 0])
    expect cg0.ok to be yes
    expect SimFdTable.flag_set(cg0.result, O_APPEND) to be no
    set cg1 to SimSyscall.syscall_invoke(cf.state, SYS_FCNTL, [f1, F_GETFL, 0])
    expect cg1.ok to be yes
    expect SimFdTable.flag_set(cg1.result, O_APPEND) to be no
end

test "fd-table-dup: F_SETFD rejects malformed arguments and only accepts zero or FD_CLOEXEC"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(206)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/etc/fcntlfd")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDWR + O_CREAT])
    expect o.ok to be yes
    set fd to o.result
    set base to o.state
    set base_gen to SimFdTable.table_generation(base.fd_table)
    set bad_args to [nothing, "", "1", yes, no, 1.5, 0 - 0.5, 0 - 1, 2, 3, 7, O_CLOEXEC, FD_CLOEXEC + 2, 1e308, 0 - 1e308, MAX_BYTES + 1]
    for each bad in bad_args
        set res to SimSyscall.syscall_invoke(base, SYS_FCNTL, [fd, F_SETFD, bad])
        expect res.ok to be no
        expect res.errno to be EINVAL
        expect res.reason to be "bad_args"
        expect SimFdTable.table_generation(res.state.fd_table) to be base_gen
        expect SimFdTable.table_get(res.state.fd_table, fd).slot.cloexec to be no
        set gfd to SimSyscall.syscall_invoke(res.state, SYS_FCNTL, [fd, F_GETFD, 0])
        expect gfd.ok to be yes
        expect gfd.result to be 0
    end
    set setflag to SimSyscall.syscall_invoke(base, SYS_FCNTL, [fd, F_SETFD, FD_CLOEXEC])
    expect setflag.ok to be yes
    expect setflag.result to be 0
    expect SimFdTable.table_get(setflag.state.fd_table, fd).slot.cloexec to be yes
    expect SimSyscall.syscall_invoke(setflag.state, SYS_FCNTL, [fd, F_GETFD, 0]).result to be FD_CLOEXEC
    set clearflag to SimSyscall.syscall_invoke(setflag.state, SYS_FCNTL, [fd, F_SETFD, 0])
    expect clearflag.ok to be yes
    expect SimFdTable.table_get(clearflag.state.fd_table, fd).slot.cloexec to be no
    expect SimSyscall.syscall_invoke(clearflag.state, SYS_FCNTL, [fd, F_GETFD, 0]).result to be 0
    set badclear to SimSyscall.syscall_invoke(setflag.state, SYS_FCNTL, [fd, F_SETFD, "NaN"])
    expect badclear.ok to be no
    expect badclear.errno to be EINVAL
    expect badclear.reason to be "bad_args"
    expect SimFdTable.table_get(badclear.state.fd_table, fd).slot.cloexec to be yes
end

test "fd-table-dup: NaN and Infinity special tokens are rejected across table counters lseek and fd entry points"
    import SimFdTable
    import SimFdTableTestHooks
    set specs to ["NaN", "+Infinity", "-Infinity"]
    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/special", O_RDWR + O_CREAT, 10)
    expect opened.ok to be yes
    set t to opened.table
    set base_gen to SimFdTable.table_generation(t)
    for each spec in specs
        expect SimFdTable.is_finite_number(spec) to be no
        expect SimFdTable.is_whole_number(spec) to be no
        expect SimFdTable.valid_integer(spec, 0, MAX_BYTES) to be no
        set nt to SimFdTable.table_new(spec)
        expect nt.ok to be no
        expect nt.reason to be "bad_limit"
        expect nt.errno to be EINVAL
        set gd to SimFdTable.table_get(t, spec)
        expect gd.ok to be no
        expect gd.reason to be "bad_fd"
        expect gd.errno to be EBADF
        set dm to SimFdTable.table_dup_min(t, opened.fd, spec)
        expect dm.ok to be no
        expect dm.reason to be "bad_min_fd"
        expect dm.errno to be EINVAL
        set al to SimFdTable.table_alloc_slot(t, spec)
        expect al.ok to be no
        expect al.reason to be "bad_min_fd"
        expect al.errno to be EINVAL
        set osize to SimFdTable.table_open_sized(t, "/bad", O_RDWR + O_CREAT, spec)
        expect osize.ok to be no
        expect osize.reason to be "bad_size"
        expect osize.errno to be EINVAL
        set okind to SimFdTable.table_open_kind(t, "/bad", O_RDWR, "file", spec)
        expect okind.ok to be no
        expect okind.reason to be "bad_size"
        expect okind.errno to be EINVAL
        set addofd to SimFdTable.table_add_ofd(t, "file", "/bad2", O_RDWR + O_CREAT, spec)
        expect addofd.ok to be no
        expect addofd.reason to be "bad_size"
        expect addofd.errno to be EINVAL
        set sy to SimFdTable.table_sync_file(t, "/special", spec)
        expect sy.ok to be no
        expect sy.reason to be "bad_size"
        expect sy.errno to be EINVAL
        set rd to SimFdTable.table_read(t, opened.fd, spec)
        expect rd.ok to be no
        expect rd.reason to be "bad_length"
        expect rd.errno to be EINVAL
        set wr to SimFdTable.table_write(t, opened.fd, spec)
        expect wr.ok to be no
        expect wr.reason to be "bad_length"
        expect wr.errno to be EINVAL
        set adv to SimFdTable.table_advance_read(t, opened.fd, spec)
        expect adv.ok to be no
        expect adv.reason to be "bad_length"
        expect adv.errno to be EINVAL
        set so to SimFdTable.table_set_offset(t, opened.fd, spec)
        expect so.ok to be no
        expect so.reason to be "bad_offset"
        expect so.errno to be EINVAL
        set ls to SimFdTable.table_lseek(t, opened.fd, spec, SEEK_SET)
        expect ls.ok to be no
        expect ls.reason to be "bad_offset"
        expect ls.errno to be EINVAL
        set lsc to SimFdTable.table_lseek(t, opened.fd, 0, spec)
        expect lsc.ok to be no
        expect lsc.reason to be "bad_whence"
        expect lsc.errno to be EINVAL
        set sf to SimFdTable.table_set_status_flags(t, opened.fd, spec)
        expect sf.ok to be no
        expect sf.reason to be "bad_flags"
        expect sf.errno to be EINVAL
        set mf to SimFdTable.table_dup_min_flags(t, opened.fd, 2, spec)
        expect mf.ok to be no
        expect mf.reason to be "bad_flags"
        expect mf.errno to be EINVAL
        set d3f to SimFdTable.table_dup3(t, opened.fd, 2, spec)
        expect d3f.ok to be no
        expect d3f.reason to be "bad_flags"
        expect d3f.errno to be EINVAL
        expect SimFdTable.counter_add(7, spec) to be 7
        expect SimFdTable.counter_add(spec, 5) to be 5
        expect SimFdTable.counter_try_add(1, spec).ok to be no
        expect SimFdTable.counter_try_add(1, spec).reason to be "bad_counter"
        expect SimFdTable.counter_try_add(spec, 1).ok to be no
        expect SimFdTable.counter_try_add(spec, 1).reason to be "bad_counter"
    end
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_refs(t, opened.fd) to be 1
    expect SimFdTable.table_offset(t, opened.fd) to be 0
    expect SimFdTable.table_generation(t) to be base_gen
end

test "fd-table-dup: CAS snapshot semantics reject malformed generations and stale views without mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    set b to SimFdTable.table_open(a.table, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set snap to SimFdTable.table_view(t)
    set gen0 to SimFdTable.table_generation(t)
    set bad_gens to [nothing, "", "0", "NaN", "+Infinity", "-Infinity", yes, no, 1.5, 0 - 0.5, 0 - 1, MAX_BYTES + 1, 1e308, 0 - 1e308]
    for each bad in bad_gens
        set c1 to SimFdTable.table_close_cas(t, a.fd, bad)
        expect c1.ok to be no
        expect c1.reason to be "bad_generation"
        expect c1.errno to be EINVAL
        expect SimFdTable.table_generation(c1.table) to be gen0
        expect SimFdTable.table_open_count(c1.table) to be 2
        set c2 to SimFdTable.table_dup2_cas(t, a.fd, b.fd, bad)
        expect c2.ok to be no
        expect c2.reason to be "bad_generation"
        expect c2.errno to be EINVAL
        expect SimFdTable.table_generation(c2.table) to be gen0
        expect SimFdTable.table_get(c2.table, b.fd).entry.path to be "/b"
        set c3 to SimFdTable.table_dup3_cas(t, a.fd, 4, O_CLOEXEC, bad)
        expect c3.ok to be no
        expect c3.reason to be "bad_generation"
        expect c3.errno to be EINVAL
        expect SimFdTable.table_generation(c3.table) to be gen0
        expect c3.table.slots[4] to be nothing
    end
    set stale_view_close to SimFdTable.table_close_cas(snap, a.fd, gen0)
    expect stale_view_close.ok to be no
    expect stale_view_close.reason to be "stale_snapshot"
    expect stale_view_close.errno to be EACCES
    expect SimFdTable.table_generation(stale_view_close.table) to be gen0
    set stale_view_dup2 to SimFdTable.table_dup2_cas(snap, a.fd, b.fd, gen0)
    expect stale_view_dup2.ok to be no
    expect stale_view_dup2.reason to be "stale_snapshot"
    expect stale_view_dup2.errno to be EACCES
    set stale_view_dup3 to SimFdTable.table_dup3_cas(snap, a.fd, 4, O_CLOEXEC, gen0)
    expect stale_view_dup3.ok to be no
    expect stale_view_dup3.reason to be "stale_snapshot"
    expect stale_view_dup3.errno to be EACCES
    set ok_close to SimFdTable.table_close_cas(t, a.fd, gen0)
    expect ok_close.ok to be yes
    expect SimFdTable.table_generation(ok_close.table) to be gen0 + 1
    set stale_again to SimFdTable.table_close_cas(ok_close.table, b.fd, gen0)
    expect stale_again.ok to be no
    expect stale_again.reason to be "stale_generation"
    expect stale_again.errno to be 116
    expect SimFdTable.table_generation(stale_again.table) to be gen0 + 1
    expect SimFdTable.table_get(stale_again.table, b.fd).ok to be yes
    set stale_snap_after to SimFdTable.table_get(snap, a.fd)
    expect stale_snap_after.ok to be no
    expect stale_snap_after.reason to be "stale_snapshot"
    expect stale_snap_after.errno to be EACCES
end

test "syscall/fd-table integration: dup family syscall audit counters overflow atomically"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(510)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/counters")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 13, O_RDWR + O_CREAT])
    expect o.ok to be yes
    set s to o.state

    set b1 to s
    set b1.dup_calls to MAX_BYTES
    set g1 to SimFdTable.table_generation(b1.fd_table)
    set r1 to SimSyscall.syscall_invoke(b1, SYS_DUP, [3])
    expect r1.ok to be no
    expect r1.errno to be EINVAL
    expect r1.reason to be "counter_overflow"
    expect r1.state.dup_calls to be MAX_BYTES
    expect r1.state.fd_table.slots[4] to be nothing
    expect SimFdTable.table_generation(r1.state.fd_table) to be g1
    expect SimFdTable.table_refs(r1.state.fd_table, 3) to be 1
    set near_dup to s
    set near_dup.dup_calls to MAX_BYTES - 1
    set ok_dup to SimSyscall.syscall_invoke(near_dup, SYS_DUP, [3])
    expect ok_dup.ok to be yes
    expect ok_dup.result to be 4
    expect ok_dup.state.dup_calls to be MAX_BYTES

    set b2 to s
    set b2.dup2_calls to MAX_BYTES
    set r2 to SimSyscall.syscall_invoke(b2, SYS_DUP2, [3, 6])
    expect r2.ok to be no
    expect r2.errno to be EINVAL
    expect r2.reason to be "counter_overflow"
    expect r2.state.dup2_calls to be MAX_BYTES
    expect r2.state.fd_table.slots[6] to be nothing
    expect SimFdTable.table_generation(r2.state.fd_table) to be g1
    set near_dup2 to s
    set near_dup2.dup2_calls to MAX_BYTES - 1
    set ok_dup2 to SimSyscall.syscall_invoke(near_dup2, SYS_DUP2, [3, 6])
    expect ok_dup2.ok to be yes
    expect ok_dup2.result to be 6
    expect ok_dup2.state.dup2_calls to be MAX_BYTES

    set b3 to s
    set b3.dup3_calls to MAX_BYTES
    set r3 to SimSyscall.syscall_invoke(b3, SYS_DUP3, [3, 7, O_CLOEXEC])
    expect r3.ok to be no
    expect r3.errno to be EINVAL
    expect r3.reason to be "counter_overflow"
    expect r3.state.dup3_calls to be MAX_BYTES
    expect r3.state.fd_table.slots[7] to be nothing
    expect SimFdTable.table_generation(r3.state.fd_table) to be g1
    set near_dup3 to s
    set near_dup3.dup3_calls to MAX_BYTES - 1
    set ok_dup3 to SimSyscall.syscall_invoke(near_dup3, SYS_DUP3, [3, 7, O_CLOEXEC])
    expect ok_dup3.ok to be yes
    expect ok_dup3.result to be 7
    expect ok_dup3.state.dup3_calls to be MAX_BYTES
    expect ok_dup3.state.fd_table.slots[7].cloexec to be yes

    set bf to s
    set bf.fcntl_calls to MAX_BYTES
    set rf to SimSyscall.syscall_invoke(bf, SYS_FCNTL, [3, F_DUPFD, 8])
    expect rf.ok to be no
    expect rf.errno to be EINVAL
    expect rf.reason to be "counter_overflow"
    expect rf.state.fcntl_calls to be MAX_BYTES
    expect rf.state.fd_table.slots[8] to be nothing
    expect SimFdTable.table_generation(rf.state.fd_table) to be g1
    set near_fcntl to s
    set near_fcntl.fcntl_calls to MAX_BYTES - 1
    set ok_fcntl to SimSyscall.syscall_invoke(near_fcntl, SYS_FCNTL, [3, F_DUPFD_CLOEXEC, 8])
    expect ok_fcntl.ok to be yes
    expect ok_fcntl.result to be 8
    expect ok_fcntl.state.fcntl_calls to be MAX_BYTES
    expect ok_fcntl.state.fd_table.slots[8].cloexec to be yes

    set be to s
    set be.exec_calls to MAX_BYTES
    set re to SimSyscall.syscall_invoke(be, SYS_EXEC, [])
    expect re.ok to be no
    expect re.errno to be EINVAL
    expect re.reason to be "counter_overflow"
    expect re.state.exec_calls to be MAX_BYTES
    expect SimFdTable.table_generation(re.state.fd_table) to be g1
    expect SimFdTable.table_get(re.state.fd_table, 3).ok to be yes

    set clo to SimSyscall.syscall_invoke(s, SYS_FCNTL, [3, F_SETFD, FD_CLOEXEC])
    expect clo.ok to be yes
    set sc to clo.state
    set sc.closed_fds to MAX_BYTES
    set sc_gen to SimFdTable.table_generation(sc.fd_table)
    set ex_over to SimSyscall.syscall_invoke(sc, SYS_EXEC, [])
    expect ex_over.ok to be no
    expect ex_over.errno to be EINVAL
    expect ex_over.reason to be "counter_overflow"
    expect ex_over.state.exec_calls to be sc.exec_calls
    expect ex_over.state.closed_fds to be MAX_BYTES
    expect SimFdTable.table_generation(ex_over.state.fd_table) to be sc_gen
    expect SimFdTable.table_get(ex_over.state.fd_table, 3).slot.cloexec to be yes
    set sc2 to clo.state
    set sc2.closed_fds to MAX_BYTES - 1
    set ex_ok to SimSyscall.syscall_invoke(sc2, SYS_EXEC, [])
    expect ex_ok.ok to be yes
    expect ex_ok.state.closed_fds to be MAX_BYTES
    expect ex_ok.state.exec_closed to be 1
    expect SimFdTable.table_get(ex_ok.state.fd_table, 3).ok to be no

    set sx to SimSyscall.state_new_ready(511)
    set sx.exits to MAX_BYTES
    set exr to SimSyscall.syscall_invoke(sx, SYS_EXIT, [9])
    expect exr.ok to be no
    expect exr.errno to be EINVAL
    expect exr.reason to be "counter_overflow"
    expect exr.state.exits to be MAX_BYTES
    expect exr.state.exit_calls to be 0
    expect exr.state.state to be "running"
    expect exr.state.exit_code to be 0
    set sx2 to SimSyscall.state_new_ready(512)
    set sx2.yields to MAX_BYTES
    set yr to SimSyscall.syscall_invoke(sx2, SYS_YIELD, [])
    expect yr.ok to be no
    expect yr.errno to be EINVAL
    expect yr.reason to be "counter_overflow"
    expect yr.state.yields to be MAX_BYTES
    expect yr.state.yield_calls to be 0
    set sx3 to SimSyscall.state_new_ready(513)
    set sx3.getpid_calls to MAX_BYTES
    set pr to SimSyscall.syscall_invoke(sx3, SYS_GETPID, [])
    expect pr.ok to be no
    expect pr.errno to be EINVAL
    expect pr.reason to be "counter_overflow"
    expect pr.state.getpid_calls to be MAX_BYTES
end

test "syscall-entry: audit counters bound dispatch and entry accounting atomically"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimSyscall.state_new_ready(520)
    set base_audit to length(base.audit)

    set ss to base
    set ss.syscalls to MAX_BYTES
    set sr to SimSyscall.dispatch(ss, SYS_GETPID, [])
    expect sr.ok to be no
    expect sr.errno to be EINVAL
    expect sr.reason to be "counter_overflow"
    expect sr.state.syscalls to be MAX_BYTES
    expect sr.state.getpid_calls to be 0
    expect length(sr.state.audit) to be base_audit
    expect sr.state.last_number to be base.last_number

    set sn to base
    set sn.syscalls to MAX_BYTES - 1
    set nr to SimSyscall.dispatch(sn, SYS_GETPID, [])
    expect nr.ok to be yes
    expect nr.state.syscalls to be MAX_BYTES
    expect nr.state.getpid_calls to be 1
    expect length(nr.state.audit) to be base_audit + 1

    set sc to base
    set sc_counts to SimFdTable.list_set(sc.counts, SYS_GETPID, MAX_BYTES)
    set sc.counts to sc_counts
    set cr to SimSyscall.dispatch(sc, SYS_GETPID, [])
    expect cr.ok to be no
    expect cr.errno to be EINVAL
    expect cr.reason to be "counter_overflow"
    expect cr.state.syscalls to be base.syscalls
    expect cr.state.getpid_calls to be 0
    expect SimSyscall.syscall_count(cr.state, SYS_GETPID) to be MAX_BYTES
    expect length(cr.state.audit) to be base_audit

    set su to base
    set su.unknown to MAX_BYTES
    set ur to SimSyscall.dispatch(su, 999, [])
    expect ur.ok to be no
    expect ur.errno to be EINVAL
    expect ur.reason to be "counter_overflow"
    expect ur.state.unknown to be MAX_BYTES
    expect ur.state.syscalls to be base.syscalls
    expect length(ur.state.audit) to be base_audit

    set se to base
    set se.errors to MAX_BYTES
    set se_gen to SimFdTable.table_generation(se.fd_table)
    set er to SimSyscall.dispatch(se, SYS_CLOSE, [99])
    expect er.ok to be no
    expect er.errno to be EINVAL
    expect er.reason to be "counter_overflow"
    expect er.state.errors to be MAX_BYTES
    expect er.state.close_calls to be base.close_calls
    expect er.state.syscalls to be base.syscalls
    expect SimFdTable.table_generation(er.state.fd_table) to be se_gen
    expect length(er.state.audit) to be base_audit

    set sec to base
    set sec_counts to SimFdTable.list_set(sec.errno_counts, EINVAL, MAX_BYTES)
    set sec.errno_counts to sec_counts
    set wr to SimSyscall.dispatch(sec, SYS_WRITE, [1, USER_BASE, 0 - 1])
    expect wr.ok to be no
    expect wr.errno to be EINVAL
    expect wr.reason to be "counter_overflow"
    expect wr.state.errors to be base.errors
    expect wr.state.write_calls to be base.write_calls
    expect wr.state.syscalls to be base.syscalls
    expect SimSyscall.errno_count(wr.state, EINVAL) to be MAX_BYTES
    expect length(wr.state.errno_log) to be 0
    expect length(wr.state.audit) to be base_audit

    set f to SimSyscall.frame_with_syscall(SYS_GETPID, [])
    set se1 to base
    set se1.entries to MAX_BYTES
    set e1 to SimSyscall.entry(se1, f)
    expect e1.ok to be no
    expect e1.errno to be EINVAL
    expect e1.reason to be "counter_overflow"
    expect e1.state.entries to be MAX_BYTES
    expect e1.state.returns to be 0
    expect e1.state.syscalls to be 0
    expect e1.state.getpid_calls to be 0

    set sx to SimSyscall.state_new_ready(521)
    set ex0 to SimSyscall.syscall_invoke(sx, SYS_EXIT, [0])
    set sed to ex0.state
    set sed.denied to MAX_BYTES
    set de to SimSyscall.entry(sed, f)
    expect de.ok to be no
    expect de.reason to be "counter_overflow"
    expect de.state.denied to be MAX_BYTES
    expect de.state.entries to be 0

    set sf to base
    set sf.faults to MAX_BYTES
    set badvec to SimSyscall.frame_with_syscall(SYS_GETPID, [])
    set badvec.vector to 0
    set fe to SimSyscall.entry(sf, badvec)
    expect fe.ok to be no
    expect fe.reason to be "counter_overflow"
    expect fe.state.faults to be MAX_BYTES
    expect fe.state.entries to be 0

    set sr2 to base
    set sr2.returns to MAX_BYTES
    set re to SimSyscall.entry(sr2, f)
    expect re.ok to be no
    expect re.reason to be "counter_overflow"
    expect re.state.returns to be MAX_BYTES
    expect re.state.entries to be 0
    expect re.state.syscalls to be 0
    expect re.state.getpid_calls to be 0
    expect re.state.faults to be 0
end

test "syscall-entry: dup dup3 fcntl and exec wrappers preserve state and translate errno"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(530)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/abi")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 8, O_RDWR + O_CREAT])
    expect o.ok to be yes
    expect o.result to be 3
    set s to o.state

    set f_dup3_ok to SimSyscall.frame_with_syscall(SYS_DUP3, [3, 7, O_CLOEXEC])
    set e_dup3 to SimSyscall.entry(s, f_dup3_ok)
    expect e_dup3.ok to be yes
    expect e_dup3.result to be 7
    expect e_dup3.frame.regs.rax to be 7
    expect e_dup3.state.entries to be 1
    expect e_dup3.state.returns to be 1
    expect e_dup3.state.dup3_calls to be 1
    expect SimFdTable.table_get(e_dup3.state.fd_table, 7).slot.cloexec to be yes
    expect SimFdTable.table_get(e_dup3.state.fd_table, 3).ofd.refs to be 2
    set s to e_dup3.state

    set gen_before to SimFdTable.table_generation(s.fd_table)
    set audit_before to length(s.audit)
    set err_before to s.errors
    set dup3_before to s.dup3_calls
    set bad_flags_frame to SimSyscall.frame_with_syscall(SYS_DUP3, [99, 2, 7])
    set bad_flags_res to SimSyscall.entry(s, bad_flags_frame)
    expect bad_flags_res.ok to be no
    expect bad_flags_res.errno to be EINVAL
    expect bad_flags_res.reason to be "bad_flags"
    expect bad_flags_res.frame.regs.rax to be -EINVAL
    expect bad_flags_res.state.dup3_calls to be dup3_before + 1
    expect bad_flags_res.state.errors to be err_before + 1
    expect length(bad_flags_res.state.audit) to be audit_before + 1
    expect SimFdTable.table_generation(bad_flags_res.state.fd_table) to be gen_before
    expect SimSyscall.audit_last(bad_flags_res.state).errno to be EINVAL
    expect SimSyscall.errno_count(bad_flags_res.state, EINVAL) to be 1

    set same_frame to SimSyscall.frame_with_syscall(SYS_DUP3, [99, 99, 0])
    set same_res to SimSyscall.entry(bad_flags_res.state, same_frame)
    expect same_res.ok to be no
    expect same_res.errno to be EBADF
    expect same_res.reason to be "bad_fd"
    expect same_res.frame.regs.rax to be -EBADF
    expect SimFdTable.table_generation(same_res.state.fd_table) to be gen_before
    expect SimSyscall.errno_count(same_res.state, EINVAL) to be 1
    expect SimSyscall.errno_count(same_res.state, EBADF) to be 1

    set badold_frame to SimSyscall.frame_with_syscall(SYS_DUP3, [99, 2, 0])
    set badold_res to SimSyscall.entry(same_res.state, badold_frame)
    expect badold_res.ok to be no
    expect badold_res.errno to be EBADF
    expect badold_res.reason to be "bad_fd"
    expect badold_res.frame.regs.rax to be -EBADF
    expect SimFdTable.table_generation(badold_res.state.fd_table) to be gen_before
    expect SimSyscall.errno_count(badold_res.state, EBADF) to be 2

    set s to badold_res.state
    set f_min to SimSyscall.frame_with_syscall(SYS_FCNTL, [3, F_DUPFD, 9])
    set min_res to SimSyscall.entry(s, f_min)
    expect min_res.ok to be yes
    expect min_res.result to be 9
    expect min_res.frame.regs.rax to be 9
    expect SimFdTable.table_get(min_res.state.fd_table, 9).slot.cloexec to be no
    expect SimFdTable.table_get(min_res.state.fd_table, 9).ofd.refs to be 3
    set f_minc to SimSyscall.frame_with_syscall(SYS_FCNTL, [3, F_DUPFD_CLOEXEC, 10])
    set minc_res to SimSyscall.entry(min_res.state, f_minc)
    expect minc_res.ok to be yes
    expect minc_res.result to be 10
    expect minc_res.frame.regs.rax to be 10
    expect SimFdTable.table_get(minc_res.state.fd_table, 10).slot.cloexec to be yes
    expect SimFdTable.table_get(minc_res.state.fd_table, 10).ofd.refs to be 4
    expect SimFdTable.table_get(minc_res.state.fd_table, 10).ofd.id to be SimFdTable.table_get(minc_res.state.fd_table, 3).ofd.id
    expect minc_res.state.fds[10].open to be yes
    expect minc_res.state.fds[10].cloexec to be yes

    set gen2 to SimFdTable.table_generation(minc_res.state.fd_table)
    set badmin_frame to SimSyscall.frame_with_syscall(SYS_FCNTL, [3, F_DUPFD, 300])
    set badmin_res to SimSyscall.entry(minc_res.state, badmin_frame)
    expect badmin_res.ok to be no
    expect badmin_res.errno to be EINVAL
    expect badmin_res.reason to be "bad_min_fd"
    expect SimFdTable.table_generation(badmin_res.state.fd_table) to be gen2
    set badfd_frame to SimSyscall.frame_with_syscall(SYS_FCNTL, [99, F_DUPFD, 9])
    set badfd_res to SimSyscall.entry(badmin_res.state, badfd_frame)
    expect badfd_res.ok to be no
    expect badfd_res.errno to be EBADF
    expect badfd_res.reason to be "bad_fd"
    expect SimFdTable.table_generation(badfd_res.state.fd_table) to be gen2
    set badcmd_frame to SimSyscall.frame_with_syscall(SYS_FCNTL, [3, 999, 0])
    set badcmd_res to SimSyscall.entry(badfd_res.state, badcmd_frame)
    expect badcmd_res.ok to be no
    expect badcmd_res.errno to be EINVAL
    expect badcmd_res.reason to be "bad_cmd"
    expect SimFdTable.table_generation(badcmd_res.state.fd_table) to be gen2
    set setfd_frame to SimSyscall.frame_with_syscall(SYS_FCNTL, [3, F_SETFD, FD_CLOEXEC])
    set setfd_res to SimSyscall.entry(badcmd_res.state, setfd_frame)
    expect setfd_res.ok to be yes
    expect SimFdTable.table_get(setfd_res.state.fd_table, 3).slot.cloexec to be yes
    set getfd_frame to SimSyscall.frame_with_syscall(SYS_FCNTL, [3, F_GETFD, 0])
    set getfd_res to SimSyscall.entry(setfd_res.state, getfd_frame)
    expect getfd_res.ok to be yes
    expect getfd_res.result to be FD_CLOEXEC

    set s to getfd_res.state
    set before_exp to minc_res.state
    set f_exec to SimSyscall.frame_with_syscall(SYS_EXEC, [])
    set ex_res to SimSyscall.entry(s, f_exec)
    expect ex_res.ok to be yes
    expect ex_res.result to be 0
    expect ex_res.state.exec_calls to be 1
    expect ex_res.state.exec_closed to be 3
    expect ex_res.state.closed_fds to be 3
    expect SimFdTable.table_get(ex_res.state.fd_table, 3).ok to be no
    expect SimFdTable.table_get(ex_res.state.fd_table, 7).ok to be no
    expect SimFdTable.table_get(ex_res.state.fd_table, 10).ok to be no
    expect SimFdTable.table_get(ex_res.state.fd_table, 9).ok to be yes
    expect SimFdTable.table_get(ex_res.state.fd_table, 9).ofd.refs to be 1
    expect ex_res.state.fds[3].open to be no
    expect ex_res.state.fds[7].open to be no
    expect ex_res.state.fds[10].open to be no
    expect ex_res.state.fds[9].open to be yes
    set ex_res2 to SimSyscall.entry(ex_res.state, f_exec)
    expect ex_res2.ok to be yes
    expect ex_res2.state.exec_closed to be 0
    expect ex_res2.state.closed_fds to be 3
    expect SimFdTable.table_get(ex_res2.state.fd_table, 9).ok to be yes
end


test "fd-table-dup: dup3 combined-invalid argument matrix enforces Linux precedence"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    set b to SimFdTable.table_open(a.table, "/b", O_RDWR + O_CREAT)
    set t to b.table
    set closed to SimFdTable.table_close(t, b.fd)
    expect closed.ok to be yes
    set t to closed.table
    set snapshot to SimFdTable.table_view(t)
    set gen0 to SimFdTable.table_generation(t)
    set bad_flags_list to [1, 7, 1e308, 0 - 1, "0", nothing, 1.5, MAX_BYTES + 1]
    set pairs to [[0, 0], [0, 2], [2, 2], [99, 2], [99, 99], [0, 99], [0 - 1, 0 - 1], [1.5, 2], [0, "x"]]
    for each bad_flags in bad_flags_list
        for each pair in pairs
            set res to SimFdTable.table_dup3(t, pair[0], pair[1], bad_flags)
            expect res.ok to be no
            expect res.reason to be "bad_flags"
            expect res.errno to be EINVAL
            expect SimFdTable.table_generation(res.table) to be gen0
            expect SimFdTable.table_open_count(res.table) to be 1
            expect SimFdTable.table_refs(res.table, 0) to be 1
            expect res.table.slots[2] to be nothing
        end
    end
    for each flag in [0, O_CLOEXEC]
        set same_clo to no
        if flag is O_CLOEXEC then
            set same_clo to yes
        end
        set res to SimFdTable.table_dup3(t, 0, 0, flag)
        expect res.ok to be no
        expect res.reason to be "same_fd"
        expect res.errno to be EINVAL
        expect res.cloexec to be same_clo
        expect SimFdTable.table_generation(res.table) to be gen0
        expect SimFdTable.table_open_count(res.table) to be 1
        for each pair in [[2, 2], [99, 99], [0 - 1, 0 - 1], [1.5, 1.5], ["x", "x"], [nothing, nothing]]
            set res to SimFdTable.table_dup3(t, pair[0], pair[1], flag)
            expect res.ok to be no
            expect res.reason to be "bad_fd"
            expect res.errno to be EBADF
            expect res.cloexec to be same_clo
            expect res.table.slots[2] to be nothing
        end
        for each pair in [[99, 2], [0 - 1, 2], [1, 2], [1.5, 2]]
            set res to SimFdTable.table_dup3(t, pair[0], pair[1], flag)
            expect res.ok to be no
            expect res.reason to be "bad_fd"
            expect res.errno to be EBADF
            expect SimFdTable.table_generation(res.table) to be gen0
            expect SimFdTable.table_open_count(res.table) to be 1
        end
        for each pair in [[0, 99], [0, 0 - 1], [0, 1.5], [0, "x"], [0, nothing]]
            set res to SimFdTable.table_dup3(t, pair[0], pair[1], flag)
            expect res.ok to be no
            expect res.reason to be "bad_fd"
            expect res.errno to be EBADF
            expect SimFdTable.table_generation(res.table) to be gen0
            expect SimFdTable.table_open_count(res.table) to be 1
            expect res.table.slots[2] to be nothing
        end
        for each pair in [[99, 100], [1.5, 1.5], [1, 0]]
            set res to SimFdTable.table_dup3(t, pair[0], pair[1], flag)
            expect res.ok to be no
            expect res.reason to be "bad_fd"
            expect res.errno to be EBADF
            expect SimFdTable.table_generation(res.table) to be gen0
        end
    end
    set stale_flags to SimFdTable.table_dup3(snapshot, 99, 99, 7)
    expect stale_flags.ok to be no
    expect stale_flags.reason to be "stale_snapshot"
    expect stale_flags.errno to be EACCES
end

test "syscall-entry: dup3 combined-invalid syscall matrix preserves fd state and errno"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(540)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/m")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 6, O_RDWR + O_CREAT])
    expect o.ok to be yes
    expect o.result to be 3
    set s to o.state
    set gen0 to SimFdTable.table_generation(s.fd_table)
    for each bad_flags in [1, 7, 1e308, 0 - 1, "0", nothing, 1.5, MAX_BYTES + 1]
        set f to SimSyscall.frame_with_syscall(SYS_DUP3, [99, 99, bad_flags])
        set r to SimSyscall.entry(s, f)
        expect r.ok to be no
        expect r.errno to be EINVAL
        expect r.reason to be "bad_flags"
        expect r.frame.regs.rax to be -EINVAL
        expect SimFdTable.table_generation(r.state.fd_table) to be gen0
        expect SimFdTable.table_refs(r.state.fd_table, 3) to be 1
        expect r.state.fds[4].open to be no
    end
    set same_f to SimSyscall.frame_with_syscall(SYS_DUP3, [99, 99, 0])
    set same_r to SimSyscall.entry(s, same_f)
    expect same_r.ok to be no
    expect same_r.errno to be EBADF
    expect same_r.reason to be "bad_fd"
    expect same_r.frame.regs.rax to be -EBADF
    expect SimFdTable.table_generation(same_r.state.fd_table) to be gen0
    set bad_old_f to SimSyscall.frame_with_syscall(SYS_DUP3, [99, 4, 0])
    set bad_old_r to SimSyscall.entry(s, bad_old_f)
    expect bad_old_r.ok to be no
    expect bad_old_r.errno to be EBADF
    expect bad_old_r.reason to be "bad_fd"
    expect bad_old_r.frame.regs.rax to be -EBADF
    expect SimFdTable.table_generation(bad_old_r.state.fd_table) to be gen0
    set bad_new_f to SimSyscall.frame_with_syscall(SYS_DUP3, [3, 999, 0])
    set bad_new_r to SimSyscall.entry(s, bad_new_f)
    expect bad_new_r.ok to be no
    expect bad_new_r.errno to be EBADF
    expect bad_new_r.reason to be "bad_fd"
    expect bad_new_r.frame.regs.rax to be -EBADF
    expect SimFdTable.table_generation(bad_new_r.state.fd_table) to be gen0
    expect bad_new_r.state.fds[4].open to be no
    set ok_f to SimSyscall.frame_with_syscall(SYS_DUP3, [3, 4, O_CLOEXEC])
    set ok_r to SimSyscall.entry(s, ok_f)
    expect ok_r.ok to be yes
    expect ok_r.result to be 4
    expect ok_r.frame.regs.rax to be 4
    expect SimFdTable.table_refs(ok_r.state.fd_table, 3) to be 2
    expect SimFdTable.table_get(ok_r.state.fd_table, 4).slot.cloexec to be yes
    expect ok_r.state.fds[4].open to be yes
    expect ok_r.state.fds[4].cloexec to be yes
end

test "syscall-entry: dup dup2 and fcntl wrappers sync fds and preserve state on failure"
    import SimSyscall
    import SimFdTable
    import SimFdTableTestHooks
    set s to SimSyscall.state_new_ready(550)
    set p to SimSyscall.state_write_text(s, USER_BASE, "/tmp/wrap")
    set s to p.state
    set o to SimSyscall.syscall_invoke(s, SYS_OPEN, [USER_BASE, 9, O_RDWR + O_CREAT])
    expect o.ok to be yes
    expect o.result to be 3
    set s to o.state
    set gen0 to SimFdTable.table_generation(s.fd_table)
    set ofd0 to s.fds[3].ofd_id

    set bd to SimSyscall.syscall_invoke(s, SYS_DUP, [99])
    expect bd.ok to be no
    expect bd.result to be -EBADF
    expect bd.errno to be EBADF
    expect bd.reason to be "bad_fd"
    expect bd.state.dup_calls to be 1
    expect SimFdTable.table_generation(bd.state.fd_table) to be gen0
    expect bd.state.fds[4].open to be no

    set gd to SimSyscall.syscall_invoke(s, SYS_DUP, [3])
    expect gd.ok to be yes
    expect gd.result to be 4
    expect gd.state.dup_calls to be 1
    expect SimFdTable.table_refs(gd.state.fd_table, 3) to be 2
    expect gd.state.fds[4].open to be yes
    expect gd.state.fds[4].ofd_id to be ofd0
    expect gd.state.fds[3].ofd_id to be ofd0

    set bd2 to SimSyscall.syscall_invoke(s, SYS_DUP2, [99, 5])
    expect bd2.ok to be no
    expect bd2.result to be -EBADF
    expect bd2.errno to be EBADF
    expect bd2.reason to be "bad_fd"
    expect bd2.state.dup2_calls to be 1
    expect SimFdTable.table_generation(bd2.state.fd_table) to be gen0
    expect bd2.state.fds[5].open to be no

    set gd2 to SimSyscall.syscall_invoke(s, SYS_DUP2, [3, 5])
    expect gd2.ok to be yes
    expect gd2.result to be 5
    expect gd2.state.dup2_calls to be 1
    expect SimFdTable.table_refs(gd2.state.fd_table, 3) to be 2
    expect gd2.state.fds[5].open to be yes
    expect gd2.state.fds[5].ofd_id to be ofd0
    expect gd2.state.fds[5].cloexec to be no

    set bf_min to SimSyscall.syscall_invoke(s, SYS_FCNTL, [3, F_DUPFD, 300])
    expect bf_min.ok to be no
    expect bf_min.result to be -EINVAL
    expect bf_min.errno to be EINVAL
    expect bf_min.reason to be "bad_min_fd"
    expect bf_min.state.fcntl_calls to be 1
    expect SimFdTable.table_generation(bf_min.state.fd_table) to be gen0
    expect bf_min.state.fds[4].open to be no

    set bf_fd to SimSyscall.syscall_invoke(s, SYS_FCNTL, [99, F_DUPFD_CLOEXEC, 6])
    expect bf_fd.ok to be no
    expect bf_fd.result to be -EBADF
    expect bf_fd.errno to be EBADF
    expect bf_fd.reason to be "bad_fd"
    expect bf_fd.state.fcntl_calls to be 1
    expect SimFdTable.table_generation(bf_fd.state.fd_table) to be gen0
    expect bf_fd.state.fds[6].open to be no

    set gf to SimSyscall.syscall_invoke(s, SYS_FCNTL, [3, F_DUPFD, 6])
    expect gf.ok to be yes
    expect gf.result to be 6
    expect gf.state.fcntl_calls to be 1
    expect SimFdTable.table_refs(gf.state.fd_table, 3) to be 2
    expect gf.state.fds[6].open to be yes
    expect gf.state.fds[6].cloexec to be no
    expect gf.state.fds[6].ofd_id to be ofd0

    set gfc to SimSyscall.syscall_invoke(s, SYS_FCNTL, [3, F_DUPFD_CLOEXEC, 6])
    expect gfc.ok to be yes
    expect gfc.result to be 6
    expect gfc.state.fcntl_calls to be 1
    expect SimFdTable.table_refs(gfc.state.fd_table, 3) to be 2
    expect gfc.state.fds[6].open to be yes
    expect gfc.state.fds[6].cloexec to be yes
    expect gfc.state.fds[6].ofd_id to be ofd0
end

test "fd-table-dup: malformed forged tables fail closed through exported validators and entry points"
    import SimFdTable
    import SimFdTableTestHooks
    set valid_open to SimFdTable.table_open(SimFdTable.table_new(4), "/a", O_RDWR + O_CREAT)
    expect valid_open.ok to be yes
    set valid to valid_open.table
    expect SimFdTable.is_fd_table(valid) to be yes
    expect SimFdTable.is_fd_table_state(valid, -1) to be yes
    expect SimFdTable.is_fd_table_state(valid, 0) to be yes
    set valid_snap to SimFdTable.table_view(valid)
    expect SimFdTable.is_fd_table(valid_snap) to be yes
    expect SimFdTable.is_fd_table_state(valid_snap, -1) to be yes

    set two0 to SimFdTable.table_open(SimFdTable.table_new(4), "/c0", O_RDWR + O_CREAT)
    set two1 to SimFdTable.table_open(two0.table, "/c1", O_RDWR + O_CREAT)
    set close0 to SimFdTable.table_close(two1.table, 0)
    set close1 to SimFdTable.table_close(close0.table, 1)
    expect close1.ok to be yes
    expect length(close1.table.free_ofd_ids) to be 2
    set closed_one to SimFdTable.table_close(valid, 0).table
    expect length(closed_one.free_ofd_ids) to be 1

    set bads to []

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.slots to SimFdTable.list_trim_last(m.slots)
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.slots to push(m.slots, nothing)
    set bads to push(bads, m)

    set m to SimFdTable.table_new(4)
    set m.limit to MAX_FDS + 1
    set m.slots to SimFdTable.empty_slots(MAX_FDS + 1)
    set bads to push(bads, m)

    set m to SimFdTable.table_new(4)
    set m.limit to 0
    set m.slots to []
    set bads to push(bads, m)

    set m to SimFdTable.table_new(4)
    set m.limit to "4"
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.slots to SimFdTable.list_set(m.slots, 1, 42)
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.slots to SimFdTable.list_set(m.slots, 1, {open: yes, ofd: 0})
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.slots to SimFdTable.list_set(m.slots, 0, {open: yes, ofd: 0})
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set badslot to m.slots[0]
    set badslot.open to no
    set m.slots to SimFdTable.list_set(m.slots, 0, badslot)
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set badslot to m.slots[0]
    set badslot.ofd to 99
    set m.slots to SimFdTable.list_set(m.slots, 0, badslot)
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.ofds to [42]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.ofds to [nothing]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set bado to m.ofds[0]
    set bado.refs to "NaN"
    set m.ofds to SimFdTable.list_set(m.ofds, 0, bado)
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set bado to m.ofds[0]
    set bado.open to "yes"
    set m.ofds to SimFdTable.list_set(m.ofds, 0, bado)
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.open_count to 0
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.open_count to "NaN"
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.dup_count to "Infinity"
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.generation to "NaN"
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.policy_epoch to 0 - 1
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.root to "/a/../b"
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.view to "no"
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.fault_next to "no_such_fault"
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.files to push(m.files, {path: "/a", size: 0})
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.symlinks to [42]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(close1.table)
    set m.view to no
    expect length(m.free_ofd_ids) to be 2
    set m.free_ofd_ids to [m.free_ofd_ids[0], m.free_ofd_ids[0]]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(close1.table)
    set m.view to no
    set m.free_ofd_ids to [nothing]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(close1.table)
    set m.view to no
    set m.free_ofd_ids to ["0"]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(close1.table)
    set m.view to no
    set m.free_ofd_ids to [0 - 1]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(close1.table)
    set m.view to no
    set m.free_ofd_ids to [99]
    set bads to push(bads, m)

    set m to SimFdTable.table_view(closed_one)
    set m.view to no
    set m.free_ofd_ids to []
    set bads to push(bads, m)

    set m to SimFdTable.table_view(valid)
    set m.view to no
    set m.free_ofd_ids to [0]
    set bads to push(bads, m)

    for each bad in bads
        expect SimFdTable.is_fd_table(bad) to be no
        expect SimFdTable.is_fd_table_state(bad, -1) to be no
        expect SimFdTable.is_fd_table_state(bad, 0) to be no
        set d1 to SimFdTable.table_dup(bad, 0)
        expect d1.ok to be no
        expect d1.reason to be "bad_table"
        expect d1.errno to be EINVAL
        set d2 to SimFdTable.table_dup2(bad, 0, 1)
        expect d2.ok to be no
        expect d2.reason to be "bad_table"
        expect d2.errno to be EINVAL
        set d3 to SimFdTable.table_dup3(bad, 0, 1, O_CLOEXEC)
        expect d3.ok to be no
        expect d3.reason to be "bad_table"
        expect d3.errno to be EINVAL
        expect d3.cloexec to be no
        set op to SimFdTable.table_open(bad, "/new", O_RDONLY + O_CREAT)
        expect op.ok to be no
        expect op.reason to be "bad_table"
        expect op.errno to be EINVAL
        set cl to SimFdTable.table_close(bad, 0)
        expect cl.ok to be no
        expect cl.reason to be "bad_table"
        expect cl.errno to be EINVAL
        set al to SimFdTable.table_alloc_slot(bad, 0)
        expect al.ok to be no
        expect al.reason to be "bad_table"
        expect al.errno to be EINVAL
        set sw to SimFdTable.table_sweep_cloexec(bad)
        expect sw.ok to be no
        expect sw.reason to be "bad_table"
        expect sw.errno to be EINVAL
        set sy to SimFdTable.table_sync_file(bad, "/new", 1)
        expect sy.ok to be no
        expect sy.reason to be "bad_table"
        expect sy.errno to be EINVAL
        expect SimFdTable.table_refs(bad, 0) to be 0
    end
end

test "fd-table-dup: adversarial malformed table mutation fuzz rejects every forged shape"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_open(SimFdTable.table_new(4), "/a", O_RDWR + O_CREAT).table
    set b0 to SimFdTable.table_open(SimFdTable.table_new(4), "/c0", O_RDWR + O_CREAT)
    set b1 to SimFdTable.table_open(b0.table, "/c1", O_RDWR + O_CREAT)
    set cc0 to SimFdTable.table_close(b1.table, 0)
    set cc1 to SimFdTable.table_close(cc0.table, 1)
    set closed to cc1.table
    set i to 0
    while i < 96
        set which to i mod 16
        set m to SimFdTable.table_view(base)
        if which is 14 then
            set m to SimFdTable.table_view(closed)
        end
        set m.view to no
        if which is 0 then
            set m.slots to SimFdTable.list_trim_last(m.slots)
        else if which is 1 then
            set m.slots to push(m.slots, 42)
        else if which is 2 then
            set m.limit to MAX_FDS + 1
            set m.slots to SimFdTable.empty_slots(MAX_FDS + 1)
        else if which is 3 then
            set m.slots to SimFdTable.list_set(m.slots, 1, 42)
        else if which is 4 then
            set sl to m.slots[0]
            set sl.open to no
            set m.slots to SimFdTable.list_set(m.slots, 0, sl)
        else if which is 5 then
            set sl to m.slots[0]
            set sl.ofd to 99
            set m.slots to SimFdTable.list_set(m.slots, 0, sl)
        else if which is 6 then
            set m.ofds to [nothing]
        else if which is 7 then
            set oo to m.ofds[0]
            set oo.refs to "NaN"
            set m.ofds to SimFdTable.list_set(m.ofds, 0, oo)
        else if which is 8 then
            set m.open_count to 0
        else if which is 9 then
            set m.dup_count to 0 - 1
        else if which is 10 then
            set m.generation to "Infinity"
        else if which is 11 then
            set m.policy_epoch to "NaN"
        else if which is 12 then
            set m.root to "/a/../b"
        else if which is 13 then
            set m.fault_next to "forged_fault"
        else if which is 14 then
            set m.free_ofd_ids to [m.free_ofd_ids[0], m.free_ofd_ids[0]]
        else
            set m.slots to SimFdTable.list_set(m.slots, 0, nothing)
        end
        expect SimFdTable.is_fd_table(m) to be no
        expect SimFdTable.is_fd_table_state(m, -1) to be no
        set d to SimFdTable.table_dup(m, 0)
        expect d.ok to be no
        expect d.reason to be "bad_table"
        expect d.errno to be EINVAL
        set op to SimFdTable.table_open(m, "/z", O_RDWR + O_CREAT)
        expect op.ok to be no
        expect op.reason to be "bad_table"
        set i to i + 1
    end
end

test "fd-table-dup: dup3 normalized validation flags descriptors then same-fd"
    import SimFdTable
    import SimFdTableTestHooks
    set opened to SimFdTable.table_open(SimFdTable.table_new(4), "/a", O_RDWR + O_CREAT)
    set t to opened.table
    set gen0 to SimFdTable.table_generation(t)
    set snap to SimFdTable.table_view(t)
    set bad_tbl to SimFdTable.table_view(t)
    set bad_tbl.view to no
    set bad_tbl.open_count to 9
    set bad_tbl_res to SimFdTable.table_dup3(bad_tbl, 0, 0, 7)
    expect bad_tbl_res.ok to be no
    expect bad_tbl_res.reason to be "bad_table"
    expect bad_tbl_res.errno to be EINVAL
    expect bad_tbl_res.cloexec to be no
    set stale_bad_flags to SimFdTable.table_dup3(snap, 0, 0, 7)
    expect stale_bad_flags.ok to be no
    expect stale_bad_flags.reason to be "stale_snapshot"
    expect stale_bad_flags.errno to be EACCES
    for each badflags in [1, 7, 1e308, 0 - 1, "0", nothing, 1.5, "NaN", "+Infinity", MAX_BYTES + 1]
        for each pair in [[0, 0], [99, 99], [1.5, 1.5], ["x", "x"], [nothing, nothing], [0, 99]]
            set r to SimFdTable.table_dup3(t, pair[0], pair[1], badflags)
            expect r.ok to be no
            expect r.reason to be "bad_flags"
            expect r.errno to be EINVAL
            expect r.cloexec to be no
            expect SimFdTable.table_generation(r.table) to be gen0
            expect SimFdTable.table_open_count(r.table) to be 1
            expect SimFdTable.table_refs(r.table, 0) to be 1
        end
    end
    for each flag in [0, O_CLOEXEC]
        set expected_clo to no
        if flag is O_CLOEXEC then
            set expected_clo to yes
        end
        for each pair in [[0 - 1, 0 - 1], [99, 99], [1.5, 1.5], ["x", "x"], [nothing, nothing], [2, 2]]
            set r to SimFdTable.table_dup3(t, pair[0], pair[1], flag)
            expect r.ok to be no
            expect r.reason to be "bad_fd"
            expect r.errno to be EBADF
            expect r.cloexec to be expected_clo
            expect r.fd to be -1
            expect r.ofd_id to be -1
            expect SimFdTable.table_generation(r.table) to be gen0
            expect SimFdTable.table_open_count(r.table) to be 1
            expect SimFdTable.table_refs(r.table, 0) to be 1
        end
        set same to SimFdTable.table_dup3(t, 0, 0, flag)
        expect same.ok to be no
        expect same.reason to be "same_fd"
        expect same.errno to be EINVAL
        expect same.cloexec to be expected_clo
        expect SimFdTable.table_generation(same.table) to be gen0
        expect SimFdTable.table_open_count(same.table) to be 1
        expect SimFdTable.table_refs(same.table, 0) to be 1
        expect same.table.slots[0].cloexec to be no
        set bad_new to SimFdTable.table_dup3(t, 0, 99, flag)
        expect bad_new.ok to be no
        expect bad_new.reason to be "bad_fd"
        expect bad_new.errno to be EBADF
        expect bad_new.cloexec to be expected_clo
        expect SimFdTable.table_generation(bad_new.table) to be gen0
    end
    set closed to SimFdTable.table_close(t, 0).table
    for each pair in [[0, 0], [1, 1], [2, 2]]
        set r to SimFdTable.table_dup3(closed, pair[0], pair[1], 0)
        expect r.ok to be no
        expect r.reason to be "bad_fd"
        expect r.errno to be EBADF
    end
end

test "fd-table-dup: CAS and fault-injected rollback keep malformed and stale tables isolated"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    expect a.ok to be yes
    set t to a.table
    set gen0 to SimFdTable.table_generation(t)
    set stale_dup2 to SimFdTable.table_dup2_cas(t, a.fd, 2, gen0 + 1)
    expect stale_dup2.ok to be no
    expect stale_dup2.reason to be "stale_generation"
    expect stale_dup2.errno to be ESTALE
    expect SimFdTable.table_generation(stale_dup2.table) to be gen0
    expect SimFdTable.table_open_count(stale_dup2.table) to be 1
    expect SimFdTable.table_refs(stale_dup2.table, 0) to be 1
    set stale_dup3 to SimFdTable.table_dup3_cas(t, a.fd, 2, O_CLOEXEC, gen0 + 1)
    expect stale_dup3.ok to be no
    expect stale_dup3.reason to be "stale_generation"
    expect stale_dup3.errno to be ESTALE
    expect stale_dup3.cloexec to be no
    expect SimFdTable.table_generation(stale_dup3.table) to be gen0
    set stale_close to SimFdTable.table_close_cas(t, a.fd, gen0 + 1)
    expect stale_close.ok to be no
    expect stale_close.reason to be "stale_generation"
    expect stale_close.errno to be ESTALE
    expect SimFdTable.table_open_count(stale_close.table) to be 1
    expect SimFdTable.table_refs(stale_close.table, 0) to be 1
    for each point in ["install_preflight", "install_slot_inc", "install_old_dec"]
        set other to SimFdTable.table_open(t, "/b", O_RDWR + O_CREAT)
        expect other.ok to be yes
        set target to other.table
        set target_ofd1 to target.slots[1].ofd
        set inj to SimFdTableTestHooks.table_fault_inject(target, point)
        expect inj.ok to be yes
        set igt to SimFdTable.table_generation(inj.table)
        set cas to SimFdTable.table_dup2_cas(inj.table, a.fd, 1, igt)
        expect cas.ok to be no
        expect cas.errno to be EIO
        expect cas.reason to be "fault_" + point
        expect SimFdTable.is_fd_table(cas.table) to be yes
        expect SimFdTable.table_open_count(cas.table) to be 2
        expect SimFdTable.table_refs(cas.table, 0) to be 1
        expect SimFdTable.table_refs(cas.table, 1) to be 1
        expect cas.table.slots[0].ofd to be a.ofd_id
        expect cas.table.slots[1].ofd to be target_ofd1
        expect cas.table.slots[2] to be nothing
        expect SimFdTable.table_generation(cas.table) to be igt
        expect cas.table.dup2_count to be 0
    end
    set snap to SimFdTable.table_view(t)
    set snap_dup to SimFdTable.table_dup2_cas(snap, a.fd, 2, gen0)
    expect snap_dup.ok to be no
    expect snap_dup.reason to be "stale_snapshot"
    expect snap_dup.errno to be EACCES
    expect snap.view to be yes
    expect SimFdTable.table_generation(t) to be gen0
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_refs(t, 0) to be 1
end


test "fd-table-dup: successful mutations increment generation and saturation fails closed"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_new(8)
    expect SimFdTable.table_generation(base) to be 0
    set opened to SimFdTable.table_open(base, "/gen", O_RDWR + O_CREAT)
    expect opened.ok to be yes
    expect SimFdTable.table_generation(opened.table) to be 1
    set closed to SimFdTable.table_close(opened.table, opened.fd)
    expect closed.ok to be yes
    expect SimFdTable.table_generation(closed.table) to be 2
    set reopened to SimFdTable.table_open(closed.table, "/gen", O_RDWR)
    expect reopened.ok to be yes
    expect SimFdTable.table_generation(reopened.table) to be 3
    set written to SimFdTable.table_write(reopened.table, reopened.fd, 3)
    expect written.ok to be yes
    expect SimFdTable.table_generation(written.table) to be 4
    set clo to SimFdTable.table_set_cloexec(written.table, reopened.fd, yes)
    expect clo.ok to be yes
    expect SimFdTable.table_generation(clo.table) to be 5

    set edge to SimFdTable.table_open(SimFdTable.table_new(4), "/edge", O_RDWR + O_CREAT).table
    set edge.generation to MAX_BYTES - 2
    expect SimFdTable.table_generation_saturated(edge) to be no
    set last_ok to SimFdTable.table_write(edge, 0, 1)
    expect last_ok.ok to be yes
    expect SimFdTable.table_generation(last_ok.table) to be MAX_BYTES - 1
    expect SimFdTable.table_generation_saturated(last_ok.table) to be yes
    expect SimFdTable.is_fd_table(last_ok.table) to be yes
    set blocked to SimFdTable.table_open(last_ok.table, "/blocked", O_RDWR + O_CREAT)
    expect blocked.ok to be no
    expect blocked.reason to be "generation_exhausted"
    expect blocked.errno to be EINVAL
    expect SimFdTable.table_generation(blocked.table) to be MAX_BYTES - 1
    expect SimFdTable.table_open_count(blocked.table) to be 1
    expect length(blocked.table.files) to be 1
    expect blocked.table.slots[1] to be nothing

    set too_high to SimFdTable.table_new(4)
    set too_high.generation to MAX_BYTES
    expect SimFdTable.is_fd_table(too_high) to be no
    set high_res to SimFdTable.table_open(too_high, "/x", O_RDWR + O_CREAT)
    expect high_res.ok to be no
    expect high_res.reason to be "bad_table"
    expect high_res.errno to be EINVAL
    expect too_high.generation to be MAX_BYTES
    expect length(too_high.ofds) to be 0
end

test "fd-table-dup: malformed record copies do not alias or mutate caller state"
    import SimFdTable
    import SimFdTableTestHooks
    set valid to SimFdTable.table_open(SimFdTable.table_new(4), "/a", O_RDWR + O_CREAT).table
    set bads to []

    set b to SimFdTable.table_view(valid)
    set b.view to no
    set b.slots to nothing
    set bads to push(bads, b)

    set b to SimFdTable.table_view(valid)
    set b.view to no
    set b.ofds to "not-a-list"
    set bads to push(bads, b)

    set b to SimFdTable.table_view(valid)
    set b.view to no
    set b.free_ofd_ids to 42
    set bads to push(bads, b)

    set b to SimFdTable.table_view(valid)
    set b.view to no
    set b.files to nothing
    set bads to push(bads, b)

    set b to SimFdTable.table_view(valid)
    set b.view to no
    set b.symlinks to "links"
    set bads to push(bads, b)

    set b to SimFdTable.table_view(valid)
    set b.view to no
    set b.mounts to nothing
    set bads to push(bads, b)

    set b to SimFdTable.table_view(valid)
    set b.view to no
    set b.generation to "NaN"
    set bads to push(bads, b)

    for each bad in bads
        set before_gen to bad.generation
        set res to SimFdTable.table_dup(bad, 0)
        expect res.ok to be no
        expect res.reason to be "bad_table"
        expect res.errno to be EINVAL
        expect SimFdTable.is_fd_table(res.table) to be no
        set res_tbl to res.table
        set res_tbl.generation to MAX_BYTES - 1
        set res_tbl.files to push(res_tbl.files, {path: "/evil", size: 1})
        set res_tbl.slots to push(res_tbl.slots, "marker")
        expect bad.generation to be before_gen
    end

    set missing_slots to SimFdTable.table_view(valid)
    set missing_slots.view to no
    set missing_slots.slots to nothing
    set res_slots to SimFdTable.table_open(missing_slots, "/b", O_RDWR + O_CREAT)
    expect res_slots.ok to be no
    expect res_slots.reason to be "bad_table"
    expect missing_slots.slots to be nothing
    expect length(res_slots.table.slots) to be 0
    expect length(res_slots.table.files) to be 0
end

test "fd-table-dup: validation caches repeated paths and caps aggregate path work"
    import SimFdTable
    import SimFdTableTestHooks
    set mark_bytes to []
    set i to 0
    while i < 60
        set mark_bytes to push(mark_bytes, 240)
        set mark_bytes to push(mark_bytes, 157)
        set mark_bytes to push(mark_bytes, 133)
        set mark_bytes to push(mark_bytes, 165)
        set i to i + 1
    end
    set path_bytes to [47, 97]
    for each mb in mark_bytes
        set path_bytes to push(path_bytes, mb)
    end
    set path_bytes to push(path_bytes, 98)
    expect length(path_bytes) <= MAX_PATH to be yes
    expect SimFdTable.path_is_nfc(path_bytes) to be yes
    set long_mark_path to bytes_text(path_bytes)
    expect SimFdTable.path_valid(long_mark_path) to be yes

    set base to SimFdTable.table_open_kind(SimFdTable.table_new(MAX_FDS), long_mark_path, O_RDWR, "pipe", 0)
    expect base.ok to be yes
    set proto to SimFdTable.ofd_view(base.table.ofds[base.ofd_id])
    set all_ofds to []
    set all_slots to []
    set i to 0
    while i < MAX_FDS
        set dup to SimFdTable.ofd_view(proto)
        set dup.id to i
        set all_ofds to push(all_ofds, dup)
        set all_slots to push(all_slots, {open: yes, ofd: i, cloexec: no})
        set i to i + 1
    end
    set duplicated to SimFdTable.table_new(MAX_FDS)
    set duplicated.ofds to all_ofds
    set duplicated.slots to all_slots
    set duplicated.open_count to MAX_FDS
    expect SimFdTable.is_fd_table_state(duplicated, -1) to be yes

    set reorder_bytes to [47, 97]
    set i to 0
    while i < 60
        set reorder_bytes to push(reorder_bytes, 204)
        set reorder_bytes to push(reorder_bytes, 129)
        set reorder_bytes to push(reorder_bytes, 204)
        set reorder_bytes to push(reorder_bytes, 167)
        set i to i + 1
    end
    expect length(reorder_bytes) <= MAX_PATH to be yes
    expect SimFdTable.path_is_nfc(reorder_bytes) to be no

    set letters to ["a", "b", "c", "d", "e", "f", "g", "h"]
    set long_prefix to "/"
    set i to 0
    while i < 253
        set long_prefix to long_prefix + "a"
        set i to i + 1
    end
    set files to []
    for each a in letters
        for each b in letters
            set files to push(files, {path: long_prefix + a + b, size: 0})
        end
    end
    expect length(files) to be 64
    expect length(files[0].path) to be MAX_PATH
    set cap_full to SimFdTable.table_new(4)
    set cap_full.files to files
    expect SimFdTable.is_fd_table(cap_full) to be no
    set under_cap to SimFdTable.table_new(4)
    set under_cap.files to SimFdTable.list_trim_last(files)
    expect length(under_cap.files) to be 63
    expect SimFdTable.is_fd_table(under_cap) to be yes
end

test "fd-table-dup: open rejects incompatible kind and access modes before mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set cases to [
        {kind: "dir", flags: O_WRONLY},
        {kind: "dir", flags: O_RDWR},
        {kind: "dir", flags: O_WRONLY + O_APPEND},
        {kind: "stdin", flags: O_WRONLY},
        {kind: "stdin", flags: O_RDWR},
        {kind: "stdout", flags: O_RDONLY},
        {kind: "stdout", flags: O_RDWR},
        {kind: "stderr", flags: O_RDONLY},
        {kind: "stderr", flags: O_RDWR}
    ]
    for each c in cases
        set t to SimFdTable.table_new(4)
        set res to SimFdTable.table_open_kind(t, "/dev/mismatch", c.flags, c.kind, 0)
        expect res.ok to be no
        expect res.reason to be "bad_flags"
        expect res.errno to be EINVAL
        expect res.fd to be -1
        expect res.ofd to be nothing
        expect length(res.table.slots) to be 4
        expect length(res.table.ofds) to be 0
        expect length(res.table.files) to be 0
        expect SimFdTable.table_open_count(res.table) to be 0
        expect SimFdTable.table_generation(res.table) to be 0
    end

    set dir_ok to SimFdTable.table_open_kind(SimFdTable.table_new(4), "/d", O_RDONLY, "dir", 0)
    expect dir_ok.ok to be yes
    expect dir_ok.entry.readable to be no
    expect dir_ok.entry.writable to be no
    set in_ok to SimFdTable.table_open_kind(SimFdTable.table_new(4), "/in", O_RDONLY, "stdin", 0)
    expect in_ok.ok to be yes
    expect in_ok.entry.readable to be yes
    expect in_ok.entry.writable to be no
    set out_ok to SimFdTable.table_open_kind(SimFdTable.table_new(4), "/out", O_WRONLY, "stdout", 0)
    expect out_ok.ok to be yes
    expect out_ok.entry.readable to be no
    expect out_ok.entry.writable to be yes
    set err_ok to SimFdTable.table_open_kind(SimFdTable.table_new(4), "/err", O_WRONLY, "stderr", 0)
    expect err_ok.ok to be yes
    expect err_ok.entry.readable to be no
    expect err_ok.entry.writable to be yes
    for each mode in [O_RDONLY, O_WRONLY, O_RDWR]
        set pipe_ok to SimFdTable.table_open_kind(SimFdTable.table_new(4), "/p", mode, "pipe", 0)
        expect pipe_ok.ok to be yes
    end

    set forged_dir to dir_ok.table
    set raw_dir to SimFdTable.ofd_view(forged_dir.ofds[dir_ok.ofd_id])
    set raw_dir.flags to O_WRONLY
    set raw_dir.readable to no
    set raw_dir.writable to no
    set forged_dir.ofds to SimFdTable.list_set(forged_dir.ofds, raw_dir.id, raw_dir)
    expect SimFdTable.is_fd_table(forged_dir) to be no

    set forged_in to in_ok.table
    set raw_in to SimFdTable.ofd_view(forged_in.ofds[in_ok.ofd_id])
    set raw_in.flags to O_RDWR
    set raw_in.readable to yes
    set raw_in.writable to no
    set forged_in.ofds to SimFdTable.list_set(forged_in.ofds, raw_in.id, raw_in)
    expect SimFdTable.is_fd_table(forged_in) to be no
end

test "fd-table-dup: path validation budget rejects excess paths without invalidating accepted descriptors"
    import SimFdTable
    import SimFdTableTestHooks
    set prefix to "/"
    set i to 0
    while i < 253
        set prefix to prefix + "p"
        set i to i + 1
    end
    set letters to ["a", "b", "c", "d", "e", "f", "g", "h", "i"]
    set t to SimFdTable.table_new(MAX_FDS)
    set accepted_fds to []
    set rejected to nothing
    for each a in letters
        for each b in letters
            if rejected is nothing then
                set path to prefix + a + b
                expect length(path) to be MAX_PATH
                set opened to SimFdTable.table_open(t, path, O_RDONLY + O_CREAT)
                if opened.ok is yes then
                    set t to opened.table
                    set accepted_fds to push(accepted_fds, opened.fd)
                else
                    set rejected to opened
                end
            end
        end
    end
    expect length(accepted_fds) to be 63
    expect rejected.ok to be no
    expect rejected.reason to be "too_many_paths"
    expect rejected.errno to be ENOSPC
    expect SimFdTable.is_fd_table(rejected.table) to be yes
    expect SimFdTable.table_open_count(rejected.table) to be 63
    expect length(rejected.table.files) to be 63
    expect SimFdTable.table_generation(rejected.table) to be SimFdTable.table_generation(t)
    set got_first to SimFdTable.table_get(rejected.table, accepted_fds[0])
    expect got_first.ok to be yes
    set got_last to SimFdTable.table_get(rejected.table, accepted_fds[62])
    expect got_last.ok to be yes
    set closed to SimFdTable.table_close(rejected.table, accepted_fds[0])
    expect closed.ok to be yes
    expect SimFdTable.is_fd_table(closed.table) to be yes
    set gone to SimFdTable.table_get(closed.table, accepted_fds[0])
    expect gone.ok to be no
    expect gone.reason to be "bad_fd"
    expect gone.errno to be EBADF
    set still_there to SimFdTable.table_get(closed.table, accepted_fds[62])
    expect still_there.ok to be yes
    set extra_sync to SimFdTable.table_sync_file(closed.table, prefix + "iz", 1)
    expect extra_sync.ok to be no
    expect extra_sync.reason to be "too_many_paths"
    expect extra_sync.errno to be ENOSPC
    expect SimFdTable.is_fd_table(extra_sync.table) to be yes
    expect SimFdTable.table_generation(extra_sync.table) to be SimFdTable.table_generation(closed.table)
end

test "fd-table-dup: root path is reserved for directory descriptors across open and path mutations"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    for each spec in [["file", O_RDONLY + O_CREAT], ["pipe", O_RDWR], ["stdin", O_RDONLY], ["zero", O_RDWR]]
        set r to SimFdTable.table_open_kind(t, "/", spec[1], spec[0], 0)
        expect r.ok to be no
        expect r.reason to be "bad_path"
        expect r.errno to be EINVAL
        expect SimFdTable.table_open_count(r.table) to be 0
        expect length(r.table.files) to be 0
    end
    set dir_ok to SimFdTable.table_open_kind(t, "/", O_RDONLY, "dir", 0)
    expect dir_ok.ok to be yes
    set sync_bad to SimFdTable.table_sync_file(t, "/", 1)
    expect sync_bad.ok to be no
    expect sync_bad.reason to be "bad_path"
    expect sync_bad.errno to be EINVAL
    expect length(sync_bad.table.files) to be 0
    set link_bad to SimFdTable.table_add_symlink(t, "/", "/x")
    expect link_bad.ok to be no
    expect link_bad.reason to be "bad_path"
    expect link_bad.errno to be EINVAL
    set mount_bad to SimFdTable.table_add_mount(t, "/", "/x")
    expect mount_bad.ok to be no
    expect mount_bad.reason to be "bad_path"
    expect mount_bad.errno to be EINVAL
end

test "fd-table-dup: read and advance_read share stdin pipe and zero accounting and reject unsupported kinds"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set sin to SimFdTable.table_open_kind(t, "/dev/stdin", O_RDONLY, "stdin", 0)
    set pipe to SimFdTable.table_open_kind(sin.table, "/dev/pipe", O_RDWR, "pipe", 0)
    set zero to SimFdTable.table_open_kind(pipe.table, "/dev/zero", O_RDWR, "zero", 0)
    set dir to SimFdTable.table_open_kind(zero.table, "/dir", O_RDONLY, "dir", 0)
    set out to SimFdTable.table_open_kind(dir.table, "/out", O_WRONLY, "stdout", 0)
    set base to out.table
    set sin_adv to SimFdTable.table_advance_read(base, sin.fd, 17)
    expect sin_adv.ok to be yes
    expect sin_adv.read to be 17
    expect sin_adv.offset to be 17
    expect sin_adv.table.read_bytes to be 17
    set sin_rd to SimFdTable.table_read(base, sin.fd, 17)
    expect sin_rd.ok to be yes
    expect sin_rd.read to be 0
    expect sin_rd.offset to be 0
    expect sin_rd.table.read_bytes to be 0
    expect SimFdTable.table_get(sin_adv.table, sin.fd).ofd.reads to be SimFdTable.table_get(sin_rd.table, sin.fd).ofd.reads
    set pipe_adv to SimFdTable.table_advance_read(base, pipe.fd, 17)
    expect pipe_adv.ok to be yes
    expect pipe_adv.read to be 0
    expect pipe_adv.offset to be 0
    expect pipe_adv.table.read_bytes to be 0
    set pipe_rd to SimFdTable.table_read(base, pipe.fd, 17)
    expect pipe_rd.ok to be yes
    expect pipe_rd.read to be 0
    expect pipe_rd.offset to be 0
    expect pipe_rd.table.read_bytes to be 0
    expect SimFdTable.table_get(pipe_adv.table, pipe.fd).ofd.reads to be SimFdTable.table_get(pipe_rd.table, pipe.fd).ofd.reads
    set zadv to SimFdTable.table_advance_read(base, zero.fd, 5)
    expect zadv.ok to be yes
    expect zadv.read to be 5
    expect zadv.offset to be 5
    expect zadv.table.read_bytes to be 5
    set zrd to SimFdTable.table_read(base, zero.fd, 5)
    expect zrd.ok to be yes
    expect zrd.read to be 5
    expect zrd.offset to be 5
    expect zrd.table.read_bytes to be 5
    for each fd in [dir.fd, out.fd]
        set ar to SimFdTable.table_advance_read(base, fd, 1)
        expect ar.ok to be no
        expect ar.reason to be "not_readable"
        expect ar.errno to be EBADF
        set rr to SimFdTable.table_read(base, fd, 1)
        expect rr.ok to be no
        expect rr.reason to be "not_readable"
        expect rr.errno to be EBADF
    end
end

test "fd-table-dup: status flags reject append on non-files and read-only files without corrupting shared OFDs"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(8)
    set ro to SimFdTable.table_open_sized(t, "/ro", O_RDONLY + O_CREAT, 4)
    expect ro.ok to be yes
    set ro_dup to SimFdTable.table_dup(ro.table, ro.fd)
    expect ro_dup.ok to be yes
    set gen0 to SimFdTable.table_generation(ro_dup.table)
    set bad_ro to SimFdTable.table_set_status_flags(ro_dup.table, ro.fd, O_APPEND)
    expect bad_ro.ok to be no
    expect bad_ro.reason to be "not_writable"
    expect bad_ro.errno to be EBADF
    expect SimFdTable.table_generation(bad_ro.table) to be gen0
    expect SimFdTable.table_get(bad_ro.table, ro.fd).ofd.append to be no
    expect SimFdTable.table_get(bad_ro.table, ro_dup.fd).ofd.append to be no
    expect SimFdTable.table_get(bad_ro.table, ro.fd).ofd.flags to be O_RDONLY + O_CREAT
    set pipe to SimFdTable.table_open_kind(ro_dup.table, "/dev/pipe", O_RDWR, "pipe", 0)
    set zero to SimFdTable.table_open_kind(pipe.table, "/dev/zero", O_RDWR, "zero", 0)
    set sin to SimFdTable.table_open_kind(zero.table, "/dev/stdin", O_RDONLY, "stdin", 0)
    set t to sin.table
    for each spec in [[pipe.fd, O_RDWR], [zero.fd, O_RDWR], [sin.fd, O_RDONLY]]
        set fd to spec[0]
        set before_flags to spec[1]
        set duped to SimFdTable.table_dup(t, fd)
        expect duped.ok to be yes
        set gen_before to SimFdTable.table_generation(duped.table)
        set bad to SimFdTable.table_set_status_flags(duped.table, fd, O_APPEND)
        expect bad.ok to be no
        expect bad.reason to be "bad_flags"
        expect bad.errno to be EINVAL
        expect SimFdTable.table_generation(bad.table) to be gen_before
        expect SimFdTable.table_get(bad.table, fd).ofd.append to be no
        expect SimFdTable.table_get(bad.table, duped.fd).ofd.append to be no
        expect SimFdTable.table_get(bad.table, fd).ofd.flags to be before_flags
        expect SimFdTable.table_get(bad.table, duped.fd).ofd.flags to be before_flags
        set cleared to SimFdTable.table_set_status_flags(bad.table, duped.fd, 0)
        expect cleared.ok to be yes
        expect SimFdTable.table_get(cleared.table, fd).ofd.append to be no
    end
end

test "fd-table-dup: dup_min_flags validates table and snapshot state before flags and descriptor arguments"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t0, "/a", O_RDWR + O_CREAT)
    set t to a.table
    set gen0 to SimFdTable.table_generation(t)
    set snap to SimFdTable.table_view(t)
    set stale_bad to SimFdTable.table_dup_min_flags(snap, 99, 99, 7)
    expect stale_bad.ok to be no
    expect stale_bad.reason to be "stale_snapshot"
    expect stale_bad.errno to be EACCES
    expect stale_bad.cloexec to be no
    expect SimFdTable.table_generation(stale_bad.table) to be gen0
    set malformed_bad to SimFdTable.table_dup_min_flags(nothing, 99, 99, "bad")
    expect malformed_bad.ok to be no
    expect malformed_bad.reason to be "bad_table"
    expect malformed_bad.errno to be EINVAL
    expect malformed_bad.cloexec to be no
    set bad_flags to SimFdTable.table_dup_min_flags(t, 99, 99, 7)
    expect bad_flags.ok to be no
    expect bad_flags.reason to be "bad_flags"
    expect bad_flags.errno to be EINVAL
    expect bad_flags.cloexec to be no
    expect SimFdTable.table_generation(bad_flags.table) to be gen0
end

test "fd-table-dup: non-seekable descriptors return ESPIPE without offset seek or generation mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set t to SimFdTable.table_new(16)
    set kinds to ["pipe", "dir", "dev", "tty", "stdin", "stdout", "stderr", "null", "zero", "socket"]
    set whences to [SEEK_SET, SEEK_CUR, SEEK_END]
    set deltas to [0, 1, 0 - 1, MAX_BYTES]
    for each kind in kinds
        set mode to O_RDWR
        if kind is "dir" or kind is "stdin" then
            set mode to O_RDONLY
        end
        if kind is "stdout" or kind is "stderr" then
            set mode to O_WRONLY
        end
        set o to SimFdTable.table_open_kind(t, "/dev/nonseek-" + kind, mode, kind, 0)
        expect o.ok to be yes
        set duped to SimFdTable.table_dup(o.table, o.fd)
        expect duped.ok to be yes
        expect duped.fd is not o.fd to be yes
        set gen0 to SimFdTable.table_generation(duped.table)
        set off0 to SimFdTable.table_offset(duped.table, o.fd)
        set seeks0 to SimFdTable.table_get(duped.table, o.fd).ofd.seeks
        set refs0 to SimFdTable.table_refs(duped.table, o.fd)
        expect SimFdTable.table_offset(duped.table, duped.fd) to be off0
        for each whence in whences
            for each delta in deltas
                set sk to SimFdTable.table_lseek(duped.table, o.fd, delta, whence)
                expect sk.ok to be no
                expect sk.reason to be "not_seekable"
                expect sk.errno to be ESPIPE
                expect sk.offset to be -1
                expect SimFdTable.table_generation(sk.table) to be gen0
                expect SimFdTable.table_offset(sk.table, o.fd) to be off0
                expect SimFdTable.table_offset(sk.table, duped.fd) to be off0
                expect SimFdTable.table_get(sk.table, o.fd).ofd.seeks to be seeks0
                expect SimFdTable.table_get(sk.table, duped.fd).ofd.seeks to be seeks0
                expect SimFdTable.table_refs(sk.table, o.fd) to be refs0
            end
        end
        set so to SimFdTable.table_set_offset(duped.table, o.fd, 7)
        expect so.ok to be no
        expect so.reason to be "not_seekable"
        expect so.errno to be ESPIPE
        expect SimFdTable.table_generation(so.table) to be gen0
        expect SimFdTable.table_offset(so.table, o.fd) to be off0
        expect SimFdTable.table_offset(so.table, duped.fd) to be off0
        expect SimFdTable.table_get(so.table, o.fd).ofd.seeks to be seeks0
        expect SimFdTable.table_get(so.table, duped.fd).ofd.seeks to be seeks0
        set so_dup to SimFdTable.table_set_offset(duped.table, duped.fd, 9)
        expect so_dup.ok to be no
        expect so_dup.reason to be "not_seekable"
        expect so_dup.errno to be ESPIPE
        expect SimFdTable.table_generation(so_dup.table) to be gen0
        set wrapped to SimFdTable.fd_lseek(duped.table, o.fd, 1, SEEK_CUR)
        expect wrapped.ok to be no
        expect wrapped.reason to be "not_seekable"
        expect wrapped.errno to be ESPIPE
        expect SimFdTable.table_generation(wrapped.table) to be gen0
    end
end

test "fd-table-dup: O_TRUNC preserves shared OFD offsets while O_CREAT and ENOENT remain non-destructive"
    import SimFdTable
    import SimFdTableTestHooks
    set t0 to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t0, "/trunc-data", O_RDWR + O_CREAT, 10)
    expect a.ok to be yes
    expect a.entry.size to be 10
    set duped to SimFdTable.table_dup(a.table, a.fd)
    expect duped.ok to be yes
    set l to SimFdTable.table_lseek(duped.table, a.fd, 4, SEEK_SET)
    expect l.ok to be yes
    expect l.offset to be 4
    set t to l.table
    expect SimFdTable.table_offset(t, a.fd) to be 4
    expect SimFdTable.table_offset(t, duped.fd) to be 4
    expect SimFdTable.table_refs(t, a.fd) to be 2

    set reopen to SimFdTable.table_open(t, "/trunc-data", O_RDONLY + O_CREAT)
    expect reopen.ok to be yes
    expect reopen.entry.size to be 10
    expect length(reopen.table.files) to be 1
    expect reopen.table.files[0].size to be 10
    expect SimFdTable.table_offset(reopen.table, a.fd) to be 4
    expect SimFdTable.table_offset(reopen.table, duped.fd) to be 4
    expect SimFdTable.table_offset(reopen.table, reopen.fd) to be 0
    set tr to reopen.table
    set gen_before to SimFdTable.table_generation(tr)

    set missing_trunc to SimFdTable.table_open(tr, "/absent-trunc", O_WRONLY + O_TRUNC)
    expect missing_trunc.ok to be no
    expect missing_trunc.reason to be "not_found"
    expect missing_trunc.errno to be ENOENT
    expect SimFdTable.table_generation(missing_trunc.table) to be gen_before
    expect length(missing_trunc.table.files) to be 1
    expect SimFdTable.table_open_count(missing_trunc.table) to be 3

    set trunc to SimFdTable.table_open(tr, "/trunc-data", O_WRONLY + O_TRUNC)
    expect trunc.ok to be yes
    expect trunc.entry.size to be 0
    expect length(trunc.table.files) to be 1
    expect trunc.table.files[0].size to be 0
    expect SimFdTable.table_get(trunc.table, a.fd).ofd.size to be 0
    expect SimFdTable.table_get(trunc.table, duped.fd).ofd.size to be 0
    expect SimFdTable.table_get(trunc.table, reopen.fd).ofd.size to be 0
    expect SimFdTable.table_offset(trunc.table, a.fd) to be 4
    expect SimFdTable.table_offset(trunc.table, duped.fd) to be 4
    expect SimFdTable.table_offset(trunc.table, trunc.fd) to be 0
    expect SimFdTable.table_refs(trunc.table, a.fd) to be 2
    expect SimFdTable.table_refs(trunc.table, reopen.fd) to be 1
    expect SimFdTable.table_generation(trunc.table) to be gen_before + 1
end

test "fd-table-dup: result table copies isolate every nested collection and root from source mutation"
    import SimFdTable
    import SimFdTableTestHooks
    set base to SimFdTable.table_new(8)
    set rooted to SimFdTable.table_set_root(base, "/sandbox")
    expect rooted.ok to be yes
    expect rooted.root to be "/sandbox"
    set f to SimFdTable.table_open_sized(rooted.table, "/sandbox/file", O_RDWR + O_CREAT, 12)
    expect f.ok to be yes
    set duped to SimFdTable.table_dup(f.table, f.fd)
    expect duped.ok to be yes
    set linked to SimFdTable.table_add_symlink(duped.table, "/sandbox/link", "/sandbox/file")
    expect linked.ok to be yes
    set mounted to SimFdTable.table_add_mount(linked.table, "/sandbox/mnt", "/sandbox/real")
    expect mounted.ok to be yes
    set t to mounted.table
    set gen0 to SimFdTable.table_generation(t)
    set epoch0 to t.policy_epoch
    set got to SimFdTable.table_get(t, f.fd)
    expect got.ok to be yes
    set copy to got.table
    expect copy.root to be "/sandbox"
    expect SimFdTable.table_generation(copy) to be gen0

    set raw_slot to copy.slots[f.fd]
    set raw_slot.open to no
    set raw_slot.ofd to 99
    set raw_slot.cloexec to yes
    set copy.slots to SimFdTable.list_set(copy.slots, f.fd, raw_slot)

    set raw_ofd to copy.ofds[f.ofd_id]
    set raw_ofd.refs to 777
    set raw_ofd.open to no
    set raw_ofd.path to "/mutated/ofd"
    set raw_ofd.guard_path to "/mutated/guard"
    set copy.ofds to SimFdTable.list_set(copy.ofds, f.ofd_id, raw_ofd)

    set raw_file to copy.files[0]
    set raw_file.path to "/mutated/file"
    set raw_file.size to 999
    set copy.files to SimFdTable.list_set(copy.files, 0, raw_file)

    set raw_link to copy.symlinks[0]
    set raw_link.path to "/mutated/link"
    set raw_link.target to "/mutated/target"
    set copy.symlinks to SimFdTable.list_set(copy.symlinks, 0, raw_link)

    set raw_mount to copy.mounts[0]
    set raw_mount.path to "/mutated/mnt"
    set raw_mount.target to "/mutated/real"
    set copy.mounts to SimFdTable.list_set(copy.mounts, 0, raw_mount)

    set copy.root to "/mutated-root"
    set copy.free_ofd_ids to push(copy.free_ofd_ids, 5)
    set copy.fault_next to "add_ofd_fail"
    set copy.view to yes

    expect copy.slots[f.fd].open to be no
    expect copy.slots[f.fd].ofd to be 99
    expect copy.slots[f.fd].cloexec to be yes
    expect copy.ofds[f.ofd_id].refs to be 777
    expect copy.ofds[f.ofd_id].path to be "/mutated/ofd"
    expect copy.files[0].size to be 999
    expect copy.symlinks[0].target to be "/mutated/target"
    expect copy.mounts[0].target to be "/mutated/real"
    expect copy.root to be "/mutated-root"
    expect copy.fault_next to be "add_ofd_fail"
    expect copy.view to be yes
    expect length(copy.free_ofd_ids) to be 1

    expect t.slots[f.fd].open to be yes
    expect t.slots[f.fd].ofd to be f.ofd_id
    expect t.slots[f.fd].cloexec to be no
    expect t.slots[duped.fd].ofd to be f.ofd_id
    expect t.ofds[f.ofd_id].refs to be 2
    expect t.ofds[f.ofd_id].open to be yes
    expect t.ofds[f.ofd_id].path to be "/sandbox/file"
    expect t.ofds[f.ofd_id].guard_path to be "/sandbox/file"
    expect length(t.files) to be 1
    expect t.files[0].path to be "/sandbox/file"
    expect t.files[0].size to be 12
    expect length(t.symlinks) to be 1
    expect t.symlinks[0].path to be "/sandbox/link"
    expect t.symlinks[0].target to be "/sandbox/file"
    expect length(t.mounts) to be 1
    expect t.mounts[0].path to be "/sandbox/mnt"
    expect t.mounts[0].target to be "/sandbox/real"
    expect t.root to be "/sandbox"
    expect length(t.free_ofd_ids) to be 0
    expect t.fault_next to be ""
    expect t.view to be no
    expect t.policy_epoch to be epoch0
    expect SimFdTable.table_generation(t) to be gen0
    expect SimFdTable.table_open_count(t) to be 2
    expect SimFdTable.table_refs(t, f.fd) to be 2

    set failed_copy to SimFdTable.table_get(t, 99)
    expect failed_copy.ok to be no
    set bad_copy to failed_copy.table
    set bad_copy.root to "/mutated-bad-root"
    set bad_copy.slots to []
    set bad_copy.ofds to []
    set bad_copy.files to []
    set bad_copy.symlinks to []
    set bad_copy.mounts to []
    expect t.root to be "/sandbox"
    expect length(t.slots) to be 8
    expect length(t.ofds) to be 1
    expect length(t.files) to be 1
    expect length(t.symlinks) to be 1
    expect length(t.mounts) to be 1
end

test "fd-table-dup: non-number and non-finite inputs across entry points preserve generation and state"
    import SimFdTable
    import SimFdTableTestHooks
    set nz to 0 - 0.0
    expect is_number(nz) to be yes
    expect SimFdTable.is_finite_number(nz) to be yes
    expect SimFdTable.is_whole_number(nz) to be yes
    expect SimFdTable.valid_integer(nz, 0, 4) to be yes
    set zopen to SimFdTable.table_open_sized(SimFdTable.table_new(4), "/zero-size", O_RDWR + O_CREAT, nz)
    expect zopen.ok to be yes
    expect zopen.entry.size to be 0
    set zset to SimFdTable.table_set_offset(zopen.table, zopen.fd, nz)
    expect zset.ok to be yes
    expect zset.offset to be 0
    set zseek to SimFdTable.table_lseek(zset.table, zopen.fd, nz, SEEK_SET)
    expect zseek.ok to be yes
    expect zseek.offset to be 0
    set zdup to SimFdTable.table_dup_min(zseek.table, zopen.fd, nz)
    expect zdup.ok to be yes
    expect zdup.fd to be 1
    set zflags to SimFdTable.table_set_status_flags(zseek.table, zopen.fd, nz)
    expect zflags.ok to be yes
    expect zflags.flags to be O_RDWR + O_CREAT

    set opened to SimFdTable.table_open_sized(SimFdTable.table_new(8), "/numeric-file", O_RDWR + O_CREAT, 10)
    expect opened.ok to be yes
    set t to opened.table
    set gen0 to SimFdTable.table_generation(t)
    set bads to [nothing, yes, no, "", "0", "1", "42", "NaN", "nan", "Infinity", "-Infinity", "+Infinity", "inf", 1.5, 0 - 0.5, 0 - 1, 0 - MAX_BYTES, MAX_BYTES + 1, 1e308, 0 - 1e308]
    for each bad in bads
        set nt to SimFdTable.table_new(bad)
        expect nt.ok to be no
        expect nt.reason to be "bad_limit"
        expect nt.errno to be EINVAL

        set os to SimFdTable.table_open_sized(t, "/bad-num", O_RDWR + O_CREAT, bad)
        expect os.ok to be no
        expect os.reason to be "bad_size"
        expect os.errno to be EINVAL
        expect SimFdTable.table_generation(os.table) to be gen0

        set oknd to SimFdTable.table_open_kind(t, "/bad-num", O_RDWR, "file", bad)
        expect oknd.ok to be no
        expect oknd.reason to be "bad_size"
        expect oknd.errno to be EINVAL
        expect SimFdTable.table_generation(oknd.table) to be gen0

        set ao to SimFdTable.table_add_ofd(t, "file", "/bad-num", O_RDWR + O_CREAT, bad)
        expect ao.ok to be no
        expect ao.reason to be "bad_size"
        expect ao.errno to be EINVAL
        expect SimFdTable.table_generation(ao.table) to be gen0

        set sy to SimFdTable.table_sync_file(t, "/numeric-file", bad)
        expect sy.ok to be no
        expect sy.reason to be "bad_size"
        expect sy.errno to be EINVAL
        expect SimFdTable.table_generation(sy.table) to be gen0

        set rd to SimFdTable.table_read(t, opened.fd, bad)
        expect rd.ok to be no
        expect rd.reason to be "bad_length"
        expect rd.errno to be EINVAL
        expect SimFdTable.table_generation(rd.table) to be gen0

        set wr to SimFdTable.table_write(t, opened.fd, bad)
        expect wr.ok to be no
        expect wr.reason to be "bad_length"
        expect wr.errno to be EINVAL
        expect SimFdTable.table_generation(wr.table) to be gen0

        set adv to SimFdTable.table_advance_read(t, opened.fd, bad)
        expect adv.ok to be no
        expect adv.reason to be "bad_length"
        expect adv.errno to be EINVAL
        expect SimFdTable.table_generation(adv.table) to be gen0

        set so to SimFdTable.table_set_offset(t, opened.fd, bad)
        expect so.ok to be no
        expect so.reason to be "bad_offset"
        expect so.errno to be EINVAL
        expect SimFdTable.table_generation(so.table) to be gen0

        set ls to SimFdTable.table_lseek(t, opened.fd, bad, SEEK_SET)
        expect ls.ok to be no
        expect ls.reason to be "bad_offset"
        expect ls.errno to be EINVAL
        expect SimFdTable.table_generation(ls.table) to be gen0

        set dm to SimFdTable.table_dup_min(t, opened.fd, bad)
        expect dm.ok to be no
        expect dm.reason to be "bad_min_fd"
        expect dm.errno to be EINVAL
        expect SimFdTable.table_generation(dm.table) to be gen0

        set dmf to SimFdTable.table_dup_min_flags(t, opened.fd, bad, O_CLOEXEC)
        expect dmf.ok to be no
        expect dmf.reason to be "bad_min_fd"
        expect dmf.errno to be EINVAL
        expect dmf.cloexec to be no
        expect SimFdTable.table_generation(dmf.table) to be gen0

        set al to SimFdTable.table_alloc_slot(t, bad)
        expect al.ok to be no
        expect al.reason to be "bad_min_fd"
        expect al.errno to be EINVAL
        expect SimFdTable.table_generation(al.table) to be gen0

        set gt to SimFdTable.table_get(t, bad)
        expect gt.ok to be no
        expect gt.reason to be "bad_fd"
        expect gt.errno to be EBADF
        expect SimFdTable.table_generation(gt.table) to be gen0

        set du to SimFdTable.table_dup(t, bad)
        expect du.ok to be no
        expect du.reason to be "bad_fd"
        expect du.errno to be EBADF
        expect SimFdTable.table_generation(du.table) to be gen0

        set cl to SimFdTable.table_close(t, bad)
        expect cl.ok to be no
        expect cl.reason to be "bad_fd"
        expect cl.errno to be EBADF
        expect SimFdTable.table_generation(cl.table) to be gen0

        set sc to SimFdTable.table_set_cloexec(t, bad, yes)
        expect sc.ok to be no
        expect sc.reason to be "bad_fd"
        expect sc.errno to be EBADF
        expect SimFdTable.table_generation(sc.table) to be gen0

        set d2n to SimFdTable.table_dup2(t, opened.fd, bad)
        expect d2n.ok to be no
        expect d2n.reason to be "bad_fd"
        expect d2n.errno to be EBADF
        expect SimFdTable.table_generation(d2n.table) to be gen0

        set d3n to SimFdTable.table_dup3(t, opened.fd, bad, 0)
        expect d3n.ok to be no
        expect d3n.reason to be "bad_fd"
        expect d3n.errno to be EBADF
        expect SimFdTable.table_generation(d3n.table) to be gen0

        set sf to SimFdTable.table_set_status_flags(t, opened.fd, bad)
        expect sf.ok to be no
        expect sf.reason to be "bad_flags"
        expect sf.errno to be EINVAL
        expect SimFdTable.table_generation(sf.table) to be gen0

        set mf to SimFdTable.table_dup_min_flags(t, opened.fd, 2, bad)
        expect mf.ok to be no
        expect mf.reason to be "bad_flags"
        expect mf.errno to be EINVAL
        expect SimFdTable.table_generation(mf.table) to be gen0

        set d3f to SimFdTable.table_dup3(t, opened.fd, 2, bad)
        expect d3f.ok to be no
        expect d3f.reason to be "bad_flags"
        expect d3f.errno to be EINVAL
        expect SimFdTable.table_generation(d3f.table) to be gen0

    end
    set non_counter_bads to [nothing, yes, no, "", "0", "1", "42", "NaN", "nan", "Infinity", "-Infinity", "+Infinity", "inf", 1.5, 0 - 0.5]
    for each cbad in non_counter_bads
        expect SimFdTable.counter_add(7, cbad) to be 7
        expect SimFdTable.counter_add(cbad, 5) to be 5
        expect SimFdTable.counter_try_add(1, cbad).ok to be no
        expect SimFdTable.counter_try_add(cbad, 1).ok to be no
    end

    expect SimFdTable.table_open_count(t) to be 1
    expect length(t.files) to be 1
    expect t.files[0].path to be "/numeric-file"
    expect t.files[0].size to be 10
    expect SimFdTable.table_refs(t, opened.fd) to be 1
    expect SimFdTable.table_offset(t, opened.fd) to be 0
    expect t.slots[opened.fd].cloexec to be no
    expect t.ofds[opened.ofd_id].reads to be 0
    expect t.ofds[opened.ofd_id].writes to be 0
    expect t.ofds[opened.ofd_id].seeks to be 0
    expect SimFdTable.table_generation(t) to be gen0
end
