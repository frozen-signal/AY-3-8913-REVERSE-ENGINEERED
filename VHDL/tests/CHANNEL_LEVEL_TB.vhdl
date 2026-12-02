--------------------------------------------------------------------------------
-- File: CHANNEL_LEVEL_TB.vhdl
-- Description: Check fixed and envelope-controlled output levels with mute
--              asserted and released.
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

entity CHANNEL_LEVEL_TB is
end entity CHANNEL_LEVEL_TB;

architecture TESTBENCH of CHANNEL_LEVEL_TB is
    signal MUTE           : std_logic;
    signal AMPLITUDE      : std_logic_vector(4 downto 0);
    signal ENVELOPE_LEVEL : std_logic_vector(3 downto 0);
    signal LEVEL          : unsigned(3 downto 0);
begin
    U_CHANNEL_LEVEL : entity work.CHANNEL_LEVEL(RTL)
        port map (
            MUTE           => MUTE,
            AMPLITUDE      => AMPLITUDE,
            ENVELOPE_LEVEL => ENVELOPE_LEVEL,
            LEVEL          => LEVEL
        );

    STIMULUS : process
        procedure CHECK_LEVEL (constant EXPECTED : in natural) is
        begin
            wait for 1 ns;
            assert (LEVEL = to_unsigned(EXPECTED, LEVEL'length))
                report "MUTE " & std_logic'image(MUTE) & ", AMPLITUDE " & to_string(AMPLITUDE)
                    & ", ENVELOPE_LEVEL " & to_hstring(ENVELOPE_LEVEL)
                    & " expected level " & natural'image(EXPECTED) & ", got $" & to_hstring(LEVEL)
                severity failure;
        end procedure;
    begin
        for fixed_value in 0 to 15 loop
            for envelope_value in 0 to 15 loop
                AMPLITUDE <= ('0' & std_logic_vector(to_unsigned(fixed_value, 4)));
                ENVELOPE_LEVEL <= std_logic_vector(to_unsigned(envelope_value, ENVELOPE_LEVEL'length));
                MUTE <= '0';
                CHECK_LEVEL(fixed_value);
                MUTE <= '1';
                CHECK_LEVEL(0);
                AMPLITUDE(4) <= '1';
                CHECK_LEVEL(0);
                MUTE <= '0';
                CHECK_LEVEL(envelope_value);
            end loop;
        end loop;

        -- Releasing mute must reveal the level the envelope reached while muted.
        MUTE <= '0';
        AMPLITUDE <= ('1' & x"9");
        ENVELOPE_LEVEL <= x"2";
        CHECK_LEVEL(2);
        MUTE <= '1';
        CHECK_LEVEL(0);
        ENVELOPE_LEVEL <= x"D";
        CHECK_LEVEL(0);
        MUTE <= '0';
        CHECK_LEVEL(13);

        report "CHANNEL_LEVEL_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
