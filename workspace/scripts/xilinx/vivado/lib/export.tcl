# Copy build artifacts and run logs to the export directory.
# Export layout:
#   <export_dir>/                 .bit, .xsa or .hdf
#   <export_dir>/dcp/             post-synthesis and post-route checkpoints
#   <export_dir>/reports/synth/   synthesis reports
#   <export_dir>/reports/impl/    implementation reports
#   <export_dir>/logs/            time-stamped logs

proc export_copy {pattern dest {prefix ""}} {
    file mkdir $dest
    foreach f [glob -nocomplain $pattern] {
        file copy -force $f [file join $dest $prefix[file tail $f]]
    }
}

proc export_all {} {
    global build_dir export_dir proj_name proj_path stamp ran_runs

    set runs_dir [file join $proj_path $proj_name.runs]
    file mkdir $export_dir
    log_info "Exporting to $export_dir"

    # Artifacts exist only if the matching run completed at some time.
    export_copy [file join $runs_dir impl_1 *.bit] $export_dir
    export_copy [file join $build_dir $proj_name.xsa] $export_dir
    export_copy [file join $build_dir $proj_name.hdf] $export_dir
    export_copy [file join $runs_dir synth_1 *.dcp] [file join $export_dir dcp]
    export_copy [file join $runs_dir impl_1 *_routed.dcp] [file join $export_dir dcp]
    export_copy [file join $runs_dir synth_1 *.rpt] [file join $export_dir reports synth]
    export_copy [file join $runs_dir impl_1 *.rpt] [file join $export_dir reports impl]

    # Run logs. Copy only the runs that this invocation started.
    set logs_dir [file join $export_dir logs]
    foreach run $ran_runs {
        set label [string map {synth_1 synth impl_1 impl} $run]
        export_copy [file join $runs_dir $run runme.log] $logs_dir ${stamp}_${label}_
    }
}
