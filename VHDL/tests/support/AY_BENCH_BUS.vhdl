--------------------------------------------------------------------------------
-- File: AY_BENCH_BUS.vhdl
-- Description: START requests one register access. Ordinary accesses latch a
--              fresh address. A held read leaves the host isolated. A primed
--              read drives WRITE_DATA only during INACTIVE after a fresh
--              address, then uses the ordinary read turnaround. All counts are
--              rising edges of the 14.31818 MHz bench clock.
-- Author: frozen-signal
-- Project: AY-3-8913-REVERSE-ENGINEERED
-- Project location: https://github.com/frozen-signal/AY-3-8913-REVERSE-ENGINEERED/
--
-- This work is licensed under the Creative Commons CC0 1.0 Universal license.
-- To view a copy of this license, visit:
-- https://github.com/frozen-signal/AY-3-8913-REVERSE-ENGINEERED/blob/master/LICENSE
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity AY_BENCH_BUS is
    generic (
        DELAY_READY_AT_STARTUP : boolean := false;
        COMPARE_WRITE_WIDTHS   : boolean := false
    );
    port (
        CLK, RESET_N         : in  std_logic;
        START, READ_REQUEST  : in  std_logic;
        REGISTER_NUMBER      : in  std_logic_vector(3 downto 0);
        WRITE_DATA, DATA_IN  : in  std_logic_vector(7 downto 0);
        READ_DATA, DATA_OUT  : out std_logic_vector(7 downto 0);
        COMMAND              : out std_logic_vector(1 downto 0); -- BDIR, BC1
        HOST_DRIVE           : out std_logic;
        TRANSFER_ENABLE_N             : out std_logic;
        WRITE_ENDED          : out std_logic;
        READ_SAMPLED, DONE   : out std_logic;
        ADDRESS_PREFIX       : in  std_logic_vector(3 downto 0) := x"0";
        READ_HELD, PRIME_READ : in std_logic := '0';
        ADDRESS_STROBE_ENABLE, WRITE_STROBE_ENABLE : in std_logic := '1';
        READ_STROBE_ENABLE : in std_logic := '1';
        SHORT_WRITE : in std_logic := '0';
        RECEIVE_ENABLE : in std_logic := '1'
    );
end entity AY_BENCH_BUS;

architecture TESTBENCH of AY_BENCH_BUS is
    type BUS_STATE is (
        IDLE, PREPARE_HOST, ADDRESS_SETUP, LATCH_ADDRESS, ADDRESS_HOLD,
        WRITE_SETUP, WRITE_PULSE, WRITE_HOLD, END_PRIME, DISABLE_HOST,
        START_READ, READ_WAIT, READ_SETTLE, READ_HOLD, END_READ, READ_RELEASE
    );
    signal STATE : BUS_STATE;
    signal TICKS_LEFT : natural range 0 to 31;
    signal BUS_STEP_ENABLE : std_logic;
    signal SAVED_WRITE_DATA : std_logic_vector(7 downto 0);
    signal SAVED_READ_REQUEST, SAVED_PRIME_READ : std_logic;
    signal WRITE_SETUP_RELOAD, WRITE_PULSE_RELOAD : natural range 0 to 31;

begin
    BUS_STEP_ENABLE <= '1' when (TICKS_LEFT = 0) else '0';

    WRITE_TIMING : if COMPARE_WRITE_WIDTHS generate
        signal SAVED_SHORT_WRITE : std_logic;
    begin
        process (CLK, RESET_N)
        begin
            if (RESET_N = '0') then
                SAVED_SHORT_WRITE <= '0';
            elsif rising_edge(CLK) then
                if ((STATE = IDLE) and (BUS_STEP_ENABLE = '1') and (START = '1')) then
                    SAVED_SHORT_WRITE <= SHORT_WRITE;
                end if;
            end if;
        end process;
        -- Move two ticks from the front of WRITE into setup. The data bus,
        -- falling BDIR, output disable and subsequent address keep their times.
        WRITE_SETUP_RELOAD <= (6 - 1) when (SAVED_SHORT_WRITE = '1') else (4 - 1);
        WRITE_PULSE_RELOAD <= (30 - 1) when (SAVED_SHORT_WRITE = '1') else (32 - 1);
    else generate
        WRITE_SETUP_RELOAD <= (4 - 1);
        WRITE_PULSE_RELOAD <= (32 - 1);
    end generate;

    process (CLK, RESET_N)
    begin
        if (RESET_N = '0') then
            STATE              <= IDLE;
            if DELAY_READY_AT_STARTUP then
                TICKS_LEFT <= 31;
            else
                TICKS_LEFT <= 0;
            end if;
            SAVED_READ_REQUEST <= '0';
            SAVED_PRIME_READ   <= '0';
            SAVED_WRITE_DATA   <= (others => '0');
            DATA_OUT           <= (others => '0');
            READ_DATA          <= (others => '0');
            COMMAND            <= "00";
            HOST_DRIVE         <= '0';
            TRANSFER_ENABLE_N           <= '1';
            WRITE_ENDED        <= '0';
            READ_SAMPLED       <= '0';
            DONE               <= '0';
        elsif rising_edge(CLK) then
            WRITE_ENDED  <= '0';
            READ_SAMPLED <= '0';
            DONE         <= '0';

            if (BUS_STEP_ENABLE = '0') then
                TICKS_LEFT <= (TICKS_LEFT - 1);
            else
                case STATE is
                    when IDLE =>
                        if (START = '1') then
                            SAVED_READ_REQUEST <= READ_REQUEST;
                            SAVED_PRIME_READ   <= PRIME_READ;
                            SAVED_WRITE_DATA   <= WRITE_DATA;
                            TICKS_LEFT         <= (4 - 1);
                            if ((READ_REQUEST = '1') and (READ_HELD = '1')) then
                                STATE <= START_READ;
                            else
                                DATA_OUT   <= (ADDRESS_PREFIX & REGISTER_NUMBER);
                                HOST_DRIVE <= '1';
                                STATE      <= PREPARE_HOST;
                            end if;
                        end if;

                    when PREPARE_HOST =>
                        TRANSFER_ENABLE_N   <= '0';
                        TICKS_LEFT <= (4 - 1);
                        STATE      <= ADDRESS_SETUP;

                    when ADDRESS_SETUP =>
                        -- A held WRITE or its idle control skips the address pulse.
                        -- Both enables are stable for the full access. Gate the
                        -- registered commands here to retain normal data timing.
                        COMMAND    <= (ADDRESS_STROBE_ENABLE & ADDRESS_STROBE_ENABLE);
                        TICKS_LEFT <= (8 - 1);
                        STATE      <= LATCH_ADDRESS;

                    when LATCH_ADDRESS =>
                        COMMAND    <= "00";
                        TICKS_LEFT <= (4 - 1);
                        STATE      <= ADDRESS_HOLD;

                    when ADDRESS_HOLD =>
                        TICKS_LEFT <= (4 - 1);
                        if ((SAVED_READ_REQUEST = '1') and (SAVED_PRIME_READ = '1')) then
                            DATA_OUT <= SAVED_WRITE_DATA;
                            STATE    <= END_PRIME;
                        elsif (SAVED_READ_REQUEST = '1') then
                            TRANSFER_ENABLE_N <= '1';
                            STATE    <= DISABLE_HOST;
                        else
                            DATA_OUT <= SAVED_WRITE_DATA;
                            TICKS_LEFT <= WRITE_SETUP_RELOAD;
                            STATE    <= WRITE_SETUP;
                        end if;

                    when END_PRIME =>
                        TRANSFER_ENABLE_N   <= '1';
                        TICKS_LEFT <= (4 - 1);
                        STATE      <= DISABLE_HOST;

                    when WRITE_SETUP =>
                        COMMAND    <= (WRITE_STROBE_ENABLE & '0');
                        TICKS_LEFT <= WRITE_PULSE_RELOAD;
                        STATE      <= WRITE_PULSE;

                    when WRITE_PULSE =>
                        COMMAND     <= "00";
                        WRITE_ENDED <= WRITE_STROBE_ENABLE;
                        TICKS_LEFT  <= (4 - 1);
                        STATE       <= WRITE_HOLD;

                    when WRITE_HOLD =>
                        TRANSFER_ENABLE_N   <= '1';
                        TICKS_LEFT <= (4 - 1);
                        STATE      <= DISABLE_HOST;

                    when DISABLE_HOST =>
                        HOST_DRIVE <= '0';
                        if (SAVED_READ_REQUEST = '1') then
                            STATE <= START_READ;
                        else
                            DONE  <= '1';
                            STATE <= IDLE;
                        end if;

                    when START_READ =>
                        -- In the matched idle slot only BC1 is suppressed.
                        -- Direction, receiver enable, sampling and release use the same cycle.
                        COMMAND    <= ('0' & READ_STROBE_ENABLE);
                        TICKS_LEFT <= (12 - 1);
                        STATE      <= READ_WAIT;

                    when READ_WAIT =>
                        TRANSFER_ENABLE_N   <= (not RECEIVE_ENABLE); -- read entry + 12 ticks
                        TICKS_LEFT <= (4 - 1);
                        STATE      <= READ_SETTLE;

                    when READ_SETTLE =>
                        if (RECEIVE_ENABLE = '1') then
                            READ_DATA    <= DATA_IN; -- read entry + 16 ticks
                            READ_SAMPLED <= '1';
                        end if;
                        STATE        <= READ_HOLD;

                    when READ_HOLD =>
                        TRANSFER_ENABLE_N <= '1';
                        STATE    <= END_READ;

                    when END_READ =>
                        COMMAND    <= "00";
                        TICKS_LEFT <= (16 - 1);
                        STATE      <= READ_RELEASE;

                    when READ_RELEASE =>
                        DONE  <= '1';
                        STATE <= IDLE;
                end case;
            end if;
        end if;
    end process;
end architecture TESTBENCH;
