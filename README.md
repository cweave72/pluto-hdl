# pluto-hdl

HDL projects for the Zynq-7000 (xc7z010) in the ADALM-PLUTO. Vivado builds each project from Tcl input files. The repository contains no Vivado project files.

## Repository layout

| Path                               | Content                                                          |
| ---------------------------------- | ---------------------------------------------------------------- |
| `projects/<name>/src/`             | Project HDL sources.                                             |
| `projects/<name>/xilinx/`          | Project input files: `project.tcl`, XDC files, block design Tcl. |
| `workspace/projects/<name>/`       | Build directory and `Makefile` for the project.                  |
| `workspace/scripts/xilinx/vivado/` | Core build scripts. Shared by all projects.                      |
| `deps/`                            | Submodules: `common-vhdl` (HDL modules) and `cocotb-utils`.      |
| `export/<name>/`                   | Build artifacts. Created by the build. Not in git.               |

### Example: pluto_demo

```
pluto-hdl/
|-- projects/pluto_demo/
|   |-- src/
|   |   `-- pluto_demo_top.vhd      project top-level
|   `-- xilinx/
|       |-- project.tcl             project inputs
|       |-- design_constr.xdc       pins and I/O standards
|       |-- timing_constr.xdc       clocks and timing
|       `-- system_bd.tcl           block design (write_bd_tcl)
|-- workspace/
|   |-- projects/pluto_demo/
|   |   |-- Makefile                includes project_build.mk
|   |   `-- build/                  Vivado project (not in git)
|   `-- scripts/xilinx/vivado/      core build scripts
|-- deps/common-vhdl/               HDL modules (submodule)
`-- export/pluto_demo/              build artifacts (not in git)
    |-- pluto_demo_top.bit
    |-- pluto_demo.xsa
    |-- reports/
    `-- logs/
```

## Prerequisites

- Vivado. The scripts use the version that `vivado` runs. Vivado 2019.2 and later write an XSA. Earlier versions write an HDF.
- GNU Make and bash.
- `uv` and GHDL to run the module simulations in `deps/common-vhdl`.

## Get the sources

```
git clone --recurse-submodules <repository URL>
```

If you cloned without `--recurse-submodules`, run `git submodule update --init --recursive`.

## Build a project

Run `make` in `workspace/projects/<name>/`.

```
cd workspace/projects/pluto_demo
make par
```

| Target      | Action                                                                    |
| ----------- | ------------------------------------------------------------------------- |
| `proj`      | Create the Vivado project. Always replaces an existing project.           |
| `synth`     | Run synthesis. Create the project if it does not exist.                   |
| `par`       | Run implementation to bitstream. Create the project if it does not exist. |
| `all`       | Run `synth` and `par` in one Vivado session.                              |
| `scratch`   | Remove the project, then run `proj`, `synth` and `par`.                   |
| `gui`       | Open the generated project in the Vivado GUI.                             |
| `clean`     | Remove the build directory. Keep `export/`.                               |
| `distclean` | Remove the build directory and `export/<name>/`.                          |
| `help`      | Show targets, variables and examples.                                     |

`synth`, `par` and `all` reuse an existing project. After you change a project input file, run `make proj`.

The Makefile finds `vivado` on `PATH` and sources the `settings64.sh` next to it. If `vivado` is not on `PATH`, set `VIVADO_SETTINGS`:

```
make par VIVADO_SETTINGS=/opt/Xilinx/<version>/Vivado/settings64.sh
```

Other variables: `VIVADO` (Vivado command) and `BUILD_DIR` (default `<make directory>/build`).

## Build output

`export/<name>/` contains (for pluto_demo, `pluto_demo_top.bit` and `pluto_demo.xsa`):

- `<top>.bit` and `<name>.xsa` (or `.hdf`).
- `reports/synth/` and `reports/impl/`: the run reports that Vivado writes.
- `logs/`: logs of each run, with a time stamp in the file name.

The Vivado project is in `workspace/projects/<name>/build/`. It contains the checkpoints and all other run files.

## Project input file

`projects/<name>/xilinx/project.tcl` sets Tcl variables. Paths are relative to that file.

| Variable          | Required | Default                           | Meaning                                                   |
| ----------------- | -------- | --------------------------------- | --------------------------------------------------------- |
| `proj_name`       | yes      |                                   | Project name.                                             |
| `part`            | yes      |                                   | FPGA part.                                                |
| `top`             | yes      |                                   | Top-level entity.                                         |
| `srcs`            | yes      |                                   | HDL files. All go in library `work`.                      |
| `xdc`             | yes      |                                   | Constraint files.                                         |
| `bd`              | no       | none                              | Block design Tcl, exported with `write_bd_tcl`.           |
| `ip`              | no       | none                              | `.xci` files.                                             |
| `generics`        | no       | none                              | Top-level generics, as `NAME=VALUE`.                      |
| `xdc_vars`        | no       | none                              | Dict. Each entry becomes a Tcl variable in the XDC files. |
| `target_language` | no       | `VHDL`                            | Project language.                                         |
| `jobs`            | no       | `4`                               | Vivado job count.                                         |
| `synth_strategy`  | no       | `Vivado Synthesis Defaults`       | Synthesis strategy.                                       |
| `impl_strategy`   | no       | `Vivado Implementation Defaults`  | Implementation strategy.                                  |
| `synth_props`     | no       | none                              | Dict of extra `synth_1` run properties.                   |
| `impl_props`      | no       | none                              | Dict of extra `impl_1` run properties.                    |
| `bitstream_props` | no       | `BITSTREAM.GENERAL.COMPRESS TRUE` | Bitstream properties.                                     |
| `par_to_step`     | no       | `write_bitstream`                 | Last implementation step.                                 |
| `export_dir`      | no       | `export/<proj_name>`              | Export directory.                                         |

`workspace/scripts/xilinx/vivado/lib/defaults.tcl` holds the defaults. A project value replaces a default.
