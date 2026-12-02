--------------------------------------------------------------------------------
-- File: ENVELOPE_CONTROL.vhdl
-- Description: Connect the envelope period divider to the ramp and level
--              latches (Figs. 34-37). An R15 write restarts both the match pair
--              and the ramp while preserving the programmed period in the
--              parent generator.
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

entity ENVELOPE_CONTROL is
    port (
        SYS_CLK          : in  std_logic;
        SYS_RESET_N      : in  std_logic;
        ENVELOPE_WINDOW  : in  std_logic;  -- Generator sample or R15 restart
        PERIOD_MATCH     : in  std_logic;
        ENVELOPE_SHAPE   : in  std_logic_vector(3 downto 0);
        ENVELOPE_RESTART : in  std_logic;
        CLEAR_COUNT      : out std_logic;  -- To the 16-bit period row
        ENVELOPE_LEVEL   : out std_logic_vector(3 downto 0)
    );
end entity ENVELOPE_CONTROL;

architecture RTL of ENVELOPE_CONTROL is
    signal STEP_ENABLE : std_logic;
begin
    U_ENVELOPE_STEP_CONTROL : entity work.ENVELOPE_STEP_CONTROL(RTL)
        port map (
            SYS_CLK          => SYS_CLK,
            SYS_RESET_N      => SYS_RESET_N,
            ENVELOPE_WINDOW  => ENVELOPE_WINDOW,
            PERIOD_MATCH     => PERIOD_MATCH,
            ENVELOPE_RESTART => ENVELOPE_RESTART,
            CLEAR_COUNT      => CLEAR_COUNT,
            STEP_ENABLE      => STEP_ENABLE
        );

    U_ENVELOPE_SHAPE_GENERATOR : entity work.ENVELOPE_SHAPE_GENERATOR(RTL)
        port map (
            SYS_CLK          => SYS_CLK,
            SYS_RESET_N      => SYS_RESET_N,
            ENVELOPE_WINDOW  => ENVELOPE_WINDOW,
            STEP_ENABLE      => STEP_ENABLE,
            ENVELOPE_SHAPE   => ENVELOPE_SHAPE,
            ENVELOPE_RESTART => ENVELOPE_RESTART,
            ENVELOPE_LEVEL   => ENVELOPE_LEVEL
        );
end architecture RTL;
