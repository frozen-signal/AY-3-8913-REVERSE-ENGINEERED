--------------------------------------------------------------------------------
-- File: RESET_SYNCHRONIZER_TB.vhdl
-- Description: Check asynchronous reset assertion and release on the second
--              rising SYS_CLK edge.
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

entity RESET_SYNCHRONIZER_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity RESET_SYNCHRONIZER_TB;

architecture TESTBENCH of RESET_SYNCHRONIZER_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    signal SYS_CLK     : std_logic := '0';
    signal RESET_N     : std_logic := '0';
    signal SYS_RESET_N : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    RELEASE_EDGE : process (SYS_RESET_N)
    begin
        if rising_edge(SYS_RESET_N) then
            assert ((SYS_CLK = '1') and (SYS_CLK'last_event = 0 ns) and (RESET_N = '1'))
                report "SYS_RESET_N released outside a rising SYS_CLK edge" severity failure;
        end if;
    end process;

    STIMULUS : process
        procedure CHECK_RESET (constant EXPECTED : in std_logic) is
        begin
            wait for 1 ps;
            assert (SYS_RESET_N = EXPECTED)
                report "Expected SYS_RESET_N " & std_logic'image(EXPECTED)
                    & ", got " & std_logic'image(SYS_RESET_N) severity failure;
        end procedure;

        procedure CHECK_RISE (constant AT_EDGE, AFTER_EDGE : in std_logic) is
        begin
            wait until rising_edge(SYS_CLK);
            -- A downstream register sees the value at the edge, before the stages update.
            assert (SYS_RESET_N = AT_EDGE)
                report "Clocked logic sampled the wrong reset level" severity failure;
            CHECK_RESET(AFTER_EDGE);
        end procedure;

        procedure CHECK_RELEASE is
        begin
            RESET_N <= '1';
            CHECK_RESET('0');
            CHECK_RISE('0', '0');
            CHECK_RISE('0', '1');
            CHECK_RISE('1', '1');
        end procedure;
    begin
        CHECK_RESET('0');
        CHECK_RISE('0', '0');
        CHECK_RISE('0', '0');

        -- Release just before a rising edge.
        wait until falling_edge(SYS_CLK);
        wait for ((SYS_CLK_PERIOD / 2) - 100 ps);
        CHECK_RELEASE;

        -- Assert and release a second reset entirely between clock edges.
        wait for (SYS_CLK_PERIOD / 8);
        RESET_N <= '0';
        CHECK_RESET('0');
        wait for (SYS_CLK_PERIOD / 8);
        CHECK_RELEASE;

        -- Release just after a rising edge, then interrupt after only one stage has advanced.
        wait until falling_edge(SYS_CLK);
        RESET_N <= '0';
        CHECK_RESET('0');
        CHECK_RISE('0', '0');
        RESET_N <= '1';
        CHECK_RESET('0');
        CHECK_RISE('0', '0');
        wait until falling_edge(SYS_CLK);
        RESET_N <= '0';
        CHECK_RESET('0');
        wait for (SYS_CLK_PERIOD / 8);
        CHECK_RELEASE;

        report "RESET_SYNCHRONIZER_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
