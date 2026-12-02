--------------------------------------------------------------------------------
-- File: REGISTER_FIELD_TB.vhdl
-- Description: Check which data bits each register width stores during a WRITE
--              and how reset clears them.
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

entity REGISTER_FIELD_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity REGISTER_FIELD_TB;

architecture TESTBENCH of REGISTER_FIELD_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    type FIELD_BYTES is array (1 to 8) of BUS_BYTE;

    signal SYS_CLK       : std_logic := '0';
    signal SYS_RESET_N   : std_logic := '0';
    signal WRITE_ENABLE  : std_logic := '1';
    signal RECEIVED_DATA : BUS_BYTE := x"FF";
    signal STORED_VALUES : FIELD_BYTES;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    FIELD_WIDTHS : for field_width in STORED_VALUES'range generate
        U_REGISTER_FIELD : entity work.REGISTER_FIELD(RTL)
            generic map (WIDTH => field_width)
            port map (
                SYS_CLK       => SYS_CLK,
                SYS_RESET_N   => SYS_RESET_N,
                WRITE_ENABLE  => WRITE_ENABLE,
                RECEIVED_DATA => RECEIVED_DATA,
                STORED_VALUE  => STORED_VALUES(field_width)((field_width - 1) downto 0)
            );
    end generate FIELD_WIDTHS;

    STIMULUS : process
        procedure CHECK_FIELDS (constant EXPECTED_BYTE : in BUS_BYTE) is
        begin
            wait for 1 ps;
            for field_width in STORED_VALUES'range loop
                assert (STORED_VALUES(field_width)((field_width - 1) downto 0) =
                        EXPECTED_BYTE((field_width - 1) downto 0))
                    report "WIDTH=" & integer'image(field_width) & " expected "
                        & to_string(EXPECTED_BYTE((field_width - 1) downto 0)) & ", got "
                        & to_string(STORED_VALUES(field_width)((field_width - 1) downto 0))
                    severity failure;
            end loop;
        end procedure;

        variable previous_byte : BUS_BYTE := x"FF";
        variable data_byte     : BUS_BYTE;
    begin
        CHECK_FIELDS(x"00");
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS(x"00");
        SYS_RESET_N <= '1';
        CHECK_FIELDS(x"00");
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS(x"FF");

        -- Keep the write window open. Each width captures the low bits of every byte.
        for byte_value in 0 to 255 loop
            data_byte := std_logic_vector(to_unsigned(byte_value, data_byte'length));
            RECEIVED_DATA <= data_byte;
            wait until falling_edge(SYS_CLK);
            CHECK_FIELDS(previous_byte);
            wait until rising_edge(SYS_CLK);
            CHECK_FIELDS(data_byte);
            previous_byte := data_byte;
        end loop;

        WRITE_ENABLE <= '0';
        RECEIVED_DATA <= x"00";
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS(x"FF");

        -- This entire enable pulse falls between two rising edges.
        WRITE_ENABLE <= '1';
        wait until falling_edge(SYS_CLK);
        CHECK_FIELDS(x"FF");
        WRITE_ENABLE <= '0';
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS(x"FF");

        -- Assert reset with all stored bits set and a write pending.
        WRITE_ENABLE <= '1';
        RECEIVED_DATA <= x"A5";
        wait for (SYS_CLK_PERIOD / 4);
        SYS_RESET_N <= '0';
        CHECK_FIELDS(x"00");
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS(x"00");
        SYS_RESET_N <= '1';
        CHECK_FIELDS(x"00");
        wait until rising_edge(SYS_CLK);
        CHECK_FIELDS(x"A5");

        report "REGISTER_FIELD_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
