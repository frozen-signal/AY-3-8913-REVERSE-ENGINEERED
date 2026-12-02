--------------------------------------------------------------------------------
-- File: ENVELOPE_CONTROL_TB.vhdl
-- Description: Check counter clearing, ramp progression and cancellation of a
--              pending envelope step on restart.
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

entity ENVELOPE_CONTROL_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity ENVELOPE_CONTROL_TB;

architecture TESTBENCH of ENVELOPE_CONTROL_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    subtype LEVEL_CODE is std_logic_vector(3 downto 0);
    signal SYS_CLK          : std_logic := '0';
    signal RESET_N          : std_logic := '0';
    signal SYS_RESET_N      : std_logic;
    signal ENVELOPE_WINDOW  : std_logic := '0';
    signal PERIOD_MATCH     : std_logic := '0';
    signal ENVELOPE_RESTART : std_logic := '0';
    signal CLEAR_COUNT      : std_logic;
    signal ENVELOPE_LEVEL   : LEVEL_CODE;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_ENVELOPE_CONTROL : entity work.ENVELOPE_CONTROL(RTL)
        port map (
            SYS_CLK          => SYS_CLK,
            SYS_RESET_N      => SYS_RESET_N,
            ENVELOPE_WINDOW  => ENVELOPE_WINDOW,
            PERIOD_MATCH     => PERIOD_MATCH,
            ENVELOPE_SHAPE   => x"C",  -- Rising ramp, so each new run starts at zero.
            ENVELOPE_RESTART => ENVELOPE_RESTART,
            CLEAR_COUNT      => CLEAR_COUNT,
            ENVELOPE_LEVEL   => ENVELOPE_LEVEL
        );

    STIMULUS : process
        procedure CHECK_OUTPUTS (constant EXPECTED_CLEAR : in std_logic; constant EXPECTED_LEVEL : in LEVEL_CODE) is
        begin
            wait for 1 ps;
            assert (CLEAR_COUNT = EXPECTED_CLEAR)
                report "Expected CLEAR_COUNT " & std_logic'image(EXPECTED_CLEAR)
                    & ", got " & std_logic'image(CLEAR_COUNT) severity failure;
            assert (ENVELOPE_LEVEL = EXPECTED_LEVEL)
                report "Expected envelope level " & to_hstring(EXPECTED_LEVEL)
                    & ", got " & to_hstring(ENVELOPE_LEVEL) severity failure;
        end procedure;

        procedure CHECK_EDGE (constant EXPECTED_CLEAR : in std_logic; constant EXPECTED_LEVEL : in LEVEL_CODE) is
        begin
            wait until rising_edge(SYS_CLK);
            CHECK_OUTPUTS(EXPECTED_CLEAR, EXPECTED_LEVEL);
        end procedure;

        procedure RELEASE_RESET is
        begin
            RESET_N <= '1';
            CHECK_OUTPUTS('1', x"0");
            CHECK_EDGE('1', x"0");
            CHECK_EDGE('0', x"0");  -- The synchronized reset releases with the window closed.
            CHECK_EDGE('0', x"0");  -- The divider can now sample that closed window.
        end procedure;

        procedure MATCH_WINDOW (constant EXPECTED_LEVEL : in LEVEL_CODE) is
        begin
            ENVELOPE_WINDOW <= '1';
            PERIOD_MATCH <= '1';
            CHECK_EDGE('1', EXPECTED_LEVEL);
            PERIOD_MATCH <= '0';
            CHECK_EDGE('1', EXPECTED_LEVEL);
            ENVELOPE_WINDOW <= '0';
            CHECK_EDGE('0', EXPECTED_LEVEL);
        end procedure;

        procedure CHECK_FIRST_STEP is
        begin
            MATCH_WINDOW(x"0");
            MATCH_WINDOW(x"0");  -- The ramp advances on close. Its output still holds zero.
            ENVELOPE_WINDOW <= '1';
            CHECK_EDGE('0', x"1");
            ENVELOPE_WINDOW <= '0';
            CHECK_EDGE('0', x"1");
        end procedure;

        procedure ARM_NEXT_STEP is
        begin
            MATCH_WINDOW(x"1");
            ENVELOPE_WINDOW <= '1';
            PERIOD_MATCH <= '1';
            CHECK_EDGE('1', x"1");
            ENVELOPE_WINDOW <= '0';
            PERIOD_MATCH <= '0';
            CHECK_OUTPUTS('0', x"1");  -- The closing edge has yet to consume the pending step.
        end procedure;
    begin
        CHECK_OUTPUTS('1', x"0");
        wait until falling_edge(SYS_CLK);
        RELEASE_RESET;
        CHECK_FIRST_STEP;

        -- Reset between rising edges with a nonzero level and another step pending.
        ARM_NEXT_STEP;
        wait until falling_edge(SYS_CLK);
        RESET_N <= '0';
        CHECK_OUTPUTS('1', x"0");
        wait for (SYS_CLK_PERIOD / 8);
        RELEASE_RESET;
        CHECK_FIRST_STEP;

        -- Writing the same shape also cancels the pending step and restarts the match pair.
        ARM_NEXT_STEP;
        ENVELOPE_RESTART <= '1';
        ENVELOPE_WINDOW <= '1';
        CHECK_OUTPUTS('1', x"0");
        CHECK_EDGE('1', x"0");
        ENVELOPE_RESTART <= '0';
        ENVELOPE_WINDOW <= '0';
        CHECK_EDGE('0', x"0");
        CHECK_FIRST_STEP;

        report "ENVELOPE_CONTROL_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
