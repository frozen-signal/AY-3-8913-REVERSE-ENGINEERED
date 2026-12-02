--------------------------------------------------------------------------------
-- File: CHANNEL_LEVEL.vhdl
-- Description: Select a fixed or envelope level for one DAC (Figs. 6, 8 and
--              10). Channel C has two parallel switches at level 15 on the die
--              but uses the same code as A and B.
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

entity CHANNEL_LEVEL is
    port (
        MUTE           : in  std_logic;
        AMPLITUDE      : in  std_logic_vector(4 downto 0);  -- R10, R11, or R12
        ENVELOPE_LEVEL : in  std_logic_vector(3 downto 0);
        LEVEL          : out unsigned(3 downto 0)
    );
end entity CHANNEL_LEVEL;

architecture RTL of CHANNEL_LEVEL is
begin
    -- Figures 6, 8 and 10. The mixer mute clamps the selected level to zero.
    LEVEL <= x"0" when (MUTE = '1') else
             unsigned(ENVELOPE_LEVEL) when (AMPLITUDE(4) = '1') else
             unsigned(AMPLITUDE(3 downto 0));
end architecture RTL;
