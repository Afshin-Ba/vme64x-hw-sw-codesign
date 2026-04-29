library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity localbus_top is
  port (
    CLK         : in  std_logic;
    LOGIC_RESET : in  std_logic;  -- active high
    DIP_SW      : in std_logic_vector(1 downto 0);
    FPGA_ALIVE  : out std_logic;

    -------------------------------------------------------------------------
    -- Control interface (from AXI-side registers / higher-level module)
    -------------------------------------------------------------------------
    CTRL_CE    : in  std_logic;
    CTRL_WRITE : in  std_logic;
    CTRL_READ  : in  std_logic;

    ADDR_IN    : in  std_logic_vector(31 downto 0);
    WDATA_IN   : in  std_logic_vector(7 downto 0);
    AM_IN      : in  std_logic_vector(4 downto 0);
    GA_IN      : in  std_logic_vector(1 downto 0);

    DONE       : out std_logic;
    RDATA_OUT  : out std_logic_vector(7 downto 0);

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
    irqf2p_61_done  : in std_logic;
    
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
    irqf2p_62_data  : out std_logic_vector(7 downto 0);
    irqf2p_62_done  : in std_logic;
    -------------------------------------------------------------------------
    -- Interrupter
    -------------------------------------------------------------------------
    irq4_n              : out std_logic;
    iackin_n            : in std_logic;
    irq4_req_init       : in    std_logic;
    irq4_req_status_id  : in    std_logic_vector(7 downto 0)
    
  );
end entity;

architecture rtl of localbus_top is

  ---------------------------------------------------------------------------
  -- Reset sync
  ---------------------------------------------------------------------------
  signal rst_meta : std_logic := '0';
  signal rst_sync : std_logic := '0';

  ---------------------------------------------------------------------------
  -- Heartbeat
  ---------------------------------------------------------------------------
  signal hb_cnt   : unsigned(25 downto 0) := (others => '0');
  signal hb_led_r : std_logic := '0';

  ---------------------------------------------------------------------------
  -- Request latching
  ---------------------------------------------------------------------------
  signal lat_is_wr  : std_logic := '0';
  signal lat_is_rd  : std_logic := '0';
  signal lat_addr   : std_logic_vector(31 downto 0) := (others => '0');
  signal lat_wdata  : std_logic_vector(7 downto 0)  := (others => '0');
  signal lat_am     : std_logic_vector(4 downto 0)  := (others => '0');
  signal lat_ga     : std_logic_vector(1 downto 0)  := (others => '0');

  ---------------------------------------------------------------------------
  -- Outputs to PS-side regs
  ---------------------------------------------------------------------------
  signal done_r      : std_logic := '1';
  signal rdata_out_r : std_logic_vector(7 downto 0) := (others => '0');

  ---------------------------------------------------------------------------
  -- Master instance control signals
  ---------------------------------------------------------------------------
  signal mst_start_s      : std_logic := '0';
  signal mst_write_n_s    : std_logic := '1';
  signal mst_a31_a28_s    : std_logic_vector(3 downto 0) := (others => '0');
  signal mst_a3_a1_s      : std_logic_vector(3 downto 1) := (others => '0');
  signal mst_am_s         : std_logic_vector(4 downto 0) := (others => '0');
  signal mst_ga_s         : std_logic_vector(1 downto 0) := (others => '0');
  signal mst_data_in_s    : std_logic_vector(7 downto 0) := (others => '0');
  signal mst_data_out_s   : std_logic_vector(7 downto 0) := (others => '0');
  signal mst_done_s       : std_logic := '0';
  signal mst_error_s      : std_logic := '0';
  signal mst_busy_s       : std_logic := '0';
  
  -------------------------------------------------------------------------
  -- Master bus-drive controls
  -------------------------------------------------------------------------
  signal mst_addr_oe     : std_logic := '0';
  signal mst_as_oe       : std_logic := '0';
  signal mst_ds1_oe      : std_logic := '0';
  signal mst_ds0_oe      : std_logic := '0';
  signal mst_data_oe     : std_logic := '0';
  signal mst_bg2out_n_oe : std_logic := '0';
  signal mst_br2_oe      : std_logic := '0';
  
  signal mst_a31_a28_reg  : std_logic_vector(3 downto 0) := (others => '0');
  signal mst_a3_a1_reg    : std_logic_vector(3 downto 1) := (others => '0');
  signal mst_am_reg       : std_logic_vector(4 downto 0) := (others => '0');
  signal mst_ga_reg       : std_logic_vector(1 downto 0) := (others => '0');
  signal mst_write_n_reg  : std_logic := '1';
  signal mst_data_in_reg  : std_logic_vector(7 downto 0) := (others => '0');
  
    ---------------------------------------------------------------------------
  -- Slave bus-drive controls
  ---------------------------------------------------------------------------
  
--  signal slv_dtack_oe : std_logic := '0';
--  signal slv_berr_oe  : std_logic := '0';
--  signal slv_data_oe  : std_logic := '0';
--  signal slv_data_out : std_logic_vector(7 downto 0) := (others => '0');
  
  ---------------------------------------------------------------------------
  -- Handler bus-drive controls
  ---------------------------------------------------------------------------
  
  signal hdl_br2_oe      : std_logic := '0';
  signal hdl_bbsy_oe     : std_logic := '0';
  signal hdl_as_oe       : std_logic := '0';
  signal hdl_ds1_oe      : std_logic := '0';
  signal hdl_ds0_oe      : std_logic := '0';
  signal hdl_iackout_oe  : std_logic := '0';
  signal hdl_a3_a1_oe    : std_logic := '0';
  signal hdl_a3_a1_out   : std_logic_vector(3 downto 1) := (others => '0');
  signal hdl_bg2out_n_oe : std_logic := '0';
  
  signal irq3_n_hdl      : std_logic := '1';
  ---------------------------------------------------------------------------
  -- Interrupter bus-drive controls
  ---------------------------------------------------------------------------  
  
  signal intr_irq4_oe   : std_logic := '0';
  signal intr_dtack_oe  : std_logic := '0';
  signal intr_data_oe   : std_logic := '0';
  signal intr_data_out  : std_logic_vector(7 downto 0) := (others => '0');
  
  signal irq4_req_init_inter    : std_logic := '0';
  ---------------------------------------------------------------------------
  -- Top-level FSM
  ---------------------------------------------------------------------------
  type ctrl_state_t is (
    S0_IDLE,
    S1_LATCH,
    S2_PULSE_START,
    S3_WAIT_MASTER,
    S4_FINISH
  );
  signal ctrl_state : ctrl_state_t := S0_IDLE;

begin

  irq3_n_hdl <= irq3_n when DIP_SW = "10" else '1';
  irq4_req_init_inter <= irq4_req_init when DIP_SW = "11" else '0';
  ---------------------------------------------------------------------------
  -- Outputs
  ---------------------------------------------------------------------------
  DONE       <= done_r;
  RDATA_OUT  <= rdata_out_r;
  FPGA_ALIVE <= hb_led_r;

  ---------------------------------------------------------------------------
  -- VME master instance
  ---------------------------------------------------------------------------
  u_vme_master : entity work.vme_master
    port map (
      clk            => CLK,
      rst            => rst_sync,

      mst_start      => mst_start_s,
      mst_write_n    => mst_write_n_s,
      mst_a31_a28_in => mst_a31_a28_s,
      mst_a3_a1_in   => mst_a3_a1_s,
      mst_am_in      => mst_am_s,
      mst_ga_in      => mst_ga_s,
      mst_data_in    => mst_data_in_s,
      mst_data_out   => mst_data_out_s,
      mst_done       => mst_done_s,
      mst_error      => mst_error_s,
      mst_busy       => mst_busy_s,
      
      mst_addr_oe    => mst_addr_oe,
      mst_as_oe      => mst_as_oe,
      mst_ds1_oe     => mst_ds1_oe,
      mst_ds0_oe     => mst_ds0_oe,
      mst_data_oe    => mst_data_oe,

      mst_a31_a28_reg  => mst_a31_a28_reg,
      mst_a3_a1_reg    => mst_a3_a1_reg,
      mst_am_reg       => mst_am_reg,
      mst_ga_reg       => mst_ga_reg,
      mst_write_n_reg  => mst_write_n_reg,
      mst_data_in_reg  => mst_data_in_reg,
      
      dtack_n        => dtack_n,
      berr_n         => berr_n,
      data           => data,
      
      irqf2p_61      => irqf2p_61,
      irqf2p_61_done => irqf2p_61_done,
      mst_br2_oe     => mst_br2_oe,
      bg2in_n        => bg2in_n,
      bg2out_n_oe    => mst_bg2out_n_oe
    );
  ---------------------------------------------------------------------------
  -- vme slave irq handler
  ---------------------------------------------------------------------------
u_vme_slave_irq_handler : entity work.vme_slave_irq_handler
    port map (
            ---------------------------------------------------------------------
        -- Clock and reset
        ---------------------------------------------------------------------
        clk            => CLK,
        rst            => rst_sync,

        ---------------------------------------------------------------------
        -- Slave address/control lines
        ---------------------------------------------------------------------
--        a31_a28        => a31_a28,
--        am             => am,
--        ga4_ga3        => ga4_ga3,
--        lword_n        => lword_n,
--        iack_n         => iack_n,
--        write_n        => write_n,
--        as_n           => as_n,
        ---------------------------------------------------------------------
        -- Shared VME bus lines
        ---------------------------------------------------------------------
        a3_a1          => a3_a1,
        ds1_n          => ds1_n,
        ds0_n          => ds0_n,
        data           => data,
        
        ---------------------------------------------------------------------
        -- Slave lines
        ---------------------------------------------------------------------
--        slv_dtack_oe => slv_dtack_oe,
--        slv_berr_oe  => slv_berr_oe,
--        slv_data_oe => slv_data_oe,
--        slv_data_out => slv_data_out,

        ---------------------------------------------------------------------
        -- Interrupt handler / arbitration lines
        ---------------------------------------------------------------------
        irq3_n         => irq3_n_hdl,
        bg2in_n        => bg2in_n,
        bg2out_n_oe    => hdl_bg2out_n_oe,
        bbsy_n         => bbsy_n,
        dtack_n        => dtack_n,
        
        hdl_br2_oe     => hdl_br2_oe,
        hdl_bbsy_oe    => hdl_bbsy_oe,
        hdl_as_oe      => hdl_as_oe,
        hdl_ds1_oe     => hdl_ds1_oe,
        hdl_ds0_oe     => hdl_ds0_oe,
        hdl_iackout_oe => hdl_iackout_oe,
        hdl_a3_a1_oe   => hdl_a3_a1_oe,
        hdl_a3_a1_out  => hdl_a3_a1_out,
        
        irqf2p_62      => irqf2p_62,
        irqf2p_62_data => irqf2p_62_data,
        irqf2p_62_done => irqf2p_62_done,

        ---------------------------------------------------------------------
        -- Interrupter lines
        ---------------------------------------------------------------------
        iackin_n           => iackin_n,
        irq4_req_init      => irq4_req_init_inter,
        irq4_req_status_id => irq4_req_status_id,
        
        intr_irq4_oe       => intr_irq4_oe,
        intr_dtack_oe      => intr_dtack_oe,
        intr_data_oe       => intr_data_oe,
        intr_data_out      => intr_data_out
    );
            
   -------------------------------------------------------------------------
   -- Master driving
   -------------------------------------------------------------------------             
   a31_a28 <= mst_a31_a28_reg when (mst_addr_oe = '1' and DIP_SW = "00") else (others => 'Z');
   am      <= mst_am_reg      when (mst_addr_oe = '1' and DIP_SW = "00") else (others => 'Z');
   ga4_ga3 <= mst_ga_reg      when (mst_addr_oe = '1' and DIP_SW = "00") else (others => 'Z');
   lword_n <= '1'             when (mst_addr_oe = '1' and DIP_SW = "00") else 'Z';
   iack_n  <= '1'             when (mst_addr_oe = '1' and DIP_SW = "00") else 'Z';
   write_n <= mst_write_n_reg when (mst_addr_oe = '1' and DIP_SW = "00") else 'Z';
   
   -------------------------------------------------------------------------
   -- Slave driving
   ------------------------------------------------------------------------- 
--   berr_n   <= '0' when (slv_berr_oe = '1' and DIP_SW = "01") else 'Z';
   
   
   -------------------------------------------------------------------------
   -- Interrupt handler
   -------------------------------------------------------------------------
   bbsy_n    <= '0' when (hdl_bbsy_oe = '1' and DIP_SW = "10") else 'Z';
   iackout_n <= '0' when (hdl_iackout_oe = '1' and DIP_SW = "10") else 'Z';
   
   -------------------------------------------------------------------------
   -- Interrupter driving
   ------------------------------------------------------------------------- 
   
   irq4_n   <= '0' when (intr_irq4_oe = '1' and DIP_SW = "11") else 'Z';
   dtack_n  <= '0' when (intr_dtack_oe = '1' and DIP_SW = "11") else 'Z';
      
   -------------------------------------------------------------------------
   -- Shared master/interrupt handler driving
   ------------------------------------------------------------------------- 
   bg2out_n  <= '0' when (mst_bg2out_n_oe = '1' and DIP_SW = "00") or (hdl_bg2out_n_oe = '1' and DIP_SW = "10") else 'Z';
   br2_n     <= '0' when (mst_br2_oe = '1' and DIP_SW = "00") or (hdl_br2_oe = '1' and DIP_SW = "10") else 'Z';
   as_n      <= '0' when (mst_as_oe = '1' and DIP_SW = "00") or (hdl_as_oe = '1' and DIP_SW = "10") else 'Z';
   ds1_n     <= '0' when (mst_ds1_oe = '1' and DIP_SW = "00") or (hdl_ds1_oe = '1' and DIP_SW = "10") else 'Z';
   ds0_n     <= '0' when (mst_ds0_oe = '1' and DIP_SW = "00") or (hdl_ds0_oe = '1' and DIP_SW = "10")  else 'Z';
   a3_a1     <= mst_a3_a1_reg when (mst_addr_oe = '1' and DIP_SW = "00") else
                hdl_a3_a1_out when (hdl_a3_a1_oe = '1' and DIP_SW = "10") else
                (others => 'Z');

   data      <= mst_data_in_reg when (mst_data_oe = '1' and DIP_SW = "00") else
                intr_data_out when (intr_data_oe = '1' and DIP_SW = "11") else
                (others => 'Z');

  ---------------------------------------------------------------------------
  -- Reset synchronizer
  ---------------------------------------------------------------------------
  process (CLK, LOGIC_RESET)
  begin
    if LOGIC_RESET = '1' then
      rst_meta <= '1';
      rst_sync <= '1';
    elsif rising_edge(CLK) then
      rst_meta <= '0';
      rst_sync <= rst_meta;
    end if;
  end process;

  ---------------------------------------------------------------------------
  -- Heartbeat
  ---------------------------------------------------------------------------
  process (CLK)
  begin
    if rising_edge(CLK) then
      if rst_sync = '1' then
        hb_cnt   <= (others => '0');
        hb_led_r <= '0';
      else
        hb_cnt <= hb_cnt + 1;

        if hb_cnt = 0 then
          hb_led_r <= not hb_led_r;
        end if;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------------
  -- Control FSM that launches VME master read/write cycles
  ---------------------------------------------------------------------------
  process (CLK)
    variable ce_cmd    : std_logic;
    variable write_cmd : std_logic;
    variable read_cmd  : std_logic;
  begin
    if rising_edge(CLK) then
      if rst_sync = '1' then
        ctrl_state     <= S0_IDLE;

        lat_is_wr      <= '0';
        lat_is_rd      <= '0';
        lat_addr       <= (others => '0');
        lat_wdata      <= (others => '0');
        lat_am         <= (others => '0');
        lat_ga         <= (others => '0');

        mst_start_s    <= '0';
        mst_write_n_s  <= '1';
        mst_a31_a28_s  <= (others => '0');
        mst_a3_a1_s    <= (others => '0');
        mst_am_s       <= (others => '0');
        mst_ga_s       <= (others => '0');
        mst_data_in_s  <= (others => '0');

        done_r         <= '1';
        rdata_out_r    <= (others => '0');

      else
        ce_cmd    := CTRL_CE;
        write_cmd := CTRL_WRITE;
        read_cmd  := CTRL_READ;

        mst_start_s <= '0';

        case ctrl_state is

          when S0_IDLE =>
            done_r <= '1';

            lat_is_wr <= '0';
            lat_is_rd <= '0';

            if (ce_cmd = '1') and ((write_cmd xor read_cmd) = '1') then
              lat_is_wr <= write_cmd;
              lat_is_rd <= read_cmd;
              lat_addr  <= ADDR_IN;
              lat_wdata <= WDATA_IN;
              lat_am    <= AM_IN;
              lat_ga    <= GA_IN;

              done_r    <= '0';
              ctrl_state <= S1_LATCH;
            end if;

          when S1_LATCH =>
            -----------------------------------------------------------------
            -- Feed VME master from latched request
            -----------------------------------------------------------------
            mst_a31_a28_s <= lat_addr(31 downto 28);
            mst_a3_a1_s   <= lat_addr(3 downto 1);
            mst_am_s      <= lat_am;
            mst_ga_s      <= lat_ga;
            mst_write_n_s <= not lat_is_wr;  -- write_cmd=1 => write_n=0
            mst_data_in_s <= lat_wdata;

            ctrl_state <= S2_PULSE_START;

          when S2_PULSE_START =>
            mst_start_s <= '1';
            ctrl_state  <= S3_WAIT_MASTER;

          when S3_WAIT_MASTER =>
            if mst_done_s = '1' then
              if lat_is_rd = '1' then
                rdata_out_r <= mst_data_out_s;
              end if;
              ctrl_state <= S4_FINISH;

            elsif mst_error_s = '1' then
              ctrl_state <= S4_FINISH;
            end if;

          when S4_FINISH =>
            done_r     <= '1';
            ctrl_state <= S0_IDLE;

          when others =>
            ctrl_state <= S0_IDLE;

        end case;
      end if;
    end if;
  end process;

end architecture;