--------------------------------------------------------------------------------
-- File: TONE_CONTROL_TB.vhdl
-- Description: Check how a period match clears the counter and toggles the tone
--              once per sample window.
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

entity TONE_CONTROL_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity TONE_CONTROL_TB;

architecture TESTBENCH of TONE_CONTROL_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    signal SYS_CLK       : std_logic := '0';
    signal RESET_N       : std_logic := '0';
    signal SYS_RESET_N   : std_logic;
    signal SAMPLE_WINDOW : std_logic := '0';
    signal PERIOD_MATCH  : std_logic := '1';
    signal CLEAR_COUNT   : std_logic;
    signal TONE_BIT      : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_TONE_CONTROL : entity work.TONE_CONTROL(RTL)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            SAMPLE_WINDOW => SAMPLE_WINDOW,
            PERIOD_MATCH  => PERIOD_MATCH,
            CLEAR_COUNT   => CLEAR_COUNT,
            TONE_BIT      => TONE_BIT
        );

    STIMULUS : process
        procedure CHECK_OUTPUTS (constant EXPECTED_CLEAR, EXPECTED_TONE : in std_logic) is
        begin
            wait for 1 ps;
            assert (CLEAR_COUNT = EXPECTED_CLEAR)
                report "Window " & std_logic'image(SAMPLE_WINDOW) & ", match " & std_logic'image(PERIOD_MATCH)
                    & " expected CLEAR_COUNT " & std_logic'image(EXPECTED_CLEAR)
                    & ", got " & std_logic'image(CLEAR_COUNT) severity failure;
            assert (TONE_BIT = EXPECTED_TONE)
                report "Expected TONE_BIT " & std_logic'image(EXPECTED_TONE)
                    & ", got " & std_logic'image(TONE_BIT) severity failure;
        end procedure;

        procedure CHECK_EDGES (
            constant EXPECTED_CLEAR, EXPECTED_TONE : in std_logic;
            constant EDGE_COUNT : in positive := 1
        ) is
        begin
            for edge_index in 1 to EDGE_COUNT loop
                wait until rising_edge(SYS_CLK);
                CHECK_OUTPUTS(EXPECTED_CLEAR, EXPECTED_TONE);
            end loop;
        end procedure;
    begin
        -- Release into a closed window. A live match there leaves the tone high.
        CHECK_OUTPUTS('1', '1');
        CHECK_EDGES('1', '1');
        RESET_N <= '1';
        CHECK_OUTPUTS('1', '1');
        CHECK_EDGES('1', '1');
        CHECK_EDGES('0', '1', 3);

        PERIOD_MATCH <= '0';
        SAMPLE_WINDOW <= '1';
        CHECK_EDGES('0', '1', 2);

        -- This pulse reaches clear between rising edges and is gone before it can be captured.
        PERIOD_MATCH <= '1';
        CHECK_OUTPUTS('1', '1');
        wait until falling_edge(SYS_CLK);
        PERIOD_MATCH <= '0';
        CHECK_OUTPUTS('0', '1');
        CHECK_EDGES('0', '1');

        -- The first sampled match flips the tone. Losing and regaining equality
        -- in the same open window keeps clear asserted and the new tone held.
        PERIOD_MATCH <= '1';
        CHECK_OUTPUTS('1', '1');
        CHECK_EDGES('1', '0', 3);
        PERIOD_MATCH <= '0';
        CHECK_EDGES('1', '0', 2);
        PERIOD_MATCH <= '1';
        CHECK_EDGES('1', '0', 2);

        -- The counter needs clear low before the SYS_CLK edge that samples the close.
        wait for (SYS_CLK_PERIOD / 4);
        SAMPLE_WINDOW <= '0';
        CHECK_OUTPUTS('0', '0');
        CHECK_EDGES('0', '0');
        SAMPLE_WINDOW <= '1';
        CHECK_OUTPUTS('1', '0');
        CHECK_EDGES('1', '1');
        PERIOD_MATCH <= '0';
        CHECK_OUTPUTS('1', '1');
        SAMPLE_WINDOW <= '0';
        CHECK_OUTPUTS('0', '1');
        CHECK_EDGES('0', '1');

        -- Assert reset between edges with both outputs low, then release into a match.
        PERIOD_MATCH <= '1';
        SAMPLE_WINDOW <= '1';
        CHECK_EDGES('1', '0');
        SAMPLE_WINDOW <= '0';
        CHECK_OUTPUTS('0', '0');
        RESET_N <= '0';
        CHECK_OUTPUTS('1', '1');
        SAMPLE_WINDOW <= '1';
        CHECK_EDGES('1', '1', 2);
        RESET_N <= '1';
        CHECK_EDGES('1', '1', 5);  -- Zero equality was already captured during reset.
        PERIOD_MATCH <= '0';
        CHECK_EDGES('1', '1');
        SAMPLE_WINDOW <= '0';
        CHECK_EDGES('0', '1');
        SAMPLE_WINDOW <= '1';
        PERIOD_MATCH <= '1';
        CHECK_EDGES('1', '0', 3);  -- The first new match falls exactly once.

        report "TONE_CONTROL_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
