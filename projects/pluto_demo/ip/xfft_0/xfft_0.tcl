package require yaml
set part "xc7z010clg225-1"

set config [yaml::yaml2dict -file [pwd]/config.yaml]
set name [dict get $config name]

create_project -in_memory -part $part
set_property target_language VHDL [current_project]
set_property simulator_language VHDL [current_project]

create_ip -name xfft -vendor xilinx.com -library ip -version 9.1 \
	-module_name $name -dir [pwd]

set props [list]
dict for {key value} [dict get $config options] {
	lappend props CONFIG.$key $value
}

set_property -dict $props [get_ips $name]
generate_target {instantiation_template} [get_ips $name]
