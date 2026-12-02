--------------------------------------------------------------------------------
-- File: ENVELOPE_STEP_CONTROL.vhdl
-- Description: Divide accepted period matches by two (Fig. 34). Each match
--              clears the count. The second match schedules a ramp step for
--              window close. An R15 restart cancels a pending step and starts a
--              fresh pair.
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

entity ENVELOPE_STEP_CONTROL is
    port (
        SYS_CLK          : in  std_logic;
        SYS_RESET_N      : in  std_logic;
        ENVELOPE_WINDOW  : in  std_logic;
        PERIOD_MATCH     : in  std_logic;
        ENVELOPE_RESTART : in  std_logic;
        CLEAR_COUNT      : out std_logic;
        STEP_ENABLE      : out std_logic
    );
end entity ENVELOPE_STEP_CONTROL;

architecture RTL of ENVELOPE_STEP_CONTROL is
    signal WINDOW_CLEAR, MATCH_HELD       : std_logic;
    signal FIRST_MATCH_SEEN, STEP_PENDING : std_logic;
begin
    -- Figure 34. One match holds the row clear through the rest of its sample.
    WINDOW_CLEAR <= (ENVELOPE_RESTART or (ENVELOPE_WINDOW and (PERIOD_MATCH or MATCH_HELD)));
    CLEAR_COUNT <= ((not SYS_RESET_N) or WINDOW_CLEAR);

    -- Present the pending step before the rising SYS_CLK edge that samples a closed window.
    STEP_ENABLE <= '0' when (ENVELOPE_RESTART = '1') else
                   STEP_PENDING when (ENVELOPE_WINDOW = '0') else '0';

    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            MATCH_HELD <= '1';
            FIRST_MATCH_SEEN <= '0';
            STEP_PENDING <= '0';
        elsif rising_edge(SYS_CLK) then
            MATCH_HELD <= WINDOW_CLEAR;
            if (ENVELOPE_RESTART = '1') then
                FIRST_MATCH_SEEN <= '0';
                STEP_PENDING <= '0';
            elsif (ENVELOPE_WINDOW = '0') then
                STEP_PENDING <= '0';
            elsif ((PERIOD_MATCH = '1') and (MATCH_HELD = '0')) then
                STEP_PENDING <= FIRST_MATCH_SEEN;
                FIRST_MATCH_SEEN <= (not FIRST_MATCH_SEEN);
            end if;
        end if;
    end process;
end architecture RTL;
