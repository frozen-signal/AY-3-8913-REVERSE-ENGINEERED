--------------------------------------------------------------------------------
-- File: NOISE_CONTROL_CAPTURE.vhdl
-- Description: Independent control for the effect of a READ on playback. case
--              18/case 44 run alongside case 17 (no READ). case 40's nominal
--              primer runs alongside case 18.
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

entity NOISE_CONTROL_CAPTURE is
    generic (MODE, SYS_CLK_HZ : positive);
    port (
        PROGRAM_CLK, SYS_CLK : in std_logic;
        RESET_N, MARKER, AY_CLOCK : out std_logic;
        LEVEL_A : out unsigned(3 downto 0)
    );
end entity;

architecture TESTBENCH of NOISE_CONTROL_CAPTURE is
    constant RELEASED : std_logic_vector(7 downto 0) := (others => 'Z');
    signal BDIR, BC1, CS_N, HOST_DIR, HOST_OE_N, DA_OE : std_logic;
    signal HOST_BUS, AY_PIN_DATA, AY_DATA : std_logic_vector(7 downto 0);
begin
    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => MODE)
        port map (STIMULUS_CLK => PROGRAM_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
                  AY_RESET_N => RESET_N, AY_CS_N => CS_N, TRANSFER_DIRECTION => HOST_DIR,
                  TRANSFER_ENABLE_N => HOST_OE_N, AY_CLOCK => AY_CLOCK, TRIGGER => MARKER);
    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((HOST_DIR = '1') and (HOST_OE_N = '0')) else RELEASED after 8 ns;
    HOST_BUS <= transport AY_PIN_DATA after 8 ns when ((HOST_DIR = '0') and (HOST_OE_N = '0')) else RELEASED after 8 ns;
    AY_PIN_DATA <= AY_DATA when (DA_OE = '1') else RELEASED;
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (SYS_CLK => SYS_CLK, CLOCK => AY_CLOCK, RESET_N => RESET_N, CHIP_SELECT_N => CS_N,
                  BDIR => BDIR, BC1 => BC1, A8 => '1', A9_N => '0', DA_IN => AY_PIN_DATA,
                  DA_OUT => AY_DATA, DA_OE => DA_OE, LEVEL_A => LEVEL_A, LEVEL_B => open, LEVEL_C => open);
end architecture;
