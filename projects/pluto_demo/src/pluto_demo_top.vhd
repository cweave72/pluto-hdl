--------------------------------------------------------------------------------
-- File   : pluto_demo_top.vhd
-- Author : Craig D. Weaver
-- Created: 12-13-2026
--
-- Description: Top-level for pluto demonstration project.
--
--------------------------------------------------------------------------------
-- Revision history    :
-- 11-13-2026 : cdw
-- Initial coding.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

library work;

entity pluto_demo_top is
    generic(
        DATACLK_FREQ_HZ : integer;
        INTERFACE_MODE  : integer := 0;
        FPGA_TECHNOLOGY : string  := "Z7000";
        SPI_CLK_DIV     : integer := 9
    );
    port(
        -- AD9361 physical interface
        Rfic_Reset_n     : out std_logic;
        P0               : in std_logic_vector(11 downto 0);
        P1               : out std_logic_vector(11 downto 0);
        DataClk          : in std_logic;
        RxFrame          : in std_logic;
        TxClk            : out std_logic;
        TxFrame          : out std_logic;
        TxNRx            : out std_logic;
        Enable           : out std_logic;
        Spi_Clk          : out std_logic;
        Spi_Mosi         : out std_logic; --Ad936x DI
        Spi_Miso         : in std_logic;  --Ad936x DO
        Spi_Cs_n         : out std_logic;
        Ena_AGC          : out std_logic;
        CtrlIn           : out std_logic_vector(3 downto 0);
        CtrlOut          : in std_logic_vector(7 downto 0);
        RefClkOut        : in std_logic;  -- REF clock from AD9363
        -- GPIO (unused)
        pl_gpio0         : inout std_logic;
        pl_gpio1         : inout std_logic;
        pl_gpio2         : inout std_logic;
        pl_gpio3         : inout std_logic;
    );
end entity;

architecture rtl of pluto_demo_top is

    --constant AXI_ADDR_WIDTH : integer := 4;
    constant AXI_DATA_WIDTH : integer := 32;

    signal Clk     : std_logic;
    signal Reset_n : std_logic;
    signal PL_Gpio : std_logic_vector(5 downto 0);

    signal M_AXI_aclk    : std_logic;
    signal M_AXI_aresetn : std_logic;
    signal M_AXI_awaddr  : std_logic_vector(31 downto 0);
    signal M_AXI_awprot  : std_logic_vector(2 downto 0);
    signal M_AXI_awvalid : std_logic;
    signal M_AXI_awready : std_logic;
    signal M_AXI_wdata   : std_logic_vector(AXI_DATA_WIDTH-1 downto 0);
    signal M_AXI_wstrb   : std_logic_vector((AXI_DATA_WIDTH/8)-1 downto 0);
    signal M_AXI_wvalid  : std_logic;
    signal M_AXI_wready  : std_logic;
    signal M_AXI_bresp   : std_logic_vector(1 downto 0);
    signal M_AXI_bvalid  : std_logic;
    signal M_AXI_bready  : std_logic;
    signal M_AXI_araddr  : std_logic_vector(31 downto 0);
    signal M_AXI_arprot  : std_logic_vector(2 downto 0);
    signal M_AXI_arvalid : std_logic;
    signal M_AXI_arready : std_logic;
    signal M_AXI_rdata   : std_logic_vector(AXI_DATA_WIDTH-1 downto 0);
    signal M_AXI_rresp   : std_logic_vector(1 downto 0);
    signal M_AXI_rvalid  : std_logic;
    signal M_AXI_rready  : std_logic;

    component system_wrapper is
    port (
        DDR_addr          : inout STD_LOGIC_VECTOR ( 14 downto 0 );
        DDR_ba            : inout STD_LOGIC_VECTOR ( 2 downto 0 );
        DDR_cas_n         : inout STD_LOGIC;
        DDR_ck_n          : inout STD_LOGIC;
        DDR_ck_p          : inout STD_LOGIC;
        DDR_cke           : inout STD_LOGIC;
        DDR_cs_n          : inout STD_LOGIC;
        DDR_dm            : inout STD_LOGIC_VECTOR ( 1 downto 0 );
        DDR_dq            : inout STD_LOGIC_VECTOR ( 15 downto 0 );
        DDR_dqs_n         : inout STD_LOGIC_VECTOR ( 1 downto 0 );
        DDR_dqs_p         : inout STD_LOGIC_VECTOR ( 1 downto 0 );
        DDR_odt           : inout STD_LOGIC;
        DDR_ras_n         : inout STD_LOGIC;
        DDR_reset_n       : inout STD_LOGIC;
        DDR_we_n          : inout STD_LOGIC;
        FCLK_CLK0         : out STD_LOGIC;
        FCLK_RESET0_N     : out STD_LOGIC;
        FCLK_RESET1_N     : out STD_LOGIC;
        FIXED_IO_ddr_vrn  : inout STD_LOGIC;
        FIXED_IO_ddr_vrp  : inout STD_LOGIC;
        FIXED_IO_mio      : inout STD_LOGIC_VECTOR ( 31 downto 0 );
        FIXED_IO_ps_clk   : inout STD_LOGIC;
        FIXED_IO_ps_porb  : inout STD_LOGIC;
        FIXED_IO_ps_srstb : inout STD_LOGIC;
        Irq_in            : in STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_araddr    : out STD_LOGIC_VECTOR ( 31 downto 0 );
        M01_AXI_arprot    : out STD_LOGIC_VECTOR ( 2 downto 0 );
        M01_AXI_arready   : in STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_arvalid   : out STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_awaddr    : out STD_LOGIC_VECTOR ( 31 downto 0 );
        M01_AXI_awprot    : out STD_LOGIC_VECTOR ( 2 downto 0 );
        M01_AXI_awready   : in STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_awvalid   : out STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_bready    : out STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_bresp     : in STD_LOGIC_VECTOR ( 1 downto 0 );
        M01_AXI_bvalid    : in STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_rdata     : in STD_LOGIC_VECTOR ( 31 downto 0 );
        M01_AXI_rready    : out STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_rresp     : in STD_LOGIC_VECTOR ( 1 downto 0 );
        M01_AXI_rvalid    : in STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_wdata     : out STD_LOGIC_VECTOR ( 31 downto 0 );
        M01_AXI_wready    : in STD_LOGIC_VECTOR ( 0 to 0 );
        M01_AXI_wstrb     : out STD_LOGIC_VECTOR ( 3 downto 0 );
        M01_AXI_wvalid    : out STD_LOGIC_VECTOR ( 0 to 0 );
        gpio_rtl_0_tri_o  : out STD_LOGIC_VECTOR ( 5 downto 0 )
    );

begin

    -- Unused GPIO - seems to be dual-purpose, so just disable these.
    pl_gpio0 <= 'Z';
    pl_gpio1 <= 'Z';
    pl_gpio2 <= 'Z';
    pl_gpio3 <= 'Z';

    U_system_wrapper: system_wrapper
        port map(
            DDR_addr          => open,
            DDR_ba            => open,
            DDR_cas_n         => open,
            DDR_ck_n          => open,
            DDR_ck_p          => open,
            DDR_cke           => open,
            DDR_cs_n          => open,
            DDR_dm            => open,
            DDR_dq            => open,
            DDR_dqs_n         => open,
            DDR_dqs_p         => open,
            DDR_odt           => open,
            DDR_ras_n         => open,
            DDR_reset_n       => open,
            DDR_we_n          => open,
            FCLK_CLK0         => Clk,
            FCLK_CLK1         => open,
            FCLK_RESET0_N     => Reset_n,
            FCLK_RESET1_N     => open,
            FIXED_IO_ddr_vrn  => open,
            FIXED_IO_ddr_vrp  => open,
            FIXED_IO_mio      => open,
            FIXED_IO_ps_clk   => open,
            FIXED_IO_ps_porb  => open,
            FIXED_IO_ps_srstb => open,
            Irq_in            => "0",
            gpio_rtl_0_tri_o  => PL_Gpio,
            -- Master AXI port.
            M01_AXI_araddr     => M_AXI_araddr,
            M01_AXI_arprot     => M_AXI_arprot,
            M01_AXI_arready(0) => M_AXI_arready,
            M01_AXI_arvalid(0) => M_AXI_arvalid,
            M01_AXI_awaddr     => M_AXI_awaddr,
            M01_AXI_awprot     => M_AXI_awprot,
            M01_AXI_awready(0) => M_AXI_awready,
            M01_AXI_awvalid(0) => M_AXI_awvalid,
            M01_AXI_bready(0)  => M_AXI_bready,
            M01_AXI_bresp      => M_AXI_bresp,
            M01_AXI_bvalid(0)  => M_AXI_bvalid,
            M01_AXI_rdata      => M_AXI_rdata,
            M01_AXI_rready(0)  => M_AXI_rready,
            M01_AXI_rresp      => M_AXI_rresp,
            M01_AXI_rvalid(0)  => M_AXI_rvalid,
            M01_AXI_wdata      => M_AXI_wdata,
            M01_AXI_wready(0)  => M_AXI_wready,
            M01_AXI_wstrb      => M_AXI_wstrb,
            M01_AXI_wvalid(0)  => M_AXI_wvalid
        );

end architecture;
