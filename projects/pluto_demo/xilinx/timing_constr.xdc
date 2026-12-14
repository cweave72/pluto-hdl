# Timing constraints for pluto_demo.
# DATACLK_FREQ_HZ is defined by xdc_vars in project.tcl.

# AD9361 DATA_CLK. The MMCM in AD9361_Phy_Z7000 derives RfClk from this clock.
create_clock -name DataClk -period [expr {1.0e9 / $DATACLK_FREQ_HZ}] [get_ports DataClk]

# Legacy constraints from the ADI design. Names do not match this design.
#create_clock -name rx_clk -period  16.27 [get_ports rx_clk_in]
#create_clock -name clk_fpga_0 -period 10 [get_pins "i_system_wrapper/system_i/sys_ps7/inst/PS7_i/FCLKCLK[0]"]
#create_clock -name clk_fpga_1 -period  5 [get_pins "i_system_wrapper/system_i/sys_ps7/inst/PS7_i/FCLKCLK[1]"]
#create_clock -name spi0_clk      -period 40   [get_pins -hier */EMIOSPI0SCLKO]
#set_input_jitter clk_fpga_0 0.3
#set_input_jitter clk_fpga_1 0.15
#set_false_path -from [get_pins {i_system_wrapper/system_i/axi_ad9361/inst/i_rx/i_up_adc_common/up_adc_gpio_out_int_reg[0]/C}]
#set_false_path -from [get_pins {i_system_wrapper/system_i/axi_ad9361/inst/i_tx/i_up_dac_common/up_dac_gpio_out_int_reg[0]/C}]
