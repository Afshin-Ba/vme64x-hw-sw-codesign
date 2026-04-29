library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity PL_SIDE_IP_v1_0 is
	generic (
		-- Users to add parameters here

		-- User parameters ends
		-- Do not modify the parameters beyond this line


		-- Parameters of Axi Slave Bus Interface S00_AXI
		C_S00_AXI_DATA_WIDTH	: integer	:= 32;
		C_S00_AXI_ADDR_WIDTH	: integer	:= 32
	);
	port (
		-- Users to add ports here
        LOGIC_RESET_IN  : in std_logic;
        DIP_SW_IN       : in std_logic_vector(1 downto 0);
        FPGA_ALIVE_OUT  : out std_logic;
        -------------------------------------------------------------------------
        -- VME bus interface
        -------------------------------------------------------------------------
        a31_a28    : out std_logic_vector(3 downto 0);
        am         : out std_logic_vector(4 downto 0);
        ga4_ga3    : out std_logic_vector(1 downto 0);
        lword_n    : out std_logic;
        iack_n     : out std_logic;
        write_n    : out std_logic;

        a3_a1      : inout std_logic_vector(3 downto 1);
        as_n       : inout std_logic;
        ds1_n      : inout std_logic;
        ds0_n      : inout std_logic;
        dtack_n    : inout std_logic;
        berr_n     : in    std_logic;
        data       : inout std_logic_vector(7 downto 0);
    
        irqf2p_61       : out std_logic;
--        irqf2p_61_done  : in std_logic;
    
        ---------------------------------------------------------------------
        -- Interrupt handler lines
        ---------------------------------------------------------------------
        irq3_n     : in std_logic;
        bg2in_n    : in std_logic;
        bg2out_n   : out std_logic;
        bbsy_n     : inout std_logic;
        br2_n      : inout std_logic;
        iackout_n  : out std_logic;
    
        irqf2p_62       : out std_logic;
--        irqf2p_62_data  : out std_logic_vector(7 downto 0);
--        irqf2p_62_done  : in std_logic;
        -------------------------------------------------------------------------
        -- Interrupter
        -------------------------------------------------------------------------
        irq4_n              : out std_logic;
        iackin_n            : in std_logic;
--        irq4_req_init       : in    std_logic;
--        irq4_req_status_id  : in    std_logic_vector(7 downto 0);
		-- User ports ends
		-- Do not modify the ports beyond this line


		-- Ports of Axi Slave Bus Interface S00_AXI
		s00_axi_aclk	: in std_logic;
		s00_axi_aresetn	: in std_logic;
		s00_axi_awaddr	: in std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_awprot	: in std_logic_vector(2 downto 0);
		s00_axi_awvalid	: in std_logic;
		s00_axi_awready	: out std_logic;
		s00_axi_wdata	: in std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_wstrb	: in std_logic_vector((C_S00_AXI_DATA_WIDTH/8)-1 downto 0);
		s00_axi_wvalid	: in std_logic;
		s00_axi_wready	: out std_logic;
		s00_axi_bresp	: out std_logic_vector(1 downto 0);
		s00_axi_bvalid	: out std_logic;
		s00_axi_bready	: in std_logic;
		s00_axi_araddr	: in std_logic_vector(C_S00_AXI_ADDR_WIDTH-1 downto 0);
		s00_axi_arprot	: in std_logic_vector(2 downto 0);
		s00_axi_arvalid	: in std_logic;
		s00_axi_arready	: out std_logic;
		s00_axi_rdata	: out std_logic_vector(C_S00_AXI_DATA_WIDTH-1 downto 0);
		s00_axi_rresp	: out std_logic_vector(1 downto 0);
		s00_axi_rvalid	: out std_logic;
		s00_axi_rready	: in std_logic
	);
end PL_SIDE_IP_v1_0;

architecture arch_imp of PL_SIDE_IP_v1_0 is

	-- component declaration
	component PL_SIDE_IP_v1_0_S00_AXI is
		generic (
		C_S_AXI_DATA_WIDTH	: integer	:= 32;
		C_S_AXI_ADDR_WIDTH	: integer	:= 5
		);
		port (
		
        LOGIC_RESET_IN  : in std_logic;
        DIP_SW_IN       : in std_logic_vector(1 downto 0);
        FPGA_ALIVE_OUT  : out std_logic;
        -------------------------------------------------------------------------
        -- VME bus interface
        -------------------------------------------------------------------------
        a31_a28    : out std_logic_vector(3 downto 0);
        am         : out std_logic_vector(4 downto 0);
        ga4_ga3    : out std_logic_vector(1 downto 0);
        lword_n    : out std_logic;
        iack_n     : out std_logic;
        write_n    : out std_logic;

        a3_a1      : inout std_logic_vector(3 downto 1);
        as_n       : inout std_logic;
        ds1_n      : inout std_logic;
        ds0_n      : inout std_logic;
        dtack_n    : inout std_logic;
        berr_n     : in    std_logic;
        data       : inout std_logic_vector(7 downto 0);
    
        irqf2p_61       : out std_logic;
--        irqf2p_61_done  : in std_logic;
    
        ---------------------------------------------------------------------
        -- Interrupt handler lines
        ---------------------------------------------------------------------
        irq3_n     : in std_logic;
        bg2in_n    : in std_logic;
        bg2out_n   : out std_logic;
        bbsy_n     : inout std_logic;
        br2_n      : inout std_logic;
        iackout_n  : out std_logic;
    
        irqf2p_62       : out std_logic;
--        irqf2p_62_data  : out std_logic_vector(7 downto 0);
--        irqf2p_62_done  : in std_logic;
        -------------------------------------------------------------------------
        -- Interrupter
        -------------------------------------------------------------------------
        irq4_n              : out std_logic;
        iackin_n            : in std_logic;	
		
		S_AXI_ACLK	: in std_logic;
		S_AXI_ARESETN	: in std_logic;
		S_AXI_AWADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		S_AXI_AWPROT	: in std_logic_vector(2 downto 0);
		S_AXI_AWVALID	: in std_logic;
		S_AXI_AWREADY	: out std_logic;
		S_AXI_WDATA	: in std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		S_AXI_WSTRB	: in std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
		S_AXI_WVALID	: in std_logic;
		S_AXI_WREADY	: out std_logic;
		S_AXI_BRESP	: out std_logic_vector(1 downto 0);
		S_AXI_BVALID	: out std_logic;
		S_AXI_BREADY	: in std_logic;
		S_AXI_ARADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		S_AXI_ARPROT	: in std_logic_vector(2 downto 0);
		S_AXI_ARVALID	: in std_logic;
		S_AXI_ARREADY	: out std_logic;
		S_AXI_RDATA	: out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		S_AXI_RRESP	: out std_logic_vector(1 downto 0);
		S_AXI_RVALID	: out std_logic;
		S_AXI_RREADY	: in std_logic
		);
	end component PL_SIDE_IP_v1_0_S00_AXI;

begin

-- Instantiation of Axi Bus Interface S00_AXI
PL_SIDE_IP_v1_0_S00_AXI_inst : PL_SIDE_IP_v1_0_S00_AXI
	generic map (
		C_S_AXI_DATA_WIDTH	=> C_S00_AXI_DATA_WIDTH,
		C_S_AXI_ADDR_WIDTH	=> C_S00_AXI_ADDR_WIDTH
	)
	port map (
        LOGIC_RESET_IN  => LOGIC_RESET_IN,
        DIP_SW_IN       => DIP_SW_IN,
        FPGA_ALIVE_OUT  => FPGA_ALIVE_OUT,
        -------------------------------------------------------------------------
        -- VME bus interface
        -------------------------------------------------------------------------
        a31_a28 => a31_a28,
        am      => am,
        ga4_ga3 => ga4_ga3,
        lword_n => lword_n,
        iack_n  => iack_n,
        write_n => write_n,

        a3_a1   => a3_a1,
        as_n    => as_n,
        ds1_n   => ds1_n,
        ds0_n   => ds0_n,
        dtack_n => dtack_n,
        berr_n  => berr_n,
        data    => data,
    
        irqf2p_61 => irqf2p_61,
--        irqf2p_61_done  : in std_logic;
    
        ---------------------------------------------------------------------
        -- Interrupt handler lines
        ---------------------------------------------------------------------
        irq3_n      => irq3_n,
        bg2in_n     => bg2in_n,
        bg2out_n    => bg2out_n,
        bbsy_n      => bbsy_n,
        br2_n       => br2_n,
        iackout_n   => iackout_n,
    
        irqf2p_62   => irqf2p_62,
--        irqf2p_62_data  : out std_logic_vector(7 downto 0);
--        irqf2p_62_done  : in std_logic;
        -------------------------------------------------------------------------
        -- Interrupter
        -------------------------------------------------------------------------
        irq4_n      => irq4_n,
        iackin_n    => iackin_n,
        	   
		S_AXI_ACLK	=> s00_axi_aclk,
		S_AXI_ARESETN	=> s00_axi_aresetn,
		S_AXI_AWADDR	=> s00_axi_awaddr,
		S_AXI_AWPROT	=> s00_axi_awprot,
		S_AXI_AWVALID	=> s00_axi_awvalid,
		S_AXI_AWREADY	=> s00_axi_awready,
		S_AXI_WDATA	=> s00_axi_wdata,
		S_AXI_WSTRB	=> s00_axi_wstrb,
		S_AXI_WVALID	=> s00_axi_wvalid,
		S_AXI_WREADY	=> s00_axi_wready,
		S_AXI_BRESP	=> s00_axi_bresp,
		S_AXI_BVALID	=> s00_axi_bvalid,
		S_AXI_BREADY	=> s00_axi_bready,
		S_AXI_ARADDR	=> s00_axi_araddr,
		S_AXI_ARPROT	=> s00_axi_arprot,
		S_AXI_ARVALID	=> s00_axi_arvalid,
		S_AXI_ARREADY	=> s00_axi_arready,
		S_AXI_RDATA	=> s00_axi_rdata,
		S_AXI_RRESP	=> s00_axi_rresp,
		S_AXI_RVALID	=> s00_axi_rvalid,
		S_AXI_RREADY	=> s00_axi_rready
	);

	-- Add user logic here

	-- User logic ends

end arch_imp;
