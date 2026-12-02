--------------------------------------------------------------------------------
-- File: ENVELOPE_SHAPE_GENERATOR_TB.vhdl
-- Description: Check the level sequence for all 16 envelope shapes through
--              restart and wraparound.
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
use std.env.finish;
use work.ENVELOPE_TEST_TRACES.SHAPE_TRACE;
use work.ENVELOPE_TEST_TRACES.TRACES;

entity ENVELOPE_SHAPE_GENERATOR_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity ENVELOPE_SHAPE_GENERATOR_TB;

architecture TESTBENCH of ENVELOPE_SHAPE_GENERATOR_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    subtype LEVEL_CODE is std_logic_vector(3 downto 0);
    constant TRACE_SLOTS : positive := (SHAPE_TRACE'length / LEVEL_CODE'length);
    signal SYS_CLK          : std_logic := '0';
    signal RESET_N          : std_logic := '0';
    signal SYS_RESET_N      : std_logic;
    signal ENVELOPE_WINDOW  : std_logic := '0';
    signal STEP_ENABLE      : std_logic := '0';
    signal ENVELOPE_SHAPE   : LEVEL_CODE := x"0";
    signal ENVELOPE_RESTART : std_logic := '0';
    signal ENVELOPE_LEVEL   : LEVEL_CODE;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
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

    STIMULUS : process
        procedure CHECK_LEVEL (constant EXPECTED : in LEVEL_CODE) is
        begin
            wait for 1 ps;
            assert (ENVELOPE_LEVEL = EXPECTED)
                report "Shape $" & to_hstring(ENVELOPE_SHAPE) & " expected level $" & to_hstring(EXPECTED)
                    & ", got $" & to_hstring(ENVELOPE_LEVEL) severity failure;
        end procedure;

        procedure CHECK_EDGE (constant EXPECTED : in LEVEL_CODE) is
        begin
            wait until rising_edge(SYS_CLK);
            CHECK_LEVEL(EXPECTED);
        end procedure;

        procedure STEP_AND_SAMPLE (constant OLD_LEVEL, NEW_LEVEL : in LEVEL_CODE) is
        begin
            ENVELOPE_WINDOW <= '0';
            STEP_ENABLE <= '1';
            CHECK_EDGE(OLD_LEVEL);
            STEP_ENABLE <= '0';
            CHECK_EDGE(OLD_LEVEL);
            ENVELOPE_WINDOW <= '1';
            CHECK_LEVEL(OLD_LEVEL);  -- Opening the window alone does not sample the new level.
            CHECK_EDGE(NEW_LEVEL);
            CHECK_EDGE(NEW_LEVEL);   -- An open window without a step holds the ramp count.
        end procedure;

        procedure CHECK_TRACE (constant TRACE : in SHAPE_TRACE; constant LAST_SLOT : in positive) is
            variable previous : LEVEL_CODE := TRACE(0 to 3);
            variable expected : LEVEL_CODE;
        begin
            for slot_index in 1 to LAST_SLOT loop
                expected := TRACE((4 * slot_index) to ((4 * slot_index) + 3));
                STEP_AND_SAMPLE(previous, expected);
                previous := expected;
            end loop;
        end procedure;

        procedure RESTART_SHAPE (constant FIRST_LEVEL : in LEVEL_CODE) is
        begin
            ENVELOPE_WINDOW <= '1';
            ENVELOPE_RESTART <= '1';
            STEP_ENABLE <= '1';  -- Restart takes priority over a coincident step.
            CHECK_LEVEL(FIRST_LEVEL);
            CHECK_EDGE(FIRST_LEVEL);
            ENVELOPE_RESTART <= '0';
            STEP_ENABLE <= '0';
            CHECK_EDGE(FIRST_LEVEL);
        end procedure;

        procedure RESET_SHAPE (constant FIRST_LEVEL : in LEVEL_CODE) is
        begin
            wait until falling_edge(SYS_CLK);
            ENVELOPE_WINDOW <= '0';
            RESET_N <= '0';
            CHECK_LEVEL(FIRST_LEVEL);
            CHECK_EDGE(FIRST_LEVEL);
            RESET_N <= '1';
            CHECK_EDGE(FIRST_LEVEL);
            CHECK_EDGE(FIRST_LEVEL);
            ENVELOPE_WINDOW <= '1';
            CHECK_EDGE(FIRST_LEVEL);
        end procedure;

        variable trace : SHAPE_TRACE;
    begin
        RESET_SHAPE(x"F");
        for shape_index in TRACES'range loop
            trace := TRACES(shape_index);
            ENVELOPE_SHAPE <= std_logic_vector(to_unsigned(shape_index, ENVELOPE_SHAPE'length));
            RESTART_SHAPE(trace(0 to 3));
            CHECK_TRACE(trace, (TRACE_SLOTS - 1));

            -- Rewrite the same shape. Reset it separately just after its first
            -- wrap, where hold, blank and reversed direction can be observed.
            RESTART_SHAPE(trace(0 to 3));
            CHECK_TRACE(trace, 17);
            RESET_SHAPE(trace(0 to 3));
            STEP_AND_SAMPLE(trace(0 to 3), trace(4 to 7));
        end loop;

        -- R15 can change ATTACK while restart is already asserted.
        ENVELOPE_RESTART <= '1';
        CHECK_LEVEL(x"0");
        CHECK_EDGE(x"0");
        ENVELOPE_SHAPE <= x"8";
        CHECK_LEVEL(x"F");
        CHECK_EDGE(x"F");
        ENVELOPE_RESTART <= '0';
        CHECK_EDGE(x"F");
        STEP_AND_SAMPLE(x"F", x"E");

        report "ENVELOPE_SHAPE_GENERATOR_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
