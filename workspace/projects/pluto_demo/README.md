# pluto_demo build

Build directory for `pluto_demo`. The project inputs are in `projects/pluto_demo/xilinx/`. The core build scripts are in `workspace/scripts/xilinx/vivado/`.

## Requirements

- Vivado, on `PATH`. The Makefile sources the `settings64.sh` next to `vivado`.
- GNU Make and bash.
- The `deps/common-vhdl` submodule. Run `git submodule update --init --recursive` after a clone.

If `vivado` is not on `PATH`, set `VIVADO_SETTINGS`:

```
make par VIVADO_SETTINGS=/opt/Xilinx/<version>/Vivado/settings64.sh
```

## Build

Run all commands in this directory.

| Step | Command      | Result                                                 |
| ---- | ------------ | ------------------------------------------------------ |
| 1    | `make proj`  | Creates the Vivado project in `build/`.                |
| 2    | `make synth` | Runs synthesis.                                        |
| 3    | `make par`   | Runs implementation, writes the bitstream and the XSA. |

`make all` runs `synth` and `par` in one Vivado session. It creates the project only if none exists.

For a complete rebuild, run `make scratch`. It removes `build/` and runs `proj`, `synth` and `par`.

## Targets

| Target      | Action                                                                |
| ----------- | --------------------------------------------------------------------- |
| `proj`      | Creates the Vivado project. Replaces an existing project.             |
| `synth`     | Runs synthesis. Creates the project if it does not exist.             |
| `par`       | Runs implementation to bitstream. Creates the project if none exists. |
| `all`       | Runs `synth` and `par`. Reuses an existing project.                   |
| `scratch`   | Removes `build/`, then runs `proj`, `synth` and `par`.                |
| `gui`       | Opens the generated project in the Vivado GUI.                        |
| `clean`     | Removes `build/`. Keeps `export/`.                                    |
| `distclean` | Removes `build/` and `export/pluto_demo/`.                            |
| `help`      | Shows the targets, variables and examples.                            |

## When to run make proj

`synth`, `par` and `all` reuse an existing project. They do not read the input files again. Run `make proj` after any of these changes:

- `project.tcl`.
- A constraint file (`design_constr.xdc`, `timing_constr.xdc`).
- `system_bd.tcl`.
- An HDL file that you add to or remove from `srcs`.

Changes to the content of an HDL file in `srcs` need no `make proj`.

## Variables

| Variable          | Default                        | Meaning                              |
| ----------------- | ------------------------------ | ------------------------------------ |
| `VIVADO`          | `vivado`                       | Vivado command.                      |
| `VIVADO_SETTINGS` | `settings64.sh` next to Vivado | Script to source before Vivado runs. |
| `BUILD_DIR`       | `./build`                      | Vivado project directory.            |

Set a variable on the command line:

```
make synth BUILD_DIR=/tmp/pluto_build
```

## Output

| Item                   | Location                               |
| ---------------------- | -------------------------------------- |
| Vivado project         | `build/pluto_demo/pluto_demo.xpr`      |
| Bitstream              | `export/pluto_demo/pluto_demo_top.bit` |
| Hardware handoff       | `export/pluto_demo/pluto_demo.xsa`     |
| Synthesis reports      | `export/pluto_demo/reports/synth/`     |
| Implementation reports | `export/pluto_demo/reports/impl/`      |
| Logs                   | `export/pluto_demo/logs/`              |

Each run adds time-stamped log files to `logs/`. The names start with the date and time, then the step. The Vivado logs (`vivado.log`, `vivado.jou`) are copied there after Vivado exits.

`export/` is at the repository root. It is not in git. `build/` is not in git.

## Inspect a build in the GUI

Run `make gui`. Vivado opens `build/pluto_demo/pluto_demo.xpr`. You can view the reports, open the runs and run Tcl commands.

Run `make proj` first if `build/` does not exist.

## Troubleshooting

| Message                              | Cause and action                                                    |
| ------------------------------------ | ------------------------------------------------------------------- |
| `vivado not found`                   | Vivado is not on `PATH`. Set `VIVADO_SETTINGS`.                     |
| `... created no block design`        | `system_bd.tcl` stopped early. Check its Vivado version check.      |
| `TIMING-17`, no clock on a cell      | A clock lacks a `create_clock` constraint. See `timing_constr.xdc`. |
| `project file must set "<variable>"` | A required variable is missing from `project.tcl`.                  |
| `... file not found: <path>`         | A path in `project.tcl` is wrong, or a submodule is missing.        |
