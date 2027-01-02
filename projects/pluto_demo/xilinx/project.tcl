# Project inputs for pluto_demo. Paths are relative to this file.
# Core scripts: workspace/scripts/xilinx/vivado

set proj_name "pluto_demo"
set part      "xc7z010clg225-1"
set top       "pluto_demo_top"

set common ../../../deps/common-vhdl

set srcs [list \
    $common/Utils_v010_P/src/Utils_v010_P.vhd \
    $common/RamDP_v010/src/RamDP_v010.vhd \
    $common/SyncFifo_v010/src/SyncFifo_v010.vhd \
    $common/AsyncFifo_v010/src/AsyncFifo_v010.vhd \
    $common/AXIS_Mst/src/AXIS_Mst.vhd \
    $common/AXIS_Slv/src/AXIS_Slv.vhd \
    $common/AXI4Lite_if/src/AXI4Lite_if.vhd \
    $common/AXI4Lite_toWB/src/AXI4Lite_toWB_P.vhd \
    $common/AXI4Lite_toWB/src/AXI4Lite_toWB.vhd \
    $common/WbReg32/src/WbReg32.vhd \
    $common/WbIrqCtrl/src/WbIrqCtrl.vhd \
    $common/Wb_AD9361_v010/src/AD9361_Spi.vhd \
    $common/Wb_AD9361_v010/src/AD9361_Phy_Z7000.vhd \
    $common/Wb_AD9361_v010/src/Wb_AD9361_v010.vhd \
    $common/SampleFramer/src/SampleFramer.vhd \
    $common/BlockFft/src/BlockFft.vhd \
    ../src/pluto_demo_top.vhd \
]

# Vivado IP. Generate each .xci with make in ../ip/<name> first.
set ip [list \
    ../ip/ila_0/ila_0/ila_0.xci \
    ../ip/xfft_0/xfft_0/xfft_0.xci \
]

# AD9361 DATA_CLK frequency. Single source for the top-level generic and the
# timing constraints.
set dataclk_freq_hz 30720000

# DMA Length field width (in axi_dma IP)
set dma_length_width 15

set xdc {
    design_constr.xdc
    timing_constr.xdc
}

# Variables available to the XDC files, as Tcl variables of the same name.
set xdc_vars [dict create \
    DATACLK_FREQ_HZ $dataclk_freq_hz \
]

# Block design exported with write_bd_tcl.
set bd "system_bd.tcl"

# Top-level generics, NAME=VALUE.
set generics [list \
    DATACLK_FREQ_HZ=$dataclk_freq_hz \
    DMA_LENGTH_WIDTH=$dma_length_width \
]

# Optional overrides. See workspace/scripts/xilinx/vivado/lib/defaults.tcl.
# set jobs 8
# set impl_props {STEPS.PLACE_DESIGN.ARGS.DIRECTIVE Explore}
