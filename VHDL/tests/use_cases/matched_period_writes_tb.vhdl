--------------------------------------------------------------------------------
-- File: matched_period_writes_tb.vhdl
-- Description: Replay tone and envelope period writes at the AY pins and check
--              their timing against measured output intervals.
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
use std.env.all;

entity MATCHED_PERIOD_WRITES_TB is
    generic (
        CORE_CLK_HZ        : positive := 150_000_000;
        CORE_FIRST_RISE_PS : natural := 0;
        PROGRAM_NUMBER   : natural := 31;
        TRIAL_COUNT        : positive := 24;
        MEASUREMENTS       : string := "vectors/tone-and-envelope-period-writes-nominal-intervals.txt"
    );
end entity MATCHED_PERIOD_WRITES_TB;

architecture TESTBENCH of MATCHED_PERIOD_WRITES_TB is
    constant HOST_TICK   : time := 69_841_280 fs;
    constant CORE_PERIOD  : time := (1 sec / CORE_CLK_HZ);
    constant RELEASED     : std_logic_vector(7 downto 0) := (others => 'Z');
    signal PROGRAM_CLK, CORE_CLK : std_logic := '0';
    signal AY_CLOCK, AY_RESET_N, AY_CS_N, BDIR, BC1, TRIGGER : std_logic;
    signal TRANSFER_DIRECTION, TRANSFER_ENABLE_N, DEVICE_DRIVE : std_logic;
    signal HOST_BUS, AY_PIN_DATA, DEVICE_DATA : std_logic_vector(7 downto 0);
    signal LEVEL_A, LEVEL_B, LEVEL_C : unsigned(3 downto 0);
    signal CLOCK_COUNT : natural := 0;
    function ACTUAL_PHASE return time is
    begin
        if (CORE_FIRST_RISE_PS = 0) then
            return (CORE_PERIOD / 2);
        end if;
        return (CORE_FIRST_RISE_PS * 1 ps);
    end function;
    signal CHECKED : boolean := false;
begin
    PROGRAM_CLK <= (not PROGRAM_CLK) after (HOST_TICK / 2);
    process
    begin
        if (CORE_FIRST_RISE_PS = 0) then
            wait for (CORE_PERIOD / 2);
        else
            assert ((CORE_FIRST_RISE_PS * 1 ps) < CORE_PERIOD) severity failure;
            wait for (CORE_FIRST_RISE_PS * 1 ps);
        end if;
        loop
            CORE_CLK <= '1';
            wait for (CORE_PERIOD / 2);
            CORE_CLK <= '0';
            wait for (CORE_PERIOD / 2);
        end loop;
    end process;

    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => PROGRAM_NUMBER)
        port map (
            STIMULUS_CLK => PROGRAM_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
            AY_RESET_N => AY_RESET_N, AY_CS_N => AY_CS_N, TRANSFER_DIRECTION => TRANSFER_DIRECTION,
            TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, AY_CLOCK => AY_CLOCK, TRIGGER => TRIGGER
        );
    AY_PIN_DATA <= HOST_BUS after 8 ns when ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    AY_PIN_DATA <= DEVICE_DATA when (DEVICE_DRIVE = '1') else RELEASED;
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => CORE_CLK_HZ)
        port map (
            SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_RESET_N,
            CHIP_SELECT_N => AY_CS_N, BDIR => BDIR, BC1 => BC1, A8 => '1', A9_N => '0',
            DA_IN => AY_PIN_DATA, DA_OUT => DEVICE_DATA, DA_OE => DEVICE_DRIVE,
            LEVEL_A => LEVEL_A, LEVEL_B => LEVEL_B, LEVEL_C => LEVEL_C
        );
    process (AY_CLOCK)
    begin
        if rising_edge(AY_CLOCK) then
            CLOCK_COUNT <= (CLOCK_COUNT + 1);
        end if;
    end process;

    NOMINAL_WRITE_TIMING : if (PROGRAM_NUMBER = 52) generate
        U_CHECK : entity work.PERIOD_CAPTURE_CHECK
            generic map (MEASUREMENTS => MEASUREMENTS, CAPTURE_NAME => "tone-and-envelope-period-writes/nominal-timing",
                         SYS_CLK_HZ => CORE_CLK_HZ, FIRST_RISE => ACTUAL_PHASE, TRIAL_COUNT => TRIAL_COUNT, NOMINAL => true)
            port map (LEVEL_A, LEVEL_C, CLOCK_COUNT, BDIR, BC1, AY_PIN_DATA, CHECKED);
    end generate;

    process
        variable bus_changed : boolean;
    begin
        wait on BDIR, AY_RESET_N, LEVEL_A, LEVEL_B, LEVEL_C;
        bus_changed := BDIR'event;
        wait for 1 fs;
        if (now > 1 fs) then
            assert ((DEVICE_DRIVE = '0') and (AY_CS_N = '0') and (LEVEL_B = x"0"))
                report "Unexpected package selection, bus drive or audible B" severity failure;
            if bus_changed then
                assert ((AY_RESET_N = '1') and (TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0') and
                        (not is_x(AY_PIN_DATA))) report "Invalid ordinary bus pulse" severity failure;
            end if;
        end if;
    end process;

    process
    begin
        wait until rising_edge(AY_RESET_N);
        for trial in 1 to TRIAL_COUNT loop
            wait until falling_edge(AY_RESET_N);
            wait until rising_edge(AY_RESET_N);
        end loop;
        wait until falling_edge(AY_RESET_N);
        wait for (128 * HOST_TICK);
        assert ((AY_RESET_N = '0') and (TRIGGER = '0') and (BDIR = '0') and (BC1 = '0') and
                (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (AY_PIN_DATA = RELEASED) and
                ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and (AY_CLOCK'last_event <= (4 * HOST_TICK)))
            report "Wrong final park at the package pins" severity failure;
        assert ((PROGRAM_NUMBER /= 52) or CHECKED) report "Incomplete case 52 comparison" severity failure;
        report "PASS matched period package replay";
        stop;
        wait;
    end process;
end architecture TESTBENCH;
