# Makefile include that drives the Vivado build for one project.
#
# A project Makefile sets PROJECT_TCL, then includes this file:
#
#   PROJECT_TCL := $(abspath $(CURDIR)/../../../projects/<name>/xilinx/project.tcl)
#   include $(abspath $(CURDIR)/../../scripts/xilinx/vivado/project_build.mk)
#
# Variables (override in the project Makefile or on the command line):
#   PROJECT_TCL      Path to the project input file. Required.
#   VIVADO           Vivado command. Default: vivado
#   VIVADO_SETTINGS  Path to settings64.sh. The recipes source it first.
#                    Default: settings64.sh found next to the vivado on PATH.
#   BUILD_DIR        Vivado project directory. Default: <make directory>/build
#   IP_DIR           Directory with one subdirectory for each IP. Each has a Makefile.
#                    Default: ip next to the xilinx directory of PROJECT_TCL.
#                    Skipped if it has no Makefile.
#
# Targets: ip proj synth par all scratch gui clean distclean help

ifndef PROJECT_TCL
$(error PROJECT_TCL is not set)
endif

# Vivado settings64.sh uses bash syntax (source). The default /bin/sh is dash.
SHELL       := /bin/bash

CORE_DIR    := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))
PROJECT_TCL := $(abspath $(PROJECT_TCL))
VIVADO      ?= vivado
BUILD_DIR   ?= $(CURDIR)/build
IP_DIR      ?= $(abspath $(dir $(PROJECT_TCL))/../ip)
STAMP       := $(shell date +%Y%m%d_%H%M%S)

# Find settings64.sh from the vivado on PATH: <install>/bin/vivado -> <install>/settings64.sh
VIVADO_BIN := $(shell command -v $(VIVADO) 2>/dev/null)
ifneq ($(VIVADO_BIN),)
VIVADO_SETTINGS ?= $(wildcard $(abspath $(dir $(realpath $(VIVADO_BIN)))/../settings64.sh))
endif

ifneq ($(strip $(VIVADO_SETTINGS)),)
VIVADO_SOURCE := . $(VIVADO_SETTINGS);
endif

# $(1) = steps for build.tcl, $(2) = label for the log file name.
# Copy vivado.log and vivado.jou to the export directory after Vivado exits.
define run_vivado
@mkdir -p $(BUILD_DIR)
@{ $(VIVADO_SOURCE) \
   command -v $(VIVADO) >/dev/null 2>&1 || { echo "ERROR: $(VIVADO) not found. Set VIVADO_SETTINGS or add Vivado to PATH."; exit 1; }; \
   cd $(BUILD_DIR) && \
   $(VIVADO) -mode batch -notrace \
       -log $(BUILD_DIR)/vivado.log -journal $(BUILD_DIR)/vivado.jou \
       -source $(CORE_DIR)build.tcl \
       -tclargs $(PROJECT_TCL) build_dir=$(BUILD_DIR) stamp=$(STAMP) $(1); \
   rc=$$?; \
   if [ -f $(BUILD_DIR)/export_dir.txt ]; then \
       d="$$(cat $(BUILD_DIR)/export_dir.txt)/logs"; \
       mkdir -p "$$d"; \
       cp $(BUILD_DIR)/vivado.log "$$d/$(STAMP)_$(2)_vivado.log"; \
       cp $(BUILD_DIR)/vivado.jou "$$d/$(STAMP)_$(2)_vivado.jou"; \
   fi; \
   exit $$rc; }
endef

.PHONY: all scratch proj synth par gui clean distclean help ip

# Build the IP before the Vivado project reads it.
ifneq ($(wildcard $(IP_DIR)/Makefile),)
IP_DEP := ip
endif

define HELP_TEXT
Vivado project build. Run make from the workspace project directory.

Targets:
  ip         Build the IP in $$(IP_DIR). Run first by proj, synth, par, all, scratch.
  proj       Always recreate the Vivado project in $$(BUILD_DIR).
  synth      Synthesize. Create the project first if it does not exist.
  par        Implement to bitstream. Write the XSA (or HDF) and copy
             artifacts and logs to the export directory.
  all        Run synth and par in one Vivado session. Create the project
             only if it does not exist. Use make clean all to rebuild it.
  scratch    Remove the Vivado project, then run proj, synth and par.
             Same result as make clean proj synth par.
  gui        Open the generated project in the Vivado GUI.
  clean      Remove the Vivado project. Keep exported artifacts.
  distclean  Remove the Vivado project and the exported artifacts.
  help       Show this text.

Variables:
  PROJECT_TCL      Project input file. Set by the project Makefile.
  VIVADO           Vivado command. Default: vivado
  VIVADO_SETTINGS  Path to settings64.sh. Default: found next to vivado on PATH.
  BUILD_DIR        Vivado project directory. Default: <make directory>/build
  IP_DIR           IP directory. Default: ip next to the xilinx directory.

Examples:
  make proj
  make par
  make par VIVADO_SETTINGS=/opt/Xilinx/<version>/Vivado/settings64.sh
  make synth BUILD_DIR=/tmp/pluto_build
  make gui
  make distclean

Output: export/<proj_name>/ holds .bit, .bit.bin, .xsa or .hdf, reports/ and
logs/. Log names start with a time stamp.
endef
export HELP_TEXT

help:
	@echo "$$HELP_TEXT"

ip:
	$(MAKE) -C $(IP_DIR)

all: $(IP_DEP)
	$(call run_vivado,synth par,all)

scratch: $(IP_DEP)
	$(MAKE) clean
	$(call run_vivado,proj synth par,scratch)

proj: $(IP_DEP)
	$(call run_vivado,proj,proj)

synth: $(IP_DEP)
	$(call run_vivado,synth,synth)

par: $(IP_DEP)
	$(call run_vivado,par,par)

gui:
	@test -f $(BUILD_DIR)/xpr_path.txt || { echo "ERROR: no project found. Run make proj."; exit 1; }
	@{ $(VIVADO_SOURCE) cd $(BUILD_DIR) && \
	   $(VIVADO) -log $(BUILD_DIR)/vivado_gui.log -journal $(BUILD_DIR)/vivado_gui.jou \
	       "$$(cat $(BUILD_DIR)/xpr_path.txt)"; }

# Remove the Vivado project. Keep exported artifacts.
clean:
	rm -rf $(BUILD_DIR)

# Remove the Vivado project and the exported artifacts.
distclean:
	@if [ -f $(BUILD_DIR)/export_dir.txt ]; then rm -rf "$$(cat $(BUILD_DIR)/export_dir.txt)"; fi
	rm -rf $(BUILD_DIR)
