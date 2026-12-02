--------------------------------------------------------------------------------
-- File: TONE_WRITE_READBACK_CHECK.vhdl
-- Description: Every trial contains 18 BDIR strobes. The last four select R0,
--              rewrite its old value, write the target value, and select R4.
--              Use the captured strobes to delimit each window independently of
--              the simulated audio.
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
use work.CAPTURE_CHECKS.all;

entity TONE_WRITE_READBACK_CHECK is
    generic (
        MEASUREMENTS, CAPTURE_NAME : string;
        SYS_CLK_HZ : positive;
        FIRST_RISE : time;
        TRIAL_COUNT : positive;
        STRICT : boolean := false
    );
    port (
        BDIR : in std_logic;
        CLOCK_COUNT : in natural;
        LEVEL_A, LEVEL_C : in unsigned(3 downto 0);
        READ_SAMPLE : in natural;
        READ_BYTE : in std_logic_vector(7 downto 0);
        STREAM_DONE : in boolean;
        CHECKED : out boolean
    );
end entity;

architecture TESTBENCH of TONE_WRITE_READBACK_CHECK is
    constant RUN_NAME : string := (CAPTURE_NAME & " " & integer'image(SYS_CLK_HZ) &
                                   " Hz phase " & time'image(FIRST_RISE));
begin
    process
        file measurements_in : text open read_mode is MEASUREMENTS;
        variable row : line;
        variable strobes : CLOCK_EDGES(1 to (18 * TRIAL_COUNT));
        variable a_rises, c_rises : CLOCK_EDGES(1 to (128 * TRIAL_COUNT));
        variable reads : integer_vector(1 to (4 * TRIAL_COUNT));
        variable a_count, c_count, strobe_count, read_count : natural := 0;
        variable previous_a, previous_c : unsigned(3 downto 0) := x"0";
        variable trial, write_offset, target, ordinal, expected_byte : integer;
        variable offset_field : character;
        variable has_offset : boolean;
        variable a_expected, c_expected : integer_vector(1 to 64);
        variable measured_a_count, measured_c_count, alternatives, rate, phase, alt_span, alt_ordinal : natural;
        variable accepted_span, accepted_ordinal, a_span, same_write_span : natural;
        variable start_at, same_at, end_at : time;
        variable first_a, last_a, first_c, last_c, strobe_offset, span : natural;
        variable matches, errors, before_errors : natural := 0;
        procedure REQUIRE_MATCH(condition : boolean; detail : string) is
        begin
            EXPECT(condition, RUN_NAME & " trial " & integer'image(trial) & " " & detail, errors);
        end procedure;
        procedure WINDOW(constant edges : CLOCK_EDGES; count : natural; left_at, right_at : time;
                         variable first, last : out natural) is
        begin
            first := 1;
            while ((first <= count) and (edges(first).stamp <= left_at)) loop
                first := (first + 1);
            end loop;
            last := (first - 1);
            while ((last < count) and (edges(last + 1).stamp < right_at)) loop
                last := (last + 1);
            end loop;
        end procedure;
    begin
        loop
            wait on BDIR, LEVEL_A, LEVEL_C, READ_SAMPLE, STREAM_DONE;
            exit when STREAM_DONE;
            if rising_edge(BDIR) then
                -- A simultaneous AY CLOCK rise is included in the ordinal.
                APPEND_EDGE(strobes, strobe_count, now, CLOCK_COUNT);
            end if;
            if ((now > 0 ns) and (LEVEL_A'event or LEVEL_C'event)) then
                assert (((LEVEL_A = 0) or (LEVEL_A = 15)) and ((LEVEL_C = 0) or (LEVEL_C = 15)))
                    report RUN_NAME & " invalid tone amplitude" severity failure;
                if (LEVEL_A > previous_a) then
                    APPEND_EDGE(a_rises, a_count, now, CLOCK_COUNT);
                end if;
                if (LEVEL_C > previous_c) then
                    APPEND_EDGE(c_rises, c_count, now, CLOCK_COUNT);
                end if;
                previous_a := LEVEL_A;
                previous_c := LEVEL_C;
            end if;
            if READ_SAMPLE'event then
                assert (READ_SAMPLE <= reads'length) report RUN_NAME & " extra READ" severity failure;
                read_count := READ_SAMPLE;
                reads(read_count) := to_integer(unsigned(READ_BYTE));
            end if;
        end loop;
        assert ((strobe_count = strobes'length) and (read_count = reads'length))
            report RUN_NAME & " incorrect BDIR or READ count" severity failure;
        for index in 1 to TRIAL_COUNT loop
            NEXT_DATA(measurements_in, row);
            assert (row /= null) report "Incomplete tone-write measurement table" severity failure;
            read(row, trial);
            assert (trial = index) report "Out-of-order tone-write trial" severity failure;
            read(row, write_offset, has_offset);
            if (not has_offset) then
                NEXT_FIELD(row, offset_field);
                assert ((offset_field = '-') and (TRIAL_COUNT = 1))
                    report "Missing timing offset in a tone-write sweep" severity failure;
            end if;
            read(row, target);
            before_errors := errors;
            for byte_index in 1 to 4 loop
                read(row, expected_byte);
                REQUIRE_MATCH((reads((4 * (index - 1)) + byte_index) = expected_byte),
                              "READ " & integer'image(byte_index) & " expected " & integer'image(expected_byte) &
                              ", got " & integer'image(reads((4 * (index - 1)) + byte_index)));
            end loop;
            read(row, measured_a_count);
            assert ((measured_a_count >= 4) and (measured_a_count <= a_expected'length)) severity failure;
            for distance in 1 to measured_a_count loop
                read(row, a_expected(distance));
            end loop;
            read(row, measured_c_count);
            assert ((measured_c_count >= 4) and (measured_c_count <= c_expected'length)) severity failure;
            for distance in 1 to measured_c_count loop
                read(row, c_expected(distance));
            end loop;
            read(row, alternatives);
            accepted_span := 0;
            accepted_ordinal := 0;
            for alternative in 1 to alternatives loop
                NEXT_DATA(measurements_in, row);
                read(row, rate);
                read(row, phase);
                read(row, alt_span);
                read(row, alt_ordinal);
                if ((not STRICT) and (rate = SYS_CLK_HZ) and ((phase * 1 fs) = FIRST_RISE)) then
                    accepted_span := alt_span;
                    accepted_ordinal := alt_ordinal;
                end if;
            end loop;

            strobe_offset := (18 * (index - 1));
            start_at := strobes(strobe_offset + 15).stamp;
            same_at := strobes(strobe_offset + 16).stamp;
            end_at := strobes(strobe_offset + 18).stamp;
            WINDOW(a_rises, a_count, start_at, end_at, first_a, last_a);
            WINDOW(c_rises, c_count, start_at, end_at, first_c, last_c);
            if ((last_a /= (first_a + measured_a_count)) or (last_c /= (first_c + measured_c_count))) then
                REQUIRE_MATCH(false, "incorrect number of A or C intervals");
                next;
            end if;
            for distance in 0 to 3 loop
                REQUIRE_MATCH((a_rises(first_a + distance).ordinal = c_rises(first_c + distance).ordinal),
                              "initial A and C phase differs");
            end loop;
            for distance in 1 to measured_c_count loop
                span := (c_rises(first_c + distance).ordinal - c_rises(first_c + distance - 1).ordinal);
                REQUIRE_MATCH((span = c_expected(distance)), "C interval " & integer'image(distance) &
                              " expected " & integer'image(c_expected(distance)) & ", got " & integer'image(span));
            end loop;
            same_write_span := 0;
            for distance in 1 to measured_a_count loop
                span := (a_rises(first_a + distance).ordinal - a_rises(first_a + distance - 1).ordinal);
                if ((a_rises(first_a + distance - 1).stamp <= same_at) and
                    (a_rises(first_a + distance).stamp > same_at)) then
                    same_write_span := span;
                end if;
                if (distance = 4) then
                    a_span := span;
                else
                    REQUIRE_MATCH((span = a_expected(distance)), "A interval " & integer'image(distance) &
                                  " expected " & integer'image(a_expected(distance)) & ", got " & integer'image(span));
                end if;
            end loop;
            REQUIRE_MATCH((same_write_span = 512), "same-value WRITE changed the tone");
            ordinal := (c_rises(first_c + 4).ordinal - strobes(strobe_offset + 1).ordinal);
            if ((a_span = a_expected(4)) and (ordinal = target)) then
                if (before_errors = errors) then
                    matches := (matches + 1);
                end if;
            elsif ((accepted_span /= 0) and (a_span = accepted_span) and (ordinal = accepted_ordinal)) then
                if (errors = before_errors) then
                    report "KNOWN AY " & RUN_NAME & " trial " & integer'image(trial) & " original A " &
                           integer'image(a_expected(4)) & ", target " & integer'image(target) & ", replay A " &
                           integer'image(a_span) & ", target " & integer'image(ordinal);
                end if;
            else
                REQUIRE_MATCH(false, "original A " & integer'image(a_expected(4)) & ", target " &
                              integer'image(target) & ", replay A " & integer'image(a_span) & ", target " & integer'image(ordinal));
            end if;
        end loop;
        NEXT_DATA(measurements_in, row);
        assert (row = null) report "Extra tone-write trial or exception" severity failure;
        report "MATCHES " & CAPTURE_NAME & " " & integer'image(matches) & " " & integer'image(TRIAL_COUNT);
        assert (errors = 0) report RUN_NAME & " failed capture comparison" severity failure;
        CHECKED <= true;
        wait;
    end process;
end architecture;
