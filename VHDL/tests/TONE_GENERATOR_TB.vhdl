--------------------------------------------------------------------------------
-- File: TONE_GENERATOR_TB.vhdl
-- Description: Check tone edge spacing and the effect of changing the
--              programmed period during playback.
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

entity TONE_GENERATOR_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity TONE_GENERATOR_TB;

architecture TESTBENCH of TONE_GENERATOR_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    constant AY_CLK_PERIOD  : time := 1 us;
    constant PERIOD_CASES   : integer_vector := (1, 2, 3, 17, 100, 257);
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    subtype PERIOD_WORD is std_logic_vector(11 downto 0);

    signal SYS_CLK             : std_logic := '0';
    signal AY_CLOCK            : std_logic := '0';
    signal RESET_N             : std_logic := '0';
    signal SYS_RESET_N         : std_logic;
    signal SAMPLE_WINDOW       : std_logic;
    signal RECEIVED_DATA       : BUS_BYTE := x"00";
    signal FINE_WRITE_ENABLE   : std_logic := '0';
    signal COARSE_WRITE_ENABLE : std_logic := '0';
    signal PROGRAMMED_PERIOD   : PERIOD_WORD;
    signal TONE_BIT            : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);
    AY_CLOCK <= (not AY_CLOCK) after (AY_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_TIMING_GENERATOR : entity work.TIMING_GENERATOR(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            CLOCK               => AY_CLOCK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            NOISE_CLEAR_RELEASE => open
        );

    U_TONE_GENERATOR : entity work.TONE_GENERATOR(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            RECEIVED_DATA       => RECEIVED_DATA,
            FINE_WRITE_ENABLE   => FINE_WRITE_ENABLE,
            COARSE_WRITE_ENABLE => COARSE_WRITE_ENABLE,
            PROGRAMMED_PERIOD   => PROGRAMMED_PERIOD,
            TONE_BIT            => TONE_BIT
        );

    STIMULUS : process
        procedure CHECK_OUTPUTS (constant EXPECTED_PERIOD : in PERIOD_WORD; constant EXPECTED_TONE : in std_logic) is
        begin
            wait for 1 ps;
            assert (PROGRAMMED_PERIOD = EXPECTED_PERIOD)
                report "Expected period $" & to_hstring(EXPECTED_PERIOD)
                    & ", got $" & to_hstring(PROGRAMMED_PERIOD) severity failure;
            assert (TONE_BIT = EXPECTED_TONE)
                report "Period $" & to_hstring(EXPECTED_PERIOD) & " expected TONE_BIT "
                    & std_logic'image(EXPECTED_TONE) & ", got " & std_logic'image(TONE_BIT) severity failure;
        end procedure;

        procedure NEXT_EDGE (constant EXPECTED_PERIOD : in PERIOD_WORD; constant EXPECTED_TONE : in std_logic) is
        begin
            wait until rising_edge(SYS_CLK);
            CHECK_OUTPUTS(EXPECTED_PERIOD, EXPECTED_TONE);
        end procedure;

        procedure WRITE_BYTE (
            signal   ENABLE          : out std_logic;
            constant DATA_BYTE       : in  BUS_BYTE;
            constant EXPECTED_PERIOD : in  PERIOD_WORD;
            constant EXPECTED_TONE   : in  std_logic
        ) is
        begin
            ENABLE <= '1';
            RECEIVED_DATA <= DATA_BYTE;
            NEXT_EDGE(EXPECTED_PERIOD, EXPECTED_TONE);
            ENABLE <= '0';
        end procedure;

        procedure RELEASE_RESET is
        begin
            wait for 5 us;
            wait until falling_edge(AY_CLOCK);
            RESET_N <= '1';
            -- Reset has already captured zero equality in this open window.
            NEXT_EDGE(x"000", '1');
            NEXT_EDGE(x"000", '1');
            NEXT_EDGE(x"000", '1');
        end procedure;

        procedure WAIT_FOR_WINDOW (constant EXPECTED_LEVEL : in std_logic) is
        begin
            wait on SAMPLE_WINDOW, TONE_BIT for (9 * AY_CLK_PERIOD);
            assert (SAMPLE_WINDOW'event and (SAMPLE_WINDOW = EXPECTED_LEVEL) and (not TONE_BIT'event))
                report "Expected window " & std_logic'image(EXPECTED_LEVEL) & " before another tone flip"
                severity failure;
        end procedure;

        procedure CHECK_FLIP_SPACING (constant PERIOD_VALUE : in positive) is
            constant TARGET     : PERIOD_WORD := std_logic_vector(to_unsigned(PERIOD_VALUE, PERIOD_WORD'length));
            constant HALF_CYCLE : time := ((8 * PERIOD_VALUE) * AY_CLK_PERIOD);
            constant HELD_TONE  : std_logic := TONE_BIT;
            variable previous_flip : time;

            procedure WAIT_FOR_FLIP (constant TIMEOUT : in time) is
                constant OLD_TONE : std_logic := TONE_BIT;
            begin
                wait on TONE_BIT for TIMEOUT;
                assert (TONE_BIT'event and (TONE_BIT = (not OLD_TONE)) and (SAMPLE_WINDOW = '1'))
                    report "Expected a flip in an open window for period " & integer'image(PERIOD_VALUE)
                    severity failure;
            end procedure;
        begin
            -- Program the new period in a window whose match has already been accepted.
            WRITE_BYTE(FINE_WRITE_ENABLE, TARGET(7 downto 0),
                       (PROGRAMMED_PERIOD(11 downto 8) & TARGET(7 downto 0)), HELD_TONE);
            WRITE_BYTE(COARSE_WRITE_ENABLE, (x"F" & TARGET(11 downto 8)), TARGET, HELD_TONE);
            WAIT_FOR_FLIP(HALF_CYCLE + (9 * AY_CLK_PERIOD));
            for interval_index in 1 to 3 loop
                previous_flip := now;
                WAIT_FOR_FLIP(HALF_CYCLE + (2 * SYS_CLK_PERIOD));
                -- Sampling the AY clock can move an edge by one SYS_CLK period.
                assert ((abs ((now - previous_flip) - HALF_CYCLE)) <= SYS_CLK_PERIOD)
                    report "Period " & integer'image(PERIOD_VALUE) & " expected flip spacing "
                        & time'image(HALF_CYCLE) & ", got " & time'image(now - previous_flip) severity failure;
            end loop;
        end procedure;
    begin
        CHECK_OUTPUTS(x"000", '1');
        RELEASE_RESET;
        WRITE_BYTE(FINE_WRITE_ENABLE, x"04", x"004", '1');
        WAIT_FOR_WINDOW('0');
        NEXT_EDGE(x"004", '1');  -- The closing transfer advanced the count to one.

        -- Create and remove equality while closed, then create it again inside the window.
        WRITE_BYTE(FINE_WRITE_ENABLE, x"01", x"001", '1');
        WRITE_BYTE(COARSE_WRITE_ENABLE, x"F1", x"101", '1');
        WAIT_FOR_WINDOW('1');
        NEXT_EDGE(x"101", '1');
        WRITE_BYTE(COARSE_WRITE_ENABLE, x"F0", x"001", '1');
        -- Readback already holds $001. The 20 ns sense delay is rounded up
        -- to whole fabric clocks before the tone latch sees the new equality.
        for sample_index in 1 to (1 + ((SYS_CLK_HZ - 1) / 50_000_000)) loop
            NEXT_EDGE(x"001", '1');
        end loop;
        NEXT_EDGE(x"001", '0');

        -- Writing zero matches the cleared count in the already-serviced window.
        WRITE_BYTE(FINE_WRITE_ENABLE, x"00", x"000", '0');
        NEXT_EDGE(x"000", '0');
        WRITE_BYTE(FINE_WRITE_ENABLE, x"01", x"001", '0');
        WAIT_FOR_WINDOW('0');
        NEXT_EDGE(x"001", '0');
        WAIT_FOR_WINDOW('1');
        -- Count one matches the old period on the same edge that captures the new coarse field.
        WRITE_BYTE(COARSE_WRITE_ENABLE, x"E1", x"101", '1');

        wait for (SYS_CLK_PERIOD / 4);
        RESET_N <= '0';
        CHECK_OUTPUTS(x"000", '1');
        RELEASE_RESET;

        -- Allow --stop-time=15ms for all six periods at a 1 MHz AY clock.
        for case_index in PERIOD_CASES'range loop
            CHECK_FLIP_SPACING(PERIOD_CASES(case_index));
        end loop;
        report "TONE_GENERATOR_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
