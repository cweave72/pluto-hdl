# Timing constraints for pluto_demo.
# DATACLK_FREQ_HZ is defined by xdc_vars in project.tcl.

# AD9361 DATA_CLK. The MMCM in AD9361_Phy_Z7000 derives RfClk from this clock.
create_clock -name DataClk -period [expr {1.0e9 / $DATACLK_FREQ_HZ}] [get_ports DataClk]

################################################################################
# AD9361 CMOS dual-port DDR interface timing.
#
# Source: AD9363 data sheet Rev. D, page 6, "DIGITAL DATA TIMING (CMOS),
# VDD_INTERFACE = 1.8 V". The AD9363 and AD9361 share this interface.
#
#   Rx, DATA_CLK to P0 data output delay (tDDRX):  min 0 ns, max 1.5 ns
#   Rx, DATA_CLK to RX_FRAME delay (tDDDV):        min 0 ns, max 1.0 ns
#   Tx, data setup to FB_CLK (tSTX):               1 ns
#   Tx, data hold to FB_CLK (tHTX):                0 ns
#
# DDR: data changes after both edges of the clock. Each constraint appears
# twice: once for the rising edge and once for the falling edge.
################################################################################

# Data sheet values, in ns.
set RX_DATA_DLY_MIN  0.0
set RX_DATA_DLY_MAX  1.5
set RX_FRAME_DLY_MIN 0.0
set RX_FRAME_DLY_MAX 1.0
set TX_SETUP         1.0
set TX_HOLD          0.0

# PLACEHOLDER. Conservative allowance for board trace skew between the clock
# and the data pins, in ns. Replace with values from the board layout.
set BOARD_SKEW       0.5

# Rx: P0 and RxFrame are launched by DataClk.
# Max = data sheet max delay + skew. Min = data sheet min delay - skew.
# XDC files do not support foreach. Each command is written out.
set rx_data_max  [expr {$RX_DATA_DLY_MAX  + $BOARD_SKEW}]
set rx_data_min  [expr {$RX_DATA_DLY_MIN  - $BOARD_SKEW}]
set rx_frame_max [expr {$RX_FRAME_DLY_MAX + $BOARD_SKEW}]
set rx_frame_min [expr {$RX_FRAME_DLY_MIN - $BOARD_SKEW}]

set_input_delay -clock DataClk -max $rx_data_max [get_ports {P0[*]}]
set_input_delay -clock DataClk -min $rx_data_min [get_ports {P0[*]}] -add_delay
set_input_delay -clock DataClk -max $rx_data_max [get_ports {P0[*]}] -clock_fall -add_delay
set_input_delay -clock DataClk -min $rx_data_min [get_ports {P0[*]}] -clock_fall -add_delay

set_input_delay -clock DataClk -max $rx_frame_max [get_ports RxFrame]
set_input_delay -clock DataClk -min $rx_frame_min [get_ports RxFrame] -add_delay
set_input_delay -clock DataClk -max $rx_frame_max [get_ports RxFrame] -clock_fall -add_delay
set_input_delay -clock DataClk -min $rx_frame_min [get_ports RxFrame] -clock_fall -add_delay

# Tx: AD9361_Phy_Z7000 forwards the clock to FB_CLK (the TxClk port) through
# an ODDR. The data ODDRs use the same clock. Declare the forwarded clock.
create_generated_clock -name TxClk_fwd \
    -source [get_pins -hierarchical -filter {NAME =~ *U_TxClk_Oddr/C}] \
    -divide_by 1 [get_ports TxClk]

# Max = setup requirement + skew. Min = -(hold requirement) - skew.
set tx_max [expr {$TX_SETUP + $BOARD_SKEW}]
set tx_min [expr {-$TX_HOLD - $BOARD_SKEW}]

set_output_delay -clock TxClk_fwd -max $tx_max [get_ports {P1[*] TxFrame}]
set_output_delay -clock TxClk_fwd -min $tx_min [get_ports {P1[*] TxFrame}] -add_delay
set_output_delay -clock TxClk_fwd -max $tx_max [get_ports {P1[*] TxFrame}] -clock_fall -add_delay
set_output_delay -clock TxClk_fwd -min $tx_min [get_ports {P1[*] TxFrame}] -clock_fall -add_delay

################################################################################
# Clock domain crossings between SysClk (clk_fpga_0) and the RF clocks. The
# clocks are asynchronous. Synchronizers and an asynchronous FIFO make each
# crossing. -datapath_only ignores the clock skew and removes the hold check.
# The limit is one SysClk period. It keeps the skew between the bits of the
# Gray-coded FIFO pointers below one period of each clock.
################################################################################
set cdc_max_delay 10.0
set_max_delay -datapath_only $cdc_max_delay \
    -from [get_clocks clk_fpga_0] \
    -to [get_clocks -include_generated_clocks DataClk]
set_max_delay -datapath_only $cdc_max_delay \
    -from [get_clocks -include_generated_clocks DataClk] \
    -to [get_clocks clk_fpga_0]

################################################################################
# Ports with no timing requirement. The data sheet gives no setup or hold for
# these signals. They are static or slow control signals.
################################################################################

# Outputs: ENSM control, AGC, reset, control inputs of the AD9361, SPI.
set_false_path -to [get_ports {Enable TxNRx Ena_AGC Rfic_Reset_n}]
set_false_path -to [get_ports {CtrlIn[*]}]
set_false_path -to [get_ports {Spi_Clk Spi_Mosi Spi_Cs_n}]

# Inputs: AD9361 control outputs, SPI data, reference clock monitor.
set_false_path -from [get_ports {CtrlOut[*]}]
set_false_path -from [get_ports {Spi_Miso RefClkOut}]

# PL GPIO. Driven to high impedance.
set_false_path -from [get_ports {pl_gpio0 pl_gpio1 pl_gpio2 pl_gpio3}]
set_false_path -to [get_ports {pl_gpio0 pl_gpio1 pl_gpio2 pl_gpio3}]

# Legacy constraints from the ADI design. Names do not match this design.
#create_clock -name rx_clk -period  16.27 [get_ports rx_clk_in]
#create_clock -name clk_fpga_0 -period 10 [get_pins "i_system_wrapper/system_i/sys_ps7/inst/PS7_i/FCLKCLK[0]"]
#create_clock -name clk_fpga_1 -period  5 [get_pins "i_system_wrapper/system_i/sys_ps7/inst/PS7_i/FCLKCLK[1]"]
#create_clock -name spi0_clk      -period 40   [get_pins -hier */EMIOSPI0SCLKO]
#set_input_jitter clk_fpga_0 0.3
#set_input_jitter clk_fpga_1 0.15
#set_false_path -from [get_pins {i_system_wrapper/system_i/axi_ad9361/inst/i_rx/i_up_adc_common/up_adc_gpio_out_int_reg[0]/C}]
#set_false_path -from [get_pins {i_system_wrapper/system_i/axi_ad9361/inst/i_tx/i_up_dac_common/up_dac_gpio_out_int_reg[0]/C}]
