test "fd-table-dup: new tables bound their slot arrays and expose stable limits"
    import SimFdTable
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
    expect d.limit to be MAX_FDS
    expect length(d.slots) to be MAX_FDS
    set neg to SimFdTable.table_new(-7)
    expect neg.limit to be MAX_FDS
end

test "fd-table-dup: open allocates the lowest free descriptor and validates access flags"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/etc/a", O_RDWR)
    expect a.ok to be yes
    expect a.fd to be 0
    expect a.entry.path to be "/etc/a"
    expect a.entry.kind to be "file"
    expect a.entry.readable to be yes
    expect a.entry.writable to be yes
    expect a.entry.offset to be 0
    expect a.entry.refs to be 1
    set t to a.table
    set b to SimFdTable.table_open(t, "/etc/b", O_RDONLY)
    expect b.ok to be yes
    expect b.fd to be 1
    expect b.entry.readable to be yes
    expect b.entry.writable to be no
    set t to b.table
    set c to SimFdTable.table_open(t, "/etc/c", O_WRONLY)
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
    set t to SimFdTable.table_new(8)
    set clo to SimFdTable.table_open(t, "/etc/clo", O_RDONLY + O_CLOEXEC)
    expect clo.ok to be yes
    expect clo.entry.flags to be O_RDONLY + O_CLOEXEC
    expect clo.table.slots[clo.fd].cloexec to be yes
    set t to clo.table
    set app to SimFdTable.table_open(t, "/var/log", O_WRONLY + O_APPEND)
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
    set plain to SimFdTable.table_open(w2.table, "/tmp/plain", O_WRONLY)
    expect plain.table.slots[plain.fd].cloexec to be no
end

test "fd-table-dup: dup shares one open file description and preserves independent descriptor flags"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/etc/a", O_RDWR, 20)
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
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/etc/data", O_RDWR, 10)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/etc/a", O_RDWR, 10)
    set t to a.table
    set b to SimFdTable.table_open_sized(t, "/etc/a", O_RDWR, 10)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDONLY)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDONLY)
    set t to b.table
    set c to SimFdTable.table_open(t, "/c", O_RDONLY)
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
    set t to SimFdTable.table_new(3)
    set a to SimFdTable.table_open(t, "/a", O_RDONLY)
    set b to SimFdTable.table_open(a.table, "/b", O_RDONLY)
    set c to SimFdTable.table_open(b.table, "/c", O_RDONLY)
    expect c.fd to be 2
    set t to c.table
    set full to SimFdTable.table_open(t, "/d", O_RDONLY)
    expect full.ok to be no
    expect full.errno to be EMFILE
    expect full.reason to be "emfile"
    expect SimFdTable.table_open_count(full.table) to be 3
    expect length(full.table.ofds) to be 3
    set dup_full to SimFdTable.table_dup(t, 0)
    expect dup_full.ok to be no
    expect dup_full.errno to be EMFILE
    expect SimFdTable.table_refs(t, 0) to be 1
    set closed to SimFdTable.table_close(t, 1)
    set t to closed.table
    set reuse to SimFdTable.table_dup(t, 0)
    expect reuse.ok to be yes
    expect reuse.fd to be 1
    expect reuse.table.dup_count to be 1
end

test "fd-table-dup: dup2 replaces a target descriptor and closes it exactly once"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/a", O_RDWR, 5)
    set t to a.table
    set b to SimFdTable.table_open_sized(t, "/b", O_RDWR, 9)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR + O_CLOEXEC)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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
    set t to SimFdTable.table_new(8)
    set ro to SimFdTable.table_open(t, "/a", O_RDONLY)
    set t to ro.table
    set dro to SimFdTable.table_dup(t, ro.fd)
    set t to dro.table
    set wr_bad to SimFdTable.table_write(t, dro.fd, 4)
    expect wr_bad.ok to be no
    expect wr_bad.errno to be EBADF
    expect wr_bad.reason to be "not_writable"
    set wo to SimFdTable.table_open(wr_bad.table, "/b", O_WRONLY)
    set t to wo.table
    set rd_bad to SimFdTable.table_read(t, wo.fd, 4)
    expect rd_bad.ok to be no
    expect rd_bad.errno to be EBADF
    expect rd_bad.reason to be "not_readable"
    set rw to SimFdTable.table_open(rd_bad.table, "/c", O_RDWR)
    set t to rw.table
    set wr to SimFdTable.table_write(t, rw.fd, 4)
    expect wr.ok to be yes
    set rd to SimFdTable.table_read(wr.table, rw.fd, 4)
    expect rd.ok to be yes
    expect rd.read to be 0
end

test "fd-table-dup: lseek applies shared-offset semantics and validates arguments"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open_sized(t, "/a", O_RDWR, 10)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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
    expect SimFdTable.fdtable_new(5).limit to be 5
    expect SimFdTable.fdt_new(6).limit to be 6
    expect SimFdTable.new_fd_table(7).limit to be 7
    set t to SimFdTable.new_fd_table(8)
    set a to SimFdTable.fd_open(t, "/alias/a", O_RDWR)
    expect a.ok to be yes
    expect a.entry.path to be "/alias/a"
    set t to a.table
    set b to SimFdTable.fd_alloc(t, "/alias/b", O_RDONLY)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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

test "fd-table-dup: explicit open file descriptions can be installed and duped directly"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set added to SimFdTable.table_add_ofd(t, "pipe", "/dev/pipe", O_RDWR, 0)
    expect added.ok to be yes
    expect added.ofd_id to be 0
    set t to added.table
    set ins to SimFdTable.table_install(t, 2, added.ofd_id, yes)
    expect ins.ok to be yes
    expect ins.table.slots[2].cloexec to be yes
    set t to ins.table
    expect SimFdTable.table_get(t, 2).entry.kind to be "pipe"
    set d to SimFdTable.table_dup(t, 2)
    expect d.fd to be 0
    expect d.refs to be 2
    set t to d.table
    set bad_install to SimFdTable.table_install(t, 9, 0, no)
    expect bad_install.ok to be no
    expect bad_install.reason to be "bad_fd"
    set bad_add to SimFdTable.table_add_ofd(t, "pipe", "/dev/bad", 3, 0)
    expect bad_add.ok to be no
    expect bad_add.reason to be "bad_flags"
end

test "fd-table-dup: install rejects invalid and closed open file descriptions"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set added to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, 0)
    set t to added.table
    set neg to SimFdTable.table_install(t, 1, 0 - 1, no)
    expect neg.ok to be no
    expect neg.reason to be "bad_ofd"
    expect neg.errno to be EBADF
    expect SimFdTable.table_open_count(neg.table) to be 0
    set high to SimFdTable.table_install(t, 1, 99, no)
    expect high.ok to be no
    expect high.reason to be "bad_ofd"
    expect high.errno to be EBADF
    expect length(high.table.ofds) to be 1
    set ok1 to SimFdTable.table_install(t, 0, added.ofd_id, no)
    expect ok1.ok to be yes
    set closed_table to SimFdTable.table_close(ok1.table, 0)
    expect closed_table.ok to be yes
    set closed to SimFdTable.table_install(closed_table.table, 1, added.ofd_id, no)
    expect closed.ok to be no
    expect closed.reason to be "closed"
    expect closed.errno to be EBADF
    expect SimFdTable.table_open_count(closed.table) to be 0
    expect closed.table.slots[1] to be nothing
end

test "fd-table-dup: install over an occupied slot releases the old description without accounting drift"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set b to SimFdTable.table_add_ofd(t, "file", "/b", O_RDWR, 0)
    set t to b.table
    set ins to SimFdTable.table_install(t, 0, b.ofd_id, yes)
    expect ins.ok to be yes
    set t to ins.table
    expect SimFdTable.table_open_count(t) to be 1
    expect SimFdTable.table_ofd_count(t) to be 1
    expect SimFdTable.table_refs(t, 0) to be 1
    expect SimFdTable.table_get(t, 0).entry.path to be "/b"
    expect t.slots[0].cloexec to be yes
    set old to SimFdTable.ofd_get(t, a.ofd_id)
    expect old.ok to be no
    expect old.reason to be "closed"
    set again to SimFdTable.table_install(t, 0, b.ofd_id, no)
    expect again.ok to be yes
    expect again.table.slots[0].cloexec to be no
    expect SimFdTable.table_refs(again.table, 0) to be 1
    expect SimFdTable.table_open_count(again.table) to be 1
    set c to SimFdTable.table_close(again.table, 0)
    expect c.refs to be 0
    expect SimFdTable.table_open_count(c.table) to be 0
    expect SimFdTable.table_ofd_count(c.table) to be 0
end

test "fd-table-dup: closed open file descriptions are recycled and growth stays bounded"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set i to 0
    while i < 32
        set o to SimFdTable.table_open(t, "/cycle", O_RDWR)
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
    set t to SimFdTable.table_new(2)
    set a to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, 0)
    expect a.ok to be yes
    set t to a.table
    set b to SimFdTable.table_add_ofd(t, "file", "/b", O_RDWR, 0)
    expect b.ok to be yes
    set t to b.table
    set over to SimFdTable.table_add_ofd(t, "file", "/c", O_RDWR, 0)
    expect over.ok to be no
    expect over.reason to be "emfile"
    expect over.errno to be EMFILE
    expect length(over.table.ofds) to be 2
    set ia to SimFdTable.table_install(t, 0, a.ofd_id, no)
    expect ia.ok to be yes
    set c to SimFdTable.table_close(ia.table, 0)
    expect c.ok to be yes
    set reused to SimFdTable.table_add_ofd(c.table, "file", "/reuse", O_RDWR, 0)
    expect reused.ok to be yes
    expect reused.ofd_id to be a.ofd_id
    expect length(reused.table.ofds) to be 2
end

test "fd-table-dup: sizes and I/O lengths are validated before mutation"
    import SimFdTable
    expect MAX_BYTES > 0 to be yes
    set t to SimFdTable.table_new(4)
    set neg_size to SimFdTable.table_open_sized(t, "/a", O_RDWR, 0 - 1)
    expect neg_size.ok to be no
    expect neg_size.reason to be "bad_size"
    expect neg_size.errno to be EINVAL
    expect SimFdTable.table_open_count(neg_size.table) to be 0
    expect length(neg_size.table.ofds) to be 0
    set big_size to SimFdTable.table_open_sized(t, "/a", O_RDWR, MAX_BYTES + 1)
    expect big_size.ok to be no
    expect big_size.reason to be "bad_size"
    expect big_size.errno to be EINVAL
    expect SimFdTable.table_open_count(big_size.table) to be 0
    set neg_add to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, 0 - 5)
    expect neg_add.ok to be no
    expect neg_add.reason to be "bad_size"
    expect neg_add.errno to be EINVAL
    set big_add to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, MAX_BYTES + 1)
    expect big_add.ok to be no
    expect big_add.reason to be "bad_size"
    expect big_add.errno to be EINVAL
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR, 4)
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

test "fd-table-dup: install same ofd is idempotent and does not leak refs or drift counts"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, 0)
    set t to a.table
    set ins to SimFdTable.table_install(t, 1, a.ofd_id, no)
    expect ins.ok to be yes
    set t to ins.table
    expect SimFdTable.table_refs(t, 1) to be 1
    expect SimFdTable.table_open_count(t) to be 1
    set again to SimFdTable.table_install(t, 1, a.ofd_id, yes)
    expect again.ok to be yes
    set t to again.table
    expect SimFdTable.table_refs(t, 1) to be 1
    expect SimFdTable.table_open_count(t) to be 1
    expect t.slots[1].cloexec to be yes
    set off to SimFdTable.table_install(t, 1, a.ofd_id, no)
    expect off.ok to be yes
    expect off.table.slots[1].cloexec to be no
    expect SimFdTable.table_refs(off.table, 1) to be 1
    expect SimFdTable.table_open_count(off.table) to be 1
end

test "fd-table-dup: lseek and set_offset reject offsets beyond MAX_BYTES"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR, 10)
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
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR, 0)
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
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open(t, "/a", O_RDWR)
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

test "fd-table-dup: open refuses when ofd storage is exhausted but slot space exists"
    import SimFdTable
    set t to SimFdTable.table_new(2)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR)
    set t to b.table
    set c to SimFdTable.table_close(t, 0)
    set t to c.table
    set d to SimFdTable.table_close(t, 1)
    set t to d.table
    expect SimFdTable.table_open_count(t) to be 0
    expect length(t.ofds) to be 2
    set r1 to SimFdTable.table_open(t, "/r1", O_RDWR)
    expect r1.ok to be yes
    set t to r1.table
    set r2 to SimFdTable.table_open(t, "/r2", O_RDWR)
    expect r2.ok to be yes
    set t to r2.table
    set r3 to SimFdTable.table_open(t, "/r3", O_RDWR)
    expect r3.ok to be no
    expect r3.errno to be EMFILE
    expect SimFdTable.table_open_count(r3.table) to be 2
end

test "fd-table-dup: F_DUPFD_CLOEXEC allocates above the minimum and marks only the new descriptor"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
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
    set t to SimFdTable.new_fd_table(8)
    set a to SimFdTable.fd_open(t, "/alias/dupfd", O_RDWR)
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
    set big to SimFdTable.table_new(MAX_FDS + 1)
    expect big.limit to be MAX_FDS
    expect length(big.slots) to be MAX_FDS
    set frac to SimFdTable.table_new(3.5)
    expect frac.limit to be MAX_FDS
    expect length(frac.slots) to be MAX_FDS
    set huge to SimFdTable.table_new(1e308)
    expect huge.limit to be MAX_FDS
    expect length(huge.slots) to be MAX_FDS
    set huge_neg to SimFdTable.table_new(0 - 1e308)
    expect huge_neg.limit to be MAX_FDS
    expect length(huge_neg.slots) to be MAX_FDS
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
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR, 4)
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
    set bad_size to SimFdTable.table_open_sized(t, "/b", O_RDWR, 1.5)
    expect bad_size.ok to be no
    expect bad_size.reason to be "bad_size"
    expect bad_size.errno to be EINVAL
    set bad_add to SimFdTable.table_add_ofd(t, "file", "/b", O_RDWR, 1.5)
    expect bad_add.ok to be no
    expect bad_add.reason to be "bad_size"
    expect bad_add.errno to be EINVAL
    set bad_min to SimFdTable.table_dup_min(t, 0, 2.5)
    expect bad_min.ok to be no
    expect bad_min.reason to be "bad_min_fd"
    expect bad_min.errno to be EINVAL
    set bad_get to SimFdTable.table_get(t, 0.5)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    set bad_install to SimFdTable.table_install(t, 0.5, o.ofd_id, no)
    expect bad_install.ok to be no
    expect bad_install.reason to be "bad_fd"
    expect bad_install.errno to be EBADF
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
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR, 4)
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
    set t to SimFdTable.table_new(8)
    set nil_path to SimFdTable.table_open(t, nothing, O_RDONLY)
    expect nil_path.ok to be no
    expect nil_path.reason to be "bad_path"
    expect nil_path.errno to be EINVAL
    expect SimFdTable.table_open_count(nil_path.table) to be 0
    set empty to SimFdTable.table_open(t, "", O_RDONLY)
    expect empty.ok to be no
    expect empty.reason to be "bad_path"
    expect empty.errno to be EINVAL
    set nul to SimFdTable.table_open(t, bytes_text([47, 0, 97]), O_RDONLY)
    expect nul.ok to be no
    expect nul.reason to be "bad_path"
    expect nul.errno to be EINVAL
    set newline to SimFdTable.table_open(t, "/a\nb", O_RDONLY)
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
    set long to SimFdTable.table_open(t, long_path, O_RDONLY)
    expect long.ok to be no
    expect long.reason to be "bad_path"
    expect long.errno to be EINVAL
    set bad_add to SimFdTable.table_add_ofd(t, "file", nothing, O_RDWR, 0)
    expect bad_add.ok to be no
    expect bad_add.reason to be "bad_path"
    expect bad_add.errno to be EINVAL
    expect SimFdTable.table_open_count(bad_add.table) to be 0
    expect length(bad_add.table.ofds) to be 0
    set ok to SimFdTable.table_open(t, "/valid", O_RDONLY)
    expect ok.ok to be yes
    expect ok.entry.path to be "/valid"
end

test "fd-table-dup: open flags reject unknown bits and preserve O_CLOEXEC exactly"
    import SimFdTable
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
    set bad_add to SimFdTable.table_add_ofd(t, "file", "/a", 256, 0)
    expect bad_add.ok to be no
    expect bad_add.reason to be "bad_flags"
    expect bad_add.errno to be EINVAL
    set all_flags to O_RDWR + O_CLOEXEC + O_APPEND + O_CREAT + O_EXCL + O_TRUNC
    set ok to SimFdTable.table_open(t, "/a", all_flags)
    expect ok.ok to be yes
    expect ok.entry.flags to be all_flags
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
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR, 10)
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
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open(t, "/a", O_RDWR + O_CLOEXEC)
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

test "fd-table-dup: install normalizes close-on-exec arguments and rejects invalid values"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, 0)
    set t to o.table
    set ins to SimFdTable.table_install(t, 0, o.ofd_id, yes)
    expect ins.ok to be yes
    set t to ins.table
    set bad_num to SimFdTable.table_install(t, 1, o.ofd_id, 1)
    expect bad_num.ok to be no
    expect bad_num.reason to be "bad_cloexec"
    expect bad_num.errno to be EINVAL
    expect bad_num.table.slots[1] to be nothing
    expect SimFdTable.table_open_count(bad_num.table) to be 1
    expect SimFdTable.table_refs(bad_num.table, 0) to be 1
    set bad_text to SimFdTable.table_install(t, 1, o.ofd_id, "no")
    expect bad_text.ok to be no
    expect bad_text.reason to be "bad_cloexec"
    expect bad_text.errno to be EINVAL
    expect bad_text.table.slots[1] to be nothing
    set bad_nil to SimFdTable.table_install(t, 0, o.ofd_id, nothing)
    expect bad_nil.ok to be no
    expect bad_nil.reason to be "bad_cloexec"
    expect bad_nil.errno to be EINVAL
    expect bad_nil.table.slots[0].cloexec to be yes
    expect SimFdTable.table_refs(bad_nil.table, 0) to be 1
    set same to SimFdTable.table_install(t, 0, o.ofd_id, no)
    expect same.ok to be yes
    expect same.table.slots[0].cloexec to be no
    expect SimFdTable.table_refs(same.table, 0) to be 1
end

test "fd-table-dup: raw reference mutators cannot close an open file description still in use"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, 0)
    set t to o.table
    set ins to SimFdTable.table_install(t, 0, o.ofd_id, no)
    set t to ins.table
    set bad_dec to SimFdTable.ofd_ref_dec(t, o.ofd_id)
    expect bad_dec.ok to be no
    expect bad_dec.reason to be "ref_underflow"
    expect SimFdTable.table_get(t, 0).ok to be yes
    expect SimFdTable.table_ofd_count(t) to be 1
    expect SimFdTable.table_refs(t, 0) to be 1
    set inc to SimFdTable.ofd_ref_inc(t, o.ofd_id)
    expect inc.ok to be yes
    expect inc.ofd.refs to be 2
    set over to SimFdTable.ofd_ref_inc(inc.table, o.ofd_id)
    expect over.ok to be no
    expect over.reason to be "ref_overflow"
    expect over.ofd.refs to be 2
    set balanced to SimFdTable.ofd_ref_dec(over.table, o.ofd_id)
    expect balanced.ok to be yes
    expect balanced.ofd.refs to be 1
    set bad_again to SimFdTable.ofd_ref_dec(balanced.table, o.ofd_id)
    expect bad_again.ok to be no
    expect bad_again.reason to be "ref_underflow"
    expect SimFdTable.table_get(bad_again.table, 0).ok to be yes
    set closed to SimFdTable.table_close(bad_again.table, 0)
    expect closed.ok to be yes
    expect closed.refs to be 0
    expect SimFdTable.table_ofd_count(closed.table) to be 0
    set closed_dec to SimFdTable.ofd_ref_dec(closed.table, o.ofd_id)
    expect closed_dec.ok to be no
    expect closed_dec.reason to be "closed"
end

test "fd-table-dup: paths reject parent-directory traversal segments"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set bare to SimFdTable.table_open(t, "..", O_RDONLY)
    expect bare.ok to be no
    expect bare.reason to be "bad_path"
    expect bare.errno to be EINVAL
    set leading to SimFdTable.table_open(t, "/../etc/passwd", O_RDONLY)
    expect leading.ok to be no
    expect leading.reason to be "bad_path"
    expect leading.errno to be EINVAL
    set middle to SimFdTable.table_open(t, "/a/../b", O_RDONLY)
    expect middle.ok to be no
    expect middle.reason to be "bad_path"
    expect middle.errno to be EINVAL
    set trailing to SimFdTable.table_open(t, "/a/..", O_RDONLY)
    expect trailing.ok to be no
    expect trailing.reason to be "bad_path"
    expect trailing.errno to be EINVAL
    set dotted to SimFdTable.table_open(t, "/a/..hidden", O_RDONLY)
    expect dotted.ok to be yes
    set double_dotted to SimFdTable.table_open(dotted.table, "/a..b", O_RDONLY)
    expect double_dotted.ok to be yes
    set triple to SimFdTable.table_open(double_dotted.table, "/a/.../b", O_RDONLY)
    expect triple.ok to be yes
    expect SimFdTable.table_open_count(triple.table) to be 3
end

test "fd-table-dup: paths must be absolute and canonical and reject unicode line and format controls"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set relative to SimFdTable.table_open(t, "relative/path", O_RDONLY)
    expect relative.ok to be no
    expect relative.reason to be "bad_path"
    expect relative.errno to be EINVAL
    set dot to SimFdTable.table_open(t, ".", O_RDONLY)
    expect dot.ok to be no
    expect dot.reason to be "bad_path"
    set root_dot to SimFdTable.table_open(t, "/.", O_RDONLY)
    expect root_dot.ok to be no
    expect root_dot.reason to be "bad_path"
    set trailing_dot to SimFdTable.table_open(t, "/a/.", O_RDONLY)
    expect trailing_dot.ok to be no
    expect trailing_dot.reason to be "bad_path"
    set inner_dot to SimFdTable.table_open(t, "/a/./b", O_RDONLY)
    expect inner_dot.ok to be no
    expect inner_dot.reason to be "bad_path"
    set leading_slash to SimFdTable.table_open(t, "//a", O_RDONLY)
    expect leading_slash.ok to be no
    expect leading_slash.reason to be "bad_path"
    set inner_slash to SimFdTable.table_open(t, "/a//b", O_RDONLY)
    expect inner_slash.ok to be no
    expect inner_slash.reason to be "bad_path"
    set trailing_slash to SimFdTable.table_open(t, "/a/", O_RDONLY)
    expect trailing_slash.ok to be no
    expect trailing_slash.reason to be "bad_path"
    set parent to SimFdTable.table_open(t, "/a/../b", O_RDONLY)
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
    set fits to SimFdTable.table_open(t, unicode_fits, O_RDONLY)
    expect fits.ok to be yes
    set unicode_long to unicode_fits + "é"
    set too_long_bytes to SimFdTable.table_open(t, unicode_long, O_RDONLY)
    expect too_long_bytes.ok to be no
    expect too_long_bytes.reason to be "bad_path"
    expect too_long_bytes.errno to be EINVAL
    set root to SimFdTable.table_open(t, "/", O_RDONLY)
    expect root.ok to be yes
    set plain to SimFdTable.table_open(root.table, "/a/b", O_RDONLY)
    expect plain.ok to be yes
    set unicode to SimFdTable.table_open(plain.table, "/héllo", O_RDONLY)
    expect unicode.ok to be yes
    set triple to SimFdTable.table_open(unicode.table, "/a/.../b", O_RDONLY)
    expect triple.ok to be yes
end

test "fd-table-dup: paths reject surrogate and noncharacter code points"
    import SimFdTable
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
    set before_surrogates to SimFdTable.table_open(t, bytes_text([47, 97, 237, 159, 191, 98]), O_RDONLY)
    expect before_surrogates.ok to be yes
    set after_surrogates to SimFdTable.table_open(before_surrogates.table, bytes_text([47, 97, 238, 128, 128, 98]), O_RDONLY)
    expect after_surrogates.ok to be yes
    set before_nonchar to SimFdTable.table_open(after_surrogates.table, bytes_text([47, 97, 239, 183, 143, 98]), O_RDONLY)
    expect before_nonchar.ok to be yes
    set after_nonchar to SimFdTable.table_open(before_nonchar.table, bytes_text([47, 97, 239, 183, 176, 98]), O_RDONLY)
    expect after_nonchar.ok to be yes
end

test "fd-table-dup: closing after a raw increment preserves the externally pinned description"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set inc to SimFdTable.ofd_ref_inc(t, a.ofd_id)
    expect inc.ok to be yes
    expect inc.ofd.refs to be 2
    expect SimFdTable.table_refs(inc.table, a.fd) to be 2
    set closed to SimFdTable.table_close(inc.table, a.fd)
    expect closed.ok to be yes
    expect closed.refs to be 1
    expect SimFdTable.table_open_count(closed.table) to be 0
    expect SimFdTable.table_ofd_count(closed.table) to be 1
    set still to SimFdTable.ofd_get(closed.table, a.ofd_id)
    expect still.ok to be yes
    expect still.ofd.open to be yes
    set busy to SimFdTable.table_ofd_release(closed.table, a.ofd_id)
    expect busy.ok to be yes
    expect busy.ofd.refs to be 0
    expect SimFdTable.table_ofd_count(busy.table) to be 0
    set gone to SimFdTable.ofd_get(busy.table, a.ofd_id)
    expect gone.ok to be no
    expect gone.reason to be "closed"
    set reopened to SimFdTable.table_open(busy.table, "/b", O_RDWR)
    expect reopened.ok to be yes
    expect reopened.ofd_id to be a.ofd_id
    expect reopened.entry.path to be "/b"
    expect SimFdTable.table_ofd_count(reopened.table) to be 1
end

test "fd-table-dup: externally pinned descriptions require an explicit final decrement to close"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set inc to SimFdTable.ofd_ref_inc(t, a.ofd_id)
    set t to inc.table
    set closed to SimFdTable.table_close(t, a.fd)
    expect closed.ok to be yes
    expect closed.refs to be 1
    set dropped to SimFdTable.ofd_ref_dec(closed.table, a.ofd_id)
    expect dropped.ok to be yes
    expect dropped.ofd.refs to be 0
    expect dropped.ofd.open to be no
    expect SimFdTable.table_ofd_count(dropped.table) to be 0
    expect length(dropped.table.free_ofd_ids) to be 1
    set under to SimFdTable.ofd_ref_dec(dropped.table, a.ofd_id)
    expect under.ok to be no
    expect under.reason to be "closed"
end

test "fd-table-dup: uninstalled descriptions can be released to reclaim ofd capacity"
    import SimFdTable
    set t to SimFdTable.table_new(2)
    set a to SimFdTable.table_add_ofd(t, "file", "/a", O_RDWR, 0)
    set t to a.table
    set b to SimFdTable.table_add_ofd(t, "file", "/b", O_RDWR, 0)
    set t to b.table
    set full to SimFdTable.table_add_ofd(t, "file", "/c", O_RDWR, 0)
    expect full.ok to be no
    expect full.reason to be "emfile"
    expect full.errno to be EMFILE
    set ra to SimFdTable.table_ofd_release(t, a.ofd_id)
    expect ra.ok to be yes
    expect SimFdTable.table_ofd_count(ra.table) to be 1
    set reuse to SimFdTable.table_add_ofd(ra.table, "file", "/reuse", O_RDWR, 0)
    expect reuse.ok to be yes
    expect reuse.ofd_id to be a.ofd_id
    expect length(reuse.table.ofds) to be 2
    set ins to SimFdTable.table_install(reuse.table, 0, reuse.ofd_id, no)
    expect ins.ok to be yes
    set busy to SimFdTable.table_ofd_release(ins.table, reuse.ofd_id)
    expect busy.ok to be no
    expect busy.reason to be "in_use"
    expect SimFdTable.table_get(busy.table, 0).ok to be yes
    set closed to SimFdTable.table_close(ins.table, 0)
    expect closed.ok to be yes
    set rb to SimFdTable.table_ofd_release(closed.table, b.ofd_id)
    expect rb.ok to be yes
    expect SimFdTable.table_ofd_count(rb.table) to be 0
    set again to SimFdTable.table_ofd_release(rb.table, reuse.ofd_id)
    expect again.ok to be no
    expect again.reason to be "closed"
    set bad to SimFdTable.table_ofd_release(rb.table, 99)
    expect bad.ok to be no
    expect bad.reason to be "bad_ofd"
    set c to SimFdTable.table_add_ofd(rb.table, "file", "/c", O_RDWR, 0)
    expect c.ok to be yes
    set aliased to SimFdTable.fd_ofd_release(c.table, c.ofd_id)
    expect aliased.ok to be yes
    expect SimFdTable.table_ofd_count(aliased.table) to be 0
end

test "fd-table-dup: dup2 and dup3 failures over an occupied target leave the old target intact"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set src to SimFdTable.table_add_ofd(t, "file", "/src", O_RDWR, 0)
    set t to src.table
    set dead to SimFdTable.table_add_ofd(t, "file", "/dead", O_RDWR, 0)
    set t to dead.table
    set dead_ofd to t.ofds[dead.ofd_id]
    set dead_ofd.open to no
    set t.ofds to SimFdTable.list_set(t.ofds, dead.ofd_id, dead_ofd)
    set ins to SimFdTable.table_install(t, 0, src.ofd_id, no)
    expect ins.ok to be yes
    set t to ins.table
    set stale to SimFdTable.slot_new(dead.ofd_id, no)
    set t.slots to SimFdTable.list_set(t.slots, 1, stale)
    set d2 to SimFdTable.table_dup2(t, 0, 1)
    expect d2.ok to be no
    expect d2.reason to be "closed"
    expect d2.errno to be EBADF
    expect d2.table.slots[1].ofd to be dead.ofd_id
    expect SimFdTable.table_refs(d2.table, 0) to be 1
    expect SimFdTable.table_get(d2.table, 1).reason to be "closed"
    expect d2.table.dup2_count to be 0
    expect length(d2.table.free_ofd_ids) to be 0
    set d3 to SimFdTable.table_dup3(t, 0, 1, O_CLOEXEC)
    expect d3.ok to be no
    expect d3.reason to be "closed"
    expect d3.errno to be EBADF
    expect d3.table.slots[1].ofd to be dead.ofd_id
    expect SimFdTable.table_refs(d3.table, 0) to be 1
    expect d3.table.dup3_count to be 0
    expect length(d3.table.free_ofd_ids) to be 0
end

test "fd-table-dup: free-list reuse skips live descriptions and never overwrites them"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set closed to SimFdTable.table_close(t, a.fd)
    set t to closed.table
    set t.free_ofd_ids to [a.ofd_id, a.ofd_id]
    set r1 to SimFdTable.table_add_ofd(t, "file", "/r1", O_RDWR, 0)
    expect r1.ok to be yes
    expect r1.ofd_id to be a.ofd_id
    expect r1.table.ofds[a.ofd_id].path to be "/r1"
    expect r1.table.ofds[a.ofd_id].open to be yes
    set r2 to SimFdTable.table_add_ofd(r1.table, "file", "/r2", O_RDWR, 0)
    expect r2.ok to be yes
    expect r2.ofd_id is not a.ofd_id to be yes
    expect r2.ofd_id to be 1
    expect length(r2.table.ofds) to be 2
    expect r2.table.ofds[a.ofd_id].path to be "/r1"
    expect r2.table.ofds[a.ofd_id].open to be yes
    expect r2.table.ofds[1].path to be "/r2"
    set i1 to SimFdTable.table_install(r2.table, 0, a.ofd_id, no)
    expect i1.ok to be yes
    expect SimFdTable.table_refs(i1.table, 0) to be 1
    expect i1.table.ofds[a.ofd_id].path to be "/r1"
end

test "fd-table-dup: oversized finite numeric arguments are rejected without mutation"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set o to SimFdTable.table_open_sized(t, "/a", O_RDWR, 4)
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
    set bad_size to SimFdTable.table_open_sized(t, "/b", O_RDWR, 1e308)
    expect bad_size.ok to be no
    expect bad_size.reason to be "bad_size"
    expect bad_size.errno to be EINVAL
    set bad_add to SimFdTable.table_add_ofd(t, "file", "/b", O_RDWR, 1e308)
    expect bad_add.ok to be no
    expect bad_add.reason to be "bad_size"
    expect bad_add.errno to be EINVAL
    set bad_min to SimFdTable.table_dup_min(t, 0, 1e308)
    expect bad_min.ok to be no
    expect bad_min.reason to be "bad_min_fd"
    expect bad_min.errno to be EINVAL
    set bad_get to SimFdTable.table_get(t, 1e308)
    expect bad_get.ok to be no
    expect bad_get.reason to be "bad_fd"
    set bad_install to SimFdTable.table_install(t, 1e308, o.ofd_id, no)
    expect bad_install.ok to be no
    expect bad_install.reason to be "bad_fd"
    expect bad_install.errno to be EBADF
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

test "fd-table-dup: raw ofd helpers reject fractional, textual, nil, and oversized ids"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set frac_get to SimFdTable.ofd_get(t, 1.5)
    expect frac_get.ok to be no
    expect frac_get.reason to be "bad_ofd"
    set nil_get to SimFdTable.ofd_get(t, nothing)
    expect nil_get.ok to be no
    expect nil_get.reason to be "bad_ofd"
    set text_get to SimFdTable.ofd_get(t, "0")
    expect text_get.ok to be no
    expect text_get.reason to be "bad_ofd"
    set huge_get to SimFdTable.ofd_get(t, 1e308)
    expect huge_get.ok to be no
    expect huge_get.reason to be "bad_ofd"
    set neg_get to SimFdTable.ofd_get(t, 0 - 1)
    expect neg_get.ok to be no
    expect neg_get.reason to be "bad_ofd"
    set high_get to SimFdTable.ofd_get(t, 99)
    expect high_get.ok to be no
    expect high_get.reason to be "bad_ofd"
    set frac_inc to SimFdTable.ofd_ref_inc(t, 0.5)
    expect frac_inc.ok to be no
    expect frac_inc.reason to be "bad_ofd"
    set nil_inc to SimFdTable.ofd_ref_inc(t, nothing)
    expect nil_inc.ok to be no
    expect nil_inc.reason to be "bad_ofd"
    set huge_inc to SimFdTable.ofd_ref_inc(t, 1e308)
    expect huge_inc.ok to be no
    expect huge_inc.reason to be "bad_ofd"
    set frac_dec to SimFdTable.ofd_ref_dec(t, 2.5)
    expect frac_dec.ok to be no
    expect frac_dec.reason to be "bad_ofd"
    set nil_dec to SimFdTable.ofd_ref_dec(t, nothing)
    expect nil_dec.ok to be no
    expect nil_dec.reason to be "bad_ofd"
    set huge_dec to SimFdTable.ofd_ref_dec(t, 1e308)
    expect huge_dec.ok to be no
    expect huge_dec.reason to be "bad_ofd"
    expect SimFdTable.table_refs(t, 0) to be 1
    expect SimFdTable.table_open_count(t) to be 1
end

test "fd-table-dup: paths reject newly covered default-ignorable code points"
    import SimFdTable
    expect SimFdTable.unicode_forbidden(847) to be yes
    expect SimFdTable.unicode_forbidden(4447) to be yes
    expect SimFdTable.unicode_forbidden(4448) to be yes
    expect SimFdTable.unicode_forbidden(6068) to be yes
    expect SimFdTable.unicode_forbidden(6069) to be yes
    expect SimFdTable.unicode_forbidden(6155) to be yes
    expect SimFdTable.unicode_forbidden(6156) to be yes
    expect SimFdTable.unicode_forbidden(6157) to be yes
    expect SimFdTable.unicode_forbidden(6158) to be yes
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
    expect SimFdTable.unicode_forbidden(917759) to be no
    expect SimFdTable.unicode_forbidden(918000) to be no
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
end

test "fd-table-dup: free-list reuse refuses stale closed descriptions still referenced by a slot"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set dead to SimFdTable.table_add_ofd(t, "file", "/dead", O_RDWR, 0)
    set t to dead.table
    set dead_ofd to t.ofds[dead.ofd_id]
    set dead_ofd.open to no
    set dead_ofd.refs to 0
    set t.ofds to SimFdTable.list_set(t.ofds, dead.ofd_id, dead_ofd)
    set t.free_ofd_ids to [dead.ofd_id]
    set stale to SimFdTable.slot_new(dead.ofd_id, no)
    set t.slots to SimFdTable.list_set(t.slots, 1, stale)
    set r to SimFdTable.table_add_ofd(t, "file", "/new", O_RDWR, 0)
    expect r.ok to be yes
    expect r.ofd_id is not dead.ofd_id to be yes
    expect r.ofd_id to be 1
    expect r.table.ofds[dead.ofd_id].open to be no
    expect r.table.ofds[dead.ofd_id].path to be "/dead"
    expect r.table.ofds[r.ofd_id].path to be "/new"
    expect r.table.slots[1].ofd to be dead.ofd_id
    expect SimFdTable.table_get(r.table, 1).reason to be "closed"
    expect length(r.table.free_ofd_ids) to be 0
end

test "fd-table-dup: free-list reuse refuses closed descriptions with outstanding references"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set dead to SimFdTable.table_add_ofd(t, "file", "/pinned", O_RDWR, 0)
    set t to dead.table
    set pinned to t.ofds[dead.ofd_id]
    set pinned.open to no
    set pinned.refs to 1
    set t.ofds to SimFdTable.list_set(t.ofds, dead.ofd_id, pinned)
    set t.free_ofd_ids to [dead.ofd_id]
    set r to SimFdTable.table_add_ofd(t, "file", "/fresh", O_RDWR, 0)
    expect r.ok to be yes
    expect r.ofd_id is not dead.ofd_id to be yes
    expect r.ofd_id to be 1
    expect r.table.ofds[dead.ofd_id].path to be "/pinned"
    expect r.table.ofds[dead.ofd_id].refs to be 1
    expect r.table.ofds[r.ofd_id].path to be "/fresh"
end

test "fd-table-dup: audit counters saturate at MAX_BYTES"
    import SimFdTable
    expect SimFdTable.counter_inc(MAX_BYTES) to be MAX_BYTES
    expect SimFdTable.counter_add(MAX_BYTES, 1) to be MAX_BYTES
    expect SimFdTable.counter_add(MAX_BYTES - 5, 10) to be MAX_BYTES
    expect SimFdTable.counter_add(0, MAX_BYTES) to be MAX_BYTES
    expect SimFdTable.counter_add(5, 0 - 10) to be 0
    expect SimFdTable.counter_inc(1) to be 2
end

test "fd-table-dup: table audit counters saturate through real operations"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set t.open_count to MAX_BYTES
    set t.close_count to MAX_BYTES
    set t.dup_count to MAX_BYTES
    set t.dup2_count to MAX_BYTES
    set t.dup3_count to MAX_BYTES
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    expect a.ok to be yes
    expect a.table.open_count to be MAX_BYTES
    set d to SimFdTable.table_dup(a.table, a.fd)
    expect d.ok to be yes
    expect d.table.dup_count to be MAX_BYTES
    set d2 to SimFdTable.table_dup2(d.table, a.fd, 3)
    expect d2.ok to be yes
    expect d2.table.dup2_count to be MAX_BYTES
    set d3 to SimFdTable.table_dup3(d2.table, a.fd, 4, 0)
    expect d3.ok to be yes
    expect d3.table.dup3_count to be MAX_BYTES
    set c to SimFdTable.table_close(d3.table, 4)
    expect c.ok to be yes
    expect c.table.close_count to be MAX_BYTES
end

test "fd-table-dup: dup, dup_min, and install accept externally pinned descriptions"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set pin to SimFdTable.ofd_ref_inc(t, a.ofd_id)
    expect pin.ok to be yes
    expect pin.ofd.refs to be 2
    set t to pin.table
    set d to SimFdTable.table_dup(t, a.fd)
    expect d.ok to be yes
    expect d.refs to be 3
    set t to d.table
    set m to SimFdTable.table_dup_min(t, a.fd, 4)
    expect m.ok to be yes
    expect m.fd to be 4
    expect m.refs to be 4
    set t to m.table
    expect SimFdTable.table_refs(t, a.fd) to be 4
    expect SimFdTable.table_refs(t, 4) to be 4
    set added to SimFdTable.table_add_ofd(t, "file", "/uninstalled", O_RDWR, 0)
    set t to added.table
    set pin2 to SimFdTable.ofd_ref_inc(t, added.ofd_id)
    expect pin2.ok to be yes
    expect pin2.ofd.refs to be 1
    set t to pin2.table
    set ins to SimFdTable.table_install(t, 5, added.ofd_id, no)
    expect ins.ok to be yes
    expect ins.ofd.refs to be 2
    expect SimFdTable.table_refs(ins.table, 5) to be 2
    set still to SimFdTable.ofd_get(ins.table, added.ofd_id)
    expect still.ok to be yes
    expect still.ofd.open to be yes
end

test "fd-table-dup: dup2, dup3, and install over a pinned target drop only the slot reference"
    import SimFdTable
    set t to SimFdTable.table_new(8)
    set a to SimFdTable.table_open(t, "/a", O_RDWR)
    set t to a.table
    set b to SimFdTable.table_open(t, "/b", O_RDWR)
    set t to b.table
    set c to SimFdTable.table_open(t, "/c", O_RDWR)
    set t to c.table
    set pin_b to SimFdTable.ofd_ref_inc(t, b.ofd_id)
    expect pin_b.ok to be yes
    set t to pin_b.table
    set pin_c to SimFdTable.ofd_ref_inc(t, c.ofd_id)
    expect pin_c.ok to be yes
    set t to pin_c.table
    set d2 to SimFdTable.table_dup2(t, a.fd, b.fd)
    expect d2.ok to be yes
    expect d2.replaced to be yes
    expect d2.refs to be 2
    set t to d2.table
    set b_still to SimFdTable.ofd_get(t, b.ofd_id)
    expect b_still.ok to be yes
    expect b_still.ofd.open to be yes
    expect b_still.ofd.refs to be 1
    set d3 to SimFdTable.table_dup3(t, a.fd, c.fd, O_CLOEXEC)
    expect d3.ok to be yes
    expect d3.replaced to be yes
    set t to d3.table
    set c_still to SimFdTable.ofd_get(t, c.ofd_id)
    expect c_still.ok to be yes
    expect c_still.ofd.open to be yes
    expect c_still.ofd.refs to be 1
    set e to SimFdTable.table_open(t, "/e", O_RDWR)
    set t to e.table
    set pin_e to SimFdTable.ofd_ref_inc(t, e.ofd_id)
    expect pin_e.ok to be yes
    set t to pin_e.table
    expect SimFdTable.table_refs(t, e.fd) to be 2
    set fresh to SimFdTable.table_add_ofd(t, "file", "/fresh", O_RDWR, 0)
    set t to fresh.table
    set ins to SimFdTable.table_install(t, e.fd, fresh.ofd_id, no)
    expect ins.ok to be yes
    expect ins.ofd.refs to be 1
    set t to ins.table
    set e_still to SimFdTable.ofd_get(t, e.ofd_id)
    expect e_still.ok to be yes
    expect e_still.ofd.open to be yes
    expect e_still.ofd.refs to be 1
    expect SimFdTable.table_open_count(t) to be 4
end

test "fd-table-dup: zero-length writes never extend the file or move the offset"
    import SimFdTable
    set t to SimFdTable.table_new(4)
    set o to SimFdTable.table_open_sized(t, "/a", O_WRONLY, 10)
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
    expect w.table.ofds[o.ofd_id].writes to be 0
    set app to SimFdTable.table_open(w.table, "/app", O_WRONLY + O_APPEND)
    set t to app.table
    set aw to SimFdTable.table_write(t, app.fd, 0)
    expect aw.ok to be yes
    expect aw.offset to be 0
    expect aw.table.ofds[app.ofd_id].size to be 0
    expect aw.table.write_bytes to be 0
end

test "fd-table-dup: exported decoding helpers tolerate malformed input"
    import SimFdTable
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
