--------------------------------------------------------------------------------
-- File: NOISE_SEQUENCE_REPEAT_TB.vhdl
-- Description: Compare Channel A with the recorded noise sequence through all
--              131071 shifts and the first 495 bits of the next cycle.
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
use std.textio.all;
use std.env.finish;

entity NOISE_SEQUENCE_REPEAT_TB is
    generic (NOISE_BITS_FILE : string := "tests/vectors/channel-a-noise-bits-through-first-repeat.txt";
             SYS_CLK_HZ : positive := 100_000_000);
end entity NOISE_SEQUENCE_REPEAT_TB;

architecture TESTBENCH of NOISE_SEQUENCE_REPEAT_TB is
    constant HOST_TICK  : time := 69_842_416 fs;
    constant CORE_PERIOD : time := (1 sec / SYS_CLK_HZ);
    constant REPEAT_BITS : positive := 131_071;
    constant RETURN_BITS : positive := 495;
    constant BIT_TIME    : time := (16 * 31 * 8 * HOST_TICK);
    constant NOISE_TIME_RESOLUTION : time := 8 us;

    subtype CAPTURE_BITS is bit_vector(0 to (REPEAT_BITS + RETURN_BITS - 1));

    impure function read_noise_bits return CAPTURE_BITS is
        file source : text open read_mode is NOISE_BITS_FILE;
        variable row_text : line;
        variable bits : CAPTURE_BITS;
        variable count : natural := 0;
    begin
        while (not endfile(source)) loop
            readline(source, row_text);
            for column in row_text.all'range loop
                assert (count < bits'length) report "Too many Channel A noise bits" severity failure;
                case row_text.all(column) is
                    when '0' => bits(count) := '0';
                    when '1' => bits(count) := '1';
                    when others => report "Invalid noise noise bit" severity failure;
                end case;
                count := (count + 1);
            end loop;
        end loop;
        assert (count = bits'length) report "Incomplete Channel A noise sequence" severity failure;
        assert ((bits(REPEAT_BITS - 1) = '0') and (bits(0) = '1') and
                (bits(0 to (RETURN_BITS - 1)) = bits(REPEAT_BITS to bits'high)))
            report "noise reference first rising edge or recorded return is missing" severity failure;
        return bits;
    end function;

    constant CAPTURE : CAPTURE_BITS := read_noise_bits;
    signal MARKER, RESET_N, BDIR, BC1, BUS_ACTIVE : std_logic;
    signal LEVEL_A : unsigned(3 downto 0);
begin
    U_SYSTEM : entity work.AY_CAPTURE_SYSTEM(TESTBENCH)
        generic map (PROGRAM_ID => 15, HOST_TICK => HOST_TICK, SYS_CLK_HZ => SYS_CLK_HZ)
        port map (MARKER => MARKER, RESET_N => RESET_N, BDIR => BDIR, BC1 => BC1,
                  HOST_DATA => open, LEVEL_A => LEVEL_A);

    BUS_ACTIVE <= (BDIR or BC1);

    process
        variable gate_start, first_high, expected_edge : time;
        variable expected_level : unsigned(LEVEL_A'range);
    begin
        wait until rising_edge(MARKER);
        gate_start := now;
        assert (LEVEL_A = x"0") report "case 15 noise high before its first visible bit" severity failure;
        wait on LEVEL_A for (4_632 us + NOISE_TIME_RESOLUTION);
        first_high := now;
        assert ((CAPTURE(0) = '1') and (LEVEL_A = x"F") and
                (abs ((first_high - gate_start) - 4_632 us) <= NOISE_TIME_RESOLUTION))
            report "case 15 first Channel A rise differs from noise reference" severity failure;
        assert ((RESET_N = '1') and (BUS_ACTIVE = '0'))
            report "case 15 noise started during reset or a bus access" severity failure;

        -- Wait for each transition in the recorded bits. An extra edge inside
        -- a run of equal bits wakes the check early, even if A later recovers.
        for cell in 1 to CAPTURE'high loop
            if (CAPTURE(cell) /= CAPTURE(cell - 1)) then
                expected_edge := (first_high + (cell * BIT_TIME));
                expected_level := (others => to_stdulogic(CAPTURE(cell)));
                wait on LEVEL_A for ((expected_edge + CORE_PERIOD) - now);
                assert (LEVEL_A'event and (LEVEL_A = expected_level) and
                        (abs (now - expected_edge) <= CORE_PERIOD))
                    report "case 15 Channel A differs from noise reference at bit " & integer'image(cell) severity failure;
                if (cell = REPEAT_BITS) then
                    assert (abs ((now - first_high) - 36_324_328 us) <= NOISE_TIME_RESOLUTION)
                        report "case 15 first rising edge did not return at the measured lag" severity failure;
                end if;
            end if;
        end loop;
        -- The last late sample is still inside the observed high marker.
        wait on LEVEL_A for ((first_high + (CAPTURE'high * BIT_TIME) + ((BIT_TIME * 3) / 4)) - now);
        assert ((not LEVEL_A'event) and (MARKER = '1') and (RESET_N = '1') and (BUS_ACTIVE = '0') and
                (MARKER'last_event >= (now - gate_start)) and (RESET_N'last_event >= (now - gate_start)) and
                (BUS_ACTIVE'last_event >= (now - gate_start)))
            report "case 15 final bit, uninterrupted gate or idle bus differs from noise reference" severity failure;
        wait on LEVEL_A, MARKER, BUS_ACTIVE;
        assert ((MARKER = '0') and (abs ((now - gate_start) - 36_466_216 us) <= NOISE_TIME_RESOLUTION))
            report "case 15 observation gate differs from noise reference" severity failure;
        report "PASS case 15 noise reference matched all 131566 Channel A bits, including 495 after the 131071-shift repeat";
        finish;
        wait;
    end process;

    process
    begin
        wait for 36_500 ms;
        report "case 15 did not finish the noise reference observation gate" severity failure;
        wait;
    end process;
end architecture TESTBENCH;
