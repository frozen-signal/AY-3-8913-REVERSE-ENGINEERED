--------------------------------------------------------------------------------
-- File: CONTROL_REGISTERS_TB.vhdl
-- Description: Check writes to R7, R10-R12 and R15, including envelope restart
--              when the same shape is written again.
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

entity CONTROL_REGISTERS_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity CONTROL_REGISTERS_TB;

architecture TESTBENCH of CONTROL_REGISTERS_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    subtype WRITE_ENABLES is std_logic_vector(13 downto 0);
    type BYTE_ARRAY is array (natural range <>) of BUS_BYTE;
    constant WRITE_PATTERNS : BYTE_ARRAY := (x"01", x"02", x"04", x"08", x"10", x"20", x"40", x"80", x"FF");
    constant NO_WRITES      : WRITE_ENABLES := (others => '0');
    constant WRITE_R15      : WRITE_ENABLES := (13 => '1', others => '0');
    constant SHAPE_BYTE     : BUS_BYTE := x"AD";

    signal SYS_CLK               : std_logic := '0';
    signal RESET_N               : std_logic := '0';
    signal SYS_RESET_N           : std_logic;
    signal RECEIVED_DATA         : BUS_BYTE := x"00";
    signal REGISTER_WRITE_ENABLE : WRITE_ENABLES := NO_WRITES;
    signal MIXER_DISABLE         : std_logic_vector(5 downto 0);
    signal AMPLITUDE_A           : std_logic_vector(4 downto 0);
    signal AMPLITUDE_B           : std_logic_vector(4 downto 0);
    signal AMPLITUDE_C           : std_logic_vector(4 downto 0);
    signal ENVELOPE_SHAPE        : std_logic_vector(3 downto 0);
    signal ENVELOPE_RESTART      : std_logic;
    signal EXPECTED_RELEASED     : std_logic := '0';
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_CONTROL_REGISTERS : entity work.CONTROL_REGISTERS(RTL)
        port map (
            SYS_CLK               => SYS_CLK,
            SYS_RESET_N           => SYS_RESET_N,
            RECEIVED_DATA         => RECEIVED_DATA,
            REGISTER_WRITE_ENABLE => REGISTER_WRITE_ENABLE,
            MIXER_DISABLE         => MIXER_DISABLE,
            AMPLITUDE_A           => AMPLITUDE_A,
            AMPLITUDE_B           => AMPLITUDE_B,
            AMPLITUDE_C           => AMPLITUDE_C,
            ENVELOPE_SHAPE        => ENVELOPE_SHAPE,
            ENVELOPE_RESTART      => ENVELOPE_RESTART
        );

    -- Compare every settled transition, including ones between SYS_CLK edges.
    RESTART_WINDOW : postponed process
        variable expected : std_logic;
    begin
        wait for 1 ps;
        loop
            expected := (EXPECTED_RELEASED and REGISTER_WRITE_ENABLE(13));
            assert (ENVELOPE_RESTART = expected)
                report "Expected ENVELOPE_RESTART " & std_logic'image(expected)
                    & ", got " & std_logic'image(ENVELOPE_RESTART) severity failure;
            wait on EXPECTED_RELEASED, REGISTER_WRITE_ENABLE, ENVELOPE_RESTART;
        end loop;
    end process;

    STIMULUS : process
        variable last_write : BYTE_ARRAY(0 to 13) := (others => x"00");
        variable enables    : WRITE_ENABLES;

        procedure CHECK_FIELD (constant REGISTER_INDEX : in natural; constant VALUE : in std_logic_vector) is
            constant EXPECTED : std_logic_vector(VALUE'range) := last_write(REGISTER_INDEX)(VALUE'range);
        begin
            assert (VALUE = EXPECTED)
                report REGISTER_NAME(REGISTER_INDEX) & " expected " & to_string(EXPECTED)
                    & ", got " & to_string(VALUE) severity failure;
        end procedure;

        procedure CHECK_FIELDS is
        begin
            wait for 1 ps;
            CHECK_FIELD(7, MIXER_DISABLE);
            CHECK_FIELD(8, AMPLITUDE_A);
            CHECK_FIELD(9, AMPLITUDE_B);
            CHECK_FIELD(10, AMPLITUDE_C);
            CHECK_FIELD(13, ENVELOPE_SHAPE);
        end procedure;

        procedure RELEASE_RESET is
        begin
            RESET_N <= '1';
            wait until rising_edge(SYS_CLK);
            CHECK_FIELDS;
            wait until rising_edge(SYS_CLK);
            EXPECTED_RELEASED <= '1';
            CHECK_FIELDS;
        end procedure;
    begin
        CHECK_FIELDS;
        RELEASE_RESET;

        -- Walk a single high bit through DA for each enable. Check every field after each write.
        for register_index in last_write'range loop
            enables := NO_WRITES;
            enables(register_index) := '1';
            REGISTER_WRITE_ENABLE <= enables;
            for pattern_index in WRITE_PATTERNS'range loop
                RECEIVED_DATA <= WRITE_PATTERNS(pattern_index);
                wait until falling_edge(SYS_CLK);
                CHECK_FIELDS;
                wait until rising_edge(SYS_CLK);
                last_write(register_index) := WRITE_PATTERNS(pattern_index);
                CHECK_FIELDS;
            end loop;
        end loop;

        REGISTER_WRITE_ENABLE <= NO_WRITES;
        RECEIVED_DATA <= SHAPE_BYTE;
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS;

        -- Leave DA unchanged across both writes. The gap is shorter than one clock.
        for write_index in 1 to 2 loop
            wait until falling_edge(SYS_CLK);
            wait for (SYS_CLK_PERIOD / 4);
            REGISTER_WRITE_ENABLE <= WRITE_R15;
            CHECK_FIELDS;
            for clock_index in 1 to 3 loop
                wait until rising_edge(SYS_CLK);
                last_write(13) := SHAPE_BYTE;
                CHECK_FIELDS;
            end loop;
            wait for (SYS_CLK_PERIOD / 4);
            REGISTER_WRITE_ENABLE <= NO_WRITES;
            CHECK_FIELDS;
        end loop;

        -- Interrupt a live restart window with all 25 stored bits set.
        REGISTER_WRITE_ENABLE <= WRITE_R15;
        RECEIVED_DATA <= x"FF";
        wait until rising_edge(SYS_CLK);
        last_write(13) := x"FF";
        CHECK_FIELDS;
        wait for (SYS_CLK_PERIOD / 4);
        RESET_N <= '0';
        EXPECTED_RELEASED <= '0';
        RECEIVED_DATA <= x"FA";
        last_write := (others => x"00");
        CHECK_FIELDS;
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS;

        -- With R15 still enabled, restart returns on edge two and shape captures on edge three.
        RELEASE_RESET;
        wait until rising_edge(SYS_CLK);
        last_write(13) := x"FA";
        CHECK_FIELDS;

        report "CONTROL_REGISTERS_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
