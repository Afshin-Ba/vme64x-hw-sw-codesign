library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vme_master is
    port (
        ---------------------------------------------------------------------
        -- Clock and reset
        ---------------------------------------------------------------------
        clk          : in    std_logic;
        rst          : in    std_logic;

        ---------------------------------------------------------------------
        -- Local control interface
        ---------------------------------------------------------------------
        mst_start      : in    std_logic;
        mst_write_n    : in    std_logic;  -- '1' = read, '0' = write
        mst_a31_a28_in : in    std_logic_vector(3 downto 0);
        mst_a3_a1_in   : in    std_logic_vector(3 downto 1);
        mst_am_in      : in    std_logic_vector(4 downto 0);
        mst_ga_in      : in    std_logic_vector(1 downto 0);
        mst_data_in    : in    std_logic_vector(7 downto 0);
        mst_data_out   : out   std_logic_vector(7 downto 0);
        mst_done       : out   std_logic;
        mst_error      : out   std_logic;
        mst_busy       : out   std_logic;

        ---------------------------------------------------------------------
        -- address/control lines
        ---------------------------------------------------------------------
        
        mst_addr_oe  : out std_logic;
        mst_as_oe    : out std_logic;
        mst_ds1_oe   : out std_logic;
        mst_ds0_oe   : out std_logic;
        mst_data_oe  : out std_logic;
        
        mst_a31_a28_reg  : out std_logic_vector(3 downto 0);
        mst_a3_a1_reg    : out std_logic_vector(3 downto 1);
        mst_am_reg       : out std_logic_vector(4 downto 0);
        mst_ga_reg       : out std_logic_vector(1 downto 0);
        mst_write_n_reg  : out std_logic;
        mst_data_in_reg  : out std_logic_vector(7 downto 0);
        
        ---------------------------------------------------------------------
        -- Shared VME bus lines
        ---------------------------------------------------------------------
        dtack_n      : in std_logic;
        berr_n       : in std_logic;
        data         : in std_logic_vector(7 downto 0);
        
        irqf2p_61       : out std_logic;
        irqf2p_61_done  : in std_logic;
        mst_br2_oe      : out std_logic;
        bg2in_n         : in std_logic;
        bg2out_n_oe     : out std_logic
    );
end entity;

architecture rtl of vme_master is
    
    signal bg_sync1     : std_logic := '0';
    signal bg_sync2     : std_logic := '0';
    signal bg_prev      : std_logic := '0';
    signal bg_fall      : std_logic := '0';
    
    signal irqf2p_61_done_sync1     : std_logic := '0';
    signal irqf2p_61_done_sync2     : std_logic := '0';
    signal irqf2p_61_done_prev      : std_logic := '0';
    signal irqf2p_61_done_rise      : std_logic := '0';
    signal irqf2p_61_done_pending   : std_logic := '0';
    -------------------------------------------------------------------------
    -- Master FSM
    -------------------------------------------------------------------------
    type master_state_t is (
        M_IDLE,
        MST_REQUEST_BUS,
        MST_BUS_GRANT,
        M_PS_SERVICE_ROUTINE,
        M_ADDR_PHASE,
        M_WAIT_AS_DELAY,
        M_AS_PHASE,
        M_WAIT_DS_DELAY,
        M_WAIT_PREV_RELEASE,
        M_WAIT_ACK,
        M_RELEASE
    );
    signal master_state : master_state_t := M_IDLE;
    signal prev_master_state: master_state_t := M_IDLE;

    signal delay_cnt : integer range 0 to 3 := 0;

    -------------------------------------------------------------------------
    -- Latched request
    -------------------------------------------------------------------------
    signal mst_data_out_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal mst_write_n_reg_inter : std_logic := '1';


begin
    -------------------------------------------------------------------------
    -- Master outputs
    -------------------------------------------------------------------------
    mst_data_out    <= mst_data_out_reg;
    mst_write_n_reg <= mst_write_n_reg_inter;
    mst_busy        <= '1' when master_state /= M_IDLE else '0';

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                master_state      <= M_IDLE;
                prev_master_state <= master_state;
                
                delay_cnt         <= 0;

                mst_a31_a28_reg   <= (others => '0');
                mst_a3_a1_reg     <= (others => '0');
                mst_am_reg        <= (others => '0');
                mst_ga_reg        <= (others => '0');
                mst_write_n_reg_inter   <= '1';
                mst_data_in_reg   <= (others => '0');
                mst_data_out_reg  <= (others => '0');

                mst_addr_oe       <= '0';
                mst_as_oe         <= '0';
                mst_ds1_oe        <= '0';
                mst_ds0_oe        <= '0';
                mst_data_oe       <= '0';

                mst_done          <= '0';
                mst_error         <= '0';
                
                mst_br2_oe        <= '0';
                
                bg2out_n_oe       <= '0';
                
                irqf2p_61         <= '0';

            else
            
                bg_sync1    <= bg2in_n;
                bg_sync2    <= bg_sync1;

                if bg_prev = '1' and bg_sync2 = '0' then
                    bg_fall <= '1';
                else
                    bg_fall <= '0';
                end if;

                bg_prev <= bg_sync2;
                
                irqf2p_61_done_sync1 <= irqf2p_61_done;
                irqf2p_61_done_sync2 <= irqf2p_61_done_sync1;
                
                if irqf2p_61_done_prev = '0' and irqf2p_61_done_sync2 = '1' then
                    irqf2p_61_done_rise <= '1';
                else
                    irqf2p_61_done_rise <= '0';
                end if;
                
                irqf2p_61_done_prev <= irqf2p_61_done_sync2;
                
                if irqf2p_61_done_rise = '1' then
                   irqf2p_61_done_pending <= '1';
                end if; 
                

                mst_done  <= '0';
                mst_error <= '0';
                
                prev_master_state <= master_state;

                case master_state is

                    -----------------------------------------------------------------
                    -- Idle
                    -----------------------------------------------------------------
                    when M_IDLE =>
                        mst_addr_oe <= '0';
                        mst_as_oe   <= '0';
                        mst_ds1_oe  <= '0';
                        mst_ds0_oe  <= '0';
                        mst_data_oe <= '0';
                        delay_cnt   <= 0;

                        if mst_start = '1' then
                            if mst_a31_a28_in = "0110" then
                                mst_br2_oe              <= '1';
                                mst_a31_a28_reg         <= (others => '0');
                                mst_am_reg              <= (others => '0');
                                mst_ga_reg              <= (others => '0');
                                mst_write_n_reg_inter   <= '1';
                                mst_data_in_reg         <= (others => '0');

                                mst_a3_a1_reg(3) <= '0';
                                mst_a3_a1_reg(2) <= '0';
                                mst_a3_a1_reg(1) <= '0';
                                
                                bg2out_n_oe      <= '0';
                                
                                irqf2p_61        <= '0';

                                master_state     <= MST_REQUEST_BUS;
                                
                            else
                                mst_br2_oe            <= '0';
                                mst_a31_a28_reg       <= (others => '0');
                                mst_am_reg            <= (others => '0');
                                mst_ga_reg            <= (others => '0');
                                mst_write_n_reg_inter <= '1';
                                mst_data_in_reg       <= (others => '0');

                                mst_a3_a1_reg(3) <= '0';
                                mst_a3_a1_reg(2) <= '0';
                                mst_a3_a1_reg(1) <= '0';
                                
                                bg2out_n_oe      <= '0';
                                
                                irqf2p_61        <= '1';

                                master_state     <= M_PS_SERVICE_ROUTINE;
                            end if;
                            
                        end if;
                        
                    when MST_REQUEST_BUS =>
                        mst_br2_oe   <= '1';
                        bg2out_n_oe  <= '0';
                        
                        if bg_fall = '1' then
                            master_state <= MST_BUS_GRANT;
                        end if;
                        
                        irqf2p_61    <= '0';
                    
                    when MST_BUS_GRANT =>
                        mst_br2_oe              <= '1';
                        mst_a31_a28_reg         <= mst_a31_a28_in;
                        mst_am_reg              <= mst_am_in;
                        mst_ga_reg              <= mst_ga_in;
                        mst_write_n_reg_inter   <= mst_write_n;
                        mst_data_in_reg         <= mst_data_in;

                        mst_a3_a1_reg(3)        <= mst_a3_a1_in(3);
                        mst_a3_a1_reg(2)        <= mst_a3_a1_in(2);
                        mst_a3_a1_reg(1)        <= '0';
                                
                        bg2out_n_oe             <= '0';
                                
                        irqf2p_61               <= '0';

                        master_state            <= M_ADDR_PHASE;
                    
                    when M_PS_SERVICE_ROUTINE =>
                        mst_br2_oe   <= '0';
                        bg2out_n_oe  <= '0';
                        if irqf2p_61_done_pending = '1' then
                            irqf2p_61_done_pending <= '0';
                            irqf2p_61      <= '0';
                            master_state   <= M_RELEASE;
                        end if;
                    -----------------------------------------------------------------
                    -- Drive address/control only
                    -----------------------------------------------------------------
                    when M_ADDR_PHASE =>
                        mst_addr_oe       <= '1';
                        mst_as_oe         <= '0';
                        mst_ds1_oe        <= '0';
                        mst_ds0_oe        <= '0';
                        mst_data_oe       <= '0';

                        delay_cnt         <= 0;
                        
                        mst_br2_oe        <= '1';
                        bg2out_n_oe       <= '0';
                        
                        irqf2p_61         <= '0';
                        master_state      <= M_WAIT_AS_DELAY;
                        
                    -----------------------------------------------------------------
                    -- Wait 4 (~40 ns @ 100 MHz) cycles before asserting AS*
                    -----------------------------------------------------------------
                    when M_WAIT_AS_DELAY =>
                        mst_addr_oe       <= '1';
                        mst_as_oe         <= '0';
                        mst_ds1_oe        <= '0';
                        mst_ds0_oe        <= '0';
                        mst_data_oe       <= '0';

                        if delay_cnt = 3 then
                            master_state  <= M_AS_PHASE;
                        else
                            delay_cnt     <= delay_cnt + 1;
                        end if;
                        
                        mst_br2_oe        <= '1';
                        bg2out_n_oe       <= '0';
                        
                        irqf2p_61         <= '0';
                    -----------------------------------------------------------------
                    -- Assert AS* low
                    -----------------------------------------------------------------
                    when M_AS_PHASE =>
                        mst_addr_oe <= '1';
                        mst_as_oe   <= '1';
                        mst_ds1_oe  <= '0';
                        mst_ds0_oe  <= '0';
                        mst_data_oe <= '0';

                        delay_cnt   <= 0;
                        master_state <= M_WAIT_DS_DELAY;
                        
                        mst_br2_oe        <= '1';
                        bg2out_n_oe       <= '0';
                        
                        irqf2p_61         <= '0';
                    -----------------------------------------------------------------
                    -- Wait 4 (~40 ns @ 100 MHz) cycles before asserting DS*
                    -----------------------------------------------------------------
                    when M_WAIT_DS_DELAY =>
                        mst_addr_oe <= '1';
                        mst_as_oe   <= '1';
                        mst_ds1_oe  <= '0';
                        mst_ds0_oe  <= '0';
                        mst_data_oe <= '0';

                        if delay_cnt = 3 then
                            master_state <= M_WAIT_PREV_RELEASE;
                        else
                            delay_cnt <= delay_cnt + 1;
                        end if;
                        
                        mst_br2_oe        <= '1';
                        bg2out_n_oe       <= '0';
                        
                        irqf2p_61         <= '0';
                    -----------------------------------------------------------------
                    -- After delay, assert DS1* low when bus is ready
                    -----------------------------------------------------------------
                    when M_WAIT_PREV_RELEASE =>
                        mst_addr_oe <= '1';
                        mst_as_oe   <= '1';
                        mst_ds1_oe  <= '0';
                        mst_ds0_oe  <= '0';
                        mst_data_oe <= '0';

                        if dtack_n = '1' and berr_n = '1' then
                            mst_ds1_oe <= '1';  -- DS1* low
                            mst_ds0_oe <= '0';  -- DS0* stays high

                            if mst_write_n_reg_inter = '0' then
                                mst_data_oe <= '1';
                            else
                                mst_data_oe <= '0';
                            end if;

                            master_state <= M_WAIT_ACK;
                        end if;
                        
                        mst_br2_oe        <= '1';
                        bg2out_n_oe       <= '0';
                        
                        irqf2p_61         <= '0';
                    -----------------------------------------------------------------
                    -- Wait for slave response
                    -----------------------------------------------------------------
                    when M_WAIT_ACK =>
                        mst_addr_oe <= '1';
                        mst_as_oe   <= '1';
                        mst_ds1_oe  <= '1';
                        mst_ds0_oe  <= '0';

                        if mst_write_n_reg_inter = '0' then
                            mst_data_oe <= '1';
                        else
                            mst_data_oe <= '0';
                        end if;

                        if berr_n = '0' then
                            mst_error    <= '1';
                            master_state <= M_RELEASE;

                        elsif dtack_n = '0' then
                            if mst_write_n_reg_inter = '1' then
                                mst_data_out_reg <= data;
                            end if;
                            master_state <= M_RELEASE;
                        end if;
                        
                        mst_br2_oe        <= '1';
                        bg2out_n_oe       <= '0';
                        
                        irqf2p_61         <= '0';
                    -----------------------------------------------------------------
                    -- Release all lines
                    -----------------------------------------------------------------
                    when M_RELEASE =>
                        mst_addr_oe     <= '0';
                        mst_as_oe       <= '0';
                        mst_ds1_oe      <= '0';
                        mst_ds0_oe      <= '0';
                        mst_data_oe     <= '0';
                        
                        delay_cnt       <= 0;
                        
                        if prev_master_state = M_PS_SERVICE_ROUTINE then
                            mst_error <= '1';
                        else
                            mst_done  <= '1';                            
                        end if;

                        master_state    <= M_IDLE;
                        
                        mst_br2_oe      <= '0';
                        bg2out_n_oe     <= '0';
                        
                        irqf2p_61       <= '0';

                end case;
            end if;
        end if;
    end process;

end architecture;