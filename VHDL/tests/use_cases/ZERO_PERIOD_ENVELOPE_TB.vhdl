--------------------------------------------------------------------------------
-- File: ZERO_PERIOD_ENVELOPE_TB.vhdl
-- Description: Check envelope timing when the period changes to zero, starts at
--              zero and returns to one.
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
use work.ENVELOPE_STEP_TIMES.all;

entity ZERO_PERIOD_ENVELOPE_TB is
    generic (SYS_CLK_HZ : positive := 100_000_000);
end entity ZERO_PERIOD_ENVELOPE_TB;

architecture TESTBENCH of ZERO_PERIOD_ENVELOPE_TB is
    constant HOST_TICK  : time := 69_842_370 fs;
    constant CORE_PERIOD : time := (1 sec / SYS_CLK_HZ);
    constant FAST_STEP : time := (16 * 8 * HOST_TICK);
    constant ZERO_STEP : time := (65_536 * FAST_STEP);
    type CROSSINGS is array (positive range <>) of time;
    -- zero-period reference, relative to the marker at the start of each slow interval.
    constant LIVE_RISES  : CROSSINGS := (4_101_176 us, 13_475_256 us);
    constant RESET_RISES : CROSSINGS := (585_888 us, 9_959_976 us, 19_334_064 us);
    constant LIVE_FALLS  : CROSSINGS := (3_515_440 us, 12_889_528 us);
    constant RESET_FALLS : CROSSINGS := (9_374_248 us, 18_748_328 us);
    constant PLATEAU_TIME_RESOLUTION : time := 8 us;
    signal MARKER, RESET_N, BDIR, BC1 : std_logic;
    signal HOST_DATA : std_logic_vector(7 downto 0);
    signal LEVEL_A : unsigned(3 downto 0);
    signal LAST_REGISTER, LAST_DATA : std_logic_vector(7 downto 0);
    signal WRITE_EXIT : time;
begin
    U_SYSTEM : entity work.AY_CAPTURE_SYSTEM(TESTBENCH)
        generic map (PROGRAM_ID => 19, HOST_TICK => HOST_TICK, SYS_CLK_HZ => SYS_CLK_HZ)
        port map (MARKER => MARKER, RESET_N => RESET_N, BDIR => BDIR, BC1 => BC1,
                  HOST_DATA => HOST_DATA, LEVEL_A => LEVEL_A);

    process
        variable selected_register : std_logic_vector(7 downto 0);
    begin
        wait until rising_edge(BDIR);
        if (BC1 = '1') then
            selected_register := HOST_DATA;
        else
            LAST_REGISTER <= selected_register;
            LAST_DATA <= HOST_DATA;
            wait until falling_edge(BDIR);
            WRITE_EXIT <= now;
        end if;
    end process;

    process
        procedure check_marked_write(address, data : std_logic_vector(7 downto 0)) is
        begin
            assert ((LAST_REGISTER = address) and (LAST_DATA = data) and ((now - WRITE_EXIT) = HOST_TICK))
                report "case 19 marker did not follow the expected register WRITE" severity failure;
        end procedure;

        procedure check_fast_control(period_value : positive; variable wrap_times : out time_vector) is
            constant STEP_TIME : time := (period_value * FAST_STEP);
            variable previous_step : time;
        begin
            wait until (rising_edge(BDIR) and (BC1 = '1') and (HOST_DATA = x"0D"));
            wait until rising_edge(BDIR);
            assert ((BC1 = '0') and (HOST_DATA = x"0C")) report "Wrong case 19 envelope shape" severity failure;
            wait until falling_edge(BDIR);
            wait for (4 * CORE_PERIOD);
            assert (LEVEL_A = x"0") report "case 19 control did not start at zero" severity failure;
            wait on LEVEL_A for (STEP_TIME + FAST_STEP);
            assert (LEVEL_A = x"1") report "case 19 control did not start stepping" severity failure;
            for step_index in 2 to (16 * wrap_times'length) loop
                previous_step := now;
                wait on LEVEL_A for (STEP_TIME + (2 * CORE_PERIOD));
                assert (LEVEL_A'event and (LEVEL_A = (step_index mod 16)) and
                        (abs ((now - previous_step) - STEP_TIME) <= CORE_PERIOD) and
                        (MARKER = '0') and (RESET_N = '1'))
                    report "Wrong case 19 control level or cadence at step " & integer'image(step_index) severity failure;
                if ((step_index mod 16) = 0) then
                    wrap_times(step_index / 16) := now;
                end if;
            end loop;
        end procedure;

        procedure compare_control_wraps(wrap_times : time_vector; measured_ns : integer_vector) is
        begin
            -- The largest deviation in the control wrap times is 2.36 us.
            for crest in measured_ns'range loop
                assert (abs ((wrap_times(crest) - now) - (measured_ns(crest) * 1 ns)) <= 3 us)
                    report "case 19 control wrap " & integer'image(crest) & " differs from control wraps" severity failure;
            end loop;
        end procedure;

        procedure check_zero_gate(initial_code, step_count : natural; rises, falls : CROSSINGS;
                                  plateau_times_us : integer_vector) is
            variable gate_start, previous_step, elapsed : time;
            variable next_code, steps, rise_count, fall_count, plateau_count : natural := 0;
        begin
            gate_start := now;
            assert ((RESET_N = '1') and (LEVEL_A = initial_code))
                report "case 19 wrong level at the start of a zero-period gate" severity failure;
            next_code := initial_code;
            loop
                -- R15 can end between divider samples. Allow the measured
                -- startup phase on the first edge. Later intervals are exact.
                wait on LEVEL_A, MARKER, RESET_N for (ZERO_STEP + (2 * PLATEAU_TIME_RESOLUTION));
                if ((RESET_N = '0') and (MARKER = '1')) then
                    wait until falling_edge(MARKER) for 1 fs;
                end if;
                exit when (MARKER = '0');
                next_code := ((next_code + 1) mod 16);
                steps := (steps + 1);
                elapsed := (now - gate_start);
                assert (LEVEL_A'event and (RESET_N = '1') and (LEVEL_A = next_code))
                    report "case 19 wrong or missing slow step " & integer'image(steps) severity failure;
                if (steps > 1) then
                    assert (abs ((now - previous_step) - ZERO_STEP) <= CORE_PERIOD)
                        report "case 19 zero-period step did not take 1048576 AY clocks" severity failure;
                end if;
                previous_step := now;
                if (next_code = 1) then
                    rise_count := (rise_count + 1);
                    assert (rise_count <= rises'length) report "Extra case 19 recharge" severity failure;
                    assert (abs (elapsed - rises(rise_count)) <= (2 * PLATEAU_TIME_RESOLUTION))
                        report "case 19 recharge differs from zero-period reference at " & time'image(elapsed) severity failure;
                elsif (next_code = 0) then
                    fall_count := (fall_count + 1);
                    assert (fall_count <= falls'length) report "Extra case 19 wrap" severity failure;
                    assert ((elapsed <= falls(fall_count)) and ((falls(fall_count) - elapsed) <= 180 us))
                        report "case 19 low slot differs from zero-period reference at " & time'image(elapsed) severity failure;
                elsif ((rise_count > 0) and (plateau_count < plateau_times_us'length) and
                       (next_code = PLATEAU_CODES(1 + (plateau_count mod PLATEAU_CODES'length)))) then
                    plateau_count := (plateau_count + 1);
                    assert (abs (elapsed - (plateau_times_us(plateau_count) * 1 us)) <= (3 * PLATEAU_TIME_RESOLUTION))
                        report "case 19 plateau transition differs from zero-period reference at " & time'image(elapsed) severity failure;
                end if;
            end loop;
            assert ((abs ((now - gate_start) - 19_915_352 us) <= PLATEAU_TIME_RESOLUTION) and
                    (steps = step_count) and (rise_count = rises'length) and (fall_count = falls'length) and
                    (plateau_count = plateau_times_us'length))
                report "case 19 incomplete zero-period reference gate, steps or wraps" severity failure;
        end procedure;

        variable period_two_wraps : time_vector(PERIOD_TWO_WRAPS_NS'range);
        variable period_one_wraps : time_vector(PERIOD_ONE_WRAPS_NS'range);
        variable restored_at, previous_step, first_wrap : time;
        variable next_code, steps, wraps : natural := 0;
    begin
        check_fast_control(2, period_two_wraps);
        check_fast_control(1, period_one_wraps);
        wait until rising_edge(MARKER);
        check_marked_write(x"0B", x"00");
        compare_control_wraps(period_two_wraps, PERIOD_TWO_WRAPS_NS);
        compare_control_wraps(period_one_wraps, PERIOD_ONE_WRAPS_NS);
        -- The live write preserves the rising ramp. A fresh R15 start
        -- after reset begins at zero. The lower-code recharges distinguish them.
        check_zero_gate(9, 34, LIVE_RISES, LIVE_FALLS, LIVE_ZERO_PLATEAUS_US);
        restored_at := now;
        check_marked_write(x"0B", x"01");
        next_code := 11;
        assert ((LEVEL_A = next_code) and (RESET_N = '1'))
            report "case 19 lost envelope phase while restoring R13" severity failure;
        while (wraps < RESTORED_WRAPS_NS'length) loop
            if (steps = 0) then
                wait on LEVEL_A for ((RESTORED_WRAPS_NS(1) * 1 ns) + 4 us);
            else
                wait on LEVEL_A for (FAST_STEP + (2 * CORE_PERIOD));
                assert (abs ((now - previous_step) - FAST_STEP) <= CORE_PERIOD)
                    report "case 19 did not sustain the restored period-one cadence" severity failure;
            end if;
            steps := (steps + 1);
            next_code := ((next_code + 1) mod 16);
            assert (LEVEL_A'event and (LEVEL_A = next_code) and (RESET_N = '1') and (MARKER = '0'))
                report "case 19 wrong or missing step after restoring R13" severity failure;
            previous_step := now;
            if (next_code = 0) then
                wraps := (wraps + 1);
                -- The largest deviation in the restored-period wrap times is 2.71 us.
                assert (abs ((now - restored_at) - (RESTORED_WRAPS_NS(wraps) * 1 ns)) <= 4 us)
                    report "case 19 restored wrap " & integer'image(wraps) & " differs from restored-period reference" severity failure;
                if (wraps = 1) then
                    first_wrap := now;
                end if;
            end if;
        end loop;
        report "case 19 first of 242 restored wraps after R13=1 at " &
               time'image(first_wrap - restored_at);
        -- restored-period reference ends during recovery. Keep checking the digital cadence
        -- until reset, then compare the marker separation recorded in zero-period reference.
        loop
            wait on LEVEL_A, RESET_N for (FAST_STEP + (2 * CORE_PERIOD));
            exit when (RESET_N = '0');
            next_code := ((next_code + 1) mod 16);
            assert (LEVEL_A'event and (LEVEL_A = next_code) and
                    (abs ((now - previous_step) - FAST_STEP) <= CORE_PERIOD))
                report "case 19 period one stopped before reset" severity failure;
            previous_step := now;
        end loop;
        wait until rising_edge(MARKER);
        check_marked_write(x"0D", x"0C");
        assert (abs ((now - restored_at) - 1_002_416 us) <= PLATEAU_TIME_RESOLUTION)
            report "case 19 recovery interval differs from zero-period reference" severity failure;
        check_zero_gate(0, 33, RESET_RISES, RESET_FALLS, RESET_ZERO_PLATEAUS_US);
        wait for (2 * CORE_PERIOD);
        assert ((RESET_N = '0') and (LEVEL_A = x"0"))
            report "case 19 final reset did not mute Channel A" severity failure;
        report "PASS case 19 envelope test matched both positive-period controls, 34 live-zero steps, 242 restored wraps " &
               "and 33 reset-started zero steps";
        finish;
        wait;
    end process;

    process
    begin
        wait for 41 sec;
        report "case 19 did not finish the two zero-period reference gates" severity failure;
        wait;
    end process;
end architecture TESTBENCH;
