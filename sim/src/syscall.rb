import SimFdTable
module SimSyscall
    constant ABI_VERSION to 1
    constant SYSCALL_VECTOR to 128
    constant SYSCALL_INSN_LEN to 2
    constant MAX_ARGS to 6
    constant MAX_SYSCALLS to 64
    constant PAGE_SIZE to 4096
    constant USER_BASE to 4194304
    constant USER_LIMIT to 268435456
    constant USER_TEXT_BASE to 4194304
    constant USER_STACK_TOP to 268435456
    constant USER_MMAP_BASE to 4259840
    constant DEFAULT_MAP_SIZE to 4096
    constant UTS_STRING to "RedblueOS rbos-023 x86_64"

    constant STATE_RUNNING to "running"
    constant STATE_EXITED to "exited"

    constant EPERM to 1
    constant EINTR to 4
    constant EAGAIN to 11
    constant ENOMEM to 12
    constant EFAULT to 14
    constant ENAMETOOLONG to 36
    constant ENOSYS to 38
    constant EOVERFLOW to 75

    constant SYS_EXIT to 0
    constant SYS_WRITE to 1
    constant SYS_READ to 2
    constant SYS_OPEN to 3
    constant SYS_CLOSE to 4
    constant SYS_BRK to 5
    constant SYS_GETPID to 6
    constant SYS_GETTID to 7
    constant SYS_UNAME to 8
    constant SYS_YIELD to 9
    constant SYS_MMAP to 10
    constant SYS_MUNMAP to 11
    constant SYS_LSEEK to 12
    constant SYS_DUP to 13
    constant SYS_DUP2 to 14
    constant SYS_DUP3 to 15
    constant SYS_FCNTL to 16
    constant SYS_EXEC to 17


    constant F_GETFD to 1
    constant F_SETFD to 2
    constant F_GETFL to 3
    constant F_SETFL to 4


    constant FLAG_CF to 1
    constant FLAG_PF to 4
    constant FLAG_ZF to 64
    constant FLAG_IF to 512
    constant FLAG_DF to 1024

    to list_set(t001_items, t001_index, t001_value)
        set t001_out to []
        set t001_i to 0
        for each t001_item in t001_items
            if t001_i is t001_index then
                set t001_out to push(t001_out, t001_value)
            else
                set t001_out to push(t001_out, t001_item)
            end
            set t001_i to t001_i + 1
        end
        give back t001_out
    end

    to list_remove_at(t002_items, t002_index)
        set t002_out to []
        set t002_i to 0
        for each t002_item in t002_items
            if t002_i is not t002_index then
                set t002_out to push(t002_out, t002_item)
            end
            set t002_i to t002_i + 1
        end
        give back t002_out
    end

    to list_slice(t003_items, t003_start, t003_count)
        set t003_out to []
        if t003_count <= 0 then
            give back t003_out
        end
        set t003_total to length(t003_items)
        set t003_i to t003_start
        set t003_stop to t003_start + t003_count
        if t003_stop > t003_total then
            set t003_stop to t003_total
        end
        while t003_i < t003_stop
            set t003_out to push(t003_out, t003_items[t003_i])
            set t003_i to t003_i + 1
        end
        give back t003_out
    end

    to zero_bytes(t004_n)
        set t004_out to []
        set t004_i to 0
        while t004_i < t004_n
            set t004_out to push(t004_out, 0)
            set t004_i to t004_i + 1
        end
        give back t004_out
    end

    to align_up(t005_value, t005_alignment)
        if t005_alignment <= 1 then
            give back t005_value
        end
        set t005_remainder to t005_value mod t005_alignment
        if t005_remainder is 0 then
            give back t005_value
        end
        give back t005_value + t005_alignment - t005_remainder
    end

    to flag_set(t006_flags, t006_bit)
        if t006_bit <= 0 then
            give back no
        end
        if floor(t006_flags / t006_bit) mod 2 is 1 then
            give back yes
        end
        give back no
    end

    to access_mode(t007_flags)
        give back t007_flags mod 4
    end

    to fd_can_read(t008_flags)
        set t008_mode to access_mode(t008_flags)
        if t008_mode is O_RDONLY then
            give back yes
        end
        if t008_mode is O_RDWR then
            give back yes
        end
        give back no
    end

    to fd_can_write(t009_flags)
        set t009_mode to access_mode(t009_flags)
        if t009_mode is O_WRONLY then
            give back yes
        end
        if t009_mode is O_RDWR then
            give back yes
        end
        give back no
    end

    to errno_name(t010_code)
        if t010_code is EPERM then
            give back "EPERM"
        else if t010_code is ENOENT then
            give back "ENOENT"
        else if t010_code is EINTR then
            give back "EINTR"
        else if t010_code is EIO then
            give back "EIO"
        else if t010_code is EBADF then
            give back "EBADF"
        else if t010_code is EAGAIN then
            give back "EAGAIN"
        else if t010_code is ENOMEM then
            give back "ENOMEM"
        else if t010_code is EACCES then
            give back "EACCES"
        else if t010_code is EFAULT then
            give back "EFAULT"
        else if t010_code is EINVAL then
            give back "EINVAL"
        else if t010_code is EMFILE then
            give back "EMFILE"
        else if t010_code is ENOSPC then
            give back "ENOSPC"
        else if t010_code is ENAMETOOLONG then
            give back "ENAMETOOLONG"
        else if t010_code is ENOSYS then
            give back "ENOSYS"
        else if t010_code is EOVERFLOW then
            give back "EOVERFLOW"
        end
        give back ""
    end

    to errno_neg(t011_code)
        give back -t011_code
    end

    to reg_order(t012_unused)
        give back ["rdi", "rsi", "rdx", "r10", "r8", "r9"]
    end

    to syscall_names(t013_unused)
        give back [
            "exit", "write", "read", "open", "close", "brk", "getpid",
            "gettid", "uname", "yield", "mmap", "munmap", "lseek",
            "dup", "dup2", "dup3", "fcntl", "exec"
        ]
    end

    to syscall_arities(t014_unused)
        give back [1, 3, 3, 3, 1, 1, 0, 0, 2, 0, 3, 2, 3, 1, 2, 3, 3, 0]
    end

    to syscall_name(t015_number)
        if t015_number < 0 then
            give back ""
        end
        set t015_names to syscall_names(0)
        if t015_number >= length(t015_names) then
            give back ""
        end
        give back t015_names[t015_number]
    end

    to syscall_number(t016_name)
        set t016_names to syscall_names(0)
        set t016_i to 0
        for each t016_n in t016_names
            if t016_n is t016_name then
                give back t016_i
            end
            set t016_i to t016_i + 1
        end
        give back -1
    end

    to syscall_arity(t017_number)
        set t017_arities to syscall_arities(0)
        if t017_number < 0 or t017_number >= length(t017_arities) then
            give back 0
        end
        give back t017_arities[t017_number]
    end

    to syscall_table(t018_unused)
        set t018_names to syscall_names(0)
        set t018_arities to syscall_arities(0)
        set t018_out to []
        set t018_i to 0
        for each t018_name in t018_names
            set t018_out to push(t018_out, {
                number: t018_i,
                name: t018_name,
                arity: t018_arities[t018_i]
            })
            set t018_i to t018_i + 1
        end
        give back t018_out
    end

    to table_entry(t019_number)
        for each t019_entry in syscall_table(0)
            if t019_entry.number is t019_number then
                give back t019_entry
            end
        end
        give back {number: t019_number, name: "", arity: 0}
    end

    to args_normalize(t020_args)
        set t020_out to []
        set t020_i to 0
        while t020_i < MAX_ARGS
            if t020_i < length(t020_args) then
                set t020_out to push(t020_out, t020_args[t020_i])
            else
                set t020_out to push(t020_out, 0)
            end
            set t020_i to t020_i + 1
        end
        give back t020_out
    end

    to regs_new(t021_unused)
        give back {
            rax: 0,
            rbx: 0,
            rcx: 0,
            rdx: 0,
            rsi: 0,
            rdi: 0,
            rbp: 0,
            rsp: USER_STACK_TOP,
            r8: 0,
            r9: 0,
            r10: 0,
            r11: 0,
            r12: 0,
            r13: 0,
            r14: 0,
            r15: 0,
            rip: USER_TEXT_BASE,
            rflags: FLAG_IF,
            cs: 35,
            ss: 27
        }
    end

    to reg_get(t022_regs, t022_name)
        if t022_name is "rax" then
            give back t022_regs.rax
        else if t022_name is "rbx" then
            give back t022_regs.rbx
        else if t022_name is "rcx" then
            give back t022_regs.rcx
        else if t022_name is "rdx" then
            give back t022_regs.rdx
        else if t022_name is "rsi" then
            give back t022_regs.rsi
        else if t022_name is "rdi" then
            give back t022_regs.rdi
        else if t022_name is "rbp" then
            give back t022_regs.rbp
        else if t022_name is "rsp" then
            give back t022_regs.rsp
        else if t022_name is "r8" then
            give back t022_regs.r8
        else if t022_name is "r9" then
            give back t022_regs.r9
        else if t022_name is "r10" then
            give back t022_regs.r10
        else if t022_name is "r11" then
            give back t022_regs.r11
        else if t022_name is "r12" then
            give back t022_regs.r12
        else if t022_name is "r13" then
            give back t022_regs.r13
        else if t022_name is "r14" then
            give back t022_regs.r14
        else if t022_name is "r15" then
            give back t022_regs.r15
        else if t022_name is "rip" then
            give back t022_regs.rip
        else if t022_name is "rflags" then
            give back t022_regs.rflags
        end
        give back 0
    end

    to reg_set(t023_regs, t023_name, t023_value)
        if t023_name is "rax" then
            set t023_regs.rax to t023_value
        else if t023_name is "rbx" then
            set t023_regs.rbx to t023_value
        else if t023_name is "rcx" then
            set t023_regs.rcx to t023_value
        else if t023_name is "rdx" then
            set t023_regs.rdx to t023_value
        else if t023_name is "rsi" then
            set t023_regs.rsi to t023_value
        else if t023_name is "rdi" then
            set t023_regs.rdi to t023_value
        else if t023_name is "rbp" then
            set t023_regs.rbp to t023_value
        else if t023_name is "rsp" then
            set t023_regs.rsp to t023_value
        else if t023_name is "r8" then
            set t023_regs.r8 to t023_value
        else if t023_name is "r9" then
            set t023_regs.r9 to t023_value
        else if t023_name is "r10" then
            set t023_regs.r10 to t023_value
        else if t023_name is "r11" then
            set t023_regs.r11 to t023_value
        else if t023_name is "r12" then
            set t023_regs.r12 to t023_value
        else if t023_name is "r13" then
            set t023_regs.r13 to t023_value
        else if t023_name is "r14" then
            set t023_regs.r14 to t023_value
        else if t023_name is "r15" then
            set t023_regs.r15 to t023_value
        else if t023_name is "rip" then
            set t023_regs.rip to t023_value
        else if t023_name is "rflags" then
            set t023_regs.rflags to t023_value
        end
        give back t023_regs
    end

    to regs_args(t024_regs)
        set t024_out to []
        for each t024_name in reg_order(0)
            set t024_out to push(t024_out, reg_get(t024_regs, t024_name))
        end
        give back t024_out
    end

    to frame_new(t025_unused)
        give back {
            regs: regs_new(0),
            vector: SYSCALL_VECTOR,
            cpl: 3,
            error_code: 0,
            user_sp: USER_STACK_TOP,
            kernel_sp: 0,
            rip: USER_TEXT_BASE,
            saved: no
        }
    end

    to frame_set_number(t026_frame, t026_number)
        set t026_frame.regs to reg_set(t026_frame.regs, "rax", t026_number)
        give back t026_frame
    end

    to frame_set_args(t027_frame, t027_args)
        set t027_names to reg_order(0)
        set t027_i to 0
        while t027_i < MAX_ARGS
            set t027_value to 0
            if t027_i < length(t027_args) then
                set t027_value to t027_args[t027_i]
            end
            set t027_frame.regs to reg_set(t027_frame.regs, t027_names[t027_i], t027_value)
            set t027_i to t027_i + 1
        end
        give back t027_frame
    end

    to frame_with_syscall(t028_number, t028_args)
        set t028_frame to frame_new(0)
        set t028_frame to frame_set_number(t028_frame, t028_number)
        set t028_frame to frame_set_args(t028_frame, t028_args)
        give back t028_frame
    end

    to frame_number(t029_frame)
        give back reg_get(t029_frame.regs, "rax")
    end

    to frame_args(t030_frame)
        give back regs_args(t030_frame.regs)
    end

    to frame_advance(t031_frame, t031_amount)
        set t031_rip to t031_frame.regs.rip + t031_amount
        set t031_frame.regs to reg_set(t031_frame.regs, "rip", t031_rip)
        set t031_frame.rip to t031_rip
        give back t031_frame
    end

    to frame_set_result(t032_frame, t032_value)
        set t032_frame.regs to reg_set(t032_frame.regs, "rax", t032_value)
        give back t032_frame
    end

    to ok_out(t033_state, t033_value)
        give back {
            ok: yes,
            state: t033_state,
            result: t033_value,
            errno: 0,
            reason: "ok"
        }
    end

    to err_out(t034_state, t034_code, t034_reason)
        give back {
            ok: no,
            state: t034_state,
            result: -t034_code,
            errno: t034_code,
            reason: t034_reason
        }
    end

    to dispatch_counter_fail(t034a_state, t034a_name, t034a_number, t034a_args, t034a_reason)
        give back {
            ok: no,
            state: t034a_state,
            result: -EINVAL,
            errno: EINVAL,
            reason: t034a_reason,
            name: t034a_name,
            number: t034a_number,
            args: t034a_args
        }
    end

    to entry_counter_fail(t034b_state, t034b_frame, t034b_reason)
        give back {
            ok: no,
            state: t034b_state,
            frame: t034b_frame,
            result: -EINVAL,
            errno: EINVAL,
            number: -1,
            name: "",
            reason: t034b_reason
        }
    end

    to region_new(t035_base, t035_size, t035_writable, t035_executable, t035_tag)
        give back {
            base: t035_base,
            limit: t035_base + t035_size,
            size: t035_size,
            writable: t035_writable,
            executable: t035_executable,
            tag: t035_tag,
            cells: zero_bytes(t035_size)
        }
    end

    to mem_new(t036_unused)
        give back {
            base: USER_BASE,
            limit: USER_LIMIT,
            regions: [],
            maps: 0,
            unmaps: 0,
            bytes_read: 0,
            bytes_written: 0,
            faults: 0
        }
    end

    to mem_count(t037_memory)
        give back length(t037_memory.regions)
    end

    to mem_find_region(t038_memory, t038_addr, t038_count)
        if t038_addr < t038_memory.base or t038_addr > t038_memory.limit then
            give back {ok: no, index: -1, region: nothing, reason: "outside_user"}
        end
        if t038_count < 0 then
            give back {ok: no, index: -1, region: nothing, reason: "bad_length"}
        end
        set t038_end to t038_addr + t038_count
        set t038_i to 0
        for each t038_region in t038_memory.regions
            if t038_addr >= t038_region.base and t038_end <= t038_region.limit then
                give back {
                    ok: yes,
                    index: t038_i,
                    region: t038_region,
                    reason: "ok"
                }
            end
            set t038_i to t038_i + 1
        end
        give back {ok: no, index: -1, region: nothing, reason: "unmapped"}
    end

    to mem_map(t039_memory, t039_base, t039_size, t039_writable, t039_executable, t039_tag)
        if t039_size <= 0 then
            give back {ok: no, memory: t039_memory, base: t039_base, size: 0, reason: "bad_size"}
        end
        set t039_aligned to align_up(t039_size, PAGE_SIZE)
        if t039_base < USER_BASE then
            give back {ok: no, memory: t039_memory, base: t039_base, size: 0, reason: "outside_user"}
        end
        if t039_base + t039_aligned > USER_LIMIT then
            give back {ok: no, memory: t039_memory, base: t039_base, size: 0, reason: "outside_user"}
        end
        set t039_end to t039_base + t039_aligned
        for each t039_region in t039_memory.regions
            if t039_base < t039_region.limit and t039_region.base < t039_end then
                give back {ok: no, memory: t039_memory, base: t039_base, size: 0, reason: "overlap"}
            end
        end
        set t039_region to region_new(t039_base, t039_aligned, t039_writable, t039_executable, t039_tag)
        set t039_memory.regions to push(t039_memory.regions, t039_region)
        set t039_memory.maps to SimFdTable.counter_inc(t039_memory.maps)
        give back {
            ok: yes,
            memory: t039_memory,
            base: t039_base,
            size: t039_aligned,
            reason: "ok"
        }
    end

    to mem_read(t040_memory, t040_addr, t040_count)
        if t040_count < 0 then
            give back {
                ok: no,
                memory: t040_memory,
                bytes: [],
                reason: "bad_length"
            }
        end
        if t040_count is 0 then
            give back {ok: yes, memory: t040_memory, bytes: [], reason: "ok"}
        end
        set t040_found to mem_find_region(t040_memory, t040_addr, t040_count)
        if t040_found.ok is no then
            set t040_memory.faults to SimFdTable.counter_inc(t040_memory.faults)
            give back {
                ok: no,
                memory: t040_memory,
                bytes: [],
                reason: t040_found.reason
            }
        end
        set t040_region to t040_found.region
        set t040_start to t040_addr - t040_region.base
        set t040_out to []
        set t040_i to 0
        while t040_i < t040_count
            set t040_out to push(t040_out, t040_region.cells[t040_start + t040_i])
            set t040_i to t040_i + 1
        end
        set t040_memory.bytes_read to SimFdTable.counter_add(t040_memory.bytes_read, t040_count)
        give back {ok: yes, memory: t040_memory, bytes: t040_out, reason: "ok"}
    end

    to mem_write(t041_memory, t041_addr, t041_bytes)
        set t041_count to length(t041_bytes)
        if t041_count is 0 then
            give back {ok: yes, memory: t041_memory, written: 0, reason: "ok"}
        end
        set t041_found to mem_find_region(t041_memory, t041_addr, t041_count)
        if t041_found.ok is no then
            set t041_memory.faults to SimFdTable.counter_inc(t041_memory.faults)
            give back {
                ok: no,
                memory: t041_memory,
                written: 0,
                reason: t041_found.reason
            }
        end
        set t041_region to t041_found.region
        if t041_region.writable is no then
            set t041_memory.faults to SimFdTable.counter_inc(t041_memory.faults)
            give back {
                ok: no,
                memory: t041_memory,
                written: 0,
                reason: "read_only"
            }
        end
        set t041_start to t041_addr - t041_region.base
        set t041_cells to t041_region.cells
        set t041_i to 0
        while t041_i < t041_count
            set t041_cells to list_set(t041_cells, t041_start + t041_i, t041_bytes[t041_i])
            set t041_i to t041_i + 1
        end
        set t041_region.cells to t041_cells
        set t041_memory.regions to list_set(t041_memory.regions, t041_found.index, t041_region)
        set t041_memory.bytes_written to SimFdTable.counter_add(t041_memory.bytes_written, t041_count)
        give back {
            ok: yes,
            memory: t041_memory,
            written: t041_count,
            reason: "ok"
        }
    end

    to mem_write_text(t042_memory, t042_addr, t042_text)
        give back mem_write(t042_memory, t042_addr, bytes_from_text(t042_text))
    end

    to mem_read_text(t043_memory, t043_addr, t043_count)
        set t043_read to mem_read(t043_memory, t043_addr, t043_count)
        if t043_read.ok is no then
            give back {
                ok: no,
                memory: t043_read.memory,
                text: "",
                reason: t043_read.reason
            }
        end
        give back {
            ok: yes,
            memory: t043_read.memory,
            text: bytes_text(t043_read.bytes),
            reason: "ok"
        }
    end

    to mem_unmap(t044_memory, t044_base, t044_size)
        if t044_size <= 0 then
            give back {ok: no, memory: t044_memory, reason: "bad_size"}
        end
        set t044_i to 0
        for each t044_region in t044_memory.regions
            if t044_region.base is t044_base then
                if t044_size <= t044_region.size then
                    set t044_memory.regions to list_remove_at(t044_memory.regions, t044_i)
                    set t044_memory.unmaps to SimFdTable.counter_inc(t044_memory.unmaps)
                    give back {ok: yes, memory: t044_memory, reason: "ok"}
                end
                give back {ok: no, memory: t044_memory, reason: "size_mismatch"}
            end
            set t044_i to t044_i + 1
        end
        give back {ok: no, memory: t044_memory, reason: "unmapped"}
    end

    to file_new(t045_path, t045_kind, t045_data, t045_writable)
        give back {
            path: t045_path,
            kind: t045_kind,
            data: t045_data,
            writable: t045_writable,
            reads: 0,
            writes: 0,
            opens: 0
        }
    end

    to fs_new(t046_unused)
        give back [
            file_new("/etc/motd", "file", bytes_from_text("Redblue Sovereign OS\n"), no),
            file_new("/bin/sh", "file", bytes_from_text("#!/rbos\n"), no),
            file_new("/dev/null", "null", [], yes),
            file_new("/dev/zero", "zero", [], no)
        ]
    end

    to fs_find(t047_files, t047_path)
        set t047_i to 0
        for each t047_file in t047_files
            if t047_file.path is t047_path then
                give back {ok: yes, index: t047_i, file: t047_file, reason: "ok"}
            end
            set t047_i to t047_i + 1
        end
        give back {ok: no, index: -1, file: nothing, reason: "not_found"}
    end

    to fs_create(t048_files, t048_path, t048_writable)
        set t048_file to file_new(t048_path, "file", [], t048_writable)
        set t048_files to push(t048_files, t048_file)
        give back {
            ok: yes,
            files: t048_files,
            index: length(t048_files) - 1,
            file: t048_file,
            reason: "ok"
        }
    end

    to fd_new(t049_index)
        give back {
            fd: t049_index,
            open: no,
            kind: "none",
            path: "",
            offset: 0,
            flags: 0,
            reads: 0,
            writes: 0,
            seeks: 0
        }
    end

    to fds_new(t050_unused)
        set t050_fds to []
        set t050_i to 0
        while t050_i < MAX_FDS
            set t050_fd to fd_new(t050_i)
            if t050_i is 0 then
                set t050_fd.open to yes
                set t050_fd.kind to "stdin"
                set t050_fd.flags to O_RDONLY
            else if t050_i is 1 then
                set t050_fd.open to yes
                set t050_fd.kind to "stdout"
                set t050_fd.flags to O_WRONLY
            else if t050_i is 2 then
                set t050_fd.open to yes
                set t050_fd.kind to "stderr"
                set t050_fd.flags to O_WRONLY
            end
            set t050_fds to push(t050_fds, t050_fd)
            set t050_i to t050_i + 1
        end
        give back t050_fds
    end

    to fd_get(t051_state, t051_fd)
        if t051_fd < 0 or t051_fd >= MAX_FDS then
            give back {ok: no, state: t051_state, fd: t051_fd, record: nothing, reason: "bad_fd"}
        end
        set t051_record to t051_state.fds[t051_fd]
        if t051_record.open is no then
            give back {ok: no, state: t051_state, fd: t051_fd, record: t051_record, reason: "closed"}
        end
        give back {
            ok: yes,
            state: t051_state,
            fd: t051_fd,
            record: t051_record,
            reason: "ok"
        }
    end

    to fd_alloc(t052_state)
        set t052_i to 3
        while t052_i < MAX_FDS
            set t052_record to t052_state.fds[t052_i]
            if t052_record.open is no then
                give back {ok: yes, state: t052_state, fd: t052_i, reason: "ok"}
            end
            set t052_i to t052_i + 1
        end
        give back {ok: no, state: t052_state, fd: -1, reason: "emfile"}
    end

    to fds_from_table(table)
        set fl_out to []
        set fl_i to 0
        while fl_i < MAX_FDS
            if fl_i < length(table.slots) then
                set fl_slot to table.slots[fl_i]
                if fl_slot is not nothing then
                    set fl_ofd to table.ofds[fl_slot.ofd]
                    set fl_out to push(fl_out, {
                        fd: fl_i,
                        open: yes,
                        kind: fl_ofd.kind,
                        path: fl_ofd.path,
                        offset: fl_ofd.offset,
                        flags: fl_ofd.flags,
                        reads: fl_ofd.reads,
                        writes: fl_ofd.writes,
                        seeks: fl_ofd.seeks,
                        cloexec: fl_slot.cloexec,
                        ofd_id: fl_slot.ofd
                    })
                else
                    set fl_out to push(fl_out, fd_new(fl_i))
                end
            else
                set fl_out to push(fl_out, fd_new(fl_i))
            end
            set fl_i to fl_i + 1
        end
        give back fl_out
    end

    to fd_table_seed(files)
        set fs_tbl to SimFdTable.table_new(MAX_FDS)
        for each fs_file in files
            if fs_file.kind is "file" then
                set fs_synced to SimFdTable.table_sync_file(fs_tbl, fs_file.path, length(fs_file.data))
                if fs_synced.ok is yes then
                    set fs_tbl to fs_synced.table
                end
            end
        end
        set fs_in to SimFdTable.table_open_kind(fs_tbl, "/dev/stdin", O_RDONLY, "stdin", 0)
        if fs_in.ok is yes then
            set fs_tbl to fs_in.table
        end
        set fs_out to SimFdTable.table_open_kind(fs_tbl, "/dev/stdout", O_WRONLY, "stdout", 0)
        if fs_out.ok is yes then
            set fs_tbl to fs_out.table
        end
        set fs_err to SimFdTable.table_open_kind(fs_tbl, "/dev/stderr", O_WRONLY, "stderr", 0)
        if fs_err.ok is yes then
            set fs_tbl to fs_err.table
        end
        give back fs_tbl
    end

    to state_sync_table(st, table)
        set st.fd_table to table
        set st.fds to fds_from_table(table)
        give back st
    end

    to state_new_full(t053_pid, t053_tid, t053_files)
        set t053_table to fd_table_seed(t053_files)
        give back {
            kind: "syscall_abi",
            abi_version: ABI_VERSION,
            pid: t053_pid,
            tid: t053_tid,
            state: STATE_RUNNING,
            exit_code: 0,
            entries: 0,
            syscalls: 0,
            returns: 0,
            errors: 0,
            unknown: 0,
            denied: 0,
            faults: 0,
            yields: 0,
            exits: 0,
            last_number: -1,
            last_name: "",
            last_result: 0,
            last_errno: 0,
            last_argc: 0,
            counts: zero_bytes(MAX_SYSCALLS),
            errno_counts: zero_bytes(128),
            errno_log: [],
            audit: [],
            memory: mem_new(0),
            files: t053_files,
            fd_table: t053_table,
            fds: fds_from_table(t053_table),
            next_fd: 3,
            program_break: USER_BASE,
            mmap_next: USER_MMAP_BASE,
            console_out: "",
            console_in: "",
            stdout_bytes: 0,
            stderr_bytes: 0,
            read_bytes: 0,
            write_bytes: 0,
            console_reads: 0,
            open_calls: 0,
            close_calls: 0,
            closed_fds: 0,
            read_calls: 0,
            write_calls: 0,
            seek_calls: 0,
            brk_calls: 0,
            mmap_calls: 0,
            munmap_calls: 0,
            uname_calls: 0,
            exit_calls: 0,
            yield_calls: 0,
            getpid_calls: 0,
            gettid_calls: 0,
            dup_calls: 0,
            dup2_calls: 0,
            dup3_calls: 0,
            fcntl_calls: 0,
            exec_calls: 0,
            exec_closed: 0
        }
    end

    to state_new(t054_pid)
        give back state_new_full(t054_pid, t054_pid, fs_new(0))
    end

    to state_new_tid(t055_pid, t055_tid)
        give back state_new_full(t055_pid, t055_tid, fs_new(0))
    end

    to state_map(t056_state, t056_base, t056_size, t056_writable)
        set t056_mapped to mem_map(t056_state.memory, t056_base, t056_size, t056_writable, no, "user")
        set t056_state.memory to t056_mapped.memory
        give back {
            ok: t056_mapped.ok,
            state: t056_state,
            base: t056_mapped.base,
            size: t056_mapped.size,
            reason: t056_mapped.reason
        }
    end

    to state_write_text(t057_state, t057_addr, t057_text)
        set t057_written to mem_write_text(t057_state.memory, t057_addr, t057_text)
        set t057_state.memory to t057_written.memory
        give back {
            ok: t057_written.ok,
            state: t057_state,
            written: t057_written.written,
            reason: t057_written.reason
        }
    end

    to state_read_text(t058_state, t058_addr, t058_count)
        set t058_read to mem_read_text(t058_state.memory, t058_addr, t058_count)
        set t058_state.memory to t058_read.memory
        give back {
            ok: t058_read.ok,
            state: t058_state,
            text: t058_read.text,
            reason: t058_read.reason
        }
    end

    to state_new_ready(t059_pid)
        set t059_state to state_new(t059_pid)
        set t059_mapped to state_map(t059_state, USER_BASE, DEFAULT_MAP_SIZE, yes)
        give back t059_mapped.state
    end

    to sys_exit(t060_state, t060_args)
        set t060_code to t060_args[0]
        set t060_status to t060_code mod 256
        set t060_exits_try to SimFdTable.counter_try_inc(t060_state.exits)
        if t060_exits_try.ok is no then
            give back err_out(t060_state, EINVAL, t060_exits_try.reason)
        end
        set t060_exit_calls_try to SimFdTable.counter_try_inc(t060_state.exit_calls)
        if t060_exit_calls_try.ok is no then
            give back err_out(t060_state, EINVAL, t060_exit_calls_try.reason)
        end
        set t060_state.state to STATE_EXITED
        set t060_state.exit_code to t060_status
        set t060_state.exits to t060_exits_try.value
        set t060_state.exit_calls to t060_exit_calls_try.value
        give back ok_out(t060_state, t060_status)
    end

    to sys_write(st, args)
        set fd to args[0]
        set addr to args[1]
        set count to args[2]
        set write_calls_try to SimFdTable.counter_try_inc(st.write_calls)
        if write_calls_try.ok is no then
            give back err_out(st, EINVAL, write_calls_try.reason)
        end
        set st.write_calls to write_calls_try.value
        if count < 0 then
            give back err_out(st, EINVAL, "bad_length")
        end
        set got to SimFdTable.table_get(st.fd_table, fd)
        if got.ok is no then
            if got.errno is 0 then
                give back err_out(st, EBADF, got.reason)
            end
            give back err_out(st, got.errno, got.reason)
        end
        set ofd to got.ofd
        if fd_can_write(ofd.flags) is no or ofd.writable is no then
            give back err_out(st, EBADF, "not_writable")
        end
        if count is 0 then
            give back ok_out(st, 0)
        end
        set mr to mem_read(st.memory, addr, count)
        set st.memory to mr.memory
        if mr.ok is no then
            give back err_out(st, EFAULT, mr.reason)
        end
        set text to bytes_text(mr.bytes)
        if ofd.kind is "stdout" then
            set tw to SimFdTable.table_write(st.fd_table, fd, count)
            if tw.ok is no then
                give back err_out(st, tw.errno, tw.reason)
            end
            set st to state_sync_table(st, tw.table)
            set st.console_out to st.console_out + text
            set st.stdout_bytes to SimFdTable.counter_add(st.stdout_bytes, count)
        else if ofd.kind is "stderr" then
            set tw to SimFdTable.table_write(st.fd_table, fd, count)
            if tw.ok is no then
                give back err_out(st, tw.errno, tw.reason)
            end
            set st to state_sync_table(st, tw.table)
            set st.console_out to st.console_out + text
            set st.stderr_bytes to SimFdTable.counter_add(st.stderr_bytes, count)
        else if ofd.kind is "file" then
            set found to fs_find(st.files, ofd.path)
            if found.ok is no then
                give back err_out(st, ENOENT, found.reason)
            end
            set current_file to found.file
            set tw to SimFdTable.table_write(st.fd_table, fd, count)
            if tw.ok is no then
                give back err_out(st, tw.errno, tw.reason)
            end
            set start to ofd.offset
            if flag_set(ofd.flags, O_APPEND) is yes then
                set start to length(current_file.data)
            end
            set new_data to current_file.data
            if start > length(new_data) then
                while length(new_data) < start
                    set new_data to push(new_data, 0)
                end
            end
            if start + count > length(new_data) then
                while length(new_data) < start + count
                    set new_data to push(new_data, 0)
                end
            end
            set bi to 0
            while bi < count
                set new_data to list_set(new_data, start + bi, mr.bytes[bi])
                set bi to bi + 1
            end
            set current_file.data to new_data
            set current_file.writes to SimFdTable.counter_inc(current_file.writes)
            set st.files to list_set(st.files, found.index, current_file)
            set st to state_sync_table(st, tw.table)
        else
            set tw to SimFdTable.table_write(st.fd_table, fd, count)
            if tw.ok is no then
                give back err_out(st, tw.errno, tw.reason)
            end
            set st to state_sync_table(st, tw.table)
        end
        set st.write_bytes to SimFdTable.counter_add(st.write_bytes, count)
        give back ok_out(st, count)
    end

    to sys_read(st, args)
        set fd to args[0]
        set addr to args[1]
        set count to args[2]
        set read_calls_try to SimFdTable.counter_try_inc(st.read_calls)
        if read_calls_try.ok is no then
            give back err_out(st, EINVAL, read_calls_try.reason)
        end
        set st.read_calls to read_calls_try.value
        if count < 0 then
            give back err_out(st, EINVAL, "bad_length")
        end
        set got to SimFdTable.table_get(st.fd_table, fd)
        if got.ok is no then
            if got.errno is 0 then
                give back err_out(st, EBADF, got.reason)
            end
            give back err_out(st, got.errno, got.reason)
        end
        set ofd to got.ofd
        if fd_can_read(ofd.flags) is no or ofd.readable is no then
            give back err_out(st, EBADF, "not_readable")
        end
        if count is 0 then
            give back ok_out(st, 0)
        end
        set take to 0
        set rbytes to []
        set kind to ofd.kind
        set file_idx to -1
        set file_old to nothing
        if kind is "stdin" then
            set src to bytes_from_text(st.console_in)
            set avail to length(src)
            set take to count
            if ofd.offset + take > avail then
                set take to avail - ofd.offset
            end
            if take < 0 then
                set take to 0
            end
            set rbytes to list_slice(src, ofd.offset, take)
        else if kind is "file" then
            set found to fs_find(st.files, ofd.path)
            if found.ok is no then
                give back err_out(st, ENOENT, found.reason)
            end
            set file_idx to found.index
            set file_old to found.file
            set avail to length(file_old.data)
            set take to count
            if ofd.offset + take > avail then
                set take to avail - ofd.offset
            end
            if take < 0 then
                set take to 0
            end
            set rbytes to list_slice(file_old.data, ofd.offset, take)
        else if kind is "zero" then
            set take to count
            set rbytes to zero_bytes(take)
        else if kind is "null" then
            set take to 0
            set rbytes to []
        else
            give back err_out(st, EBADF, "not_readable")
        end
        if take <= 0 then
            give back ok_out(st, 0)
        end
        set mw to mem_write(st.memory, addr, rbytes)
        set st.memory to mw.memory
        if mw.ok is no then
            give back err_out(st, EFAULT, mw.reason)
        end
        if kind is "stdin" then
            set st.console_reads to SimFdTable.counter_add(st.console_reads, take)
        else if kind is "file" then
            set file_new_rec to file_old
            set file_new_rec.reads to SimFdTable.counter_inc(file_new_rec.reads)
            set st.files to list_set(st.files, file_idx, file_new_rec)
        end
        set ta to SimFdTable.table_advance_read(st.fd_table, fd, take)
        if ta.ok is no then
            give back err_out(st, ta.errno, ta.reason)
        end
        set st to state_sync_table(st, ta.table)
        set st.read_bytes to SimFdTable.counter_add(st.read_bytes, take)
        give back ok_out(st, take)
    end

    to sys_open(st, args)
        set addr to args[0]
        set plen to args[1]
        set flags to args[2]
        set open_calls_try to SimFdTable.counter_try_inc(st.open_calls)
        if open_calls_try.ok is no then
            give back err_out(st, EINVAL, open_calls_try.reason)
        end
        set st.open_calls to open_calls_try.value
        if plen <= 0 then
            give back err_out(st, EINVAL, "bad_path")
        end
        if plen > MAX_PATH then
            give back err_out(st, ENAMETOOLONG, "path_too_long")
        end
        set mode to access_mode(flags)
        if mode is 3 then
            give back err_out(st, EINVAL, "bad_access")
        end
        set mr to mem_read(st.memory, addr, plen)
        set st.memory to mr.memory
        if mr.ok is no then
            give back err_out(st, EFAULT, mr.reason)
        end
        set path to bytes_text(mr.bytes)
        if length(path) is 0 then
            give back err_out(st, EINVAL, "bad_path")
        end
        if text.slice(path, 0, 1) is not "/" then
            give back err_out(st, EINVAL, "relative_path")
        end
        if SimFdTable.path_valid(path) is no then
            give back err_out(st, EINVAL, "bad_path")
        end
        set policy to SimFdTable.path_policy_check(st.fd_table, path)
        if policy.ok is no then
            set pcode to policy.errno
            if pcode is 0 then
                set pcode to EINVAL
            end
            give back err_out(st, pcode, policy.reason)
        end
        set wants_write to fd_can_write(flags)
        set found to fs_find(st.files, path)
        set kind to "file"
        set initial_size to 0
        if found.ok is yes then
            set existing to found.file
            if wants_write is yes and existing.writable is no then
                give back err_out(st, EACCES, "read_only")
            end
            if existing.kind is "null" then
                set kind to "null"
            else if existing.kind is "zero" then
                set kind to "zero"
            else if existing.kind is "dir" then
                set kind to "dir"
            end
            if kind is "file" then
                set initial_size to length(existing.data)
            end
        else
            if flag_set(flags, O_CREAT) is no then
                give back err_out(st, ENOENT, found.reason)
            end
        end
        set opened to SimFdTable.table_open_kind(st.fd_table, path, flags, kind, initial_size)
        if opened.ok is no then
            set code to opened.errno
            if code is 0 then
                set code to EINVAL
            end
            give back err_out(st, code, opened.reason)
        end
        set new_table to opened.table
        if found.ok is yes then
            set updated_file to existing
            if kind is "file" and flag_set(flags, O_TRUNC) is yes then
                set updated_file.data to []
            end
            set updated_file.opens to SimFdTable.counter_inc(updated_file.opens)
            set st.files to list_set(st.files, found.index, updated_file)
            if kind is "file" and flag_set(flags, O_APPEND) is yes then
                set soff to SimFdTable.table_set_offset(new_table, opened.fd, length(updated_file.data))
                if soff.ok is yes then
                    set new_table to soff.table
                end
            end
        else
            set created to fs_create(st.files, path, yes)
            set st.files to created.files
        end
        set st to state_sync_table(st, new_table)
        set st.next_fd to opened.fd + 1
        give back ok_out(st, opened.fd)
    end

    to sys_close(st, args)
        set fd to args[0]
        set close_calls_try to SimFdTable.counter_try_inc(st.close_calls)
        if close_calls_try.ok is no then
            give back err_out(st, EINVAL, close_calls_try.reason)
        end
        set closed_fds_try to SimFdTable.counter_try_inc(st.closed_fds)
        if closed_fds_try.ok is no then
            give back err_out(st, EINVAL, closed_fds_try.reason)
        end
        set st.close_calls to close_calls_try.value
        set closed to SimFdTable.table_close(st.fd_table, fd)
        if closed.ok is no then
            if closed.errno is 0 then
                give back err_out(st, EBADF, closed.reason)
            end
            give back err_out(st, closed.errno, closed.reason)
        end
        set st to state_sync_table(st, closed.table)
        set st.closed_fds to closed_fds_try.value
        give back ok_out(st, 0)
    end

    to sys_lseek(st, args)
        set fd to args[0]
        set delta to args[1]
        set whence to args[2]
        set seek_calls_try to SimFdTable.counter_try_inc(st.seek_calls)
        if seek_calls_try.ok is no then
            give back err_out(st, EINVAL, seek_calls_try.reason)
        end
        set st.seek_calls to seek_calls_try.value
        set seekres to SimFdTable.table_lseek(st.fd_table, fd, delta, whence)
        if seekres.ok is no then
            if seekres.errno is 0 then
                give back err_out(st, EBADF, seekres.reason)
            end
            give back err_out(st, seekres.errno, seekres.reason)
        end
        set st to state_sync_table(st, seekres.table)
        give back ok_out(st, seekres.offset)
    end

    to sys_dup(st, args)
        set oldfd to args[0]
        set dup_calls_try to SimFdTable.counter_try_inc(st.dup_calls)
        if dup_calls_try.ok is no then
            give back err_out(st, EINVAL, dup_calls_try.reason)
        end
        set st.dup_calls to dup_calls_try.value
        set res to SimFdTable.table_dup(st.fd_table, oldfd)
        if res.ok is no then
            if res.errno is 0 then
                give back err_out(st, EBADF, res.reason)
            end
            give back err_out(st, res.errno, res.reason)
        end
        set st to state_sync_table(st, res.table)
        give back ok_out(st, res.fd)
    end

    to sys_dup2(st, args)
        set oldfd to args[0]
        set newfd to args[1]
        set dup2_calls_try to SimFdTable.counter_try_inc(st.dup2_calls)
        if dup2_calls_try.ok is no then
            give back err_out(st, EINVAL, dup2_calls_try.reason)
        end
        set st.dup2_calls to dup2_calls_try.value
        set res to SimFdTable.table_dup2(st.fd_table, oldfd, newfd)
        if res.ok is no then
            if res.errno is 0 then
                give back err_out(st, EBADF, res.reason)
            end
            give back err_out(st, res.errno, res.reason)
        end
        set st to state_sync_table(st, res.table)
        give back ok_out(st, res.fd)
    end

    to sys_dup3(st, args)
        set oldfd to args[0]
        set newfd to args[1]
        set dflags to args[2]
        set dup3_calls_try to SimFdTable.counter_try_inc(st.dup3_calls)
        if dup3_calls_try.ok is no then
            give back err_out(st, EINVAL, dup3_calls_try.reason)
        end
        set st.dup3_calls to dup3_calls_try.value
        set res to SimFdTable.table_dup3(st.fd_table, oldfd, newfd, dflags)
        if res.ok is no then
            if res.errno is 0 then
                give back err_out(st, EBADF, res.reason)
            end
            give back err_out(st, res.errno, res.reason)
        end
        set st to state_sync_table(st, res.table)
        give back ok_out(st, res.fd)
    end

    to sys_fcntl(st, args)
        set fd to args[0]
        set cmd to args[1]
        set arg to args[2]
        set fcntl_calls_try to SimFdTable.counter_try_inc(st.fcntl_calls)
        if fcntl_calls_try.ok is no then
            give back err_out(st, EINVAL, fcntl_calls_try.reason)
        end
        set st.fcntl_calls to fcntl_calls_try.value
        if cmd is F_DUPFD then
            set res to SimFdTable.table_dup_min(st.fd_table, fd, arg)
            if res.ok is no then
                if res.errno is 0 then
                    give back err_out(st, EBADF, res.reason)
                end
                give back err_out(st, res.errno, res.reason)
            end
            set st to state_sync_table(st, res.table)
            give back ok_out(st, res.fd)
        else if cmd is F_DUPFD_CLOEXEC then
            set res to SimFdTable.table_dup_min_flags(st.fd_table, fd, arg, O_CLOEXEC)
            if res.ok is no then
                if res.errno is 0 then
                    give back err_out(st, EBADF, res.reason)
                end
                give back err_out(st, res.errno, res.reason)
            end
            set st to state_sync_table(st, res.table)
            give back ok_out(st, res.fd)
        else if cmd is F_GETFD then
            set got to SimFdTable.table_get(st.fd_table, fd)
            if got.ok is no then
                if got.errno is 0 then
                    give back err_out(st, EBADF, got.reason)
                end
                give back err_out(st, got.errno, got.reason)
            end
            set bits to 0
            if got.slot.cloexec is yes then
                set bits to FD_CLOEXEC
            end
            give back ok_out(st, bits)
        else if cmd is F_SETFD then
            if SimFdTable.is_whole_number(arg) is no then
                give back err_out(st, EINVAL, "bad_args")
            end
            if arg < 0 or arg > FD_CLOEXEC then
                give back err_out(st, EINVAL, "bad_args")
            end
            if arg is not 0 and arg is not FD_CLOEXEC then
                give back err_out(st, EINVAL, "bad_args")
            end
            set clo to no
            if arg is FD_CLOEXEC then
                set clo to yes
            end
            set res to SimFdTable.table_set_cloexec(st.fd_table, fd, clo)
            if res.ok is no then
                if res.errno is 0 then
                    give back err_out(st, EBADF, res.reason)
                end
                give back err_out(st, res.errno, res.reason)
            end
            set st to state_sync_table(st, res.table)
            give back ok_out(st, 0)
        else if cmd is F_GETFL then
            set got to SimFdTable.table_get(st.fd_table, fd)
            if got.ok is no then
                if got.errno is 0 then
                    give back err_out(st, EBADF, got.reason)
                end
                give back err_out(st, got.errno, got.reason)
            end
            give back ok_out(st, got.ofd.flags)
        else if cmd is F_SETFL then
            if SimFdTable.is_whole_number(arg) is no then
                give back err_out(st, EINVAL, "bad_flags")
            end
            if arg < 0 or arg > 1048575 then
                give back err_out(st, EINVAL, "bad_flags")
            end
            set fmode to access_mode(arg)
            if fmode is 3 then
                give back err_out(st, EINVAL, "bad_flags")
            end
            set extra to arg - fmode
            if extra is not 0 and extra is not O_APPEND then
                give back err_out(st, EINVAL, "bad_flags")
            end
            set status to 0
            if extra is O_APPEND then
                set status to O_APPEND
            end
            set res to SimFdTable.table_set_status_flags(st.fd_table, fd, status)
            if res.ok is no then
                if res.errno is 0 then
                    give back err_out(st, EBADF, res.reason)
                end
                give back err_out(st, res.errno, res.reason)
            end
            set st to state_sync_table(st, res.table)
            give back ok_out(st, 0)
        end
        give back err_out(st, EINVAL, "bad_cmd")
    end

    to sys_exec(st, args)
        set exec_calls_try to SimFdTable.counter_try_inc(st.exec_calls)
        if exec_calls_try.ok is no then
            give back err_out(st, EINVAL, exec_calls_try.reason)
        end
        set sweep to SimFdTable.table_sweep_cloexec(st.fd_table)
        if sweep.ok is no then
            set st.exec_calls to exec_calls_try.value
            if sweep.errno is 0 then
                give back err_out(st, EINVAL, sweep.reason)
            end
            give back err_out(st, sweep.errno, sweep.reason)
        end
        set closed_fds_try to SimFdTable.counter_try_add(st.closed_fds, sweep.closed)
        if closed_fds_try.ok is no then
            give back err_out(st, EINVAL, closed_fds_try.reason)
        end
        set st.exec_calls to exec_calls_try.value
        set st.exec_closed to sweep.closed
        set st.closed_fds to closed_fds_try.value
        set st to state_sync_table(st, sweep.table)
        give back ok_out(st, 0)
    end

    to sys_brk(t066_state, t066_args)
        set t066_addr to t066_args[0]
        set t066_brk_calls_try to SimFdTable.counter_try_inc(t066_state.brk_calls)
        if t066_brk_calls_try.ok is no then
            give back err_out(t066_state, EINVAL, t066_brk_calls_try.reason)
        end
        set t066_state.brk_calls to t066_brk_calls_try.value
        if t066_addr is 0 then
            give back ok_out(t066_state, t066_state.program_break)
        end
        if t066_addr < USER_BASE or t066_addr > USER_LIMIT then
            give back err_out(t066_state, ENOMEM, "outside_user")
        end
        set t066_state.program_break to t066_addr
        give back ok_out(t066_state, t066_addr)
    end

    to sys_getpid(t067_state, t067_args)
        set t067_getpid_calls_try to SimFdTable.counter_try_inc(t067_state.getpid_calls)
        if t067_getpid_calls_try.ok is no then
            give back err_out(t067_state, EINVAL, t067_getpid_calls_try.reason)
        end
        set t067_state.getpid_calls to t067_getpid_calls_try.value
        give back ok_out(t067_state, t067_state.pid)
    end

    to sys_gettid(t068_state, t068_args)
        set t068_gettid_calls_try to SimFdTable.counter_try_inc(t068_state.gettid_calls)
        if t068_gettid_calls_try.ok is no then
            give back err_out(t068_state, EINVAL, t068_gettid_calls_try.reason)
        end
        set t068_state.gettid_calls to t068_gettid_calls_try.value
        give back ok_out(t068_state, t068_state.tid)
    end

    to sys_uname(t069_state, t069_args)
        set t069_addr to t069_args[0]
        set t069_len to t069_args[1]
        set t069_uname_calls_try to SimFdTable.counter_try_inc(t069_state.uname_calls)
        if t069_uname_calls_try.ok is no then
            give back err_out(t069_state, EINVAL, t069_uname_calls_try.reason)
        end
        set t069_state.uname_calls to t069_uname_calls_try.value
        if t069_len < 0 then
            give back err_out(t069_state, EINVAL, "bad_length")
        end
        if t069_len is 0 then
            give back ok_out(t069_state, 0)
        end
        set t069_bytes to bytes_from_text(UTS_STRING)
        set t069_take to t069_len
        if t069_take > length(t069_bytes) then
            set t069_take to length(t069_bytes)
        end
        set t069_slice to list_slice(t069_bytes, 0, t069_take)
        set t069_written to mem_write(t069_state.memory, t069_addr, t069_slice)
        set t069_state.memory to t069_written.memory
        if t069_written.ok is no then
            give back err_out(t069_state, EFAULT, t069_written.reason)
        end
        give back ok_out(t069_state, t069_take)
    end

    to sys_yield(t070_state, t070_args)
        set t070_yields_try to SimFdTable.counter_try_inc(t070_state.yields)
        if t070_yields_try.ok is no then
            give back err_out(t070_state, EINVAL, t070_yields_try.reason)
        end
        set t070_yield_calls_try to SimFdTable.counter_try_inc(t070_state.yield_calls)
        if t070_yield_calls_try.ok is no then
            give back err_out(t070_state, EINVAL, t070_yield_calls_try.reason)
        end
        set t070_state.yields to t070_yields_try.value
        set t070_state.yield_calls to t070_yield_calls_try.value
        give back ok_out(t070_state, 0)
    end

    to sys_mmap(t071_state, t071_args)
        set t071_addr to t071_args[0]
        set t071_len to t071_args[1]
        set t071_prot to t071_args[2]
        set t071_mmap_calls_try to SimFdTable.counter_try_inc(t071_state.mmap_calls)
        if t071_mmap_calls_try.ok is no then
            give back err_out(t071_state, EINVAL, t071_mmap_calls_try.reason)
        end
        set t071_state.mmap_calls to t071_mmap_calls_try.value
        if t071_len <= 0 then
            give back err_out(t071_state, EINVAL, "bad_length")
        end
        set t071_size to align_up(t071_len, PAGE_SIZE)
        set t071_base to t071_addr
        if t071_base is 0 then
            set t071_base to t071_state.mmap_next
        end
        if t071_base mod PAGE_SIZE is not 0 then
            set t071_base to align_up(t071_base, PAGE_SIZE)
        end
        set t071_mapped to mem_map(t071_state.memory, t071_base, t071_size, yes, no, "mmap")
        set t071_state.memory to t071_mapped.memory
        if t071_mapped.ok is no then
            give back err_out(t071_state, ENOMEM, t071_mapped.reason)
        end
        if t071_base >= t071_state.mmap_next then
            set t071_state.mmap_next to t071_base + t071_size
        end
        give back ok_out(t071_state, t071_base)
    end

    to sys_munmap(t072_state, t072_args)
        set t072_addr to t072_args[0]
        set t072_len to t072_args[1]
        set t072_munmap_calls_try to SimFdTable.counter_try_inc(t072_state.munmap_calls)
        if t072_munmap_calls_try.ok is no then
            give back err_out(t072_state, EINVAL, t072_munmap_calls_try.reason)
        end
        set t072_state.munmap_calls to t072_munmap_calls_try.value
        if t072_len <= 0 then
            give back err_out(t072_state, EINVAL, "bad_length")
        end
        set t072_unmapped to mem_unmap(t072_state.memory, t072_addr, t072_len)
        set t072_state.memory to t072_unmapped.memory
        if t072_unmapped.ok is no then
            give back err_out(t072_state, EINVAL, t072_unmapped.reason)
        end
        give back ok_out(t072_state, 0)
    end

    to syscall_dispatch(t073_state, t073_number, t073_raw_args)
        set t073_original to t073_state
        set t073_name to syscall_name(t073_number)
        set t073_args to args_normalize(t073_raw_args)
        set t073_syscalls_try to SimFdTable.counter_try_inc(t073_state.syscalls)
        if t073_syscalls_try.ok is no then
            give back dispatch_counter_fail(t073_original, t073_name, t073_number, t073_args, t073_syscalls_try.reason)
        end
        set t073_too_many to no
        if length(t073_raw_args) > MAX_ARGS then
            set t073_too_many to yes
        end
        set t073_unknown_try to nothing
        if t073_too_many is no and t073_name is "" then
            set t073_unknown_try to SimFdTable.counter_try_inc(t073_state.unknown)
            if t073_unknown_try.ok is no then
                give back dispatch_counter_fail(t073_original, t073_name, t073_number, t073_args, t073_unknown_try.reason)
            end
        end
        set t073_index to -1
        set t073_counts_try to nothing
        if t073_too_many is no and t073_name is not "" then
            set t073_index to syscall_number(t073_name)
            if t073_index >= 0 and t073_index < MAX_SYSCALLS then
                set t073_counts_try to SimFdTable.counter_try_inc(t073_state.counts[t073_index])
                if t073_counts_try.ok is no then
                    give back dispatch_counter_fail(t073_original, t073_name, t073_number, t073_args, t073_counts_try.reason)
                end
            end
        end
        set t073_state.syscalls to t073_syscalls_try.value
        set t073_state.last_number to t073_number
        set t073_state.last_argc to length(t073_raw_args)
        if t073_too_many is yes then
            set t073_out to err_out(t073_state, EINVAL, "too_many_args")
        else if t073_name is "" then
            set t073_state.unknown to t073_unknown_try.value
            set t073_out to err_out(t073_state, ENOSYS, "unknown_syscall")
        else
            if t073_counts_try is not nothing then
                set t073_counts to t073_state.counts
                set t073_counts to list_set(t073_counts, t073_index, t073_counts_try.value)
                set t073_state.counts to t073_counts
            end
            if t073_name is "exit" then
                set t073_out to sys_exit(t073_state, t073_args)
            else if t073_name is "write" then
                set t073_out to sys_write(t073_state, t073_args)
            else if t073_name is "read" then
                set t073_out to sys_read(t073_state, t073_args)
            else if t073_name is "open" then
                set t073_out to sys_open(t073_state, t073_args)
            else if t073_name is "close" then
                set t073_out to sys_close(t073_state, t073_args)
            else if t073_name is "brk" then
                set t073_out to sys_brk(t073_state, t073_args)
            else if t073_name is "getpid" then
                set t073_out to sys_getpid(t073_state, t073_args)
            else if t073_name is "gettid" then
                set t073_out to sys_gettid(t073_state, t073_args)
            else if t073_name is "uname" then
                set t073_out to sys_uname(t073_state, t073_args)
            else if t073_name is "yield" then
                set t073_out to sys_yield(t073_state, t073_args)
            else if t073_name is "mmap" then
                set t073_out to sys_mmap(t073_state, t073_args)
            else if t073_name is "munmap" then
                set t073_out to sys_munmap(t073_state, t073_args)
            else if t073_name is "lseek" then
                set t073_out to sys_lseek(t073_state, t073_args)
            else if t073_name is "dup" then
                set t073_out to sys_dup(t073_state, t073_args)
            else if t073_name is "dup2" then
                set t073_out to sys_dup2(t073_state, t073_args)
            else if t073_name is "dup3" then
                set t073_out to sys_dup3(t073_state, t073_args)
            else if t073_name is "fcntl" then
                set t073_out to sys_fcntl(t073_state, t073_args)
            else if t073_name is "exec" then
                set t073_out to sys_exec(t073_state, t073_args)
            else
                set t073_out to err_out(t073_state, ENOSYS, "unimplemented")
            end
        end
        set t073_state to t073_out.state
        if length(t073_state.audit) >= MAX_BYTES then
            give back dispatch_counter_fail(t073_original, t073_name, t073_number, t073_args, "counter_overflow")
        end
        set t073_errors_try to nothing
        set t073_errno_try to nothing
        if t073_out.errno is not 0 then
            set t073_errors_try to SimFdTable.counter_try_inc(t073_state.errors)
            if t073_errors_try.ok is no then
                give back dispatch_counter_fail(t073_original, t073_name, t073_number, t073_args, t073_errors_try.reason)
            end
            if t073_out.errno >= 0 and t073_out.errno < length(t073_state.errno_counts) then
                set t073_errno_try to SimFdTable.counter_try_inc(t073_state.errno_counts[t073_out.errno])
                if t073_errno_try.ok is no then
                    give back dispatch_counter_fail(t073_original, t073_name, t073_number, t073_args, t073_errno_try.reason)
                end
            end
            if length(t073_state.errno_log) >= MAX_BYTES then
                give back dispatch_counter_fail(t073_original, t073_name, t073_number, t073_args, "counter_overflow")
            end
        end
        if t073_out.errno is not 0 then
            set t073_state.errors to t073_errors_try.value
            if t073_errno_try is not nothing then
                set t073_errnos to t073_state.errno_counts
                set t073_errnos to list_set(t073_errnos, t073_out.errno, t073_errno_try.value)
                set t073_state.errno_counts to t073_errnos
            end
            set t073_state.errno_log to push(t073_state.errno_log, {
                code: t073_out.errno,
                name: errno_name(t073_out.errno)
            })
        end
        set t073_state.last_name to t073_name
        set t073_state.last_result to t073_out.result
        set t073_state.last_errno to t073_out.errno
        set t073_state.audit to push(t073_state.audit, {
            seq: t073_state.syscalls,
            pid: t073_state.pid,
            number: t073_number,
            name: t073_name,
            args: t073_args,
            result: t073_out.result,
            errno: t073_out.errno,
            reason: t073_out.reason
        })
        give back {
            ok: t073_out.ok,
            state: t073_state,
            result: t073_out.result,
            errno: t073_out.errno,
            reason: t073_out.reason,
            name: t073_name,
            number: t073_number,
            args: t073_args
        }
    end

    to syscall_invoke(t074_state, t074_number, t074_args)
        set t074_out to syscall_dispatch(t074_state, t074_number, t074_args)
        give back {
            ok: t074_out.ok,
            state: t074_out.state,
            result: t074_out.result,
            errno: t074_out.errno,
            reason: t074_out.reason,
            name: t074_out.name,
            number: t074_out.number,
            args: t074_out.args
        }
    end

    to syscall_entry(t075_state, t075_frame)
        set t075_original_state to t075_state
        set t075_original_frame to t075_frame
        set t075_entries_try to SimFdTable.counter_try_inc(t075_state.entries)
        if t075_entries_try.ok is no then
            give back entry_counter_fail(t075_original_state, t075_original_frame, t075_entries_try.reason)
        end
        set t075_state.entries to t075_entries_try.value
        if t075_state.state is STATE_EXITED then
            set t075_denied_try to SimFdTable.counter_try_inc(t075_state.denied)
            if t075_denied_try.ok is no then
                give back entry_counter_fail(t075_original_state, t075_original_frame, t075_denied_try.reason)
            end
            set t075_state.denied to t075_denied_try.value
            set t075_frame to frame_set_result(t075_frame, -EPERM)
            give back {
                ok: no,
                state: t075_state,
                frame: t075_frame,
                result: -EPERM,
                errno: EPERM,
                number: -1,
                name: "",
                reason: "exited"
            }
        end
        if t075_frame.vector is not SYSCALL_VECTOR then
            set t075_faults_try to SimFdTable.counter_try_inc(t075_state.faults)
            if t075_faults_try.ok is no then
                give back entry_counter_fail(t075_original_state, t075_original_frame, t075_faults_try.reason)
            end
            set t075_state.faults to t075_faults_try.value
            set t075_frame to frame_set_result(t075_frame, -EINVAL)
            give back {
                ok: no,
                state: t075_state,
                frame: t075_frame,
                result: -EINVAL,
                errno: EINVAL,
                number: -1,
                name: "",
                reason: "bad_vector"
            }
        end
        if t075_frame.cpl is not 3 then
            set t075_denied_try to SimFdTable.counter_try_inc(t075_state.denied)
            if t075_denied_try.ok is no then
                give back entry_counter_fail(t075_original_state, t075_original_frame, t075_denied_try.reason)
            end
            set t075_state.denied to t075_denied_try.value
            set t075_frame to frame_set_result(t075_frame, -EPERM)
            set t075_frame to frame_advance(t075_frame, SYSCALL_INSN_LEN)
            give back {
                ok: no,
                state: t075_state,
                frame: t075_frame,
                result: -EPERM,
                errno: EPERM,
                number: -1,
                name: "",
                reason: "privilege"
            }
        end
        set t075_number to frame_number(t075_frame)
        set t075_args to frame_args(t075_frame)
        set t075_out to syscall_dispatch(t075_state, t075_number, t075_args)
        set t075_state to t075_out.state
        set t075_frame to frame_set_result(t075_frame, t075_out.result)
        set t075_frame to frame_advance(t075_frame, SYSCALL_INSN_LEN)
        set t075_returns_try to SimFdTable.counter_try_inc(t075_state.returns)
        if t075_returns_try.ok is no then
            give back entry_counter_fail(t075_original_state, t075_original_frame, t075_returns_try.reason)
        end
        set t075_state.returns to t075_returns_try.value
        give back {
            ok: t075_out.ok,
            state: t075_state,
            frame: t075_frame,
            result: t075_out.result,
            errno: t075_out.errno,
            number: t075_number,
            name: t075_out.name,
            args: t075_out.args,
            reason: t075_out.reason
        }
    end

    to syscall_count(t076_state, t076_number)
        if t076_number < 0 or t076_number >= length(t076_state.counts) then
            give back 0
        end
        give back t076_state.counts[t076_number]
    end

    to errno_count(t077_state, t077_code)
        if t077_code < 0 or t077_code >= length(t077_state.errno_counts) then
            give back 0
        end
        give back t077_state.errno_counts[t077_code]
    end

    to audit_last(t078_state)
        if length(t078_state.audit) is 0 then
            give back nothing
        end
        give back t078_state.audit[length(t078_state.audit) - 1]
    end

    to syscall_stats(t079_state)
        give back {
            abi_version: t079_state.abi_version,
            pid: t079_state.pid,
            tid: t079_state.tid,
            state: t079_state.state,
            exit_code: t079_state.exit_code,
            entries: t079_state.entries,
            syscalls: t079_state.syscalls,
            returns: t079_state.returns,
            errors: t079_state.errors,
            unknown: t079_state.unknown,
            denied: t079_state.denied,
            faults: t079_state.faults,
            yields: t079_state.yields,
            exits: t079_state.exits,
            last_number: t079_state.last_number,
            last_name: t079_state.last_name,
            last_result: t079_state.last_result,
            last_errno: t079_state.last_errno,
            last_argc: t079_state.last_argc,
            audit: length(t079_state.audit),
            console_out: t079_state.console_out,
            read_bytes: t079_state.read_bytes,
            write_bytes: t079_state.write_bytes,
            open_calls: t079_state.open_calls,
            close_calls: t079_state.close_calls,
            closed_fds: t079_state.closed_fds,
            memory_regions: mem_count(t079_state.memory),
            memory_faults: t079_state.memory.faults,
            program_break: t079_state.program_break,
            mmap_next: t079_state.mmap_next
        }
    end

    to entry(t080_state, t080_frame)
        give back syscall_entry(t080_state, t080_frame)
    end

    to enter(t081_state, t081_frame)
        give back syscall_entry(t081_state, t081_frame)
    end

    to trap_entry(t082_state, t082_frame)
        give back syscall_entry(t082_state, t082_frame)
    end

    to invoke(t083_state, t083_number, t083_args)
        give back syscall_invoke(t083_state, t083_number, t083_args)
    end

    to dispatch(t084_state, t084_number, t084_args)
        give back syscall_dispatch(t084_state, t084_number, t084_args)
    end

    to call(t085_state, t085_number, t085_args)
        give back syscall_invoke(t085_state, t085_number, t085_args)
    end

    to syscall(t086_state, t086_number, t086_args)
        give back syscall_invoke(t086_state, t086_number, t086_args)
    end

    to stats(t087_state)
        give back syscall_stats(t087_state)
    end

    to frame_result(t088_frame)
        give back frame_number(t088_frame)
    end

    to exec_sweep(st)
        give back sys_exec(st, [])
    end

    to exec_cloexec_sweep(st)
        give back sys_exec(st, [])
    end

    export all
end
