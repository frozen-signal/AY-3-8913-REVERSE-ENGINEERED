--------------------------------------------------------------------------------
-- File: TIMING_GENERATOR_TB.vhdl
-- Description: Check the divide-by-eight sample window and noise clear timing
--              at different AY clock phases after reset.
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
use std.env.finish;

entity TIMING_GENERATOR_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity TIMING_GENERATOR_TB;

architecture TESTBENCH of TIMING_GENERATOR_TB is
    constant SYS_CLK_PERIOD   : time := (1 sec / SYS_CLK_HZ);
    constant AY_CLOCK_PERIOD  : time := (1 sec / 2_100_000);
    constant WINDOWS_PER_CASE : positive := 4;

    signal SYS_CLK             : std_logic := '0';
    signal CLOCK               : std_logic := '0';
    signal RESET_N             : std_logic := '0';
    signal SYS_RESET_N         : std_logic;
    signal SAMPLE_WINDOW       : std_logic;
    signal NOISE_CLEAR_RELEASE : std_logic;
    signal PIN_WINDOW          : std_logic := '1';

    procedure CHECK_OUTPUTS (constant EXPECTED_WINDOW : in std_logic) is
    begin
        assert (SAMPLE_WINDOW = EXPECTED_WINDOW)
            report "SAMPLE_WINDOW expected " & std_logic'image(EXPECTED_WINDOW)
                & ", got " & std_logic'image(SAMPLE_WINDOW)
            severity failure;
        assert (NOISE_CLEAR_RELEASE = (not EXPECTED_WINDOW))
            report "NOISE_CLEAR_RELEASE expected " & std_logic'image(not EXPECTED_WINDOW)
                & ", got " & std_logic'image(NOISE_CLEAR_RELEASE)
            severity failure;
    end procedure;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);
    CLOCK <= (not CLOCK) after (AY_CLOCK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_TIMING_GENERATOR : entity work.TIMING_GENERATOR(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            CLOCK               => CLOCK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            NOISE_CLEAR_RELEASE => NOISE_CLEAR_RELEASE
        );

    -- Count transfers at the AY pin. Each rise samples the number of falls modulo eight.
    PIN_REFERENCE : process (CLOCK, RESET_N)
        variable fall_count : natural range 0 to 7 := 0;
    begin
        if (RESET_N = '0') then
            fall_count := 0;
            PIN_WINDOW <= '1';
        elsif falling_edge(CLOCK) then
            fall_count := ((fall_count + 1) mod 8);
        elsif rising_edge(CLOCK) then
            PIN_WINDOW <= '1' when (fall_count = 0) else '0';
        end if;
    end process;

    MONITOR : process
        variable window_history : std_logic_vector(2 downto 0) := (others => '1');
    begin
        wait until rising_edge(SYS_CLK);
        wait for 0 ns;  -- Let the pin reference settle if the two clocks have coincident edges.
        if (RESET_N = '0') then
            window_history := (others => '1');
        else
            window_history := (window_history(1 downto 0) & PIN_WINDOW);
        end if;

        -- The divider acts two SYS_CLK periods after the first capture.
        -- Check on the falling edge so the registered outputs have settled.
        wait until falling_edge(SYS_CLK);
        CHECK_OUTPUTS(window_history(2));
    end process;

    STIMULUS : process
        procedure RUN_RESET_CASE (constant CLOCK_AT_RELEASE : in std_logic) is
        begin
            wait until falling_edge(SYS_CLK);
            RESET_N <= '0';
            wait for 1 ps;
            CHECK_OUTPUTS('1');  -- Asynchronous reset must act before another SYS_CLK rise.
            wait for 5 us;

            wait until (CLOCK = CLOCK_AT_RELEASE);
            wait for (AY_CLOCK_PERIOD / 4);  -- Release halfway through the selected level.
            assert (CLOCK = CLOCK_AT_RELEASE)
                report "CLOCK must be " & std_logic'image(CLOCK_AT_RELEASE) & " at reset release"
                severity failure;
            RESET_N <= '1';
            report "Releasing reset with CLOCK = " & std_logic'image(CLOCK);

            -- A low release sees a rise before the first transfer. Two extra rises
            -- allow the last full window to close in either case.
            for rise_index in 1 to ((8 * WINDOWS_PER_CASE) + 2) loop
                wait until rising_edge(CLOCK);
            end loop;
            wait until falling_edge(CLOCK);
            CHECK_OUTPUTS('0');
        end procedure;
    begin
        RUN_RESET_CASE('1');
        RUN_RESET_CASE('0');
        report "TIMING_GENERATOR_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
