# Helper procedures shared by all build scripts.

proc log_info {msg} {
    puts "BUILD: $msg"
}

# Raise an error. build.tcl catches it, exports artifacts and exits non-zero.
proc build_error {msg} {
    error "BUILD ERROR: $msg"
}

# Return an absolute, normalized path. Relative paths start at $base.
proc resolve_path {base path} {
    if {[file pathtype $path] eq "absolute"} {
        return [file normalize $path]
    }
    return [file normalize [file join $base $path]]
}

# Return the list of resolved paths.
proc resolve_paths {base paths} {
    set result {}
    foreach p $paths {
        lappend result [resolve_path $base $p]
    }
    return $result
}

# Stop if a listed file does not exist.
proc require_files {what files} {
    foreach f $files {
        if {![file exists $f]} {
            build_error "$what file not found: $f"
        }
    }
}

# Return 1 if the Vivado version is at or after YEAR.MINOR.
proc vivado_version_ge {year minor} {
    set parts [split [version -short] .]
    set y [lindex $parts 0]
    set m [lindex $parts 1]
    if {$y > $year} {
        return 1
    }
    if {$y == $year && $m >= $minor} {
        return 1
    }
    return 0
}

# Stop if a run did not reach 100 percent.
proc check_run {run_name} {
    set run [get_runs $run_name]
    set progress [get_property PROGRESS $run]
    set status [get_property STATUS $run]
    log_info "$run_name status: $status ($progress)"
    if {$progress ne "100%"} {
        build_error "run $run_name failed: $status"
    }
}
