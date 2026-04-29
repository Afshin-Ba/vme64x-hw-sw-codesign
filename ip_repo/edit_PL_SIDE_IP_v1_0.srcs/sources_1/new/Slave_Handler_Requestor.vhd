library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vme_slave_irq_handler is
    port (
        ---------------------------------------------------------------------
        -- Clock and reset
        ---------------------------------------------------------------------
        clk         : in    std_logic;
        rst         : in    std_logic;

        ---------------------------------------------------------------------
        -- Slave address/control lines
        ---------------------------------------------------------------------
--        a31_a28     : in    std_logic_vector(3 downto 0);
--        am          : in    std_logic_vector(4 downto 0);
--        ga4_ga3     : in    std_logic_vector(1 downto 0);
--        lword_n     : in    std_logic;
--        iack_n      : in    std_logic;
--        write_n     : in    std_logic;
--        as_n        : in    std_logic;
        ---------------------------------------------------------------------
        -- Shared VME bus lines
        ---------------------------------------------------------------------
        a3_a1       : in std_logic_vector(3 downto 1);
        ds1_n       : in std_logic;
        ds0_n       : in std_logic;
        data        : in std_logic_vector(7 downto 0);
        
        ---------------------------------------------------------------------
        -- Slave lines
        ---------------------------------------------------------------------
--        slv_dtack_oe : out std_logic;
--        slv_berr_oe  : out std_logic;
--        slv_data_oe  : out std_logic;
--        slv_data_out : out std_logic_vector(7 downto 0);
        

        ---------------------------------------------------------------------
        -- Interrupt handler lines
        ---------------------------------------------------------------------
        irq3_n         : in std_logic;
        bg2in_n        : in std_logic;
        bg2out_n_oe    : out std_logic;
        bbsy_n         : in std_logic;
        dtack_n        : in std_logic;
        
        hdl_br2_oe     : out std_logic;
        hdl_bbsy_oe    : out std_logic;
        hdl_as_oe      : out std_logic;
        hdl_ds1_oe     : out std_logic;
        hdl_ds0_oe     : out std_logic;
        hdl_iackout_oe : out std_logic;
        hdl_a3_a1_oe   : out std_logic;
        hdl_a3_a1_out  : out std_logic_vector(3 downto 1);

        irqf2p_62       : out std_logic;
        irqf2p_62_data  : out std_logic_vector(7 downto 0);
        irqf2p_62_done  : in std_logic;
        ---------------------------------------------------------------------
        -- Interrupter lines
        ---------------------------------------------------------------------
        iackin_n            : in std_logic;
        irq4_req_init       : in std_logic;
        irq4_req_status_id  : in std_logic_vector(7 downto 0);
        
        intr_irq4_oe        : out std_logic;
        intr_dtack_oe       : out std_logic;
        intr_data_oe        : out std_logic;
        intr_data_out       : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of vme_slave_irq_handler is

    -------------------------------------------------------------------------
    -- Slave FSM
    -------------------------------------------------------------------------
--    type slave_state_t is (
--        S_IDLE,
--        S_WAIT_DS,
--        S_WAIT_RELEASE
--    );
--    signal slave_state : slave_state_t := S_IDLE;

--    type mem_t is array (0 to 7) of std_logic_vector(7 downto 0);
--    signal mem : mem_t := (
--        0 => x"11",
--        1 => x"22",
--        2 => x"33",
--        3 => x"44",
--        4 => x"55",
--        5 => x"66",
--        6 => x"77",
--        7 => x"88"
--    );

--    signal addr_valid : std_logic := '0';
--    signal am_valid : std_logic := '0';
--    signal ga_valid : std_logic := '0';

--    signal as_sync1 : std_logic := '0';
--    signal as_sync2 : std_logic := '0';
--    signal as_prev  : std_logic := '0';
--    signal as_fall  : std_logic := '0';

    -------------------------------------------------------------------------
    -- Interrupt-handler FSM
    -------------------------------------------------------------------------
    type irq_state_t is (
        IRQ_IDLE,
        IRQ_REQUEST_BUS,
        IRQ_WAIT_GRANT,
        IRQ_WAIT_DTACK,
        IRQ_PS_SERVICE_ROUTINE,
        IRQ_PS_SERVICE_ROUTINE_WAIT,
        IRQ_RELEASE
    );
    signal irq_state : irq_state_t := IRQ_IDLE;

    signal irq_sync1    : std_logic := '0';
    signal irq_sync2    : std_logic := '0';
    signal bg_sync1     : std_logic := '0';
    signal bg_sync2     : std_logic := '0';
    signal bg_prev      : std_logic := '0';
    signal bg_fall      : std_logic := '0';
    signal bbsy_sync1   : std_logic := '0';
    signal bbsy_sync2   : std_logic := '0';
    signal dtack_sync1  : std_logic := '0';
    signal dtack_sync2  : std_logic := '0';

    signal irq_data_reg : std_logic_vector(7 downto 0) := (others => '0');
    
    signal irqf2p_62_done_sync1     : std_logic := '0';
    signal irqf2p_62_done_sync2     : std_logic := '0';
    signal irqf2p_62_done_prev      : std_logic := '0';
    signal irqf2p_62_done_rise      : std_logic := '0';
    signal irqf2p_62_done_pending   : std_logic := '0';
    
    -------------------------------------------------------------------------
    -- Interrupter FSM
    -------------------------------------------------------------------------
    type intr_state_t is (
        INTR_IDLE,
        INTR_REQUEST,
        INTR_WAIT_DS,
        INTR_WAIT_RELEASE
    );
    signal intr_state : intr_state_t := INTR_IDLE;

    signal iackin_sync1 : std_logic := '0';
    signal iackin_sync2 : std_logic := '0';
    signal iackin_prev  : std_logic := '0';
    signal iackin_fall  : std_logic := '0';

    signal intr_level_ok  : std_logic := '0';

    signal irq3_pending : std_logic := '0';

    signal irq3_prev : std_logic := '0';
    signal irq3_fall : std_logic := '0';
    
    signal irq4_req_init_sync1: std_logic := '0';
    signal irq4_req_init_sync2: std_logic := '0';
    signal irq4_req_init_prev: std_logic := '0';
    signal irq4_req_init_rise: std_logic := '0';
    signal irq4_req_status_id_inter: std_logic_vector(7 downto 0) := (others => '0'); 
    
begin    

    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then

                -----------------------------------------------------------------
                -- Slave reset
                -----------------------------------------------------------------
--                slave_state   <= S_IDLE;
--                addr_valid    <= '0';
--                am_valid      <= '0';
--                ga_valid      <= '0';

--                as_sync1      <= '0';
--                as_sync2      <= '0';
--                as_prev       <= '0';
--                as_fall       <= '0';

                -----------------------------------------------------------------
                -- Interrupt handler reset
                -----------------------------------------------------------------
                irq_state       <= IRQ_IDLE;

                irq_sync1       <= '0';
                irq_sync2       <= '0';
                irq3_prev       <= '0';
                irq3_fall       <= '0';
                irq3_pending    <= '0';

                bg_sync1        <= '0';
                bg_sync2        <= '0';
                bg_prev         <= '0';
                bg_fall         <= '0';

                bbsy_sync1      <= '0';
                bbsy_sync2      <= '0';

                dtack_sync1     <= '0';
                dtack_sync2     <= '0';

                hdl_br2_oe      <= '0';
                hdl_bbsy_oe     <= '0';
                hdl_as_oe       <= '0';
                hdl_ds1_oe      <= '0';
                hdl_ds0_oe      <= '0';
                hdl_iackout_oe  <= '0';
                hdl_a3_a1_oe    <= '0';
                hdl_a3_a1_out   <= (others => '0');

                bg2out_n_oe     <= '0';
                
                irq_data_reg    <= (others => '0');
                
                irqf2p_62       <= '0';
                irqf2p_62_data  <= (others => '0');
                
                irqf2p_62_done_pending <= '0';
                irqf2p_62_done_prev    <= '0';
                irqf2p_62_done_rise    <= '0';
                irqf2p_62_done_sync1   <= '0';
                irqf2p_62_done_sync2   <= '0';

                
                -----------------------------------------------------------------
                -- Interrupter reset
                -----------------------------------------------------------------
                intr_state       <= INTR_IDLE;

                iackin_sync1     <= '0';
                iackin_sync2     <= '0';
                iackin_prev      <= '0';
                iackin_fall      <= '0';

                intr_irq4_oe     <= '0';
                intr_dtack_oe    <= '0';
                intr_data_oe     <= '0';
                intr_data_out    <= (others => '0');
                intr_level_ok    <= '0';
                
                irq4_req_init_sync1 <= '0';
                irq4_req_init_sync2 <= '0';
                irq4_req_init_prev <= '0';
                irq4_req_init_rise <= '0';
                
                irq4_req_status_id_inter <= (others => '0');
                
            else
                -----------------------------------------------------------------
                -- Slave synchronizers / edge detection
                -----------------------------------------------------------------
--                as_sync1    <= as_n;
--                as_sync2    <= as_sync1;

--                if as_prev = '1' and as_sync2 = '0' then
--                    as_fall <= '1';
--                else
--                    as_fall <= '0';
--                end if;

--                as_prev  <= as_sync2;

                -----------------------------------------------------------------
                -- Interrupt handler synchronizers / edge detection
                -----------------------------------------------------------------
                irq_sync1   <= irq3_n;
                irq_sync2   <= irq_sync1;

                if irq3_prev = '1' and irq_sync2 = '0' then
                    irq3_fall <= '1';
                else
                    irq3_fall <= '0';
                end if;

                irq3_prev <= irq_sync2;

                bg_sync1    <= bg2in_n;
                bg_sync2    <= bg_sync1;

                if bg_prev = '1' and bg_sync2 = '0' then
                    bg_fall <= '1';
                else
                    bg_fall <= '0';
                end if;

                bg_prev <= bg_sync2;

                bbsy_sync1  <= bbsy_n;
                bbsy_sync2  <= bbsy_sync1;

                dtack_sync1 <= dtack_n;
                dtack_sync2 <= dtack_sync1;

                if irq3_fall = '1' then
                    irq3_pending <= '1';
                end if;
                
                irqf2p_62_done_sync1 <= irqf2p_62_done;
                irqf2p_62_done_sync2 <= irqf2p_62_done_sync1;
                
                if irqf2p_62_done_prev = '0' and irqf2p_62_done_sync2 = '1' then
                    irqf2p_62_done_rise <= '1';
                else
                    irqf2p_62_done_rise <= '0';
                end if;
                
                irqf2p_62_done_prev <= irqf2p_62_done_sync2;
                
                if irqf2p_62_done_rise = '1' then
                   irqf2p_62_done_pending <= '1';
                end if;  
                -----------------------------------------------------------------
                -- Interrupter synchronizers / edge detection
                -----------------------------------------------------------------
                iackin_sync1 <= iackin_n;
                iackin_sync2 <= iackin_sync1;

                if iackin_prev = '1' and iackin_sync2 = '0' then
                    iackin_fall <= '1';
                else
                    iackin_fall <= '0';
                end if;

                iackin_prev <= iackin_sync2;
                
                
                irq4_req_init_sync1 <= irq4_req_init;
                irq4_req_init_sync2 <= irq4_req_init_sync1;
                
                if irq4_req_init_prev = '0' and irq4_req_init_sync2 = '1' then
                    irq4_req_init_rise <= '1';
                else
                    irq4_req_init_rise <= '0';
                end if;
                
                irq4_req_init_prev <= irq4_req_init_sync2;
                -----------------------------------------------------------------
                -- Slave FSM
                -----------------------------------------------------------------
--                case slave_state is

--                    when S_IDLE =>
--                        slv_dtack_oe <= '0';
--                        slv_berr_oe  <= '0';
--                        slv_data_oe  <= '0';
--                        addr_valid   <= '0';
--                        am_valid     <= '0';
--                        ga_valid     <= '0';

--                        if as_fall = '1' and iack_n = '1' and lword_n = '1' then
--                            if a31_a28 = "0110" then
--                                addr_valid <= '1';
--                            else
--                                addr_valid <= '0';
--                            end if;

--                            if am = "01010" or am = "01001" then
--                                am_valid <= '1';
--                            else
--                                am_valid <= '0';
--                            end if;
                            
--                            if ga4_ga3 = "00" then
--                                ga_valid <= '1';
--                            else
--                                ga_valid <= '0';
--                            end if;

--                            slave_state <= S_WAIT_DS;
--                        end if;

--                    when S_WAIT_DS =>
--                        if ds1_n = '0' and ds0_n = '1' and a3_a1(1) = '0' and ga_valid = '1' then
--                            if addr_valid = '1' and am_valid = '1' then
--                                if write_n = '0' then
--                                    -- Write cycle
--                                    mem(to_integer(unsigned(a3_a1))) <= data;
--                                    slv_data_oe  <= '0';
--                                else
--                                    -- Read cycle
--                                    slv_data_out <= mem(to_integer(unsigned(a3_a1)));
--                                    slv_data_oe  <= '1';
--                                end if;

--                                slv_dtack_oe <= '1';
--                                slv_berr_oe  <= '0';
--                            else
--                                -- Invalid address => BERR*
--                                slv_dtack_oe <= '0';
--                                slv_berr_oe  <= '1';
--                                slv_data_oe  <= '0';
--                            end if;

--                            slave_state <= S_WAIT_RELEASE;
--                        end if;

--                    when S_WAIT_RELEASE =>
--                        if as_sync2 = '1' and ds1_n = '1' then
--                            slv_dtack_oe <= '0';
--                            slv_berr_oe  <= '0';
--                            slv_data_oe  <= '0';
--                            slave_state  <= S_IDLE;
--                        end if;

--                end case;

                -----------------------------------------------------------------
                -- Interrupt-handler FSM
                --
                -- Behavior:
                --   falling edge on IRQ3* latches a pending request
                --   handler drives BR2* low to request bus
                --   when grant arrives, if request is pending and bus is free, it drives:
                --      BBSY* low
                --      A3-A1 = "100"
                --      DS0* low
                --      DS1* low
                --      AS* low
                --      IACKOUT* low
                --   waits for DTACK* low
                --   reads data bus
                --   releases everything
                -----------------------------------------------------------------
                case irq_state is

                    when IRQ_IDLE =>
                        hdl_br2_oe     <= '0';
                        hdl_bbsy_oe    <= '0';
                        hdl_as_oe      <= '0';
                        hdl_ds1_oe     <= '0';
                        hdl_ds0_oe     <= '0';
                        hdl_iackout_oe <= '0';
                        hdl_a3_a1_oe   <= '0';

                        bg2out_n_oe    <= '0';
                        
                        if irq3_pending = '1' then
                            hdl_br2_oe <= '1';
                            irq_state  <= IRQ_REQUEST_BUS;
                        end if;
                        
                        irqf2p_62      <= '0';
                        irqf2p_62_data <= (others => '0');
                        
                    when IRQ_REQUEST_BUS =>
                        hdl_br2_oe   <= '1';
                        bg2out_n_oe  <= '0';

                        if bg_fall = '1' then
                            irq_state <= IRQ_WAIT_GRANT;
                        end if;
                        
                        irqf2p_62      <= '0';
                        irqf2p_62_data <= (others => '0');

                    when IRQ_WAIT_GRANT =>
                        hdl_br2_oe   <= '1';
                        bg2out_n_oe  <= '0';

                        if irq3_pending = '1' then
                            if bbsy_sync2 = '1' then
                                -- Pending request exists and bus is free: take the bus
                                hdl_bbsy_oe    <= '1';
                                hdl_a3_a1_out  <= "100";   -- IRQ3 level code
                                hdl_a3_a1_oe   <= '1';
                                hdl_ds0_oe     <= '1';
                                hdl_ds1_oe     <= '1';
                                hdl_as_oe      <= '1';
                                hdl_iackout_oe <= '1';

                                irq_state <= IRQ_WAIT_DTACK;
                            else
                                -- Pending request exists but bus is busy:
                                -- do NOT pass grant to next board, hold it here
                                irq_state <= IRQ_WAIT_GRANT;
                            end if;
                        else
                            -- No pending request: pass grant to next board
                            bg2out_n_oe <= '1';
                            irq_state    <= IRQ_IDLE;
                        end if;
                        
                        irqf2p_62      <= '0';
                        irqf2p_62_data <= (others => '0');

                    when IRQ_WAIT_DTACK =>
                        hdl_br2_oe     <= '1';
                        hdl_bbsy_oe    <= '1';
                        hdl_a3_a1_out  <= "100";
                        hdl_a3_a1_oe   <= '1';
                        hdl_ds0_oe     <= '1';
                        hdl_ds1_oe     <= '1';
                        hdl_as_oe      <= '1';
                        hdl_iackout_oe <= '1';

                        if dtack_sync2 = '0' then
                            irq_data_reg <= data;
                            irq_state    <= IRQ_PS_SERVICE_ROUTINE;
                        end if;
                        
                        irqf2p_62      <= '0';
                        irqf2p_62_data <= (others => '0');
                        
                    when IRQ_PS_SERVICE_ROUTINE =>
                        
                        hdl_br2_oe     <= '1';
                        hdl_bbsy_oe    <= '1';
                        hdl_a3_a1_out  <= "100";
                        hdl_a3_a1_oe   <= '1';
                        hdl_ds0_oe     <= '1';
                        hdl_ds1_oe     <= '1';
                        hdl_as_oe      <= '1';
                        hdl_iackout_oe <= '1';
                        
                        irqf2p_62      <= '1';
                        irqf2p_62_data <= irq_data_reg;
                        
                        irq_state    <= IRQ_PS_SERVICE_ROUTINE_WAIT;
                     
                     when IRQ_PS_SERVICE_ROUTINE_WAIT =>
                        
                        hdl_br2_oe     <= '1';
                        hdl_bbsy_oe    <= '1';
                        hdl_a3_a1_out  <= "100";
                        hdl_a3_a1_oe   <= '1';
                        hdl_ds0_oe     <= '1';
                        hdl_ds1_oe     <= '1';
                        hdl_as_oe      <= '1';
                        hdl_iackout_oe <= '1';
                        
                        if irqf2p_62_done_pending = '1' then
                            irqf2p_62_done_pending <= '0';
                            irq_state      <= IRQ_RELEASE;
                            irqf2p_62      <= '0';
                            irqf2p_62_data <= (others => '0');  
                        end if;
                        
                     when IRQ_RELEASE =>

                        hdl_br2_oe     <= '0';
                        hdl_bbsy_oe    <= '0';
                        hdl_a3_a1_oe   <= '0';
                        hdl_ds0_oe     <= '0';
                        hdl_ds1_oe     <= '0';
                        hdl_as_oe      <= '0';
                        hdl_iackout_oe <= '0';
                        bg2out_n_oe    <= '0';

                        irq3_pending <= '0';
                        
                        irqf2p_62      <= '0';
                        irqf2p_62_data <= (others => '0');

                        irq_state <= IRQ_IDLE;

                end case;
                -----------------------------------------------------------------
                -- Interrupter FSM
                --
                -- Requests IRQ4* by driving it low.
                -- On falling edge of IACKIN*, checks A3-A1 = "100".
                -- When DS0* or DS1* goes low, places STATUS/ID on DATA bus
                -- and drives DTACK* low.
                -----------------------------------------------------------------
                case intr_state is

                    when INTR_IDLE =>
                        intr_irq4_oe  <= '0';
                        intr_dtack_oe <= '0';
                        intr_data_oe  <= '0';
                        intr_level_ok <= '0';

                        if irq4_req_init_rise = '1' then
                            intr_irq4_oe <= '1';
                            irq4_req_status_id_inter <= irq4_req_status_id;
                            intr_state   <= INTR_REQUEST;
                        end if;

                    when INTR_REQUEST =>
                        intr_irq4_oe  <= '1';
                        intr_dtack_oe <= '0';
                        intr_data_oe  <= '0';

                        if iackin_fall = '1' then
                            if a3_a1 = "100" then
                                intr_level_ok <= '1';
                                intr_state    <= INTR_WAIT_DS;
                            else
                                intr_level_ok <= '0';
                                intr_state    <= INTR_REQUEST;
                            end if;
                        end if;

                    when INTR_WAIT_DS =>
                        intr_irq4_oe <= '1';

                        if intr_level_ok = '1' and (ds0_n = '0' or ds1_n = '0') then
                            intr_data_out <= irq4_req_status_id_inter;
                            intr_data_oe  <= '1';
                            intr_dtack_oe <= '1';
                            intr_state    <= INTR_WAIT_RELEASE;
                        end if;

                    when INTR_WAIT_RELEASE =>
                        intr_irq4_oe  <= '1';
                        intr_data_oe  <= '1';
                        intr_dtack_oe <= '1';

                        if ds0_n = '1' and ds1_n = '1' then
                            intr_irq4_oe  <= '0';
                            intr_data_oe  <= '0';
                            intr_dtack_oe <= '0';
                            intr_level_ok <= '0';
                            intr_state    <= INTR_IDLE;
                        end if;

                end case;

            end if;
        end if;
    end process;

end architecture;