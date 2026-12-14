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
use work.Utils_v010_P.all;
use work.AXI4Lite_bridge_CMP.all;
use work.AD9361_v010_CMP.all;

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
        -- Zynq PS DDR interface
        DDR_addr         : inout std_logic_vector(14 downto 0);
        DDR_ba           : inout std_logic_vector(2 downto 0);
        DDR_cas_n        : inout std_logic;
        DDR_ck_n         : inout std_logic;
        DDR_ck_p         : inout std_logic;
        DDR_cke          : inout std_logic;
        DDR_cs_n         : inout std_logic;
        DDR_dm           : inout std_logic_vector(1 downto 0);
        DDR_dq           : inout std_logic_vector(15 downto 0);
        DDR_dqs_n        : inout std_logic_vector(1 downto 0);
        DDR_dqs_p        : inout std_logic_vector(1 downto 0);
        DDR_odt          : inout std_logic;
        DDR_ras_n        : inout std_logic;
        DDR_reset_n      : inout std_logic;
        DDR_we_n         : inout std_logic;
        -- Zynq PS fixed I/O
        FIXED_IO_ddr_vrn  : inout std_logic;
        FIXED_IO_ddr_vrp  : inout std_logic;
        FIXED_IO_mio      : inout std_logic_vector(31 downto 0);
        FIXED_IO_ps_clk   : inout std_logic;
        FIXED_IO_ps_porb  : inout std_logic;
        FIXED_IO_ps_srstb : inout std_logic
    );
end entity;

architecture rtl of pluto_demo_top is

    --constant AXI_ADDR_WIDTH : integer := 4;
    constant AXI_DATA_WIDTH : integer := 32;

    signal Clk     : std_logic;
    signal Reset_n : std_logic;
    signal PL_Gpio : std_logic_vector(5 downto 0);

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

    -- Peripheral bus from the AXI4-Lite bridge.
    -- Peripheral index i has base address 0x40000000 + i * 0x10000.
    constant NUM_PERIPHS   : integer := 1;

    constant PERIPH_AD9361 : integer := 0; -- Base address 0x40000000.

    signal Wr_Strb       : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Wr_Addr       : std_logic_vector(13 downto 0);
    signal Wr_Data       : std_logic_vector(31 downto 0);
    signal Wr_Ack        : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Wr_Err        : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Rd_Strb       : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Rd_Addr       : std_logic_vector(13 downto 0);
    signal Rd_Data       : WordArray_type(NUM_PERIPHS-1 downto 0);
    signal Rd_DataValid  : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Rd_Err        : std_logic_vector(NUM_PERIPHS-1 downto 0);

    -- AD9361 sample streams. Not connected to anything yet.
    -- The signals the AD9361 block reads have an initial value, because
    -- nothing drives them.
    signal S_Rx_tvalid     : std_logic;
    signal S_Rx_tready     : std_logic := '0';
    signal S_Rx_tdata      : std_logic_vector(31 downto 0);
    signal M_Tx_tvalid     : std_logic := '0';
    signal M_Tx_tready     : std_logic;
    signal M_Tx_tdata      : std_logic_vector(31 downto 0) := (others => '0');
    signal Tx_Done       : std_logic;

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
    end component;

begin

    -- Unused GPIO - seems to be dual-purpose, so just disable these.
    pl_gpio0 <= 'Z';
    pl_gpio1 <= 'Z';
    pl_gpio2 <= 'Z';
    pl_gpio3 <= 'Z';

    U_system_wrapper: system_wrapper
        port map(
            DDR_addr          => DDR_addr,
            DDR_ba            => DDR_ba,
            DDR_cas_n         => DDR_cas_n,
            DDR_ck_n          => DDR_ck_n,
            DDR_ck_p          => DDR_ck_p,
            DDR_cke           => DDR_cke,
            DDR_cs_n          => DDR_cs_n,
            DDR_dm            => DDR_dm,
            DDR_dq            => DDR_dq,
            DDR_dqs_n         => DDR_dqs_n,
            DDR_dqs_p         => DDR_dqs_p,
            DDR_odt           => DDR_odt,
            DDR_ras_n         => DDR_ras_n,
            DDR_reset_n       => DDR_reset_n,
            DDR_we_n          => DDR_we_n,
            FCLK_CLK0         => Clk,
            FCLK_RESET0_N     => Reset_n,
            FCLK_RESET1_N     => open,
            FIXED_IO_ddr_vrn  => FIXED_IO_ddr_vrn,
            FIXED_IO_ddr_vrp  => FIXED_IO_ddr_vrp,
            FIXED_IO_mio      => FIXED_IO_mio,
            FIXED_IO_ps_clk   => FIXED_IO_ps_clk,
            FIXED_IO_ps_porb  => FIXED_IO_ps_porb,
            FIXED_IO_ps_srstb => FIXED_IO_ps_srstb,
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

    -- AXI4-Lite bridge: PS M01_AXI -> peripheral bus.
    U_Bridge: AXI4Lite_bridge
        generic map(
            NUM_PERIPHS => NUM_PERIPHS
        )
        port map(
            S_AXI_ACLK    => Clk,
            S_AXI_ARESETN => Reset_n,
            S_AXI_AWADDR  => M_AXI_awaddr,
            S_AXI_AWPROT  => M_AXI_awprot,
            S_AXI_AWVALID => M_AXI_awvalid,
            S_AXI_AWREADY => M_AXI_awready,
            S_AXI_WDATA   => M_AXI_wdata,
            S_AXI_WSTRB   => M_AXI_wstrb,
            S_AXI_WVALID  => M_AXI_wvalid,
            S_AXI_WREADY  => M_AXI_wready,
            S_AXI_BRESP   => M_AXI_bresp,
            S_AXI_BVALID  => M_AXI_bvalid,
            S_AXI_BREADY  => M_AXI_bready,
            S_AXI_ARADDR  => M_AXI_araddr,
            S_AXI_ARPROT  => M_AXI_arprot,
            S_AXI_ARVALID => M_AXI_arvalid,
            S_AXI_ARREADY => M_AXI_arready,
            S_AXI_RDATA   => M_AXI_rdata,
            S_AXI_RRESP   => M_AXI_rresp,
            S_AXI_RVALID  => M_AXI_rvalid,
            S_AXI_RREADY  => M_AXI_rready,
            -- Peripheral side
            Wr_Strb       => Wr_Strb,
            Wr_Addr       => Wr_Addr,
            Wr_Data       => Wr_Data,
            Rd_Strb       => Rd_Strb,
            Rd_Addr       => Rd_Addr,
            Wr_Ack        => Wr_Ack,
            Wr_Err        => Wr_Err,
            Rd_DataValid  => Rd_DataValid,
            Rd_Err        => Rd_Err,
            Rd_Data       => Rd_Data
        );

    -- AD9361 interface, peripheral 0.
    U_AD9361: AD9361_v010
        generic map(
            DATACLK_FREQ_HZ => DATACLK_FREQ_HZ,
            INTERFACE_MODE  => INTERFACE_MODE,
            FPGA_TECHNOLOGY => FPGA_TECHNOLOGY,
            SPI_CLK_DIV     => SPI_CLK_DIV
        )
        port map(
            SysClk           => Clk,
            Reset_n          => Reset_n,
            Ena              => '1',
            Tx_on            => '0',
            Rx_on            => '0',
            Wr_Strb          => Wr_Strb(PERIPH_AD9361),
            Wr_Addr          => Wr_Addr,
            Wr_Data          => Wr_Data,
            Wr_Ack           => Wr_Ack(PERIPH_AD9361),
            Wr_Err           => Wr_Err(PERIPH_AD9361),
            Rd_Strb          => Rd_Strb(PERIPH_AD9361),
            Rd_Addr          => Rd_Addr,
            Rd_Data          => Rd_Data(PERIPH_AD9361),
            Rd_DataValid     => Rd_DataValid(PERIPH_AD9361),
            Rd_Err           => Rd_Err(PERIPH_AD9361),
            M_AXIS_Rx_tvalid => S_Rx_tvalid,
            M_AXIS_Rx_tready => S_Rx_tready,
            M_AXIS_Rx_tdata  => S_Rx_tdata,
            S_AXIS_Tx_tvalid => M_Tx_tvalid,
            S_AXIS_Tx_tready => M_Tx_tready,
            S_AXIS_Tx_tdata  => M_Tx_tdata,
            Tx_Done          => Tx_Done,
            Rfic_Reset_n     => Rfic_Reset_n,
            P0               => P0,
            P1               => P1,
            DataClk          => DataClk,
            RxFrame          => RxFrame,
            TxClk            => TxClk,
            TxFrame          => TxFrame,
            TxNRx            => TxNRx,
            Enable           => Enable,
            Spi_Clk          => Spi_Clk,
            Spi_DI           => Spi_Mosi,
            Spi_DO           => Spi_Miso,
            Spi_Cs_n         => Spi_Cs_n,
            Ena_AGC          => Ena_AGC,
            CtrlIn           => CtrlIn,
            CtrlOut          => CtrlOut
        );

end architecture;
