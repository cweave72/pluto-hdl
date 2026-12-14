# pluto_demo

This directory shows the layout of a project. For the build flow and the full variable list, see the repository `README.md`.

## Directory structure

```
projects/pluto_demo/
|-- README.md
|-- src/
|   `-- pluto_demo_top.vhd      project HDL
`-- xilinx/
    |-- project.tcl             build inputs
    |-- design_constr.xdc       pins and I/O standards
    |-- timing_constr.xdc       clocks and timing
    `-- system_bd.tcl           block design, exported with write_bd_tcl
```

The Makefile is not in this directory. It is in `workspace/projects/pluto_demo/`, with the build directory.

| Directory | Content                                                                            |
| --------- | ---------------------------------------------------------------------------------- |
| `src/`    | HDL that belongs to this project. Shared modules come from `deps/common-vhdl`.     |
| `xilinx/` | Vivado input files. Vivado-specific files only. The repository has no `.xpr` file. |

## Input files

| File                | Type          | Purpose                                                              |
| ------------------- | ------------- | -------------------------------------------------------------------- |
| `project.tcl`       | Tcl variables | Lists everything the build needs. The core scripts source it.        |
| `design_constr.xdc` | XDC           | Pin locations and I/O standards.                                     |
| `timing_constr.xdc` | XDC           | Clock and timing constraints.                                        |
| `system_bd.tcl`     | Tcl script    | Creates the block design. Export it from Vivado with `write_bd_tcl`. |

## project.tcl

`project.tcl` only sets variables. It has no Vivado commands. Paths are relative to the file.

| Section      | Variables                  | Content                                                                  |
| ------------ | -------------------------- | ------------------------------------------------------------------------ |
| Identity     | `proj_name`, `part`, `top` | Project name, FPGA part and top-level entity.                            |
| Sources      | `srcs`                     | HDL files, in library `work`. Shared files use a path into `deps/`.      |
| Constraints  | `xdc`, `xdc_vars`          | XDC files, and variables that the XDC files can use.                     |
| Block design | `bd`                       | Block design script.                                                     |
| Generics     | `generics`                 | Top-level generics, as `NAME=VALUE`.                                     |
| Overrides    | `jobs`, `impl_props`, ...  | Optional. Commented out in this project. Defaults are in `defaults.tcl`. |

The file defines a value once and uses it twice. `dataclk_freq_hz` sets the top-level generic and the timing constraint:

```
set dataclk_freq_hz 30720000

set xdc_vars [dict create DATACLK_FREQ_HZ $dataclk_freq_hz]
set generics [list DATACLK_FREQ_HZ=$dataclk_freq_hz]
```

`timing_constr.xdc` reads `$DATACLK_FREQ_HZ`. The build writes the `xdc_vars` entries to `build/xdc_vars.xdc`. Vivado reads that file before the other XDC files.

## Source path convention

`project.tcl` sets `common` to the `common-vhdl` path. Each entry in `srcs` starts with `$common`. Project files use `../src/`.

List a module with its dependencies. The list is not in compile order. Vivado finds the order.

## Block design

`system_bd.tcl` is a Tcl script that Vivado exports. To change the block design:

1. Open a Vivado project with the block design.
2. Edit the design in the GUI.
3. Run `write_bd_tcl` to export the script.
4. Replace `xilinx/system_bd.tcl`.
5. Run `make proj`.

The script has a Vivado version check. Export it with the Vivado version that you build with.

The build generates the VHDL wrapper `system_wrapper`. The top-level entity instantiates it from library `work`.

## Where the files go

| Item                    | Location                                           |
| ----------------------- | -------------------------------------------------- |
| Makefile                | `workspace/projects/pluto_demo/Makefile`           |
| Vivado project          | `workspace/projects/pluto_demo/build/`             |
| Generated XDC variables | `workspace/projects/pluto_demo/build/xdc_vars.xdc` |
| Bitstream, XSA, reports | `export/pluto_demo/`                               |
| Run logs                | `export/pluto_demo/logs/`                          |

`build/` and `export/` are not in git.

## Build

```
cd workspace/projects/pluto_demo
make par
```

After you change `project.tcl`, a constraint file or `system_bd.tcl`, run `make proj`. Run `make help` for all targets.
