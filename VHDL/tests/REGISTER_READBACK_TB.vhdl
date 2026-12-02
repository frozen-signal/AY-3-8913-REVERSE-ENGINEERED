--------------------------------------------------------------------------------
-- File: REGISTER_READBACK_TB.vhdl
-- Description: Check the byte returned at each register address and how
--              readback follows changes to the selected field.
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

entity REGISTER_READBACK_TB is
end entity REGISTER_READBACK_TB;

architecture TESTBENCH of REGISTER_READBACK_TB is
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    type REGISTER_BYTES is array (0 to 13) of BUS_BYTE;
    -- Bits returned on ordinary reads, indexed by the numeric bus address.
    constant READ_MASKS : REGISTER_BYTES := (
        0 | 2 | 4 | 11 | 12 => x"FF",
        1 | 3 | 5 | 13      => x"0F",
        6 | 8 | 9 | 10      => x"1F",
        7                   => x"3F"
    );
    signal OWNER_BYTES        : REGISTER_BYTES := (others => x"FF");
    signal DECODE_ENABLED     : std_logic := '0';
    signal REGISTER_NUMBER    : std_logic_vector(3 downto 0) := x"0";
    signal ABSENT_READ_BYTE   : BUS_BYTE := x"00";
    signal REGISTER_READ_DATA : BUS_BYTE;
begin
    U_REGISTER_READBACK : entity work.REGISTER_READBACK(RTL)
        port map (
            DECODE_ENABLED     => DECODE_ENABLED,
            REGISTER_NUMBER    => REGISTER_NUMBER,
            ABSENT_READ_BYTE   => ABSENT_READ_BYTE,
            TONE_PERIOD_A      => (OWNER_BYTES(1)(3 downto 0) & OWNER_BYTES(0)),
            TONE_PERIOD_B      => (OWNER_BYTES(3)(3 downto 0) & OWNER_BYTES(2)),
            TONE_PERIOD_C      => (OWNER_BYTES(5)(3 downto 0) & OWNER_BYTES(4)),
            NOISE_PERIOD       => OWNER_BYTES(6)(4 downto 0),
            MIXER_DISABLE      => OWNER_BYTES(7)(5 downto 0),
            AMPLITUDE_A        => OWNER_BYTES(8)(4 downto 0),
            AMPLITUDE_B        => OWNER_BYTES(9)(4 downto 0),
            AMPLITUDE_C        => OWNER_BYTES(10)(4 downto 0),
            ENVELOPE_PERIOD    => (OWNER_BYTES(12) & OWNER_BYTES(11)),
            ENVELOPE_SHAPE     => OWNER_BYTES(13)(3 downto 0),
            REGISTER_READ_DATA => REGISTER_READ_DATA
        );

    STIMULUS : process
        procedure CHECK_BYTE (constant EXPECTED : in BUS_BYTE) is
        begin
            wait for 1 ns;
            assert (REGISTER_READ_DATA = EXPECTED)
                report "Read address " & to_hstring(REGISTER_NUMBER) & " expected "
                    & to_string(EXPECTED) & ", got " & to_string(REGISTER_READ_DATA)
                severity failure;
        end procedure;

        variable input_byte : BUS_BYTE;
    begin
        for register_index in OWNER_BYTES'range loop
            REGISTER_NUMBER <= std_logic_vector(to_unsigned(register_index, REGISTER_NUMBER'length));
            DECODE_ENABLED <= '0';
            CHECK_BYTE(x"00");
            DECODE_ENABLED <= '1';
            CHECK_BYTE(READ_MASKS(register_index));

            -- Hold the address and change the owner's data to check the combinational read path.
            for byte_value in 0 to 255 loop
                input_byte := std_logic_vector(to_unsigned(byte_value, input_byte'length));
                OWNER_BYTES(register_index) <= input_byte;
                CHECK_BYTE(input_byte and READ_MASKS(register_index));
            end loop;
        end loop;

        for register_index in 14 to 15 loop
            REGISTER_NUMBER <= std_logic_vector(to_unsigned(register_index, REGISTER_NUMBER'length));
            DECODE_ENABLED <= '1';
            for byte_value in 0 to 255 loop
                input_byte := std_logic_vector(to_unsigned(byte_value, input_byte'length));
                ABSENT_READ_BYTE <= input_byte;
                CHECK_BYTE(input_byte);
            end loop;
            DECODE_ENABLED <= '0';
            CHECK_BYTE(x"00");
        end loop;
        report "REGISTER_READBACK_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
