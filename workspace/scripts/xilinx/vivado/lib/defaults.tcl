# Default values for optional project variables.
# build.tcl sources this file before the project file.
# A project file replaces any default by setting the same variable.

set bd                ""
set ip                {}
set generics          {}
set xdc_vars          {}
set target_language   VHDL
set jobs              4
set synth_strategy    "Vivado Synthesis Defaults"
set impl_strategy     "Vivado Implementation Defaults"
set synth_props       {}
set impl_props        {}
set bitstream_props   {BITSTREAM.GENERAL.COMPRESS TRUE}
set par_to_step       write_bitstream
set build_dir         ""
set export_dir        ""
