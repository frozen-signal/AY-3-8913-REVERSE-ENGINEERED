--------------------------------------------------------------------------------
-- File: ENVELOPE_STEP_CONTROL_TB.vhdl
-- Description: Check which period matches clear the count and when each pair
--              produces an envelope step.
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

entity ENVELOPE_STEP_CONTROL_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity ENVELOPE_STEP_CONTROL_TB;

architecture TESTBENCH of ENVELOPE_STEP_CONTROL_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    signal SYS_CLK          : std_logic := '0';
    signal RESET_N          : std_logic := '0';
    signal SYS_RESET_N      : std_logic;
    signal ENVELOPE_WINDOW  : std_logic := '0';
    signal PERIOD_MATCH     : std_logic := '0';
    signal ENVELOPE_RESTART : std_logic := '0';
    signal CLEAR_COUNT      : std_logic;
    signal STEP_ENABLE      : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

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

    STIMULUS : process
        constant PAIRED_STEPS : std_logic_vector(1 to 4) := "0101";

        procedure CHECK_OUTPUTS (constant EXPECTED_CLEAR, EXPECTED_STEP : in std_logic) is
        begin
            wait for 1 ps;
            assert (CLEAR_COUNT = EXPECTED_CLEAR)
                report "Expected CLEAR_COUNT " & std_logic'image(EXPECTED_CLEAR)
                    & ", got " & std_logic'image(CLEAR_COUNT) severity failure;
            assert (STEP_ENABLE = EXPECTED_STEP)
                report "Expected STEP_ENABLE " & std_logic'image(EXPECTED_STEP)
                    & ", got " & std_logic'image(STEP_ENABLE) severity failure;
        end procedure;

        procedure CHECK_EDGE (constant EXPECTED_CLEAR, EXPECTED_STEP : in std_logic) is
        begin
            wait until rising_edge(SYS_CLK);
            CHECK_OUTPUTS(EXPECTED_CLEAR, EXPECTED_STEP);
        end procedure;

        -- Return before the rising edge that consumes STEP_ENABLE.
        procedure CLOSE_MATCHED_WINDOW (constant EXPECTED_STEP : in std_logic) is
        begin
            ENVELOPE_WINDOW <= '1';
            CHECK_EDGE('0', '0');
            PERIOD_MATCH <= '1';
            CHECK_OUTPUTS('1', '0');
            CHECK_EDGE('1', '0');
            PERIOD_MATCH <= '0';
            CHECK_EDGE('1', '0');  -- Keep clear asserted for the rest of this window.
            PERIOD_MATCH <= '1';
            CHECK_EDGE('1', '0');  -- A second assertion in this window is still one match.
            PERIOD_MATCH <= '0';
            ENVELOPE_WINDOW <= '0';
            CHECK_OUTPUTS('0', EXPECTED_STEP);
            wait until falling_edge(SYS_CLK);
            CHECK_OUTPUTS('0', EXPECTED_STEP);
        end procedure;

        procedure RELEASE_RESET is
        begin
            RESET_N <= '1';
            CHECK_EDGE('1', '0');
            CHECK_EDGE('0', '0');
            CHECK_EDGE('0', '0');
        end procedure;
    begin
        CHECK_OUTPUTS('1', '0');
        RELEASE_RESET;

        -- A closed-window match is ignored. An unsampled open-window match
        -- clears the row for the duration of the pulse without counting a match.
        PERIOD_MATCH <= '1';
        CHECK_EDGE('0', '0');
        PERIOD_MATCH <= '0';
        ENVELOPE_WINDOW <= '1';
        CHECK_EDGE('0', '0');
        PERIOD_MATCH <= '1';
        CHECK_OUTPUTS('1', '0');
        PERIOD_MATCH <= '0';
        CHECK_OUTPUTS('0', '0');
        ENVELOPE_WINDOW <= '0';
        CHECK_EDGE('0', '0');

        CLOSE_MATCHED_WINDOW('0');
        CHECK_EDGE('0', '0');
        ENVELOPE_WINDOW <= '1';  -- An empty window preserves the first match.
        CHECK_EDGE('0', '0');
        ENVELOPE_WINDOW <= '0';
        CHECK_EDGE('0', '0');
        CLOSE_MATCHED_WINDOW('1');
        CHECK_EDGE('0', '0');  -- Exactly one rising edge can consume the step.
        CHECK_EDGE('0', '0');

        -- With equality held high, each newly opened window contributes one match.
        -- Read STEP_ENABLE on the consuming edge, as the shape generator would.
        PERIOD_MATCH <= '1';
        for match_index in PAIRED_STEPS'range loop
            CHECK_OUTPUTS('0', '0');
            ENVELOPE_WINDOW <= '1';
            CHECK_EDGE('1', '0');
            ENVELOPE_WINDOW <= '0';
            CHECK_OUTPUTS('0', PAIRED_STEPS(match_index));
            wait until rising_edge(SYS_CLK);
            assert (STEP_ENABLE = PAIRED_STEPS(match_index))
                report "Wrong step on closing edge of matched window " & integer'image(match_index)
                severity failure;
            CHECK_OUTPUTS('0', '0');
        end loop;
        PERIOD_MATCH <= '0';

        -- Restart between matches discards the first one, even with equality high.
        CLOSE_MATCHED_WINDOW('0');
        CHECK_EDGE('0', '0');
        ENVELOPE_RESTART <= '1';
        ENVELOPE_WINDOW <= '1';
        PERIOD_MATCH <= '1';
        CHECK_EDGE('1', '0');
        ENVELOPE_RESTART <= '0';
        PERIOD_MATCH <= '0';
        CHECK_EDGE('1', '0');
        ENVELOPE_WINDOW <= '0';
        CHECK_EDGE('0', '0');

        -- Restart after the second match suppresses the step before it is sampled.
        CLOSE_MATCHED_WINDOW('0');
        CHECK_EDGE('0', '0');
        CLOSE_MATCHED_WINDOW('1');
        ENVELOPE_RESTART <= '1';
        CHECK_OUTPUTS('1', '0');
        CHECK_EDGE('1', '0');
        ENVELOPE_RESTART <= '0';
        CHECK_EDGE('0', '0');

        -- Check asynchronous reset both halfway through a pair and with a step pending.
        CLOSE_MATCHED_WINDOW('0');
        RESET_N <= '0';
        CHECK_OUTPUTS('1', '0');
        RELEASE_RESET;
        CLOSE_MATCHED_WINDOW('0');
        CHECK_EDGE('0', '0');
        CLOSE_MATCHED_WINDOW('1');
        RESET_N <= '0';
        CHECK_OUTPUTS('1', '0');
        RELEASE_RESET;
        CLOSE_MATCHED_WINDOW('0');
        CHECK_EDGE('0', '0');
        CLOSE_MATCHED_WINDOW('1');
        CHECK_EDGE('0', '0');

        report "ENVELOPE_STEP_CONTROL_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
