import SimFdTable

// Test-only fault injection hook. Production callers import only the narrow
// syscall-facing surface exported by SimFdTable; this module is linked into
// modules/ only for the test harness path and is never imported by production
// code. It relies on pure table inspection/copy predicates and never exposes
// a production fault-injection or raw state-mutation entry point.
module SimFdTableTestHooks
    to table_fault_inject(fv_tbl, fv_point)
        if SimFdTable.is_fd_table(fv_tbl) is no then
            give back {ok: no, table: fv_tbl, reason: "bad_table", errno: EINVAL}
        end
        if SimFdTable.table_is_view(fv_tbl) is yes then
            give back {ok: no, table: fv_tbl, reason: "stale_snapshot", errno: EACCES}
        end
        if SimFdTable.table_generation_saturated(fv_tbl) is yes then
            give back {ok: no, table: fv_tbl, reason: "generation_exhausted", errno: EINVAL}
        end
        set fv_out to SimFdTable.table_view(fv_tbl)
        set fv_out.view to no
        if is_text(fv_point) is no then
            give back {ok: no, table: fv_out, reason: "bad_fault", errno: EINVAL}
        end
        if length(fv_point) <= 0 or length(fv_point) > 64 then
            give back {ok: no, table: fv_out, reason: "bad_fault", errno: EINVAL}
        end
        if fv_point is "install_preflight" then
            set fv_point_ok to yes
        else if fv_point is "install_slot_inc" then
            set fv_point_ok to yes
        else if fv_point is "install_old_dec" then
            set fv_point_ok to yes
        else if fv_point is "ref_inc_overflow" then
            set fv_point_ok to yes
        else if fv_point is "slot_ref_inc_overflow" then
            set fv_point_ok to yes
        else if fv_point is "add_ofd_fail" then
            set fv_point_ok to yes
        else if fv_point is "open_install_fail" then
            set fv_point_ok to yes
        else if fv_point is "sweep_close_partial_fail" then
            set fv_point_ok to yes
        else
            set fv_point_ok to no
        end
        if fv_point_ok is no then
            give back {ok: no, table: fv_out, reason: "bad_fault", errno: EINVAL}
        end
        set fv_out.fault_next to fv_point
        set fv_out.generation to fv_out.generation + 1
        give back {ok: yes, table: fv_out, reason: "ok", errno: 0}
    end

    export table_fault_inject
end
