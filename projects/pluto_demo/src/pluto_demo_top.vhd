--------------------------------------------------------------------------------
-- File   : pluto_demo_top.vhd
-- Author : Craig D. Weaver
-- Created: 12-13-2026
--
-- Description: Top-level for pluto demonstration project.
--
-- PS M01_AXI connects to AXI4Lite_toWB. The bridge drives four Wishbone
-- peripherals. Each peripheral has a 64 KB window.
--   0x40000000  WbIrqCtrl      Interrupt controller.
--   0x40010000  WbReg32        Test registers.
--   0x40020000  Wb_AD9361_v010 AD9361 interface.
--   0x40030000  BlockFft       FFT of the RX samples.
--
-- Interrupts: WbReg32 Irq_o is IRQ 1 of WbIrqCtrl. The Irq_out of WbIrqCtrl
-- drives PS IRQ_F2P(0).
--
-- Data path: the AD9361 RX stream feeds BlockFft. BlockFft drives the S2MM
-- data and status streams of the AXI DMA.
--
--------------------------------------------------------------------------------
-- Revision history    :
-- 11-13-2026 : cdw
-- Initial coding.
-- 12-21-2026 : cdw
-- Use AXI4Lite_toWB and Wb_AD9361_v010. Add WbReg32 and WbIrqCtrl.
-- 01-01-2027 : cdw
-- Add BlockFft. Comment out the DMA test code.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.Utils_v010_P.all;
use work.AXI4Lite_toWB_P.all;
use work.AXI4Lite_toWB_CMP.all;
use work.WbReg32_CMP.all;
use work.WbIrqCtrl_CMP.all;
use work.Wb_AD9361_v010_CMP.all;
use work.BlockFft_CMP.all;
use work.Utils_v010_P.all;

entity pluto_demo_top is
    generic(
        DATACLK_FREQ_HZ : integer;
        INTERFACE_MODE  : integer := 0;
        FPGA_TECHNOLOGY : string  := "Z7000";
        SPI_CLK_DIV     : integer := 9;
        DMA_LENGTH_WIDTH : integer := 14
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
        pl_gpio3         : inout std_logic
    );
end entity;

architecture rtl of pluto_demo_top is

    --constant AXI_ADDR_WIDTH : integer := 4;
    constant AXI_DATA_WIDTH : integer := 32;

    signal Clk     : std_logic;
    signal Reset_n : std_logic;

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

    -- Wishbone peripherals behind the AXI4-Lite bridge.
    constant NUM_PERIPHS    : integer := 4;
    constant ADDR_WIDTH     : integer := 16;

    constant PERIPH_IRQCTRL : integer := 0;
    constant PERIPH_REG     : integer := 1;
    constant PERIPH_AD9361  : integer := 2;
    constant PERIPH_FFT     : integer := 3;

    constant PERIPHS : WbPeriphArray_t(0 to NUM_PERIPHS-1) := (
        PERIPH_IRQCTRL => (base_addr => x"40000000", size => 16#10000#),
        PERIPH_REG     => (base_addr => x"40010000", size => 16#10000#),
        PERIPH_AD9361  => (base_addr => x"40020000", size => 16#10000#),
        PERIPH_FFT     => (base_addr => x"40030000", size => 16#10000#));

    signal Wb_Cyc        : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Wb_Stb        : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Wb_We         : std_logic;
    signal Wb_Adr        : std_logic_vector(ADDR_WIDTH-1 downto 0);
    signal Wb_WrData     : std_logic_vector(31 downto 0);
    signal Wb_Sel        : std_logic_vector(3 downto 0);
    signal Wb_Ack        : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Wb_Err        : std_logic_vector(NUM_PERIPHS-1 downto 0);
    signal Wb_RdData     : WordArray_type(NUM_PERIPHS-1 downto 0);
    signal Bus_Err       : std_logic;

    -- Interrupts. WbReg32 is IRQ 1.
    constant NUM_IRQS    : integer := 3;
    constant IRQ_REG     : integer := 1;
    constant IRQ_MM2S    : integer := 2;
    constant IRQ_S2MM    : integer := 3;

    signal Reg_Irq       : std_logic;
    signal Irq_In        : std_logic_vector(NUM_IRQS downto 1);
    signal Irq_Out       : std_logic;
    signal Irq_Num       : std_logic_vector(Utils_numBits(NUM_IRQS)-1 downto 0);

    signal Irq_In_sys : std_logic_vector(0 downto 0);

    -- WbReg32 test registers.
    constant NUM_TEST_REGS      : integer := 2;
    constant TEST_REG_LOOP      : integer := 0;
    constant TEST_REG_PKTLEN    : integer := 1;

    constant TEST_REG_INIT      : IntArray_type(0 to NUM_TEST_REGS-1) := (
        TEST_REG_PKTLEN => 2048,
        others          => 0
    );
        
    constant MAX_PACKET_SIZE : integer := 8000;
    signal Reg_BitOut    : std_logic_vector(4 downto 1);
    signal Reg_Out       : WordArray_type(NUM_TEST_REGS-1 downto 0);
    signal Reg_In        : WordArray_type(1 downto 0);
    signal Counter       : unsigned(31 downto 0);
    signal TestPktLen    : unsigned(Utils_numBits(MAX_PACKET_SIZE)-1 downto 0);
    signal TestTrigger   : std_logic_vector(0 downto 0);

    -- AD9361 sample streams. The RX stream feeds BlockFft. Nothing drives the TX
    -- stream. Its inputs thus have an initial value.
    signal S_Rx_tvalid     : std_logic;
    signal S_Rx_tready     : std_logic;
    signal S_Rx_tdata      : std_logic_vector(31 downto 0);
    signal M_Tx_tvalid     : std_logic := '0';
    signal M_Tx_tready     : std_logic;
    signal M_Tx_tdata      : std_logic_vector(31 downto 0) := (others => '0');
    signal Tx_Done         : std_logic;

    signal mm2s_introut : std_logic;
    signal s2mm_introut : std_logic;

    signal S_AXIS_S2MM_tdata : std_logic_vector(31 downto 0);
    signal S_AXIS_S2MM_tlast : std_logic;
    signal S_AXIS_S2MM_tvalid : std_logic;
    signal S_AXIS_S2MM_tready : std_logic;

    signal S_AXIS_STS_tdata : std_logic_vector(31 downto 0);
    signal S_AXIS_STS_tlast : std_logic;
    signal S_AXIS_STS_tvalid : std_logic;
    signal S_AXIS_STS_tready : std_logic;

    -- DMA test code.
    --type State_type is (INIT, PACKET);
    --signal State : State_type;
    --signal StsState : State_type;
    --signal Count : unsigned(Utils_numBits(MAX_PACKET_SIZE)-1 downto 0);
    --signal PacketCount : unsigned(31 downto 0);
    --signal PktLen : unsigned(TestPktLen'range);
    --signal StsCount : unsigned(Utils_numBits(6)-1 downto 0);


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
        S_AXIS_S2MM_tdata   : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        S_AXIS_S2MM_tkeep   : IN STD_LOGIC_VECTOR(3 DOWNTO 0);
        S_AXIS_S2MM_tlast   : IN STD_LOGIC;
        S_AXIS_S2MM_tready  : OUT STD_LOGIC;
        S_AXIS_S2MM_tvalid  : IN STD_LOGIC;
        S_AXIS_STS_tdata    : IN STD_LOGIC_VECTOR(31 DOWNTO 0);
        S_AXIS_STS_tkeep    : IN STD_LOGIC_VECTOR(3 DOWNTO 0);
        S_AXIS_STS_tlast    : IN STD_LOGIC;
        S_AXIS_STS_tready   : OUT STD_LOGIC;
        S_AXIS_STS_tvalid   : IN STD_LOGIC;
        mm2s_introut        : OUT STD_LOGIC;
        s2mm_introut        : OUT STD_LOGIC;
        M_AXIS_MM2S_tdata   : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        M_AXIS_MM2S_tkeep   : OUT STD_LOGIC_VECTOR(3 DOWNTO 0);
        M_AXIS_MM2S_tlast   : OUT STD_LOGIC;
        M_AXIS_MM2S_tready  : IN STD_LOGIC;
        M_AXIS_MM2S_tvalid  : OUT STD_LOGIC;
        M_AXIS_CNTRL_tdata  : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        M_AXIS_CNTRL_tkeep  : OUT STD_LOGIC_VECTOR(3 DOWNTO 0);
        M_AXIS_CNTRL_tlast  : OUT STD_LOGIC;
        M_AXIS_CNTRL_tready : IN STD_LOGIC;
        M_AXIS_CNTRL_tvalid : OUT STD_LOGIC
    );
    end component;

    component ila_0
    port (
        clk    : IN STD_LOGIC;
        probe0 : IN STD_LOGIC_VECTOR(31 DOWNTO 0); 
        probe1 : IN STD_LOGIC_VECTOR(0 DOWNTO 0); 
        probe2 : IN STD_LOGIC_VECTOR(0 DOWNTO 0); 
        probe3 : IN STD_LOGIC_VECTOR(0 DOWNTO 0); 
        probe4 : IN STD_LOGIC_VECTOR(31 DOWNTO 0); 
        probe5 : IN STD_LOGIC_VECTOR(0 DOWNTO 0); 
        probe6 : IN STD_LOGIC_VECTOR(0 DOWNTO 0); 
        probe7 : IN STD_LOGIC_VECTOR(0 DOWNTO 0);
        probe8 : IN STD_LOGIC_VECTOR(0 DOWNTO 0);
        probe9 : IN STD_LOGIC_VECTOR(0 DOWNTO 0);
        probe10 : IN STD_LOGIC_VECTOR(0 DOWNTO 0)
    );
    end component;

begin

    -- Unused GPIO - seems to be dual-purpose, so just disable these.
    pl_gpio0 <= 'Z';
    pl_gpio1 <= 'Z';
    pl_gpio2 <= 'Z';
    pl_gpio3 <= 'Z';

    Irq_In_sys(0) <= Irq_Out;

    -- The PS DDR and fixed I/O pins are dedicated pins. They do not go to
    -- top-level ports.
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
            FCLK_RESET0_N     => Reset_n,
            FCLK_RESET1_N     => open,
            FIXED_IO_ddr_vrn  => open,
            FIXED_IO_ddr_vrp  => open,
            FIXED_IO_mio      => open,
            FIXED_IO_ps_clk   => open,
            FIXED_IO_ps_porb  => open,
            FIXED_IO_ps_srstb => open,
            Irq_in            => Irq_In_sys,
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
            M01_AXI_wvalid(0)  => M_AXI_wvalid,
            -- DMA
            S_AXIS_S2MM_tdata   => S_AXIS_S2MM_tdata,
            S_AXIS_S2MM_tkeep   => "1111",
            S_AXIS_S2MM_tlast   => S_AXIS_S2MM_tlast,
            S_AXIS_S2MM_tready  => S_AXIS_S2MM_tready,
            S_AXIS_S2MM_tvalid  => S_AXIS_S2MM_tvalid,
            S_AXIS_STS_tdata    => S_AXIS_STS_tdata,
            S_AXIS_STS_tkeep    => "1111",
            S_AXIS_STS_tlast    => S_AXIS_STS_tlast,
            S_AXIS_STS_tready   => S_AXIS_STS_tready,
            S_AXIS_STS_tvalid   => S_AXIS_STS_tvalid,
            mm2s_introut        => mm2s_introut,
            s2mm_introut        => s2mm_introut,
            M_AXIS_MM2S_tdata   => open,
            M_AXIS_MM2S_tkeep   => open,
            M_AXIS_MM2S_tlast   => open,
            M_AXIS_MM2S_tready  => '0',
            M_AXIS_MM2S_tvalid  => open,
            M_AXIS_CNTRL_tdata  => open,
            M_AXIS_CNTRL_tkeep  => open,
            M_AXIS_CNTRL_tlast  => open,
            M_AXIS_CNTRL_tready => '0',
            M_AXIS_CNTRL_tvalid => open
        );

    TestTrigger(0) <= Reg_BitOut(1);

    ILA: ila_0
    port map(
        clk    => Clk,
        probe0 => S_AXIS_S2MM_tdata,
        probe1 => std_logic_vector'(0 => S_AXIS_S2MM_tvalid),
        probe2 => std_logic_vector'(0 => S_AXIS_S2MM_tready),
        probe3 => std_logic_vector'(0 => S_AXIS_S2MM_tlast),
        probe4 => S_AXIS_STS_tdata, 
        probe5 => std_logic_vector'(0 => S_AXIS_STS_tvalid),
        probe6 => std_logic_vector'(0 => S_AXIS_STS_tready),
        probe7 => std_logic_vector'(0 => S_AXIS_STS_tlast),  
        probe8 => std_logic_vector'(0 => s2mm_introut),
        probe9 => std_logic_vector'(0 => Irq_Out),
        probe10 => TestTrigger
    );

    -- DMA test code. BlockFft now drives the two S2MM streams.
    --DMA_data_proc: process (Clk)
    --begin
    --    if (rising_edge(Clk)) then
    --        if (Reset_n = '0') then
    --            state <= INIT;
    --        else
    --            case State is
    --                when INIT =>
    --                    PktLen             <= TestPktLen;
    --                    S_AXIS_S2MM_tdata  <= (others => '0');
    --                    S_AXIS_S2MM_tvalid <= '1';
    --                    S_AXIS_S2MM_tlast  <= '0';
    --                    Count              <= to_unsigned(1, Count'length);
    --                    state              <= PACKET;

    --                when PACKET =>
    --                    if (S_AXIS_S2MM_tready = '1') then
    --                        Count <= Count + 1;
    --                        S_AXIS_S2MM_tdata <= Utils_resize(std_logic_vector(Count), 32);
    --                        S_AXIS_S2MM_tvalid <= '1';

    --                        if (Count = PktLen-1) then
    --                            S_AXIS_S2MM_tlast <= '1';
    --                        end if;

    --                        if (S_AXIS_S2MM_tlast = '1') then
    --                            S_AXIS_S2MM_tvalid <= '0';
    --                            S_AXIS_S2MM_tlast <= '0';
    --                            State <= INIT;
    --                        end if;
    --                    end if;

    --                when others => null;
    --            end case;

    --        end if;
    --    end if;
    --end process;

    --DMA_sts_proc: process (Clk)
    --begin
    --    if (rising_edge(Clk)) then
    --        if (Reset_n = '0') then
    --            StsState    <= INIT;
    --            PacketCount <= (others => '0');
    --        else
    --            case StsState is
    --                when INIT =>
    --                    if (State = INIT) then
    --                        StsCount          <= (others => '0');
    --                        S_AXIS_STS_tdata  <= x"50000000";
    --                        S_AXIS_STS_tvalid <= '1';
    --                        S_AXIS_STS_tlast  <= '0';
    --                        StsState          <= PACKET;
    --                    end if;

    --                when PACKET =>
    --                    if (S_AXIS_STS_tready = '1') then
    --                        StsCount <= StsCount + 1;

    --                        case to_integer(StsCount) is
    --                            when 0 =>
    --                                S_AXIS_STS_tdata <= std_logic_vector(PacketCount);
    --                                S_AXIS_STS_tvalid <= '1';
    --                            when 1 =>
    --                                S_AXIS_STS_tdata <= x"aaaaaaaa";
    --                                S_AXIS_STS_tvalid <= '1';
    --                            when 2 =>
    --                                S_AXIS_STS_tdata <= x"bbbbbbbb";
    --                                S_AXIS_STS_tvalid <= '1';
    --                            when 3 =>
    --                                S_AXIS_STS_tdata <= x"cccccccc";
    --                                S_AXIS_STS_tvalid <= '1';
    --                            when 4 =>
    --                                S_AXIS_STS_tdata <= x"dddddddd";
    --                                S_AXIS_STS_tvalid <= '1';
    --                                S_AXIS_STS_tlast <= '1';
    --                            when 5 =>
    --                                S_AXIS_STS_tvalid <= '0';
    --                                S_AXIS_STS_tlast <= '0';
    --                                PacketCount <= PacketCount + 1;
    --                                StsState <= INIT;
    --                            when others => null;
    --                        end case;
    --                    end if;

    --                when others => null;
    --            end case;

    --        end if;
    --    end if;
    --end process;

    -- AXI4-Lite bridge: PS M01_AXI -> Wishbone peripherals.
    U_Bridge: AXI4Lite_toWB
        generic map(
            NUM_PERIPHS => NUM_PERIPHS,
            PERIPHS     => PERIPHS,
            ADDR_WIDTH  => ADDR_WIDTH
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
            -- Wishbone side
            Cyc_o         => Wb_Cyc,
            Stb_o         => Wb_Stb,
            WE_o          => Wb_We,
            Adr_o         => Wb_Adr,
            Dat_o         => Wb_WrData,
            Sel_o         => Wb_Sel,
            Ack_i         => Wb_Ack,
            Err_i         => Wb_Err,
            Dat_i         => Wb_RdData,
            BusErr        => Bus_Err
        );

    Irq_in <= (
        IRQ_REG  => Reg_Irq,
        IRQ_MM2S => mm2s_introut,
        IRQ_S2MM => s2mm_introut
    );

    U_WbIrqCtrl: WbIrqCtrl
        generic map(
            ADDR_WIDTH => ADDR_WIDTH,
            NUM_IRQS   => NUM_IRQS
        )
        port map(
            Clk      => Clk,
            Rst_n    => Reset_n,
            Irq_in   => Irq_In,
            Irq_out  => Irq_Out,
            IrqNum_o => Irq_Num,
            Cyc_i    => Wb_Cyc(PERIPH_IRQCTRL),
            Stb_i    => Wb_Stb(PERIPH_IRQCTRL),
            WE_i     => Wb_We,
            Adr_i    => Wb_Adr,
            Dat_i    => Wb_WrData,
            Sel_i    => Wb_Sel,
            Ack_o    => Wb_Ack(PERIPH_IRQCTRL),
            Err_o    => Wb_Err(PERIPH_IRQCTRL),
            Dat_o    => Wb_RdData(PERIPH_IRQCTRL)
        );

    -- Test registers.
    -- RW0 and RW1 hold data. RO0 reads back RW0. RO1 is a free-running counter.
    Reg_In(0) <= Reg_Out(TEST_REG_LOOP);
    Reg_In(1) <= std_logic_vector(Counter);

    TestPktLen <= unsigned(Reg_Out(TEST_REG_PKTLEN)(TestPktLen'range));

    Counter_proc: process (Clk)
    begin
        if (rising_edge(Clk)) then
            if (Reset_n = '0') then
                Counter <= (others => '0');
            else
                Counter <= Counter + 1;
            end if;
        end if;
    end process;

    U_WbReg32: WbReg32
        generic map(
            ADDR_WIDTH  => ADDR_WIDTH,
            NUM_RW_REGS => NUM_TEST_REGS,
            NUM_R_REGS  => 2,
            NUM_CTRL    => 4,
            NUM_IRQS    => 1,
            INIT_VALUES => TEST_REG_INIT
        )
        port map(
            Clk          => Clk,
            Rst_n        => Reset_n,
            Irq_i        => (others => '0'),
            Irq_o        => Reg_Irq,
            Cyc_i        => Wb_Cyc(PERIPH_REG),
            Stb_i        => Wb_Stb(PERIPH_REG),
            WE_i         => Wb_We,
            Adr_i        => Wb_Adr,
            Dat_i        => Wb_WrData,
            Sel_i        => Wb_Sel,
            Ack_o        => Wb_Ack(PERIPH_REG),
            Err_o        => Wb_Err(PERIPH_REG),
            Dat_o        => Wb_RdData(PERIPH_REG),
            BitOut       => Reg_BitOut,
            RegOut       => Reg_Out,
            RegIn        => Reg_In,
            RegOutStrobe => open,
            RegInStrobe  => open
        );

    -- AD9361 interface, peripheral 2.
    U_AD9361: Wb_AD9361_v010
        generic map(
            DATACLK_FREQ_HZ => DATACLK_FREQ_HZ,
            INTERFACE_MODE  => INTERFACE_MODE,
            FPGA_TECHNOLOGY => FPGA_TECHNOLOGY,
            SPI_CLK_DIV     => SPI_CLK_DIV,
            ADDR_WIDTH      => ADDR_WIDTH
        )
        port map(
            SysClk           => Clk,
            Reset_n          => Reset_n,
            Ena              => '1',
            Tx_on            => '0',
            Rx_on            => '0',
            -- Wb peripheral bus
            Cyc_i            => Wb_Cyc(PERIPH_AD9361),
            Stb_i            => Wb_Stb(PERIPH_AD9361),
            WE_i             => Wb_We,
            Adr_i            => Wb_Adr,
            Dat_i            => Wb_WrData,
            Sel_i            => Wb_Sel,
            Ack_o            => Wb_Ack(PERIPH_AD9361),
            Err_o            => Wb_Err(PERIPH_AD9361),
            Dat_o            => Wb_RdData(PERIPH_AD9361),
            -- Sample stream AXIS
            M_AXIS_Rx_tvalid => S_Rx_tvalid,
            M_AXIS_Rx_tready => S_Rx_tready,
            M_AXIS_Rx_tdata  => S_Rx_tdata,
            S_AXIS_Tx_tvalid => M_Tx_tvalid,
            S_AXIS_Tx_tready => M_Tx_tready,
            S_AXIS_Tx_tdata  => M_Tx_tdata,
            Tx_Done          => Tx_Done,
            Rx1_Lmt_High     => open,
            Rx1_Adc_High     => open,
            Rx2_Lmt_High     => open,
            Rx2_Adc_High     => open,
            Rx_Overflow      => open,
            Tx_Underflow     => open,
            -- RFIC interface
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

    -- FFT of the RX samples, peripheral 3. The RX stream has no backpressure.
    -- Each word is one sample: Q in [27:16], I in [11:0].
    S_Rx_tready <= '1';

    U_BlockFft: BlockFft
        generic map(
            ADDR_WIDTH       => ADDR_WIDTH,
            SAMPLE_WIDTH     => 12,
            DMA_LENGTH_WIDTH => DMA_LENGTH_WIDTH,
            MAX_FFT_BLK_EXP  => 12
        )
        port map(
            Reset_n      => Reset_n,
            Clk          => Clk,
            -- Wb peripheral bus
            Cyc_i        => Wb_Cyc(PERIPH_FFT),
            Stb_i        => Wb_Stb(PERIPH_FFT),
            WE_i         => Wb_We,
            Adr_i        => Wb_Adr,
            Dat_i        => Wb_WrData,
            Sel_i        => Wb_Sel,
            Ack_o        => Wb_Ack(PERIPH_FFT),
            Err_o        => Wb_Err(PERIPH_FFT),
            Dat_o        => Wb_RdData(PERIPH_FFT),
            -- Sample input.
            I_in         => S_Rx_tdata(11 downto 0),
            Q_in         => S_Rx_tdata(27 downto 16),
            ND           => S_Rx_tvalid,
            -- DMA S2MM data and status streams.
            M_Fft_tdata  => S_AXIS_S2MM_tdata,
            M_Fft_tvalid => S_AXIS_S2MM_tvalid,
            M_Fft_tready => S_AXIS_S2MM_tready,
            M_Fft_tlast  => S_AXIS_S2MM_tlast,
            M_Sts_tdata  => S_AXIS_STS_tdata,
            M_Sts_tvalid => S_AXIS_STS_tvalid,
            M_Sts_tready => S_AXIS_STS_tready,
            M_Sts_tlast  => S_AXIS_STS_tlast
        );

end architecture;
