--------------------------------------------------------------------------------
-- File: AY_BENCH_SEQUENCER.vhdl
-- Description: Generate the clock, reset, bus transactions and trigger markers
--              for the selected AY test program.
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

entity AY_BENCH_SEQUENCER is
    generic (
        PROGRAM_ID : positive range 3 to 52 := 3
    );
    port (
        CLK, RESET_N          : in  std_logic;
        DATA_IN               : in  std_logic_vector(7 downto 0);
        DATA_OUT              : out std_logic_vector(7 downto 0);
        HOST_DRIVE            : out std_logic;
        AY_CLOCK, AY_RESET_N  : out std_logic;
        COMMAND               : out std_logic_vector(1 downto 0);
        TRANSFER_DIRECTION, TRANSFER_ENABLE_N     : out std_logic;
        TRIGGER               : out std_logic;
        AY_CS_N               : out std_logic
    );
end entity AY_BENCH_SEQUENCER;

architecture TESTBENCH of AY_BENCH_SEQUENCER is
    constant R0_READBACK   : natural := 3;
    constant TONE_A        : natural := 4;
    constant LEVEL_SWEEP_A : natural := 9;
    constant ENVELOPE_RESTART_A : natural := 10;
    constant BUS_SURVEY : natural := 11;
    constant ENVELOPE_MIDRAMP_A : natural := 12;
    constant ENVELOPE_SHAPES_A : natural := 13;
    constant NOISE_STARTUP_A : natural := 14;
    constant NOISE_REPEAT_A  : natural := 15;
    constant TONE_ZERO_A     : natural := 16;
    constant NOISE_ZERO_A    : natural := 17;
    constant NOISE_READBACK_A : natural := 18;
    constant ENVELOPE_ZERO_A : natural := 19;
    constant ANALOG_WARM_RESET : natural := 20;
    constant TONE_PHASE_A    : natural := 21;
    constant TONE_PHASE_AB   : natural := 22;
    constant TONE_PHASE_AC   : natural := 23;
    constant RUNNING_TONE_A  : natural := 24;
    constant TONE_BYTE_ORDER : natural := 25;
    constant ENVELOPE_BYTE_ORDER : natural := 26;
    constant TONE_MATCH_SWEEP : natural := 27;
    constant ENVELOPE_MATCH_SWEEP : natural := 28;
    constant RESET_AT_ENVELOPE_WRAP : natural := 29;
    constant PAIRED_RESET_AT_WRAP : natural := 30;
    constant TONE_MATCH_REPEAT : natural := 31;
    constant TONE_DROPOUT_C : natural := 32;
    constant R0_AFTER_RESET : natural := 33;
    constant PRIMED_R0_AFTER_RESET : natural := 34;
    constant PRIMED_R0_AFTER_RESELECT : natural := 35;
    constant R2_AFTER_RESELECT : natural := 36;
    constant ADDRESS_AFTER_READ : natural := 37;
    constant REJECTED_ADDRESS_RESELECT : natural := 38;
    constant WRITE_AFTER_RESELECT : natural := 39;
    constant NOISE_START_PHASES : natural := 40;
    constant NOISE_RESET_HISTORY : natural := 41;
    constant ABSENT_PORT_READS : natural := 42;
    constant ABSENT_PORT_BYTE_READS : natural := 43;
    constant NOISE_SLOW_START_REPLAY : natural := 44;
    constant WRITE_WIDTH_COMPARISON : natural := 45;
    constant READ_RELEASE_TIMING : natural := 46;
    constant R15_REWRITE_WIDTH : natural := 47;
    constant ABSENT_PORT_AFTER_WRITE : natural := 48;
    constant PAIRED_R6_STARTUP : natural := 49;
    constant FIXED_TONE_RESET_COMPARISON : natural := 50;
    constant R10_MUTE_AT_WRAP : natural := 51;
    constant MATCHED_PERIOD_WRITES : natural := 52;
    constant WIDTH_COMPARISON_RUN : boolean := ((PROGRAM_ID = WRITE_WIDTH_COMPARISON) or (PROGRAM_ID = R15_REWRITE_WIDTH));
    constant NOISE_READBACK_RUN : boolean := ((PROGRAM_ID = NOISE_READBACK_A) or (PROGRAM_ID = NOISE_SLOW_START_REPLAY));
    constant ABSENT_PORT_RUN : boolean := ((PROGRAM_ID = ABSENT_PORT_READS) or (PROGRAM_ID = ABSENT_PORT_BYTE_READS));
    constant NOISE_WRITE_RUN : boolean := ((PROGRAM_ID = NOISE_STARTUP_A) or (PROGRAM_ID = NOISE_RESET_HISTORY));
    constant ADDRESS_HISTORY_RUN : boolean := ((PROGRAM_ID = ADDRESS_AFTER_READ) or (PROGRAM_ID = REJECTED_ADDRESS_RESELECT));
    constant HAS_SELECTED_PAUSE : boolean := (ADDRESS_HISTORY_RUN or (PROGRAM_ID = WRITE_AFTER_RESELECT));
    constant RESELECT_RUN : boolean := ((PROGRAM_ID = PRIMED_R0_AFTER_RESELECT) or (PROGRAM_ID = R2_AFTER_RESELECT) or
                                        HAS_SELECTED_PAUSE);
    constant PRIMED_BUS_RUN : boolean := ((PROGRAM_ID = PRIMED_R0_AFTER_RESET) or RESELECT_RUN);
    constant REPORT_READ_BYTES : boolean := (NOISE_READBACK_RUN or (PROGRAM_ID = NOISE_START_PHASES) or
                                              (PROGRAM_ID = TONE_DROPOUT_C) or
                                              (PROGRAM_ID = R0_AFTER_RESET) or PRIMED_BUS_RUN or ABSENT_PORT_RUN or
                                              WIDTH_COMPARISON_RUN or (PROGRAM_ID = READ_RELEASE_TIMING) or
                                              (PROGRAM_ID = ABSENT_PORT_AFTER_WRITE) or (PROGRAM_ID = PAIRED_R6_STARTUP));
    constant TONE_MATCH_RUN : boolean := ((PROGRAM_ID = TONE_MATCH_SWEEP) or (PROGRAM_ID = TONE_MATCH_REPEAT));
    constant RESET_WRAP_RUN : boolean := ((PROGRAM_ID = RESET_AT_ENVELOPE_WRAP) or
                                          (PROGRAM_ID = PAIRED_RESET_AT_WRAP) or (PROGRAM_ID = FIXED_TONE_RESET_COMPARISON));
    constant LIVE_TONE_RUN   : boolean := ((PROGRAM_ID = RUNNING_TONE_A) or (PROGRAM_ID = TONE_BYTE_ORDER));
    constant PAIRED_TONES    : boolean := ((PROGRAM_ID = TONE_PHASE_AB) or (PROGRAM_ID = TONE_PHASE_AC) or
                                           LIVE_TONE_RUN or TONE_MATCH_RUN or (PROGRAM_ID = MATCHED_PERIOD_WRITES));
    constant ZERO_PERIOD_RUN : boolean := ((PROGRAM_ID = TONE_ZERO_A) or (PROGRAM_ID = NOISE_ZERO_A) or
                                           NOISE_READBACK_RUN or (PROGRAM_ID = ENVELOPE_ZERO_A));
    constant ENVELOPE_RUN : boolean := ((PROGRAM_ID = ENVELOPE_RESTART_A) or (PROGRAM_ID = ENVELOPE_MIDRAMP_A) or
                                        (PROGRAM_ID = ENVELOPE_SHAPES_A) or (PROGRAM_ID = ENVELOPE_BYTE_ORDER) or
                                        (PROGRAM_ID = ENVELOPE_MATCH_SWEEP) or RESET_WRAP_RUN or
                                        (PROGRAM_ID = R10_MUTE_AT_WRAP));

    subtype CASE_NUMBER is natural range 0 to MATCHED_PERIOD_WRITES;
    type RESET_LENGTHS is array (CASE_NUMBER) of positive;
    constant RESET_LENGTH : RESET_LENGTHS := (TONE_ZERO_A to TONE_DROPOUT_C | NOISE_START_PHASES to NOISE_RESET_HISTORY | NOISE_SLOW_START_REPLAY | PAIRED_R6_STARTUP | FIXED_TONE_RESET_COMPARISON | R10_MUTE_AT_WRAP | MATCHED_PERIOD_WRITES => 32_768,
                                              WRITE_WIDTH_COMPARISON | R15_REWRITE_WIDTH => 8192, others => 256);
    constant RESET_TICKS        : positive := RESET_LENGTH(PROGRAM_ID);
    constant TONE_CAPTURE_TICKS : positive := 1_431_818; -- 100 ms at 14.31818 MHz
    constant PHASE_LEVEL_TICKS : positive := 16_385;
    constant PHASE_TONE_TICKS  : positive := 32_772;
    constant PAIR_COARSE_DWELL_TICKS : positive := ((224 * 8) - 67);
    -- About 5 ms. This dwell gives both warm releases the same clock phase.
    constant PAIR_TONE_TICKS : positive := 71_585;
    -- case 24 places the complete live R0 data strobe between transfers at count 56.
    -- The three shorter dwells return each warm reset to the same CLOCK phase.
    constant RUN_BEFORE_WRITE_TICKS : positive := 21_085;
    constant RUN_AFTER_WRITE_TICKS  : positive := 32_772;
    constant RUN_AFTER_WRAP_WRITE_TICKS : positive := 294_912; -- 20.6 ms covers a full 12-bit wrap
    function match_offsets_for(mode : natural) return integer_vector is
    begin
        if (mode = ENVELOPE_MATCH_SWEEP) then
            -- Rewrite 32 first. After the early/late sweep repeat the two central settings.
            return (0, -64, -3, -2, -1, 0, 1, 2, 64, -1, 0);
        elsif (mode = TONE_MATCH_REPEAT) then
            -- Repeat each central offset five times, changing the order within
            -- each group of three. The late and early controls bookend the run.
            return (64, -2, -1, 0, -1, 0, -2, 0, -2, -1, 0, -1, -2, -1, -2, 0, -64);
        end if;
        return (-64, -7, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 7, 64);
    end function;
    constant MATCH_OFFSETS : integer_vector := match_offsets_for(PROGRAM_ID);
    -- case 25 and case 26 leave 96 period-counter increments between the two live writes.
    constant BYTE_GAP_TICKS     : positive := (96 * 64);
    constant BYTE_OBSERVE_TICKS : positive := 98_308;
    -- At EP=96 the first 32 matches complete one ramp. Change the first byte
    -- in the following zero slot, after one more match and between sample windows.
    constant ENVELOPE_BEFORE_BYTES_TICKS : positive := ((((32 * 96) + 96 + 24) * 64) + 26);
    constant LEVEL_DWELL_TICKS  : positive := 71_591;    -- nearest tick to 5 ms
    constant ENVELOPE_DWELL_TICKS : positive := 644_318; -- nearest tick to 45 ms
    constant SHAPE_DWELL_TICKS : positive := 1_288_636; -- nearest tick to 90 ms
    constant MIDRAMP_TICKS : positive := 214_773;        -- nearest tick to 15 ms
    constant WRITE_MARKER_TICKS : positive := 64;
    constant SETUP_WRITE_TICKS  : positive := 256;
    constant C_FRAME_TICKS : positive := 286_364;
    constant C_READ_TICKS  : positive := 4096; -- read while a possible long gap is still visible
    constant NOISE_WINDOW_TICKS : positive := 400_000; -- 27.9365 ms, same AY clock phase on both starts
    constant NOISE_REPEAT_TICKS : positive := (8 * 16 * 31 * (131_071 + 512));
    constant ENVELOPE_ZERO_TICKS : positive := ((68 * 8 * 8 * 65_536) - 65_536);

    function longest_dwell(mode : natural) return positive is
    begin
        if (mode = NOISE_REPEAT_A) then
            return NOISE_REPEAT_TICKS;
        elsif (mode = ENVELOPE_ZERO_A) then
            return ENVELOPE_ZERO_TICKS;
        end if;
        return TONE_CAPTURE_TICKS;
    end function;
    constant MAX_DWELL_TICKS : positive := longest_dwell(PROGRAM_ID);

    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    type RESET_TRIAL_SOURCE is (ENVELOPE_WRAP, ENVELOPE_HOLD, FIXED_TONE);
    type RESET_WRAP_SETTING is record
        OFFSET_TICKS : integer;
        SOURCE       : RESET_TRIAL_SOURCE;
    end record;
    type RESET_WRAP_SETTINGS is array (natural range <>) of RESET_WRAP_SETTING;
    function reset_wrap_settings_for(mode : natural) return RESET_WRAP_SETTINGS is
    begin
        if (mode = FIXED_TONE_RESET_COMPARISON) then
            -- The second set of nine central trials reverses the first set.
            return ((2048, ENVELOPE_WRAP), (2048, FIXED_TONE),
                    (2, ENVELOPE_WRAP), (2, ENVELOPE_HOLD), (2, FIXED_TONE),
                    (3, ENVELOPE_HOLD), (3, FIXED_TONE), (3, ENVELOPE_WRAP),
                    (4, FIXED_TONE), (4, ENVELOPE_WRAP), (4, ENVELOPE_HOLD),
                    (-512, ENVELOPE_WRAP), (-512, FIXED_TONE),
                    (4, ENVELOPE_HOLD), (4, ENVELOPE_WRAP), (4, FIXED_TONE),
                    (3, ENVELOPE_WRAP), (3, FIXED_TONE), (3, ENVELOPE_HOLD),
                    (2, FIXED_TONE), (2, ENVELOPE_HOLD), (2, ENVELOPE_WRAP),
                    (2048, FIXED_TONE), (2048, ENVELOPE_WRAP));
        elsif (mode = PAIRED_RESET_AT_WRAP) then
            -- Each central offset gets both shapes twice, in opposite orders.
            -- The late wraps bracket the run. The middle reset precedes the wrap.
            return ((2048, ENVELOPE_WRAP),
                    (2, ENVELOPE_WRAP), (2, ENVELOPE_HOLD), (3, ENVELOPE_HOLD), (3, ENVELOPE_WRAP),
                    (4, ENVELOPE_WRAP), (4, ENVELOPE_HOLD), (-512, ENVELOPE_WRAP),
                    (4, ENVELOPE_HOLD), (4, ENVELOPE_WRAP), (3, ENVELOPE_WRAP), (3, ENVELOPE_HOLD),
                    (2, ENVELOPE_HOLD), (2, ENVELOPE_WRAP), (2048, ENVELOPE_WRAP));
        end if;
        -- Original case 29 sweep. Its third trial holds at zero at the +1 wrap phase.
        return ((2048, ENVELOPE_WRAP), (-512, ENVELOPE_WRAP), (1, ENVELOPE_HOLD), (-2, ENVELOPE_WRAP),
                (-1, ENVELOPE_WRAP), (0, ENVELOPE_WRAP), (1, ENVELOPE_WRAP), (2, ENVELOPE_WRAP),
                (4, ENVELOPE_WRAP), (8, ENVELOPE_WRAP), (16, ENVELOPE_WRAP), (64, ENVELOPE_WRAP),
                (-1, ENVELOPE_WRAP), (0, ENVELOPE_WRAP), (1, ENVELOPE_WRAP));
    end function;
    constant WRAP_TRIALS : RESET_WRAP_SETTINGS := reset_wrap_settings_for(PROGRAM_ID);
    -- From R15 WRITE exit to the first descending envelope wrap in case 29/case 30/case 50/case 51.
    constant ENVELOPE_WRAP_TICKS : positive := ((16 * 32 * 128) + 38);

    -- Both live period operations use the ordinary write cycle. Their idle dwells differ.
    type ACCESS_KIND is (WRITE_BYTE, FRESH_READ, HELD_READ, PRIMED_READ, WARM_RESET, DESELECT,
                         RUNNING_PERIOD_WRITE, FIRST_PERIOD_BYTE);
    type REGISTER_STEP is record
        OPERATION : ACCESS_KIND;
        ADDRESS   : BUS_BYTE;
        DATA      : BUS_BYTE; -- write/prime byte, or expected reply in the R0 checks
    end record;
    type STEP_LIST is array (natural range <>) of REGISTER_STEP;
    constant READBACK_STEPS : STEP_LIST := (
        (WRITE_BYTE, x"00", x"5A"), (FRESH_READ, x"00", x"5A"),
        (WRITE_BYTE, x"00", x"A5"), (FRESH_READ, x"00", x"A5")
    );
    constant TONE_STEPS : STEP_LIST := (
        (WRITE_BYTE, x"00", x"70"), (WRITE_BYTE, x"01", x"00"),
        (WRITE_BYTE, x"07", x"3E"), (WRITE_BYTE, x"08", x"0F")
    );
    constant RESET_STEP : REGISTER_STEP := (WARM_RESET, x"00", x"00");
    constant DISABLE_TONE_AND_NOISE : REGISTER_STEP := (WRITE_BYTE, x"07", x"3F");
    constant ENABLE_FIXED_TONE_A : REGISTER_STEP := (WRITE_BYTE, x"07", x"3E");
    type PERIOD_SOURCE is (TONE_PERIOD, ENVELOPE_PERIOD);
    type PERIOD_TRIAL is record
        SOURCE       : PERIOD_SOURCE;
        OFFSET_TICKS : integer;
        DATA         : BUS_BYTE;
    end record;
    type PERIOD_TRIALS is array (natural range <>) of PERIOD_TRIAL;
    constant FIRST_PERIOD_PASS : PERIOD_TRIALS := (
        (TONE_PERIOD, -64, x"60"), (ENVELOPE_PERIOD, -64, x"60"),
        (ENVELOPE_PERIOD, -2, x"60"), (TONE_PERIOD, -2, x"60"),
        (TONE_PERIOD, -1, x"20"), (ENVELOPE_PERIOD, -1, x"20"),
        (ENVELOPE_PERIOD, -1, x"60"), (TONE_PERIOD, -1, x"60"),
        (TONE_PERIOD, 0, x"60"), (ENVELOPE_PERIOD, 0, x"60"),
        (ENVELOPE_PERIOD, 64, x"60"), (TONE_PERIOD, 64, x"60")
    );
    type TIMED_PERIOD_STEP is record
        BUS_STEP    : REGISTER_STEP;
        DWELL_TICKS : positive;
    end record;
    type TIMED_PERIOD_STEPS is array (natural range <>) of TIMED_PERIOD_STEP;

    function matched_period_program return TIMED_PERIOD_STEPS is
        -- The two passes contain twelve 12-step tone trials and twelve
        -- 9-step envelope trials, plus one initial mute.
        variable program : TIMED_PERIOD_STEPS(0 to (FIRST_PERIOD_PASS'length * (12 + 9)));
        variable next_index : natural := 0;
        procedure emit(bus_step : REGISTER_STEP; dwell_ticks : positive := 2) is
        begin
            program(next_index) := (bus_step, dwell_ticks);
            next_index := (next_index + 1);
        end procedure;
        procedure emit_trial(setting : PERIOD_TRIAL) is
        begin
            emit(RESET_STEP);
            if (setting.SOURCE = TONE_PERIOD) then
                emit(DISABLE_TONE_AND_NOISE);
                emit((WRITE_BYTE, x"08", x"0F"));
                emit((WRITE_BYTE, x"0A", x"0F"));
                emit((WRITE_BYTE, x"02", x"70"));
                emit((WRITE_BYTE, x"03", x"00"));
                emit((WRITE_BYTE, x"00", x"20"));
                -- Set up C before it counts past 32, keeping the final R7 at the same tick.
                emit((WRITE_BYTE, x"01", x"00"), (PAIR_COARSE_DWELL_TICKS - 1024));
                emit((WRITE_BYTE, x"04", x"20"));
                emit((WRITE_BYTE, x"05", x"00"), (PAIR_COARSE_DWELL_TICKS + 1024));
                -- The fourth reference rise is 12,393 ticks after the R7 WRITE ends.
                emit((WRITE_BYTE, x"07", x"3A"), (12_393 + 32 + setting.OFFSET_TICKS));
                emit((RUNNING_PERIOD_WRITE, x"00", setting.DATA), (24_576 - setting.OFFSET_TICKS));
            else
                emit((WRITE_BYTE, x"0B", x"20"));
                emit((WRITE_BYTE, x"0C", x"00"));
                emit(DISABLE_TONE_AND_NOISE);
                emit((WRITE_BYTE, x"09", x"00"));
                emit((WRITE_BYTE, x"0A", x"00"));
                emit((WRITE_BYTE, x"08", x"10"));
                -- Target the second match for the first upward step after wrap.
                emit((WRITE_BYTE, x"0D", x"0C"), (69_606 + 32 + setting.OFFSET_TICKS));
                emit((RUNNING_PERIOD_WRITE, x"0B", setting.DATA), (30_720 - setting.OFFSET_TICKS));
            end if;
        end procedure;
    begin
        emit(DISABLE_TONE_AND_NOISE);
        for trial in FIRST_PERIOD_PASS'range loop
            emit_trial(FIRST_PERIOD_PASS(trial));
        end loop;
        for trial in FIRST_PERIOD_PASS'reverse_range loop
            emit_trial(FIRST_PERIOD_PASS(trial));
        end loop;
        return program;
    end function;
    constant MATCHED_PROGRAM : TIMED_PERIOD_STEPS := matched_period_program;
    -- Both write-width cases replay the same four trials. case 45 varies the
    -- two R0 writes as well. case 47 varies only the repeated R15 write.
    constant WIDTH_SHAPE_START : natural := 8;
    constant WIDTH_SHAPE_RESTART : natural := 9;
    constant WIDTH_TRIAL : STEP_LIST := (
        (WRITE_BYTE, x"00", x"A5"), (FRESH_READ, x"00", x"00"),
        (WRITE_BYTE, x"00", x"5A"), (FRESH_READ, x"00", x"00"),
        DISABLE_TONE_AND_NOISE, (WRITE_BYTE, x"0B", x"10"), (WRITE_BYTE, x"0C", x"00"),
        (WRITE_BYTE, x"08", x"10"), (WRITE_BYTE, x"0D", x"0C"), (WRITE_BYTE, x"0D", x"0C"),
        (WRITE_BYTE, x"08", x"00"), RESET_STEP
    );
    function reset_read_trial(seed : BUS_BYTE) return STEP_LIST is
    begin
        -- Only the first held READ follows reset without another address latch.
        -- Prime DA0 high during INACTIVE on both the fresh and wrong-prefix controls.
        return STEP_LIST'((WRITE_BYTE, x"00", seed), (FRESH_READ, x"00", x"00"), RESET_STEP,
                          (HELD_READ, x"00", x"00"), (PRIMED_READ, x"00", x"01"),
                          (HELD_READ, x"00", x"00"), (PRIMED_READ, x"10", x"01"));
    end function;
    -- Give each comparison the same prime, isolation and receiver timing.
    type STROBE_POLICY is (NORMAL_ACCESS, SKIP_ADDRESS, STAY_INACTIVE, ADDRESS_ONLY);
    type CONTROLLED_ACCESS is record
        BUS_STEP : REGISTER_STEP;
        STROBES  : STROBE_POLICY;
    end record;
    type CONTROLLED_STEPS is array (natural range <>) of CONTROLLED_ACCESS;

    type R10_MUTE_SETTING is record
        ENTRY_OFFSET : integer;
        SHAPE, R10_DATA : BUS_BYTE;
    end record;
    type R10_MUTE_SETTINGS is array (natural range <>) of R10_MUTE_SETTING;
    -- Offsets refer to the rising BDIR edge of the held WRITE. The -32 trial
    -- also puts its trailing edge on the target. At +1024 both outputs wrap freely.
    constant R10_MUTE_TRIALS : R10_MUTE_SETTINGS := (
        (1024, x"08", x"00"), (1024, x"09", x"00"),
        (-64, x"08", x"00"), (-36, x"08", x"00"), (-32, x"08", x"00"), (-28, x"08", x"00"),
        (-4, x"08", x"00"), (-1, x"08", x"00"), (0, x"08", x"00"), (1, x"08", x"00"),
        (2, x"08", x"00"), (3, x"08", x"00"), (4, x"08", x"00"), (8, x"08", x"00"),
        (64, x"08", x"00"), (2, x"08", x"10"), (3, x"09", x"00"),
        (4, x"08", x"00"), (3, x"08", x"00"), (2, x"08", x"00"), (1024, x"08", x"00")
    );
    constant R10_PRESELECT_LEAD : positive := 512;
    constant R10_OBSERVE_TICKS : positive := 4351;

    function r10_mute_steps return CONTROLLED_STEPS is
        constant TRIAL_STEPS : CONTROLLED_STEPS := (
            (RESET_STEP, NORMAL_ACCESS), ((WRITE_BYTE, x"0B", x"20"), NORMAL_ACCESS),
            ((WRITE_BYTE, x"0C", x"00"), NORMAL_ACCESS), (DISABLE_TONE_AND_NOISE, NORMAL_ACCESS),
            ((WRITE_BYTE, x"09", x"10"), NORMAL_ACCESS), ((WRITE_BYTE, x"0A", x"00"), NORMAL_ACCESS),
            ((WRITE_BYTE, x"08", x"10"), NORMAL_ACCESS), ((WRITE_BYTE, x"0D", x"08"), NORMAL_ACCESS),
            ((WRITE_BYTE, x"08", x"08"), ADDRESS_ONLY), ((WRITE_BYTE, x"00", x"00"), SKIP_ADDRESS)
        );
        variable accesses : CONTROLLED_STEPS(0 to ((TRIAL_STEPS'length * R10_MUTE_TRIALS'length) + 1));
        variable first : natural;
    begin
        accesses(0) := (DISABLE_TONE_AND_NOISE, NORMAL_ACCESS);
        for trial in R10_MUTE_TRIALS'range loop
            first := (1 + (trial * TRIAL_STEPS'length));
            accesses(first to (first + TRIAL_STEPS'high)) := TRIAL_STEPS;
            accesses(first + 7).BUS_STEP.DATA := R10_MUTE_TRIALS(trial).SHAPE;
            -- During the held access keep DA at the data byte even in the
            -- inactive address slot. Only the earlier address strobe latches R10.
            accesses(first + 9).BUS_STEP := (WRITE_BYTE, R10_MUTE_TRIALS(trial).R10_DATA, R10_MUTE_TRIALS(trial).R10_DATA);
        end loop;
        accesses(accesses'high) := (DISABLE_TONE_AND_NOISE, NORMAL_ACCESS);
        return accesses;
    end function;

    constant DESELECT_CHIP : CONTROLLED_ACCESS := ((DESELECT, x"00", x"00"), NORMAL_ACCESS);
    constant SELECTED_PAUSE : CONTROLLED_ACCESS := ((DESELECT, x"00", x"00"), STAY_INACTIVE);

    function read_idle_pair(address_byte, prime_byte : BUS_BYTE; idle_first : boolean := false) return CONTROLLED_STEPS is
        constant ACCESS_STEP : REGISTER_STEP := (PRIMED_READ, address_byte, prime_byte);
    begin
        if idle_first then
            return CONTROLLED_STEPS'((ACCESS_STEP, ADDRESS_ONLY), (ACCESS_STEP, NORMAL_ACCESS));
        end if;
        return CONTROLLED_STEPS'((ACCESS_STEP, NORMAL_ACCESS), (ACCESS_STEP, ADDRESS_ONLY));
    end function;

    function primed_comparison(prime_byte : BUS_BYTE; reselect_r2 : boolean := false) return CONTROLLED_STEPS is
        constant HELD_PRIME : REGISTER_STEP := (PRIMED_READ, (prime_byte xor x"01"), prime_byte);
        constant FRESH_PRIME : REGISTER_STEP := (PRIMED_READ, x"00", prime_byte);
        constant READ_R2 : CONTROLLED_ACCESS := ((FRESH_READ, x"02", x"00"), NORMAL_ACCESS);
    begin
        if reselect_r2 then
            -- Each held/idle pair starts from a verified R2 address and has
            -- its own identical /CS pulse. Only the READ strobe differs.
            return CONTROLLED_STEPS'(READ_R2, DESELECT_CHIP, (HELD_PRIME, SKIP_ADDRESS),
                                     READ_R2, DESELECT_CHIP, (HELD_PRIME, STAY_INACTIVE),
                                     ((PRIMED_READ, x"02", prime_byte), NORMAL_ACCESS), (FRESH_PRIME, NORMAL_ACCESS));
        end if;
        return CONTROLLED_STEPS'((HELD_PRIME, SKIP_ADDRESS), (HELD_PRIME, STAY_INACTIVE),
                                 (FRESH_PRIME, NORMAL_ACCESS), (HELD_PRIME, SKIP_ADDRESS));
    end function;

    function address_history_group(prior_addr, latch_addr, prime_byte : BUS_BYTE) return CONTROLLED_STEPS is
        constant PREPARE_ADDRESS : CONTROLLED_STEPS :=
            (((FRESH_READ, prior_addr, x"00"), NORMAL_ACCESS), ((WRITE_BYTE, latch_addr, latch_addr), ADDRESS_ONLY));
        -- Fresh reads always use the accepted prefix, including after case 38 latches $10.
        constant VALID_TARGET : BUS_BYTE := (x"0" & latch_addr(3 downto 0));
        constant PRIME : REGISTER_STEP := (PRIMED_READ, (prime_byte xor x"01"), prime_byte);
    begin
        return (PREPARE_ADDRESS & DESELECT_CHIP & CONTROLLED_ACCESS'(PRIME, SKIP_ADDRESS) &
                PREPARE_ADDRESS & DESELECT_CHIP & CONTROLLED_ACCESS'(PRIME, STAY_INACTIVE) &
                PREPARE_ADDRESS & SELECTED_PAUSE & CONTROLLED_ACCESS'(PRIME, SKIP_ADDRESS) &
                CONTROLLED_STEPS'(((PRIMED_READ, VALID_TARGET, prime_byte), NORMAL_ACCESS),
                                  ((PRIMED_READ, prior_addr, prime_byte), NORMAL_ACCESS)));
    end function;

    function held_write_trial(r0_seed, r2_seed, write_data, bare_address : BUS_BYTE;
                              pause : CONTROLLED_ACCESS; data_strobe : STROBE_POLICY) return CONTROLLED_STEPS is
    begin
        -- Each trial establishes both witnesses again. Reading R2 last makes
        -- fallback to that register visible. A held or idle slot puts identical
        -- data on DA. Only the held slot issues the normal 32-tick WRITE.
        return CONTROLLED_STEPS'(
            ((WRITE_BYTE, x"00", r0_seed), NORMAL_ACCESS), ((WRITE_BYTE, x"02", r2_seed), NORMAL_ACCESS),
            ((PRIMED_READ, x"00", write_data), NORMAL_ACCESS), ((PRIMED_READ, x"02", write_data), NORMAL_ACCESS),
            ((WRITE_BYTE, bare_address, bare_address), ADDRESS_ONLY), pause,
            ((WRITE_BYTE, write_data, write_data), data_strobe),
            ((PRIMED_READ, x"00", x"3C"), NORMAL_ACCESS), ((PRIMED_READ, x"00", x"3D"), NORMAL_ACCESS),
            ((PRIMED_READ, x"02", x"3C"), NORMAL_ACCESS), ((PRIMED_READ, x"02", x"3D"), NORMAL_ACCESS));
    end function;

    function primed_trial(seed : BUS_BYTE; mode : natural) return CONTROLLED_STEPS is
        constant READ_R0 : CONTROLLED_ACCESS := ((FRESH_READ, x"00", x"00"), NORMAL_ACCESS);
        constant WRITE_R0 : CONTROLLED_ACCESS := ((WRITE_BYTE, x"00", seed), NORMAL_ACCESS);
        constant SEED_R0 : CONTROLLED_STEPS := (WRITE_R0, READ_R0);
        -- case 11's handoff without a prime. The fresh read reselects and verifies
        -- R0 before a second, independent /CS pulse for the primed comparison.
        constant UNPRIMED_REFERENCE : CONTROLLED_STEPS :=
            (DESELECT_CHIP, ((HELD_READ, x"00", x"00"), NORMAL_ACCESS), READ_R0);
        variable first_prior : BUS_BYTE := x"00";
        variable first_latch : BUS_BYTE := x"02";
        constant R2_WRITE_SEED : BUS_BYTE := (seed xor x"FE"); -- same DA0 as R0
        constant TEST_WRITE : BUS_BYTE := (seed xor x"99");    -- opposite DA0
        variable even_prime : BUS_BYTE := x"3C";
        variable odd_prime : BUS_BYTE := x"3D";
        constant SAME_PRIME : REGISTER_STEP := (PRIMED_READ, x"00", seed);
        constant READ_HANDOFF : CONTROLLED_STEPS := ((SAME_PRIME, NORMAL_ACCESS), DESELECT_CHIP);
        constant IDLE_HANDOFF : CONTROLLED_STEPS := ((SAME_PRIME, ADDRESS_ONLY), DESELECT_CHIP);
    begin
        if (mode = READ_RELEASE_TIMING) then
            return (SEED_R0 & read_idle_pair(x"00", (not seed)) & READ_HANDOFF & IDLE_HANDOFF &
                    read_idle_pair(x"00", (not seed), true) & IDLE_HANDOFF & READ_HANDOFF);
        elsif ((mode = ABSENT_PORT_READS) or (mode = ABSENT_PORT_BYTE_READS)) then
            -- case 42 flips DA0 only. case 43 primes every bit both ways in the same
            -- sequence. Each READ and idle slot has its own fresh address.
            if (mode = ABSENT_PORT_BYTE_READS) then
                even_prime := x"5A";
                odd_prime := x"A5";
            end if;
            if (seed = x"A5") then
                return (WRITE_R0 & read_idle_pair(x"00", even_prime) &
                        read_idle_pair(x"0E", odd_prime) & read_idle_pair(x"0E", even_prime) &
                        read_idle_pair(x"0F", even_prime) & read_idle_pair(x"0F", odd_prime));
            end if;
            return (WRITE_R0 & read_idle_pair(x"00", odd_prime, true) &
                    read_idle_pair(x"0F", odd_prime, true) & read_idle_pair(x"0F", even_prime, true) &
                    read_idle_pair(x"0E", even_prime, true) & read_idle_pair(x"0E", odd_prime, true));
        elsif (mode = WRITE_AFTER_RESELECT) then
            return (held_write_trial(seed, R2_WRITE_SEED, TEST_WRITE, x"00", DESELECT_CHIP, SKIP_ADDRESS) &
                    held_write_trial(seed, R2_WRITE_SEED, TEST_WRITE, x"10", DESELECT_CHIP, SKIP_ADDRESS) &
                    held_write_trial(seed, R2_WRITE_SEED, TEST_WRITE, x"00", SELECTED_PAUSE, SKIP_ADDRESS) &
                    held_write_trial(seed, R2_WRITE_SEED, TEST_WRITE, x"10", SELECTED_PAUSE, SKIP_ADDRESS) &
                    held_write_trial(seed, R2_WRITE_SEED, TEST_WRITE, x"00", DESELECT_CHIP, STAY_INACTIVE) &
                    held_write_trial(seed, R2_WRITE_SEED, TEST_WRITE, x"10", DESELECT_CHIP, STAY_INACTIVE));
        elsif ((mode = ADDRESS_AFTER_READ) or (mode = REJECTED_ADDRESS_RESELECT)) then
            if (mode = REJECTED_ADDRESS_RESELECT) then
                -- Both pairs start from R2. Only DA4 of the bare address differs.
                first_prior := x"02";
                first_latch := x"10";
            end if;
            return (CONTROLLED_STEPS'(((WRITE_BYTE, x"00", (not seed)), NORMAL_ACCESS),
                                      ((WRITE_BYTE, x"02", seed), NORMAL_ACCESS), READ_R0,
                                      ((FRESH_READ, x"02", x"00"), NORMAL_ACCESS)) &
                    address_history_group(first_prior, first_latch, x"3C") & address_history_group(first_prior, first_latch, x"3D") &
                    address_history_group(x"02", x"00", x"3C") & address_history_group(x"02", x"00", x"3D"));
        elsif (mode = R2_AFTER_RESELECT) then
            return (CONTROLLED_STEPS'(((WRITE_BYTE, x"00", (not seed)), NORMAL_ACCESS),
                                      ((WRITE_BYTE, x"02", seed), NORMAL_ACCESS), READ_R0) &
                    primed_comparison(x"3C", reselect_r2 => true) & primed_comparison(x"3D", reselect_r2 => true));
        elsif (mode = PRIMED_R0_AFTER_RESELECT) then
            return (SEED_R0 & UNPRIMED_REFERENCE & DESELECT_CHIP & primed_comparison(not seed));
        end if;
        return (SEED_R0 & CONTROLLED_ACCESS'(RESET_STEP, NORMAL_ACCESS) & primed_comparison(x"01"));
    end function;
    function absent_after_write_trial(address_byte, data_byte : BUS_BYTE) return CONTROLLED_STEPS is
        constant WRITE_TARGET : CONTROLLED_ACCESS := ((WRITE_BYTE, address_byte, data_byte), NORMAL_ACCESS);
        constant PRIME_BYTE : BUS_BYTE := (not data_byte);
        -- With no address strobe the host presents only the prime throughout INACTIVE.
        constant HELD_SAMPLE : REGISTER_STEP := (PRIMED_READ, PRIME_BYTE, PRIME_BYTE);
    begin
        return CONTROLLED_STEPS'(
            WRITE_TARGET, (HELD_SAMPLE, SKIP_ADDRESS),
            WRITE_TARGET, (HELD_SAMPLE, STAY_INACTIVE),
            WRITE_TARGET, ((PRIMED_READ, address_byte, PRIME_BYTE), NORMAL_ACCESS),
            ((WRITE_BYTE, address_byte, address_byte), NORMAL_ACCESS), (HELD_SAMPLE, SKIP_ADDRESS));
    end function;

    function conditioned_steps_for(mode : natural) return CONTROLLED_STEPS is
    begin
        if (mode = R10_MUTE_AT_WRAP) then
            return r10_mute_steps;
        elsif (mode = ABSENT_PORT_AFTER_WRITE) then
            return (CONTROLLED_STEPS'(((WRITE_BYTE, x"00", x"C3"), NORMAL_ACCESS),
                                      ((PRIMED_READ, x"3C", x"3C"), SKIP_ADDRESS)) &
                    absent_after_write_trial(x"0E", x"A5") & absent_after_write_trial(x"0E", x"5A") &
                    absent_after_write_trial(x"0F", x"A5") & absent_after_write_trial(x"0F", x"5A") &
                    CONTROLLED_STEPS'(((PRIMED_READ, x"00", x"3C"), NORMAL_ACCESS),
                                      (DISABLE_TONE_AND_NOISE, NORMAL_ACCESS)));
        end if;
        return (primed_trial(x"A5", mode) & primed_trial(x"5A", mode) &
                CONTROLLED_ACCESS'(DISABLE_TONE_AND_NOISE, NORMAL_ACCESS));
    end function;
    constant CONDITIONED_ACCESSES : CONTROLLED_STEPS := conditioned_steps_for(PROGRAM_ID);

    constant TONE_PHASE_TRIAL : STEP_LIST(0 to 7) := STEP_LIST'(
        DISABLE_TONE_AND_NOISE, (WRITE_BYTE, x"08", x"00"), (WRITE_BYTE, x"08", x"0F"), RESET_STEP
    ) & TONE_STEPS;
    constant PAIR_PERIOD_A : STEP_LIST := TONE_STEPS(0 to 1);
    constant PAIR_PERIOD_B : STEP_LIST := ((WRITE_BYTE, x"02", x"70"), (WRITE_BYTE, x"03", x"00"));
    constant PAIR_PERIOD_C : STEP_LIST := ((WRITE_BYTE, x"04", x"70"), (WRITE_BYTE, x"05", x"00"));
    type TONE_PAIR_WRITES is record
        PARTNER_VOLUME : REGISTER_STEP;
        PARTNER_PERIOD, MUTED_PERIOD : STEP_LIST(0 to 1);
        ENABLE_TONES : REGISTER_STEP;
    end record;
    function tone_pair_for(mode : natural) return TONE_PAIR_WRITES is
    begin
        if ((mode = TONE_PHASE_AC) or (mode = RUNNING_TONE_A) or (mode = TONE_BYTE_ORDER) or
            (mode = TONE_MATCH_SWEEP) or (mode = TONE_MATCH_REPEAT)) then
            return ((WRITE_BYTE, x"0A", x"0F"), PAIR_PERIOD_C, PAIR_PERIOD_B, (WRITE_BYTE, x"07", x"3A"));
        end if;
        return ((WRITE_BYTE, x"09", x"0F"), PAIR_PERIOD_B, PAIR_PERIOD_C, (WRITE_BYTE, x"07", x"3C"));
    end function;
    constant ACTIVE_PAIR : TONE_PAIR_WRITES := tone_pair_for(PROGRAM_ID);
    constant CHANNEL_A_SETUP : STEP_LIST := (
        DISABLE_TONE_AND_NOISE, (WRITE_BYTE, x"09", x"00"), (WRITE_BYTE, x"0A", x"00")
    );
    constant ENVELOPE_SETUP : STEP_LIST := CHANNEL_A_SETUP & STEP_LIST'(
        (WRITE_BYTE, x"0B", x"00"), (WRITE_BYTE, x"0C", x"01"), (WRITE_BYTE, x"08", x"10")
    );
    constant ENVELOPE_RESTART_STEPS : STEP_LIST := ENVELOPE_SETUP & STEP_LIST'(
        (WRITE_BYTE, x"0D", x"04"), (WRITE_BYTE, x"0D", x"04")
    );
    constant MIDRAMP_TAIL : STEP_LIST := ((WRITE_BYTE, x"0D", x"04"), (WRITE_BYTE, x"08", x"01"));
    constant NOISE_SETUP : STEP_LIST := (
        (WRITE_BYTE, x"06", x"1F"), (WRITE_BYTE, x"09", x"00"), (WRITE_BYTE, x"0A", x"00"),
        (WRITE_BYTE, x"07", x"37"), (WRITE_BYTE, x"08", x"0F")
    );
    type NOISE_HISTORY_SETTING is record
        PRIOR_PERIOD : BUS_BYTE;
        PHASE_TICKS  : natural range 0 to 1;
    end record;
    type NOISE_HISTORY_SETTINGS is array (natural range <>) of NOISE_HISTORY_SETTING;
    -- Each of the four combinations appears twice, in reverse order on the second pass.
    constant NOISE_HISTORY_TRIALS : NOISE_HISTORY_SETTINGS(0 to 7) :=
        ((x"02", 0), (x"01", 1), (x"01", 0), (x"02", 1),
         (x"02", 1), (x"01", 0), (x"01", 1), (x"02", 0));
    constant NOISE_HISTORY_WINDOW : STEP_LIST := (NOISE_SETUP & RESET_STEP);
    -- zero_period_steps varies only the first write. Start the ramp last.
    constant ENVELOPE_ZERO_SETUP : STEP_LIST := STEP_LIST'(
        (WRITE_BYTE, x"0B", x"00"), (WRITE_BYTE, x"0C", x"00")
    ) & CHANNEL_A_SETUP & STEP_LIST'((WRITE_BYTE, x"08", x"10"), (WRITE_BYTE, x"0D", x"0C"));

    type ZERO_TRIAL_TIMING is record
        SETUP_WRITES, CONTROL_TICKS, ZERO_TICKS, RECOVERY_TICKS : positive;
        CONTROL_REGISTER : BUS_BYTE;
    end record;
    type ZERO_TIMING_TABLE is array (CASE_NUMBER) of ZERO_TRIAL_TIMING;
    -- case 17 places both running R6 writes between noise-counter samples.
    -- case 19 lets each fast ramp repeat, then writes live zero partway up a ramp.
    constant ZERO_TIMINGS : ZERO_TIMING_TABLE := (
        NOISE_ZERO_A | NOISE_READBACK_A | NOISE_SLOW_START_REPLAY => (NOISE_SETUP'length, 286_496, 707_584, 286_496, x"08"),
        ENVELOPE_ZERO_A => (ENVELOPE_ZERO_SETUP'length, 66_848, ENVELOPE_ZERO_TICKS, 14_318_180, x"0D"),
        others => (TONE_STEPS'length, 286_336, 715_904, 286_336, x"08")
    );
    constant ZERO_TIMING : ZERO_TRIAL_TIMING := ZERO_TIMINGS(PROGRAM_ID);
    constant SECOND_SETUP_END_INDEX : natural := (2 * ZERO_TIMING.SETUP_WRITES);
    constant LIVE_ZERO_INDEX : natural := (SECOND_SETUP_END_INDEX + 1 + boolean'pos(NOISE_READBACK_RUN));
    constant LIVE_ONE_INDEX  : natural := (LIVE_ZERO_INDEX + 1 + boolean'pos(PROGRAM_ID = NOISE_SLOW_START_REPLAY));

    -- case 49 uses case 17's issue-to-issue timings. Splitting a dwell adds a fresh
    -- R6 transaction without shifting the following WRITE or warm reset.
    type R6_REPORT_ACTION is (SINGLE_BYTE, SAVE_EARLY_BYTE, REPORT_BOTH_BYTES);
    type TIMED_R6_STEP is record
        BUS_STEP : REGISTER_STEP;
        DWELL : positive;
        REPORT_ACTION : R6_REPORT_ACTION;
    end record;
    type R6_SCHEDULE is array (natural range <>) of TIMED_R6_STEP;
    function timed_noise_setup(period_byte : BUS_BYTE; open_dwell : positive) return R6_SCHEDULE is
        variable setup : R6_SCHEDULE(NOISE_SETUP'range);
    begin
        for index in setup'range loop
            setup(index) := (NOISE_SETUP(index), SETUP_WRITE_TICKS, SINGLE_BYTE);
        end loop;
        setup(setup'low).BUS_STEP.DATA := period_byte;
        setup(setup'high).DWELL := open_dwell;
        return setup;
    end function;

    constant NOISE_CONTROL_TICKS : positive := ZERO_TIMINGS(NOISE_ZERO_A).CONTROL_TICKS;
    constant NOISE_ZERO_TICKS : positive := ZERO_TIMINGS(NOISE_ZERO_A).ZERO_TICKS;
    constant R6_LATE_TICKS : positive := (NOISE_CONTROL_TICKS / 2);
    constant R6_HALF_SETUP : positive := (SETUP_WRITE_TICKS / 2);
    constant READ_R6 : REGISTER_STEP := (FRESH_READ, x"06", x"00");
    constant R6_WARM_RESET : TIMED_R6_STEP := (RESET_STEP, RESET_LENGTH(NOISE_ZERO_A), SINGLE_BYTE);
    constant R6_LEAD_IN : R6_SCHEDULE := (timed_noise_setup(x"02", NOISE_CONTROL_TICKS) & R6_WARM_RESET);
    constant R6_TARGET : R6_SCHEDULE := timed_noise_setup(x"01", R6_LATE_TICKS);
    constant R6_START_PROGRAM : R6_SCHEDULE := (
        -- Control through the instant case 17 would issue its live-zero WRITE.
        R6_LEAD_IN & R6_TARGET & TIMED_R6_STEP'(READ_R6, R6_LATE_TICKS, SINGLE_BYTE) & R6_WARM_RESET &
        -- Repeat the same lead-in. Only this target gains the early READ.
        R6_LEAD_IN & TIMED_R6_STEP'(R6_TARGET(0).BUS_STEP, R6_HALF_SETUP, SINGLE_BYTE) &
        TIMED_R6_STEP'(READ_R6, R6_HALF_SETUP, SAVE_EARLY_BYTE) & R6_TARGET(1 to R6_TARGET'high) &
        TIMED_R6_STEP'(READ_R6, R6_LATE_TICKS, REPORT_BOTH_BYTES) &
        -- Keep case 17's live zero, live one and final zero-from-reset waveform.
        TIMED_R6_STEP'((WRITE_BYTE, x"06", x"00"), R6_LATE_TICKS, SINGLE_BYTE) &
        TIMED_R6_STEP'(READ_R6, (NOISE_ZERO_TICKS - R6_LATE_TICKS), SINGLE_BYTE) &
        TIMED_R6_STEP'((WRITE_BYTE, x"06", x"01"), R6_LATE_TICKS, SINGLE_BYTE) &
        TIMED_R6_STEP'(READ_R6, R6_LATE_TICKS, SINGLE_BYTE) & R6_WARM_RESET &
        -- case 17's last dwell starts at WRITE exit, 57 ticks after issue.
        -- Reset at that same edge before calibrating DA with all volumes zero.
        timed_noise_setup(x"00", (57 + NOISE_ZERO_TICKS)) & R6_WARM_RESET &
        R6_SCHEDULE'(((WRITE_BYTE, x"00", x"A5"), SETUP_WRITE_TICKS, SINGLE_BYTE),
                     ((WRITE_BYTE, x"00", x"5A"), SETUP_WRITE_TICKS, SINGLE_BYTE),
                     ((WRITE_BYTE, x"00", x"CC"), SETUP_WRITE_TICKS, SINGLE_BYTE),
                     ((WRITE_BYTE, x"00", x"F0"), SETUP_WRITE_TICKS, SINGLE_BYTE)));

    function zero_period_steps(setup : STEP_LIST) return STEP_LIST is
        variable period_two, period_one, period_zero : STEP_LIST(setup'range) := setup;
    begin
        period_two(setup'low).DATA := x"02";
        period_one(setup'low).DATA := x"01";
        period_zero(setup'low).DATA := x"00";
        return (period_two & RESET_STEP & period_one & period_zero(setup'low) &
                period_one(setup'low) & RESET_STEP & period_zero);
    end function;

    function bus_survey_steps return STEP_LIST is
        type BYTE_LIST is array (natural range <>) of BUS_BYTE;
        constant PATTERNS : BYTE_LIST := (x"5A", x"A5");
        constant MASKS : BYTE_LIST := (x"FF", x"0F", x"FF", x"0F", x"FF", x"0F", x"1F",
                                       x"3F", x"1F", x"1F", x"1F", x"FF", x"FF", x"0F");
        constant RESET_SEEDS : BYTE_LIST := (x"5A", x"05", x"3C", x"06", x"A5", x"09", x"12",
                                             x"3F", x"0F", x"07", x"03", x"C3", x"3C", x"0F");
        variable program : STEP_LIST(0 to 511); -- elaboration workspace; return only emitted entries
        variable used : natural := 0;
        variable value : BUS_BYTE;
        procedure emit(kind : ACCESS_KIND; address : natural := 0; data : BUS_BYTE := x"00") is
        begin
            program(used) := (kind, std_logic_vector(to_unsigned(address, 8)), data);
            used := (used + 1);
        end procedure;
    begin
        emit(WRITE_BYTE, 7, x"3F");
        for address in 8 to 10 loop
            emit(WRITE_BYTE, address);
        end loop;
        for trial in PATTERNS'range loop
            emit(WRITE_BYTE, 0, PATTERNS(trial));
            emit(PRIMED_READ, 0, (not PATTERNS(trial)));
            emit(FRESH_READ, 0);
        end loop;

        -- A rejected candidate may leave R2 selected. Read both witnesses.
        for trial in PATTERNS'range loop
            for prefix in 0 to 15 loop
                emit(WRITE_BYTE, 0, PATTERNS(trial));
                emit(WRITE_BYTE, 2, x"3C");
                emit(WRITE_BYTE, (16 * prefix), (not PATTERNS(trial)));
                emit(FRESH_READ, 0);
                emit(FRESH_READ, 2);
            end loop;
        end loop;

        for address in MASKS'range loop
            if (MASKS(address) /= x"FF") then
                for trial in PATTERNS'range loop
                    value := MASKS(address);
                    if ((address = 1) or (address = 3) or (address = 5)) then
                        value := x"05";
                    end if;
                    if (trial = 1) then
                        value := (value or (not MASKS(address)));
                    end if;
                    emit(WRITE_BYTE, address, value);
                    if ((address = 1) or (address = 3) or (address = 5)) then
                        emit(HELD_READ);
                    end if;
                    emit(FRESH_READ, address);
                end loop;
            end if;
        end loop;
        -- Establish the last DA byte during INACTIVE, with no WRITE to R16/R17.
        for address in 14 to 15 loop
            for trial in PATTERNS'range loop
                emit(PRIMED_READ, address, PATTERNS(trial));
                emit(FRESH_READ, address);
            end loop;
        end loop;
        for trial in PATTERNS'range loop
            emit(WRITE_BYTE, 0, PATTERNS(trial));
            emit(FRESH_READ, 0);
            emit(DESELECT);
            emit(HELD_READ);
            emit(FRESH_READ, 0);
        end loop;

        for trial in PATTERNS'range loop
            for address in RESET_SEEDS'range loop
                value := RESET_SEEDS(address);
                if (trial = 1) then
                    case address is
                        when 7 => value := x"3F";
                        when 8 to 10 => value := x"1F";
                        when 13 => value := x"0B";
                        when others => value := ((not value) and MASKS(address));
                    end case;
                end if;
                emit(WRITE_BYTE, address, value);
            end loop;
            for address in 1 to 13 loop
                emit(FRESH_READ, address);
            end loop;
            emit(FRESH_READ, 0); -- known selected address at reset entry
            emit(WARM_RESET);
            emit(HELD_READ);
            for address in 0 to 13 loop
                emit(FRESH_READ, address);
            end loop;
            emit(WRITE_BYTE, 0, PATTERNS(trial));
            emit(FRESH_READ, 0); -- live readback control after the zero-byte measurements
        end loop;
        return program(0 to (used - 1));
    end function;

    function channel_c_dropout_steps return STEP_LIST is
        type PERIOD_BYTES is array (natural range <>) of BUS_BYTE;
        -- Start and finish with a same-value control. In between there are
        -- five shortens and four lengthens at the same 20 ms spacing.
        constant PERIODS : PERIOD_BYTES := (x"51", x"3C", x"51", x"3C", x"51", x"3C",
                                            x"51", x"3C", x"51", x"3C", x"3C");
        constant SETUP : STEP_LIST := (DISABLE_TONE_AND_NOISE, RESET_STEP, (WRITE_BYTE, x"05", x"00"),
            (WRITE_BYTE, x"07", x"38"), (WRITE_BYTE, x"0A", x"0C"), (WRITE_BYTE, x"04", x"51"));
        variable program : STEP_LIST(0 to (SETUP'length + (2 * PERIODS'length)));
        variable slot : natural;
    begin
        program(SETUP'range) := SETUP;
        for frame in PERIODS'range loop
            slot := (SETUP'length + (2 * frame));
            program(slot) := (RUNNING_PERIOD_WRITE, x"04", PERIODS(frame));
            program(slot + 1) := (FRESH_READ, x"04", PERIODS(frame));
        end loop;
        program(program'high) := (WRITE_BYTE, x"0A", x"00");
        return program;
    end function;

    function ascending_writes(address : BUS_BYTE) return STEP_LIST is
        variable writes : STEP_LIST(0 to 15);
    begin
        for code in writes'range loop
            writes(code) := (WRITE_BYTE, address, std_logic_vector(to_unsigned(code, 8)));
        end loop;
        return writes;
    end function;

    function fixed_levels(level : BUS_BYTE) return STEP_LIST is
    begin
        return ((WRITE_BYTE, x"08", level), (WRITE_BYTE, x"09", level), (WRITE_BYTE, x"0A", level));
    end function;

    function repeat_steps(trial_steps : STEP_LIST; trial_count : positive) return STEP_LIST is
        variable sweep : STEP_LIST(0 to ((trial_steps'length * trial_count) - 1));
    begin
        for trial in 0 to (trial_count - 1) loop
            sweep((trial * trial_steps'length) to (((trial + 1) * trial_steps'length) - 1)) := trial_steps;
        end loop;
        return sweep;
    end function;

    function noise_history_steps return STEP_LIST is
        constant BASE_STEPS : STEP_LIST := repeat_steps(NOISE_HISTORY_WINDOW, (2 * NOISE_HISTORY_TRIALS'length));
        variable sweep : STEP_LIST(BASE_STEPS'range) := BASE_STEPS;
        variable primer : natural;
    begin
        for trial in NOISE_HISTORY_TRIALS'range loop
            primer := (2 * trial * NOISE_HISTORY_WINDOW'length);
            sweep(primer).DATA := NOISE_HISTORY_TRIALS(trial).PRIOR_PERIOD;
            sweep(primer + NOISE_HISTORY_WINDOW'length).DATA := x"01";
        end loop;
        sweep(sweep'high) := (WRITE_BYTE, x"08", x"00");
        return sweep;
    end function;

    function steps_for_mode(mode : natural) return STEP_LIST is
        variable period_steps : STEP_LIST(MATCHED_PROGRAM'range);
        variable primed_steps : STEP_LIST(CONDITIONED_ACCESSES'range);
        variable paired_r6_steps : STEP_LIST(R6_START_PROGRAM'range);
        constant PAIR : TONE_PAIR_WRITES := tone_pair_for(mode);
        constant PAIR_SETUP : STEP_LIST := STEP_LIST'(
            RESET_STEP, DISABLE_TONE_AND_NOISE, (WRITE_BYTE, x"08", x"0F"), PAIR.PARTNER_VOLUME
        ) & PAIR.MUTED_PERIOD;
        constant A_FIRST_SETUP : STEP_LIST := (PAIR_SETUP & PAIR_PERIOD_A & PAIR.PARTNER_PERIOD & PAIR.ENABLE_TONES);
        constant MATCH_TRIAL : STEP_LIST := (A_FIRST_SETUP & REGISTER_STEP'(RUNNING_PERIOD_WRITE, x"00", x"A0"));
        -- Same shape and muted B/C setup as case 19, with the initial R13 set to $60.
        constant ENVELOPE_ORDER_SETUP : STEP_LIST := (STEP_LIST'(RESET_STEP, (WRITE_BYTE, x"0B", x"60")) &
                                                      ENVELOPE_ZERO_SETUP(1 to ENVELOPE_ZERO_SETUP'high));
        constant ENVELOPE_MATCH_TRIAL : STEP_LIST := (STEP_LIST'(RESET_STEP, (WRITE_BYTE, x"0B", x"20")) &
            ENVELOPE_ZERO_SETUP(1 to ENVELOPE_ZERO_SETUP'high) & REGISTER_STEP'(RUNNING_PERIOD_WRITE, x"0B", x"60"));
        constant RESET_WRAP_TRIAL : STEP_LIST := (STEP_LIST'(RESET_STEP, (WRITE_BYTE, x"0B", x"20")) &
            ENVELOPE_ZERO_SETUP(1 to (ENVELOPE_ZERO_SETUP'high - 1)) & REGISTER_STEP'(WRITE_BYTE, x"0D", x"08"));
        constant RESET_TONE_TRIAL : STEP_LIST := (STEP_LIST'(RESET_STEP, (WRITE_BYTE, x"00", x"50"),
            (WRITE_BYTE, x"01", x"00")) & CHANNEL_A_SETUP & REGISTER_STEP'(WRITE_BYTE, x"08", x"0F") & ENABLE_FIXED_TONE_A);
        constant NOISE_ZERO_STEPS : STEP_LIST := zero_period_steps(NOISE_SETUP);
        constant WIDTH_STEPS : STEP_LIST := repeat_steps(WIDTH_TRIAL, 4);
        constant MIDDLE_VOLUME : natural := (2 * NOISE_SETUP'length);
        -- case 18 reads during the first period-one start and the live-one recovery.
        constant NOISE_READBACK_STEPS : STEP_LIST := (NOISE_ZERO_STEPS(0 to MIDDLE_VOLUME) & READ_R6 &
            NOISE_ZERO_STEPS((MIDDLE_VOLUME + 1) to (MIDDLE_VOLUME + 2)) & READ_R6 &
            NOISE_ZERO_STEPS((MIDDLE_VOLUME + 3) to NOISE_ZERO_STEPS'high));
        constant NOISE_MIXER_SETUP : STEP_LIST := NOISE_SETUP(1 to NOISE_SETUP'high);
        constant WRITE_R6_ONE : REGISTER_STEP := (WRITE_BYTE, x"06", x"01");
        constant RESET_NOISE_ONE : STEP_LIST := (RESET_STEP & WRITE_R6_ONE & NOISE_MIXER_SETUP & READ_R6);
        variable levels : STEP_LIST(0 to 30);
        variable envelope_sweep : STEP_LIST(0 to (ENVELOPE_MATCH_TRIAL'length * MATCH_OFFSETS'length));
        variable reset_sweep : STEP_LIST(0 to ((RESET_WRAP_TRIAL'length * WRAP_TRIALS'length) + 2));
    begin
        case mode is
            when MATCHED_PERIOD_WRITES =>
                for index in MATCHED_PROGRAM'range loop
                    period_steps(index) := MATCHED_PROGRAM(index).BUS_STEP;
                end loop;
                return period_steps;
            when WRITE_WIDTH_COMPARISON | R15_REWRITE_WIDTH =>
                -- The final mute enters the normal parked reset.
                return WIDTH_STEPS(0 to (WIDTH_STEPS'high - 1));
            when LEVEL_SWEEP_A =>
                levels(0 to 15) := ascending_writes(x"08");
                for index in 16 to levels'high loop
                    levels(index) := levels(levels'high - index);
                end loop;
                return (CHANNEL_A_SETUP & levels);
            when ENVELOPE_RESTART_A =>
                return ENVELOPE_RESTART_STEPS;
            when ENVELOPE_MIDRAMP_A =>
                return (ENVELOPE_RESTART_STEPS & MIDRAMP_TAIL);
            when ENVELOPE_SHAPES_A =>
                return (ENVELOPE_SETUP & ascending_writes(x"0D") & ascending_writes(x"08"));
            when NOISE_STARTUP_A =>
                return (NOISE_SETUP & STEP_LIST'((WRITE_BYTE, x"06", x"1F"), (WARM_RESET, x"00", x"00")) &
                        NOISE_SETUP & REGISTER_STEP'(WRITE_BYTE, x"06", x"18"));
            when NOISE_REPEAT_A =>
                return NOISE_SETUP;
            when TONE_ZERO_A =>
                return zero_period_steps(TONE_STEPS);
            when NOISE_ZERO_A =>
                return NOISE_ZERO_STEPS;
            when ENVELOPE_ZERO_A =>
                return zero_period_steps(ENVELOPE_ZERO_SETUP);
            when ANALOG_WARM_RESET =>
                return (DISABLE_TONE_AND_NOISE & fixed_levels(x"0F") & fixed_levels(x"00") &
                        fixed_levels(x"0F") & RESET_STEP & DISABLE_TONE_AND_NOISE & fixed_levels(x"0F"));
            when TONE_PHASE_A =>
                return (TONE_PHASE_TRIAL & TONE_PHASE_TRIAL & TONE_PHASE_TRIAL & TONE_PHASE_TRIAL);
            when TONE_PHASE_AB | TONE_PHASE_AC =>
                -- Each reset leaves the third volume at zero. Expose the two
                -- programmed tones together after reversing their period-write order.
                return (DISABLE_TONE_AND_NOISE & A_FIRST_SETUP &
                        PAIR_SETUP & PAIR.PARTNER_PERIOD & PAIR_PERIOD_A & PAIR.ENABLE_TONES);
            when RUNNING_TONE_A =>
                return (DISABLE_TONE_AND_NOISE &
                        A_FIRST_SETUP & REGISTER_STEP'(RUNNING_PERIOD_WRITE, x"00", x"70") &
                        A_FIRST_SETUP & REGISTER_STEP'(RUNNING_PERIOD_WRITE, x"00", x"50") &
                        A_FIRST_SETUP & REGISTER_STEP'(RUNNING_PERIOD_WRITE, x"00", x"A0") &
                        A_FIRST_SETUP & REGISTER_STEP'(RUNNING_PERIOD_WRITE, x"00", x"20"));
            when TONE_BYTE_ORDER =>
                -- Each trial starts at $070 and ends at $150. C remains at $070.
                return (DISABLE_TONE_AND_NOISE &
                        A_FIRST_SETUP & STEP_LIST'((FIRST_PERIOD_BYTE, x"00", x"50"), (RUNNING_PERIOD_WRITE, x"01", x"01")) &
                        A_FIRST_SETUP & STEP_LIST'((FIRST_PERIOD_BYTE, x"01", x"01"), (RUNNING_PERIOD_WRITE, x"00", x"50")));
            when ENVELOPE_BYTE_ORDER =>
                -- Both orders change $0060 to $0140. Only setup writes R15.
                return (DISABLE_TONE_AND_NOISE &
                        ENVELOPE_ORDER_SETUP & STEP_LIST'((FIRST_PERIOD_BYTE, x"0B", x"40"), (RUNNING_PERIOD_WRITE, x"0C", x"01")) &
                        ENVELOPE_ORDER_SETUP & STEP_LIST'((FIRST_PERIOD_BYTE, x"0C", x"01"), (RUNNING_PERIOD_WRITE, x"0B", x"40")));
            when TONE_MATCH_SWEEP | TONE_MATCH_REPEAT =>
                return (DISABLE_TONE_AND_NOISE & repeat_steps(MATCH_TRIAL, MATCH_OFFSETS'length));
            when ENVELOPE_MATCH_SWEEP =>
                envelope_sweep := (DISABLE_TONE_AND_NOISE & repeat_steps(ENVELOPE_MATCH_TRIAL, MATCH_OFFSETS'length));
                envelope_sweep(ENVELOPE_MATCH_TRIAL'length).DATA := x"20";
                return envelope_sweep;
            when RESET_AT_ENVELOPE_WRAP | PAIRED_RESET_AT_WRAP | FIXED_TONE_RESET_COMPARISON =>
                -- The last measured reset releases like all the others. A final R7
                -- write with cleared amplitudes identifies the end of the sweep.
                reset_sweep := (DISABLE_TONE_AND_NOISE & repeat_steps(RESET_WRAP_TRIAL, WRAP_TRIALS'length) &
                                RESET_STEP & DISABLE_TONE_AND_NOISE);
                for trial in WRAP_TRIALS'range loop
                    case WRAP_TRIALS(trial).SOURCE is
                        when ENVELOPE_HOLD =>
                            reset_sweep((trial + 1) * RESET_WRAP_TRIAL'length).DATA := x"09";
                        when FIXED_TONE =>
                            reset_sweep((1 + (trial * RESET_WRAP_TRIAL'length)) to
                                        ((trial + 1) * RESET_WRAP_TRIAL'length)) := RESET_TONE_TRIAL;
                        when ENVELOPE_WRAP => null;
                    end case;
                end loop;
                return reset_sweep;
            when NOISE_READBACK_A =>
                return NOISE_READBACK_STEPS;
            when PAIRED_R6_STARTUP =>
                for index in paired_r6_steps'range loop
                    paired_r6_steps(index) := R6_START_PROGRAM(index).BUS_STEP;
                end loop;
                return paired_r6_steps;
            when NOISE_SLOW_START_REPLAY =>
                -- Split the live-zero dwell after M11 for a third fresh R6 read.
                return (NOISE_READBACK_STEPS(0 to LIVE_ZERO_INDEX) & READ_R6 &
                        NOISE_READBACK_STEPS((LIVE_ZERO_INDEX + 1) to NOISE_READBACK_STEPS'high));
            when NOISE_START_PHASES =>
                -- Reproduce the period-two lead-in of case 17/case 18. Finish with a
                -- zero-from-reset control and a live write of one on that run.
                return (REGISTER_STEP'(WRITE_BYTE, x"06", x"02") & NOISE_MIXER_SETUP &
                        repeat_steps(RESET_NOISE_ONE, 8) &
                        RESET_STEP & REGISTER_STEP'(WRITE_BYTE, x"06", x"00") & NOISE_MIXER_SETUP & READ_R6 &
                        WRITE_R6_ONE & READ_R6 & REGISTER_STEP'(WRITE_BYTE, x"08", x"00"));
            when NOISE_RESET_HISTORY =>
                return noise_history_steps;
            when BUS_SURVEY =>
                return bus_survey_steps;
            when TONE_DROPOUT_C =>
                return channel_c_dropout_steps;
            when PRIMED_R0_AFTER_RESET | PRIMED_R0_AFTER_RESELECT | R2_AFTER_RESELECT | ADDRESS_AFTER_READ |
                 REJECTED_ADDRESS_RESELECT | WRITE_AFTER_RESELECT | ABSENT_PORT_READS | ABSENT_PORT_BYTE_READS |
                 READ_RELEASE_TIMING | ABSENT_PORT_AFTER_WRITE | R10_MUTE_AT_WRAP =>
                for index in CONDITIONED_ACCESSES'range loop
                    primed_steps(index) := CONDITIONED_ACCESSES(index).BUS_STEP;
                end loop;
                return primed_steps;
            when R0_AFTER_RESET =>
                return (reset_read_trial(x"A5") & reset_read_trial(x"5A") & DISABLE_TONE_AND_NOISE);
            when TONE_A =>
                return TONE_STEPS;
            when others =>
                return READBACK_STEPS;
        end case;
    end function;
    constant STEPS : STEP_LIST := steps_for_mode(PROGRAM_ID);


    type RUN_STATE is (
        STARTUP, ISSUE_ACCESS, WAIT_FOR_ACCESS, END_CAPTURE, END_CONTROL_PULSE,
        PARKED
    );
    signal STATE : RUN_STATE;
    signal CLOCK_DIVIDER : unsigned(2 downto 0);
    signal TICKS_LEFT : natural range 0 to (MAX_DWELL_TICKS - 1);
    signal SEQUENCE_STEP_ENABLE : std_logic;
    signal STEP_INDEX : natural range 0 to STEPS'high;
    signal STEP : REGISTER_STEP;
    signal MARKED_STEP : boolean;
    signal WRITE_DWELL_TICKS : positive range 2 to MAX_DWELL_TICKS;
    signal START, BUS_DONE, WRITE_ENDED, READ_SAMPLED : std_logic;
    signal READ_REQUEST, READ_HELD, PRIME_READ, CHIP_DESELECTED : std_logic;
    signal ADDRESS_STROBE_ENABLE, WRITE_STROBE_ENABLE, READ_STROBE_ENABLE : std_logic;
    signal SHORT_WRITE : std_logic;
    signal RECEIVE_ENABLE : std_logic;
    signal BUS_COMMAND : std_logic_vector(1 downto 0);
    signal BUS_HOST_DRIVE, BUS_OE_N : std_logic;
    signal BUS_DATA_OUT, READ_DATA : std_logic_vector(7 downto 0);
    signal FAILED : std_logic;
    signal DRIVE_REQUEST : std_logic;
    signal DIRECTION : std_logic := '0';

begin
    assert ((PROGRAM_ID = 3) or (PROGRAM_ID = 4) or (PROGRAM_ID >= 9))
        report "Unknown AY bus program" severity failure;
    SEQUENCE_STEP_ENABLE <= '1' when ((TICKS_LEFT = 0) or (STATE = WAIT_FOR_ACCESS)) else '0';

    process (CLK, RESET_N)
    begin
        if (RESET_N = '0') then
            CLOCK_DIVIDER <= (others => '0');
        elsif rising_edge(CLK) then
            CLOCK_DIVIDER <= (CLOCK_DIVIDER + 1);
        end if;
    end process;
    AY_CLOCK <= CLOCK_DIVIDER(2);

    process (CLK)
    begin
        if rising_edge(CLK) then
            if (RESET_N = '1') then
                DIRECTION <= DRIVE_REQUEST;
            end if;
        end if;
    end process;
    HOST_DRIVE <= DRIVE_REQUEST;
    TRANSFER_DIRECTION <= DIRECTION;

    STEP <= STEPS(STEP_INDEX);
    AY_CS_N <= CHIP_DESELECTED when ((PROGRAM_ID = BUS_SURVEY) or RESELECT_RUN or (PROGRAM_ID = READ_RELEASE_TIMING)) else '0';
    READ_REQUEST <= '1' when ((STEP.OPERATION = FRESH_READ) or (STEP.OPERATION = HELD_READ) or
                              (STEP.OPERATION = PRIMED_READ)) else '0';
    READ_HELD <= '1' when (STEP.OPERATION = HELD_READ) else '0';
    PRIME_READ <= '1' when (STEP.OPERATION = PRIMED_READ) else '0';
    WRITE_MARK_SELECTION : if (PROGRAM_ID = ABSENT_PORT_AFTER_WRITE) generate
        -- The following byte frame starts before a normal WRITE marker would end.
        MARKED_STEP <= (STEP_INDEX = STEPS'high); -- Only mark the final R7 mute.
    elsif (PROGRAM_ID = MATCHED_PERIOD_WRITES) generate
        MARKED_STEP <= (MATCHED_PROGRAM(STEP_INDEX).DWELL_TICKS > 2);
    elsif (PROGRAM_ID = R10_MUTE_AT_WRAP) generate
        MARKED_STEP <= ((STEP.ADDRESS = x"0D") or (CONDITIONED_ACCESSES(STEP_INDEX).STROBES /= NORMAL_ACCESS) or
                        (STEP_INDEX = STEPS'high));
    elsif (PROGRAM_ID = FIXED_TONE_RESET_COMPARISON) generate
        -- Reserve the long dwell after the last setup WRITE of either source.
        MARKED_STEP <= ((STEP.ADDRESS = x"0D") or (STEP = ENABLE_FIXED_TONE_A) or (STEP_INDEX = STEPS'high));
    elsif (PROGRAM_ID = WRITE_AFTER_RESELECT) generate
        MARKED_STEP <= ((STEP.OPERATION = WRITE_BYTE) and (WRITE_STROBE_ENABLE = '1'));
    elsif ADDRESS_HISTORY_RUN generate
        MARKED_STEP <= ((STEP.OPERATION = WRITE_BYTE) and (CONDITIONED_ACCESSES(STEP_INDEX).STROBES = NORMAL_ACCESS));
    else generate
        MARKED_STEP <= ((((PROGRAM_ID = LEVEL_SWEEP_A) or (PROGRAM_ID = TONE_PHASE_A)) and (STEP.ADDRESS = x"08")) or
                        (PAIRED_TONES and ((STEP.ADDRESS = x"01") or
                         (STEP.ADDRESS = ACTIVE_PAIR.PARTNER_PERIOD(1).ADDRESS) or (STEP = ACTIVE_PAIR.ENABLE_TONES))) or
                        (STEP.OPERATION = RUNNING_PERIOD_WRITE) or (STEP.OPERATION = FIRST_PERIOD_BYTE) or
                        (ENVELOPE_RUN and (STEP.ADDRESS = x"0D")) or
                        (((PROGRAM_ID = ENVELOPE_MIDRAMP_A) or RESET_WRAP_RUN) and
                         (STEP_INDEX = STEPS'high)) or
                        ((PROGRAM_ID = ENVELOPE_SHAPES_A) and (STEP.ADDRESS = x"08") and (STEP.DATA(4) = '0')) or
                        ((NOISE_WRITE_RUN or ZERO_PERIOD_RUN or (PROGRAM_ID = ANALOG_WARM_RESET) or
                          REPORT_READ_BYTES) and
                         (STEP.OPERATION = WRITE_BYTE)) or
                        ((PROGRAM_ID = NOISE_REPEAT_A) and (STEP_INDEX = STEPS'high)));
    end generate;
    SWEEP_TIMING : if (TONE_MATCH_RUN or (PROGRAM_ID = ENVELOPE_MATCH_SWEEP)) generate
        type SWEEP_TICKS is array (TONE_MATCH_SWEEP to TONE_MATCH_REPEAT) of positive;
        -- Time from R7 or R15 WRITE exit to the AY CLOCK rise being tested.
        -- case 28 targets the second match of the post-wrap 0-to-1 step at EP=32.
        -- The replica exposes the new level one sample window (eight AY clocks) later.
        constant ENTRY_TICKS : SWEEP_TICKS := (ENVELOPE_MATCH_SWEEP => ((34 * 32 * 64) - 26), others => 24_681);
        constant AFTER_TICKS : SWEEP_TICKS := (ENVELOPE_MATCH_SWEEP => 30_720, others => 24_576);
        type SWEEP_DWELL_TABLE is array (natural range <>) of positive range 2 to (ENTRY_TICKS(PROGRAM_ID) + 32 + 64);
        function match_dwell_table return SWEEP_DWELL_TABLE is
            variable dwells : SWEEP_DWELL_TABLE(STEPS'range) := (others => PAIR_COARSE_DWELL_TICKS);
            variable trial : natural := MATCH_OFFSETS'low;
        begin
            for index in STEPS'range loop
                if (STEPS(index).OPERATION = RUNNING_PERIOD_WRITE) then
                    -- Position WRITE entry, then compensate after its 32-tick
                    -- strobe to preserve the clock phase at every warm release.
                    dwells(index - 1) := (ENTRY_TICKS(PROGRAM_ID) + 32 + MATCH_OFFSETS(trial));
                    dwells(index) := (AFTER_TICKS(PROGRAM_ID) - MATCH_OFFSETS(trial));
                    trial := (trial + 1);
                end if;
            end loop;
            return dwells;
        end function;
        constant MATCH_DWELLS : SWEEP_DWELL_TABLE(STEPS'range) := match_dwell_table;
    begin
        WRITE_DWELL_TICKS <= MATCH_DWELLS(STEP_INDEX);
    elsif (PROGRAM_ID = MATCHED_PERIOD_WRITES) generate
        WRITE_DWELL_TICKS <= MATCHED_PROGRAM(STEP_INDEX).DWELL_TICKS;
    elsif (PROGRAM_ID = R10_MUTE_AT_WRAP) generate
        type DWELL_TABLE is array (natural range <>) of positive range 2 to (ENVELOPE_WRAP_TICKS + 57);
        function mute_dwells return DWELL_TABLE is
            variable dwells : DWELL_TABLE(STEPS'range) := (others => SETUP_WRITE_TICKS);
            variable trial : natural := R10_MUTE_TRIALS'low;
        begin
            for index in STEPS'range loop
                if (STEPS(index).ADDRESS = x"0D") then
                    -- Relative to issue, address starts at +9, WRITE at +25 and ends at +57.
                    dwells(index) := (57 + ENVELOPE_WRAP_TICKS - R10_PRESELECT_LEAD - 9);
                    dwells(index + 1) := (R10_PRESELECT_LEAD + 9 + R10_MUTE_TRIALS(trial).ENTRY_OFFSET - 25);
                    dwells(index + 2) := (R10_OBSERVE_TICKS - R10_MUTE_TRIALS(trial).ENTRY_OFFSET + 25);
                    trial := (trial + 1);
                end if;
            end loop;
            return dwells;
        end function;
        constant TRIAL_DWELLS : DWELL_TABLE(STEPS'range) := mute_dwells;
    begin
        WRITE_DWELL_TICKS <= TRIAL_DWELLS(STEP_INDEX);
    elsif RESET_WRAP_RUN generate
        constant TONE_RISE_TICKS : positive := (6 + ((2501 - 1) * 8));
        type DWELL_TABLE is array (natural range <>) of positive range 2 to (ENVELOPE_WRAP_TICKS + 57 + 2048);
        function reset_wrap_dwells return DWELL_TABLE is
            variable dwells : DWELL_TABLE(STEPS'range) := (others => SETUP_WRITE_TICKS);
            variable trial : natural := WRAP_TRIALS'low;
        begin
            dwells(1) := RESET_TICKS; -- conditioning reset
            for index in STEPS'range loop
                if ((STEPS(index).ADDRESS = x"0D") or (STEPS(index) = ENABLE_FIXED_TONE_A)) then
                    -- The last setup WRITE exits 57 ticks after issue. End the reset at
                    -- the same CLOCK phase, whatever the offset of its assertion.
                    if (STEPS(index) = ENABLE_FIXED_TONE_A) then
                        dwells(index) := (57 + TONE_RISE_TICKS + WRAP_TRIALS(trial).OFFSET_TICKS);
                    else
                        dwells(index) := (57 + ENVELOPE_WRAP_TICKS + WRAP_TRIALS(trial).OFFSET_TICKS);
                    end if;
                    dwells(index + 1) := (32_767 - WRAP_TRIALS(trial).OFFSET_TICKS);
                    trial := (trial + 1);
                end if;
            end loop;
            return dwells;
        end function;
        constant TRIAL_DWELLS : DWELL_TABLE(STEPS'range) := reset_wrap_dwells;
    begin
        WRITE_DWELL_TICKS <= TRIAL_DWELLS(STEP_INDEX);
    elsif (PROGRAM_ID = NOISE_RESET_HISTORY) generate
        -- Both primer periods leave A high for at least 46 us before reset.
        constant PRIMER_DWELL_TICKS : positive := 13_312;
        constant TARGET_DWELL_TICKS : positive := 7_168;
        type DWELL_TABLE is array (STEPS'range) of positive range 2 to (PRIMER_DWELL_TICKS + 1);
        function history_dwells return DWELL_TABLE is
            variable dwells : DWELL_TABLE := (others => SETUP_WRITE_TICKS);
            variable unmute : natural;
        begin
            for trial in NOISE_HISTORY_TRIALS'range loop
                unmute := ((2 * trial * NOISE_HISTORY_WINDOW'length) + NOISE_SETUP'high);
                -- Shift the target release by one tick for phase 1. Give the
                -- tick back after observing A so every primer starts at phase 0.
                dwells(unmute) := (PRIMER_DWELL_TICKS + NOISE_HISTORY_TRIALS(trial).PHASE_TICKS);
                dwells(unmute + NOISE_HISTORY_WINDOW'length) := (TARGET_DWELL_TICKS - NOISE_HISTORY_TRIALS(trial).PHASE_TICKS);
            end loop;
            return dwells;
        end function;
        constant TRIAL_DWELLS : DWELL_TABLE := history_dwells;
    begin
        WRITE_DWELL_TICKS <= TRIAL_DWELLS(STEP_INDEX);
    elsif (PROGRAM_ID = READ_RELEASE_TIMING) generate
        WRITE_DWELL_TICKS <= 2048 when (STEP.OPERATION = FRESH_READ) else SETUP_WRITE_TICKS;
    elsif WIDTH_COMPARISON_RUN generate
        type WIDTH_TIMING is record
            SHORT_STROBE : std_logic;
            DWELL        : positive range 2 to 36_864;
        end record;
        type WIDTH_TIMINGS is array (STEPS'range) of WIDTH_TIMING;
        function write_width_timings return WIDTH_TIMINGS is
            variable timings : WIDTH_TIMINGS := (others => ('0', SETUP_WRITE_TICKS));
            variable position, trial : natural;
        begin
            for index in STEPS'range loop
                position := (index mod WIDTH_TRIAL'length);
                trial := (index / WIDTH_TRIAL'length);
                if (((trial = 1) or (trial = 2)) and ((position = WIDTH_SHAPE_RESTART) or
                    ((PROGRAM_ID = WRITE_WIDTH_COMPARISON) and (STEPS(index).OPERATION = WRITE_BYTE) and
                     (STEPS(index).ADDRESS = x"00")))) then
                    timings(index).SHORT_STROBE := '1';
                end if;
                if (STEPS(index).OPERATION = FRESH_READ) then
                    timings(index).DWELL := 2048;
                elsif (position = WIDTH_SHAPE_START) then
                    timings(index).DWELL := 21_504; -- 10.5 envelope steps at EP=16
                elsif (position = WIDTH_SHAPE_RESTART) then
                    timings(index).DWELL := 36_864; -- 18 steps, through the next wrap
                end if;
            end loop;
            return timings;
        end function;
        constant TIMINGS : WIDTH_TIMINGS := write_width_timings;
    begin
        SHORT_WRITE <= TIMINGS(STEP_INDEX).SHORT_STROBE;
        WRITE_DWELL_TICKS <= TIMINGS(STEP_INDEX).DWELL;
    elsif (PROGRAM_ID = NOISE_START_PHASES) generate
        -- case 18's first trial matches through its read. One extra tick in
        -- each post-read dwell advances the next start by 1/8 AY clock.
        WRITE_DWELL_TICKS <= ZERO_TIMINGS(NOISE_READBACK_A).CONTROL_TICKS when (STEP_INDEX = NOISE_SETUP'high) else
                             (ZERO_TIMINGS(NOISE_READBACK_A).CONTROL_TICKS / 2) when
                                 ((STEP = NOISE_SETUP(NOISE_SETUP'high)) or (STEP_INDEX = (STEPS'high - 2))) else
                             65_537 when (STEP.OPERATION = FRESH_READ) else SETUP_WRITE_TICKS;
    elsif (PROGRAM_ID = PAIRED_R6_STARTUP) generate
        WRITE_DWELL_TICKS <= R6_START_PROGRAM(STEP_INDEX).DWELL;
    elsif (PROGRAM_ID = NOISE_SLOW_START_REPLAY) generate
        constant READ_DWELL : positive := (ZERO_TIMING.CONTROL_TICKS / 2);
    begin
        -- M5 and M17 keep case 17's full dwells. From M10 to the M12 read, give
        -- each WRITE and READ half the ordinary dwell. After the M11 read,
        -- give back the rest of the longer live-zero interval.
        WRITE_DWELL_TICKS <= ZERO_TIMING.CONTROL_TICKS when (STEP_INDEX = NOISE_SETUP'high) else
                             ZERO_TIMING.ZERO_TICKS when (STEP_INDEX = STEPS'high) else
                             (ZERO_TIMING.ZERO_TICKS - READ_DWELL) when (STEP_INDEX = (LIVE_ZERO_INDEX + 1)) else
                             READ_DWELL when ((STEP_INDEX >= SECOND_SETUP_END_INDEX) and (STEP_INDEX <= (LIVE_ONE_INDEX + 1))) else
                             SETUP_WRITE_TICKS;
    elsif (PROGRAM_ID = ABSENT_PORT_AFTER_WRITE) generate
        -- Start the next access as soon as the bus controller completes the WRITE.
        -- Leave one full case 43 report slot after either a READ or its matched idle.
        WRITE_DWELL_TICKS <= 2048 when (READ_REQUEST = '1') else
                             SETUP_WRITE_TICKS when MARKED_STEP else 2;
    elsif ((PROGRAM_ID = R0_AFTER_RESET) or PRIMED_BUS_RUN or ABSENT_PORT_RUN) generate
        -- The 11-slot readback frame ends before the next bus operation.
        WRITE_DWELL_TICKS <= 2048;
    elsif (PROGRAM_ID = TONE_DROPOUT_C) generate
        -- From issue to issue. The read uses part of the 20 ms frame.
        -- Let the counter advance during initial volume setup to exercise a wrap.
        WRITE_DWELL_TICKS <= C_READ_TICKS when (STEP.OPERATION = RUNNING_PERIOD_WRITE) else
                             (C_FRAME_TICKS - C_READ_TICKS) when (STEP.OPERATION = FRESH_READ) else
                             C_FRAME_TICKS when (STEP.ADDRESS = x"04") else
                             1280 when ((STEP.ADDRESS = x"0A") and (STEP.DATA = x"0C")) else
                             SETUP_WRITE_TICKS;
    else generate
        -- The second R15 write starts the ramp we interrupt. The final R10 write
        -- holds fixed code 1 for comparison with the envelope in the same capture.
        -- Both noise trials start with four short setup dwells. R10 then opens A
        -- for one observation window, and the R6 comparison starts the second.
        WRITE_DWELL_TICKS <= MAX_DWELL_TICKS when ((PROGRAM_ID = NOISE_REPEAT_A) and (STEP_INDEX = STEPS'high)) else
                             RUN_AFTER_WRAP_WRITE_TICKS when ((PROGRAM_ID = RUNNING_TONE_A) and (STEP_INDEX = STEPS'high)) else
                             BYTE_GAP_TICKS when (STEP.OPERATION = FIRST_PERIOD_BYTE) else
                             BYTE_OBSERVE_TICKS when (((PROGRAM_ID = TONE_BYTE_ORDER) or (PROGRAM_ID = ENVELOPE_BYTE_ORDER)) and
                                                      (STEP.OPERATION = RUNNING_PERIOD_WRITE)) else
                             ENVELOPE_BEFORE_BYTES_TICKS when ((PROGRAM_ID = ENVELOPE_BYTE_ORDER) and (STEP.ADDRESS = x"0D")) else
                             RUN_AFTER_WRITE_TICKS when (STEP.OPERATION = RUNNING_PERIOD_WRITE) else
                             RUN_BEFORE_WRITE_TICKS when (LIVE_TONE_RUN and (STEP = ACTIVE_PAIR.ENABLE_TONES)) else
                             PAIR_TONE_TICKS when (PAIRED_TONES and (STEP = ACTIVE_PAIR.ENABLE_TONES)) else
                             PAIR_COARSE_DWELL_TICKS when PAIRED_TONES else
                             PHASE_TONE_TICKS when ((PROGRAM_ID = TONE_PHASE_A) and
                                       ((STEP_INDEX mod TONE_PHASE_TRIAL'length) = TONE_PHASE_TRIAL'high)) else
                             PHASE_LEVEL_TICKS when (PROGRAM_ID = TONE_PHASE_A) else
                             NOISE_WINDOW_TICKS when ((PROGRAM_ID = NOISE_STARTUP_A) and
                                       ((STEP.ADDRESS = x"08") or (STEP_INDEX = NOISE_SETUP'length) or (STEP_INDEX = STEPS'high))) else
                             (ZERO_TIMING.CONTROL_TICKS / 2) when ((PROGRAM_ID = NOISE_READBACK_A) and
                                       ((STEP_INDEX = SECOND_SETUP_END_INDEX) or (STEP_INDEX = LIVE_ONE_INDEX) or
                                        (STEP.OPERATION = FRESH_READ))) else
                             ZERO_TIMING.ZERO_TICKS when (ZERO_PERIOD_RUN and
                                       ((STEP_INDEX = LIVE_ZERO_INDEX) or (STEP_INDEX = STEPS'high))) else
                             ZERO_TIMING.RECOVERY_TICKS when ((PROGRAM_ID = ENVELOPE_ZERO_A) and (STEP_INDEX = LIVE_ONE_INDEX)) else
                             ZERO_TIMING.CONTROL_TICKS when (ZERO_PERIOD_RUN and
                                       ((STEP.ADDRESS = ZERO_TIMING.CONTROL_REGISTER) or (STEP_INDEX = LIVE_ONE_INDEX))) else
                             SETUP_WRITE_TICKS when ((PROGRAM_ID = NOISE_STARTUP_A) or (PROGRAM_ID = NOISE_REPEAT_A) or
                                       ZERO_PERIOD_RUN) else
                             SHAPE_DWELL_TICKS when ((PROGRAM_ID = ENVELOPE_SHAPES_A) and (STEP.ADDRESS = x"0D")) else
                             LEVEL_DWELL_TICKS when (PROGRAM_ID = ENVELOPE_SHAPES_A) else
                             MIDRAMP_TICKS when ((PROGRAM_ID = ENVELOPE_MIDRAMP_A) and (STEP_INDEX = ENVELOPE_RESTART_STEPS'high)) else
                             LEVEL_DWELL_TICKS when ((PROGRAM_ID = ENVELOPE_MIDRAMP_A) and (STEP_INDEX = STEPS'high)) else
                             ENVELOPE_DWELL_TICKS when ENVELOPE_RUN else LEVEL_DWELL_TICKS;
    end generate;

    ORDINARY_WIDTH : if (not WIDTH_COMPARISON_RUN) generate
        SHORT_WRITE <= '0';
    end generate;

    WRITE_STROBES : if ((PROGRAM_ID = WRITE_AFTER_RESELECT) or (PROGRAM_ID = ABSENT_PORT_AFTER_WRITE) or
                        (PROGRAM_ID = R10_MUTE_AT_WRAP)) generate
        signal STROBES : STROBE_POLICY;
    begin
        STROBES <= CONDITIONED_ACCESSES(STEP_INDEX).STROBES;
        ADDRESS_STROBE_ENABLE <= '1' when ((STROBES = NORMAL_ACCESS) or (STROBES = ADDRESS_ONLY)) else '0';
        WRITE_STROBE_ENABLE <= '1' when ((STROBES = NORMAL_ACCESS) or (STROBES = SKIP_ADDRESS)) else '0';
    else generate
        ADDRESS_STROBE_ENABLE <= '1';
        WRITE_STROBE_ENABLE <= '1';
    end generate;

    READ_STROBES : if (PROGRAM_ID = ABSENT_PORT_AFTER_WRITE) generate
        READ_STROBE_ENABLE <= '0' when (CONDITIONED_ACCESSES(STEP_INDEX).STROBES = STAY_INACTIVE) else '1';
    elsif (ABSENT_PORT_RUN or (PROGRAM_ID = READ_RELEASE_TIMING)) generate
        READ_STROBE_ENABLE <= '1' when (CONDITIONED_ACCESSES(STEP_INDEX).STROBES = NORMAL_ACCESS) else '0';
    else generate
        READ_STROBE_ENABLE <= '1';
    end generate;

    RECEIVE_ENABLE <= '0' when ((PROGRAM_ID = READ_RELEASE_TIMING) and (STEP.OPERATION = PRIMED_READ)) else '1';

    U_REGISTER_BUS : entity work.AY_BENCH_BUS(TESTBENCH)
        generic map (
            DELAY_READY_AT_STARTUP => (PROGRAM_ID = BUS_SURVEY),
            COMPARE_WRITE_WIDTHS   => WIDTH_COMPARISON_RUN
        )
        port map (
            CLK => CLK, RESET_N => RESET_N, START => START, READ_REQUEST => READ_REQUEST,
            REGISTER_NUMBER => STEP.ADDRESS(3 downto 0), ADDRESS_PREFIX => STEP.ADDRESS(7 downto 4),
            ADDRESS_STROBE_ENABLE => ADDRESS_STROBE_ENABLE, WRITE_STROBE_ENABLE => WRITE_STROBE_ENABLE,
            READ_STROBE_ENABLE => READ_STROBE_ENABLE, SHORT_WRITE => SHORT_WRITE, RECEIVE_ENABLE => RECEIVE_ENABLE,
            READ_HELD => READ_HELD, PRIME_READ => PRIME_READ, WRITE_DATA => STEP.DATA, DATA_IN => DATA_IN,
            READ_DATA => READ_DATA, DATA_OUT => BUS_DATA_OUT, COMMAND => BUS_COMMAND,
            HOST_DRIVE => BUS_HOST_DRIVE, TRANSFER_ENABLE_N => BUS_OE_N,
            WRITE_ENDED => WRITE_ENDED, READ_SAMPLED => READ_SAMPLED, DONE => BUS_DONE
        );

    PRIMED_COMMANDS : if (PRIMED_BUS_RUN and (PROGRAM_ID /= WRITE_AFTER_RESELECT)) generate
        signal STROBES : STROBE_POLICY;
    begin
        STROBES <= CONDITIONED_ACCESSES(STEP_INDEX).STROBES;
        -- STEP_INDEX changes while the controller is idle. Its registered
        -- HOST_DRIVE covers the entire address phase and falls while both
        -- command bits are low, one full tick before READ.
        -- An address-only transfer uses the normal transmit timing. BC1 is
        -- high only for the address latch. Both pins stay low in the data slot.
        process (all)
        begin
            COMMAND <= BUS_COMMAND;
            if ((STROBES = STAY_INACTIVE) or ((STROBES = SKIP_ADDRESS) and (BUS_HOST_DRIVE = '1'))) then
                COMMAND <= "00";
            end if;
            if ADDRESS_HISTORY_RUN then
                if (STROBES = ADDRESS_ONLY) then
                    COMMAND <= (BUS_COMMAND(0) & BUS_COMMAND(0));
                end if;
            end if;
        end process;
    else generate
        COMMAND <= BUS_COMMAND;
    end generate;
    DATA_OUT      <= BUS_DATA_OUT;
    DRIVE_REQUEST <= BUS_HOST_DRIVE;
    TRANSFER_ENABLE_N      <= BUS_OE_N;

    WRITE_MARKER : if ((PROGRAM_ID = ANALOG_WARM_RESET) or (PROGRAM_ID = TONE_PHASE_A) or PAIRED_TONES or
                       (PROGRAM_ID = ENVELOPE_BYTE_ORDER) or (PROGRAM_ID = ENVELOPE_MATCH_SWEEP) or
                       RESET_WRAP_RUN or (PROGRAM_ID = R10_MUTE_AT_WRAP)) generate
        signal WARM_RESET_MARKER : std_logic := '0';
    begin
        process (CLK, RESET_N)
        begin
            if (RESET_N = '0') then
                WARM_RESET_MARKER <= '0';
            elsif rising_edge(CLK) then
                if (SEQUENCE_STEP_ENABLE = '1') then
                    if ((STATE = ISSUE_ACCESS) and (STEP.OPERATION = WARM_RESET)) then
                        WARM_RESET_MARKER <= '1';
                    elsif (STATE = END_CONTROL_PULSE) then
                        WARM_RESET_MARKER <= '0';
                    end if;
                end if;
            end if;
        end process;
        TRIGGER <= WARM_RESET_MARKER;
    elsif (PROGRAM_ID = ENVELOPE_ZERO_A) generate
        signal ZERO_INTERVAL : std_logic;
    begin
        process (CLK, RESET_N)
        begin
            if (RESET_N = '0') then
                ZERO_INTERVAL <= '0';
            elsif rising_edge(CLK) then
                if (WRITE_ENDED = '1') then
                    if ((STEP_INDEX = LIVE_ZERO_INDEX) or (STEP_INDEX = STEPS'high)) then
                        ZERO_INTERVAL <= '1';
                    else
                        ZERO_INTERVAL <= '0';
                    end if;
                end if;
            end if;
        end process;
        TRIGGER <= (ZERO_INTERVAL and AY_RESET_N);
    elsif ((PROGRAM_ID = LEVEL_SWEEP_A) or ENVELOPE_RUN or NOISE_WRITE_RUN or
                       ZERO_PERIOD_RUN or REPORT_READ_BYTES) generate
        signal MARKER_ARMED : std_logic;
    begin
        -- Arm during the marked WRITE while BDIR holds the marker low. BDIR's
        -- falling edge starts the pulse. The counter controls only the marker width.
        process (CLK, RESET_N)
            variable ticks_remaining : natural range 0 to (WRITE_MARKER_TICKS - 1);
        begin
            if (RESET_N = '0') then
                MARKER_ARMED    <= '0';
                ticks_remaining := 0;
            elsif rising_edge(CLK) then
                if (MARKED_STEP and (BUS_COMMAND = "10")) then
                    MARKER_ARMED    <= '1';
                    ticks_remaining := (WRITE_MARKER_TICKS - 1);
                elsif (ticks_remaining /= 0) then
                    ticks_remaining := (ticks_remaining - 1);
                else
                    MARKER_ARMED <= '0';
                end if;
            end if;
        end process;
        R6_READBACK : if REPORT_READ_BYTES generate
            constant REPORT_WIDTH : positive := (11 + (12 * boolean'pos(PROGRAM_ID = PAIRED_R6_STARTUP)));
            signal REPORT_SLOTS, FRAME_TO_SEND : std_logic_vector((REPORT_WIDTH - 1) downto 0);
            signal START_REPORT : std_logic;
            signal SLOT_TICKS_LEFT : unsigned(6 downto 0);
            signal REPORT_SLOT_ENABLE : std_logic;
        begin
            -- case 49 constrains the enable driving the 23 report flip-flops to fabric.
            REPORT_SLOT_ENABLE <= '1' when ((START_REPORT = '1') or
                ((REPORT_SLOTS /= (REPORT_SLOTS'range => '0')) and
                 (std_logic_vector(SLOT_TICKS_LEFT) = (SLOT_TICKS_LEFT'range => '0')))) else '0';
            PAIRED_FRAME : if (PROGRAM_ID = PAIRED_R6_STARTUP) generate
                signal EARLY_BYTE : BUS_BYTE;
                signal ACTION : R6_REPORT_ACTION;
            begin
                ACTION <= R6_START_PROGRAM(STEP_INDEX).REPORT_ACTION;
                process (CLK, RESET_N)
                begin
                    if (RESET_N = '0') then
                        EARLY_BYTE <= (others => '0');
                    elsif rising_edge(CLK) then
                        if ((READ_SAMPLED = '1') and (ACTION = SAVE_EARLY_BYTE)) then
                            EARLY_BYTE <= READ_DATA;
                        end if;
                    end if;
                end process;
                START_REPORT <= READ_SAMPLED when (ACTION /= SAVE_EARLY_BYTE) else '0';
                -- Low bit goes out first: early frame, one low cell, late frame.
                FRAME_TO_SEND <= ("10" & READ_DATA & '1' & '0' & "10" & EARLY_BYTE & '1') when (ACTION = REPORT_BOTH_BYTES) else
                                 (x"000" & "10" & READ_DATA & '1');
            else generate
                START_REPORT <= READ_SAMPLED;
                FRAME_TO_SEND <= ("10" & READ_DATA & '1');
            end generate;
            -- One 128-tick high start, eight sampled bits LSB first, low separator,
            -- high end pulse. Even a zero byte has two visible framing pulses.
            process (CLK, RESET_N)
            begin
                if (RESET_N = '0') then
                    REPORT_SLOTS    <= (others => '0');
                    SLOT_TICKS_LEFT <= (others => '0');
                elsif rising_edge(CLK) then
                    if (REPORT_SLOT_ENABLE = '1') then
                        if (START_REPORT = '1') then
                            REPORT_SLOTS <= FRAME_TO_SEND;
                        else
                            REPORT_SLOTS <= ('0' & REPORT_SLOTS(REPORT_SLOTS'high downto 1));
                        end if;
                    end if;
                    if (START_REPORT = '1') then
                        SLOT_TICKS_LEFT <= (others => '1');
                    elsif (REPORT_SLOTS /= (REPORT_SLOTS'range => '0')) then
                        SLOT_TICKS_LEFT <= (SLOT_TICKS_LEFT - 1);
                    end if;
                end if;
            end process;
            TRIGGER <= ((MARKER_ARMED and (not BUS_COMMAND(1))) or REPORT_SLOTS(0));
        else generate
            TRIGGER <= (MARKER_ARMED and (not BUS_COMMAND(1)));
        end generate;
    elsif (PROGRAM_ID = NOISE_REPEAT_A) generate
        signal OBSERVATION_ARMED : std_logic;
    begin
        process (CLK, RESET_N)
        begin
            if (RESET_N = '0') then
                OBSERVATION_ARMED <= '0';
            elsif rising_edge(CLK) then
                if (MARKED_STEP and (BUS_COMMAND = "10")) then
                    OBSERVATION_ARMED <= '1';
                end if;
            end if;
        end process;
        TRIGGER <= (OBSERVATION_ARMED and (not BUS_COMMAND(1)) and AY_RESET_N);
    elsif (PROGRAM_ID = BUS_SURVEY) generate
        TRIGGER <= READ_SAMPLED;
    else generate
        TRIGGER <= WRITE_ENDED when ((PROGRAM_ID = TONE_A) and (STEP_INDEX = TONE_STEPS'high)) else
                   (READ_SAMPLED or FAILED);
    end generate;

    process (CLK, RESET_N)
    begin
        if (RESET_N = '0') then
            STATE              <= STARTUP;
            TICKS_LEFT         <= (RESET_TICKS - 1);
            STEP_INDEX         <= 0;
            AY_RESET_N         <= '0';
            CHIP_DESELECTED    <= '0';
            START              <= '0';
            FAILED             <= '0';
        elsif rising_edge(CLK) then
            START           <= '0';
            if (TICKS_LEFT /= 0) then
                TICKS_LEFT <= (TICKS_LEFT - 1);
            end if;
            -- Bus release and step advancement continue during a marked WRITE's dwell.
            if (SEQUENCE_STEP_ENABLE = '1') then
                case STATE is
                    when STARTUP =>
                        AY_RESET_N <= '1';
                        TICKS_LEFT <= (16 - 1);
                        STATE      <= ISSUE_ACCESS;

                    when ISSUE_ACCESS =>
                        if (STEP.OPERATION = WARM_RESET) then
                            AY_RESET_N <= '0';
                            if RESET_WRAP_RUN then
                                -- The reset-wrap dwell table includes each trial's low width.
                                TICKS_LEFT <= (WRITE_DWELL_TICKS - 1);
                            else
                                TICKS_LEFT <= (RESET_TICKS - 1);
                            end if;
                            STATE      <= END_CONTROL_PULSE;
                        elsif (STEP.OPERATION = DESELECT) then
                            CHIP_DESELECTED <= '1';
                            if HAS_SELECTED_PAUSE then
                                if (CONDITIONED_ACCESSES(STEP_INDEX).STROBES = STAY_INACTIVE) then
                                    CHIP_DESELECTED <= '0';
                                end if;
                            end if;
                            TICKS_LEFT <= (64 - 1);
                            STATE      <= END_CONTROL_PULSE;
                        else
                            START <= '1';
                            STATE <= WAIT_FOR_ACCESS;
                            if (MARKED_STEP or (PROGRAM_ID = NOISE_REPEAT_A) or REPORT_READ_BYTES) then
                                -- Reserve the programmed dwell for the write or read report.
                                TICKS_LEFT <= (WRITE_DWELL_TICKS - 1);
                            end if;
                        end if;

                    when END_CONTROL_PULSE =>
                        AY_RESET_N      <= '1';
                        CHIP_DESELECTED <= '0';
                        STEP_INDEX      <= (STEP_INDEX + 1);
                        if (PROGRAM_ID = ANALOG_WARM_RESET) then
                            -- Observe all three outputs for 10 ms after release with the bus idle.
                            TICKS_LEFT <= ((2 * LEVEL_DWELL_TICKS) - 1);
                        else
                            TICKS_LEFT <= (16 - 1);
                        end if;
                        STATE           <= ISSUE_ACCESS;

                    when WAIT_FOR_ACCESS =>
                        if (MARKED_STEP and (STEP_INDEX = STEPS'high) and (WRITE_ENDED = '1')) then
                            -- WRITE_ENDED is sampled one tick after the final WRITE edge.
                            TICKS_LEFT <= (WRITE_DWELL_TICKS - 2);
                            STATE      <= END_CAPTURE;
                        elsif (BUS_DONE = '1') then
                            if ((PROGRAM_ID /= BUS_SURVEY) and (not REPORT_READ_BYTES) and
                                (READ_REQUEST = '1') and (READ_DATA /= STEP.DATA)) then
                                FAILED     <= '1';
                                AY_RESET_N <= '0';
                                STATE      <= PARKED;
                            elsif (STEP_INDEX < STEPS'high) then
                                STEP_INDEX <= (STEP_INDEX + 1);
                                STATE      <= ISSUE_ACCESS;
                            elsif (PROGRAM_ID = TONE_A) then
                                TICKS_LEFT <= (TONE_CAPTURE_TICKS - 1);
                                STATE      <= END_CAPTURE;
                            else
                                AY_RESET_N <= '0';
                                STATE      <= PARKED;
                            end if;
                        end if;

                    when END_CAPTURE =>
                        AY_RESET_N <= '0';
                        STATE      <= PARKED;

                    when PARKED =>
                        null;
                end case;
            end if;
        end if;
    end process;
end architecture TESTBENCH;
