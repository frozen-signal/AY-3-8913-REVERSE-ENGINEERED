--------------------------------------------------------------------------------
-- File: NOISE_PERIOD.vhdl
-- Description: Time the shared noise shifts from R6 (Figs. 30-31). Every second
--              accepted match advances the sequence. With R6 at zero the
--              five-bit count wraps, giving 512 AY clocks per shift in steady
--              operation.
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
use ieee.numeric_std.all;

entity NOISE_PERIOD is
    port (
        SYS_CLK             : in  std_logic;
        SYS_RESET_N         : in  std_logic;
        SAMPLE_WINDOW       : in  std_logic;
        NOISE_CLEAR_RELEASE : in  std_logic;
        RECEIVED_DATA       : in  std_logic_vector(7 downto 0);
        WRITE_ENABLE        : in  std_logic;                     -- R6
        PROGRAMMED_PERIOD   : out std_logic_vector(4 downto 0);  -- To REGISTER_ACCESS
        SHIFT_ADVANCE       : out std_logic                      -- One SYS_CLK cycle
    );
end entity NOISE_PERIOD;

architecture RTL of NOISE_PERIOD is
    signal RUNNING_COUNT            : unsigned(PROGRAMMED_PERIOD'range);
    signal PREVIOUS_SAMPLE_WINDOW   : std_logic;
    signal PERIOD_MATCH, CLEAR_HELD : std_logic;
    signal SHIFT_PENDING            : std_logic;
begin
    -- Figure 30. The same five R6 bits supply the comparator and register readback.
    U_R6_PERIOD : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => PROGRAMMED_PERIOD'length)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => WRITE_ENABLE,
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => PROGRAMMED_PERIOD
        );

    PERIOD_MATCH <= (and (PROGRAMMED_PERIOD xnor std_logic_vector(RUNNING_COUNT)));

    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            RUNNING_COUNT <= (others => '0');
            PREVIOUS_SAMPLE_WINDOW <= '0';
            CLEAR_HELD <= '1';
            SHIFT_PENDING <= '0';
            SHIFT_ADVANCE <= '0';
        elsif rising_edge(SYS_CLK) then
            PREVIOUS_SAMPLE_WINDOW <= SAMPLE_WINDOW;
            SHIFT_ADVANCE <= '0';

            if ((SAMPLE_WINDOW = '1') and (PERIOD_MATCH = '1') and (CLEAR_HELD = '0')) then
                RUNNING_COUNT <= (others => '0');
                CLEAR_HELD <= '1';
                -- Figure 31 leaves the shift timing open. Alternating accepted matches
                -- gives one shift every 16 * R6 AY clocks for a positive period.
                SHIFT_ADVANCE <= SHIFT_PENDING;
                SHIFT_PENDING <= (not SHIFT_PENDING);
            elsif ((SAMPLE_WINDOW = '0') and ((CLEAR_HELD = '0') or (NOISE_CLEAR_RELEASE = '1'))) then
                -- A release sampled on the closing edge permits that edge's count transfer.
                CLEAR_HELD <= '0';
                if (PREVIOUS_SAMPLE_WINDOW = '1') then
                    RUNNING_COUNT <= (RUNNING_COUNT + 1);
                end if;
            end if;
        end if;
    end process;
end architecture RTL;
