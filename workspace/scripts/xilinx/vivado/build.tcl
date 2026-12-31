# Vivado build entry point.
#
# Usage:
#   vivado -mode batch -source build.tcl -tclargs <project.tcl> [key=value ...] [step ...]
#
# Steps: proj synth par. proj always recreates the project. synth and par
#        create it only if it does not exist. No step runs synth and par.
# Keys:  build_dir=<path>  Vivado project directory. Default: <make directory>/build
#        stamp=<string>     Time stamp for exported log names. Default: current time.
#
# See project_build.mk for the Makefile front end.

# Hide the board store warnings. The installed devices do not cover every board.
set_msg_config -id {Board 49-26} -suppress

set core_dir [file dirname [file normalize [info script]]]
set repo_dir [file normalize [file join $core_dir .. .. .. ..]]

source [file join $core_dir lib util.tcl]
source [file join $core_dir lib defaults.tcl]
source [file join $core_dir lib proj.tcl]
source [file join $core_dir lib synth.tcl]
source [file join $core_dir lib par.tcl]
source [file join $core_dir lib export.tcl]

proc parse_args {} {
    global argv project_tcl steps arg_opts

    set project_tcl ""
    set steps {}
    array set arg_opts {}
    foreach a $argv {
        if {[regexp {^(build_dir|stamp)=(.*)$} $a -> k v]} {
            set arg_opts($k) $v
        } elseif {$a in {proj synth par}} {
            lappend steps $a
        } elseif {$project_tcl eq ""} {
            set project_tcl [file normalize $a]
        } else {
            build_error "unknown argument: $a"
        }
    }
    if {$project_tcl eq ""} {
        build_error "usage: build.tcl <project.tcl> \[build_dir=<path>\] \[proj|synth|par ...\]"
    }
    if {![file exists $project_tcl]} {
        build_error "project file not found: $project_tcl"
    }
    if {[llength $steps] == 0} {
        set steps {synth par}
    }
}

# Source the project file and resolve all paths.
proc load_project {} {
    global project_tcl proj_dir repo_dir arg_opts stamp
    global proj_name part top srcs xdc ip bd
    global build_dir export_dir proj_path xpr_path

    # Run the project file at global scope so its variables persist.
    uplevel #0 [list source $project_tcl]
    set proj_dir [file dirname $project_tcl]

    foreach v {proj_name part top srcs xdc} {
        if {![info exists $v] || [set $v] eq ""} {
            build_error "project file must set \"$v\""
        }
    }

    set srcs [resolve_paths $proj_dir $srcs]
    set xdc  [resolve_paths $proj_dir $xdc]
    set ip   [resolve_paths $proj_dir $ip]
    require_files "source" $srcs
    require_files "constraint" $xdc
    require_files "IP" $ip
    if {$bd ne ""} {
        set bd [resolve_path $proj_dir $bd]
        require_files "block design" $bd
    }

    if {[info exists arg_opts(build_dir)]} {
        set build_dir [resolve_path [pwd] $arg_opts(build_dir)]
    } elseif {$build_dir ne ""} {
        set build_dir [resolve_path $proj_dir $build_dir]
    } else {
        set build_dir [file join $proj_dir build]
    }
    if {$export_dir ne ""} {
        set export_dir [resolve_path $proj_dir $export_dir]
    } else {
        set export_dir [file join $repo_dir export $proj_name]
    }
    if {[info exists arg_opts(stamp)]} {
        set stamp $arg_opts(stamp)
    } else {
        set stamp [clock format [clock seconds] -format %Y%m%d_%H%M%S]
    }

    set proj_path [file join $build_dir $proj_name]
    set xpr_path  [file join $proj_path $proj_name.xpr]
}

proc print_options {} {
    global project_tcl steps proj_name part top srcs xdc ip bd generics xdc_vars jobs
    global target_language synth_strategy impl_strategy synth_props impl_props
    global bitstream_props par_to_step build_dir export_dir

    log_info "project file     : $project_tcl"
    log_info "steps            : $steps"
    log_info "vivado version   : [version -short]"
    foreach v {proj_name part top bd generics xdc_vars target_language jobs
               synth_strategy impl_strategy synth_props impl_props
               bitstream_props par_to_step build_dir export_dir} {
        log_info [format "%-16s : %s" $v [set $v]]
    }
    log_info "sources          : [llength $srcs] file(s)"
    log_info "constraints      : [llength $xdc] file(s)"
    log_info "ip               : [llength $ip] file(s)"
}

proc run_steps {} {
    global steps xpr_path build_dir export_dir

    file mkdir $build_dir
    # Let the Makefile find the project and export directory.
    foreach {name value} [list xpr_path.txt $xpr_path export_dir.txt $export_dir] {
        set fh [open [file join $build_dir $name] w]
        puts $fh $value
        close $fh
    }

    if {"proj" in $steps || ![file exists $xpr_path]} {
        proj_create
    } else {
        log_info "Opening project $xpr_path"
        open_project $xpr_path
    }
    if {"synth" in $steps} {
        synth_run
    }
    if {"par" in $steps} {
        par_run
    }
}

set ran_runs {}
set rc 0
if {[catch {
    parse_args
    load_project
    print_options
    run_steps
} err]} {
    puts "ERROR: $err"
    set rc 1
}

# Export what exists, even after a failure.
if {[info exists proj_path]} {
    if {[catch {export_all} err]} {
        puts "ERROR: export failed: $err"
        set rc 1
    }
}

exit $rc
