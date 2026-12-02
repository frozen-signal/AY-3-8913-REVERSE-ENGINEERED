--------------------------------------------------------------------------------
-- File: BUS_CONTROL_DECODER_TB.vhdl
-- Description: Check how BDIR and BC1 open the address, WRITE and READ windows
--              as the bus command changes.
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

entity BUS_CONTROL_DECODER_TB is
    generic (
        SYS_CLK_HZ       : positive := 150_000_000;
        EXPECTED_SAMPLES : positive := ((SYS_CLK_HZ / 20_000_000) + 3)
    );
end entity BUS_CONTROL_DECODER_TB;

architecture TESTBENCH of BUS_CONTROL_DECODER_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    -- Window bits are latch, write, read, in that order.
    subtype WINDOWS is std_logic_vector(2 downto 0);
    constant CLOSED     : WINDOWS := "000";
    constant LATCH_ONLY : WINDOWS := "100";
    constant WRITE_ONLY : WINDOWS := "010";
    constant READ_ONLY  : WINDOWS := "001";

    signal SYS_CLK             : std_logic := '0';
    signal SYS_RESET_N         : std_logic := '0';
    signal SELECTED            : std_logic := '1';
    signal COMMAND             : std_logic_vector(1 downto 0) := "11";
    signal SAVED_ADDRESS_MATCH : std_logic := '0';
    signal LATCH_ADDRESS, WRITE_ACTIVE, READ_ACTIVE : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_BUS_CONTROL_DECODER : entity work.BUS_CONTROL_DECODER(RTL)
        generic map (
            SYS_CLK_HZ => SYS_CLK_HZ
        )
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            SELECTED            => SELECTED,
            BDIR                => COMMAND(1),
            BC1                 => COMMAND(0),
            SAVED_ADDRESS_MATCH => SAVED_ADDRESS_MATCH,
            LATCH_ADDRESS       => LATCH_ADDRESS,
            READ_ACTIVE         => READ_ACTIVE,
            WRITE_ACTIVE        => WRITE_ACTIVE
        );

    STIMULUS : process
        procedure CHECK_WINDOWS (constant EXPECTED : in WINDOWS) is
            variable observed : WINDOWS;
        begin
            observed := (LATCH_ADDRESS & WRITE_ACTIVE & READ_ACTIVE);
            assert (observed = EXPECTED)
                report "BDIR/BC1 " & to_string(COMMAND) & " expected latch/write/read "
                    & to_string(EXPECTED) & ", got " & to_string(observed)
                severity failure;
        end procedure;

        procedure CHECK_EDGES (constant COUNT : in natural; constant EXPECTED : in WINDOWS) is
        begin
            for sample_index in 1 to COUNT loop
                wait until rising_edge(SYS_CLK);
                wait for 1 ps;
                CHECK_WINDOWS(EXPECTED);
            end loop;
        end procedure;

        procedure CHECK_QUALIFICATION (constant EXPECTED : in WINDOWS) is
        begin
            wait for 1 ps;
            CHECK_WINDOWS(CLOSED);
            CHECK_EDGES((EXPECTED_SAMPLES - 1), CLOSED);
            CHECK_EDGES(2, EXPECTED);  -- Opens on the last required sample and stays open.
        end procedure;
    begin
        CHECK_EDGES(EXPECTED_SAMPLES, CLOSED);
        wait until rising_edge(SYS_CLK);
        SYS_RESET_N <= '1';
        CHECK_QUALIFICATION(LATCH_ONLY);  -- A fresh address needs no saved match.

        COMMAND <= "10";
        CHECK_QUALIFICATION(CLOSED);      -- Stable WRITE with a saved mismatch.
        SAVED_ADDRESS_MATCH <= '1';
        wait for 1 ps;
        CHECK_WINDOWS(WRITE_ONLY);
        COMMAND <= "01";
        CHECK_QUALIFICATION(READ_ONLY);
        SAVED_ADDRESS_MATCH <= '0';
        wait for 1 ps;
        CHECK_WINDOWS(CLOSED);
        CHECK_EDGES(EXPECTED_SAMPLES, CLOSED);

        SAVED_ADDRESS_MATCH <= '1';
        COMMAND <= "00";
        CHECK_QUALIFICATION(CLOSED);
        -- A temporary WRITE on the way to LATCH must never reach a register.
        COMMAND <= "10";
        CHECK_EDGES((EXPECTED_SAMPLES - 1), CLOSED);
        COMMAND <= "11";
        CHECK_QUALIFICATION(LATCH_ONLY);
        COMMAND <= "10";
        CHECK_QUALIFICATION(WRITE_ONLY);

        SELECTED <= '0';
        wait for 1 ps;
        CHECK_WINDOWS(CLOSED);
        CHECK_EDGES(EXPECTED_SAMPLES, CLOSED);
        SELECTED <= '1';
        CHECK_QUALIFICATION(WRITE_ONLY);

        wait until falling_edge(SYS_CLK);
        SYS_RESET_N <= '0';
        wait for 1 ps;
        CHECK_WINDOWS(CLOSED);
        CHECK_EDGES(2, CLOSED);
        SYS_RESET_N <= '1';
        CHECK_QUALIFICATION(WRITE_ONLY);
        report "BUS_CONTROL_DECODER_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
