test "tmpfs-vfs: tmpfs_new creates an empty in-memory filesystem with usage accounting"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    expect fs.kind to be "tmpfs"
    expect fs.name to be "tmpfs"
    expect fs.bytes_used to be 0
    expect fs.bytes_peak to be 0
    expect fs.inodes_used to be 1
    expect fs.max_bytes to be 1048576
    expect fs.max_inodes to be 256
    expect length(fs.fds.slots) to be 16
    set usage to SimVfs.tmpfs_usage(fs)
    expect usage.ok to be yes
    expect usage.bytes_used to be 0
    expect usage.inodes_used to be 1
    set root to SimVfs.fs_lookup(fs, "/")
    expect root.ok to be yes
    expect root.inode.kind to be "dir"
end

test "tmpfs-vfs: tmpfs mounts through VFS and serves file and directory operations"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set m to SimVfs.tmpfs_mount(vfs, "/mnt/tmpfs")
    expect m.ok to be yes
    set vfs to m.fs
    expect SimVfs.fs_mounted(vfs, "/mnt/tmpfs") to be yes
    expect SimVfs.fs_mounted(vfs, "/mnt/tmpfs/etc/motd") to be yes
    expect SimVfs.fs_mounted(vfs, "/mnt") to be no
    set mk to SimVfs.vfs_mkdir_p(vfs, "/mnt/tmpfs/etc")
    expect mk.ok to be yes
    set vfs to mk.fs
    set wr to SimVfs.vfs_write_file(vfs, "/mnt/tmpfs/etc/motd", "hello tmpfs")
    expect wr.ok to be yes
    set vfs to wr.fs
    set rd to SimVfs.vfs_read_file(vfs, "/mnt/tmpfs/etc/motd")
    expect rd.ok to be yes
    expect rd.data to be "hello tmpfs"
    set ls to SimVfs.vfs_list(vfs, "/mnt/tmpfs/etc")
    expect ls.ok to be yes
    expect length(ls.entries) to be 1
    expect ls.entries[0] to be "motd"
    set st to SimVfs.vfs_stat(vfs, "/mnt/tmpfs/etc/motd")
    expect st.ok to be yes
    expect st.kind to be "file"
    expect st.size to be 11
    expect SimVfs.vfs_read_file(vfs, "/etc/motd").ok to be no
    set root_rd to SimVfs.vfs_read_file(vfs, "/motd")
    expect root_rd.ok to be no
end

test "tmpfs-vfs: tmpfs file descriptors support read write append and close through VFS"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/tmp").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/tmp/data.txt", "abcd").fs
    set op to SimVfs.vfs_open(vfs, "/mnt/tmp/data.txt", 2)
    expect op.ok to be yes
    set vfs to op.fs
    set rd1 to SimVfs.vfs_read_fd(vfs, op.fd, 2)
    expect rd1.ok to be yes
    expect rd1.data to be "ab"
    expect rd1.eof to be no
    set vfs to rd1.fs
    set wr to SimVfs.vfs_write_fd(vfs, op.fd, "XY")
    expect wr.ok to be yes
    set vfs to wr.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/tmp/data.txt").data to be "abXY"
    set cl to SimVfs.vfs_close(vfs, op.fd)
    expect cl.ok to be yes
    set vfs to cl.fs
    set app to SimVfs.vfs_open(vfs, "/mnt/tmp/data.txt", 3)
    expect app.ok to be yes
    set vfs to app.fs
    set a1 to SimVfs.vfs_write_fd(vfs, app.fd, "!")
    expect a1.ok to be yes
    set vfs to a1.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/tmp/data.txt").data to be "abXY!"
    set eof to SimVfs.vfs_read_fd(vfs, app.fd, 4)
    expect eof.ok to be yes
    expect eof.data to be ""
    expect eof.eof to be yes
end

test "tmpfs-vfs: tmpfs unlink frees bytes and inodes and preserves non-empty directories"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_mkdir_p(fs, "/dir").fs
    set fs to SimVfs.fs_write_file(fs, "/dir/a.txt", "12345", 420).fs
    set fs to SimVfs.fs_write_file(fs, "/dir/b.txt", "678", 420).fs
    expect fs.bytes_used to be 8
    expect fs.bytes_peak to be 8
    expect fs.inodes_used to be 4
    set non_empty to SimVfs.fs_unlink(fs, "/dir")
    expect non_empty.ok to be no
    expect non_empty.reason to be "not_empty"
    set rm_a to SimVfs.fs_unlink(fs, "/dir/a.txt")
    expect rm_a.ok to be yes
    set fs to rm_a.fs
    expect fs.bytes_used to be 3
    expect fs.bytes_peak to be 8
    expect fs.inodes_used to be 3
    expect SimVfs.fs_read_file(fs, "/dir/a.txt").ok to be no
    set rm_b to SimVfs.fs_unlink(fs, "/dir/b.txt")
    expect rm_b.ok to be yes
    set fs to rm_b.fs
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 2
    set rm_dir to SimVfs.fs_unlink(fs, "/dir")
    expect rm_dir.ok to be yes
    expect rm_dir.fs.inodes_used to be 1
end

test "tmpfs-vfs: tmpfs enforces byte capacity on create update and mount wrappers"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set m to SimVfs.tmpfs_mount_with(vfs, "/mnt/small", 6, 8)
    expect m.ok to be yes
    set vfs to m.fs
    set ok1 to SimVfs.vfs_write_file(vfs, "/mnt/small/a.txt", "1234")
    expect ok1.ok to be yes
    set vfs to ok1.fs
    set fail1 to SimVfs.vfs_write_file(vfs, "/mnt/small/b.txt", "5678")
    expect fail1.ok to be no
    expect fail1.reason to be "no_space"
    set vfs to fail1.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/small/b.txt").ok to be no
    set grow to SimVfs.vfs_write_file(vfs, "/mnt/small/a.txt", "123456")
    expect grow.ok to be yes
    set vfs to grow.fs
    set shrink to SimVfs.vfs_write_file(vfs, "/mnt/small/a.txt", "12")
    expect shrink.ok to be yes
    set vfs to shrink.fs
    set ok2 to SimVfs.vfs_write_file(vfs, "/mnt/small/b.txt", "3456")
    expect ok2.ok to be yes
    set vfs to ok2.fs
    set too_big to SimVfs.vfs_write_file(vfs, "/mnt/small/a.txt", "1234567")
    expect too_big.ok to be no
    expect too_big.reason to be "no_space"
    set mounted_fs to SimVfs.resolve_mount(vfs, "/mnt/small/a.txt").fs
    set usage to SimVfs.tmpfs_usage(mounted_fs)
    expect usage.bytes_used to be 6
    expect usage.bytes_peak to be 6
end

test "tmpfs-vfs: tmpfs enforces inode capacity and reclaims slots after unlink"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(64, 3)
    set mk to SimVfs.fs_mkdir(fs, "/one")
    expect mk.ok to be yes
    set fs to mk.fs
    set wr to SimVfs.fs_write_file(fs, "/one/file.txt", "x", 420)
    expect wr.ok to be yes
    set fs to wr.fs
    expect fs.inodes_used to be 3
    set full_file to SimVfs.fs_write_file(fs, "/full.txt", "y", 420)
    expect full_file.ok to be no
    expect full_file.reason to be "no_inodes"
    set full_dir to SimVfs.fs_mkdir(fs, "/two")
    expect full_dir.ok to be no
    expect full_dir.reason to be "no_inodes"
    set rm to SimVfs.fs_unlink(fs, "/one/file.txt")
    expect rm.ok to be yes
    set fs to rm.fs
    expect fs.inodes_used to be 2
    set reuse to SimVfs.fs_write_file(fs, "/reused.txt", "z", 420)
    expect reuse.ok to be yes
    set fs to reuse.fs
    expect fs.inodes_used to be 3
    expect SimVfs.fs_read_file(fs, "/reused.txt").data to be "z"
end

test "tmpfs-vfs: multiple tmpfs mounts stay isolated and mount replacement preserves selections"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/b").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/only-a.txt", "alpha").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/b/only-b.txt", "beta").fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/only-a.txt").data to be "alpha"
    expect SimVfs.vfs_read_file(vfs, "/mnt/b/only-a.txt").ok to be no
    expect SimVfs.vfs_read_file(vfs, "/mnt/b/only-b.txt").data to be "beta"
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/only-b.txt").ok to be no
    set replacement to SimVfs.tmpfs_mount(vfs, "/mnt/a")
    expect replacement.ok to be yes
    set vfs to replacement.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/only-a.txt").ok to be no
    set fresh_write to SimVfs.vfs_write_file(vfs, "/mnt/a/fresh.txt", "new")
    expect fresh_write.ok to be yes
    set vfs to fresh_write.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/fresh.txt").data to be "new"
    expect SimVfs.vfs_read_file(vfs, "/mnt/b/only-b.txt").data to be "beta"
end

test "tmpfs-vfs: tmpfs device nodes and unlink work through mounted VFS paths"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/dev").fs
    set mk to SimVfs.vfs_mkdev(vfs, "/mnt/dev/log", "log")
    expect mk.ok to be yes
    set vfs to mk.fs
    set st to SimVfs.vfs_stat(vfs, "/mnt/dev/log")
    expect st.ok to be yes
    expect st.kind to be "dev"
    set rm to SimVfs.vfs_unlink(vfs, "/mnt/dev/log")
    expect rm.ok to be yes
    set vfs to rm.fs
    expect SimVfs.vfs_lookup(vfs, "/mnt/dev/log").ok to be no
end

test "tmpfs-vfs: fd writes preserve suffixes, zero-fill past EOF and update offsets correctly"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/tmp").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/tmp/data.txt", "abcdef").fs
    set op to SimVfs.vfs_open(vfs, "/mnt/tmp/data.txt", 2)
    expect op.ok to be yes
    set vfs to op.fs
    set rd to SimVfs.vfs_read_fd(vfs, op.fd, 2)
    expect rd.ok to be yes
    expect rd.data to be "ab"
    expect rd.eof to be no
    set vfs to rd.fs
    set wr to SimVfs.vfs_write_fd(vfs, op.fd, "XY")
    expect wr.ok to be yes
    expect wr.offset to be 4
    set vfs to wr.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/tmp/data.txt").data to be "abXYef"
    set rd2 to SimVfs.vfs_read_fd(vfs, op.fd, 1)
    expect rd2.ok to be yes
    expect rd2.data to be "e"
    expect rd2.eof to be no
    set vfs to rd2.fs
    set rd_neg to SimVfs.vfs_read_fd(vfs, op.fd, -1)
    expect rd_neg.ok to be no
    expect rd_neg.reason to be "bad_length"
    set rd_float to SimVfs.vfs_read_fd(vfs, op.fd, 1.5)
    expect rd_float.ok to be no
    expect rd_float.reason to be "bad_length"
    set rd_huge to SimVfs.vfs_read_fd(vfs, op.fd, 9007199254740992)
    expect rd_huge.ok to be no
    expect rd_huge.reason to be "bad_length"
    set rd_long to SimVfs.vfs_read_fd(vfs, op.fd, 100)
    expect rd_long.ok to be yes
    expect rd_long.data to be "f"
    expect rd_long.eof to be yes
    set vfs to rd_long.fs
    set rd_zero to SimVfs.vfs_read_fd(vfs, op.fd, 0)
    expect rd_zero.ok to be yes
    expect rd_zero.data to be ""
    set vfs to rd_zero.fs
    set cl to SimVfs.vfs_close(vfs, op.fd)
    set vfs to cl.fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/tmp/hole.txt", "abc").fs
    set op2 to SimVfs.vfs_open(vfs, "/mnt/tmp/hole.txt", 2)
    set vfs to op2.fs
    set seek1 to SimVfs.vfs_seek(vfs, op2.fd, 5)
    expect seek1.ok to be yes
    set vfs to seek1.fs
    set wr2 to SimVfs.vfs_write_fd(vfs, op2.fd, "Z")
    expect wr2.ok to be yes
    expect wr2.offset to be 6
    set vfs to wr2.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/tmp/hole.txt").data to be bytes_text([97, 98, 99, 0, 0, 90])
    set st to SimVfs.vfs_stat(vfs, "/mnt/tmp/hole.txt")
    expect st.size to be 6
end

test "tmpfs-vfs: fd flags and file modes enforce read and write access without clobbering mode"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_write_file(fs, "/rw.txt", "hello", 420).fs
    set wo to SimVfs.fs_open(fs, "/rw.txt", 1)
    expect wo.ok to be yes
    set fs to wo.fs
    set deny_read to SimVfs.fs_read_fd(fs, wo.fd, 1)
    expect deny_read.ok to be no
    expect deny_read.reason to be "not_readable"
    set fs to SimVfs.fs_close(fs, wo.fd).fs
    set ro to SimVfs.fs_open(fs, "/rw.txt", 0)
    expect ro.ok to be yes
    set fs to ro.fs
    set deny_write to SimVfs.fs_write_fd(fs, ro.fd, "x")
    expect deny_write.ok to be no
    expect deny_write.reason to be "not_writable"
    set fs to SimVfs.fs_close(fs, ro.fd).fs
    set fs to SimVfs.fs_write_file(fs, "/exec.bin", "run", 448).fs
    set up to SimVfs.fs_write_file(fs, "/exec.bin", "new", 420)
    expect up.ok to be yes
    set fs to up.fs
    set st to SimVfs.fs_stat(fs, "/exec.bin")
    expect st.mode to be 448
    expect SimVfs.fs_read_file(fs, "/exec.bin").data to be "new"
    set op to SimVfs.fs_open(fs, "/exec.bin", 2)
    expect op.ok to be yes
    set fs to op.fs
    set wr to SimVfs.fs_write_fd(fs, op.fd, "X")
    expect wr.ok to be yes
    set fs to wr.fs
    expect SimVfs.fs_stat(fs, "/exec.bin").mode to be 448
    set menu to SimVfs.fs_write_file(fs, "/readonly.txt", "secret", 292)
    expect menu.ok to be yes
    set fs to menu.fs
    expect SimVfs.fs_read_file(fs, "/readonly.txt").data to be "secret"
    set deny_open to SimVfs.fs_open(fs, "/readonly.txt", 1)
    expect deny_open.ok to be no
    expect deny_open.reason to be "not_writable"
    set deny_update to SimVfs.fs_write_file(fs, "/readonly.txt", "changed", 420)
    expect deny_update.ok to be no
    expect deny_update.reason to be "not_writable"
    expect SimVfs.fs_read_file(fs, "/readonly.txt").data to be "secret"
end

test "tmpfs-vfs: unlinked and remounted descriptors stay bound to their original inode"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_write_file(fs, "/gone.txt", "old", 420).fs
    set op to SimVfs.fs_open(fs, "/gone.txt", 2)
    expect op.ok to be yes
    set fs to op.fs
    set fs to SimVfs.fs_unlink(fs, "/gone.txt").fs
    expect SimVfs.fs_read_file(fs, "/gone.txt").ok to be no
    expect fs.bytes_used to be 3
    expect fs.inodes_used to be 2
    set rd0 to SimVfs.fs_read_fd(fs, op.fd, 3)
    expect rd0.ok to be yes
    expect rd0.data to be "old"
    set fs to rd0.fs
    expect fs.bytes_used to be 3
    set seek0 to SimVfs.fs_seek(fs, op.fd, 0)
    expect seek0.ok to be yes
    set fs to seek0.fs
    set wr to SimVfs.fs_write_fd(fs, op.fd, "detached")
    expect wr.ok to be yes
    set fs to wr.fs
    expect SimVfs.fs_read_file(fs, "/gone.txt").ok to be no
    expect fs.bytes_used to be 8
    set seek1 to SimVfs.fs_seek(fs, op.fd, 0)
    set fs to seek1.fs
    set rd1 to SimVfs.fs_read_fd(fs, op.fd, 100)
    expect rd1.ok to be yes
    expect rd1.data to be "detached"
    set fs to rd1.fs
    set cl to SimVfs.fs_close(fs, op.fd)
    expect cl.ok to be yes
    set fs to cl.fs
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 1
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/file.txt", "first").fs
    set mop to SimVfs.vfs_open(vfs, "/mnt/a/file.txt", 2)
    expect mop.ok to be yes
    set vfs to mop.fs
    set vfs to SimVfs.vfs_mount(vfs, "/mnt/a", SimVfs.tmpfs_new()).fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/file.txt").ok to be no
    set mrd0 to SimVfs.vfs_read_fd(vfs, mop.fd, 5)
    expect mrd0.ok to be yes
    expect mrd0.data to be "first"
    set vfs to mrd0.fs
    set mwr to SimVfs.vfs_write_fd(vfs, mop.fd, "X")
    expect mwr.ok to be yes
    set vfs to mwr.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/file.txt").ok to be no
    set mseek to SimVfs.vfs_seek(vfs, mop.fd, 5)
    set vfs to mseek.fs
    set mwr2 to SimVfs.vfs_write_fd(vfs, mop.fd, "-tail")
    expect mwr2.ok to be yes
    set vfs to mwr2.fs
    set mseek2 to SimVfs.vfs_seek(vfs, mop.fd, 0)
    set vfs to mseek2.fs
    set mrd1 to SimVfs.vfs_read_fd(vfs, mop.fd, 100)
    expect mrd1.ok to be yes
    expect mrd1.data to be "first-tail"
end

test "tmpfs-vfs: paths reject nil empty NUL control overlong and overdeep inputs"
    import SimVfs
    expect SimVfs.normalize_path(nothing) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 0, 97])) to be ""
    set fs to SimVfs.tmpfs_new()
    expect SimVfs.fs_mkdir(fs, nothing).reason to be "bad_path"
    expect SimVfs.fs_mkdir(fs, "").reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, nothing, "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, "", "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, bytes_text([47, 0, 97]), "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, "/a\nb", "x", 420).reason to be "bad_path"
    set long_part to ""
    set i to 0
    while i < 65
        set long_part to long_part + "a"
        set i to i + 1
    end
    expect SimVfs.fs_write_file(fs, "/" + long_part, "x", 420).reason to be "path_too_long"
    set long_path to "/"
    set j to 0
    while j < 260
        set long_path to long_path + "a"
        set j to j + 1
    end
    expect SimVfs.fs_lookup(fs, long_path).reason to be "path_too_long"
    set deep to ""
    set k to 0
    while k < 33
        set deep to deep + "/d"
        set k to k + 1
    end
    expect SimVfs.fs_mkdir_p(fs, deep).reason to be "path_too_long"
    set vfs to SimVfs.vfs_new()
    set bad_mount to SimVfs.vfs_mount(vfs, "", SimVfs.tmpfs_new())
    expect bad_mount.ok to be no
    expect bad_mount.reason to be "bad_path"
    set root_mount to SimVfs.vfs_mount(vfs, "/", SimVfs.tmpfs_new())
    expect root_mount.ok to be no
    expect root_mount.reason to be "bad_path"
    expect SimVfs.vfs_lookup(vfs, "/").ok to be yes
    expect SimVfs.normalize_path("/../../x") to be ""
    expect SimVfs.normalize_path("/a/b/c/../../../../d") to be ""
    expect SimVfs.normalize_path("/a/b/c/../../..") to be "/"
    expect SimVfs.path_parts("/../x") to be []
    expect SimVfs.fs_write_file(fs, nothing, "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, "/ok.txt", nothing, 420).reason to be "bad_data"
    expect SimVfs.fs_write_file(fs, "/ok.txt", "x", -1).reason to be "bad_mode"
    expect SimVfs.fs_write_file(fs, "/ok.txt", "x", 1.5).reason to be "bad_mode"
end

test "tmpfs-vfs: invalid limits and numeric arguments are rejected explicitly"
    import SimVfs
    expect SimVfs.tmpfs_new_with(nothing, nothing) is nothing to be yes
    expect SimVfs.tmpfs_new_with(-10, -5) is nothing to be yes
    expect SimVfs.tmpfs_new_with(0, 0) is nothing to be yes
    expect SimVfs.tmpfs_new_with(0, 8) is nothing to be yes
    expect SimVfs.tmpfs_new_with(8, 0) is nothing to be yes
    expect SimVfs.tmpfs_new_with(9007199254740991, 9007199254740991) is nothing to be yes
    expect SimVfs.tmpfs_new_with(10.5, 2.5) is nothing to be yes
    expect SimVfs.tmpfs_new_with(1073741825, 1025) is nothing to be yes
    expect SimVfs.tmpfs_new_with(1073741824, 1025) is nothing to be yes
    expect SimVfs.tmpfs_new_with(1073741825, 1024) is nothing to be yes
    set valid_limits to SimVfs.tmpfs_new_with(1073741824, 1024)
    expect valid_limits.max_bytes to be 1073741824
    expect valid_limits.max_inodes to be 1024
    set vfs to SimVfs.tmpfs_mount(SimVfs.vfs_new(), "/mnt/ok").fs
    set bad_mount to SimVfs.tmpfs_mount_with(vfs, "/mnt/bad", 0, 8)
    expect bad_mount.ok to be no
    expect bad_mount.reason to be "bad_fs"
    expect SimVfs.vfs_lookup(bad_mount.fs, "/mnt/bad").ok to be no
    expect SimVfs.vfs_lookup(bad_mount.fs, "/mnt/ok").ok to be yes
    set bad_mount2 to SimVfs.tmpfs_mount_with(vfs, "/mnt/bad2", 8, 1025)
    expect bad_mount2.ok to be no
    expect bad_mount2.reason to be "bad_fs"
    set table to SimVfs.new_fd_table(999999)
    expect table.limit to be 16
    expect length(table.slots) to be 16
    set tneg to SimVfs.new_fd_table(-4)
    expect tneg.limit to be 16
    expect SimVfs.fd_get(table, 1.5).reason to be "bad_fd"
    expect SimVfs.fd_get(table, nothing).reason to be "bad_fd"
    expect SimVfs.fd_get(table, 9007199254740992).reason to be "bad_fd"
    set fs2 to SimVfs.tmpfs_new()
    set fs2 to SimVfs.fs_write_file(fs2, "/n.txt", "abc", 420).fs
    set op to SimVfs.fs_open(fs2, "/n.txt", 2)
    set fs2 to op.fs
    expect SimVfs.fd_set_offset(fs2.fds, op.fd, -1).reason to be "bad_offset"
    expect SimVfs.fd_set_offset(fs2.fds, op.fd, 1.5).reason to be "bad_offset"
    expect SimVfs.fd_set_offset(fs2.fds, op.fd, nothing).reason to be "bad_offset"
    expect SimVfs.fd_set_offset(fs2.fds, op.fd, 9007199254740992).reason to be "bad_offset"
    expect SimVfs.fd_set_offset(fs2.fds, op.fd, 1073741825).reason to be "bad_offset"
    set edge_seek to SimVfs.fs_seek(fs2, op.fd, 1073741824)
    expect edge_seek.ok to be yes
    set fs2 to edge_seek.fs
    set edge_wr to SimVfs.fs_write_fd(fs2, op.fd, "x")
    expect edge_wr.ok to be no
    expect edge_wr.reason to be "no_space"
    expect edge_wr.fs.bytes_used to be 3
    expect SimVfs.fs_read_file(edge_wr.fs, "/n.txt").data to be "abc"
    expect SimVfs.fs_read_fd(fs2, op.fd, nothing).reason to be "bad_length"
end

test "tmpfs-vfs: UTF-8 byte quotas account encoded bytes and preserve content on failure"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(3, 8)
    set wr1 to SimVfs.fs_write_file(fs, "/a.txt", "\u00e9", 420)
    expect wr1.ok to be yes
    set fs to wr1.fs
    expect fs.bytes_used to be 2
    expect SimVfs.fs_stat(fs, "/a.txt").size to be 2
    set wr2 to SimVfs.fs_write_file(fs, "/b.txt", "\u4e2d", 420)
    expect wr2.ok to be no
    expect wr2.reason to be "no_space"
    set fs to wr2.fs
    expect fs.bytes_used to be 2
    set grow to SimVfs.fs_write_file(fs, "/a.txt", "\u00e9\u00e9", 420)
    expect grow.ok to be no
    expect grow.reason to be "no_space"
    set fs to grow.fs
    expect fs.bytes_used to be 2
    expect SimVfs.fs_read_file(fs, "/a.txt").data to be "\u00e9"
    set shrink to SimVfs.fs_write_file(fs, "/a.txt", "z", 420)
    expect shrink.ok to be yes
    set fs to shrink.fs
    expect fs.bytes_used to be 1
    expect SimVfs.fs_stat(fs, "/a.txt").size to be 1
end

test "tmpfs-vfs: tmpfs device nodes are accounted rejected for file I/O and reclaimed"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(4, 8)
    set mk to SimVfs.fs_mkdev(fs, "/devd", "uart", 438)
    expect mk.ok to be yes
    set fs to mk.fs
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 2
    expect SimVfs.fs_stat(fs, "/devd").size to be 0
    set rd to SimVfs.fs_read_file(fs, "/devd")
    expect rd.ok to be no
    expect rd.reason to be "is_dev"
    set wr to SimVfs.fs_write_file(fs, "/devd", "payload", 438)
    expect wr.ok to be no
    expect wr.reason to be "is_dev"
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 2
    set ub to SimVfs.fs_unlink(fs, "/devd")
    expect ub.ok to be yes
    set fs to ub.fs
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 1
    set small to SimVfs.tmpfs_new_with(3, 8)
    set tight_dev to SimVfs.fs_mkdev(small, "/big", "uart", 438)
    expect tight_dev.ok to be yes
    expect tight_dev.fs.bytes_used to be 0
    expect tight_dev.fs.inodes_used to be 2
    set full_inodes to SimVfs.tmpfs_new_with(8, 1)
    set inode_full to SimVfs.fs_mkdev(full_inodes, "/big", "uart", 438)
    expect inode_full.ok to be no
    expect inode_full.reason to be "no_inodes"
    expect full_inodes.bytes_used to be 0
    set bad_t to SimVfs.fs_mkdev(fs, "/bad", nothing, 438)
    expect bad_t.ok to be no
    expect bad_t.reason to be "bad_target"
    set empty_t to SimVfs.fs_mkdev(fs, "/empty", "", 438)
    expect empty_t.ok to be no
    expect empty_t.reason to be "bad_target"
    set null_dev to SimVfs.fs_mkdev(fs, "/null", "null", 438)
    expect null_dev.ok to be yes
    set fs to null_dev.fs
    set nrd to SimVfs.fs_read_file(fs, "/null")
    expect nrd.ok to be yes
    expect nrd.data to be ""
    set nwr to SimVfs.fs_write_file(fs, "/null", "discard", 438)
    expect nwr.ok to be no
    expect nwr.reason to be "is_dev"
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 2
end

test "tmpfs-vfs: failed quota updates are atomic for files and descriptor offsets"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(4, 8)
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "abcd", 420).fs
    set before_next to fs.next_inode
    set failed_wr to SimVfs.fs_write_file(fs, "/a.txt", "abcdef", 420)
    expect failed_wr.ok to be no
    expect failed_wr.reason to be "no_space"
    expect failed_wr.fs.bytes_used to be 4
    expect failed_wr.fs.next_inode to be before_next
    expect SimVfs.fs_read_file(failed_wr.fs, "/a.txt").data to be "abcd"
    set fs to failed_wr.fs
    set op to SimVfs.fs_open(fs, "/a.txt", 2)
    set fs to op.fs
    set rd to SimVfs.fs_read_fd(fs, op.fd, 2)
    expect rd.data to be "ab"
    set fs to rd.fs
    set wfail to SimVfs.fs_write_fd(fs, op.fd, "123")
    expect wfail.ok to be no
    expect wfail.reason to be "no_space"
    expect wfail.fs.bytes_used to be 4
    expect SimVfs.fs_read_file(wfail.fs, "/a.txt").data to be "abcd"
    set rd2 to SimVfs.fs_read_fd(wfail.fs, op.fd, 2)
    expect rd2.data to be "cd"
    set inode_fs to SimVfs.tmpfs_new_with(64, 2)
    set c1 to SimVfs.fs_write_file(inode_fs, "/one", "1", 420)
    expect c1.ok to be yes
    set inode_fs to c1.fs
    set next_id to inode_fs.next_inode
    set c2 to SimVfs.fs_write_file(inode_fs, "/two", "2", 420)
    expect c2.ok to be no
    expect c2.reason to be "no_inodes"
    expect c2.fs.bytes_used to be 1
    expect c2.fs.inodes_used to be 2
    expect c2.fs.next_inode to be next_id
end

test "tmpfs-vfs: unlinked descriptors retain quota until last close and detached writes stay atomic"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(6, 8)
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "abc", 420).fs
    set op1 to SimVfs.fs_open(fs, "/a.txt", 2)
    set fs to op1.fs
    set op2 to SimVfs.fs_open(fs, "/a.txt", 2)
    set fs to op2.fs
    set fs to SimVfs.fs_unlink(fs, "/a.txt").fs
    expect fs.bytes_used to be 3
    expect fs.inodes_used to be 2
    set blocked to SimVfs.fs_write_file(fs, "/b.txt", "1234", 420)
    expect blocked.ok to be no
    expect blocked.reason to be "no_space"
    expect blocked.fs.bytes_used to be 3
    expect SimVfs.fs_read_file(blocked.fs, "/b.txt").ok to be no
    set fs to blocked.fs
    set wr1 to SimVfs.fs_write_fd(fs, op1.fd, "1234")
    expect wr1.ok to be yes
    set fs to wr1.fs
    expect fs.bytes_used to be 4
    set over to SimVfs.fs_write_fd(fs, op2.fd, "1234567")
    expect over.ok to be no
    expect over.reason to be "no_space"
    expect over.fs.bytes_used to be 4
    set rd2 to SimVfs.fs_read_fd(over.fs, op2.fd, 10)
    expect rd2.ok to be yes
    expect rd2.data to be "1234"
    set fs to rd2.fs
    set c1 to SimVfs.fs_close(fs, op1.fd)
    expect c1.ok to be yes
    set fs to c1.fs
    expect fs.bytes_used to be 4
    set c2 to SimVfs.fs_close(fs, op2.fd)
    expect c2.ok to be yes
    set fs to c2.fs
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 1
    set refill to SimVfs.fs_write_file(fs, "/b.txt", "1234", 420)
    expect refill.ok to be yes
    expect refill.fs.bytes_used to be 4
end

test "tmpfs-vfs: mounted unlink keeps descriptor quota until VFS close"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount_with(vfs, "/mnt/q", 4, 8).fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/q/gone.txt", "abc").fs
    set op to SimVfs.vfs_open(vfs, "/mnt/q/gone.txt", 2)
    expect op.ok to be yes
    set vfs to op.fs
    set rm to SimVfs.vfs_unlink(vfs, "/mnt/q/gone.txt")
    expect rm.ok to be yes
    set vfs to rm.fs
    set telemetry to SimVfs.tmpfs_usage(SimVfs.resolve_mount(vfs, "/mnt/q").fs)
    expect telemetry.bytes_used to be 3
    set blocked to SimVfs.vfs_write_file(vfs, "/mnt/q/new.txt", "1234")
    expect blocked.ok to be no
    expect blocked.reason to be "no_space"
    set vfs to blocked.fs
    set qseek to SimVfs.vfs_seek(vfs, op.fd, 3)
    expect qseek.ok to be yes
    set vfs to qseek.fs
    set wr to SimVfs.vfs_write_fd(vfs, op.fd, "d")
    expect wr.ok to be yes
    set vfs to wr.fs
    set after_wr to SimVfs.tmpfs_usage(SimVfs.resolve_mount(vfs, "/mnt/q").fs)
    expect after_wr.bytes_used to be 4
    set cl to SimVfs.vfs_close(vfs, op.fd)
    expect cl.ok to be yes
    set vfs to cl.fs
    set after_cl to SimVfs.tmpfs_usage(SimVfs.resolve_mount(vfs, "/mnt/q").fs)
    expect after_cl.bytes_used to be 0
    expect after_cl.inodes_used to be 1
end

test "tmpfs-vfs: device and file modes enforce permissions before device semantics"
    import SimVfs
    set devfs to SimVfs.devfs_new()
    set locked to SimVfs.fs_mkdev(devfs, "/dev/locked", "uart", 0)
    expect locked.ok to be yes
    set devfs to locked.fs
    expect SimVfs.fs_read_file(devfs, "/dev/locked").reason to be "not_readable"
    expect SimVfs.fs_write_file(devfs, "/dev/locked", "x", 438).reason to be "not_writable"
    expect SimVfs.fs_open(devfs, "/dev/locked", 0).reason to be "not_readable"
    expect SimVfs.fs_open(devfs, "/dev/locked", 1).reason to be "not_writable"
    expect SimVfs.fs_open(devfs, "/dev/locked", 2).reason to be "not_readable"
    set null_locked to SimVfs.fs_mkdev(devfs, "/dev/null_locked", "null", 0)
    expect null_locked.ok to be yes
    set devfs to null_locked.fs
    expect SimVfs.fs_read_file(devfs, "/dev/null_locked").reason to be "not_readable"
    expect SimVfs.fs_write_file(devfs, "/dev/null_locked", "x", 438).reason to be "not_writable"
    set zero_wr to SimVfs.fs_write_file(devfs, "/dev/null_wr", "", 438)
    expect zero_wr.ok to be yes
    set ro_null to SimVfs.fs_mkdev(devfs, "/dev/ro_null", "null", 292)
    expect ro_null.ok to be yes
    set devfs to ro_null.fs
    expect SimVfs.fs_read_file(devfs, "/dev/ro_null").ok to be yes
    expect SimVfs.fs_write_file(devfs, "/dev/ro_null", "x", 438).reason to be "not_writable"
    expect SimVfs.fs_open(devfs, "/dev/ro_null", 2).reason to be "not_writable"
    set wo_null to SimVfs.fs_mkdev(devfs, "/dev/wo_null", "null", 146)
    expect wo_null.ok to be yes
    set devfs to wo_null.fs
    expect SimVfs.fs_read_file(devfs, "/dev/wo_null").reason to be "not_readable"
    set wo_open to SimVfs.fs_open(devfs, "/dev/wo_null", 1)
    expect wo_open.ok to be yes
    set devfs to wo_open.fs
    set wo_wr to SimVfs.fs_write_fd(devfs, wo_open.fd, "discard")
    expect wo_wr.ok to be yes
    expect SimVfs.fs_read_fd(wo_wr.fs, wo_open.fd, 1).reason to be "not_readable"
    set fs to SimVfs.tmpfs_new()
    set mzero to SimVfs.fs_write_file(fs, "/zero.txt", "x", 0)
    expect mzero.ok to be yes
    set fs to mzero.fs
    expect SimVfs.fs_read_file(fs, "/zero.txt").reason to be "not_readable"
    expect SimVfs.fs_write_file(fs, "/zero.txt", "y", 420).reason to be "not_writable"
    expect SimVfs.fs_open(fs, "/zero.txt", 0).reason to be "not_readable"
    expect SimVfs.fs_open(fs, "/zero.txt", 1).reason to be "not_writable"
    set tmp_null to SimVfs.fs_mkdev(fs, "/null0", "null", 0)
    expect tmp_null.ok to be yes
    set fs to tmp_null.fs
    expect SimVfs.fs_read_file(fs, "/null0").reason to be "not_readable"
    expect SimVfs.fs_write_file(fs, "/null0", "x", 438).reason to be "not_writable"
end

test "tmpfs-vfs: sparse writes stay sparse and bounded reads avoid materialization"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(1073741824, 8)
    set fs to SimVfs.fs_write_file(fs, "/sparse.bin", "", 420).fs
    set op to SimVfs.fs_open(fs, "/sparse.bin", 2)
    expect op.ok to be yes
    set fs to op.fs
    set seek to SimVfs.fs_seek(fs, op.fd, 1073741823)
    expect seek.ok to be yes
    set fs to seek.fs
    set wr to SimVfs.fs_write_fd(fs, op.fd, "Z")
    expect wr.ok to be yes
    set fs to wr.fs
    expect fs.bytes_used to be 1073741824
    expect SimVfs.fs_stat(fs, "/sparse.bin").size to be 1073741824
    set too_big to SimVfs.fs_read_file(fs, "/sparse.bin")
    expect too_big.ok to be no
    expect too_big.reason to be "too_large"
    set seek2 to SimVfs.fs_seek(fs, op.fd, 1073741822)
    set fs to seek2.fs
    set tail to SimVfs.fs_read_fd(fs, op.fd, 8)
    expect tail.ok to be yes
    expect tail.data to be bytes_text([0, 90])
    expect tail.eof to be yes
    set seek3 to SimVfs.fs_seek(fs, op.fd, 0)
    set fs to seek3.fs
    set head to SimVfs.fs_read_fd(fs, op.fd, 4)
    expect head.ok to be yes
    expect head.data to be bytes_text([0, 0, 0, 0])
    expect head.eof to be no
    set next_inode to fs.next_inode
    set over to SimVfs.fs_write_file(fs, "/too.txt", "x", 420)
    expect over.ok to be no
    expect over.reason to be "no_space"
    expect over.fs.next_inode to be next_inode
    expect over.fs.bytes_used to be 1073741824
    set ramfs to SimVfs.vfs_new()
    set ramfs to SimVfs.fs_write_file(ramfs, "/ram.bin", "", 420).fs
    set rop to SimVfs.fs_open(ramfs, "/ram.bin", 2)
    set ramfs to rop.fs
    set rseek to SimVfs.vfs_seek(ramfs, rop.fd, 1073741823)
    expect rseek.ok to be yes
    set ramfs to rseek.fs
    set rwr to SimVfs.vfs_write_fd(ramfs, rop.fd, "Q")
    expect rwr.ok to be yes
    set ramfs to rwr.fs
    expect ramfs.bytes_used to be 1073741824
    expect ramfs.bytes_peak to be 1073741824
    expect SimVfs.fs_read_file(ramfs, "/ram.bin").reason to be "too_large"
    set rtail_seek to SimVfs.vfs_seek(ramfs, rop.fd, 1073741823)
    set ramfs to rtail_seek.fs
    set rtail to SimVfs.vfs_read_fd(ramfs, rop.fd, 2)
    expect rtail.ok to be yes
    expect rtail.data to be "Q"
    expect rtail.eof to be yes
end

test "tmpfs-vfs: interior writes into extents larger than the materialization bound preserve tails"
    import SimVfs
    set big to "a"
    set big_i to 0
    while big_i < 20
        set big to big + big
        set big_i to big_i + 1
    end
    set big to big + "TAIL"
    expect length(bytes_from_text(big)) to be 1048580
    set fs to SimVfs.tmpfs_new_with(1073741824, 8)
    set fs to SimVfs.fs_write_file(fs, "/extent.bin", big, 420).fs
    expect fs.bytes_used to be 1048580
    set op to SimVfs.fs_open(fs, "/extent.bin", 2)
    expect op.ok to be yes
    set fs to op.fs
    set sk to SimVfs.fs_seek(fs, op.fd, 1048578)
    expect sk.ok to be yes
    set fs to sk.fs
    set wr to SimVfs.fs_write_fd(fs, op.fd, "Z")
    expect wr.ok to be yes
    set fs to wr.fs
    expect fs.bytes_used to be 1048580
    expect SimVfs.fs_stat(fs, "/extent.bin").size to be 1048580
    set tail_sk to SimVfs.fs_seek(fs, op.fd, 1048576)
    set fs to tail_sk.fs
    set tail_rd to SimVfs.fs_read_fd(fs, op.fd, 4)
    expect tail_rd.ok to be yes
    expect tail_rd.data to be "TAZL"
    expect tail_rd.eof to be yes
end

test "tmpfs-vfs: malformed filesystem records are rejected on operation and mount"
    import SimVfs
    set good to SimVfs.tmpfs_new()
    set good to SimVfs.fs_write_file(good, "/a.txt", "abc", 420).fs
    set bad_limit to good
    set bad_limit.max_bytes to 0
    expect SimVfs.fs_write_file(bad_limit, "/b.txt", "x", 420).reason to be "bad_fs"
    expect SimVfs.fs_lookup(bad_limit, "/a.txt").reason to be "bad_fs"
    expect SimVfs.tmpfs_usage(bad_limit).reason to be "bad_fs"
    set vfs to SimVfs.vfs_new()
    set mount_bad to SimVfs.fs_mount(vfs, "/mnt/bad", bad_limit)
    expect mount_bad.ok to be no
    expect mount_bad.reason to be "bad_fs"
    expect SimVfs.fs_mounted(mount_bad.fs, "/mnt/bad") to be no
    set bad_kind to good
    set r1 to bad_kind.root
    set r1.kind to "mystery"
    set bad_kind.root to r1
    expect SimVfs.fs_read_file(bad_kind, "/a.txt").reason to be "bad_fs"
    set bad_fds to good
    set bad_fds.fds to {}
    expect SimVfs.fs_open(bad_fds, "/a.txt", 0).reason to be "bad_fs"
    set bad_slot to good
    set t1 to bad_slot.fds
    set s1 to t1.slots
    set s1 to SimVfs.list_set(s1, 0, 7)
    set t1.slots to s1
    set bad_slot.fds to t1
    expect SimVfs.fs_open(bad_slot, "/a.txt", 0).reason to be "bad_fs"
    set bad_mounts to good
    set bad_mounts.mounts to []
    set m1 to {path: "./bad", fs: SimVfs.tmpfs_new()}
    set bad_mounts.mounts to push(bad_mounts.mounts, m1)
    expect SimVfs.fs_mount(vfs, "/mnt/bad2", bad_mounts).reason to be "bad_fs"
    set bad_blocks to good
    set r2 to bad_blocks.root
    set kids to r2.children
    set file_inode to kids[0]
    set blks to file_inode.blocks
    set blks to push(blks, {start: 1, data: "x"})
    set file_inode.blocks to blks
    set kids to SimVfs.list_set(kids, 0, file_inode)
    set r2.children to kids
    set bad_blocks.root to r2
    expect SimVfs.fs_read_file(bad_blocks, "/a.txt").reason to be "bad_fs"
    set bad_dup to good
    set r3 to bad_dup.root
    set kids3 to r3.children
    set dup_child to kids3[0]
    set kids3 to push(kids3, dup_child)
    set r3.children to kids3
    set bad_dup.root to r3
    expect SimVfs.fs_read_file(bad_dup, "/a.txt").reason to be "bad_fs"
    set empty_bad to {}
    expect SimVfs.fs_mount(vfs, "/mnt/empty", empty_bad).reason to be "bad_fs"
end

test "tmpfs-vfs: returned records are deeply detached from live filesystem state"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "abc", 420).fs
    set snapshot to fs
    set r to snapshot.root
    set r.name to "hacked"
    set snapshot.root to r
    expect fs.root.name to be "/"
    set looked to SimVfs.fs_lookup(fs, "/a.txt")
    expect looked.ok to be yes
    set li to looked.inode
    set li.size to 99
    set li.data to "boom"
    set looked.inode to li
    set again to SimVfs.fs_lookup(fs, "/a.txt")
    expect again.inode.size to be 3
    expect SimVfs.fs_read_file(fs, "/a.txt").data to be "abc"
    set op to SimVfs.fs_open(fs, "/a.txt", 2)
    set base to op.fs
    set mutated to base
    set t to mutated.fds
    set slots to t.slots
    set ent to slots[op.fd]
    set ent.offset to 99
    set slots to SimVfs.list_set(slots, op.fd, ent)
    set t.slots to slots
    set mutated.fds to t
    expect SimVfs.fs_read_fd(base, op.fd, 1).data to be "a"
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/x.txt", "safe").fs
    set resolved to SimVfs.resolve_mount(vfs, "/mnt/a")
    expect resolved.mounted to be yes
    set mfs to resolved.fs
    set mr to mfs.root
    set mr.name to "bad"
    set mfs.root to mr
    expect SimVfs.resolve_mount(vfs, "/mnt/a").fs.root.name to be "/"
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/x.txt").data to be "safe"
end

test "tmpfs-vfs: directory modes enforce search list create unlink and mounted VFS access"
    import SimVfs
    set dfs to SimVfs.tmpfs_new()
    set dfs to SimVfs.fs_mkdir(dfs, "/locked").fs
    set dfs to SimVfs.fs_write_file(dfs, "/locked/inside.txt", "secret", 420).fs
    set dr to dfs.root
    set dkids to dr.children
    set dlocked to dkids[0]
    set dlocked.mode to 0
    set dkids to SimVfs.list_set(dkids, 0, dlocked)
    set dr.children to dkids
    set dfs.root to dr
    expect SimVfs.fs_lookup(dfs, "/locked").ok to be no
    expect SimVfs.fs_lookup(dfs, "/locked").reason to be "not_searchable"
    expect SimVfs.fs_list(dfs, "/locked").ok to be no
    expect SimVfs.fs_list(dfs, "/locked").reason to be "not_readable"
    expect SimVfs.fs_read_file(dfs, "/locked/inside.txt").reason to be "not_searchable"
    expect SimVfs.fs_open(dfs, "/locked/inside.txt", 0).reason to be "not_searchable"
    expect SimVfs.fs_write_file(dfs, "/locked/new.txt", "x", 420).reason to be "not_searchable"
    expect SimVfs.fs_mkdir(dfs, "/locked/sub").reason to be "not_searchable"
    expect SimVfs.fs_mkdev(dfs, "/locked/dev", "uart", 438).reason to be "not_searchable"
    expect SimVfs.fs_mkdir_p(dfs, "/locked/deep/leaf").reason to be "not_searchable"
    expect SimVfs.fs_unlink(dfs, "/locked/inside.txt").reason to be "not_searchable"
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.fs_mount(vfs, "/mnt/lock", dfs).fs
    expect SimVfs.vfs_lookup(vfs, "/mnt/lock/locked").reason to be "not_searchable"
    expect SimVfs.vfs_list(vfs, "/mnt/lock/locked").reason to be "not_readable"
    expect SimVfs.vfs_write_file(vfs, "/mnt/lock/locked/new.txt", "x").reason to be "not_searchable"
    expect SimVfs.vfs_unlink(vfs, "/mnt/lock/locked/inside.txt").reason to be "not_searchable"
    expect SimVfs.vfs_mkdir(vfs, "/mnt/lock/locked/sub").reason to be "not_searchable"
    set dr2 to dfs.root
    set dkids2 to dr2.children
    set dlocked2 to dkids2[0]
    set dlocked2.mode to 365
    set dkids2 to SimVfs.list_set(dkids2, 0, dlocked2)
    set dr2.children to dkids2
    set dfs.root to dr2
    expect SimVfs.fs_lookup(dfs, "/locked/inside.txt").ok to be yes
    set dlist to SimVfs.fs_list(dfs, "/locked")
    expect dlist.ok to be yes
    expect dlist.entries[0] to be "inside.txt"
    expect SimVfs.fs_write_file(dfs, "/locked/new.txt", "x", 420).reason to be "not_writable"
    expect SimVfs.fs_mkdir(dfs, "/locked/sub").reason to be "not_writable"
    expect SimVfs.fs_mkdev(dfs, "/locked/dev", "uart", 438).reason to be "not_writable"
    expect SimVfs.fs_mkdir_p(dfs, "/locked/deep/leaf").reason to be "not_writable"
    expect SimVfs.fs_unlink(dfs, "/locked/inside.txt").reason to be "not_writable"
    set vfs2 to SimVfs.vfs_new()
    set vfs2 to SimVfs.fs_mount(vfs2, "/mnt/ro", dfs).fs
    expect SimVfs.vfs_lookup(vfs2, "/mnt/ro/locked/inside.txt").ok to be yes
    expect SimVfs.vfs_list(vfs2, "/mnt/ro/locked").ok to be yes
    expect SimVfs.vfs_write_file(vfs2, "/mnt/ro/locked/new.txt", "x").reason to be "not_writable"
    expect SimVfs.vfs_unlink(vfs2, "/mnt/ro/locked/inside.txt").reason to be "not_writable"
    expect SimVfs.vfs_mkdir(vfs2, "/mnt/ro/locked/sub").reason to be "not_writable"
end

test "tmpfs-vfs: fs_id aliasing and duplicate mount ids are rejected across the whole tree"
    import SimVfs
    set av to SimVfs.vfs_new()
    set av to SimVfs.tmpfs_mount(av, "/mnt/a").fs
    set aliasfs to SimVfs.resolve_mount(av, "/mnt/a").fs
    set alias_mount to SimVfs.vfs_mount(av, "/mnt/b", aliasfs)
    expect alias_mount.ok to be no
    expect alias_mount.reason to be "bad_fs"
    set av to SimVfs.tmpfs_mount(av, "/mnt/a/sub").fs
    set outerfs to SimVfs.resolve_mount(av, "/mnt/a").fs
    set amounts to av.mounts
    set am0 to amounts[0]
    set am0fs to am0.fs
    set am0mts to am0fs.mounts
    set amsub to am0mts[0]
    set amsubfs to amsub.fs
    set amsubfs.fs_id to outerfs.fs_id
    set amsub.fs to amsubfs
    set am0mts to SimVfs.list_set(am0mts, 0, amsub)
    set am0fs.mounts to am0mts
    set am0.fs to am0fs
    set amounts to SimVfs.list_set(amounts, 0, am0)
    set badv to av
    set badv.mounts to amounts
    expect SimVfs.fs_write_file(badv, "/x.txt", "x", 420).reason to be "bad_fs"
    expect SimVfs.vfs_lookup(badv, "/mnt/a").reason to be "bad_fs"
end

test "tmpfs-vfs: nested mounts resolve recursively and remounts preserve submounts and container mountpoints"
    import SimVfs
    set nv to SimVfs.vfs_new()
    set nm1 to SimVfs.tmpfs_mount(nv, "/mnt/a")
    expect nm1.ok to be yes
    set nv to nm1.fs
    set nm2 to SimVfs.tmpfs_mount(nv, "/mnt/a/sub")
    expect nm2.ok to be yes
    set nv to nm2.fs
    set nv to SimVfs.vfs_write_file(nv, "/mnt/a/outer.txt", "outer").fs
    set nv to SimVfs.vfs_write_file(nv, "/mnt/a/sub/deep.txt", "deep").fs
    expect SimVfs.vfs_read_file(nv, "/mnt/a/outer.txt").data to be "outer"
    expect SimVfs.vfs_read_file(nv, "/mnt/a/sub/deep.txt").data to be "deep"
    expect SimVfs.vfs_lookup(nv, "/sub").ok to be no
    set containerfs to SimVfs.resolve_mount(nv, "/mnt/a").fs
    expect SimVfs.fs_lookup(containerfs, "/sub").ok to be yes
    expect SimVfs.fs_lookup(containerfs, "/outer.txt").ok to be yes
    set rem1 to SimVfs.tmpfs_mount(nv, "/mnt/a")
    expect rem1.ok to be yes
    set nv to rem1.fs
    expect SimVfs.vfs_read_file(nv, "/mnt/a/outer.txt").ok to be no
    expect SimVfs.vfs_read_file(nv, "/mnt/a/sub/deep.txt").data to be "deep"
    expect SimVfs.vfs_lookup(nv, "/sub").ok to be no
    set nv to SimVfs.vfs_write_file(nv, "/mnt/a/fresh.txt", "fresh").fs
    expect SimVfs.vfs_read_file(nv, "/mnt/a/fresh.txt").data to be "fresh"
    expect SimVfs.vfs_read_file(nv, "/mnt/a/sub/deep.txt").data to be "deep"
    set nv to SimVfs.tmpfs_mount(nv, "/mnt/a/sub/grand").fs
    set nv to SimVfs.vfs_write_file(nv, "/mnt/a/sub/grand/g.txt", "grand").fs
    expect SimVfs.vfs_read_file(nv, "/mnt/a/sub/grand/g.txt").data to be "grand"
    expect SimVfs.vfs_lookup(nv, "/grand").ok to be no
    set rem2 to SimVfs.tmpfs_mount(nv, "/mnt/a")
    expect rem2.ok to be yes
    set nv to rem2.fs
    expect SimVfs.vfs_read_file(nv, "/mnt/a/fresh.txt").ok to be no
    expect SimVfs.vfs_read_file(nv, "/mnt/a/sub/deep.txt").data to be "deep"
    expect SimVfs.vfs_read_file(nv, "/mnt/a/sub/grand/g.txt").data to be "grand"
    set pmfs to SimVfs.tmpfs_new()
    set pmfs to SimVfs.fs_mkdir(pmfs, "/locked").fs
    set pr to pmfs.root
    set pk to pr.children
    set pl to pk[0]
    set pl.mode to 365
    set pk to SimVfs.list_set(pk, 0, pl)
    set pr.children to pk
    set pmfs.root to pr
    set pv to SimVfs.vfs_new()
    set pv to SimVfs.fs_mount(pv, "/mnt/ro", pmfs).fs
    set denied_mount to SimVfs.tmpfs_mount(pv, "/mnt/ro/locked/sub")
    expect denied_mount.ok to be no
    expect denied_mount.reason to be "not_writable"
    expect SimVfs.vfs_lookup(denied_mount.fs, "/mnt/ro/locked/sub").ok to be no
    set pv2 to SimVfs.vfs_new()
    set pv2 to SimVfs.fs_write_file(pv2, "/plain", "x", 420).fs
    set over_file_mount to SimVfs.tmpfs_mount(pv2, "/plain")
    expect over_file_mount.ok to be no
    expect over_file_mount.reason to be "not_dir"
end

test "tmpfs-vfs: accounting overflow and malformed records are rejected with exact invariants"
    import SimVfs
    set bbase to SimVfs.tmpfs_new_with(10, 8)
    set bbase to SimVfs.fs_write_file(bbase, "/a", "abcd", 420).fs
    set b_zero to bbase
    set b_zero.bytes_used to 0
    expect SimVfs.fs_read_file(b_zero, "/a").reason to be "bad_fs"
    set b_hi to bbase
    set b_hi.bytes_used to 5
    expect SimVfs.fs_read_file(b_hi, "/a").reason to be "bad_fs"
    set b_pm to bbase
    set b_pm.bytes_peak to 11
    expect SimVfs.fs_read_file(b_pm, "/a").reason to be "bad_fs"
    set b_pu to bbase
    set b_pu.bytes_peak to 3
    expect SimVfs.fs_read_file(b_pu, "/a").reason to be "bad_fs"
    set b_il to bbase
    set b_il.inodes_used to 1
    expect SimVfs.fs_read_file(b_il, "/a").reason to be "bad_fs"
    set b_ih to bbase
    set b_ih.inodes_used to 3
    expect SimVfs.fs_read_file(b_ih, "/a").reason to be "bad_fs"
    set btry to SimVfs.tmpfs_new_with(10, 2)
    set btry to SimVfs.fs_write_file(btry, "/a", "a", 420).fs
    set b_imax to btry
    set b_imax.inodes_used to 3
    expect SimVfs.fs_read_file(b_imax, "/a").reason to be "bad_fs"
    set b_sm to bbase
    set b_sm.max_bytes to 3
    expect SimVfs.fs_read_file(b_sm, "/a").reason to be "bad_fs"
    set b_det to SimVfs.tmpfs_new_with(6, 8)
    set b_det to SimVfs.fs_write_file(b_det, "/a", "abc", 420).fs
    set b_op to SimVfs.fs_open(b_det, "/a", 2)
    set b_det to b_op.fs
    set b_det to SimVfs.fs_unlink(b_det, "/a").fs
    expect b_det.bytes_used to be 3
    expect b_det.inodes_used to be 2
    set b_bad_det to b_det
    set b_bad_det.bytes_used to 2
    expect SimVfs.fs_write_file(b_bad_det, "/b", "x", 420).reason to be "bad_fs"
    set ram to SimVfs.ramfs_new()
    expect ram.inodes_used to be 1
    set ram to SimVfs.fs_write_file(ram, "/r", "abc", 420).fs
    expect ram.inodes_used to be 2
    set ram_low to ram
    set ram_low.inodes_used to 1
    expect SimVfs.fs_read_file(ram_low, "/r").reason to be "bad_fs"
    set ram_bytes to ram
    set ram_bytes.bytes_used to 1
    expect SimVfs.fs_read_file(ram_bytes, "/r").reason to be "bad_fs"
    set ram_peak to ram
    set ram_peak.bytes_peak to 1
    expect SimVfs.fs_read_file(ram_peak, "/r").reason to be "bad_fs"
    set ovfs to SimVfs.tmpfs_new_with(10, 8)
    set ovfs.next_inode to 9007199254740991
    expect SimVfs.fs_lookup(ovfs, "/").ok to be yes
    set ov_mkdir to SimVfs.fs_mkdir(ovfs, "/d")
    expect ov_mkdir.ok to be no
    expect ov_mkdir.reason to be "no_inodes"
    expect ov_mkdir.fs.next_inode to be 9007199254740991
    expect ov_mkdir.fs.inodes_used to be 1
    set ov_write to SimVfs.fs_write_file(ovfs, "/f", "x", 420)
    expect ov_write.ok to be no
    expect ov_write.reason to be "no_inodes"
    set ov_dev to SimVfs.fs_mkdev(ovfs, "/devx", "uart", 438)
    expect ov_dev.ok to be no
    expect ov_dev.reason to be "no_inodes"
    set ov_mp to SimVfs.fs_mkdir_p(ovfs, "/a/b")
    expect ov_mp.ok to be no
    expect ov_mp.reason to be "no_inodes"
    set extfs to SimVfs.tmpfs_new_with(1073741824, 8)
    set extfs to SimVfs.fs_write_file(extfs, "/e", "a", 420).fs
    set er to extfs.root
    set ek to er.children
    set ei to ek[0]
    set eblocks to []
    set ecount to 0
    while ecount < 1025
        set eblocks to push(eblocks, {start: ecount, data: "a"})
        set ecount to ecount + 1
    end
    set ei.blocks to eblocks
    set ei.size to 1025
    set ek to SimVfs.list_set(ek, 0, ei)
    set er.children to ek
    set extfs.root to er
    expect SimVfs.fs_read_file(extfs, "/e").reason to be "bad_fs"
end

test "tmpfs-vfs: path helpers and str_slice validate arguments and preserve UTF-8 boundaries"
    import SimVfs
    expect SimVfs.normalize_path("") to be ""
    expect SimVfs.normalize_path(nothing) to be ""
    expect SimVfs.path_parent("") to be ""
    expect SimVfs.path_basename("") to be ""
    expect SimVfs.path_join("/a/b", "c") to be "/a/b/c"
    expect SimVfs.path_join("/", "dev") to be "/dev"
    expect SimVfs.path_join("/a/b", "../c") to be ""
    expect SimVfs.path_join("/a/b", "..") to be ""
    expect SimVfs.path_join("/a/b", "/c") to be ""
    expect SimVfs.path_join("/a/b", "x/../y") to be ""
    expect SimVfs.path_join("/a/b", "") to be ""
    expect SimVfs.path_join("/a/b", nothing) to be ""
    expect SimVfs.path_join(nothing, "c") to be ""
    expect SimVfs.str_slice(nothing, 0, 1) to be ""
    expect SimVfs.str_slice("abc", nothing, 1) to be ""
    expect SimVfs.str_slice("abc", 0, nothing) to be ""
    expect SimVfs.str_slice("abc", 1.5, 1) to be ""
    expect SimVfs.str_slice("abc", 0, 1.5) to be ""
    expect SimVfs.str_slice("abc", -1, 1) to be ""
    expect SimVfs.str_slice("abc", 0, -1) to be ""
    expect SimVfs.str_slice("abc", 9007199254740992, 1) to be ""
    expect SimVfs.str_slice("abc", 0, 9007199254740992) to be ""
    expect SimVfs.str_slice("abcdef", 2, 3) to be "cde"
    expect SimVfs.str_slice("abc", 5, 1) to be ""
    expect SimVfs.str_slice("abc", 0, 0) to be ""
    expect SimVfs.str_slice("éx", 0, 2) to be "é"
    expect SimVfs.str_slice("éx", 2, 1) to be "x"
    expect SimVfs.str_slice("éx", 0, 3) to be "éx"
    expect SimVfs.str_slice("éx", 1, 1) to be ""
    expect SimVfs.str_slice("éx", 0, 1) to be ""
end

test "tmpfs-vfs: two mounted descriptors track grow shrink unlink quota and last-close reclaim"
    import SimVfs
    set tv to SimVfs.vfs_new()
    set tm to SimVfs.tmpfs_mount_with(tv, "/mnt/two", 6, 8)
    expect tm.ok to be yes
    set tv to tm.fs
    set tv to SimVfs.vfs_write_file(tv, "/mnt/two/f.txt", "abc").fs
    set fop1 to SimVfs.vfs_open(tv, "/mnt/two/f.txt", 2)
    set tv to fop1.fs
    set fop2 to SimVfs.vfs_open(tv, "/mnt/two/f.txt", 2)
    set tv to fop2.fs
    set f1seek to SimVfs.vfs_seek(tv, fop1.fd, 3)
    set tv to f1seek.fs
    set f1wr to SimVfs.vfs_write_fd(tv, fop1.fd, "de")
    expect f1wr.ok to be yes
    set tv to f1wr.fs
    set tusage1 to SimVfs.tmpfs_usage(SimVfs.resolve_mount(tv, "/mnt/two").fs)
    expect tusage1.bytes_used to be 5
    set f2rd to SimVfs.vfs_read_fd(tv, fop2.fd, 10)
    expect f2rd.ok to be yes
    expect f2rd.data to be "abcde"
    set tv to f2rd.fs
    set f2seek to SimVfs.vfs_seek(tv, fop2.fd, 0)
    set tv to f2seek.fs
    set f2wr to SimVfs.vfs_write_fd(tv, fop2.fd, "123456")
    expect f2wr.ok to be yes
    set tv to f2wr.fs
    set tusage2 to SimVfs.tmpfs_usage(SimVfs.resolve_mount(tv, "/mnt/two").fs)
    expect tusage2.bytes_used to be 6
    set f1seek_b to SimVfs.vfs_seek(tv, fop1.fd, 0)
    set tv to f1seek_b.fs
    set f1rd to SimVfs.vfs_read_fd(tv, fop1.fd, 10)
    expect f1rd.data to be "123456"
    set tv to f1rd.fs
    set shrink to SimVfs.vfs_write_file(tv, "/mnt/two/f.txt", "xy")
    expect shrink.ok to be yes
    set tv to shrink.fs
    set tusage3 to SimVfs.tmpfs_usage(SimVfs.resolve_mount(tv, "/mnt/two").fs)
    expect tusage3.bytes_used to be 2
    expect tusage3.inodes_used to be 2
    set f1s0 to SimVfs.vfs_seek(tv, fop1.fd, 0)
    set tv to f1s0.fs
    set f1rd2 to SimVfs.vfs_read_fd(tv, fop1.fd, 10)
    expect f1rd2.data to be "xy"
    set tv to f1rd2.fs
    set f2s0 to SimVfs.vfs_seek(tv, fop2.fd, 0)
    set tv to f2s0.fs
    set f2rd2 to SimVfs.vfs_read_fd(tv, fop2.fd, 10)
    expect f2rd2.data to be "xy"
    set tv to f2rd2.fs
    set f1seek2 to SimVfs.vfs_seek(tv, fop1.fd, 2)
    set tv to f1seek2.fs
    set f1wr2 to SimVfs.vfs_write_fd(tv, fop1.fd, "zz")
    expect f1wr2.ok to be yes
    set tv to f1wr2.fs
    set tusage4 to SimVfs.tmpfs_usage(SimVfs.resolve_mount(tv, "/mnt/two").fs)
    expect tusage4.bytes_used to be 4
    set f2s_after_grow to SimVfs.vfs_seek(tv, fop2.fd, 0)
    set tv to f2s_after_grow.fs
    set f2rd3 to SimVfs.vfs_read_fd(tv, fop2.fd, 10)
    expect f2rd3.data to be "xyzz"
    set tv to f2rd3.fs
    set trm to SimVfs.vfs_unlink(tv, "/mnt/two/f.txt")
    expect trm.ok to be yes
    set tv to trm.fs
    set f2seek2 to SimVfs.vfs_seek(tv, fop2.fd, 0)
    set tv to f2seek2.fs
    set over_grow to SimVfs.vfs_write_fd(tv, fop2.fd, "1234567")
    expect over_grow.ok to be no
    expect over_grow.reason to be "no_space"
    expect over_grow.fs.bytes_used to be 0
    set tv to over_grow.fs
    set fa_s0 to SimVfs.vfs_seek(tv, fop1.fd, 0)
    set tv to fa_s0.fs
    set rd_after_fail to SimVfs.vfs_read_fd(tv, fop1.fd, 10)
    expect rd_after_fail.ok to be yes
    expect rd_after_fail.data to be "xyzz"
    set tv to rd_after_fail.fs
    set tc1 to SimVfs.vfs_close(tv, fop1.fd)
    expect tc1.ok to be yes
    set tv to tc1.fs
    set tus_still to SimVfs.tmpfs_usage(SimVfs.resolve_mount(tv, "/mnt/two").fs)
    expect tus_still.bytes_used to be 4
    expect tus_still.inodes_used to be 2
    set tc2 to SimVfs.vfs_close(tv, fop2.fd)
    expect tc2.ok to be yes
    set tv to tc2.fs
    set tus_done to SimVfs.tmpfs_usage(SimVfs.resolve_mount(tv, "/mnt/two").fs)
    expect tus_done.bytes_used to be 0
    expect tus_done.inodes_used to be 1
    set refill to SimVfs.vfs_write_file(tv, "/mnt/two/new.txt", "123456")
    expect refill.ok to be yes
    set tv to refill.fs
    expect SimVfs.vfs_read_file(tv, "/mnt/two/new.txt").data to be "123456"
end

test "tmpfs-vfs: device targets enforce a strict ASCII device-name grammar"
    import SimVfs
    set devfs to SimVfs.devfs_new()
    expect devfs.bytes_used to be 0
    expect devfs.inodes_used to be 4
    expect SimVfs.fs_mkdev(devfs, "/dev/slash", "/", 438).reason to be "bad_target"
    expect SimVfs.fs_mkdev(devfs, "/dev/dotdot", "..", 438).reason to be "bad_target"
    expect SimVfs.fs_mkdev(devfs, "/dev/dot", "a.b", 438).reason to be "bad_target"
    expect SimVfs.fs_mkdev(devfs, "/dev/colon", "a:b", 438).reason to be "bad_target"
    expect SimVfs.fs_mkdev(devfs, "/dev/space", "uart 0", 438).reason to be "bad_target"
    expect SimVfs.fs_mkdev(devfs, "/dev/empty", "", 438).reason to be "bad_target"
    expect SimVfs.fs_mkdev(devfs, "/dev/c1", bytes_text([117, 97, 114, 116, 194, 133]), 438).reason to be "bad_target"
    expect SimVfs.fs_mkdev(devfs, "/dev/bidi", bytes_text([117, 97, 114, 116, 226, 128, 174]), 438).reason to be "bad_target"
    set long_target to ""
    set i to 0
    while i < 64
        set long_target to long_target + "a"
        set i to i + 1
    end
    expect SimVfs.fs_mkdev(devfs, "/dev/long", long_target, 438).reason to be "bad_target"
    set ok1 to SimVfs.fs_mkdev(devfs, "/dev/tty0", "tty0", 438)
    expect ok1.ok to be yes
    set ok2 to SimVfs.fs_mkdev(ok1.fs, "/dev/my-dev_1", "my-dev_1", 438)
    expect ok2.ok to be yes
    set bad_tree to ok2.fs
    set br to bad_tree.root
    set bdevdir to br.children[0]
    set bdev to bdevdir.children[0]
    set bdev.target to "a/b"
    set bkids to SimVfs.list_set(bdevdir.children, 0, bdev)
    set bdevdir.children to bkids
    set brkids to SimVfs.list_set(br.children, 0, bdevdir)
    set br.children to brkids
    set bad_tree.root to br
    expect SimVfs.fs_read_file(bad_tree, "/dev/tty0").reason to be "bad_fs"
end

test "tmpfs-vfs: paths reject C1 bidi line-separator and spoofing controls"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    expect SimVfs.normalize_path(bytes_text([47, 97, 194, 133])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 216, 156])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 142])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 174])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 129, 166])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 168])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 169])) to be ""
    expect SimVfs.fs_write_file(fs, bytes_text([47, 97, 194, 133]), "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, bytes_text([47, 97, 226, 128, 174]), "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, bytes_text([47, 97, 226, 128, 168]), "x", 420).reason to be "bad_path"
    set ok to SimVfs.fs_write_file(fs, "/ok.txt", "x", 420)
    expect ok.ok to be yes
end

test "tmpfs-vfs: non-tmpfs filesystems track cumulative storage and inode accounting"
    import SimVfs
    set ramfs to SimVfs.ramfs_new()
    set ramfs to SimVfs.fs_write_file(ramfs, "/a.bin", "hello", 420).fs
    expect ramfs.bytes_used to be 5
    expect ramfs.bytes_peak to be 5
    expect ramfs.inodes_used to be 2
    set ramfs to SimVfs.fs_write_file(ramfs, "/a.bin", "abc", 420).fs
    expect ramfs.bytes_used to be 3
    expect ramfs.bytes_peak to be 5
    expect ramfs.inodes_used to be 2
    set ramfs to SimVfs.fs_mkdir(ramfs, "/d").fs
    expect ramfs.inodes_used to be 3
    set ramfs to SimVfs.fs_unlink(ramfs, "/a.bin").fs
    expect ramfs.bytes_used to be 0
    expect ramfs.bytes_peak to be 5
    expect ramfs.inodes_used to be 2
    set bad_bytes to ramfs
    set bad_bytes_bytes to bad_bytes.bytes_used
    set bad_bytes.bytes_used to 1
    expect SimVfs.fs_lookup(bad_bytes, "/d").reason to be "bad_fs"
    set limfs to SimVfs.ramfs_new()
    set limfs to SimVfs.fs_write_file(limfs, "/a.txt", "1234", 420).fs
    set limfs.max_bytes to 4
    expect SimVfs.fs_write_file(limfs, "/b.txt", "x", 420).reason to be "no_space"
    set limfs.max_inodes to 2
    expect SimVfs.fs_write_file(limfs, "/c.txt", "", 420).reason to be "no_inodes"
    set tarfs to SimVfs.tarfs_new("a.txt:hello\nb.txt:xy")
    expect tarfs.bytes_used to be 7
    expect tarfs.inodes_used to be 3
    set vfs to SimVfs.vfs_new()
    expect vfs.bytes_used to be 0
    expect vfs.inodes_used to be 3
    set vfs to SimVfs.vfs_write_file(vfs, "/x.txt", "abc").fs
    expect vfs.bytes_used to be 3
    expect vfs.inodes_used to be 4
end

test "tmpfs-vfs: descriptor metadata is validated even when unmounted or mounted"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "abc", 420).fs
    set op to SimVfs.fs_open(fs, "/a.txt", 2)
    expect op.ok to be yes
    set base to op.fs
    set bad1 to base
    set t1 to bad1.fds
    set slots1 to t1.slots
    set ent1 to slots1[op.fd]
    set ent1.mount_path to "/mnt/forged"
    set slots1 to SimVfs.list_set(slots1, op.fd, ent1)
    set t1.slots to slots1
    set bad1.fds to t1
    expect SimVfs.fs_read_fd(bad1, op.fd, 1).reason to be "bad_fs"
    set bad2 to base
    set t2 to bad2.fds
    set slots2 to t2.slots
    set ent2 to slots2[op.fd]
    set ent2.rel_path to "/other.txt"
    set slots2 to SimVfs.list_set(slots2, op.fd, ent2)
    set t2.slots to slots2
    set bad2.fds to t2
    expect SimVfs.fs_read_fd(bad2, op.fd, 1).reason to be "bad_fs"
    set bad3 to base
    set t3 to bad3.fds
    set slots3 to t3.slots
    set ent3 to slots3[op.fd]
    set ent3.rel_path to "a/../a.txt"
    set slots3 to SimVfs.list_set(slots3, op.fd, ent3)
    set t3.slots to slots3
    set bad3.fds to t3
    expect SimVfs.fs_read_fd(bad3, op.fd, 1).reason to be "bad_fs"
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/x.txt", "xyz").fs
    set vop to SimVfs.vfs_open(vfs, "/mnt/a/x.txt", 2)
    expect vop.ok to be yes
    set vbase to vop.fs
    set mbad1 to vbase
    set mt1 to mbad1.fds
    set mslots1 to mt1.slots
    set ment1 to mslots1[vop.fd]
    set ment1.mount_path to "mnt/a"
    set mslots1 to SimVfs.list_set(mslots1, vop.fd, ment1)
    set mt1.slots to mslots1
    set mbad1.fds to mt1
    expect SimVfs.vfs_read_fd(mbad1, vop.fd, 1).reason to be "bad_fs"
    set mbad2 to vbase
    set mt2 to mbad2.fds
    set mslots2 to mt2.slots
    set ment2 to mslots2[vop.fd]
    set ment2.rel_path to "x.txt"
    set mslots2 to SimVfs.list_set(mslots2, vop.fd, ment2)
    set mt2.slots to mslots2
    set mbad2.fds to mt2
    expect SimVfs.vfs_read_fd(mbad2, vop.fd, 1).reason to be "bad_fs"
    set mbad3 to vbase
    set mt3 to mbad3.fds
    set mslots3 to mt3.slots
    set ment3 to mslots3[vop.fd]
    set ment3.rel_path to "/../x.txt"
    set mslots3 to SimVfs.list_set(mslots3, vop.fd, ment3)
    set mt3.slots to mslots3
    set mbad3.fds to mt3
    expect SimVfs.vfs_read_fd(mbad3, vop.fd, 1).reason to be "bad_fs"
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/y.txt", "other").fs
    set mbad4 to vbase
    set mt4 to mbad4.fds
    set mslots4 to mt4.slots
    set ment4 to mslots4[vop.fd]
    set ment4.path to "/mnt/a/y.txt"
    set ment4.rel_path to "/y.txt"
    set mslots4 to SimVfs.list_set(mslots4, vop.fd, ment4)
    set mt4.slots to mslots4
    set mbad4.fds to mt4
    expect SimVfs.vfs_read_fd(mbad4, vop.fd, 1).reason to be "bad_fs"
    set mbad5 to vbase
    set mt5 to mbad5.fds
    set mslots5 to mt5.slots
    set ment5 to mslots5[vop.fd]
    set ment5.path to "/mnt/a/missing.txt"
    set ment5.rel_path to "/missing.txt"
    set mslots5 to SimVfs.list_set(mslots5, vop.fd, ment5)
    set mt5.slots to mslots5
    set mbad5.fds to mt5
    expect SimVfs.vfs_read_fd(mbad5, vop.fd, 1).reason to be "bad_fs"
    set mbad6 to vbase
    set mt6 to mbad6.fds
    set mslots6 to mt6.slots
    set ment6 to mslots6[vop.fd]
    set ment6.path to "/mnt/a/other-dead.txt"
    set ment6.rel_path to "/other-dead.txt"
    set ment6.inode to SimVfs.list_set([], 0, 0)
    set mslots6 to SimVfs.list_set(mslots6, vop.fd, ment6)
    set mt6.slots to mslots6
    set mbad6.fds to mt6
    expect SimVfs.vfs_read_fd(mbad6, vop.fd, 1).reason to be "bad_fs"
end

test "tmpfs-vfs: mountpoints must exist and be directories in the host filesystem"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set bad_path_vfs to vfs
    set bm to bad_path_vfs.mounts
    set bm0 to bm[0]
    set bm0.path to "/mnt/missing"
    set bm to SimVfs.list_set(bm, 0, bm0)
    set bad_path_vfs.mounts to bm
    expect SimVfs.vfs_lookup(bad_path_vfs, "/mnt/a").reason to be "bad_fs"
    set bad_node_vfs to vfs
    set r to bad_node_vfs.root
    set kids to r.children
    set mnt to kids[1]
    set mkids to mnt.children
    set mnt_a to mkids[0]
    set mnt_a.kind to "file"
    set mkids to SimVfs.list_set(mkids, 0, mnt_a)
    set mnt.children to mkids
    set kids to SimVfs.list_set(kids, 1, mnt)
    set r.children to kids
    set bad_node_vfs.root to r
    expect SimVfs.vfs_read_file(bad_node_vfs, "/mnt/a/x").reason to be "bad_fs"
end

test "tmpfs-vfs: large sparse reads reject materialization and root directory permissions are enforced"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(2100000, 8)
    set fs to SimVfs.fs_write_file(fs, "/big.bin", "", 420).fs
    set op to SimVfs.fs_open(fs, "/big.bin", 2)
    expect op.ok to be yes
    set fs to op.fs
    set seek to SimVfs.fs_seek(fs, op.fd, 2097152)
    expect seek.ok to be yes
    set fs to seek.fs
    set wr to SimVfs.fs_write_fd(fs, op.fd, "Z")
    expect wr.ok to be yes
    set fs to wr.fs
    expect SimVfs.fs_stat(fs, "/big.bin").size to be 2097153
    set before to SimVfs.fs_read_file(fs, "/big.bin")
    expect before.ok to be no
    expect before.reason to be "too_large"
    set tail_seek to SimVfs.fs_seek(fs, op.fd, 2097152)
    set tail_fs to tail_seek.fs
    set tail to SimVfs.fs_read_fd(tail_fs, op.fd, 1)
    expect tail.ok to be yes
    expect tail.data to be "Z"
    expect SimVfs.fs_read_file(fs, nothing).reason to be "bad_path"
    set dfs to SimVfs.tmpfs_new()
    set dfs to SimVfs.fs_write_file(dfs, "/a.txt", "abc", 420).fs
    set r to dfs.root
    set r.mode to 0
    set dfs.root to r
    expect SimVfs.fs_lookup(dfs, "/").reason to be "not_searchable"
    expect SimVfs.fs_read_file(dfs, "/a.txt").reason to be "not_searchable"
    expect SimVfs.fs_list(dfs, "/").reason to be "not_readable"
    set r2 to dfs.root
    set r2.mode to 493
    set dfs.root to r2
    expect SimVfs.fs_lookup(dfs, "/").ok to be yes
    expect SimVfs.fs_read_file(dfs, "/a.txt").data to be "abc"
end

test "tmpfs-vfs: open descriptors remain valid after directory permission loss"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_mkdir(fs, "/locked").fs
    set fs to SimVfs.fs_write_file(fs, "/locked/f.txt", "abc", 420).fs
    set op to SimVfs.fs_open(fs, "/locked/f.txt", 2)
    expect op.ok to be yes
    set fs to op.fs
    set root to fs.root
    set kids to root.children
    set locked to kids[0]
    set locked.mode to 0
    set kids to SimVfs.list_set(kids, 0, locked)
    set root.children to kids
    set fs.root to root
    set wr to SimVfs.fs_write_fd(fs, op.fd, "XYZ")
    expect wr.ok to be yes
    set fs to wr.fs
    set sk to SimVfs.fs_seek(fs, op.fd, 0)
    expect sk.ok to be yes
    set fs to sk.fs
    set rd to SimVfs.fs_read_fd(fs, op.fd, 3)
    expect rd.ok to be yes
    expect rd.data to be "XYZ"
    set fs to rd.fs
    expect SimVfs.fs_read_file(fs, "/locked/f.txt").reason to be "not_searchable"
    expect SimVfs.fs_write_file(fs, "/locked/new.txt", "x", 420).reason to be "not_searchable"
    set cl to SimVfs.fs_close(fs, op.fd)
    expect cl.ok to be yes
    expect cl.fs.inodes_used to be 3
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/f.txt", "abc").fs
    set mop to SimVfs.vfs_open(vfs, "/mnt/a/f.txt", 2)
    expect mop.ok to be yes
    set vfs to mop.fs
    set mounts to vfs.mounts
    set m0 to mounts[0]
    set mfs to m0.fs
    set mr to mfs.root
    set mr.mode to 0
    set mfs.root to mr
    set m0.fs to mfs
    set mounts to SimVfs.list_set(mounts, 0, m0)
    set vfs.mounts to mounts
    set mwr to SimVfs.vfs_write_fd(vfs, mop.fd, "Q")
    expect mwr.ok to be yes
    set vfs to mwr.fs
    set msk to SimVfs.vfs_seek(vfs, mop.fd, 0)
    expect msk.ok to be yes
    set vfs to msk.fs
    set mrd to SimVfs.vfs_read_fd(vfs, mop.fd, 3)
    expect mrd.ok to be yes
    expect mrd.data to be "Qbc"
    set vfs to mrd.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/f.txt").reason to be "not_searchable"
    set mcl to SimVfs.vfs_close(vfs, mop.fd)
    expect mcl.ok to be yes
end

test "tmpfs-vfs: mount replacement skips colliding preserved submounts deterministically"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a/sub").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/sub/old.txt", "old").fs
    set tmp to SimVfs.vfs_new()
    set tmp to SimVfs.tmpfs_mount(tmp, "/mnt/x").fs
    set tmp to SimVfs.tmpfs_mount(tmp, "/mnt/x/sub").fs
    set tmp to SimVfs.vfs_write_file(tmp, "/mnt/x/sub/new.txt", "new").fs
    set tmp to SimVfs.vfs_write_file(tmp, "/mnt/x/keep.txt", "keep").fs
    set replacement to SimVfs.resolve_mount(tmp, "/mnt/x").fs
    set rem to SimVfs.vfs_mount(vfs, "/mnt/a", replacement)
    expect rem.ok to be yes
    set vfs to rem.fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/keep.txt").data to be "keep"
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/sub/new.txt").data to be "new"
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/sub/old.txt").ok to be no
    set cur to SimVfs.resolve_mount(vfs, "/mnt/a").fs
    expect length(cur.mounts) to be 1
    expect cur.mounts[0].path to be "/sub"
end

test "tmpfs-vfs: mountpoints enforce writability for existing directories"
    import SimVfs
    set host to SimVfs.tmpfs_new()
    set host to SimVfs.fs_mkdir(host, "/locked").fs
    set host to SimVfs.fs_write_file(host, "/locked/file.txt", "hi", 420).fs
    set hr to host.root
    set hkids to hr.children
    set hlocked to hkids[0]
    set hlocked.mode to 365
    set hkids to SimVfs.list_set(hkids, 0, hlocked)
    set hr.children to hkids
    set host.root to hr
    set vfs to SimVfs.vfs_new()
    set hm to SimVfs.vfs_mount(vfs, "/mnt/host", host)
    expect hm.ok to be yes
    set vfs to hm.fs
    set deny to SimVfs.tmpfs_mount(vfs, "/mnt/host/locked")
    expect deny.ok to be no
    expect deny.reason to be "not_writable"
    set deny2 to SimVfs.tmpfs_mount(vfs, "/mnt/host/locked/sub")
    expect deny2.ok to be no
    expect deny2.reason to be "not_writable"
    expect SimVfs.vfs_read_file(deny.fs, "/mnt/host/locked/file.txt").data to be "hi"
    expect SimVfs.vfs_lookup(deny2.fs, "/mnt/host/locked/sub").ok to be no
end


test "tmpfs-vfs: Unicode format zero-width tag controls and NFC NFD spoofing are rejected"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    expect SimVfs.normalize_path(bytes_text([47, 97, 194, 173])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 139])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 140])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 141])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 142])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 143])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 225, 160, 142])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 129, 160])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 129, 165])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 187, 191])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 191, 185])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 243, 160, 128, 129])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 243, 160, 129, 191])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 243, 160, 132, 128])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 204, 129])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 225, 170, 176])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 225, 183, 128])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 131, 144])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 184, 160])) to be ""
    expect SimVfs.fs_write_file(fs, bytes_text([47, 97, 226, 128, 139]), "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, bytes_text([47, 97, 239, 187, 191]), "x", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, bytes_text([47, 97, 194, 173]), "x", 420).reason to be "bad_path"
    set nfc to bytes_text([47, 99, 97, 102, 195, 169])
    set nfd to bytes_text([47, 99, 97, 102, 101, 204, 129])
    set nfc_wr to SimVfs.fs_write_file(fs, nfc, "ok", 420)
    expect nfc_wr.ok to be yes
    set fs to nfc_wr.fs
    expect SimVfs.fs_read_file(fs, nfc).data to be "ok"
    expect SimVfs.fs_write_file(fs, nfd, "spoof", 420).reason to be "bad_path"
    expect SimVfs.fs_lookup(fs, nfd).reason to be "bad_path"
    set listed to SimVfs.fs_list(fs, "/")
    expect listed.ok to be yes
    expect length(listed.entries) to be 1
    expect length(bytes_from_text(listed.entries[0])) to be 5
end

test "tmpfs-vfs: mount updates fail explicitly and preserve the original VFS"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    set missing to SimVfs.vfs_update_mount_fs(vfs, "/mnt/missing", SimVfs.tmpfs_new())
    expect missing.ok to be no
    expect missing.reason to be "not_found"
    expect SimVfs.vfs_lookup(missing.fs, "/mnt/a").ok to be yes
    set bad_new to SimVfs.vfs_update_mount_fs(vfs, "/mnt/a", nothing)
    expect bad_new.ok to be no
    expect bad_new.reason to be "bad_fs"
    set bad_path to SimVfs.vfs_update_mount_fs(vfs, "/mnt/a/../b", SimVfs.tmpfs_new())
    expect bad_path.ok to be no
    expect bad_path.reason to be "bad_path"
    set broken to SimVfs.tmpfs_new()
    set broken.max_bytes to 0
    set bad_fs to SimVfs.vfs_update_mount_fs(vfs, "/mnt/a", broken)
    expect bad_fs.ok to be no
    expect bad_fs.reason to be "bad_fs"
    set replacement to SimVfs.tmpfs_new()
    set replacement to SimVfs.fs_write_file(replacement, "/r.txt", "r", 420).fs
    set ok_upd to SimVfs.vfs_update_mount_fs(vfs, "/mnt/a", replacement)
    expect ok_upd.ok to be yes
    expect SimVfs.vfs_read_file(ok_upd.fs, "/mnt/a/r.txt").data to be "r"
end

test "tmpfs-vfs: extent fragmentation and inode limits enforce tightened bounds"
    import SimVfs
    expect SimVfs.tmpfs_new_with(1073741824, 1025) is nothing to be yes
    set max_limit to SimVfs.tmpfs_new_with(1073741824, 1024)
    expect max_limit.max_inodes to be 1024
    set e256 to SimVfs.tmpfs_new_with(1073741824, 8)
    set e256 to SimVfs.fs_write_file(e256, "/e", "a", 420).fs
    set er to e256.root
    set ek to er.children
    set ei to ek[0]
    set eblocks to []
    set ecount to 0
    while ecount < 256
        set eblocks to push(eblocks, {start: ecount * 2, data: "a"})
        set ecount to ecount + 1
    end
    set ei.blocks to eblocks
    set ei.size to 512
    set ek to SimVfs.list_set(ek, 0, ei)
    set er.children to ek
    set e256.root to er
    set e256.bytes_used to 512
    set e256.bytes_peak to 512
    expect SimVfs.fs_lookup(e256, "/e").ok to be yes
    set e257 to SimVfs.tmpfs_new_with(1073741824, 8)
    set e257 to SimVfs.fs_write_file(e257, "/e", "a", 420).fs
    set e2r to e257.root
    set e2k to e2r.children
    set e2i to e2k[0]
    set e2blocks to []
    set e2count to 0
    while e2count < 257
        set e2blocks to push(e2blocks, {start: e2count * 2, data: "a"})
        set e2count to e2count + 1
    end
    set e2i.blocks to e2blocks
    set e2i.size to 513
    set e2k to SimVfs.list_set(e2k, 0, e2i)
    set e2r.children to e2k
    set e257.root to e2r
    set e257.bytes_used to 513
    set e257.bytes_peak to 513
    expect SimVfs.fs_lookup(e257, "/e").reason to be "bad_fs"
end

test "tmpfs-vfs: Unicode policy rejects controls and canonical equivalents while allowing scripts symbols emoji and backslash"
    import SimVfs
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 184, 143])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 184, 128])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 184, 160])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 184, 175])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 184, 191])) to be bytes_text([47, 97, 239, 184, 191])
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 142])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 128, 174])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 129, 166])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 129, 169])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 97, 208, 176])) to be bytes_text([47, 97, 208, 176])
    expect SimVfs.normalize_path(bytes_text([47, 97, 207, 191])) to be bytes_text([47, 97, 207, 191])
    expect SimVfs.normalize_path(bytes_text([47, 97, 239, 189, 129])) to be bytes_text([47, 97, 239, 189, 129])
    expect SimVfs.normalize_path(bytes_text([47, 97, 226, 132, 170])) to be bytes_text([47, 97, 226, 132, 170])
    expect SimVfs.normalize_path(bytes_text([47, 97, 240, 157, 144, 128])) to be bytes_text([47, 97, 240, 157, 144, 128])
    expect SimVfs.normalize_path(bytes_text([47, 97, 196, 177])) to be bytes_text([47, 97, 196, 177])
    expect SimVfs.normalize_path(bytes_text([47, 99, 97, 102, 101, 204, 129])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 65, 204, 138])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 225, 132, 128, 225, 133, 161])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 234, 165, 160])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 237, 158, 176])) to be ""
    expect SimVfs.normalize_path(bytes_text([47, 234, 176, 128])) to be bytes_text([47, 234, 176, 128])
    expect SimVfs.normalize_path(bytes_text([47, 207, 177])) to be bytes_text([47, 207, 177])
    expect SimVfs.normalize_path(bytes_text([47, 208, 176])) to be bytes_text([47, 208, 176])
    expect SimVfs.normalize_path(bytes_text([47, 216, 168])) to be bytes_text([47, 216, 168])
    expect SimVfs.normalize_path(bytes_text([47, 224, 164, 149])) to be bytes_text([47, 224, 164, 149])
    expect SimVfs.normalize_path(bytes_text([47, 226, 130, 172])) to be bytes_text([47, 226, 130, 172])
    expect SimVfs.normalize_path(bytes_text([47, 240, 159, 152, 128])) to be bytes_text([47, 240, 159, 152, 128])
    expect SimVfs.normalize_path(bytes_text([47, 97, 92, 98])) to be bytes_text([47, 97, 92, 98])
    expect SimVfs.normalize_path(bytes_text([47, 99, 97, 102, 195, 169])) to be bytes_text([47, 99, 97, 102, 195, 169])
    expect SimVfs.normalize_path(bytes_text([47, 195, 133])) to be bytes_text([47, 195, 133])
    expect SimVfs.normalize_path(bytes_text([47, 228, 184, 173])) to be bytes_text([47, 228, 184, 173])
    expect SimVfs.normalize_path(bytes_text([47, 234, 176, 128])) to be bytes_text([47, 234, 176, 128])
    set fs to SimVfs.tmpfs_new()
    set wr1 to SimVfs.fs_write_file(fs, bytes_text([47, 228, 184, 173]), "z", 420)
    expect wr1.ok to be yes
    set fs to wr1.fs
    expect SimVfs.fs_read_file(fs, bytes_text([47, 228, 184, 173])).data to be "z"
    expect SimVfs.fs_write_file(fs, bytes_text([47, 99, 97, 102, 101, 204, 129]), "spoof", 420).reason to be "bad_path"
    expect SimVfs.fs_write_file(fs, bytes_text([47, 97, 239, 184, 143]), "spoof", 420).reason to be "bad_path"
    set cyr to SimVfs.fs_write_file(fs, bytes_text([47, 208, 176]), "cyr", 420)
    expect cyr.ok to be yes
    set fs to cyr.fs
    expect SimVfs.fs_read_file(fs, bytes_text([47, 208, 176])).data to be "cyr"
    set greek to SimVfs.fs_write_file(fs, bytes_text([47, 207, 177]), "grk", 420)
    expect greek.ok to be yes
    set fs to greek.fs
    set arabic to SimVfs.fs_write_file(fs, bytes_text([47, 216, 168]), "arb", 420)
    expect arabic.ok to be yes
    set fs to arabic.fs
    set indic to SimVfs.fs_write_file(fs, bytes_text([47, 224, 164, 149]), "dev", 420)
    expect indic.ok to be yes
    set fs to indic.fs
    set sym to SimVfs.fs_write_file(fs, bytes_text([47, 226, 130, 172]), "eur", 420)
    expect sym.ok to be yes
    set fs to sym.fs
    set emoji to SimVfs.fs_write_file(fs, bytes_text([47, 240, 159, 152, 128]), "joy", 420)
    expect emoji.ok to be yes
    set fs to emoji.fs
    set bslash to SimVfs.fs_write_file(fs, bytes_text([47, 97, 92, 98]), "bs", 420)
    expect bslash.ok to be yes
    set fs to bslash.fs
    expect SimVfs.fs_read_file(fs, bytes_text([47, 97, 92, 98])).data to be "bs"
    expect SimVfs.fs_valid(fs) to be yes
end

test "tmpfs-vfs: deep and malformed clone inputs fail softly without dereferencing nothing"
    import SimVfs
    expect SimVfs.inode_clone(nothing) is nothing to be yes
    expect SimVfs.inode_clone({children: [], blocks: []}) is nothing to be no
    expect SimVfs.inode_clone({children: "bad", blocks: []}) is nothing to be yes
    expect SimVfs.inode_clone({children: [], blocks: "bad"}) is nothing to be yes
    expect SimVfs.mount_clone_depth(nothing, 0) is nothing to be yes
    expect SimVfs.mount_clone_depth({path: "/m", fs: SimVfs.tmpfs_new()}, 99) is nothing to be yes
    expect SimVfs.fs_clone(nothing) is nothing to be yes
    set leaf to {id: 33, kind: "dir", name: "d33", mode: 493, size: 0, data: "", blocks: [], children: [], target: "", dev_expose: no}
    set chain to leaf
    set depth_i to 33
    while depth_i > 0
        set chain_parent to {id: depth_i, kind: "dir", name: "d", mode: 493, size: 0, data: "", blocks: [], children: [chain], target: "", dev_expose: no}
        set chain to chain_parent
        set depth_i to depth_i - 1
    end
    expect SimVfs.inode_clone(chain) is nothing to be yes
    set shallow to {id: 1, kind: "dir", name: "/", mode: 493, size: 0, data: "", blocks: [], children: [], target: "", dev_expose: no}
    expect SimVfs.inode_clone(shallow) is nothing to be no
    set bad_children to SimVfs.tmpfs_new()
    set bcr to bad_children.root
    set bcr.children to "bad"
    set bad_children.root to bcr
    expect SimVfs.fs_clone(bad_children) is nothing to be yes
    expect SimVfs.fs_lookup(bad_children, "/").reason to be "bad_fs"
    set bad_blocks to SimVfs.tmpfs_new()
    set bbw to SimVfs.fs_write_file(bad_blocks, "/a", "x", 420)
    set bad_blocks to bbw.fs
    set bbr to bad_blocks.root
    set bbk to bbr.children
    set bbi to bbk[0]
    set bbi.blocks to [7]
    set bbk to SimVfs.list_set(bbk, 0, bbi)
    set bbr.children to bbk
    set bad_blocks.root to bbr
    expect SimVfs.fs_clone(bad_blocks) is nothing to be yes
    expect SimVfs.fs_read_file(bad_blocks, "/a").reason to be "bad_fs"
    set bad_fds to SimVfs.tmpfs_new()
    set bfd to bad_fds.fds
    set bfd.slots to "bad"
    set bad_fds.fds to bfd
    expect SimVfs.fs_clone(bad_fds) is nothing to be yes
    expect SimVfs.fs_open(bad_fds, "/a", 0).reason to be "bad_fs"
    set bad_slot to SimVfs.tmpfs_new()
    set bst to bad_slot.fds
    set bss to bst.slots
    set bss to SimVfs.list_set(bss, 0, 7)
    set bst.slots to bss
    set bad_slot.fds to bst
    expect SimVfs.fs_clone(bad_slot) is nothing to be yes
    set deep_fs to SimVfs.tmpfs_new()
    set mount_i to 0
    while mount_i < 9
        set parent_fs to SimVfs.tmpfs_new()
        set parent_fs.mounts to [{path: "/mnt/m", fs: deep_fs}]
        set deep_fs to parent_fs
        set mount_i to mount_i + 1
    end
    expect SimVfs.fs_clone(deep_fs) is nothing to be yes
    set deep_mount to {path: "/mnt/m", fs: deep_fs}
    expect SimVfs.mount_clone_depth(deep_mount, 0) is nothing to be yes
    expect SimVfs.mount_clone_depth({path: 7, fs: SimVfs.tmpfs_new()}, 0) is nothing to be yes
    expect SimVfs.fd_table_clone({limit: 1, slots: "bad", open_count: 0}) is nothing to be yes
    expect SimVfs.fd_update_entry({limit: 1, slots: "bad", open_count: 0}, 0, nothing) is nothing to be yes
    expect SimVfs.fd_update_inode_group({limit: 1, slots: "bad", open_count: 0}, 1, 1, shallow) is nothing to be yes
    expect SimVfs.fd_entry_make(0, "/x", 0, 0, {children: "bad", blocks: []}, 1, "", no, "/x") is nothing to be yes
    expect SimVfs.fd_entry_make(0, "/x", 0, 0, nothing, 1, "", no, "/x") is nothing to be no
end

test "tmpfs-vfs: byte helpers validate types whole numbers and materialization bounds"
    import SimVfs
    expect length(SimVfs.byte_slice(nothing, 0, 1)) to be 0
    expect length(SimVfs.byte_slice("abc", 0, 1)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], nothing, 1)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 0, nothing)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 1.5, 1)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 0, 1.5)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], -1, 1)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 0, -1)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 0, 0)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 0, 9007199254740992)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 9007199254740992, 1)) to be 0
    expect length(SimVfs.byte_slice([1, 2, 3], 5, 1)) to be 0
    expect length(SimVfs.byte_slice([1, 300], 0, 2)) to be 0
    expect length(SimVfs.byte_slice([1, "x"], 0, 2)) to be 0
    set bs to SimVfs.byte_slice([1, 2, 3, 4], 1, 2)
    expect length(bs) to be 2
    expect bs[0] to be 2
    expect bs[1] to be 3
    expect length(SimVfs.byte_slice([1, 2, 3], 0, 1048577)) to be 3
    expect length(SimVfs.zero_bytes(nothing)) to be 0
    expect length(SimVfs.zero_bytes(1.5)) to be 0
    expect length(SimVfs.zero_bytes(-1)) to be 0
    expect length(SimVfs.zero_bytes(9007199254740992)) to be 0
    expect length(SimVfs.zero_bytes(1048577)) to be 0
    set zb to SimVfs.zero_bytes(4)
    expect length(zb) to be 4
    expect zb[0] to be 0
    expect zb[3] to be 0
    expect length(SimVfs.bytes_splice(nothing, 0, [1])) to be 0
    expect length(SimVfs.bytes_splice([1], 0, nothing)) to be 0
    expect length(SimVfs.bytes_splice([1], nothing, [2])) to be 0
    expect length(SimVfs.bytes_splice([1], 1.5, [2])) to be 0
    expect length(SimVfs.bytes_splice([1], -1, [2])) to be 0
    expect length(SimVfs.bytes_splice([1], 1048577, [2])) to be 0
    expect length(SimVfs.bytes_splice([1, 300], 0, [2])) to be 0
    expect length(SimVfs.bytes_splice([1], 0, [256])) to be 0
    expect length(SimVfs.bytes_splice([1, 2], 3, [9])) to be 4
    expect length(SimVfs.bytes_splice([1, 2], 1048576, [9])) to be 0
    set sp to SimVfs.bytes_splice([1, 2], 4, [9])
    expect length(sp) to be 5
    expect sp[0] to be 1
    expect sp[1] to be 2
    expect sp[2] to be 0
    expect sp[3] to be 0
    expect sp[4] to be 9
end

test "tmpfs-vfs: kernel and sim tmpfs limits remain unified"
    import SimVfs
    set header_path to "fs/tmpfs.h"
    if not files_exists(header_path) then
        set header_path to "../fs/tmpfs.h"
    end
    set header to files_read(header_path)
    set lines to split(header, "\n")
    set h_default_bytes to 0
    set h_default_inodes to 0
    set h_max_bytes to 0
    set h_max_inodes to 0
    set h_max_io to 0
    set h_val_blocks to 0
    set h_val_depth to 0
    set h_val_radix to 0
    for each line in lines
        if starts_with(line, "#define TMPFS_DEFAULT_MAX_BYTES ") then
            set expr to replace(line, "#define TMPFS_DEFAULT_MAX_BYTES ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_default_bytes to value
        end
        if starts_with(line, "#define TMPFS_DEFAULT_MAX_INODES ") then
            set expr to replace(line, "#define TMPFS_DEFAULT_MAX_INODES ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_default_inodes to value
        end
        if starts_with(line, "#define TMPFS_MAX_BYTES_LIMIT ") then
            set expr to replace(line, "#define TMPFS_MAX_BYTES_LIMIT ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_max_bytes to value
        end
        if starts_with(line, "#define TMPFS_MAX_INODES_LIMIT ") then
            set expr to replace(line, "#define TMPFS_MAX_INODES_LIMIT ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_max_inodes to value
        end
        if starts_with(line, "#define TMPFS_MAX_IO_BYTES ") then
            set expr to replace(line, "#define TMPFS_MAX_IO_BYTES ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_max_io to value
        end
        if starts_with(line, "#define TMPFS_VALIDATE_MAX_BLOCKS ") then
            set expr to replace(line, "#define TMPFS_VALIDATE_MAX_BLOCKS ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_val_blocks to value
        end
        if starts_with(line, "#define TMPFS_VALIDATE_MAX_DEPTH ") then
            set expr to replace(line, "#define TMPFS_VALIDATE_MAX_DEPTH ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_val_depth to value
        end
        if starts_with(line, "#define TMPFS_VALIDATE_MAX_RADIX ") then
            set expr to replace(line, "#define TMPFS_VALIDATE_MAX_RADIX ", "")
            set expr to replace(expr, "(", "")
            set expr to replace(expr, ")", "")
            set expr to replace(expr, "u", "")
            set expr to replace(expr, "U", "")
            set expr to replace(expr, "L", "")
            set expr to replace(expr, " ", "")
            set value to 1
            for each factor in split(expr, "*")
                set value to value * decimal_to_number(decimal_from_text(factor))
            end
            set h_val_radix to value
        end
    end
    expect h_default_bytes to be SimVfs.tmpfs_default_max_bytes()
    expect h_default_inodes to be SimVfs.tmpfs_default_max_inodes()
    expect h_max_bytes to be SimVfs.tmpfs_max_bytes_limit()
    expect h_max_inodes to be SimVfs.tmpfs_max_inodes_limit()
    expect h_max_io to be SimVfs.tmpfs_max_io_bytes()
    expect h_val_blocks to be SimVfs.tmpfs_validate_max_blocks()
    expect h_val_depth to be SimVfs.tmpfs_validate_max_depth()
    expect h_val_radix to be SimVfs.tmpfs_validate_max_radix()
    expect SimVfs.tmpfs_default_max_bytes() to be 1048576
    expect SimVfs.tmpfs_default_max_inodes() to be 256
    expect SimVfs.tmpfs_max_bytes_limit() to be 1073741824
    expect SimVfs.tmpfs_max_inodes_limit() to be 1024
    expect SimVfs.tmpfs_max_io_bytes() to be 65536
    expect SimVfs.tmpfs_validate_max_blocks() to be 263168
    expect SimVfs.tmpfs_validate_max_depth() to be 128
    expect SimVfs.tmpfs_validate_max_radix() to be 525312
    expect SimVfs.tmpfs_max_copy_fs() to be 128
    set fs to SimVfs.tmpfs_new()
    expect fs.max_bytes to be h_default_bytes
    expect fs.max_inodes to be h_default_inodes
    expect SimVfs.tmpfs_new_with(0, 0) is nothing to be yes
    set maxed to SimVfs.tmpfs_new_with(h_max_bytes, h_max_inodes)
    expect maxed.max_bytes to be SimVfs.tmpfs_max_bytes_limit()
    expect maxed.max_inodes to be SimVfs.tmpfs_max_inodes_limit()
    expect SimVfs.tmpfs_new_with(1073741825, 1025) is nothing to be yes
    expect SimVfs.tmpfs_new_with(1073741825, 1024) is nothing to be yes
    expect SimVfs.tmpfs_new_with(1073741824, 1025) is nothing to be yes
end

test "tmpfs-vfs: single-user owner policy distinguishes owner group and other permission bits"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_write_file(fs, "/owner.txt", "mine", 384).fs
    expect SimVfs.fs_read_file(fs, "/owner.txt").ok to be yes
    expect SimVfs.fs_read_file(fs, "/owner.txt").data to be "mine"
    set ow to SimVfs.fs_open(fs, "/owner.txt", 2)
    expect ow.ok to be yes
    set fs to ow.fs
    set owr to SimVfs.fs_write_fd(fs, ow.fd, "X")
    expect owr.ok to be yes
    set fs to SimVfs.fs_close(owr.fs, ow.fd).fs
    expect SimVfs.fs_read_file(fs, "/owner.txt").data to be "Xine"
    set fs to SimVfs.fs_write_file(fs, "/owner.txt", "ok", 420).fs
    expect SimVfs.fs_stat(fs, "/owner.txt").mode to be 384
    expect SimVfs.fs_read_file(fs, "/owner.txt").data to be "ok"
    set fs to SimVfs.fs_write_file(fs, "/group_r.txt", "grp", 32).fs
    expect SimVfs.fs_read_file(fs, "/group_r.txt").reason to be "not_readable"
    expect SimVfs.fs_open(fs, "/group_r.txt", 0).reason to be "not_readable"
    expect SimVfs.fs_write_file(fs, "/group_r.txt", "no", 420).reason to be "not_writable"
    set fs to SimVfs.fs_write_file(fs, "/other_r.txt", "oth", 4).fs
    expect SimVfs.fs_read_file(fs, "/other_r.txt").reason to be "not_readable"
    expect SimVfs.fs_open(fs, "/other_r.txt", 0).reason to be "not_readable"
    set fs to SimVfs.fs_write_file(fs, "/group_w.txt", "g", 16).fs
    expect SimVfs.fs_read_file(fs, "/group_w.txt").reason to be "not_readable"
    expect SimVfs.fs_write_file(fs, "/group_w.txt", "x", 420).reason to be "not_writable"
    set fs to SimVfs.fs_write_file(fs, "/other_w.txt", "o", 2).fs
    expect SimVfs.fs_read_file(fs, "/other_w.txt").reason to be "not_readable"
    expect SimVfs.fs_write_file(fs, "/other_w.txt", "x", 420).reason to be "not_writable"
    set fs to SimVfs.fs_write_file(fs, "/owner_rw.txt", "rw", 384).fs
    set rwopen to SimVfs.fs_open(fs, "/owner_rw.txt", 2)
    set fs to rwopen.fs
    set fs to SimVfs.fs_close(fs, rwopen.fd).fs
    set fs to SimVfs.fs_mkdir(fs, "/groupdir").fs
    set fs to SimVfs.fs_write_file(fs, "/groupdir/inside", "i", 384).fs
    set gr to fs.root
    set gk to gr.children
    set gi to 0
    set gout to []
    while gi < length(gk)
        set gc to gk[gi]
        if gc.name is "groupdir" then
            set gc.mode to 8
        end
        set gout to push(gout, gc)
        set gi to gi + 1
    end
    set gr.children to gout
    set fs.root to gr
    expect SimVfs.fs_lookup(fs, "/groupdir/inside").reason to be "not_searchable"
    expect SimVfs.fs_list(fs, "/groupdir").reason to be "not_readable"
    expect SimVfs.fs_read_file(fs, "/groupdir/inside").reason to be "not_searchable"
    expect SimVfs.fs_write_file(fs, "/groupdir/new", "x", 420).reason to be "not_searchable"
    set gr2 to fs.root
    set gk2 to gr2.children
    set gi2 to 0
    set gout2 to []
    while gi2 < length(gk2)
        set gc2 to gk2[gi2]
        if gc2.name is "groupdir" then
            set gc2.mode to 448
        end
        set gout2 to push(gout2, gc2)
        set gi2 to gi2 + 1
    end
    set gr2.children to gout2
    set fs.root to gr2
    expect SimVfs.fs_lookup(fs, "/groupdir/inside").ok to be yes
    expect SimVfs.fs_list(fs, "/groupdir").ok to be yes
    expect SimVfs.fs_read_file(fs, "/groupdir/inside").data to be "i"
end

test "tmpfs-vfs: clone amplification cycles oversized lists and failed ops preserve accounting"
    import SimVfs
    set shallow to {id: 1, kind: "dir", name: "/", mode: 493, size: 0, data: "", blocks: [], children: [], target: "", dev_expose: no}
    set cycle to shallow
    set cyc_i to 0
    while cyc_i < 40
        set cycle_parent to {id: cyc_i + 2, kind: "dir", name: "c", mode: 493, size: 0, data: "", blocks: [], children: [cycle], target: "", dev_expose: no}
        set cycle to cycle_parent
        set cyc_i to cyc_i + 1
    end
    expect SimVfs.inode_clone(cycle) is nothing to be yes
    set dup to shallow
    set dup_i to 0
    while dup_i < 12
        set dup_parent to {id: dup_i + 2, kind: "dir", name: "d", mode: 493, size: 0, data: "", blocks: [], children: [dup, dup], target: "", dev_expose: no}
        set dup to dup_parent
        set dup_i to dup_i + 1
    end
    expect SimVfs.inode_clone(dup) is nothing to be yes
    set big_blocks to []
    set bb_i to 0
    while bb_i < 257
        set big_blocks to push(big_blocks, {start: bb_i, data: "a"})
        set bb_i to bb_i + 1
    end
    set bad_block_inode to {id: 3, kind: "file", name: "f", mode: 420, size: 257, data: "", blocks: big_blocks, children: [], target: "", dev_expose: no}
    expect SimVfs.inode_clone(bad_block_inode) is nothing to be yes
    set big_children to []
    set bc_i to 0
    while bc_i < 1025
        set big_children to push(big_children, shallow)
        set bc_i to bc_i + 1
    end
    set bad_child_inode to {id: 4, kind: "dir", name: "d", mode: 493, size: 0, data: "", blocks: [], children: big_children, target: "", dev_expose: no}
    expect SimVfs.inode_clone(bad_child_inode) is nothing to be yes
    set fs to SimVfs.tmpfs_new_with(64, 8)
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "abc", 420).fs
    set base_bytes to fs.bytes_used
    set base_inodes to fs.inodes_used
    set base_peak to fs.bytes_peak
    set base_next to fs.next_inode
    set bad_root to fs.root
    set bad_kids to bad_root.children
    set bad_id to bad_root.id + 100
    set cyc_node to {id: bad_id, kind: "dir", name: "cyc", mode: 493, size: 0, data: "", blocks: [7], children: [], target: "", dev_expose: no}
    set cyc_kids to cyc_node.children
    set cyc_kids to push(cyc_kids, cyc_node)
    set cyc_node.children to cyc_kids
    set bad_kids to push(bad_kids, cyc_node)
    set bad_root.children to bad_kids
    set bad_fs to fs
    set bad_fs.root to bad_root
    expect SimVfs.fs_write_file(bad_fs, "/b.txt", "x", 420).reason to be "bad_fs"
    expect SimVfs.fs_mkdir(bad_fs, "/d").reason to be "bad_fs"
    expect SimVfs.fs_unlink(bad_fs, "/a.txt").reason to be "bad_fs"
    expect SimVfs.fs_open(bad_fs, "/a.txt", 0).reason to be "bad_fs"
    expect SimVfs.tmpfs_usage(bad_fs).reason to be "bad_fs"
    set bad_clone to SimVfs.fs_clone(bad_fs)
    expect bad_clone is nothing to be yes
    set bad_kids2 to fs.root.children
    set big_kids to []
    set bk_i to 0
    while bk_i < 1025
        set big_kids to push(big_kids, shallow)
        set bk_i to bk_i + 1
    end
    set huge_root to fs.root
    set huge_root.children to big_kids
    set huge_fs to fs
    set huge_fs.root to huge_root
    expect SimVfs.fs_write_file(huge_fs, "/b.txt", "x", 420).reason to be "bad_fs"
    expect SimVfs.fs_mkdir(huge_fs, "/d").reason to be "bad_fs"
    expect SimVfs.tmpfs_usage(huge_fs).reason to be "bad_fs"
    set qfs to SimVfs.tmpfs_new_with(4, 2)
    set qfs to SimVfs.fs_write_file(qfs, "/a.txt", "abc", 420).fs
    set qres to SimVfs.fs_write_file(qfs, "/a.txt", "toolong", 420)
    expect qres.ok to be no
    expect qres.reason to be "no_space"
    expect qres.fs.bytes_used to be 3
    expect qres.fs.bytes_peak to be 3
    expect qres.fs.inodes_used to be 2
    expect qres.fs.next_inode to be 3
    expect SimVfs.fs_read_file(qres.fs, "/a.txt").data to be "abc"
    set ires to SimVfs.fs_mkdir(qfs, "/newdir")
    expect ires.ok to be no
    expect ires.reason to be "no_inodes"
    expect ires.fs.bytes_used to be 3
    expect ires.fs.bytes_peak to be 3
    expect ires.fs.inodes_used to be 2
    expect ires.fs.next_inode to be 3
    expect SimVfs.fs_lookup(ires.fs, "/newdir").ok to be no
    expect fs.bytes_used to be base_bytes
    expect fs.inodes_used to be base_inodes
    expect fs.bytes_peak to be base_peak
    expect fs.next_inode to be base_next
end

test "tmpfs-vfs: detached fd writes enforce extent count without poisoning accounting"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(1073741824, 8)
    set fs to SimVfs.fs_write_file(fs, "/e", "a", 420).fs
    set er to fs.root
    set ek to er.children
    set ei to ek[0]
    set eblocks to []
    set ecount to 0
    while ecount < 256
        set eblocks to push(eblocks, {start: ecount * 3, data: "aa"})
        set ecount to ecount + 1
    end
    set ei.blocks to eblocks
    set ei.size to 768
    set ek to SimVfs.list_set(ek, 0, ei)
    set er.children to ek
    set fs.root to er
    set fs.bytes_used to 768
    set fs.bytes_peak to 768
    expect SimVfs.fs_valid(fs) to be yes
    set op to SimVfs.fs_open(fs, "/e", 2)
    expect op.ok to be yes
    set fs to op.fs
    set sk1 to SimVfs.fs_seek(fs, op.fd, 1)
    set fs to sk1.fs
    set linked_wr to SimVfs.fs_write_fd(fs, op.fd, "b")
    expect linked_wr.ok to be no
    expect linked_wr.reason to be "too_many_extents"
    expect SimVfs.fs_valid(linked_wr.fs) to be yes
    expect linked_wr.fs.bytes_used to be 768
    set fs to SimVfs.fs_unlink(linked_wr.fs, "/e").fs
    expect SimVfs.fs_valid(fs) to be yes
    expect fs.bytes_used to be 768
    expect fs.inodes_used to be 2
    set sk2 to SimVfs.fs_seek(fs, op.fd, 1)
    set fs to sk2.fs
    set detached_wr to SimVfs.fs_write_fd(fs, op.fd, "b")
    expect detached_wr.ok to be no
    expect detached_wr.reason to be "too_many_extents"
    expect SimVfs.fs_valid(detached_wr.fs) to be yes
    expect detached_wr.fs.bytes_used to be 768
    expect detached_wr.fs.inodes_used to be 2
    set sk3 to SimVfs.fs_seek(detached_wr.fs, op.fd, 0)
    set rd to SimVfs.fs_read_fd(sk3.fs, op.fd, 2)
    expect rd.ok to be yes
    expect rd.data to be "aa"
    set cl to SimVfs.fs_close(rd.fs, op.fd)
    expect cl.ok to be yes
    expect SimVfs.fs_valid(cl.fs) to be yes
    expect cl.fs.bytes_used to be 0
    expect cl.fs.inodes_used to be 1
end

test "tmpfs-vfs: oversized extent splits and slices fail within bounded materialization"
    import SimVfs
    set big to "a"
    set big_i to 0
    while big_i < 21
        set big to big + big
        set big_i to big_i + 1
    end
    set big to big + "a"
    expect length(bytes_from_text(big)) to be 2097153
    set fs to SimVfs.tmpfs_new_with(1073741824, 8)
    set wrfile to SimVfs.fs_write_file(fs, "/big.bin", big, 420)
    expect wrfile.ok to be no
    expect wrfile.reason to be "too_large"
    expect wrfile.fs.bytes_used to be 0
    expect wrfile.fs.inodes_used to be 1
    expect wrfile.fs.next_inode to be 2
    expect SimVfs.fs_valid(wrfile.fs) to be yes
    set fs to SimVfs.fs_write_file(fs, "/small.bin", "abc", 420).fs
    set badr to fs.root
    set badk to badr.children
    set badi to badk[0]
    set badi.blocks to [{start: 0, data: big}]
    set badi.size to 2097153
    set badk to SimVfs.list_set(badk, 0, badi)
    set badr.children to badk
    set fs.root to badr
    set fs.bytes_used to 2097153
    set fs.bytes_peak to 2097153
    expect SimVfs.fs_valid(fs) to be no
    expect SimVfs.fs_read_file(fs, "/small.bin").reason to be "bad_fs"
    expect SimVfs.fs_open(fs, "/small.bin", 0).reason to be "bad_fs"
    set direct to SimVfs.blocks_write([{start: 0, data: big}], 10, bytes_from_text("x"))
    expect direct is nothing to be yes
    expect SimVfs.str_slice(big, 0, 1) to be ""
    expect SimVfs.starts_with(big, "a") to be no
    set huge_path to "/" + big
    expect SimVfs.normalize_path(huge_path) to be ""
    expect length(SimVfs.path_parts(huge_path)) to be 0
    expect SimVfs.path_parent(huge_path) to be ""
    expect SimVfs.path_basename(huge_path) to be ""
    expect SimVfs.path_join("/a", big) to be ""
end

test "tmpfs-vfs: binary payload byte lengths and quotas remain exact across multibyte data"
    import SimVfs
    set payload to bytes_text([0, 1, 127, 195, 169, 240, 159, 152, 128, 10, 13])
    expect length(bytes_from_text(payload)) to be 11
    set fs to SimVfs.tmpfs_new_with(11, 8)
    set wr to SimVfs.fs_write_file(fs, "/b.bin", payload, 420)
    expect wr.ok to be yes
    set fs to wr.fs
    expect SimVfs.fs_valid(fs) to be yes
    expect fs.bytes_used to be 11
    expect SimVfs.fs_stat(fs, "/b.bin").size to be 11
    set rd to SimVfs.fs_read_file(fs, "/b.bin")
    expect rd.ok to be yes
    expect rd.data to be payload
    expect length(bytes_from_text(rd.data)) to be 11
    set over to SimVfs.fs_write_file(fs, "/c.bin", "x", 420)
    expect over.ok to be no
    expect over.reason to be "no_space"
    expect SimVfs.fs_valid(over.fs) to be yes
    expect over.fs.bytes_used to be 11
    expect SimVfs.fs_read_file(over.fs, "/b.bin").data to be payload
    set shrink to SimVfs.fs_write_file(fs, "/b.bin", bytes_text([0, 1]), 420)
    expect shrink.ok to be yes
    set fs to shrink.fs
    expect SimVfs.fs_valid(fs) to be yes
    expect fs.bytes_used to be 2
    expect SimVfs.fs_stat(fs, "/b.bin").size to be 2
    expect SimVfs.fs_read_file(fs, "/b.bin").data to be bytes_text([0, 1])
    expect SimVfs.str_slice(payload, 0, 3) to be bytes_text([0, 1, 127])
end

test "tmpfs-vfs: mount resolution failures fail closed instead of using shadowed root paths"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.vfs_mkdir_p(vfs, "/mnt/a").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/root.txt", "shadow").fs
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/root.txt").data to be "shadow"
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/a").fs
    expect SimVfs.fs_valid(vfs) to be yes
    set bad_res1 to SimVfs.resolve_mount(vfs, nothing)
    expect bad_res1.ok to be no
    expect bad_res1.mounted to be no
    expect bad_res1.reason to be "bad_path"
    set bad_res2 to SimVfs.resolve_mount(vfs, "")
    expect bad_res2.ok to be no
    expect bad_res2.mounted to be no
    expect bad_res2.reason to be "bad_path"
    set bad_vfs to vfs
    set mounts to bad_vfs.mounts
    set m0 to mounts[0]
    set m0.path to "./mnt/a"
    set mounts to SimVfs.list_set(mounts, 0, m0)
    set bad_vfs.mounts to mounts
    expect SimVfs.fs_valid(bad_vfs) to be no
    expect SimVfs.vfs_read_file(bad_vfs, "/mnt/a/root.txt").reason to be "bad_fs"
    expect SimVfs.vfs_lookup(bad_vfs, "/mnt/a/root.txt").reason to be "bad_fs"
    expect SimVfs.vfs_list(bad_vfs, "/mnt/a").reason to be "bad_fs"
    expect SimVfs.vfs_write_file(bad_vfs, "/mnt/a/new.txt", "x").reason to be "bad_fs"
    expect SimVfs.vfs_unlink(bad_vfs, "/mnt/a/root.txt").reason to be "bad_fs"
    expect SimVfs.vfs_mkdir(bad_vfs, "/mnt/a/sub").reason to be "bad_fs"
    expect SimVfs.vfs_mkdir_p(bad_vfs, "/mnt/a/sub/deep").reason to be "bad_fs"
    expect SimVfs.vfs_mkdev(bad_vfs, "/mnt/a/dev", "uart").reason to be "bad_fs"
    expect SimVfs.vfs_open(bad_vfs, "/mnt/a/root.txt", 0).reason to be "bad_fs"
    expect SimVfs.fs_mounted(bad_vfs, "/mnt/a") to be no
end

test "tmpfs-vfs: nested detached quotas survive remounts and stale external clones cannot be mounted"
    import SimVfs
    set v to SimVfs.vfs_new()
    set v to SimVfs.tmpfs_mount_with(v, "/mnt/a", 16, 8).fs
    set v to SimVfs.vfs_write_file(v, "/mnt/a/outer.txt", "outer").fs
    set v to SimVfs.tmpfs_mount_with(v, "/mnt/a/sub", 16, 8).fs
    set v to SimVfs.vfs_write_file(v, "/mnt/a/sub/deep.txt", "deep").fs
    expect SimVfs.fs_valid(v) to be yes
    set op to SimVfs.vfs_open(v, "/mnt/a/sub/deep.txt", 2)
    expect op.ok to be yes
    set v to op.fs
    set rm to SimVfs.vfs_unlink(v, "/mnt/a/sub/deep.txt")
    expect rm.ok to be yes
    set v to rm.fs
    expect SimVfs.fs_valid(v) to be yes
    set deep1 to SimVfs.resolve_mount(v, "/mnt/a/sub").fs
    expect deep1.bytes_used to be 4
    expect deep1.inodes_used to be 2
    expect deep1.external_ref_ok to be yes
    expect SimVfs.fs_valid(deep1) to be yes
    set stale to SimVfs.resolve_mount(v, "/mnt/a/sub").fs
    set sk to SimVfs.vfs_seek(v, op.fd, 4)
    set v to sk.fs
    expect SimVfs.fs_valid(v) to be yes
    set grow to SimVfs.vfs_write_fd(v, op.fd, "-more")
    expect grow.ok to be yes
    set v to grow.fs
    expect SimVfs.fs_valid(v) to be yes
    set deep2 to SimVfs.resolve_mount(v, "/mnt/a/sub").fs
    expect deep2.bytes_used to be 9
    expect deep2.inodes_used to be 2
    expect deep2.external_ref_ok to be yes
    expect SimVfs.fs_valid(deep2) to be yes
    expect stale.bytes_used to be 4
    expect SimVfs.fs_valid(stale) to be yes
    set sk_fail to SimVfs.vfs_seek(v, op.fd, 9)
    set v to sk_fail.fs
    set fail_grow to SimVfs.vfs_write_fd(v, op.fd, "12345678")
    expect fail_grow.ok to be no
    expect fail_grow.reason to be "no_space"
    expect SimVfs.fs_valid(fail_grow.fs) to be yes
    expect SimVfs.resolve_mount(fail_grow.fs, "/mnt/a/sub").fs.bytes_used to be 9
    set v to fail_grow.fs
    set s0 to SimVfs.vfs_seek(v, op.fd, 0)
    set v to s0.fs
    set rd to SimVfs.vfs_read_fd(v, op.fd, 20)
    expect rd.ok to be yes
    expect rd.data to be "deep-more"
    set v to rd.fs
    expect SimVfs.fs_valid(v) to be yes
    set rem to SimVfs.tmpfs_mount_with(v, "/mnt/a", 32, 8)
    expect rem.ok to be yes
    set v to rem.fs
    expect SimVfs.fs_valid(v) to be yes
    set deep3 to SimVfs.resolve_mount(v, "/mnt/a/sub").fs
    expect deep3.bytes_used to be 9
    expect deep3.inodes_used to be 2
    expect deep3.external_ref_ok to be yes
    set fresh_v to SimVfs.vfs_new()
    set stale_mount to SimVfs.vfs_mount(fresh_v, "/mnt/stale", stale)
    expect stale_mount.ok to be no
    expect stale_mount.reason to be "bad_fs"
    expect SimVfs.fs_valid(stale_mount.fs) to be yes
    expect SimVfs.fs_mounted(stale_mount.fs, "/mnt/stale") to be no
    set cl to SimVfs.vfs_close(v, op.fd)
    expect cl.ok to be yes
    set v to cl.fs
    expect SimVfs.fs_valid(v) to be yes
    set deep_done to SimVfs.resolve_mount(v, "/mnt/a/sub").fs
    expect deep_done.bytes_used to be 0
    expect deep_done.inodes_used to be 1
    expect deep_done.external_ref_ok to be no
    expect SimVfs.fs_valid(deep_done) to be yes
end

test "tmpfs-vfs: fs_list is deterministically sorted and tarfs reports malformed and over-quota entries"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set fs to SimVfs.fs_write_file(fs, "/c.txt", "c", 420).fs
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "a", 420).fs
    set fs to SimVfs.fs_write_file(fs, "/b.txt", "b", 420).fs
    set ls to SimVfs.fs_list(fs, "/")
    expect ls.ok to be yes
    expect ls.entries[0] to be "a.txt"
    expect ls.entries[1] to be "b.txt"
    expect ls.entries[2] to be "c.txt"
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount(vfs, "/mnt/sorted").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/sorted/z", "z").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/sorted/m", "m").fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/sorted/a", "a").fs
    set vls to SimVfs.vfs_list(vfs, "/mnt/sorted")
    expect vls.ok to be yes
    expect vls.entries[0] to be "a"
    expect vls.entries[1] to be "m"
    expect vls.entries[2] to be "z"
    set imp_bad to SimVfs.tarfs_import("ok.txt:hi\nmalformed\nother.txt:yo\n")
    expect imp_bad.ok to be no
    expect imp_bad.reason to be "malformed_line"
    expect imp_bad.fs.import_ok to be no
    expect imp_bad.fs.import_error_count to be 1
    expect imp_bad.fs.import_errors[0].line to be 2
    expect imp_bad.fs.import_errors[0].reason to be "malformed_line"
    expect SimVfs.fs_valid(imp_bad.fs) to be yes
    expect SimVfs.fs_read_file(imp_bad.fs, "/ok.txt").data to be "hi"
    expect SimVfs.fs_read_file(imp_bad.fs, "/other.txt").data to be "yo"
    set tbad to SimVfs.tarfs_new("badline")
    expect tbad.import_ok to be no
    expect tbad.import_error_count to be 1
    expect tbad.reason to be "malformed_line"
    expect SimVfs.fs_valid(tbad) to be yes
    set imp_over to SimVfs.tarfs_import_with("ok.txt:hi\nhuge.txt:12345\n", 4, 8)
    expect imp_over.ok to be no
    expect imp_over.reason to be "no_space"
    expect imp_over.fs.import_ok to be no
    expect imp_over.fs.import_error_count to be 1
    expect imp_over.fs.import_errors[0].name to be "huge.txt"
    expect imp_over.fs.import_errors[0].reason to be "no_space"
    expect imp_over.fs.bytes_used to be 2
    expect imp_over.fs.inodes_used to be 2
    expect SimVfs.fs_read_file(imp_over.fs, "/ok.txt").data to be "hi"
    expect SimVfs.fs_read_file(imp_over.fs, "/huge.txt").ok to be no
    expect SimVfs.fs_valid(imp_over.fs) to be yes
    set imp_inodes to SimVfs.tarfs_import_with("a:1\nb:2\n", 100, 2)
    expect imp_inodes.ok to be no
    expect imp_inodes.reason to be "no_inodes"
    expect imp_inodes.fs.import_error_count to be 1
    expect imp_inodes.fs.import_errors[0].line to be 2
    expect imp_inodes.fs.import_errors[0].name to be "b"
    expect imp_inodes.fs.import_errors[0].reason to be "no_inodes"
    expect imp_inodes.fs.bytes_used to be 1
    expect imp_inodes.fs.inodes_used to be 2
    expect SimVfs.fs_valid(imp_inodes.fs) to be yes
    set imp_badlim to SimVfs.tarfs_import_with("a:1", 0, 8)
    expect imp_badlim.ok to be no
    expect imp_badlim.reason to be "bad_limit"
    expect imp_badlim.fs.import_ok to be no
    expect imp_badlim.fs.import_error_count to be 1
    expect imp_badlim.fs.import_errors[0].reason to be "bad_limit"
    expect SimVfs.fs_valid(imp_badlim.fs) to be yes
end

test "tmpfs-vfs: exact multi-node accounting and both-counter corruption are rejected"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(32, 8)
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "abcd", 420).fs
    set fs to SimVfs.fs_write_file(fs, "/b.txt", "efghij", 420).fs
    expect SimVfs.fs_valid(fs) to be yes
    expect fs.bytes_used to be 10
    expect fs.bytes_peak to be 10
    expect fs.inodes_used to be 3
    set sum_bad to fs
    set sr to sum_bad.root
    set sk to sr.children
    set sbi to sk[1]
    set sbk to sbi.blocks
    set sb0 to sbk[0]
    set sb0.data to "efghi"
    set sbk to SimVfs.list_set(sbk, 0, sb0)
    set sbi.blocks to sbk
    set sbi.size to 5
    set sk to SimVfs.list_set(sk, 1, sbi)
    set sr.children to sk
    set sum_bad.root to sr
    expect SimVfs.fs_valid(sum_bad) to be no
    expect SimVfs.fs_read_file(sum_bad, "/a.txt").reason to be "bad_fs"
    expect SimVfs.fs_write_file(sum_bad, "/c.txt", "x", 420).reason to be "bad_fs"
    expect SimVfs.fs_mkdir(sum_bad, "/d").reason to be "bad_fs"
    expect SimVfs.fs_unlink(sum_bad, "/a.txt").reason to be "bad_fs"
    expect SimVfs.fs_open(sum_bad, "/a.txt", 0).reason to be "bad_fs"
    expect SimVfs.tmpfs_usage(sum_bad).reason to be "bad_fs"
    set b1 to fs
    set b1.bytes_used to 4
    set b1.bytes_peak to 4
    expect SimVfs.fs_valid(b1) to be no
    expect SimVfs.fs_read_file(b1, "/a.txt").reason to be "bad_fs"
    expect SimVfs.fs_write_file(b1, "/c.txt", "x", 420).reason to be "bad_fs"
    expect SimVfs.fs_mkdir(b1, "/d").reason to be "bad_fs"
    expect SimVfs.fs_unlink(b1, "/a.txt").reason to be "bad_fs"
    expect SimVfs.fs_open(b1, "/a.txt", 0).reason to be "bad_fs"
    expect SimVfs.tmpfs_usage(b1).reason to be "bad_fs"
    set b2 to fs
    set b2.bytes_used to 10
    set b2.bytes_peak to 4
    expect SimVfs.fs_valid(b2) to be no
    expect SimVfs.fs_write_file(b2, "/c.txt", "x", 420).reason to be "bad_fs"
    set b3 to fs
    set b3.bytes_used to 4
    set b3.bytes_peak to 10
    expect SimVfs.fs_valid(b3) to be no
    expect SimVfs.fs_read_file(b3, "/b.txt").reason to be "bad_fs"
    set b4 to fs
    set b4.bytes_used to 9
    set b4.bytes_peak to 10
    expect SimVfs.fs_valid(b4) to be no
    expect SimVfs.fs_valid(fs) to be yes
    expect SimVfs.fs_read_file(fs, "/b.txt").data to be "efghij"
    expect fs.bytes_used to be 10
    expect fs.bytes_peak to be 10
end

test "tmpfs-vfs: malformed device node states fail closed across operations"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(16, 8)
    set mk to SimVfs.fs_mkdev(fs, "/devd", "uart", 438)
    expect mk.ok to be yes
    set fs to mk.fs
    expect SimVfs.fs_valid(fs) to be yes
    expect fs.bytes_used to be 0
    expect fs.inodes_used to be 2
    set bad_size to fs
    set br to bad_size.root
    set bk to br.children
    set bd to bk[0]
    set bd.size to 4
    set bk to SimVfs.list_set(bk, 0, bd)
    set br.children to bk
    set bad_size.root to br
    expect SimVfs.fs_valid(bad_size) to be no
    expect SimVfs.fs_read_file(bad_size, "/devd").reason to be "bad_fs"
    expect SimVfs.fs_lookup(bad_size, "/devd").reason to be "bad_fs"
    expect SimVfs.fs_stat(bad_size, "/devd").ok to be no
    expect SimVfs.fs_unlink(bad_size, "/devd").reason to be "bad_fs"
    expect SimVfs.fs_mkdev(bad_size, "/devx", "null", 438).reason to be "bad_fs"
    expect SimVfs.tmpfs_usage(bad_size).reason to be "bad_fs"
    set vfs to SimVfs.vfs_new()
    expect SimVfs.fs_mount(vfs, "/mnt/baddev", bad_size).reason to be "bad_fs"
    set bad_target to fs
    set tr to bad_target.root
    set tk to tr.children
    set td to tk[0]
    set td.target to "bad target!"
    set tk to SimVfs.list_set(tk, 0, td)
    set tr.children to tk
    set bad_target.root to tr
    expect SimVfs.fs_valid(bad_target) to be no
    expect SimVfs.fs_read_file(bad_target, "/devd").reason to be "bad_fs"
    set bad_children to fs
    set cr to bad_children.root
    set ck to cr.children
    set cd to ck[0]
    set cd.children to [cr]
    set ck to SimVfs.list_set(ck, 0, cd)
    set cr.children to ck
    set bad_children.root to cr
    expect SimVfs.fs_valid(bad_children) to be no
    expect SimVfs.fs_lookup(bad_children, "/devd").reason to be "bad_fs"
    set bad_blocks to fs
    set blr to bad_blocks.root
    set blk to blr.children
    set bld to blk[0]
    set bld.blocks to [{start: 0, data: "x"}]
    set blk to SimVfs.list_set(blk, 0, bld)
    set blr.children to blk
    set bad_blocks.root to blr
    expect SimVfs.fs_valid(bad_blocks) to be no
    expect SimVfs.fs_mkdev(bad_blocks, "/devx", "null", 438).reason to be "bad_fs"
    set bad_acct to fs
    set bad_acct.bytes_used to 1
    set bad_acct.bytes_peak to 1
    expect SimVfs.fs_valid(bad_acct) to be no
    expect SimVfs.fs_read_file(bad_acct, "/devd").reason to be "bad_fs"
    set bad_data to fs
    set dr to bad_data.root
    set dk to dr.children
    set dd to dk[0]
    set dd.data to "x"
    set dk to SimVfs.list_set(dk, 0, dd)
    set dr.children to dk
    set bad_data.root to dr
    expect SimVfs.fs_valid(bad_data) to be no
    expect SimVfs.fs_read_file(bad_data, "/devd").reason to be "bad_fs"
    set bad_expose to fs
    set er to bad_expose.root
    set ek to er.children
    set ed to ek[0]
    set ed.dev_expose to 7
    set ek to SimVfs.list_set(ek, 0, ed)
    set er.children to ek
    set bad_expose.root to er
    expect SimVfs.fs_valid(bad_expose) to be no
    expect SimVfs.fs_read_file(bad_expose, "/devd").reason to be "bad_fs"
    expect SimVfs.fs_valid(fs) to be yes
    expect SimVfs.fs_read_file(fs, "/devd").reason to be "is_dev"
    set ub to SimVfs.fs_unlink(fs, "/devd")
    expect ub.ok to be yes
    expect SimVfs.fs_valid(ub.fs) to be yes
    expect ub.fs.bytes_used to be 0
    expect ub.fs.inodes_used to be 1
end

test "tmpfs-vfs: repeated writes and multi-mount updates remain bounded and exact"
    import SimVfs
    set fs to SimVfs.tmpfs_new_with(4096, 64)
    set fs to SimVfs.fs_write_file(fs, "/r.txt", "abcd", 420).fs
    expect fs.bytes_used to be 4
    expect fs.bytes_peak to be 4
    set i to 0
    while i < 48
        set fs to SimVfs.fs_write_file(fs, "/r.txt", "xy", 420).fs
        set i to i + 1
    end
    expect SimVfs.fs_valid(fs) to be yes
    expect fs.bytes_used to be 2
    expect fs.bytes_peak to be 4
    expect fs.inodes_used to be 2
    expect SimVfs.fs_read_file(fs, "/r.txt").data to be "xy"
    set vfs to SimVfs.vfs_new()
    set mounted to ["/mnt/a", "/mnt/b", "/mnt/c", "/mnt/d", "/mnt/e", "/mnt/f"]
    for each mp in mounted
        set mres to SimVfs.tmpfs_mount_with(vfs, mp, 256, 8)
        expect mres.ok to be yes
        set vfs to mres.fs
        set vfs to SimVfs.vfs_write_file(vfs, mp + "/f", "seed", 420).fs
    end
    expect SimVfs.fs_valid(vfs) to be yes
    set work_i to 0
    while work_i < 12
        set mi to 0
        for each mp in mounted
            set target_path to mp + "/f"
            set wres to SimVfs.vfs_write_file(vfs, target_path, "ab", 420)
            expect wres.ok to be yes
            set vfs to wres.fs
            set rres to SimVfs.vfs_read_file(vfs, target_path)
            expect rres.ok to be yes
            expect rres.data to be "ab"
            set resm to SimVfs.resolve_mount(vfs, target_path)
            expect resm.ok to be yes
            expect resm.fs.bytes_used to be 2
            expect resm.fs.bytes_peak to be 4
            expect resm.fs.inodes_used to be 2
            expect SimVfs.fs_valid(resm.fs) to be yes
            set mi to mi + 1
        end
        set work_i to work_i + 1
    end
    expect SimVfs.fs_valid(vfs) to be yes
    set mi to 0
    for each mp in mounted
        set resm to SimVfs.resolve_mount(vfs, mp + "/f")
        expect resm.ok to be yes
        expect resm.fs.bytes_used to be 2
        expect resm.fs.bytes_peak to be 4
        expect resm.fs.inodes_used to be 2
        set mi to mi + 1
    end
end

test "tmpfs-vfs: clone filesystem budget rejects over-budget trees without mutation"
    import SimVfs
    expect SimVfs.tmpfs_max_copy_fs() to be 128
    set leaf to SimVfs.tmpfs_new()
    set child63 to SimVfs.tmpfs_new()
    set cm to []
    set ci to 0
    while ci < 63
        set cm to push(cm, {path: "/mnt/m", fs: leaf})
        set ci to ci + 1
    end
    set child63.mounts to cm
    set root128 to SimVfs.tmpfs_new()
    set rm to [{path: "/mnt/m0", fs: child63}]
    set ri to 1
    while ri < 64
        set rm to push(rm, {path: "/mnt/m", fs: leaf})
        set ri to ri + 1
    end
    set root128.mounts to rm
    set ok_clone to SimVfs.fs_clone(root128)
    expect ok_clone is nothing to be no
    set cm64 to push(cm, {path: "/mnt/m", fs: leaf})
    set child63.mounts to cm64
    set rm to SimVfs.list_set(rm, 0, {path: "/mnt/m0", fs: child63})
    set root128.mounts to rm
    expect SimVfs.fs_clone(root128) is nothing to be yes
    expect length(root128.mounts) to be 64
    expect length(child63.mounts) to be 64
    set small_root to SimVfs.tmpfs_new()
    set small_root.mounts to [{path: "/mnt/m0", fs: leaf}]
    set small_clone to SimVfs.fs_clone(small_root)
    expect small_clone is nothing to be no
    expect length(small_clone.mounts) to be 1
    expect small_clone.mounts[0].path to be "/mnt/m0"
end

test "tmpfs-vfs: lookup APIs enforce read permission before exposing file payloads"
    import SimVfs
    set fs to SimVfs.tmpfs_new()
    set wr to SimVfs.fs_write_file(fs, "/secret.bin", "leaked-payload", 0)
    expect wr.ok to be yes
    set fs to wr.fs
    set direct to SimVfs.fs_lookup(fs, "/secret.bin")
    expect direct.ok to be no
    expect direct.reason to be "not_readable"
    expect direct.inode is nothing to be yes
    expect direct.blocks is nothing to be yes
    set readable to SimVfs.fs_write_file(fs, "/public.bin", "visible", 420)
    expect readable.ok to be yes
    set fs to readable.fs
    set open_lk to SimVfs.fs_lookup(fs, "/public.bin")
    expect open_lk.ok to be yes
    expect open_lk.inode.blocks[0].data to be "visible"
    set inner to fs
    set vfs to SimVfs.vfs_new()
    set mounted to SimVfs.fs_mount(vfs, "/mnt/secure", inner)
    expect mounted.ok to be yes
    set vfs to mounted.fs
    set vlook to SimVfs.vfs_lookup(vfs, "/mnt/secure/secret.bin")
    expect vlook.ok to be no
    expect vlook.reason to be "not_readable"
    expect vlook.inode is nothing to be yes
    expect vlook.blocks is nothing to be yes
    set any_lk to SimVfs.fs_lookup_any(vfs, "/mnt/secure/secret.bin")
    expect any_lk.ok to be no
    expect any_lk.reason to be "not_readable"
    expect any_lk.inode is nothing to be yes
    expect any_lk.blocks is nothing to be yes
    set vopen to SimVfs.vfs_lookup(vfs, "/mnt/secure/public.bin")
    expect vopen.ok to be yes
    expect vopen.inode.blocks[0].data to be "visible"
end

test "tmpfs-vfs: exported tree and mount-graph walkers reject cycles deterministically"
    import SimVfs
    set node to {id: 7, kind: "dir", name: "/", mode: 493, size: 0, data: "", blocks: [], children: [], target: "", dev_expose: no}
    set kids to []
    set kids to push(kids, node)
    set node.children to kids
    expect SimVfs.tree_contains_id(node, 99) to be no
    expect SimVfs.tree_contains_id(node, 7) to be yes
    set rootfs to SimVfs.tmpfs_new()
    set rootfs.mounts to [{path: "/mnt/c", fs: rootfs}]
    expect length(SimVfs.fs_collect_ids(rootfs)) to be 0
    set shared to SimVfs.tmpfs_new()
    set dagfs to SimVfs.tmpfs_new()
    set dagfs.mounts to [{path: "/mnt/a", fs: shared}, {path: "/mnt/b", fs: shared}]
    expect length(SimVfs.fs_collect_ids(dagfs)) to be 0
    expect SimVfs.fs_collect_ids(nothing) to be []
end

test "tmpfs-vfs: direct block helpers and tarfs import enforce bounded materialization"
    import SimVfs
    set inode to {id: 1, kind: "file", name: "f", mode: 420, size: 3, data: "", blocks: [{start: 0, data: "abc"}], children: [], target: "", dev_expose: no}
    expect length(SimVfs.blocks_read_bytes(inode, 0, 1048577)) to be 0
    expect length(SimVfs.blocks_read_bytes(inode, 0, 9007199254740992)) to be 0
    expect length(SimVfs.blocks_read_bytes(inode, -1, 2)) to be 0
    expect length(SimVfs.blocks_read_bytes(inode, 1.5, 2)) to be 0
    expect length(SimVfs.blocks_read_bytes(inode, 1, 2.5)) to be 0
    expect length(SimVfs.blocks_read_bytes(nothing, 0, 1)) to be 0
    set rd to SimVfs.blocks_read_bytes(inode, 1, 3)
    expect length(rd) to be 3
    expect rd[0] to be 98
    expect rd[1] to be 99
    expect rd[2] to be 0
    set big to "a"
    set big_i to 0
    while big_i < 20
        set big to big + big
        set big_i to big_i + 1
    end
    set big to big + "z"
    expect length(bytes_from_text(big)) to be 1048577
    expect SimVfs.blocks_write([{start: 0, data: "a"}], 0, bytes_from_text(big)) is nothing to be yes
    expect length(SimVfs.tar_split_fields(big)) to be 0
    set imp_huge to SimVfs.tarfs_import_with(big, 1073741824, 8)
    expect imp_huge.ok to be no
    expect imp_huge.reason to be "too_large"
    expect imp_huge.fs.import_ok to be no
    expect imp_huge.fs.import_error_count to be 1
    expect imp_huge.fs.import_errors[0].reason to be "too_large"
    expect SimVfs.fs_valid(imp_huge.fs) to be yes
    set many_lines to []
    set line_i to 0
    while line_i < 4100
        set many_lines to push(many_lines, "a:1")
        set line_i to line_i + 1
    end
    set imp_lines to SimVfs.tarfs_import_with(join(many_lines, "\n"), 1073741824, 8)
    expect imp_lines.ok to be no
    expect imp_lines.reason to be "too_large"
    expect SimVfs.fs_valid(imp_lines.fs) to be yes
    set colon_parts to []
    set colon_i to 0
    while colon_i < 2000
        set colon_parts to push(colon_parts, ":")
        set colon_i to colon_i + 1
    end
    set colons to join(colon_parts, "")
    set imp_colons to SimVfs.tarfs_import_with("colon.txt:" + colons + "\ncaf\u00e9.txt:\u00e9:\u00e9\n", 20000, 8)
    expect imp_colons.ok to be yes
    expect SimVfs.fs_read_file(imp_colons.fs, "/colon.txt").data to be colons
    expect SimVfs.fs_read_file(imp_colons.fs, "/caf\u00e9.txt").data to be "\u00e9:\u00e9"
    expect SimVfs.fs_valid(imp_colons.fs) to be yes
end

test "tmpfs-vfs: fs_echo clone failures detach and root fs_set_inode enforces invariants"
    import SimVfs
    set bad to SimVfs.tmpfs_new()
    set bad_root to bad.root
    set bad_root.children to "bad"
    set bad.root to bad_root
    set echoed to SimVfs.fs_echo(bad)
    expect echoed.ok to be no
    expect echoed.reason to be "bad_fs"
    expect echoed.kind to be "invalid"
    set echoed.kind to "mutated"
    set echoed_root to echoed.root
    set echoed_root.id to 999
    set echoed.root to echoed_root
    expect bad.kind to be "tmpfs"
    expect bad.root.id to be 1
    set echoed2 to SimVfs.fs_echo(bad)
    expect echoed2.kind to be "invalid"
    expect echoed2.root.id to be 0
    set fs to SimVfs.tmpfs_new_with(64, 8)
    set fs to SimVfs.fs_write_file(fs, "/a.txt", "abc", 420).fs
    expect SimVfs.fs_valid(fs) to be yes
    set same_root to SimVfs.inode_clone(fs.root)
    set same_res to SimVfs.fs_set_inode(fs, "/", same_root)
    expect same_res.ok to be yes
    expect SimVfs.fs_valid(same_res.fs) to be yes
    set changed_root to SimVfs.inode_clone(fs.root)
    set changed_root.mode to 448
    set changed_res to SimVfs.fs_set_inode(fs, "/", changed_root)
    expect changed_res.ok to be yes
    expect SimVfs.fs_valid(changed_res.fs) to be yes
    expect changed_res.fs.root.mode to be 448
    expect fs.root.mode to be 493
    set bad_id_root to SimVfs.inode_clone(fs.root)
    set bad_id_root.id to fs.root.id + 50
    set bad_id_res to SimVfs.fs_set_inode(fs, "/", bad_id_root)
    expect bad_id_res.ok to be no
    expect bad_id_res.reason to be "bad_inode"
    set ghost to {id: fs.next_inode, kind: "file", name: "ghost", mode: 420, size: 0, data: "", blocks: [], children: [], target: "", dev_expose: no}
    set ghost_root to SimVfs.inode_clone(fs.root)
    set ghost_kids to push(ghost_root.children, ghost)
    set ghost_root.children to ghost_kids
    set ghost_res to SimVfs.fs_set_inode(fs, "/", ghost_root)
    expect ghost_res.ok to be no
    expect ghost_res.reason to be "bad_fs"
    expect SimVfs.fs_valid(fs) to be yes
end


test "tmpfs-vfs: remounted orphan descriptors enforce old quota and avoid inode id collisions"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount_with(vfs, "/mnt/a", 6, 8).fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/a/first.txt", "first").fs
    set mop to SimVfs.vfs_open(vfs, "/mnt/a/first.txt", 2)
    expect mop.ok to be yes
    set vfs to mop.fs
    set rem to SimVfs.vfs_mount(vfs, "/mnt/a", SimVfs.tmpfs_new())
    expect rem.ok to be yes
    set vfs to rem.fs
    expect SimVfs.fs_valid(vfs) to be yes
    expect SimVfs.vfs_read_file(vfs, "/mnt/a/first.txt").ok to be no
    set fresh to SimVfs.vfs_write_file(vfs, "/mnt/a/new.txt", "new")
    expect fresh.ok to be yes
    set vfs to fresh.fs
    expect SimVfs.fs_valid(vfs) to be yes
    expect SimVfs.resolve_mount(vfs, "/mnt/a").fs.inodes_used to be 2
    expect SimVfs.vfs_lookup(vfs, "/mnt/a/new.txt").inode.id to be 2
    set rd0 to SimVfs.vfs_read_fd(vfs, mop.fd, 5)
    expect rd0.ok to be yes
    expect rd0.data to be "first"
    set vfs to rd0.fs
    set sk5 to SimVfs.vfs_seek(vfs, mop.fd, 5)
    set vfs to sk5.fs
    set wr6 to SimVfs.vfs_write_fd(vfs, mop.fd, "X")
    expect wr6.ok to be yes
    set vfs to wr6.fs
    expect SimVfs.fs_valid(vfs) to be yes
    set sk6 to SimVfs.vfs_seek(vfs, mop.fd, 6)
    set vfs to sk6.fs
    set over to SimVfs.vfs_write_fd(vfs, mop.fd, "Y")
    expect over.ok to be no
    expect over.reason to be "no_space"
    set vfs to over.fs
    expect SimVfs.fs_valid(vfs) to be yes
    set rd1seek to SimVfs.vfs_seek(vfs, mop.fd, 0)
    set vfs to rd1seek.fs
    set rd1 to SimVfs.vfs_read_fd(vfs, mop.fd, 6)
    expect rd1.ok to be yes
    expect rd1.data to be "firstX"
    set vfs to rd1.fs
    set cl to SimVfs.vfs_close(vfs, mop.fd)
    expect cl.ok to be yes
    expect SimVfs.fs_valid(cl.fs) to be yes
    expect SimVfs.vfs_read_file(cl.fs, "/mnt/a/first.txt").ok to be no
    expect SimVfs.vfs_write_file(cl.fs, "/mnt/a/new.txt", "new").ok to be yes
end

test "tmpfs-vfs: remounted detached unlinked descriptors retain quota until last close"
    import SimVfs
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount_with(vfs, "/mnt/q", 8, 8).fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/q/gone.txt", "abc").fs
    set op1 to SimVfs.vfs_open(vfs, "/mnt/q/gone.txt", 2)
    set vfs to op1.fs
    set op2 to SimVfs.vfs_open(vfs, "/mnt/q/gone.txt", 2)
    set vfs to op2.fs
    set rm to SimVfs.vfs_unlink(vfs, "/mnt/q/gone.txt")
    expect rm.ok to be yes
    set vfs to rm.fs
    set rem to SimVfs.vfs_mount(vfs, "/mnt/q", SimVfs.tmpfs_new())
    expect rem.ok to be yes
    set vfs to rem.fs
    expect SimVfs.fs_valid(vfs) to be yes
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/q/new.txt", "ok").fs
    expect SimVfs.fs_valid(vfs) to be yes
    set sk to SimVfs.vfs_seek(vfs, op1.fd, 3)
    set vfs to sk.fs
    set okwr to SimVfs.vfs_write_fd(vfs, op1.fd, "12345")
    expect okwr.ok to be yes
    set vfs to okwr.fs
    expect SimVfs.fs_valid(vfs) to be yes
    set sk2 to SimVfs.vfs_seek(vfs, op2.fd, 8)
    set vfs to sk2.fs
    set over to SimVfs.vfs_write_fd(vfs, op2.fd, "123456")
    expect over.ok to be no
    expect over.reason to be "no_space"
    set vfs to over.fs
    expect SimVfs.fs_valid(vfs) to be yes
    set c1 to SimVfs.vfs_close(vfs, op1.fd)
    expect c1.ok to be yes
    set vfs to c1.fs
    expect SimVfs.fs_valid(vfs) to be yes
    set c2 to SimVfs.vfs_close(vfs, op2.fd)
    expect c2.ok to be yes
    set vfs to c2.fs
    expect SimVfs.fs_valid(vfs) to be yes
    expect SimVfs.vfs_read_file(vfs, "/mnt/q/new.txt").data to be "ok"
end

test "tmpfs-vfs: fd writes reject over-limit payloads before materialization"
    import SimVfs
    set big to "a"
    set big_i to 0
    while big_i < 16
        set big to big + big
        set big_i to big_i + 1
    end
    expect length(big) to be 65536
    set over to big + "b"
    expect length(over) to be 65537
    set fs to SimVfs.tmpfs_new_with(1073741824, 8)
    set fs to SimVfs.fs_write_file(fs, "/io.bin", "", 420).fs
    set op to SimVfs.fs_open(fs, "/io.bin", 2)
    expect op.ok to be yes
    set fs to op.fs
    set failw to SimVfs.fs_write_fd(fs, op.fd, over)
    expect failw.ok to be no
    expect failw.reason to be "too_large"
    expect failw.fs.bytes_used to be 0
    expect SimVfs.fs_stat(failw.fs, "/io.bin").size to be 0
    expect SimVfs.fs_valid(failw.fs) to be yes
    set fs to failw.fs
    set okw to SimVfs.fs_write_fd(fs, op.fd, big)
    expect okw.ok to be yes
    expect okw.written to be 65536
    expect okw.fs.bytes_used to be 65536
    expect SimVfs.fs_valid(okw.fs) to be yes
    set fs to okw.fs
    set sk to SimVfs.fs_seek(fs, op.fd, 65536)
    set fs to sk.fs
    set failw2 to SimVfs.fs_write_fd(fs, op.fd, over)
    expect failw2.ok to be no
    expect failw2.reason to be "too_large"
    expect failw2.fs.bytes_used to be 65536
    set vfs to SimVfs.vfs_new()
    set vfs to SimVfs.tmpfs_mount_with(vfs, "/mnt/io", 1073741824, 8).fs
    set vfs to SimVfs.vfs_write_file(vfs, "/mnt/io/f", "", 420).fs
    set vop to SimVfs.vfs_open(vfs, "/mnt/io/f", 2)
    set vfs to vop.fs
    set vfail to SimVfs.vfs_write_fd(vfs, vop.fd, over)
    expect vfail.ok to be no
    expect vfail.reason to be "too_large"
    expect SimVfs.fs_valid(vfail.fs) to be yes
    expect SimVfs.resolve_mount(vfail.fs, "/mnt/io/f").fs.bytes_used to be 0
end
