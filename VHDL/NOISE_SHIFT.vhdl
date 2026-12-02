--------------------------------------------------------------------------------
-- File: NOISE_SHIFT.vhdl
-- Description: Hold the 17-stage shared noise sequence (Figs. 32-33). From the
--              all-zero reset state, the first high reaches NOISE_BIT on the
--              17th advance. Writing R6 changes the spacing of advances and
--              preserves the sequence position.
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

entity NOISE_SHIFT is
    port (
        SYS_CLK       : in  std_logic;
        SYS_RESET_N   : in  std_logic;
        SHIFT_ADVANCE : in  std_logic;  -- Clock enable from NOISE_PERIOD
        NOISE_BIT     : out std_logic   -- Shared by the three channel mixers
    );
end entity NOISE_SHIFT;

architecture RTL of NOISE_SHIFT is
    signal SHIFT_STATE : std_logic_vector(16 downto 0);
begin
    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            SHIFT_STATE <= (others => '0');
        elsif rising_edge(SYS_CLK) then
            if (SHIFT_ADVANCE = '1') then
                -- Figures 32 and 33. D01 and D04 supply the feedback bit for D17.
                SHIFT_STATE <= ((SHIFT_STATE(0) xnor SHIFT_STATE(3)) & SHIFT_STATE(16 downto 1));
            end if;
        end if;
    end process;

    NOISE_BIT <= SHIFT_STATE(0);
end architecture RTL;
