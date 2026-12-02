--------------------------------------------------------------------------------
-- File: PERIOD_CAPTURE_CHECK.vhdl
-- Description: Compare simulated tone intervals and envelope steps around live
--              period writes with original-chip measurements.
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

entity PERIOD_CAPTURE_CHECK is
    generic (
        MEASUREMENTS : string;
        CAPTURE_NAME : string;
        SYS_CLK_HZ : positive;
        FIRST_RISE : time;
        TRIAL_COUNT : positive;
        NOMINAL : boolean := false;
        STRICT : boolean := false
    );
    port (
        LEVEL_A, LEVEL_C : in unsigned(3 downto 0);
        CLOCK_COUNT : in natural;
        BDIR, BC1 : in std_logic;
        BUS_DATA : in std_logic_vector(7 downto 0);
        CHECKED : out boolean
    );
end entity;

architecture TESTBENCH of PERIOD_CAPTURE_CHECK is
    impure function RECORDED_PHASE return time is
        file source : text open read_mode is MEASUREMENTS;
        constant PREFIX : string := "# first_rise_fs ";
        variable record_line : line;
        variable at_100, at_150 : natural;
        variable letter : character;
    begin
        if NOMINAL then
            return ((1 sec / SYS_CLK_HZ) / 2);
        end if;
        while (not endfile(source)) loop
            readline(source, record_line);
            if (record_line.all'length > PREFIX'length) then
                if (record_line.all(1 to PREFIX'length) = PREFIX) then
                    for index in PREFIX'range loop
                        read(record_line, letter);
                    end loop;
                    read(record_line, at_100);
                    read(record_line, at_150);
                    case SYS_CLK_HZ is
                        when 100_000_000 => return (at_100 * 1 fs);
                        when 150_000_000 => return (at_150 * 1 fs);
                        when others => return -1 fs;
                    end case;
                end if;
            end if;
        end loop;
        assert false report "Missing fitted phase in " & MEASUREMENTS severity failure;
        return -1 fs;
    end function;
    constant EXPECTED_PHASE : time := RECORDED_PHASE;
    constant RUN_NAME : string := (CAPTURE_NAME & " " & integer'image(SYS_CLK_HZ) &
                                   " Hz phase " & time'image(FIRST_RISE));
begin
    process
        file measurements_in : text open read_mode is MEASUREMENTS;
        variable row : line;
        variable trial, last_trial, checked_trials, matches, errors, before_errors : natural := 0;
        variable source_kind : character;
        variable old_period, new_period, measured, target_clock, alt_100, alt_150, accepted : natural;
        variable anchor_at, end_at, write_at, event_at : time;
        variable a_rises, c_rises : CLOCK_EDGES(1 to 256);
        variable a_count, c_count, a_target, c_target, span, steps, previous_clock : natural;
        variable previous_a, previous_c : unsigned(3 downto 0);
        variable write_seen, level_event, bus_event : boolean;
        procedure REQUIRE_MATCH(condition : boolean; detail : string) is
        begin
            EXPECT(condition, RUN_NAME & " trial " & integer'image(trial) & " " & detail, errors);
        end procedure;
    begin
        loop
            NEXT_DATA(measurements_in, row);
            exit when (row = null);
            read(row, trial);
            NEXT_FIELD(row, source_kind);
            read(row, old_period);
            read(row, new_period);
            read(row, measured);
            read(row, anchor_at);
            read(row, end_at);
            read(row, target_clock);
            read(row, write_at);
            read(row, alt_100);
            read(row, alt_150);
            assert ((trial > last_trial) and (anchor_at > now) and (end_at > anchor_at) and
                    ((source_kind = 'T') or (source_kind = 'E')))
                report "Invalid period measurement for trial " & integer'image(trial) severity failure;
            last_trial := trial;
            checked_trials := (checked_trials + 1);
            before_errors := errors;
            wait for (anchor_at - now);
            if NOMINAL then
                wait for 1 fs;
                REQUIRE_MATCH((BDIR'last_event = 1 fs), "missing bus edge at nominal anchor");
                target_clock := (target_clock + CLOCK_COUNT);
            end if;

            a_count := 0;
            c_count := 0;
            steps := 0;
            span := 0;
            previous_a := x"0";
            previous_c := x"0";
            write_seen := false;
            while (now < end_at) loop
                wait on LEVEL_A, LEVEL_C, BDIR for (end_at - now);
                event_at := now;
                exit when (event_at = end_at);
                level_event := (LEVEL_A'event or LEVEL_C'event);
                bus_event := BDIR'event;
                if NOMINAL then
                    wait for 1 fs;
                    if (bus_event and (event_at = write_at)) then
                        write_seen := ((BDIR = '1') and (BC1 = '0') and
                                       (BUS_DATA = std_logic_vector(to_unsigned(new_period, 8))));
                    end if;
                end if;
                if (level_event and (event_at > anchor_at)) then
                    assert ((not is_x(LEVEL_A)) and (not is_x(LEVEL_C)))
                        report "Indeterminate capture output" severity failure;
                    if (source_kind = 'T') then
                        REQUIRE_MATCH((((LEVEL_A = 0) or (LEVEL_A = 15)) and
                                       ((LEVEL_C = 0) or (LEVEL_C = 15))), "invalid tone amplitude");
                        if (LEVEL_A > previous_a) then
                            APPEND_EDGE(a_rises, a_count, event_at, CLOCK_COUNT);
                        end if;
                        if (LEVEL_C > previous_c) then
                            APPEND_EDGE(c_rises, c_count, event_at, CLOCK_COUNT);
                        end if;
                        previous_a := LEVEL_A;
                        previous_c := LEVEL_C;
                    else
                        steps := (steps + 1);
                        REQUIRE_MATCH(((LEVEL_A = (steps mod 16)) and (LEVEL_C = 0)), "wrong envelope step");
                        case steps is
                            when 1 => REQUIRE_MATCH((CLOCK_COUNT + 8701 = target_clock + 517), "wrong first R15 step");
                            when 2 to 16 =>
                                REQUIRE_MATCH((CLOCK_COUNT = previous_clock + 512), "wrong pre-WRITE envelope interval");
                                if (steps = 16) then
                                    REQUIRE_MATCH((CLOCK_COUNT + 8701 = target_clock + 8197), "wrong envelope wrap");
                                end if;
                            when 17 => span := (CLOCK_COUNT - previous_clock);
                            when others =>
                                REQUIRE_MATCH((CLOCK_COUNT = previous_clock + (16 * new_period)), "wrong following envelope interval");
                        end case;
                        previous_clock := CLOCK_COUNT;
                    end if;
                end if;
            end loop;
            if NOMINAL then
                REQUIRE_MATCH(write_seen, "missing or incorrect live WRITE");
            end if;
            if (source_kind = 'T') then
                a_target := 1;
                while ((a_target <= a_count) and (a_rises(a_target).ordinal < target_clock)) loop
                    a_target := (a_target + 1);
                end loop;
                c_target := 1;
                while ((c_target <= c_count) and (c_rises(c_target).ordinal < target_clock)) loop
                    c_target := (c_target + 1);
                end loop;
                if ((a_target < 2) or (a_target >= a_count) or (c_target >= c_count) or (c_target /= a_target)) then
                    REQUIRE_MATCH(false, "missing reference or following full tone cycle");
                else
                    REQUIRE_MATCH((c_rises(c_target).ordinal = target_clock), "C missed target CLOCK");
                    for index in 1 to (a_target - 1) loop
                        REQUIRE_MATCH((a_rises(index) = c_rises(index)), "A/C phase before the live WRITE");
                    end loop;
                    for index in (a_target + 1) to a_count loop
                        REQUIRE_MATCH((a_rises(index).ordinal - a_rises(index - 1).ordinal = 16 * new_period),
                                      "wrong following A interval");
                    end loop;
                    for index in 2 to c_count loop
                        REQUIRE_MATCH((c_rises(index).ordinal - c_rises(index - 1).ordinal = 16 * old_period),
                                      "wrong reference C interval");
                    end loop;
                    span := (a_rises(a_target).ordinal - a_rises(a_target - 1).ordinal);
                end if;
            else
                REQUIRE_MATCH((steps >= 19), "incomplete envelope ramp");
            end if;

            accepted := 0;
            if ((not STRICT) and (FIRST_RISE = EXPECTED_PHASE)) then
                case SYS_CLK_HZ is
                    when 100_000_000 => accepted := alt_100;
                    when 150_000_000 => accepted := alt_150;
                    when others => null;
                end case;
            end if;
            if (span /= measured) then
                if ((accepted /= 0) and (span = accepted)) then
                    if (errors = before_errors) then
                        report "KNOWN AY " & RUN_NAME & " trial " & integer'image(trial) & " original " &
                               integer'image(measured) & ", replay " & integer'image(span) & " AY clocks";
                    end if;
                else
                    REQUIRE_MATCH(false, "original " & integer'image(measured) & ", replay " & integer'image(span) & " AY clocks");
                end if;
            elsif (errors = before_errors) then
                matches := (matches + 1);
            end if;
        end loop;
        assert (checked_trials = TRIAL_COUNT) report CAPTURE_NAME & " incomplete measurement table" severity failure;
        report "MATCHES " & CAPTURE_NAME & " " & integer'image(matches) & " " & integer'image(checked_trials);
        assert (errors = 0) report RUN_NAME & " failed capture comparison" severity failure;
        CHECKED <= true;
        wait;
    end process;
end architecture;
