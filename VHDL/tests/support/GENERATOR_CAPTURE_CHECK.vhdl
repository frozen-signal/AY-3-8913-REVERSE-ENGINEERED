--------------------------------------------------------------------------------
-- File: GENERATOR_CAPTURE_CHECK.vhdl
-- Description: Check observable reset, WRITE markers, encoded READ bytes and
--              audio from the original generator programs, including
--              transitions between markers.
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

entity GENERATOR_CAPTURE_CHECK is
    generic (
        MODE, SYS_CLK_HZ : positive;
        TICK : time;
        RELEASE_OFFSET_PS : integer;
        READ_XOR : natural
    );
    port (
        PROGRAM_CLK, SYS_CLK, RESET_N, MARKER, AY_CLOCK : in std_logic;
        LEVEL_A : in unsigned(3 downto 0);
        CHECK_CAPTURE : in boolean;
        CHECKED : out boolean
    );
end entity;

architecture TESTBENCH of GENERATOR_CAPTURE_CHECK is
    constant AY_PERIOD : time := (8 * TICK);
    constant COUNT_TIME : time := (8 * AY_PERIOD);
    -- Round two fabric periods up to nanoseconds, including a sub-fs remainder.
    constant EDGE_MARGIN : time := ((1 + (1_999_999_999 / SYS_CLK_HZ)) * 1 ns);
    constant PREFIX_CONTROL : boolean := ((MODE = 40) and (RELEASE_OFFSET_PS = 0) and (READ_XOR = 0));
    constant FULL_CONTROL : boolean := ((MODE = 18) or (MODE = 44));
    signal REF_RESET_N, REF_MARKER, REF_CLOCK : std_logic;
    signal REF_A : unsigned(3 downto 0);

    procedure APPEND(variable values : inout time_vector; variable count : inout natural; stamp : time) is
    begin
        count := (count + 1);
        assert (count <= values'high) report "Extra generator transitions" severity failure;
        values(count) := stamp;
    end procedure;

    function GCD(left, right : natural) return natural is
        variable divisor : natural := right;
        variable result : natural := left;
        variable remainder : natural;
    begin
        while (divisor /= 0) loop
            remainder := (result mod divisor);
            result := divisor;
            divisor := remainder;
        end loop;
        return result;
    end function;

    function MICROSECONDS(duration : time) return real is
    begin
        return ((real(duration / 1 ns) * 1.0e-3) + (real((duration rem 1 ns) / 1 fs) * 1.0e-9));
    end function;
begin
    CONTROL_RUN : if (FULL_CONTROL or PREFIX_CONTROL) generate
        constant CONTROL_MODE : positive := (17 + boolean'pos(PREFIX_CONTROL));
    begin
        U_CONTROL : entity work.NOISE_CONTROL_CAPTURE
            generic map (CONTROL_MODE, SYS_CLK_HZ)
            port map (PROGRAM_CLK, SYS_CLK, REF_RESET_N, REF_MARKER, REF_CLOCK, REF_A);
    end generate;

    process
        variable resets, ref_resets : time_vector(1 to 32);
        variable phases, ref_phases : std_logic_vector(resets'range);
        variable pulses, ref_pulses : time_vector(1 to 512);
        variable audio, ref_audio : time_vector(1 to 32768);
        variable marks : time_vector(1 to 81);
        variable reset_edges, pulse_edges, audio_edges, write_count, control_reset_count, control_pulse_count, control_audio_count : natural := 0;
        variable prior_reset, prior_marker, prior_ref_reset, prior_ref_marker : std_logic := '0';
        variable prior_a, prior_ref_a : unsigned(3 downto 0) := x"0";

        procedure OBSERVE(reset_pin, marker_pin, clock_pin : std_logic; level : unsigned(3 downto 0);
                          variable old_reset, old_marker : inout std_logic; variable old_a : inout unsigned;
                          variable reset_times, pulse_times, audio_times : inout time_vector;
                          variable reset_phases : inout std_logic_vector;
                          variable reset_count, pulse_count, audio_count : inout natural) is
        begin
            assert (((level = 0) or (level = 15)) and (not is_x(reset_pin)) and (not is_x(marker_pin)))
                report "Invalid generator pins" severity failure;
            if (reset_pin /= old_reset) then
                APPEND(reset_times, reset_count, now);
                reset_phases(reset_count) := clock_pin;
            end if;
            if (marker_pin /= old_marker) then APPEND(pulse_times, pulse_count, now); end if;
            if (level /= old_a) then APPEND(audio_times, audio_count, now); end if;
            old_reset := reset_pin;
            old_marker := marker_pin;
            old_a := level;
        end procedure;

        -- Audio starts low. Odd-numbered transitions rise and even ones fall.
        procedure AUDIO_WINDOW(left_at, right_at : time; variable first, last : out natural) is
        begin
            first := 1;
            while ((first <= audio_edges) and (audio(first) < left_at)) loop first := (first + 1); end loop;
            last := (first - 1);
            while ((last < audio_edges) and (audio(last + 1) < right_at)) loop last := (last + 1); end loop;
        end procedure;

        procedure TICKS(actual : time; expected : integer) is
        begin
            assert (abs(actual - (expected * TICK)) < 1 ns)
                report "E" & integer'image(MODE) & " expected " & integer'image(expected) &
                       " host ticks, observed " & time'image(actual) severity failure;
        end procedure;

        function REPORT_MARK(mark : positive) return boolean is
        begin
            case MODE is
                when 18 => return ((mark = 10) or (mark = 12));
                when 44 => return ((mark >= 10) and (mark <= 12));
                when 40 => return (((mark >= 10) and (mark <= 50) and ((mark mod 5) = 0)) or (mark = 51));
                when others => return false;
            end case;
        end function;

        procedure CHECK_MARKERS is
            constant REPORT_SLOT : time := (128 * TICK);
            variable pulse_index, byte_value : natural := 0;
            variable bits : std_logic_vector(10 downto 0);
            variable previous, current : std_logic;
            procedure EDGE_AT(expected : time) is
            begin
                pulse_index := (pulse_index + 1);
                assert ((pulse_index <= pulse_edges) and (abs(pulses(pulse_index) - expected) <= 15 ns))
                    report "E" & integer'image(MODE) & " missing or displaced marker edge at " & time'image(expected) severity failure;
            end procedure;
        begin
            assert ((pulse_edges mod 2) = 0) report "Incomplete marker pulse" severity failure;
            for index in 1 to (pulse_edges / 2) loop
                if (abs(pulses(2 * index) - pulses((2 * index) - 1) - (64 * TICK)) < 1 ns) then
                    APPEND(marks, write_count, pulses((2 * index) - 1));
                end if;
            end loop;
            for mark in 1 to write_count loop
                EDGE_AT(marks(mark));
                EDGE_AT(marks(mark) + (64 * TICK));
                if REPORT_MARK(mark) then
                    byte_value := 1;
                    if (((MODE = 44) and (mark = 11)) or ((MODE = 40) and (mark = 50))) then byte_value := 0; end if;
                    bits := ("10" & std_logic_vector(to_unsigned(byte_value, 8)) & '1');
                    if ((MODE = 40) or ((MODE = 44) and (mark = 10))) then
                        bits(8 downto 1) := (bits(8 downto 1) xor std_logic_vector(to_unsigned(READ_XOR, 8)));
                    end if;
                    previous := '0';
                    for slot in 0 to 11 loop
                        current := '0';
                        if (slot < 11) then current := bits(slot); end if;
                        if (current /= previous) then
                            EDGE_AT(marks(mark) + (143234 * TICK) + (slot * REPORT_SLOT));
                        end if;
                        previous := current;
                    end loop;
                end if;
            end loop;
            assert (pulse_index = pulse_edges) report "Extra marker report pulses" severity failure;
        end procedure;

        procedure COMPARE_CONTROL is
            variable cutoff : time := time'high;
            procedure SAME_PREFIX(constant observed, control : time_vector; observed_count, control_count : natural) is
                variable index : positive := 1;
            begin
                while ((index <= observed_count) and (observed(index) <= cutoff)) loop
                    assert ((index <= control_count) and (observed(index) = control(index)))
                        report "Noise READ changed control transition " & integer'image(index) severity failure;
                    index := (index + 1);
                end loop;
                assert ((index > control_count) or (control(index) > cutoff)) report "Missing control transition" severity failure;
            end procedure;
        begin
            if PREFIX_CONTROL then cutoff := (marks(10) + (143234 * TICK) + 1 ms); end if;
            SAME_PREFIX(audio, ref_audio, audio_edges, control_audio_count);
            SAME_PREFIX(resets, ref_resets, reset_edges, control_reset_count);
            for index in 1 to reset_edges loop
                exit when (resets(index) > cutoff);
                assert (phases(index) = ref_phases(index)) report "Control reset phase differs" severity failure;
            end loop;
            if FULL_CONTROL then
                assert ((control_pulse_count = (2 * write_count)) and (audio_edges > 2000)) report "Incomplete case 17 control" severity failure;
                for mark in 1 to write_count loop
                    assert ((ref_pulses((2 * mark) - 1) = marks(mark)) and (ref_pulses(2 * mark) = (marks(mark) + (64 * TICK))))
                        report "case 17 control WRITE times differ" severity failure;
                end loop;
            else
                SAME_PREFIX(pulses, ref_pulses, pulse_edges, control_pulse_count);
            end if;
        end procedure;

        -- Generate the independent cleared-seed output recurrence at eight-AY-clock samples.
        -- A period of zero compares only after the five-bit counter wraps.
        procedure NOISE_SEQUENCE(start_at, end_at, phase : time; initial_period : natural; live_writes : boolean) is
            variable sample_at : time := (start_at + COUNT_TIME + phase);
            variable history : bit_vector(0 to 16) := (others => '0');
            variable previous_bit : bit := '0';
            variable count : natural := 1;
            variable period : natural := initial_period;
            variable matches, next_mark, first, last, edge_index : natural;
        begin
            matches := 0;
            next_mark := 11;
            AUDIO_WINDOW(start_at + 1 fs, end_at, first, last);
            edge_index := first;
            while (sample_at < end_at) loop
                if (live_writes and (next_mark <= 12) and (marks(next_mark) < sample_at)) then
                    assert (((sample_at - COUNT_TIME + AY_PERIOD + EDGE_MARGIN) < (marks(next_mark) - (32 * TICK))) and
                            (marks(next_mark) < (sample_at - EDGE_MARGIN)))
                        report "Ambiguous counter sample at R6 WRITE" severity failure;
                    period := (next_mark - 11);
                    next_mark := (next_mark + 1);
                end if;
                if (count = period) then
                    count := 0;
                    matches := (matches + 1);
                    if ((matches mod 2) = 0) then
                        history := (history(1 to 16) & (not (history(0) xor history(3))));
                        if (history(0) /= previous_bit) then
                            assert ((edge_index <= last) and (abs(audio(edge_index) - sample_at) <= EDGE_MARGIN) and
                                    (((edge_index mod 2) = 1) = (history(0) = '1')))
                                report "E" & integer'image(MODE) & " noise sequence differs at " & time'image(sample_at) severity failure;
                            edge_index := (edge_index + 1);
                            previous_bit := history(0);
                        end if;
                    end if;
                end if;
                count := ((count + 1) mod 32);
                sample_at := (sample_at + COUNT_TIME);
            end loop;
            assert ((edge_index = (last + 1)) and ((not live_writes) or (next_mark = 13)))
                report "Extra noise transition or missing live WRITE" severity failure;
        end procedure;

        procedure CHECK_ZERO_NOISE is
            constant GAPS : integer_vector(1 to 17) := (256,256,256,256,319280,256,256,256,256,286496,707584,319280,256,256,256,256,707584);
            constant START_MARKS : integer_vector(1 to 3) := (1, 6, 13);
            variable first, last : natural;
            variable phase : time;
        begin
            assert ((reset_edges = 6) and (write_count = 17) and (audio_edges > 0) and (phases(1) = phases(3)) and (phases(1) = phases(5)))
                report "Incorrect noise reset or marker sequence" severity failure;
            for mark in 1 to 16 loop TICKS(marks(mark + 1) - marks(mark), GAPS(mark)); end loop;
            TICKS(resets(6) - marks(17), GAPS(17));
            for trial in 1 to 3 loop
                if (trial > 1) then TICKS(resets((2 * trial) - 1) - resets((2 * trial) - 2), 32768); end if;
                TICKS(marks(START_MARKS(trial)) - resets((2 * trial) - 1), 73);
                AUDIO_WINDOW(resets((2 * trial) - 1) + 1 fs, resets(2 * trial), first, last);
                assert ((first <= last) and ((first mod 2) = 1) and (audio(first) > marks(START_MARKS(trial) + 4)))
                    report "First visible noise high must follow R10" severity failure;
                if (trial = 1) then
                    phase := (audio(first) - resets(1) - (68 * COUNT_TIME));
                    assert (abs(phase) < AY_PERIOD) report "Period-two noise startup phase" severity failure;
                end if;
                NOISE_SEQUENCE(resets((2 * trial) - 1), resets(2 * trial), phase, (3 - trial), (trial = 2));
            end loop;
            for edge in 1 to audio_edges loop
                if ((edge mod 2) = 1) then
                    assert (((resets(1) <= audio(edge)) and (audio(edge) < resets(2))) or
                            ((resets(3) <= audio(edge)) and (audio(edge) < resets(4))) or
                            ((resets(5) <= audio(edge)) and (audio(edge) < resets(6))))
                        report "Channel A went high in reset" severity failure;
                end if;
            end loop;
        end procedure;

        procedure CHECK_NOISE_STARTUP is
            constant OLD_HALF : time := (31 * COUNT_TIME);
            variable new_half, first_high, rewrite_at, end_at, predicted, last_match : time;
            variable start_mark, first, last, edge_index, half, old_halves, prefix, first_prefix : natural;
            variable history : bit_vector(0 to 16);
            variable value : bit;
        begin
            assert ((reset_edges = 4) and (write_count = 12) and (phases(1) = phases(3))) report "case 14 reset or marker count" severity failure;
            TICKS(resets(3) - resets(2), 256);
            for trial in 1 to 2 loop
                start_mark := (1 + (6 * (trial - 1)));
                end_at := resets(2 * trial);
                TICKS(marks(start_mark) - resets((2 * trial) - 1), 73);
                for index in start_mark to (start_mark + 3) loop TICKS(marks(index + 1) - marks(index), 256); end loop;
                rewrite_at := marks(start_mark + 5);
                TICKS(rewrite_at - marks(start_mark + 4), 400000);
                AUDIO_WINDOW(resets((2 * trial) - 1) + 1 fs, end_at, first, last);
                assert ((first <= last) and ((first mod 2) = 1)) severity failure;
                first_high := audio(first);
                assert ((first_high > marks(start_mark + 4)) and
                        (abs(first_high - resets((2 * trial) - 1) - (34 * OLD_HALF)) <= AY_PERIOD))
                    report "case 14 cleared-seed first high" severity failure;
                new_half := OLD_HALF;
                if (trial = 2) then new_half := (24 * COUNT_TIME); end if;
                old_halves := ((rewrite_at - first_high) / OLD_HALF);
                last_match := (first_high + (old_halves * OLD_HALF));
                assert ((last_match < (rewrite_at - (32 * TICK))) and (rewrite_at < (last_match + new_half - COUNT_TIME)))
                    report "Ambiguous case 14 comparator ordering" severity failure;
                edge_index := first;
                history := (others => '0');
                half := 0;
                prefix := 0;
                loop
                    predicted := (first_high + (half * OLD_HALF));
                    if (half > old_halves) then predicted := (last_match + ((half - old_halves) * new_half)); end if;
                    exit when (predicted >= end_at);
                    value := (not (history(0) xor history(3)));
                    if (value /= history(16)) then
                        assert ((edge_index <= last) and (abs(audio(edge_index) - predicted) <= EDGE_MARGIN) and
                                (((edge_index mod 2) = 1) = (value = '1')))
                            report "case 14 noise sequence differs at " & time'image(predicted) severity failure;
                        if (audio(edge_index) < rewrite_at) then
                            prefix := (prefix + 1);
                            if (trial = 2) then
                                assert (abs(audio(edge_index) - resets(3) - (audio(prefix) - resets(1))) <= EDGE_MARGIN)
                                    report "case 14 paired pre-WRITE edges differ" severity failure;
                            end if;
                        end if;
                        edge_index := (edge_index + 1);
                    end if;
                    history := (history(1 to 16) & value);
                    half := (half + 2);
                end loop;
                assert (edge_index = (last + 1)) report "case 14 extra noise edges" severity failure;
                if (trial = 1) then first_prefix := prefix; else assert (prefix = first_prefix) severity failure; end if;
            end loop;
        end procedure;

procedure CHECK_ZERO_TONE is
            constant GAPS : integer_vector(1 to 13) := (256,256,256,319120,256,256,256,286336,715904,319120,256,256,256);
            constant STARTS : integer_vector(1 to 3) := (1, 5, 11);
            constant WINDOWS : integer_vector(1 to 5) := (4, 8, 9, 10, 14);
            variable ends : time_vector(1 to 5);
            variable first, last : integer_vector(1 to 5);
            variable half_period, grace, start_at, fall_after, rise_after : time;
        begin
            assert ((reset_edges = 6) and (write_count = 14) and (phases(1) = phases(3)) and (phases(1) = phases(5)))
                report "case 16 reset or WRITE markers" severity failure;
            for mark in GAPS'range loop TICKS(marks(mark + 1) - marks(mark), GAPS(mark)); end loop;
            for trial in STARTS'range loop
                TICKS(marks(STARTS(trial)) - resets((2 * trial) - 1), 73);
                if (trial > 1) then TICKS(resets((2 * trial) - 1) - resets((2 * trial) - 2), 32768); end if;
                AUDIO_WINDOW(resets((2 * trial) - 1) + 1 fs, marks(STARTS(trial) + 3) - (32 * TICK), first(1), last(1));
                assert (last(1) < first(1)) report "case 16 audible before R10" severity failure;
            end loop;
            TICKS(resets(6) - marks(14), 715904);
            ends := (resets(2), marks(9), marks(10), resets(4), resets(6));
            for window in WINDOWS'range loop
                start_at := marks(WINDOWS(window));
                AUDIO_WINDOW(start_at, ends(window), first(window), last(window));
                assert (last(window) > first(window)) report "case 16 missing tone edges" severity failure;
                half_period := COUNT_TIME;
                grace := 0 ns;
                case WINDOWS(window) is
                    when 4 => half_period := (2 * COUNT_TIME);
                    when 8 => grace := (32 * TICK);
                    when 9 | 14 =>
                        half_period := (4096 * COUNT_TIME);
                        if (WINDOWS(window) = 9) then fall_after := 18302 us; rise_after := 36613 us;
                        else fall_after := 18250 us; rise_after := 36559 us; end if;
                        assert ((last(window) = (first(window) + 1)) and ((first(window) mod 2) = 0) and
                                (abs(audio(first(window)) - start_at - fall_after) <= 2 us) and
                                (abs(audio(last(window)) - start_at - rise_after) <= 2 us))
                            report "case 16 zero-period edges outside the 2 us capture window" severity failure;
                    when others => null;
                end case;
                for edge in (first(window) + 1) to last(window) loop
                    assert (abs(audio(edge) - audio(edge - 1) - half_period) <= EDGE_MARGIN)
                        report "case 16 wrong half-cycle at " & time'image(audio(edge)) severity failure;
                end loop;
                if ((window = 1) or (window = 2) or (window = 4)) then
                    assert ((ends(window) - audio(last(window))) <= (half_period + grace + EDGE_MARGIN)) severity failure;
                    if (window /= 4) then assert ((audio(first(window)) - start_at) <= (half_period + EDGE_MARGIN)) severity failure; end if;
                end if;
            end loop;
            assert (((last(2) mod 2) = 1) and ((first(4) mod 2) = 0) and
                    (abs(audio(first(3)) - audio(last(2)) - (4096 * COUNT_TIME)) <= EDGE_MARGIN) and
                    (abs(audio(first(4)) - audio(last(3)) - (4097 * COUNT_TIME)) <= EDGE_MARGIN) and
                    (abs(audio(first(5)) - resets(5) - (4096 * COUNT_TIME)) <= AY_PERIOD))
                report "case 16 wrong spanning half-cycle across zero-period WRITE" severity failure;
        end procedure;

        procedure CHECK_RESET_HISTORY is
            constant PRIOR : integer_vector(1 to 8) := (2,1,1,2,2,1,1,2);
            constant PHASES_AT_TARGET : integer_vector(1 to 8) := (0,1,0,1,1,0,1,0);
            variable window, period, phase, mark, first, last, ordinal, wanted, dwell : natural;
            variable release_at, end_at, sample_phase : time;
        begin
            assert ((reset_edges = 32) and (write_count = 81)) report "case 41 reset or marker count" severity failure;
            for index in 1 to 15 loop TICKS(resets((2 * index) + 1) - resets(2 * index), 32768); end loop;
            TICKS(resets(32) - marks(81), 256);
            for trial in PRIOR'range loop
                for role in 0 to 1 loop
                    window := ((2 * (trial - 1)) + role);
                    period := PRIOR(trial);
                    phase := 0;
                    dwell := (13312 + PHASES_AT_TARGET(trial));
                    if (role = 1) then period := 1; phase := PHASES_AT_TARGET(trial); dwell := (7168 - phase); end if;
                    release_at := resets((2 * window) + 1);
                    end_at := resets((2 * window) + 2);
                    mark := ((5 * window) + 1);
                    assert ((((release_at - resets(1)) / TICK) mod 8) = phase) report "case 41 reset phase" severity failure;
                    TICKS(marks(mark) - release_at, 73);
                    for index in mark to (mark + 3) loop TICKS(marks(index + 1) - marks(index), 256); end loop;
                    mark := (mark + 4);
                    if (window = 15) then
                        TICKS(marks(81) - marks(mark), dwell);
                        end_at := (marks(81) - (32 * TICK));
                    else
                        TICKS(end_at - marks(mark), dwell - 57);
                    end if;
                    AUDIO_WINDOW(release_at + 1 fs, end_at, first, last);
                    assert ((first <= last) and ((first mod 2) = 1) and (audio(first) > marks(mark))) severity failure;
                    if (role = 0) then
                        assert (((last mod 2) = 1) and ((end_at - audio(last)) >= 46 us))
                            report "case 41 wrong preceding output history" severity failure;
                    end if;
                    sample_phase := (audio(first) - release_at - (34 * period * COUNT_TIME));
                    NOISE_SEQUENCE(release_at, end_at, sample_phase, period, false);
                    if (role = 1) then
                        ordinal := (1 + ((audio(first) - release_at - ((4 - phase) * TICK)) / AY_PERIOD));
                        wanted := (272 + phase);
                        if (RELEASE_OFFSET_PS < 0) then wanted := 272;
                        elsif (RELEASE_OFFSET_PS > 0) then wanted := 273; end if;
                        assert (ordinal = wanted) report "case 41 trial " & integer'image(trial) & " first high on AY CLOCK " &
                                                        integer'image(ordinal) & ", expected " & integer'image(wanted) severity failure;
                    end if;
                end loop;
            end loop;
        end procedure;

        procedure CHECK_START_PHASES is
            constant AFTER_READ : natural := (143248 + 65537);
            variable gap, mark, first, last, bits, common : natural;
            variable end_at, read_at, bit_time, interval : time;
        begin
            assert ((reset_edges = 20) and (write_count = 52)) report "case 40 reset or marker count" severity failure;
            for index in 1 to 51 loop
                gap := 256;
                if (index = 5) then gap := 319280;
                elsif (index >= 50) then gap := AFTER_READ;
                elsif ((index >= 10) and ((index mod 5) = 0)) then gap := (AFTER_READ + 32768 + 16); end if;
                TICKS(marks(index + 1) - marks(index), gap);
            end loop;
            for index in 1 to 9 loop TICKS(resets((2 * index) + 1) - resets(2 * index), 32768); end loop;
            TICKS(resets(20) - marks(52), 256);
            for index in 0 to 7 loop
                assert (((((resets(3 + (2 * index)) - resets(3)) / TICK) mod 8) = index) and
                        ((((marks(6 + (5 * index)) - marks(6)) / TICK) mod 8) = index) and
                        ((marks(6 + (5 * index)) - resets(3 + (2 * index))) = (marks(6) - resets(3))))
                    report "case 40 wrong reset or R6 phase" severity failure;
            end loop;
            for trial in 1 to 10 loop
                mark := (5 + (5 * trial));
                bit_time := (2 * COUNT_TIME);
                if (trial <= 8) then end_at := resets((2 * trial) + 2);
                elsif (trial = 9) then bit_time := (32 * bit_time); end_at := marks(51);
                else mark := 51; end_at := marks(52); end if;
                read_at := (marks(mark) + (143234 * TICK));
                AUDIO_WINDOW(marks(mark) + 1 ms + 1 fs, end_at - 100 ns, first, last);
                assert ((last > first) and (audio(first) < (read_at - 100 us)) and (audio(last) > (read_at + 100 us)))
                    report "case 40 missing output before or after READ" severity failure;
                common := 0;
                for edge in (first + 1) to last loop
                    interval := (audio(edge) - audio(edge - 1));
                    bits := ((interval + (bit_time / 2)) / bit_time);
                    assert ((bits > 0) and (abs(interval - (bits * bit_time)) <= EDGE_MARGIN))
                        report "case 40 wrong noise cadence near " & time'image(audio(edge)) severity failure;
                    common := GCD(common, bits);
                end loop;
                assert (common = 1) report "case 40 waveform does not resolve fundamental bit period" severity failure;
            end loop;
        end procedure;

        procedure CHECK_NOISE_RATE_AROUND_READ is
            -- Noise cadence around each R6 READ.
            -- Each pair is the fitted bit period on either side of the marked R6 READ.
            constant PIN_TICK_US : real := 0.06984239570842192;
            constant PIN_ERROR_US : real := 1.0559999701342804;
            constant BIT_US : real_vector(1 to 6) := (8.939831582970271, 8.939861214886367,
                286.0730061830223, 286.07367674065233, 8.939894657872932, 8.939909570125339);
            constant SPAN_BITS : integer_vector(1 to 6) := (1056,995,27,131,1037,940);
            variable mark, first, last, cells, common, factor, bit_index, count : natural;
            variable left_at, right_at, read_at, previous, origin, gap : time;
            variable sum_bits, sum_us, sum_bits_us, sum_bits_squared, bit_position, elapsed_us, slope, drift : real;
        begin
            TICKS(marks(13) - resets(4), 32768 + 73);
            for window in BIT_US'range loop
                mark := (10 + ((window - 1) / 2));
                factor := 1;
                if (mark = 11) then factor := 32; end if;
                read_at := (marks(mark) + (143234 * TICK));
                if ((window mod 2) = 1) then
                    left_at := (marks(mark) + 150 us);
                    right_at := (read_at - 150 us);
                else
                    left_at := (read_at + 150 us);
                    right_at := (marks(mark + 1) - 15 us);
                    if (mark = 12) then right_at := (resets(4) - 15 us); end if;
                end if;
                AUDIO_WINDOW(left_at + 1 fs, right_at, first, last);
                if ((first mod 2) = 0) then first := (first + 1); end if;
                origin := audio(first);
                previous := origin;
                count := 0; common := 0; bit_index := 0;
                sum_bits := 0.0; sum_us := 0.0; sum_bits_us := 0.0; sum_bits_squared := 0.0;
                for edge in first to last loop
                    if ((edge mod 2) = 0) then next; end if;
                    if (edge > first) then
                        gap := (audio(edge) - previous);
                        cells := ((gap + (64 * TICK)) / (128 * TICK));
                        assert ((cells > 0) and (abs(gap - (cells * 128 * TICK)) <= EDGE_MARGIN))
                            report "case 44 non-integral noise bit interval" severity failure;
                        common := GCD(common, cells);
                        bit_index := (bit_index + (cells / factor));
                    end if;
                    bit_position := real(bit_index);
                    elapsed_us := MICROSECONDS(audio(edge) - origin);
                    count := (count + 1);
                    sum_bits := (sum_bits + bit_position); sum_us := (sum_us + elapsed_us);
                    sum_bits_us := (sum_bits_us + (bit_position * elapsed_us)); sum_bits_squared := (sum_bits_squared + (bit_position * bit_position));
                    previous := audio(edge);
                end loop;
                assert ((count >= 4) and (common = factor)) report "case 44 wrong fundamental noise period" severity failure;
                slope := (((real(count) * sum_bits_us) - (sum_bits * sum_us)) / ((real(count) * sum_bits_squared) - (sum_bits * sum_bits)));
                drift := (abs(BIT_US(window) - (slope * PIN_TICK_US / MICROSECONDS(TICK))) * real(SPAN_BITS(window)));
                assert (drift <= (PIN_ERROR_US + MICROSECONDS(EDGE_MARGIN))) report "case 44 read-release reference window " & integer'image(window) &
                       " drift " & real'image(drift) & " us" severity failure;
            end loop;
        end procedure;
    begin
        loop
            wait on RESET_N, MARKER, LEVEL_A, REF_RESET_N, REF_MARKER, REF_A, CHECK_CAPTURE;
            exit when CHECK_CAPTURE;
            if (now > 0 ns) then
                OBSERVE(RESET_N, MARKER, AY_CLOCK, LEVEL_A, prior_reset, prior_marker, prior_a,
                        resets, pulses, audio, phases, reset_edges, pulse_edges, audio_edges);
                if (FULL_CONTROL or PREFIX_CONTROL) then
                    OBSERVE(REF_RESET_N, REF_MARKER, REF_CLOCK, REF_A, prior_ref_reset, prior_ref_marker, prior_ref_a,
                            ref_resets, ref_pulses, ref_audio, ref_phases, control_reset_count, control_pulse_count, control_audio_count);
                end if;
            end if;
        end loop;
        CHECK_MARKERS;
        case MODE is
            when 14 => CHECK_NOISE_STARTUP;
            when 16 => CHECK_ZERO_TONE;
            when 17 | 18 | 44 => CHECK_ZERO_NOISE;
            when 40 => CHECK_START_PHASES;
            when 41 => CHECK_RESET_HISTORY;
            when others => assert false report "Unsupported generator check" severity failure;
        end case;
        if (FULL_CONTROL or PREFIX_CONTROL) then COMPARE_CONTROL; end if;
        if ((MODE = 44) and (READ_XOR = 0)) then CHECK_NOISE_RATE_AROUND_READ; end if;
        report "E" & integer'image(MODE) & " checked " & integer'image(audio_edges) & " audio transitions, " &
               integer'image(write_count) & " WRITE markers and " & integer'image(reset_edges) & " reset edges";
        CHECKED <= true;
        wait;
    end process;
end architecture;
