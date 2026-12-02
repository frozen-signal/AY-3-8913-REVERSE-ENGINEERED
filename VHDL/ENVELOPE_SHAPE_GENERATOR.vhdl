--------------------------------------------------------------------------------
-- File: ENVELOPE_SHAPE_GENERATOR.vhdl
-- Description: Form the shared four-bit level from the ramp and R15 (Figs.
--              35-37). The count advances at window close. The output samples
--              it in the next open window, so a reversing shape can present its
--              endpoint for two level slots.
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

entity ENVELOPE_SHAPE_GENERATOR is
    port (
        SYS_CLK          : in  std_logic;
        SYS_RESET_N      : in  std_logic;
        ENVELOPE_WINDOW  : in  std_logic;
        STEP_ENABLE      : in  std_logic;  -- Consumed on the edge that samples window close
        ENVELOPE_SHAPE   : in  std_logic_vector(3 downto 0);
        ENVELOPE_RESTART : in  std_logic;
        ENVELOPE_LEVEL   : out std_logic_vector(3 downto 0)
    );
end entity ENVELOPE_SHAPE_GENERATOR;

architecture RTL of ENVELOPE_SHAPE_GENERATOR is
    alias SHAPE_CONTINUE  : std_logic is ENVELOPE_SHAPE(3);
    alias SHAPE_ATTACK    : std_logic is ENVELOPE_SHAPE(2);
    alias SHAPE_ALTERNATE : std_logic is ENVELOPE_SHAPE(1);
    alias SHAPE_HOLD      : std_logic is ENVELOPE_SHAPE(0);

    signal RAMP_COUNT, SAMPLED_RAMP      : unsigned(3 downto 0);
    signal REVERSED, COUNT_HELD, BLANKED : std_logic;
    signal SAMPLED_BLANK                 : std_logic;
begin
    -- Figures 35 and 36. Direction, hold, and blanking take effect on the 15-to-0 wrap.
    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            RAMP_COUNT <= (others => '0');
            REVERSED <= '0';
            COUNT_HELD <= '0';
            BLANKED <= '0';
        elsif rising_edge(SYS_CLK) then
            if (ENVELOPE_RESTART = '1') then
                RAMP_COUNT <= (others => '0');
                REVERSED <= '0';
                COUNT_HELD <= '0';
                BLANKED <= '0';
            elsif ((STEP_ENABLE = '1') and (COUNT_HELD = '0')) then
                RAMP_COUNT <= (RAMP_COUNT + 1);
                if (RAMP_COUNT = x"F") then
                    REVERSED <= (REVERSED xor (SHAPE_ALTERNATE xor SHAPE_HOLD));
                    COUNT_HELD <= SHAPE_HOLD;
                    BLANKED <= (BLANKED or (not SHAPE_CONTINUE));
                end if;
            end if;
        end if;
    end process;

    -- Figure 37. The level lanes sample while the window is open and hold through the count transfer.
    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            SAMPLED_RAMP <= (others => '0');
            SAMPLED_BLANK <= '0';
        elsif rising_edge(SYS_CLK) then
            if (ENVELOPE_RESTART = '1') then
                SAMPLED_RAMP <= (others => '0');
                SAMPLED_BLANK <= '0';
            elsif (ENVELOPE_WINDOW = '1') then
                if (REVERSED = '1') then
                    SAMPLED_RAMP <= (not RAMP_COUNT);
                else
                    SAMPLED_RAMP <= RAMP_COUNT;
                end if;
                SAMPLED_BLANK <= BLANKED;
            end if;
        end if;
    end process;

    -- Use the stored ATTACK bit even when R15 captures its final value on the last write edge.
    ENVELOPE_LEVEL <= (others => (not SHAPE_ATTACK)) when (ENVELOPE_RESTART = '1') else
                      x"0" when (SAMPLED_BLANK = '1') else
                      std_logic_vector(SAMPLED_RAMP) when (SHAPE_ATTACK = '1') else
                      std_logic_vector(not SAMPLED_RAMP);
end architecture RTL;
