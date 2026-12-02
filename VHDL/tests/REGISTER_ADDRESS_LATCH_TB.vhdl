--------------------------------------------------------------------------------
-- File: REGISTER_ADDRESS_LATCH_TB.vhdl
-- Description: Check that the register number and upper-address match latch
--              together and that a clear invalidates the match.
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
use work.AY_REGISTER_NAMES.REGISTER_NAME;
use std.env.finish;

entity REGISTER_ADDRESS_LATCH_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity REGISTER_ADDRESS_LATCH_TB;

architecture TESTBENCH of REGISTER_ADDRESS_LATCH_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    signal SYS_CLK             : std_logic := '0';
    signal LATCH_ADDRESS       : std_logic := '0';
    signal CLEAR_ADDRESS_MATCH : std_logic := '1';
    signal RECEIVED_ADDRESS    : std_logic_vector(3 downto 0) := x"0";
    signal LIVE_ADDRESS_MATCH  : std_logic := '0';
    signal REGISTER_NUMBER     : std_logic_vector(3 downto 0);
    signal SAVED_ADDRESS_MATCH : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_REGISTER_ADDRESS_LATCH : entity work.REGISTER_ADDRESS_LATCH(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            LATCH_ADDRESS       => LATCH_ADDRESS,
            CLEAR_ADDRESS_MATCH => CLEAR_ADDRESS_MATCH,
            RECEIVED_ADDRESS    => RECEIVED_ADDRESS,
            LIVE_ADDRESS_MATCH  => LIVE_ADDRESS_MATCH,
            REGISTER_NUMBER     => REGISTER_NUMBER,
            SAVED_ADDRESS_MATCH => SAVED_ADDRESS_MATCH
        );

    STIMULUS : process
        procedure CHECK_HELD (
            constant EXPECTED_NUMBER : in std_logic_vector(3 downto 0);
            constant EXPECTED_MATCH  : in std_logic
        ) is
        begin
            wait for 1 ps;
            assert (REGISTER_NUMBER = EXPECTED_NUMBER)
                report "Expected " & REGISTER_NAME(EXPECTED_NUMBER)
                    & ", got " & REGISTER_NAME(REGISTER_NUMBER) severity failure;
            assert (SAVED_ADDRESS_MATCH = EXPECTED_MATCH)
                report "Expected saved match " & std_logic'image(EXPECTED_MATCH)
                    & ", got " & std_logic'image(SAVED_ADDRESS_MATCH) severity failure;
        end procedure;
    begin
        wait for 1 ps;
        assert (SAVED_ADDRESS_MATCH = '0') report "Match must clear before the first edge" severity failure;

        CLEAR_ADDRESS_MATCH <= '0';
        LATCH_ADDRESS <= '1';
        RECEIVED_ADDRESS <= x"9";
        LIVE_ADDRESS_MATCH <= '1';
        wait until rising_edge(SYS_CLK);
        CHECK_HELD(x"9", '1');

        -- Successive edges in one open window capture both a miss and a match.
        RECEIVED_ADDRESS <= x"6";
        LIVE_ADDRESS_MATCH <= '0';
        wait until falling_edge(SYS_CLK);
        CHECK_HELD(x"9", '1');
        wait until rising_edge(SYS_CLK);
        CHECK_HELD(x"6", '0');
        RECEIVED_ADDRESS <= x"B";
        LIVE_ADDRESS_MATCH <= '1';
        wait until rising_edge(SYS_CLK);
        CHECK_HELD(x"B", '1');

        LATCH_ADDRESS <= '0';
        RECEIVED_ADDRESS <= x"4";
        LIVE_ADDRESS_MATCH <= '0';
        wait until rising_edge(SYS_CLK);
        CHECK_HELD(x"B", '1');

        -- A clear pulse between rising edges invalidates the match until the next capture.
        wait until falling_edge(SYS_CLK);
        CLEAR_ADDRESS_MATCH <= '1';
        CHECK_HELD(x"B", '0');
        CLEAR_ADDRESS_MATCH <= '0';
        CHECK_HELD(x"B", '0');
        wait until rising_edge(SYS_CLK);
        CHECK_HELD(x"B", '0');

        -- Clear also wins at a capture edge. Release permits capture at the next rise.
        CLEAR_ADDRESS_MATCH <= '1';
        LATCH_ADDRESS <= '1';
        LIVE_ADDRESS_MATCH <= '1';
        wait until rising_edge(SYS_CLK);
        CHECK_HELD(x"B", '0');
        CLEAR_ADDRESS_MATCH <= '0';
        CHECK_HELD(x"B", '0');
        wait until rising_edge(SYS_CLK);
        CHECK_HELD(x"4", '1');

        report "REGISTER_ADDRESS_LATCH_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
