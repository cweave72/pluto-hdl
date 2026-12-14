# Run synthesis.

proc synth_run {} {
    global jobs ran_runs

    log_info "Running synthesis"
    lappend ran_runs synth_1
    reset_run synth_1
    launch_runs synth_1 -jobs $jobs
    wait_on_run synth_1
    check_run synth_1
}
