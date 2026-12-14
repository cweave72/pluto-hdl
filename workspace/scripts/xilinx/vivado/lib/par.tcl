# Run implementation and write the hardware handoff file.

proc par_run {} {
    global jobs par_to_step ran_runs

    log_info "Running implementation to step $par_to_step"
    lappend ran_runs impl_1
    reset_run impl_1
    launch_runs impl_1 -to_step $par_to_step -jobs $jobs
    wait_on_run impl_1
    check_run impl_1

    if {$par_to_step eq "write_bitstream"} {
        open_run impl_1
        par_write_handoff
    }
}

# Vivado 2019.2 and later write an XSA. Earlier versions write an HDF.
proc par_write_handoff {} {
    global build_dir proj_name proj_path top

    if {[vivado_version_ge 2019 2]} {
        set file [file join $build_dir $proj_name.xsa]
        log_info "Writing $file"
        write_hw_platform -fixed -include_bit -force $file
    } else {
        set sysdef [file join $proj_path $proj_name.runs impl_1 $top.sysdef]
        set file [file join $build_dir $proj_name.hdf]
        if {![file exists $sysdef]} {
            build_error "sysdef not found: $sysdef"
        }
        log_info "Copying $sysdef to $file"
        file copy -force $sysdef $file
    }
}
