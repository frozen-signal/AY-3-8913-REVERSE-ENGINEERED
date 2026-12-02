--------------------------------------------------------------------------------
-- File: TONE_CONTROL.vhdl
-- Description: Toggle one channel's tone once per accepted match (Fig. 29).
--              Reset leaves TONE_BIT high and the zero-period match already
--              serviced. The first new match after reset takes the output low.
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

entity TONE_CONTROL is
    port (
        SYS_CLK       : in  std_logic;
        SYS_RESET_N   : in  std_logic;
        SAMPLE_WINDOW : in  std_logic;
        PERIOD_MATCH  : in  std_logic;
        CLEAR_COUNT   : out std_logic;
        TONE_BIT      : out std_logic
    );
end entity TONE_CONTROL;

architecture RTL of TONE_CONTROL is
    signal MATCH_HELD, WINDOW_CLEAR : std_logic;
begin
    -- Figure 29. The sensed match clears the row on the same edge that flips the tone.
    -- Hold clear after equality drops, then release it in time for the closing transfer.
    WINDOW_CLEAR <= (SAMPLE_WINDOW and (PERIOD_MATCH or MATCH_HELD));
    CLEAR_COUNT <= ((not SYS_RESET_N) or WINDOW_CLEAR);

    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            -- Reset sets the match latch. Zero equality in the open window is already serviced.
            MATCH_HELD <= '1';
            TONE_BIT <= '1';
        elsif rising_edge(SYS_CLK) then
            MATCH_HELD <= WINDOW_CLEAR;
            if ((WINDOW_CLEAR = '1') and (MATCH_HELD = '0')) then
                TONE_BIT <= (not TONE_BIT);
            end if;
        end if;
    end process;
end architecture RTL;
