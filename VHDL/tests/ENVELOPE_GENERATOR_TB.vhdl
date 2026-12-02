--------------------------------------------------------------------------------
-- File: ENVELOPE_GENERATOR_TB.vhdl
-- Description: Check envelope period writes, shape sequences and the timing of
--              level changes after restart.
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

package ENVELOPE_TEST_TRACES is
    -- Read left to right, one nibble per timed slot. Three ramps cover both reversals.
    subtype RAMP is std_logic_vector(0 to 63);
    constant RISING  : RAMP := x"0123456789ABCDEF";
    constant FALLING : RAMP := x"FEDCBA9876543210";
    constant LOW     : RAMP := (others => '0');
    constant HIGH    : RAMP := (others => '1');
    subtype SHAPE_TRACE is std_logic_vector(0 to 191);
    type TRACE_TABLE is array (0 to 15) of SHAPE_TRACE;
    constant TRACES : TRACE_TABLE := (
        0 to 3 => SHAPE_TRACE'(FALLING & LOW & LOW),
        4 to 7 => SHAPE_TRACE'(RISING & LOW & LOW),
        8      => (FALLING & FALLING & FALLING),
        9      => (FALLING & LOW & LOW),
        10     => (FALLING & RISING & FALLING),
        11     => (FALLING & HIGH & HIGH),
        12     => (RISING & RISING & RISING),
        13     => (RISING & HIGH & HIGH),
        14     => (RISING & FALLING & RISING),
        15     => (RISING & LOW & LOW)
    );
end package ENVELOPE_TEST_TRACES;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.finish;
use work.ENVELOPE_TEST_TRACES.all;

entity ENVELOPE_GENERATOR_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity ENVELOPE_GENERATOR_TB;

architecture TESTBENCH of ENVELOPE_GENERATOR_TB is
    constant SYS_CLK_PERIOD  : time := (1 sec / SYS_CLK_HZ);
    constant AY_CLOCK_PERIOD : time := 1 us;
    subtype LEVEL_CODE is std_logic_vector(3 downto 0);
    subtype PERIOD_WORD is std_logic_vector(15 downto 0);

    signal SYS_CLK, AY_CLOCK, RESET_N : std_logic := '0';
    signal SYS_RESET_N, SAMPLE_WINDOW : std_logic;
    signal RECEIVED_DATA : std_logic_vector(7 downto 0) := x"00";
    signal FINE_WRITE_ENABLE, COARSE_WRITE_ENABLE, ENVELOPE_RESTART : std_logic := '0';
    signal ENVELOPE_SHAPE : LEVEL_CODE := x"0";
    signal ENVELOPE_LEVEL : LEVEL_CODE;
    signal PROGRAMMED_PERIOD : PERIOD_WORD;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);
    AY_CLOCK <= (not AY_CLOCK) after (AY_CLOCK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_TIMING_GENERATOR : entity work.TIMING_GENERATOR(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            CLOCK               => AY_CLOCK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            NOISE_CLEAR_RELEASE => open
        );

    U_ENVELOPE_GENERATOR : entity work.ENVELOPE_GENERATOR(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            RECEIVED_DATA       => RECEIVED_DATA,
            FINE_WRITE_ENABLE   => FINE_WRITE_ENABLE,
            COARSE_WRITE_ENABLE => COARSE_WRITE_ENABLE,
            ENVELOPE_SHAPE      => ENVELOPE_SHAPE,
            ENVELOPE_RESTART    => ENVELOPE_RESTART,
            PROGRAMMED_PERIOD   => PROGRAMMED_PERIOD,
            ENVELOPE_LEVEL      => ENVELOPE_LEVEL
        );

    STIMULUS : process
        procedure WRITE_PERIOD (constant VALUE : in PERIOD_WORD) is
        begin
            wait until falling_edge(SYS_CLK);
            RECEIVED_DATA <= VALUE(7 downto 0);
            FINE_WRITE_ENABLE <= '1';
            wait until falling_edge(SYS_CLK);
            FINE_WRITE_ENABLE <= '0';
            RECEIVED_DATA <= VALUE(15 downto 8);
            COARSE_WRITE_ENABLE <= '1';
            wait until falling_edge(SYS_CLK);
            COARSE_WRITE_ENABLE <= '0';
            assert (PROGRAMMED_PERIOD = VALUE)
                report "R13/R14 expected $" & to_hstring(VALUE) & ", got $" & to_hstring(PROGRAMMED_PERIOD)
                severity failure;
        end procedure;

        procedure WAIT_FOR_OPEN_WINDOW is
        begin
            wait until rising_edge(SAMPLE_WINDOW) for (9 * AY_CLOCK_PERIOD);
            assert rising_edge(SAMPLE_WINDOW) report "Missing sample window" severity failure;
        end procedure;

        procedure CHECK_SHAPE (
            constant SHAPE_NUMBER : in natural range 0 to 15;
            constant PERIOD_VALUE : in positive := 1;
            constant SLOT_COUNT   : in positive range 1 to 48 := 48
        ) is
            constant SHAPE_CODE : LEVEL_CODE := std_logic_vector(to_unsigned(SHAPE_NUMBER, LEVEL_CODE'length));
            constant TRACE : SHAPE_TRACE := TRACES(SHAPE_NUMBER);
            constant STEP_PERIOD : time := (16 * PERIOD_VALUE * AY_CLOCK_PERIOD);
            variable release_time, slot_zero, boundary : time;
            variable expected, previous : LEVEL_CODE;
        begin
            wait until falling_edge(SYS_CLK);
            ENVELOPE_SHAPE <= SHAPE_CODE;
            ENVELOPE_RESTART <= '1';
            WAIT_FOR_OPEN_WINDOW;
            wait until falling_edge(SYS_CLK);
            previous := TRACE(0 to 3);
            assert (ENVELOPE_LEVEL = previous)
                report "Shape $" & to_hstring(SHAPE_CODE) & " expected restart level $" & to_hstring(previous)
                severity failure;

            -- Release inside an open window. Its close transfers count one.
            -- Use the next sampled opening as the start of slot zero for this controlled phase.
            ENVELOPE_RESTART <= '0';
            release_time := now;
            WAIT_FOR_OPEN_WINDOW;
            wait until rising_edge(SYS_CLK);
            slot_zero := now;
            wait for 1 ps;
            assert ((ENVELOPE_LEVEL = previous) and (ENVELOPE_LEVEL'last_event >= (now - release_time)))
                report "Shape $" & to_hstring(SHAPE_CODE) & " changed before its first timed step" severity failure;
            assert (unsigned(PROGRAMMED_PERIOD) = PERIOD_VALUE)
                report "Shape restart changed R13/R14" severity failure;

            for slot_index in 1 to (SLOT_COUNT - 1) loop
                expected := TRACE((4 * slot_index) to ((4 * slot_index) + 3));
                boundary := (slot_zero + (slot_index * STEP_PERIOD));
                wait on ENVELOPE_LEVEL for ((boundary + (2 * SYS_CLK_PERIOD)) - now);
                if (expected = previous) then
                    assert (not ENVELOPE_LEVEL'event)
                        report "Shape $" & to_hstring(SHAPE_CODE) & " must hold level $" & to_hstring(expected)
                            & " through slot " & integer'image(slot_index) severity failure;
                else
                    assert (ENVELOPE_LEVEL'event and ((abs (now - boundary)) <= SYS_CLK_PERIOD))
                        report "Shape $" & to_hstring(SHAPE_CODE) & " slot " & integer'image(slot_index)
                            & " expected an edge at " & time'image(boundary) & ", checked at " & time'image(now)
                        severity failure;
                end if;
                assert (ENVELOPE_LEVEL = expected)
                    report "Shape $" & to_hstring(SHAPE_CODE) & " slot " & integer'image(slot_index)
                        & " expected $" & to_hstring(expected) & ", got $" & to_hstring(ENVELOPE_LEVEL)
                    severity failure;
                previous := expected;
            end loop;
            boundary := (slot_zero + (SLOT_COUNT * STEP_PERIOD));
            wait on ENVELOPE_LEVEL for ((boundary - SYS_CLK_PERIOD) - now);
            assert (not ENVELOPE_LEVEL'event)
                report "Shape $" & to_hstring(SHAPE_CODE) & " left its final slot early" severity failure;
        end procedure;
    begin
        wait for 6250 ns;
        assert ((PROGRAMMED_PERIOD = x"0000") and (ENVELOPE_LEVEL = x"F"))
            report "Reset must clear the period and start shape zero at level 15" severity failure;
        RESET_N <= '1';
        wait until rising_edge(SYS_RESET_N) for (3 * SYS_CLK_PERIOD);
        assert (SYS_RESET_N = '1') report "Reset did not release" severity failure;

        WRITE_PERIOD(x"0001");
        for shape_index in TRACES'range loop
            CHECK_SHAPE(shape_index);
            if (shape_index = 4) then
                CHECK_SHAPE(4, SLOT_COUNT => 4);  -- The same R15 write starts a blanked ramp again.
            end if;
        end loop;

        -- Both bytes contribute to the time between levels (4.128 ms at period 258).
        WRITE_PERIOD(x"0102");
        CHECK_SHAPE(12, PERIOD_VALUE => 258, SLOT_COUNT => 3);

        report "ENVELOPE_GENERATOR_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
