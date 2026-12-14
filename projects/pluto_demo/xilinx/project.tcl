# Project inputs for pluto_demo. Paths are relative to this file.
# Core scripts: workspace/scripts/xilinx/vivado

set proj_name "pluto_demo"
set part      "xc7z010clg225-1"
set top       "pluto_demo_top"

set srcs {
    ../src/pluto_demo_top.vhd
}

set xdc {
    design_constr.xdc
}

# Block design exported with write_bd_tcl.
set bd "system_bd.tcl"

# Top-level generics, NAME=VALUE.
set generics {
    DATACLK_FREQ_HZ=61440000
}

# Optional overrides. See workspace/scripts/xilinx/vivado/lib/defaults.tcl.
# set jobs 8
# set impl_props {STEPS.PLACE_DESIGN.ARGS.DIRECTIVE Explore}
