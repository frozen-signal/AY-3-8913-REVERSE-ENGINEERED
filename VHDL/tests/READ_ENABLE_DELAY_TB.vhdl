--------------------------------------------------------------------------------
-- File: READ_ENABLE_DELAY_TB.vhdl
-- Description: Check when a qualified READ enables the DA drivers and when an
--              interrupted READ releases them.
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

entity READ_ENABLE_DELAY_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity READ_ENABLE_DELAY_TB;

architecture TESTBENCH of READ_ENABLE_DELAY_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    signal SYS_CLK          : std_logic := '0';
    signal RAW_READ_REQUEST : std_logic := '0';
    signal READ_ACTIVE      : std_logic := '0';
    signal DA_OE            : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_READ_ENABLE_DELAY : entity work.READ_ENABLE_DELAY(RTL)
        port map (
            SYS_CLK          => SYS_CLK,
            RAW_READ_REQUEST => RAW_READ_REQUEST,
            READ_ACTIVE      => READ_ACTIVE,
            DA_OE            => DA_OE
        );

    STIMULUS : process
        procedure CHECK_OE (constant EXPECTED : in std_logic) is
        begin
            assert (DA_OE = EXPECTED)
                report "DA_OE expected " & std_logic'image(EXPECTED) & ", got "
                    & std_logic'image(DA_OE) & " with raw/qualified read "
                    & std_logic'image(RAW_READ_REQUEST) & "/" & std_logic'image(READ_ACTIVE)
                severity failure;
        end procedure;

        procedure CHECK_NEXT_EDGE (constant EXPECTED : in std_logic) is
        begin
            wait until rising_edge(SYS_CLK);
            wait for 1 ps;
            CHECK_OE(EXPECTED);
        end procedure;
    begin
        wait for 1 ps;
        CHECK_OE('0');
        READ_ACTIVE <= '1';
        CHECK_NEXT_EDGE('0');
        CHECK_NEXT_EDGE('0');

        -- The pins request READ first. Only the later qualified request can arm DA.
        RAW_READ_REQUEST <= '1';
        READ_ACTIVE <= '0';
        CHECK_NEXT_EDGE('0');
        CHECK_NEXT_EDGE('0');
        wait until falling_edge(SYS_CLK);
        READ_ACTIVE <= '1';
        wait for 1 ps;
        CHECK_OE('0');
        CHECK_NEXT_EDGE('1');
        CHECK_NEXT_EDGE('1');

        -- Abort and re-enter entirely between rising edges with qualification still high.
        wait until falling_edge(SYS_CLK);
        RAW_READ_REQUEST <= '0';
        wait for 1 ps;
        CHECK_OE('0');
        RAW_READ_REQUEST <= '1';
        wait for 1 ps;
        CHECK_OE('0');
        CHECK_NEXT_EDGE('0');  -- First rebuild the raw-pin permission.
        CHECK_NEXT_EDGE('1');

        wait until falling_edge(SYS_CLK);
        READ_ACTIVE <= '0';
        wait for 1 ps;
        CHECK_OE('0');
        CHECK_NEXT_EDGE('0');
        READ_ACTIVE <= '1';
        wait for 1 ps;
        CHECK_OE('0');
        CHECK_NEXT_EDGE('1');
        report "READ_ENABLE_DELAY_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
