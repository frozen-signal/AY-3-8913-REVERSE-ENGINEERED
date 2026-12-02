--------------------------------------------------------------------------------
-- File: AY_CAPTURE_SYSTEM.vhdl
-- Description: Connect the timed test host to the AY core and expose its bus
--              signals and Channel A level for capture checks.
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

entity AY_CAPTURE_SYSTEM is
    generic (
        PROGRAM_ID : positive;
        HOST_TICK : time;
        SYS_CLK_HZ : positive := 100_000_000
    );
    port (
        MARKER, RESET_N, BDIR, BC1 : out std_logic;
        HOST_DATA                  : out std_logic_vector(7 downto 0);
        LEVEL_A                    : out unsigned(3 downto 0)
    );
end entity AY_CAPTURE_SYSTEM;

architecture TESTBENCH of AY_CAPTURE_SYSTEM is
    constant RELEASED : std_logic_vector(7 downto 0) := (others => 'Z');
    signal PROGRAM_CLK, SYS_CLK : std_logic := '0';
    signal AY_CLOCK, CHIP_SELECT_N, HOST_DIRECTION, HOST_OE_N, DA_OE : std_logic;
    signal HOST_BUS, AY_PIN_DATA, DEVICE_DATA : std_logic_vector(7 downto 0);
    signal LEVEL_B, LEVEL_C : unsigned(3 downto 0);
begin
    PROGRAM_CLK <= (not PROGRAM_CLK) after (HOST_TICK / 2);
    SYS_CLK <= (not SYS_CLK) after (500 ms / SYS_CLK_HZ);

    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => PROGRAM_ID)
        port map (
            STIMULUS_CLK => PROGRAM_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
            AY_RESET_N => RESET_N, AY_CS_N => CHIP_SELECT_N, TRANSFER_DIRECTION => HOST_DIRECTION,
            TRANSFER_ENABLE_N => HOST_OE_N, AY_CLOCK => AY_CLOCK, TRIGGER => MARKER
        );

    HOST_DATA <= HOST_BUS;
    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((HOST_DIRECTION = '1') and (HOST_OE_N = '0'))
                   else RELEASED after 8 ns;
    AY_PIN_DATA <= DEVICE_DATA when (DA_OE = '1') else RELEASED;

    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (
            SYS_CLK => SYS_CLK, CLOCK => AY_CLOCK, RESET_N => RESET_N, CHIP_SELECT_N => CHIP_SELECT_N,
            BDIR => BDIR, BC1 => BC1, A8 => '1', A9_N => '0', DA_IN => AY_PIN_DATA,
            DA_OUT => DEVICE_DATA, DA_OE => DA_OE, LEVEL_A => LEVEL_A, LEVEL_B => LEVEL_B, LEVEL_C => LEVEL_C
        );

    assert (DA_OE /= '1') report "AY drove the data bus during a write-only program" severity failure;
    assert ((RESET_N /= '1') or ((LEVEL_B = x"0") and (LEVEL_C = x"0")))
        report "Unexpected output on muted channel B or C" severity failure;
end architecture TESTBENCH;
