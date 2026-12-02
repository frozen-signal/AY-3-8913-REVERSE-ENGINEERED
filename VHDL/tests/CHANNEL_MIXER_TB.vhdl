--------------------------------------------------------------------------------
-- File: CHANNEL_MIXER_TB.vhdl
-- Description: Check every combination of tone, noise and their two mixer
--              disable bits for one channel.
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

entity CHANNEL_MIXER_TB is
end entity CHANNEL_MIXER_TB;

architecture TESTBENCH of CHANNEL_MIXER_TB is
    -- Columns are (TONE_BIT, NOISE_BIT) in the order 00, 01, 10, 11.
    type MUTE_TABLE is array (0 to 3) of std_logic_vector(0 to 3);
    constant EXPECTED_MUTE : MUTE_TABLE := (
        0 => "1110",  -- Both generators enabled
        1 => "1100",  -- Noise bypassed
        2 => "1010",  -- Tone bypassed
        3 => "0000"   -- Both bypassed
    );
    signal DISABLE_BITS, GENERATOR_BITS : std_logic_vector(1 downto 0);
    signal MUTE : std_logic;
begin
    U_CHANNEL_MIXER : entity work.CHANNEL_MIXER(RTL)
        port map (
            TONE_BIT      => GENERATOR_BITS(1),
            NOISE_BIT     => GENERATOR_BITS(0),
            TONE_DISABLE  => DISABLE_BITS(1),
            NOISE_DISABLE => DISABLE_BITS(0),
            MUTE          => MUTE
        );

    STIMULUS : process
    begin
        for disable_index in EXPECTED_MUTE'range loop
            DISABLE_BITS <= std_logic_vector(to_unsigned(disable_index, DISABLE_BITS'length));
            for generator_index in EXPECTED_MUTE(disable_index)'range loop
                GENERATOR_BITS <= std_logic_vector(to_unsigned(generator_index, GENERATOR_BITS'length));
                wait for 1 ns;
                assert (MUTE = EXPECTED_MUTE(disable_index)(generator_index))
                    report "Tone/noise disable " & to_string(DISABLE_BITS)
                        & ", tone/noise levels " & to_string(GENERATOR_BITS)
                        & " expected MUTE " & std_logic'image(EXPECTED_MUTE(disable_index)(generator_index))
                        & ", got " & std_logic'image(MUTE) severity failure;
            end loop;
        end loop;
        report "CHANNEL_MIXER_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
