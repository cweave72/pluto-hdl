VIVADO_VERSION ?= 2025.2
VIVADO := /opt/Xilinx/$(VIVADO_VERSION)/Vivado/bin/vivado

IP_NAME = xfft_0

.PHONY: all
all: $(IP_NAME)/$(IP_NAME).xci

# Vivado writes the .xci inside the $(IP_NAME) directory.
# Remove the old directory first. create_ip reuses an existing one.
$(IP_NAME)/$(IP_NAME).xci: xfft_0.tcl config.yaml
	@echo "Building IP: $@"
	@rm -rf $(IP_NAME)
	$(VIVADO) -mode batch -notrace -source $<

.PHONY: clean
clean:
	@rm -rf $(IP_NAME)/
	@rm -f vivado*
