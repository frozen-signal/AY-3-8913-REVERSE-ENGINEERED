--------------------------------------------------------------------------------
-- File: AY_BEHAVIOR_TB.vhdl
-- Description: Exercise whole-chip register and playback behavior, including
--              tone phase, noise startup, envelope shapes and live period
--              writes.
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
use work.AY_REGISTER_NAMES.REGISTER_NAME;
use ieee.numeric_std.all;
use std.env.all;
use work.TONE_WRITE_MEASUREMENTS.all;
use work.ENVELOPE_TEST_TRACES.SHAPE_TRACE;
use work.ENVELOPE_TEST_TRACES.TRACES;

entity AY_BEHAVIOR_TB is
    generic (MODE : natural range 3 to 44 := 3; DELAYED_CLOCK : boolean := false;
             CORRUPT_R4_READ : boolean := false; R6_READ_XOR : natural range 0 to 255 := 0;
             CORE_CLK_HZ : positive := 150_000_000;
             NOISE_RELEASE_OFFSET_PS : integer := 0; CORE_FIRST_RISE_PS : natural := 0);
end entity AY_BEHAVIOR_TB;

architecture TESTBENCH of AY_BEHAVIOR_TB is
    constant TICK          : time := 69_841_280 fs;
    constant CORE_PERIOD   : time := (1 sec / CORE_CLK_HZ);
    constant TONE_PERIOD   : time := (8 * 16 * 112 * TICK);
    constant ENVELOPE_STEP : time := (8 * 16 * 256 * TICK);
    constant RESET_LENGTH  : integer_vector(3 to 44) := (16 to 32 | 40 to 41 | 44 => 32_768, others => 256);
    constant READS_R6 : boolean := ((MODE = 18) or (MODE = 40) or (MODE = 44));
    constant RESET_TRIAL_RUN : boolean := ((MODE >= 20) and (MODE <= 31));
    constant TONE_MATCH_RUN : boolean := ((MODE = 27) or (MODE = 31));
    constant RESET_WRAP_RUN : boolean := ((MODE = 29) or (MODE = 30));
    constant PAIR_PHASE_RUN : boolean := ((MODE = 22) or (MODE = 23));
    constant CHANNEL_A_RUN : boolean := ((MODE = 9) or (MODE = 10) or ((MODE >= 12) and (MODE <= 19)) or
                                         (MODE = 21) or (MODE = 26) or (MODE = 28) or (MODE = 40) or (MODE = 41) or (MODE = 44) or RESET_WRAP_RUN);
    constant RELEASED      : std_logic_vector(7 downto 0) := (others => 'Z');
    -- Ten address/WRITE pairs and one fresh R6 address precede the case 44 target sample.
    constant REPLAY_TARGET_BDIR_COUNT : positive := ((10 * 2) + 1);
    signal STIMULUS_CLK, CORE_CLK : std_logic := '0';
    signal HOST_BUS, AY_PIN_DATA, DEVICE_DATA : std_logic_vector(7 downto 0);
    signal BDIR, BC1, AY_RESET_N, AY_CS_N, TRANSFER_DIRECTION, TRANSFER_ENABLE_N, AY_CLOCK, TRIGGER : std_logic;
    signal AY_PIN_RESET_N : std_logic;
    signal DEVICE_DRIVE : std_logic;
    signal LEVEL_A, LEVEL_B, LEVEL_C : unsigned(3 downto 0);
    signal LAST_CLOCK_RISE : time := 0 ns;
    signal BUS_STROBES : natural := 0;
    signal CHECK_CAPTURE, CAPTURE_CHECKED : boolean := false;
    signal SWEEP_A_CHANGES, SWEEP_C_CHANGES : natural := 0;
    signal A_RISE_CLOCKS, C_RISE_CLOCKS : integer_vector(0 to 2) := (others => 0);
begin
    process
    begin
        if DELAYED_CLOCK then
            wait for 30 us;
        end if;
        loop
            wait for (TICK / 2);
            STIMULUS_CLK <= (not STIMULUS_CLK);
        end loop;
    end process;
    FABRIC_CLOCK : if (CORE_FIRST_RISE_PS = 0) generate
        CORE_CLK <= (not CORE_CLK) after (CORE_PERIOD / 2);
    else generate
        -- Shift only the replica's fabric clock. The command and AY CLOCK pins keep their times.
        process
        begin
            assert ((CORE_FIRST_RISE_PS * 1 ps) < CORE_PERIOD)
                report "First fabric clock rise must be within its first period" severity failure;
            wait for (CORE_FIRST_RISE_PS * 1 ps);
            loop
                CORE_CLK <= '1';
                wait for (CORE_PERIOD / 2);
                CORE_CLK <= '0';
                wait for (CORE_PERIOD / 2);
            end loop;
        end process;
    end generate;

    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => MODE)
        port map (
            STIMULUS_CLK => STIMULUS_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
            AY_RESET_N => AY_RESET_N, AY_CS_N => AY_CS_N, TRANSFER_DIRECTION => TRANSFER_DIRECTION,
            TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, AY_CLOCK => AY_CLOCK, TRIGGER => TRIGGER
        );

    NORMAL_RESET : if (NOISE_RELEASE_OFFSET_PS = 0) generate
        AY_PIN_RESET_N <= AY_RESET_N;
    end generate;

    NOISE_REPLAY_RESET : if (NOISE_RELEASE_OFFSET_PS /= 0) generate
        function IS_TARGET(window_number : positive) return boolean is
        begin
            if (MODE = 41) then
                return ((window_number <= 16) and ((window_number mod 2) = 0));
            end if;
            return ((window_number >= 2) and (window_number <= 9));
        end function;
    begin
        assert ((MODE = 40) or (MODE = 41)) report "Noise release offset requires a noise startup program" severity failure;
        process (AY_RESET_N)
            variable window_number : positive := 1;
            variable asserted_at : time := 0 ns;
        begin
            if (AY_RESET_N = '0') then
                asserted_at := now;
                if IS_TARGET(window_number) then
                    AY_PIN_RESET_N <= transport '0', '1' after ((RESET_LENGTH(MODE) * TICK) + (NOISE_RELEASE_OFFSET_PS * 1 ps));
                else
                    AY_PIN_RESET_N <= '0';
                end if;
            elsif rising_edge(AY_RESET_N) then
                if IS_TARGET(window_number) then
                    assert ((now - asserted_at) = (RESET_LENGTH(MODE) * TICK))
                        report "Host reset width changed in a noise target" severity failure;
                else
                    AY_PIN_RESET_N <= '1';
                end if;
                window_number := (window_number + 1);
            end if;
        end process;
    end generate;

    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    HOST_BUS <= transport (AY_PIN_DATA xor x"80") after 8 ns when ((MODE = 32) and CORRUPT_R4_READ and
                           (DEVICE_DRIVE = '1') and (TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else
                 (AY_PIN_DATA xor std_logic_vector(to_unsigned(R6_READ_XOR, 8))) after 8 ns when
                           (((MODE = 40) or ((MODE = 44) and (BUS_STROBES = REPLAY_TARGET_BDIR_COUNT))) and
                            (DEVICE_DRIVE = '1') and (TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else
                 AY_PIN_DATA after 8 ns when ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    assert ((MODE = 3) or (MODE = 4) or CHANNEL_A_RUN or RESET_TRIAL_RUN or (MODE = 32))
        report "Choose a supported AY chip stimulus" severity failure;
    AY_DEVICE : block
    begin
        AY_PIN_DATA <= DEVICE_DATA when (DEVICE_DRIVE = '1') else RELEASED;
        assert ((TRANSFER_DIRECTION /= '1') or (TRANSFER_ENABLE_N /= '0') or (DEVICE_DRIVE /= '1'))
            report "Host and replica both drove the AY pins" severity failure;

        U_AY8913 : entity work.AY8913(RTL)
            generic map (SYS_CLK_HZ => CORE_CLK_HZ)
            port map (
                SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N, CHIP_SELECT_N => AY_CS_N,
                BDIR => BDIR, BC1 => BC1, A8 => '1', A9_N => '0', DA_IN => AY_PIN_DATA,
                DA_OUT => DEVICE_DATA, DA_OE => DEVICE_DRIVE, LEVEL_A => LEVEL_A,
                LEVEL_B => LEVEL_B, LEVEL_C => LEVEL_C
            );
    end block;

    C_DROPOUT_GUARDS : if (MODE = 32) generate
        assert ((AY_RESET_N /= '1') or ((AY_CS_N = '0') and (LEVEL_A = x"0") and (LEVEL_B = x"0")))
            report "Unexpected selection or A/B output during case 32" severity failure;
        assert ((TRANSFER_ENABLE_N /= '0') or (TRANSFER_DIRECTION = '1') or ((BDIR = '0') and (BC1 = '1')))
            report "case 32 enabled the receiving bus driver outside a READ" severity failure;
        assert ((now = 0 ns) or (LEVEL_C = x"0") or (LEVEL_C = x"C"))
            report "Unexpected C volume in case 32" severity failure;
        process
            constant PERIODS : integer_vector(1 to 11) := (81, 60, 81, 60, 81, 60, 81, 60, 81, 60, 60);
            constant COUNT_TIME : time := (64 * TICK);
            constant EDGE_MARGIN : time := ((1 + (1_999_999_999 / CORE_CLK_HZ)) * 1 ns);
            variable writes : time_vector(1 to 17);
            variable audio : time_vector(1 to 2048);
            variable codes : integer_vector(audio'range);
            variable marker, expected : time_vector(1 to 256);
            variable n_write, n_audio, n_marker, n_expected, frame, setting, long_frames, compared : natural := 0;
            variable is_write, prior_bit, bit_value, wraps : boolean;
            variable word : std_logic_vector(10 downto 0);
            variable value : unsigned(7 downto 0);
            variable left_at, right_at, entry_at, exit_at : time;
            variable full_count : natural;
            procedure EXPECT_EDGE(stamp : time) is
            begin
                n_expected := (n_expected + 1);
                expected(n_expected) := stamp;
            end procedure;
        begin
            loop
                wait on BDIR, TRIGGER, LEVEL_C, CHECK_CAPTURE;
                exit when CHECK_CAPTURE;
                if rising_edge(BDIR) then
                    is_write := (BC1 = '0');
                    value := unsigned(AY_PIN_DATA);
                elsif (falling_edge(BDIR) and is_write) then
                    n_write := (n_write + 1);
                    writes(n_write) := now;
                    EXPECT_EDGE(now);
                    EXPECT_EDGE(now + (64 * TICK));
                    if ((n_write >= 6) and (n_write <= 16)) then
                        if CORRUPT_R4_READ then value := (value xor x"80"); end if;
                        word := ("10" & std_logic_vector(value) & '1');
                        prior_bit := false;
                        for slot in 0 to 11 loop
                            bit_value := ((slot < 11) and (word(slot) = '1'));
                            if (bit_value /= prior_bit) then EXPECT_EDGE(now + ((4082 + (128 * slot)) * TICK)); end if;
                            prior_bit := bit_value;
                        end loop;
                    end if;
                end if;
                if (TRIGGER'event and (now > 0 ns)) then
                    n_marker := (n_marker + 1);
                    marker(n_marker) := now;
                end if;
                if (LEVEL_C'event and (now > 0 ns)) then
                    n_audio := (n_audio + 1);
                    audio(n_audio) := now;
                    codes(n_audio) := to_integer(LEVEL_C);
                end if;
            end loop;
            assert ((n_write = 17) and (n_marker = n_expected) and (marker(1 to n_marker) = expected(1 to n_expected)))
                report "case 32 extra, missing or displaced marker edge" severity failure;
            frame := 1;
            setting := 81;
            for index in 2 to n_audio loop
                left_at := audio(index - 1);
                right_at := audio(index);
                if ((left_at <= writes(5)) or (right_at >= (writes(17) - (32 * TICK)))) then next; end if;
                compared := (compared + 1);
                assert ((codes(index) + codes(index - 1)) = 12) report "case 32 alternating C amplitude" severity failure;
                full_count := setting;
                if ((frame <= 11) and (right_at > writes(frame + 5))) then
                    exit_at := writes(frame + 5);
                    entry_at := (exit_at - (32 * TICK));
                    full_count := PERIODS(frame);
                    wraps := ((entry_at - left_at) > (full_count * COUNT_TIME));
                    assert ((left_at < entry_at) and (entry_at < exit_at) and
                            (wraps = ((exit_at - left_at) > (full_count * COUNT_TIME))) and
                            (wraps = (frame = 2))) report "case 32 R4 WRITE crossed the wrong comparator window" severity failure;
                    if wraps then
                        long_frames := (long_frames + 1);
                        assert ((full_count < setting) and (codes(index - 1) = 12) and (codes(index) = 0) and
                                (codes(index + 1) = 12) and
                                (abs(audio(index + 1) - left_at - (33728 * 8 * TICK)) < EDGE_MARGIN))
                            report "case 32 wrong held-high dropout or following rise" severity failure;
                        full_count := (full_count + 4096);
                    end if;
                    setting := PERIODS(frame);
                    frame := (frame + 1);
                end if;
                assert (abs(right_at - left_at - (full_count * COUNT_TIME)) < EDGE_MARGIN)
                    report "case 32 wrong C half-cycle ending at " & time'image(right_at) severity failure;
            end loop;
            assert ((compared >= 600) and (frame = 12) and (long_frames = 1))
                report "case 32 incomplete C waveform" severity failure;
            CAPTURE_CHECKED <= true;
            wait;
        end process;
    end generate;

    RESET_TRIAL_GUARDS : if RESET_TRIAL_RUN generate
        constant MARKER_EDGES : integer_vector(20 to 31) := (2, 8, 4, 4, 8, 4, 4, 34, 22, 32, 32, 34);
    begin
        assert ((AY_RESET_N /= '1') or ((AY_CS_N = '0') and (DEVICE_DRIVE = '0') and
                ((TRANSFER_ENABLE_N /= '0') or (TRANSFER_DIRECTION = '1')) and ((BC1 /= '1') or (BDIR = '1'))))
            report "Unexpected read or bus ownership in reset trial" severity failure;
        process
            variable edges_seen : natural := 0;
        begin
            wait until (rising_edge(TRIGGER) or falling_edge(TRIGGER));
            -- Let both output paths settle through their zero-delay port assignments.
            wait for 1 fs;
            edges_seen := (edges_seen + 1);
            assert ((edges_seen <= MARKER_EDGES(MODE)) and
                    (TRIGGER /= AY_RESET_N) and (AY_RESET_N'last_event = 1 fs))
                report "Extra marker or marker separated from host warm reset" severity failure;
        end process;
    end generate;

    PHASE_OBSERVATION : if ((MODE = 21) or PAIR_PHASE_RUN or (MODE >= 24)) generate
        process (AY_CLOCK)
        begin
            if rising_edge(AY_CLOCK) then
                if (LAST_CLOCK_RISE /= 0 ns) then
                    assert ((now - LAST_CLOCK_RISE) = (8 * TICK)) report "AY clock interrupted in phase trial" severity failure;
                end if;
                LAST_CLOCK_RISE <= now;
            end if;
        end process;
        process (BDIR)
        begin
            if rising_edge(BDIR) then
                if (BUS_STROBES = 0) then
                    report "E" & integer'image(MODE) & " first BDIR rise at " & time'image(now);
                end if;
                BUS_STROBES <= (BUS_STROBES + 1);
            end if;
        end process;
    end generate;

    PAIR_OUTPUT_GUARD : if (PAIR_PHASE_RUN or (MODE = 24) or (MODE = 25) or TONE_MATCH_RUN) generate
        assert ((AY_RESET_N /= '1') or ((MODE = 22) and (LEVEL_C = x"0")) or ((MODE /= 22) and (LEVEL_B = x"0")))
            report "The muted channel became audible during the tone comparison" severity failure;
    end generate;

    TONE_MATCH_CLOCK_COUNTS : if TONE_MATCH_RUN generate
        process (AY_CLOCK, LEVEL_A, LEVEL_C)
            variable clock_count : natural := 0;
        begin
            if rising_edge(AY_CLOCK) then
                clock_count := (clock_count + 1);
            end if;
            if (LEVEL_A'event and (LEVEL_A = x"F")) then
                A_RISE_CLOCKS <= (A_RISE_CLOCKS(1), A_RISE_CLOCKS(2), clock_count);
            end if;
            if (LEVEL_C'event and (LEVEL_C = x"F")) then
                C_RISE_CLOCKS <= (C_RISE_CLOCKS(1), C_RISE_CLOCKS(2), clock_count);
            end if;
        end process;
    end generate;

    MATCH_SWEEP_EDGES : if (TONE_MATCH_RUN or (MODE = 28) or RESET_WRAP_RUN) generate
        -- Count the output edges even while the main process checks the overlapping bus cycle.
        process (LEVEL_A, LEVEL_C)
        begin
            if LEVEL_A'event then
                SWEEP_A_CHANGES <= (SWEEP_A_CHANGES + 1);
            end if;
            if LEVEL_C'event then
                SWEEP_C_CHANGES <= (SWEEP_C_CHANGES + 1);
            end if;
        end process;
    end generate;

    CHANNEL_A_GUARDS : if CHANNEL_A_RUN generate
        assert ((AY_RESET_N /= '1') or ((AY_CS_N = '0') and (READS_R6 or (DEVICE_DRIVE = '0'))
                and (LEVEL_B = x"0") and (LEVEL_C = x"0")))
            report "Unexpected chip select, DA drive or B/C level in Channel A run" severity failure;
        assert ((TRANSFER_ENABLE_N /= '0') or (TRANSFER_DIRECTION = '1') or (READS_R6 and (BDIR = '0') and (BC1 = '1')))
            report "Channel A run enabled receive outside the R6 read" severity failure;
    end generate;

    GENERATOR_CHECK : if ((MODE = 14) or ((MODE >= 16) and (MODE <= 18)) or (MODE = 40) or (MODE = 41) or (MODE = 44)) generate
        U_CHECK : entity work.GENERATOR_CAPTURE_CHECK
            generic map (MODE, CORE_CLK_HZ, TICK, NOISE_RELEASE_OFFSET_PS, R6_READ_XOR)
            port map (STIMULUS_CLK, CORE_CLK, AY_RESET_N, TRIGGER, AY_CLOCK, LEVEL_A, CHECK_CAPTURE, CAPTURE_CHECKED);
    end generate;

    CHECK : process
        variable edge_time, blank_time : time;
        procedure CHECK_ISOLATED is
        begin
            assert ((AY_RESET_N = '0') and (BDIR = '0') and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
                report "Host did not release its pins and assert AY reset" severity failure;
            assert ((BC1 = '0') and (AY_CS_N = '0'))
                report "Unexpected BC1 or chip-select level" severity failure;
            if (CHANNEL_A_RUN or RESET_TRIAL_RUN or (MODE = 32)) then
                assert ((TRANSFER_DIRECTION = '0') and (TRIGGER = '0')) report "DIR or marker active in startup or parked reset" severity failure;
            end if;
        end procedure;
        procedure CHECK_TONE_BURST is
            -- Channel A rises in 400 ns units from the end of the R10 WRITE.
            constant RISE_SAMPLES : integer_vector := (
                -4, 2458, 4961, 7464, 9967, 12470, 14973, 17476, 19980, 22483,
                24986, 27489, 29992, 32495, 34999, 37502, 40005, 42508, 45011, 47514,
                50017, 52521, 55024, 57527, 60030, 62533, 65036, 67540, 70043, 72546,
                75049, 77552, 80055, 82558, 85062, 87565, 90068, 92571, 95074, 97577,
                100081, 102584, 105087, 107590, 110093, 112596, 115099, 117603, 120106, 122609,
                125112, 127615, 130118, 132622, 135125, 137628, 140131, 142634, 145137, 147640,
                150144, 152647, 155150, 157653, 160156, 162659, 165163, 167666, 170169, 172672,
                175175, 177678, 180181, 182685, 185188, 187691, 190194, 192697, 195200, 197704,
                200207, 202710, 205213, 207716, 210219, 212722, 215226, 217729, 220232, 222735,
                225238, 227741, 230245, 232748, 235251, 237754, 240257, 242760, 245263, 247767);
            constant SAMPLE_TIME : time := 400 ns;
            constant RECORD_END : time := (499_998 * SAMPLE_TIME);
            variable marker_time, rise_time, fall_time, reset_time : time;
        begin
            wait until rising_edge(TRIGGER);
            marker_time := now;
            assert ((LEVEL_A = x"F") and (LEVEL_A'last_event <= (32 * TICK)))
                report "case 4 A did not rise during the opening volume WRITE" severity failure;
            rise_time := (now - LEVEL_A'last_event);
            for pulse in RISE_SAMPLES'range loop
                -- 3 us includes the analog crossing delay and the nominal clock's
                -- accumulated drift over the 100 ms burst. Check digital cadence separately.
                assert (abs (rise_time - marker_time - (RISE_SAMPLES(pulse) * SAMPLE_TIME)) <= 3 us)
                    report "case 4 tone-burst reference rise time differs at pulse " & integer'image(pulse + 1) severity failure;
                wait on LEVEL_A, AY_RESET_N;
                assert ((AY_RESET_N = '1') and (LEVEL_A = x"0")) report "case 4 missing tone fall" severity failure;
                fall_time := now;
                if (pulse = RISE_SAMPLES'low) then
                    assert (((fall_time - marker_time) >= 481 us) and ((fall_time - marker_time) <= 483 us))
                        report "case 4 first fall missed its WRITE-end timing" severity failure;
                else
                    assert (abs (fall_time - rise_time - (TONE_PERIOD / 2)) <= (2 * CORE_PERIOD))
                        report "case 4 wrong high time" severity failure;
                end if;
                if (pulse < RISE_SAMPLES'high) then
                    wait on LEVEL_A, AY_RESET_N;
                    assert ((AY_RESET_N = '1') and (LEVEL_A = x"F") and
                            (abs (now - fall_time - (TONE_PERIOD / 2)) <= (2 * CORE_PERIOD)))
                        report "case 4 missing or mistimed next rise" severity failure;
                    rise_time := now;
                end if;
            end loop;
            wait on LEVEL_A, AY_RESET_N;
            reset_time := now;
            assert ((AY_RESET_N = '0') and (LEVEL_A = x"0") and (abs (now - marker_time - 100 ms) <= 2 us))
                report "case 4 expected reset after the 100th pulse" severity failure;
            wait for ((marker_time + RECORD_END) - now);
            CHECK_ISOLATED;
            assert ((LEVEL_A = 0) and (LEVEL_A'last_event >= (now - fall_time)) and
                    (LEVEL_B = 0) and (LEVEL_B'last_event >= RECORD_END) and
                    (LEVEL_C = 0) and (LEVEL_C'last_event >= RECORD_END) and
                    (AY_RESET_N'last_event >= (now - reset_time)) and (DEVICE_DRIVE = '0') and
                    (AY_PIN_DATA = RELEASED) and (TRIGGER = '0'))
                report "case 4 unexpected activity during the burst or parked observation" severity failure;
            report "case 4 matched all 100 tone-burst reference rises, the ending reset and silence through the last reference sample";
        end procedure;
        subtype BUS_BYTE is std_logic_vector(7 downto 0);
        procedure CHECK_NOISE_ADDRESS(address : BUS_BYTE) is
            variable start_time : time;
        begin
            wait until rising_edge(BDIR);
            start_time := now;
            assert ((BC1 = '1') and (AY_CS_N = '0') and (AY_RESET_N = '1') and
                    (TRANSFER_ENABLE_N = '0') and (TRANSFER_DIRECTION = '1') and (AY_PIN_DATA = address))
                report "Missing fresh noise-run register address" severity failure;
            wait until falling_edge(BDIR);
            assert (((now - start_time) = (8 * TICK)) and (AY_PIN_DATA = address))
                report "Noise-run address strobe changed" severity failure;
        end procedure;
        procedure CHECK_NOISE_WRITE(address, data : BUS_BYTE) is
            variable start_time : time;
        begin
            CHECK_NOISE_ADDRESS(address);
            wait until rising_edge(BDIR);
            start_time := now;
            assert ((BC1 = '0') and (TRANSFER_ENABLE_N = '0') and (TRANSFER_DIRECTION = '1') and (AY_PIN_DATA = data))
                report "Wrong noise-run WRITE at the AY pins" severity failure;
            wait until falling_edge(BDIR);
            assert (((now - start_time) = (32 * TICK)) and (AY_PIN_DATA'last_event >= (32 * TICK)) and (AY_PIN_DATA = data))
                report "Noise-run WRITE data or width changed" severity failure;
            wait for 1 fs;
            assert ((TRIGGER = '1') and (TRIGGER'last_event = 1 fs))
                report "marker did not rise at noise-run WRITE exit" severity failure;
        end procedure;
        procedure CHECK_NOISE_SETUP(period_value : BUS_BYTE) is
        begin
            CHECK_NOISE_WRITE(x"06", period_value);
            CHECK_NOISE_WRITE(x"09", x"00");
            CHECK_NOISE_WRITE(x"0A", x"00");
            CHECK_NOISE_WRITE(x"07", x"37");
            CHECK_NOISE_WRITE(x"08", x"0F");
        end procedure;
        procedure CHECK_R6_READ(expected : BUS_BYTE; read_mask : natural := R6_READ_XOR) is
            variable entry_time : time;
        begin
            CHECK_NOISE_ADDRESS(x"06");
            wait until rising_edge(BC1);
            entry_time := now;
            assert ((BDIR = '0') and (TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
                report "Host still driving at R6 READ entry" severity failure;
            wait until falling_edge(TRANSFER_ENABLE_N);
            assert ((now - entry_time) = (12 * TICK)) report "R6 receiver enable timing" severity failure;
            wait for (4 * TICK);
            assert ((AY_PIN_DATA = expected) and (DEVICE_DRIVE = '1') and
                    (HOST_BUS = (expected xor std_logic_vector(to_unsigned(read_mask, 8)))))
                report "Wrong data at the R6 read sample" severity failure;
            wait until rising_edge(TRIGGER);
            assert ((now - entry_time) = (17 * TICK)) report "R6 report start timing" severity failure;
            wait until falling_edge(BC1);
            assert (((now - entry_time) = (18 * TICK)) and (BDIR = '0') and (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0'))
                report "R6 READ width or host isolation at exit" severity failure;
            wait for 400 ns;
            assert ((TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED) and (AY_PIN_DATA = RELEASED))
                report "R6 bus release after READ" severity failure;
        end procedure;
        procedure CHECK_NOISE_START_PHASES is
        begin
            CHECK_NOISE_SETUP(x"02");
            for trial in 1 to 9 loop
                wait until falling_edge(AY_RESET_N);
                wait until rising_edge(AY_RESET_N);
                if (trial <= 8) then
                    CHECK_NOISE_SETUP(x"01");
                    CHECK_R6_READ(x"01");
                else
                    CHECK_NOISE_SETUP(x"00");
                    CHECK_R6_READ(x"00");
                end if;
            end loop;
            CHECK_NOISE_WRITE(x"06", x"01");
            CHECK_R6_READ(x"01");
            CHECK_NOISE_WRITE(x"08", x"00");
            wait until falling_edge(AY_RESET_N);
            wait for (4 * TICK);
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 114) and (LEVEL_A = x"0")) report "case 40 strobe count or final mute" severity failure;
        end procedure;
        procedure CHECK_NOISE_SLOW_START_REPLAY is
        begin
            CHECK_NOISE_SETUP(x"02");
            wait until falling_edge(AY_RESET_N);
            wait until rising_edge(AY_RESET_N);
            CHECK_NOISE_SETUP(x"01");
            CHECK_R6_READ(x"01");
            CHECK_NOISE_WRITE(x"06", x"00");
            CHECK_R6_READ(x"00", 0);
            CHECK_NOISE_WRITE(x"06", x"01");
            CHECK_R6_READ(x"01", 0);
            wait until falling_edge(AY_RESET_N);
            wait until rising_edge(AY_RESET_N);
            CHECK_NOISE_SETUP(x"00");
            wait until falling_edge(AY_RESET_N);
            wait for (4 * TICK);
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 37) and (LEVEL_A = x"0") and (AY_PIN_DATA = RELEASED))
                report "case 44 strobe count, final mute or bus release" severity failure;
        end procedure;
        procedure CHECK_NOISE_RESET_HISTORY is
            constant PRIOR_PERIOD : integer_vector(1 to 8) := (2, 1, 1, 2, 2, 1, 1, 2);
            constant TARGET_PHASE : integer_vector(1 to 8) := (0, 1, 0, 1, 1, 0, 1, 0);
            procedure CHECK_RELEASE(phase_ticks : natural) is
                variable asserted_at : time;
            begin
                wait until falling_edge(AY_RESET_N);
                asserted_at := now;
                wait until rising_edge(AY_RESET_N);
                assert ((now - asserted_at) = (32_768 * TICK)) report "case 41 warm reset width changed" severity failure;
                wait for 1 fs;
                assert ((AY_CLOCK = '0') and (AY_CLOCK'last_event = ((phase_ticks * TICK) + 1 fs)) and (LEVEL_A = x"0"))
                    report "case 41 reset release at the wrong falling-clock offset or A was active" severity failure;
            end procedure;
        begin
            for trial in PRIOR_PERIOD'range loop
                if (trial /= PRIOR_PERIOD'low) then
                    CHECK_RELEASE(0);
                end if;
                CHECK_NOISE_SETUP(std_logic_vector(to_unsigned(PRIOR_PERIOD(trial), 8)));
                CHECK_RELEASE(TARGET_PHASE(trial));
                CHECK_NOISE_SETUP(x"01");
            end loop;
            CHECK_NOISE_WRITE(x"08", x"00");
            wait until falling_edge(AY_RESET_N);
            wait for (4 * TICK);
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 162) and (LEVEL_A = x"0")) report "case 41 strobe count or final mute" severity failure;
        end procedure;
        procedure CHECK_FAST_ENVELOPE(period_value : positive) is
            constant STEP_TIME : time := (period_value * 128 * TICK);
            variable last_change : time;
        begin
            wait until (rising_edge(BDIR) and (BC1 = '1') and (HOST_BUS = x"0D"));
            wait until rising_edge(BDIR);
            assert ((BC1 = '0') and (HOST_BUS = x"0C")) report "Wrong case 19 shape" severity failure;
            wait until falling_edge(BDIR);
            wait for (4 * CORE_PERIOD);
            assert (LEVEL_A = x"0") report "case 19 control did not start at zero" severity failure;
            wait until (LEVEL_A = x"1") for (STEP_TIME + (128 * TICK));
            assert (LEVEL_A = x"1") report "case 19 control did not start stepping" severity failure;
            for step_index in 2 to 32 loop
                last_change := now;
                wait on LEVEL_A for (STEP_TIME + (2 * CORE_PERIOD));
                assert ((LEVEL_A = to_unsigned((step_index mod 16), LEVEL_A'length)) and
                        (abs ((now - last_change) - STEP_TIME) <= CORE_PERIOD) and (TRIGGER = '0'))
                    report "Wrong case 19 control level, cadence or marker" severity failure;
            end loop;
            report "case 19 replica period " & integer'image(period_value) & " matched two ramps at " &
                   time'image(STEP_TIME) & " per step";
        end procedure;
        procedure CHECK_ENVELOPE_RAMP(last_step : positive := 16) is
            variable previous_edge : time := now;
            -- The divider is free-running at each R15 write. Subsequent steps
            -- need only allow for sampling with the replica's system clock.
            variable tolerance : time := (16 * 8 * TICK);
        begin
            wait for (4 * TICK);
            assert (LEVEL_A = x"0") report "Envelope did not start at zero" severity failure;
            for step_index in 1 to last_step loop
                wait on LEVEL_A for (ENVELOPE_STEP + tolerance + CORE_PERIOD);
                assert (LEVEL_A = to_unsigned((step_index mod 16), LEVEL_A'length))
                    report "Wrong envelope level at step " & integer'image(step_index) severity failure;
                assert ((abs ((now - previous_edge) - ENVELOPE_STEP)) <= tolerance)
                    report "Wrong envelope interval at step " & integer'image(step_index) severity failure;
                if ((MODE = 12) and (step_index = 1)) then
                    report "case 12 replica first timed step " & integer'image((now - previous_edge) / 1 ns)
                        & " ns after its host marker";
                end if;
                previous_edge := now;
                tolerance := (2 * CORE_PERIOD);
            end loop;
        end procedure;
        procedure CHECK_SHAPE(shape_index : natural) is
            constant TRACE : SHAPE_TRACE := TRACES(shape_index);
            constant LAST_SLOT : natural := (90 ms / ENVELOPE_STEP);
            -- The prescaler runs freely between R15 writes.
            constant PHASE_MARGIN : time := (16 * 8 * TICK);
            variable marker_time, boundary : time;
            variable expected, previous : unsigned(3 downto 0);
        begin
            wait until rising_edge(TRIGGER);
            marker_time := now;
            wait for (4 * TICK);
            previous := unsigned(TRACE(0 to 3));
            assert (LEVEL_A = previous) report "Wrong starting level for shape " & integer'image(shape_index) severity failure;
            for slot in 1 to LAST_SLOT loop
                expected := unsigned(TRACE((4 * slot) to ((4 * slot) + 3)));
                boundary := (marker_time + (slot * ENVELOPE_STEP));
                wait on LEVEL_A for ((boundary + PHASE_MARGIN) - now);
                assert ((LEVEL_A = expected) and (LEVEL_A'event = (expected /= previous)) and
                        ((abs (now - boundary)) <= PHASE_MARGIN))
                    report "Shape " & integer'image(shape_index) & " changed or held incorrectly in slot " &
                        integer'image(slot) severity failure;
                previous := expected;
            end loop;
            -- Check the rest of the partial last slot up to the next WRITE setup.
            wait on LEVEL_A for ((marker_time + 90 ms - 4 us) - now);
            assert (not LEVEL_A'event) report "Shape changed early before the next write" severity failure;
            report "case 13 replica shape $" & to_hstring(to_unsigned(shape_index, 4)) &
                " matched slots 0 through " & integer'image(LAST_SLOT);
        end procedure;
        procedure CHECK_FIXED_LEVEL(code : natural) is
        begin
            wait until rising_edge(TRIGGER);
            wait for 4 ms;
            assert ((AY_RESET_N = '1') and (LEVEL_A = to_unsigned(code, LEVEL_A'length))
                    and (LEVEL_A'last_event >= 1 ms))
                report "Wrong or changing A level in the 3-4 ms measurement window for code " & integer'image(code)
                severity failure;
        end procedure;
        procedure CHECK_REGISTER_WRITE(address, value : natural) is
            variable pulse_at : time;
        begin
            wait until rising_edge(BDIR);
            pulse_at := now;
            assert ((BC1 = '1') and (AY_RESET_N = '1') and (TRIGGER = '0') and (TRANSFER_DIRECTION = '1') and
                    (TRANSFER_ENABLE_N = '0') and (HOST_BUS = std_logic_vector(to_unsigned(address, 8))))
                report "Wrong address, direction or reset state at " & REGISTER_NAME(address) severity failure;
            wait until falling_edge(BDIR);
            assert (((now - pulse_at) = (8 * TICK)) and (HOST_BUS'last_event >= (8 * TICK)))
                report "Wrong address strobe" severity failure;
            wait until rising_edge(BDIR);
            pulse_at := now;
            assert ((BC1 = '0') and (TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0') and
                    (HOST_BUS = std_logic_vector(to_unsigned(value, 8))))
                report "Wrong write data or bus direction at " & REGISTER_NAME(address) severity failure;
            wait until falling_edge(BDIR);
            assert (((now - pulse_at) = (32 * TICK)) and (HOST_BUS'last_event >= (32 * TICK)))
                report "Wrong write strobe" severity failure;
        end procedure;
        procedure CHECK_CHANNEL_C_DROPOUT is
            constant VALUES : integer_vector(1 to 11) := (81, 60, 81, 60, 81, 60, 81, 60, 81, 60, 60);
            constant FRAME : time := (286_364 * TICK);
            constant REPORT_SLOT : time := (128 * TICK);
            variable reset_at, previous_exit, current_exit, pulse_at, read_at, report_at : time;
            variable sampled, decoded : std_logic_vector(7 downto 0);
            procedure CHECK_MARKED_WRITE(address, value : natural; variable ended : out time) is
            begin
                CHECK_REGISTER_WRITE(address, value);
                ended := now;
                report "case 32 WRITE " & REGISTER_NAME(address) & " value " & integer'image(value) & " at " & time'image(ended);
                wait for (TICK / 2);
                assert ((TRIGGER = '1') and (TRIGGER'last_event = (TICK / 2))) report "Missing case 32 WRITE marker" severity failure;
                wait until falling_edge(TRIGGER);
                assert ((now - ended) = (64 * TICK)) report "Wrong case 32 WRITE marker width" severity failure;
            end procedure;
        begin
            CHECK_MARKED_WRITE(7, 63, current_exit);
            wait until falling_edge(AY_RESET_N);
            reset_at := now;
            wait until rising_edge(AY_RESET_N);
            assert ((now - reset_at) = (32_768 * TICK)) report "Wrong case 32 warm reset" severity failure;
            CHECK_MARKED_WRITE(5, 0, current_exit);
            CHECK_MARKED_WRITE(7, 56, current_exit);
            CHECK_MARKED_WRITE(10, 12, current_exit);
            CHECK_MARKED_WRITE(4, 81, previous_exit);
            report "case 32 baseline exit " & time'image(previous_exit);
            for frame_index in VALUES'range loop
                CHECK_MARKED_WRITE(4, VALUES(frame_index), current_exit);
                assert ((current_exit - previous_exit) = FRAME) report "case 32 R4 writes lost their cadence" severity failure;
                previous_exit := current_exit;
                wait until rising_edge(BDIR);
                pulse_at := now;
                assert ((BC1 = '1') and (HOST_BUS = x"04") and (TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0'))
                    report "case 32 read address was not R4" severity failure;
                wait until falling_edge(BDIR);
                assert ((now - pulse_at) = (8 * TICK)) report "Wrong case 32 read address width" severity failure;
                wait until rising_edge(BC1);
                read_at := now;
                assert ((BDIR = '0') and (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED))
                    report "case 32 host was not isolated at READ entry" severity failure;
                wait for (14 * TICK);
                sampled := HOST_BUS;
                assert ((DEVICE_DRIVE = '1') and (TRANSFER_ENABLE_N = '0') and
                        (AY_PIN_DATA = std_logic_vector(to_unsigned(VALUES(frame_index), 8))))
                    report "Unexpected AY reply to case 32 READ" severity failure;
                if CORRUPT_R4_READ then
                    assert (sampled = (AY_PIN_DATA xor x"80")) report "case 32 bad reply was not injected" severity failure;
                else
                    assert (sampled = AY_PIN_DATA) report "case 32 read data lost at the host" severity failure;
                end if;
                wait until rising_edge(TRIGGER);
                report_at := now;
                assert (((report_at - read_at) = (17 * TICK)) and ((report_at - current_exit) = (4082 * TICK)))
                    report "case 32 read report is at the wrong time" severity failure;
                wait for (REPORT_SLOT / 2);
                assert (TRIGGER = '1') report "case 32 read start bit missing" severity failure;
                for bit_index in 0 to 7 loop
                    wait for REPORT_SLOT;
                    decoded(bit_index) := TRIGGER;
                end loop;
                wait for REPORT_SLOT;
                assert (TRIGGER = '0') report "case 32 read separator missing" severity failure;
                wait for REPORT_SLOT;
                assert ((TRIGGER = '1') and (decoded = sampled)) report "case 32 did not report the sampled byte" severity failure;
                wait until falling_edge(TRIGGER);
                assert ((now - report_at) = (11 * REPORT_SLOT)) report "case 32 read end width changed" severity failure;
                report "case 32 frame " & integer'image(frame_index) & " R4 " & integer'image(VALUES(frame_index)) &
                       " exit " & time'image(current_exit) & " report " & time'image(report_at) & " byte " & to_hstring(decoded);
            end loop;
            CHECK_MARKED_WRITE(10, 0, current_exit);
            assert ((current_exit - previous_exit) = FRAME) report "Short case 32 final observation" severity failure;
            report "case 32 mute exit " & time'image(current_exit);
            wait until falling_edge(AY_RESET_N);
            assert ((now - current_exit) = (256 * TICK)) report "Wrong case 32 final reset time" severity failure;
            report "case 32 park " & time'image(now);
            wait for 10 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 45) and (LEVEL_C = x"0") and (AY_PIN_DATA = RELEASED))
                report "Unexpected case 32 strobe count or final output" severity failure;
        end procedure;
        procedure CHECK_ANALOG_RESET is
            constant DWELL : time := (71_591 * TICK);
            constant RESET_WIDTH : time := (32_768 * TICK);
            constant REGISTERS : integer_vector(1 to 14) := (7, 8, 9, 10, 8, 9, 10, 8, 9, 10, 7, 8, 9, 10);
            constant VALUES : integer_vector(REGISTERS'range) := (63, 15, 15, 15, 0, 0, 0, 15, 15, 15, 63, 15, 15, 15);
            type LEVEL_LIST is array (REGISTERS'range) of unsigned(11 downto 0);
            constant LEVELS : LEVEL_LIST := (x"000", x"F00", x"FF0", x"FFF", x"0FF", x"00F", x"000",
                                             x"F00", x"FF0", x"FFF", x"000", x"F00", x"FF0", x"FFF");
            variable previous_exit, reset_at : time;
            procedure CHECK_IDLE(stable_for : time) is
            begin
                assert ((BDIR = '0') and (BC1 = '0') and (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and
                        (HOST_BUS = RELEASED) and (AY_PIN_DATA = RELEASED) and
                        (BDIR'last_event >= stable_for) and (BC1'last_event >= stable_for) and
                        (TRANSFER_ENABLE_N'last_event >= stable_for) and (TRANSFER_DIRECTION'last_event >= stable_for) and
                        (HOST_BUS'last_event >= stable_for) and (AY_PIN_DATA'last_event >= stable_for))
                    report "case 20 observation window interrupted by the bus" severity failure;
            end procedure;
            procedure CHECK_LEVELS(expected : unsigned(11 downto 0); stable_for : time) is
            begin
                assert (((LEVEL_A & LEVEL_B & LEVEL_C) = expected) and (LEVEL_A'last_event >= stable_for) and
                        (LEVEL_B'last_event >= stable_for) and (LEVEL_C'last_event >= stable_for))
                    report "Wrong or changing case 20 replica output, expected ABC=" & to_hstring(expected) severity failure;
            end procedure;
        begin
            for write_index in REGISTERS'range loop
                if (write_index = 11) then
                    wait until falling_edge(AY_RESET_N);
                    reset_at := now;
                    assert ((now - previous_exit) = (DWELL - (57 * TICK))) report "Wrong pre-reset dwell" severity failure;
                    wait for TICK;
                    assert (TRIGGER = '1') report "Warm reset did not raise marker" severity failure;
                    CHECK_IDLE(1 ms);
                    wait until rising_edge(AY_RESET_N);
                    assert ((now - reset_at) = RESET_WIDTH) report "Wrong warm reset width" severity failure;
                    CHECK_LEVELS(x"000", 2 ms);
                    CHECK_IDLE(RESET_WIDTH);
                    wait for ((2 * DWELL) - (TICK / 2));
                    assert ((TRIGGER = '0') and (TRIGGER'last_event = (now - reset_at - RESET_WIDTH)))
                        report "Warm reset release did not lower marker" severity failure;
                    CHECK_LEVELS(x"000", (2 * DWELL));
                    CHECK_IDLE((2 * DWELL));
                    report "case 20 warm reset at " & time'image(reset_at) & ", width " & time'image(RESET_WIDTH) &
                           ", outputs zero throughout the released observation";
                end if;
                CHECK_REGISTER_WRITE(REGISTERS(write_index), VALUES(write_index));
                if (write_index = 11) then
                    assert ((now - reset_at) = (RESET_WIDTH + (2 * DWELL) + (57 * TICK)))
                        report "Wrong first write after warm reset" severity failure;
                elsif (write_index > 1) then
                    assert ((now - previous_exit) = DWELL) report "Wrong case 20 write spacing" severity failure;
                end if;
                previous_exit := now;
                report "case 20 WRITE " & REGISTER_NAME(REGISTERS(write_index)) & "=" &
                       integer'image(VALUES(write_index)) & " at " & time'image(now);
                wait for ((12 * TICK) + 4 ms);
                CHECK_IDLE(4 ms);
                CHECK_LEVELS(LEVELS(write_index), 4 ms);
            end loop;
            wait until falling_edge(AY_RESET_N);
            assert ((now - previous_exit) = DWELL) report "Wrong final case 20 dwell" severity failure;
            report "case 20 final reset at " & time'image(now);
            wait for 1 ms;
            CHECK_ISOLATED;
            CHECK_IDLE(1 ms);
            CHECK_LEVELS(x"000", 900 us);
            assert ((AY_RESET_N = '0') and (TRIGGER = '0') and (AY_CLOCK'last_event <= (4 * TICK)))
                report "Wrong case 20 parked state" severity failure;
        end procedure;
        procedure CHECK_TONE_PHASE is
            constant RELEASE_OFFSETS : integer_vector := (1, 3, 5, 7);
            -- Analog A crossed 2 V at these times after each R10 WRITE ended.
            constant MEASURED_RISE : time_vector := (982483 ns, 982345 ns, 982761 ns, 982623 ns);
            constant TONE_REGISTERS : integer_vector(0 to 3) := (0, 1, 7, 8);
            constant TONE_VALUES : integer_vector(0 to 3) := (112, 0, 62, 15);
            variable fixed_zero_at, high_at, reset_at, release_at, tone_at, last_edge : time;
            variable previous_level : unsigned(3 downto 0);
        begin
            for trial in RELEASE_OFFSETS'range loop
                CHECK_REGISTER_WRITE(7, 63);
                if (trial /= RELEASE_OFFSETS'low) then
                    assert ((now - tone_at) = (32_772 * TICK)) report "Wrong tone dwell between trials" severity failure;
                end if;
                CHECK_REGISTER_WRITE(8, 0);
                fixed_zero_at := now;
                wait for 1 ms;
                assert ((LEVEL_A = x"0") and (LEVEL_A'last_event >= 900 us))
                    report "Missing fixed-zero reference" severity failure;
                CHECK_REGISTER_WRITE(8, 15);
                high_at := now;
                assert ((high_at - fixed_zero_at) = (16_385 * TICK)) report "Wrong fixed-zero dwell" severity failure;
                wait for 1 ms;
                assert ((LEVEL_A = x"F") and (LEVEL_A'last_event >= 900 us))
                    report "Missing active pre-reset level" severity failure;
                wait until falling_edge(AY_RESET_N);
                reset_at := now;
                assert ((now - high_at) = ((16_385 - 57) * TICK)) report "Wrong pre-reset high dwell" severity failure;
                wait for TICK;
                assert (TRIGGER = '1') report "Warm reset did not raise marker" severity failure;
                wait until rising_edge(AY_RESET_N);
                release_at := now;
                assert (((release_at - reset_at) = (32_768 * TICK)) and
                        ((release_at - LAST_CLOCK_RISE) = (RELEASE_OFFSETS(trial) * TICK)))
                    report "Wrong reset width or release phase, got " & time'image(release_at - LAST_CLOCK_RISE) severity failure;
                assert ((LEVEL_A = x"0") and (LEVEL_A'last_event >= 2 ms) and
                        (BDIR = '0') and (BC1 = '0') and (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and
                        (HOST_BUS = RELEASED) and (AY_PIN_DATA = RELEASED) and
                        (BDIR'last_event > (release_at - reset_at)) and (BC1'last_event > (release_at - reset_at)) and
                        (TRANSFER_ENABLE_N'last_event > (release_at - reset_at)) and (HOST_BUS'last_event > (release_at - reset_at)))
                    report "Missing quiet output or bus activity through reset" severity failure;
                report "case 21 trial " & integer'image(trial + 1) & " reset at " & time'image(reset_at) &
                       ", release at " & time'image(release_at) & ", after CLOCK rise " & time'image(release_at - LAST_CLOCK_RISE);
                for write_index in TONE_REGISTERS'range loop
                    CHECK_REGISTER_WRITE(TONE_REGISTERS(write_index), TONE_VALUES(write_index));
                    assert ((now - release_at) = ((73 + (67 * write_index)) * TICK))
                        report "Post-reset WRITE schedule differs from case 4" severity failure;
                end loop;
                tone_at := now;
                wait for TICK;
                previous_level := LEVEL_A;
                assert ((previous_level = x"F") and (LEVEL_A'last_event >= TICK) and (LEVEL_A'last_event <= (33 * TICK)))
                    report "Channel A must rise during the R10 WRITE" severity failure;
                report "case 21 R10 WRITE exit at " & time'image(tone_at) & ", opening level " & to_hstring(previous_level);
                for transition in 1 to 4 loop
                    wait on LEVEL_A for ((TONE_PERIOD / 2) + (2 * CORE_PERIOD));
                    assert (LEVEL_A'event and (LEVEL_A = (not previous_level)) and (AY_RESET_N = '1') and
                            (BDIR = '0') and (BC1 = '0') and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
                        report "Missing period-112 tone edge or unexpected bus drive" severity failure;
                    if (transition = 1) then
                        assert ((LEVEL_A = x"0") and ((now - tone_at) >= 481 us) and ((now - tone_at) <= 483 us))
                            report "Expected the first fall about 482 us after the R10 WRITE" severity failure;
                    else
                        assert ((abs ((now - last_edge) - (TONE_PERIOD / 2))) <= (2 * CORE_PERIOD))
                            report "Period-112 half-cycle differs from 896 AY clocks" severity failure;
                    end if;
                    if (transition = 2) then
                        assert (((now - tone_at) <= MEASURED_RISE(trial)) and
                                ((MEASURED_RISE(trial) - (now - tone_at)) <= (8 * TICK)))
                            report "The second tone edge must precede the analog rise by less than one AY clock" severity failure;
                    end if;
                    report "case 21 tone edge " & integer'image(transition) & " reaches " & to_hstring(LEVEL_A) &
                           " after R10 exit " & time'image(now - tone_at);
                    last_edge := now;
                    previous_level := LEVEL_A;
                end loop;
            end loop;
            wait until falling_edge(AY_RESET_N);
            assert ((now - tone_at) = (32_772 * TICK)) report "Wrong final tone dwell" severity failure;
            report "case 21 park at " & time'image(now);
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 56) and (LEVEL_A = x"0") and (AY_PIN_DATA = RELEASED) and
                    (AY_CLOCK'last_event <= (4 * TICK)))
                report "Extra bus strobe or incorrect parked state" severity failure;
        end procedure;
        type REGISTER_ORDERS is array (1 to 2) of integer_vector(0 to 9);
        constant AB_REGISTERS : REGISTER_ORDERS := ((7, 8, 9, 4, 5, 0, 1, 2, 3, 7),
                                                   (7, 8, 9, 4, 5, 2, 3, 0, 1, 7));
        constant AC_REGISTERS : REGISTER_ORDERS := ((7, 8, 10, 2, 3, 0, 1, 4, 5, 7),
                                                   (7, 8, 10, 2, 3, 4, 5, 0, 1, 7));
        procedure CHECK_PAIR_PHASE(signal PARTNER_LEVEL : in unsigned(3 downto 0); constant PAIR_NAME : in string;
                                   constant REGISTERS : in REGISTER_ORDERS; constant MIXER_VALUE : in natural) is
            constant TAG : string := ("E" & integer'image(MODE));
            constant VALUES : integer_vector(0 to 9) := (63, 15, 15, 112, 0, 112, 0, 112, 0, MIXER_VALUE);
            constant EXIT_TICKS : integer_vector(0 to 9) := (73, 140, 207, 274, 341, 408, 475, 2200, 2267, 3992);
            constant OBSERVATION_TICKS : integer_vector(1 to 2) := ((71_585 - 57), 71_585);
            variable reset_at, release_at, open_at, edge_at, last_edge : time;
            variable previous_level : unsigned(3 downto 0);
        begin
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            for trial in REGISTERS'range loop
                reset_at := now;
                wait for TICK;
                assert (TRIGGER = '1') report "Missing warm reset marker" severity failure;
                wait until rising_edge(AY_RESET_N);
                release_at := now;
                wait for 1 fs;
                assert (((release_at - reset_at) = (32_768 * TICK)) and (TRIGGER = '0') and
                        (LEVEL_A = x"0") and (PARTNER_LEVEL = x"0") and (BDIR = '0') and (BC1 = '0') and
                        (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED) and (AY_PIN_DATA = RELEASED) and
                        (BDIR'last_event > (release_at - reset_at)) and (BC1'last_event > (release_at - reset_at)) and
                        (TRANSFER_ENABLE_N'last_event > (release_at - reset_at)))
                    report "Pair reset width, quiet outputs or bus isolation failed" severity failure;
                assert ((release_at - LAST_CLOCK_RISE) = (7 * TICK))
                    report "Warm reset released at the wrong CLOCK phase" severity failure;
                report TAG & " trial " & integer'image(trial) & " reset at " & time'image(reset_at) &
                       ", release at " & time'image(release_at) & ", after CLOCK rise " & time'image(release_at - LAST_CLOCK_RISE);
                for write_index in VALUES'range loop
                    CHECK_REGISTER_WRITE(REGISTERS(trial)(write_index), VALUES(write_index));
                    assert ((now - release_at) = (EXIT_TICKS(write_index) * TICK))
                        report "Pair WRITE exit changed at slot " & integer'image(write_index) severity failure;
                    case write_index is
                        when 0 =>
                            assert ((LEVEL_A & PARTNER_LEVEL) = x"00") report "Missing initial fixed zero" severity failure;
                        when 1 =>
                            assert ((LEVEL_A & PARTNER_LEVEL) = x"F0") report "Missing A-only volume reference" severity failure;
                        when 2 to 8 =>
                            assert ((LEVEL_A & PARTNER_LEVEL) = x"FF") report "Both outputs should be fixed high" severity failure;
                        when others => null;
                    end case;
                    report TAG & " " & REGISTER_NAME(REGISTERS(trial)(write_index)) & " WRITE exit at " & time'image(now);
                end loop;
                open_at := now;
                wait for TICK;
                previous_level := LEVEL_A;
                assert ((PARTNER_LEVEL = previous_level) and ((previous_level = x"0") or (previous_level = x"F")))
                    report "The two channels did not open together at a valid tone level" severity failure;
                report TAG & " common R7 exit at " & time'image(open_at) & ", opening " & PAIR_NAME & " " &
                       to_hstring(LEVEL_A & PARTNER_LEVEL);
                for transition in 1 to 10 loop
                    wait on LEVEL_A, PARTNER_LEVEL for ((TONE_PERIOD / 2) + (2 * CORE_PERIOD));
                    edge_at := now;
                    wait for 1 fs;
                    assert ((LEVEL_A'last_event = 1 fs) and (PARTNER_LEVEL'last_event = 1 fs) and
                            (LEVEL_A = (not previous_level)) and (PARTNER_LEVEL = LEVEL_A) and (AY_RESET_N = '1') and
                            (BDIR = '0') and (BC1 = '0') and (TRANSFER_ENABLE_N = '1') and (AY_PIN_DATA = RELEASED))
                        report "Expected a paired tone edge with the bus released" severity failure;
                    if (transition = 1) then
                        assert ((abs ((edge_at - release_at) - (TONE_PERIOD / 2))) <= (8 * TICK))
                            report "First tone edge outside the expected reset-to-match interval" severity failure;
                    else
                        assert ((abs ((edge_at - last_edge) - (TONE_PERIOD / 2))) <= (2 * CORE_PERIOD))
                            report "Tone half-cycle differs from 896 clocks" severity failure;
                    end if;
                    report TAG & " common tone edge " & integer'image(transition) & " reaches " & to_hstring(LEVEL_A & PARTNER_LEVEL) &
                           " after R7 exit " & time'image(edge_at - open_at);
                    last_edge := edge_at;
                    previous_level := LEVEL_A;
                end loop;
                wait on LEVEL_A, PARTNER_LEVEL, AY_RESET_N for (TONE_PERIOD / 2);
                assert (falling_edge(AY_RESET_N) and ((now - open_at) = (OBSERVATION_TICKS(trial) * TICK)) and
                        (LEVEL_A'last_event >= (now - last_edge)) and (PARTNER_LEVEL'last_event >= (now - last_edge)) and
                        (BDIR'last_event >= (now - open_at)))
                    report "Extra tone or bus edge, or wrong end of tone observation" severity failure;
            end loop;
            report TAG & " park at " & time'image(now);
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 42) and ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and
                    (AY_PIN_DATA = RELEASED) and (AY_CLOCK'last_event <= (4 * TICK)))
                report "Extra bus access or incorrect park after tone comparison" severity failure;
        end procedure;
        constant TONE_COUNT_INTERVAL : time := (64 * TICK); -- eight AY clocks
        procedure CHECK_RUNNING_SETUP(variable reset_at, release_at, open_at, baseline_at : out time) is
            constant SETUP_VALUES : integer_vector(0 to 9) := (63, 15, 15, 112, 0, 112, 0, 112, 0, 58);
            variable edge_at : time;
            variable previous_level : unsigned(3 downto 0);
        begin
            reset_at := now;
            wait for TICK;
            assert (TRIGGER = '1') report "Missing warm reset marker in running tone trial" severity failure;
            wait until rising_edge(AY_RESET_N);
            release_at := now;
            wait for 1 fs;
            assert (((release_at - reset_at) = (32_768 * TICK)) and
                    ((release_at - LAST_CLOCK_RISE) = (7 * TICK)) and (TRIGGER = '0') and
                    ((LEVEL_A & LEVEL_C) = x"00") and (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and
                    (AY_PIN_DATA = RELEASED) and (BDIR'last_event > (release_at - reset_at)))
                report "Running tone reset width, CLOCK phase or isolation changed" severity failure;
            for slot in SETUP_VALUES'range loop
                CHECK_REGISTER_WRITE(AC_REGISTERS(1)(slot), SETUP_VALUES(slot));
                if (slot = 1) then
                    assert ((LEVEL_A & LEVEL_C) = x"F0") report "Missing A setup reference" severity failure;
                elsif (slot = 2) then
                    assert ((LEVEL_A & LEVEL_C) = x"FF") report "Missing C setup reference" severity failure;
                end if;
            end loop;
            open_at := now;
            assert ((open_at - release_at) = (3992 * TICK)) report "Running tone mixer schedule changed" severity failure;
            wait for TICK;
            previous_level := LEVEL_A;
            assert ((LEVEL_C = LEVEL_A) and ((LEVEL_A = x"0") or (LEVEL_A = x"F")))
                report "A and C did not open together" severity failure;
            for transition in 1 to 3 loop
                wait on LEVEL_A, LEVEL_C;
                edge_at := now;
                wait for 1 fs;
                assert ((LEVEL_C'last_event = 1 fs) and (LEVEL_A'last_event = 1 fs) and
                        (LEVEL_A = (not previous_level)) and (LEVEL_C = LEVEL_A))
                    report "A and C lost phase before the live write" severity failure;
                if (transition > 1) then
                    assert ((abs ((edge_at - baseline_at) - (112 * TONE_COUNT_INTERVAL))) <= (2 * CORE_PERIOD))
                        report "Wrong running tone baseline cadence" severity failure;
                end if;
                previous_level := LEVEL_A;
                baseline_at := edge_at;
            end loop;
        end procedure;
        procedure CHECK_RUNNING_PERIOD is
            constant PERIODS : integer_vector(1 to 4) := (112, 80, 160, 32);
            constant COUNTS_TO_FIRST_MATCH : integer_vector(1 to 4) := (112, 80, 160, (4096 + 32));
            variable reset_at, release_at, open_at, baseline_at, write_at, edge_at : time;
            variable next_a, next_c, dwell : time;
            variable previous_a, previous_c : unsigned(3 downto 0);
            variable a_edges, c_edges : natural;
        begin
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            for trial in PERIODS'range loop
                CHECK_RUNNING_SETUP(reset_at, release_at, open_at, baseline_at);
                CHECK_REGISTER_WRITE(0, PERIODS(trial));
                write_at := now;
                assert (((write_at - open_at) = (21_085 * TICK)) and
                        (LEVEL_A'last_event >= (write_at - baseline_at)) and (LEVEL_C'last_event >= (write_at - baseline_at)))
                    report "case 24 changed the timing or level at the live R0 write" severity failure;
                report "case 24 trial " & integer'image(trial) & " reset " & time'image(reset_at) & " release " &
                       time'image(release_at) & " R7 " & time'image(open_at) & " preceding edge " & time'image(baseline_at) &
                       " R0=" & integer'image(PERIODS(trial)) & " WRITE exit " & time'image(write_at);
                next_a := (baseline_at + (COUNTS_TO_FIRST_MATCH(trial) * TONE_COUNT_INTERVAL));
                next_c := (baseline_at + (112 * TONE_COUNT_INTERVAL));
                previous_a := LEVEL_A;
                previous_c := LEVEL_C;
                a_edges := 0;
                c_edges := 0;
                loop
                    wait on LEVEL_A, LEVEL_C, AY_RESET_N;
                    edge_at := now;
                    exit when falling_edge(AY_RESET_N);
                    wait for 1 fs;
                    if (LEVEL_A'last_event = 1 fs) then
                        assert (((abs (edge_at - next_a)) <= (2 * CORE_PERIOD)) and (LEVEL_A = (not previous_a)))
                            report "case 24 A edge at " & time'image(edge_at) & " expected " & time'image(next_a) severity failure;
                        a_edges := (a_edges + 1);
                        if (a_edges = 1) then
                            report "case 24 first A " & to_hstring(LEVEL_A) & " after R0 " & time'image(edge_at - write_at);
                        end if;
                        previous_a := LEVEL_A;
                        next_a := (next_a + (PERIODS(trial) * TONE_COUNT_INTERVAL));
                    end if;
                    if (LEVEL_C'last_event = 1 fs) then
                        assert (((abs (edge_at - next_c)) <= (2 * CORE_PERIOD)) and (LEVEL_C = (not previous_c)))
                            report "The case 24 reference tone lost phase or cadence" severity failure;
                        c_edges := (c_edges + 1);
                        if (c_edges = 1) then
                            report "case 24 first C " & to_hstring(LEVEL_C) & " after R0 " & time'image(edge_at - write_at);
                        end if;
                        previous_c := LEVEL_C;
                        next_c := (next_c + (112 * TONE_COUNT_INTERVAL));
                    end if;
                end loop;
                dwell := ((32_772 - 57) * TICK); -- reset follows the preceding launch dwell
                if (trial = PERIODS'high) then
                    dwell := (294_912 * TICK); -- final dwell starts at write exit
                end if;
                assert (((now - write_at) = dwell) and (BDIR'last_event >= dwell) and (next_a >= now) and
                        (next_c >= now) and (a_edges >= 3) and (c_edges >= 4) and (TRANSFER_ENABLE_N = '1') and
                        (TRANSFER_DIRECTION = '0') and (AY_PIN_DATA = RELEASED))
                    report "case 24 observation ended early or the bus did not remain idle" severity failure;
                report "case 24 trial end " & time'image(now) & " A edges " & integer'image(a_edges) &
                       " C edges " & integer'image(c_edges);
            end loop;
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 90) and ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and
                    (AY_PIN_DATA = RELEASED) and (AY_CLOCK'last_event <= (4 * TICK)))
                report "Incorrect case 24 bus count or final park" severity failure;
        end procedure;
        procedure CHECK_TONE_BYTE_ORDER is
            constant INTERMEDIATE_PERIOD : integer_vector(1 to 2) := (80, 368);
            constant GAP_A_EDGES : integer_vector(1 to 2) := (1, 0);
            constant FINAL_PERIOD : positive := 336;
            constant BYTE_GAP : time := (6144 * TICK);
            variable reset_at, release_at, open_at, baseline_at, first_at, second_at, end_at : time;
            variable next_a, next_c, last_a, last_c : time;
            variable previous_a, previous_c : unsigned(3 downto 0);
            variable a_edges, c_edges : natural;

            procedure CHECK_EDGES(until_at, write_at : time; period_a : positive) is
                variable edge_at : time;
            begin
                a_edges := 0;
                c_edges := 0;
                while (now < until_at) loop
                    wait on LEVEL_A, LEVEL_C for (until_at - now);
                    edge_at := now;
                    exit when (edge_at = until_at);
                    wait for 1 fs;
                    if (LEVEL_A'last_event = 1 fs) then
                        assert (((abs (edge_at - next_a)) <= (2 * CORE_PERIOD)) and (LEVEL_A = (not previous_a)))
                            report "case 25 unexpected A edge at " & time'image(edge_at) & " expected " & time'image(next_a) severity failure;
                        if (a_edges = 0) then
                            report "case 25 first A " & to_hstring(LEVEL_A) & " after write " & time'image(edge_at - write_at);
                        end if;
                        a_edges := (a_edges + 1);
                        previous_a := LEVEL_A;
                        last_a := edge_at;
                        next_a := (next_a + (period_a * TONE_COUNT_INTERVAL));
                    end if;
                    if (LEVEL_C'last_event = 1 fs) then
                        assert (((abs (edge_at - next_c)) <= (2 * CORE_PERIOD)) and (LEVEL_C = (not previous_c)))
                            report "case 25 reference C changed phase or cadence" severity failure;
                        if (c_edges = 0) then
                            report "case 25 first C " & to_hstring(LEVEL_C) & " after write " & time'image(edge_at - write_at);
                        end if;
                        c_edges := (c_edges + 1);
                        previous_c := LEVEL_C;
                        last_c := edge_at;
                        next_c := (next_c + (112 * TONE_COUNT_INTERVAL));
                    end if;
                end loop;
                assert ((next_a > until_at) and (next_c > until_at)) report "case 25 missing tone edge" severity failure;
            end procedure;
        begin
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            for trial in INTERMEDIATE_PERIOD'range loop
                CHECK_RUNNING_SETUP(reset_at, release_at, open_at, baseline_at);
                if (trial = 1) then
                    CHECK_REGISTER_WRITE(0, 80);
                else
                    CHECK_REGISTER_WRITE(1, 1);
                end if;
                first_at := now;
                assert (((first_at - open_at) = (21_085 * TICK)) and (LEVEL_A'last_event = (first_at - baseline_at)) and
                        (LEVEL_C'last_event = (first_at - baseline_at))) report "case 25 first write misses the baseline phase" severity failure;
                report "case 25 trial " & integer'image(trial) & " reset " & time'image(reset_at) & " release " & time'image(release_at) &
                       " R7 " & time'image(open_at) & " first WRITE exit " & time'image(first_at);
                previous_a := LEVEL_A;
                previous_c := LEVEL_C;
                last_a := baseline_at;
                last_c := baseline_at;
                next_a := (baseline_at + (INTERMEDIATE_PERIOD(trial) * TONE_COUNT_INTERVAL));
                next_c := (baseline_at + (112 * TONE_COUNT_INTERVAL));
                -- Leave enough time to check both address and data strobes of the second write.
                CHECK_EDGES((first_at + BYTE_GAP - (68 * TICK)), first_at, INTERMEDIATE_PERIOD(trial));
                assert ((a_edges = GAP_A_EDGES(trial)) and (c_edges = 1)) report "case 25 incorrect edge count between writes" severity failure;
                if (trial = 1) then
                    CHECK_REGISTER_WRITE(1, 1);
                    next_a := (baseline_at + ((80 + FINAL_PERIOD) * TONE_COUNT_INTERVAL));
                else
                    CHECK_REGISTER_WRITE(0, 80);
                    next_a := (baseline_at + (FINAL_PERIOD * TONE_COUNT_INTERVAL));
                end if;
                second_at := now;
                assert (((second_at - first_at) = BYTE_GAP) and (LEVEL_A'last_event = (second_at - last_a)) and
                        (LEVEL_C'last_event = (second_at - last_c))) report "case 25 second write spacing or tone state changed" severity failure;
                report "case 25 second WRITE exit " & time'image(second_at);
                end_at := (second_at + (98_308 * TICK));
                if (trial = 1) then
                    end_at := (end_at - (57 * TICK)); -- next warm reset is issued before the next write would end
                end if;
                CHECK_EDGES((end_at - TICK), second_at, FINAL_PERIOD);
                wait until falling_edge(AY_RESET_N);
                assert ((now = end_at) and (BDIR'last_event >= (end_at - second_at)) and
                        (a_edges >= 4) and (c_edges >= 13) and (next_a > now) and (next_c > now) and
                        (LEVEL_A'last_event = (end_at - last_a)) and (LEVEL_C'last_event = (end_at - last_c)) and
                        (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (AY_PIN_DATA = RELEASED))
                    report "case 25 post-write waveform, bus isolation or reset changed" severity failure;
                report "case 25 trial end " & time'image(now) & " A edges " & integer'image(a_edges) & " C edges " & integer'image(c_edges);
            end loop;
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 50) and ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and
                    (AY_PIN_DATA = RELEASED) and (AY_CLOCK'last_event <= (4 * TICK)))
                report "Incorrect case 25 bus count or final park" severity failure;
        end procedure;
        procedure CHECK_TONE_MATCH_SWEEP(constant TRIAL_OFFSETS : integer_vector) is
            constant OFFSETS : integer_vector(1 to TRIAL_OFFSETS'length) := TRIAL_OFFSETS;
            constant CASE_NAME : string := ("E" & integer'image(MODE));
            constant A_HALF : time := (160 * TONE_COUNT_INTERVAL);
            constant C_HALF : time := (112 * TONE_COUNT_INTERVAL);
            variable reset_at, release_at, open_at, baseline_at, entry_at, exit_at : time;
            variable target_at, first_c, first_a, next_a, next_c, edge_at, dwell : time;
            variable baseline_a, baseline_c : natural;
            variable before_level : unsigned(3 downto 0);
            variable old_match : boolean;
            variable a_edges, c_edges : natural;
            variable observed : TONE_WRITE_TRIAL;
            variable a_span, a_following, c_span, c_following : natural;
            variable mismatches : natural := 0;
        begin
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            for trial in OFFSETS'range loop
                CHECK_RUNNING_SETUP(reset_at, release_at, open_at, baseline_at);
                before_level := LEVEL_A;
                assert (before_level = x"0")
                    report CASE_NAME & " expected a rising edge for the target match" severity failure;
                baseline_a := SWEEP_A_CHANGES;
                baseline_c := SWEEP_C_CHANGES;
                target_at := (baseline_at + C_HALF);
                CHECK_REGISTER_WRITE(0, 160);
                exit_at := now;
                entry_at := (exit_at - (32 * TICK));
                wait for 1 fs;
                assert (((entry_at - open_at) = ((24_681 + OFFSETS(trial)) * TICK)) and
                        ((exit_at - LAST_CLOCK_RISE) = ((OFFSETS(trial) mod 8) * TICK)) and
                        (BUS_STROBES = (2 + (22 * trial))))
                    report CASE_NAME & " R0 launch, AY clock phase or strobe count changed" severity failure;

                wait for ((target_at + 60 us) - now);
                first_c := (now - LEVEL_C'last_event);
                assert (((abs (first_c - target_at)) <= (2 * CORE_PERIOD)) and
                        (LEVEL_C = (not before_level)) and (SWEEP_C_CHANGES = (baseline_c + 1)))
                    report CASE_NAME & " C missed the reference match" severity failure;
                old_match := (LEVEL_A = LEVEL_C);
                if old_match then
                    first_a := (now - LEVEL_A'last_event);
                    assert ((abs (first_a - first_c)) <= (2 * CORE_PERIOD))
                        report CASE_NAME & " A kept the old match at the wrong time" severity failure;
                else
                    assert ((LEVEL_A = before_level) and (SWEEP_A_CHANGES = baseline_a))
                        report CASE_NAME & " unexpected A transition before its delayed match" severity failure;
                    wait on LEVEL_A, AY_RESET_N;
                    first_a := now;
                    wait for 1 fs;
                    assert ((abs ((first_a - first_c) - (48 * TONE_COUNT_INTERVAL))) <= (2 * CORE_PERIOD))
                        report CASE_NAME & " A missed the continued count to 160" severity failure;
                end if;
                assert ((AY_RESET_N = '1') and (LEVEL_A = LEVEL_C) and (SWEEP_A_CHANGES = (baseline_a + 1)))
                    report CASE_NAME & " unexpected A edge during the comparison" severity failure;
                report CASE_NAME & " trial " & integer'image(trial) & " ticks " & integer'image(OFFSETS(trial)) &
                       " release " & time'image(release_at) & " R7 " & time'image(open_at) &
                       " R0 entry " & time'image(entry_at) & " R0 exit " & time'image(exit_at) &
                       " C " & time'image(first_c) & " A " & time'image(first_a) &
                       " old match " & boolean'image(old_match);

                next_c := (first_c + C_HALF);
                next_a := (first_a + A_HALF);
                a_edges := 1;
                c_edges := 1;
                loop
                    wait on LEVEL_A, LEVEL_C, AY_RESET_N;
                    edge_at := now;
                    exit when falling_edge(AY_RESET_N);
                    wait for 1 fs;
                    if (LEVEL_A'last_event = 1 fs) then
                        assert ((abs (edge_at - next_a)) <= (2 * CORE_PERIOD))
                            report CASE_NAME & " final A cadence changed" severity failure;
                        next_a := (next_a + A_HALF);
                        a_edges := (a_edges + 1);
                    end if;
                    if (LEVEL_C'last_event = 1 fs) then
                        assert ((abs (edge_at - next_c)) <= (2 * CORE_PERIOD))
                            report CASE_NAME & " reference C cadence changed" severity failure;
                        next_c := (next_c + C_HALF);
                        c_edges := (c_edges + 1);
                    end if;
                end loop;
                dwell := ((24_576 - OFFSETS(trial)) * TICK);
                if (trial < OFFSETS'high) then
                    dwell := (dwell - (57 * TICK));
                end if;
                assert (((now - exit_at) = dwell) and (BDIR'last_event >= dwell) and
                        (next_a >= now) and (next_c >= now) and (a_edges = 3) and (c_edges = 4) and
                        (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (AY_PIN_DATA = RELEASED))
                    report CASE_NAME & " observation, reset schedule or bus isolation changed" severity failure;

                a_span := (A_RISE_CLOCKS(1) - A_RISE_CLOCKS(0));
                a_following := (A_RISE_CLOCKS(2) - A_RISE_CLOCKS(1));
                c_span := (C_RISE_CLOCKS(1) - C_RISE_CLOCKS(0));
                c_following := (C_RISE_CLOCKS(2) - C_RISE_CLOCKS(1));
                report CASE_NAME & " rise counts trial " & integer'image(trial) &
                    " offset " & integer'image(OFFSETS(trial)) & " A " & integer'image(a_span) &
                    " " & integer'image(a_following) & " C " & integer'image(c_span) & " " & integer'image(c_following);
                observed := (OFFSETS(trial), a_span, a_following, c_span, c_following);
                for capture in TONE_WRITE_RECORDING loop
                    if ((MODE = 27) = (capture = OFFSET_SWEEP_A_AND_C)) then
                        if (capture = REPEATED_OFFSETS_A_ONLY) then
                            observed.c_across_write := UNMEASURED;
                            observed.c_following := UNMEASURED;
                        else
                            observed.c_across_write := c_span;
                            observed.c_following := c_following;
                        end if;
                        if (observed /= MEASURED_TONE_WRITES(capture, trial)) then
                            mismatches := (mismatches + 1);
                            report "NEW FAILURE " & TONE_WRITE_RECORDING'image(capture) & " trial " & integer'image(trial) &
                                   " measured offset/A/C " & integer'image(MEASURED_TONE_WRITES(capture, trial).write_offset_ticks) & " " &
                                   integer'image(MEASURED_TONE_WRITES(capture, trial).a_across_write) & " " & integer'image(MEASURED_TONE_WRITES(capture, trial).a_following) &
                                   " " & integer'image(MEASURED_TONE_WRITES(capture, trial).c_across_write) & " " & integer'image(MEASURED_TONE_WRITES(capture, trial).c_following) &
                                   ", observed " & integer'image(observed.write_offset_ticks) & " " & integer'image(a_span) & " " &
                                   integer'image(a_following) & " " & integer'image(observed.c_across_write) & " " & integer'image(observed.c_following)
                                   severity warning;
                        end if;
                    end if;
                end loop;
            end loop;
            assert (mismatches = 0) report CASE_NAME & " trials differing from the chip: " &
                integer'image(mismatches) severity failure;
            report CASE_NAME & " final reset " & time'image(now);
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = (2 + (22 * OFFSETS'length))) and ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and
                    (AY_PIN_DATA = RELEASED) and (AY_CLOCK'last_event <= (4 * TICK)))
                report CASE_NAME & " bus count or final park changed" severity failure;
        end procedure;
        procedure CHECK_ENVELOPE_LEVEL(code : natural; expected_at, tolerance : time; variable level_at : out time) is
        begin
            wait on LEVEL_A, AY_RESET_N for ((expected_at + tolerance) - now);
            assert ((AY_RESET_N = '1') and LEVEL_A'event and (LEVEL_A = to_unsigned(code, LEVEL_A'length)) and
                    ((abs (now - expected_at)) <= tolerance))
                report "Expected envelope level " & integer'image(code) & " at " & time'image(expected_at) &
                       ", observed " & to_hstring(LEVEL_A) & " at " & time'image(now) severity failure;
            level_at := now;
        end procedure;

        -- Start the same repeating rising shape and check all 16 steps through the first wrap.
        procedure CHECK_ENVELOPE_SETUP(period_value, shape_strobe : positive;
                                       variable release_at, shape_at, wrap_at : out time) is
            constant SETUP_REGISTERS : integer_vector(0 to 6) := (11, 12, 7, 9, 10, 8, 13);
            constant SETUP_VALUES : integer_vector(0 to 6) := (period_value, 0, 63, 0, 0, 16, 12);
            constant SPACING : time := (period_value * 128 * TICK);
            variable reset_at, level_at : time;
        begin
            reset_at := now;
            wait for TICK;
            assert (TRIGGER = '1') report "Missing envelope warm reset marker" severity failure;
            wait until rising_edge(AY_RESET_N);
            release_at := now;
            wait for 1 fs;
            assert (((release_at - reset_at) = (32_768 * TICK)) and ((release_at - LAST_CLOCK_RISE) = (7 * TICK)) and
                    (TRIGGER = '0') and ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and
                    (BDIR'last_event > (release_at - reset_at)) and (TRANSFER_ENABLE_N = '1') and (AY_PIN_DATA = RELEASED))
                report "Envelope warm reset width, phase or isolation changed" severity failure;
            for slot in SETUP_VALUES'range loop
                CHECK_REGISTER_WRITE(SETUP_REGISTERS(slot), SETUP_VALUES(slot));
            end loop;
            shape_at := now;
            assert (((shape_at - release_at) = (475 * TICK)) and (BUS_STROBES = shape_strobe))
                report "R15 setup timing or strobe count changed" severity failure;
            wait for TICK;
            assert (LEVEL_A = x"0") report "Rising envelope did not start at zero" severity failure;
            CHECK_ENVELOPE_LEVEL(1, (shape_at + SPACING), (128 * TICK), level_at);
            for step in 2 to 16 loop
                CHECK_ENVELOPE_LEVEL((step mod 16), (level_at + SPACING), (2 * CORE_PERIOD), level_at);
            end loop;
            wrap_at := level_at;
        end procedure;

        procedure CHECK_ENVELOPE_BYTE_ORDER is
            -- The envelope advances once for every two period matches.
            constant COUNT_INTERVAL : time := (64 * TICK);
            constant BASELINE_STEP : time := (2 * 96 * COUNT_INTERVAL);
            constant FINAL_STEP : time := (2 * 320 * COUNT_INTERVAL);
            variable reset_at, release_at, shape_at, wrap_at, first_at, second_at, end_at : time;
            variable level_at, next_at : time;
            variable first_post_code : positive;

            procedure CHECK_LEVEL_AT(code : natural; expected_at, tolerance : time) is
            begin
                CHECK_ENVELOPE_LEVEL(code, expected_at, tolerance, level_at);
            end procedure;
        begin
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            for trial in 1 to 2 loop
                reset_at := now;
                CHECK_ENVELOPE_SETUP(96, (16 + (18 * (trial - 1))), release_at, shape_at, wrap_at);
                level_at := wrap_at;
                if (trial = 1) then
                    CHECK_REGISTER_WRITE(11, 64);
                else
                    CHECK_REGISTER_WRITE(12, 1);
                end if;
                first_at := now;
                assert (((first_at - shape_at) = (204_314 * TICK)) and (LEVEL_A'last_event = (first_at - wrap_at)))
                    report "case 26 first write missed the zero slot after the wrap" severity failure;
                report "case 26 trial " & integer'image(trial) & " reset " & time'image(reset_at) & " release " & time'image(release_at) &
                       " R15 " & time'image(shape_at) & " wrap " & time'image(wrap_at) & " first WRITE exit " & time'image(first_at);
                if (trial = 1) then
                    -- The first match since the wrap used 96; the second now uses 64.
                    CHECK_LEVEL_AT(1, (wrap_at + (BASELINE_STEP / 2) + (64 * COUNT_INTERVAL)), (2 * CORE_PERIOD));
                    report "case 26 gap code 1 after first write " & time'image(level_at - first_at);
                    CHECK_REGISTER_WRITE(12, 1);
                    next_at := (level_at + FINAL_STEP);
                    first_post_code := 2;
                else
                    CHECK_REGISTER_WRITE(11, 64);
                    -- The lengthened intermediate period never matches. The second match uses 320.
                    next_at := (wrap_at + ((96 + 320) * COUNT_INTERVAL));
                    first_post_code := 1;
                end if;
                second_at := now;
                assert (((second_at - first_at) = (6144 * TICK)) and (LEVEL_A'last_event = (second_at - level_at)) and
                        (BUS_STROBES = (20 + (18 * (trial - 1)))))
                    report "case 26 second write spacing, strobe count or intervening level changed" severity failure;
                report "case 26 second WRITE exit " & time'image(second_at) & " level " & to_hstring(LEVEL_A);
                for code in first_post_code to 3 loop
                    CHECK_LEVEL_AT(code, next_at, (2 * CORE_PERIOD));
                    report "case 26 post code " & integer'image(code) & " after second write " & time'image(level_at - second_at);
                    next_at := (next_at + FINAL_STEP);
                end loop;
                end_at := (second_at + (98_308 * TICK));
                if (trial = 1) then
                    end_at := (end_at - (57 * TICK)); -- the next warm reset follows the preceding launch dwell
                end if;
                wait until falling_edge(AY_RESET_N);
                assert ((now = end_at) and (LEVEL_A'last_event = (end_at - level_at)) and (next_at > end_at) and
                        (BDIR'last_event >= (end_at - second_at)) and (TRANSFER_ENABLE_N = '1') and
                        (TRANSFER_DIRECTION = '0') and (AY_PIN_DATA = RELEASED))
                    report "case 26 post-write observation or isolation changed" severity failure;
                report "case 26 trial end " & time'image(now);
            end loop;
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 38) and ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and
                    (AY_PIN_DATA = RELEASED) and (AY_CLOCK'last_event <= (4 * TICK)))
                report "Incorrect case 26 final park or bus count" severity failure;
        end procedure;
        procedure CHECK_ENVELOPE_MATCH_SWEEP is
            constant OFFSETS : integer_vector(1 to 11) := (0, -64, -3, -2, -1, 0, 1, 2, 64, -1, 0);
            constant BASELINE_STEP : time := (32 * 16 * 8 * TICK);
            constant EXTRA_WAIT : time := ((96 - 32) * 8 * 8 * TICK);
            variable release_at, shape_at, wrap_at, target_at, expected_at, entry_at, exit_at : time;
            variable first_at, level_at, end_at, spacing : time;
            variable period_value, last_code, changes_at_wrap : natural;
            variable old_match : boolean;
        begin
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            for trial in OFFSETS'range loop
                CHECK_ENVELOPE_SETUP(32, (16 * trial), release_at, shape_at, wrap_at);
                wait for 1 fs;
                changes_at_wrap := SWEEP_A_CHANGES;
                target_at := (shape_at + (69_606 * TICK));
                expected_at := (wrap_at + BASELINE_STEP);
                assert (((expected_at - target_at) >= (64 * TICK)) and
                        ((expected_at - target_at) <= ((64 * TICK) + (5 * CORE_PERIOD))))
                    report "case 28 targeted the wrong CLOCK rise before the post-wrap step" severity failure;
                period_value := 96;
                if (trial = 1) then
                    period_value := 32;
                end if;
                CHECK_REGISTER_WRITE(11, period_value);
                exit_at := now;
                entry_at := (exit_at - (32 * TICK));
                wait for 1 fs;
                assert (((entry_at - target_at) = (OFFSETS(trial) * TICK)) and
                        ((exit_at - LAST_CLOCK_RISE) = ((OFFSETS(trial) mod 8) * TICK)) and
                        (BUS_STROBES = ((16 * trial) + 2)))
                    report "case 28 live R13 strobe count, entry time or CLOCK phase changed" severity failure;

                wait for ((expected_at + 20 us) - now);
                old_match := (LEVEL_A = x"1");
                if old_match then
                    first_at := (now - LEVEL_A'last_event);
                    assert ((abs (first_at - expected_at)) <= (2 * CORE_PERIOD))
                        report "case 28 stepped at an unexpected time on the old match" severity failure;
                else
                    assert ((LEVEL_A = x"0") and (SWEEP_A_CHANGES = changes_at_wrap))
                        report "case 28 failed to hold code zero after the wrap" severity failure;
                    CHECK_ENVELOPE_LEVEL(1, (expected_at + EXTRA_WAIT), (2 * CORE_PERIOD), first_at);
                end if;
                wait for 1 fs;
                assert ((SWEEP_A_CHANGES = (changes_at_wrap + 1)) and (old_match = (OFFSETS(trial) >= 0)))
                    report "case 28 extra level change or unexpected replica outcome at the programmed write offset" severity failure;
                report "case 28 trial " & integer'image(trial) & " ticks " & integer'image(OFFSETS(trial)) &
                       " period " & integer'image(period_value) & " release " & time'image(release_at) &
                       " R15 " & time'image(shape_at) & " wrap " & time'image(wrap_at) &
                       " CLOCK " & time'image(target_at) & " R13 entry " & time'image(entry_at) &
                       " exit " & time'image(exit_at) & " rise " & time'image(first_at) &
                       " old match " & boolean'image(old_match);

                spacing := (period_value * 128 * TICK);
                end_at := (exit_at + ((30_720 - OFFSETS(trial)) * TICK));
                if (trial < OFFSETS'high) then
                    end_at := (end_at - (57 * TICK));
                end if;
                level_at := first_at;
                last_code := 1;
                for code in 2 to 15 loop
                    exit when ((level_at + spacing) >= end_at);
                    CHECK_ENVELOPE_LEVEL(code, (level_at + spacing), (2 * CORE_PERIOD), level_at);
                    last_code := code;
                end loop;
                wait until falling_edge(AY_RESET_N);
                assert ((now = end_at) and (last_code >= 3) and (LEVEL_A'last_event = (now - level_at)) and
                        (SWEEP_A_CHANGES = (changes_at_wrap + last_code)) and (BDIR'last_event >= (now - exit_at)) and
                        (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (AY_PIN_DATA = RELEASED))
                    report "case 28 later spacing, bus release or reset changed" severity failure;
            end loop;
            report "case 28 final reset " & time'image(now);
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = (2 + (16 * OFFSETS'length))) and ((LEVEL_A & LEVEL_B & LEVEL_C) = x"000") and
                    (AY_PIN_DATA = RELEASED) and (AY_CLOCK'last_event <= (4 * TICK)))
                report "case 28 bus count or final park changed" severity failure;
        end procedure;
        procedure CHECK_RESET_AT_WRAP(constant OFFSETS, SHAPES : integer_vector) is
            constant CASE_NAME : string := ("E" & integer'image(MODE));
            constant REGISTERS : integer_vector := (11, 12, 7, 9, 10, 8, 13);
            constant SPACING : time := (512 * 8 * TICK);
            variable setup_values : integer_vector(REGISTERS'range) := (32, 0, 63, 0, 0, 16, 8);
            variable reset_at, release_at, shape_at, level_at, target_at, high_at : time;
            variable low_time : time := (32_768 * TICK);
            variable changes_at_zero : natural;
        begin
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            reset_at := now;
            wait for 1 fs;
            assert ((TRIGGER = '1') and (BDIR = '0') and (BC1 = '0') and (TRANSFER_ENABLE_N = '1'))
                report CASE_NAME & " missing conditioning reset marker or active bus" severity failure;
            for trial in OFFSETS'range loop
                wait until rising_edge(AY_RESET_N);
                release_at := now;
                wait for 1 fs;
                assert (((release_at - reset_at) = low_time) and ((release_at - LAST_CLOCK_RISE) = (7 * TICK)) and
                        (TRIGGER = '0') and (LEVEL_A = x"0") and (BDIR'last_event > low_time) and
                        (BC1'last_event > low_time) and (TRANSFER_ENABLE_N = '1') and (TRANSFER_ENABLE_N'last_event > low_time) and
                        (TRANSFER_DIRECTION = '0') and (TRANSFER_DIRECTION'last_event > low_time) and (AY_PIN_DATA = RELEASED) and
                        (AY_PIN_DATA'last_event > low_time))
                    report CASE_NAME & " warm reset duration, release phase or isolation changed" severity failure;
                setup_values(6) := SHAPES(trial);
                for slot in REGISTERS'range loop
                    CHECK_REGISTER_WRITE(REGISTERS(slot), setup_values(slot));
                end loop;
                shape_at := now;
                assert (((shape_at - release_at) = (475 * TICK)) and (LEVEL_A = x"F") and
                        (BUS_STROBES = (16 + (14 * trial))))
                    report CASE_NAME & " R15 timing, setup strobes or starting level changed" severity failure;
                CHECK_ENVELOPE_LEVEL(14, (shape_at + SPACING), (128 * TICK), level_at);
                for code in 13 downto 0 loop
                    CHECK_ENVELOPE_LEVEL(code, (level_at + SPACING), (2 * CORE_PERIOD), level_at);
                end loop;
                wait for 1 fs;
                changes_at_zero := SWEEP_A_CHANGES;
                target_at := (shape_at + (65_574 * TICK));
                assert ((abs ((level_at + SPACING) - target_at)) <= (5 * CORE_PERIOD))
                    report CASE_NAME & " target is not the natural end of the code-zero slot" severity failure;
                high_at := 0 ns;
                -- The quiet pin at +1 and +2 allows a short digital request for
                -- level 15. Record whether it occurs before reset in this core.
                wait on LEVEL_A, AY_RESET_N;
                if (AY_RESET_N = '1') then
                    high_at := now;
                    assert ((SHAPES(trial) = 8) and (OFFSETS(trial) > 0) and
                            (LEVEL_A = x"F") and (high_at >= target_at))
                        report CASE_NAME & " unexpected level before reset at wrap" severity failure;
                    if (OFFSETS(trial) > 2) then
                        assert ((abs (high_at - (level_at + SPACING))) <= (2 * CORE_PERIOD))
                            report CASE_NAME & " visible wrap lost its preceding cadence" severity failure;
                    end if;
                    wait until falling_edge(AY_RESET_N);
                end if;
                reset_at := now;
                assert ((SHAPES(trial) /= 8) or (OFFSETS(trial) < 3) or (high_at /= 0 ns))
                    report CASE_NAME & " missing repeating level before a measured pin rise" severity failure;
                assert ((reset_at - target_at) = (OFFSETS(trial) * TICK))
                    report CASE_NAME & " reset missed its programmed offset" severity failure;
                wait for ((2 * TICK) + 1 fs);
                assert ((TRIGGER = '1') and (AY_RESET_N = '0') and (LEVEL_A = x"0") and
                        (SWEEP_A_CHANGES = (changes_at_zero + (2 * boolean'pos(high_at /= 0 ns)))) and
                        (BDIR = '0') and (BC1 = '0') and (BDIR'last_event = (now - shape_at)) and
                        (BC1'last_event >= (now - shape_at)) and (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and
                        (DEVICE_DRIVE = '0') and (HOST_BUS = RELEASED) and (AY_PIN_DATA = RELEASED))
                    report CASE_NAME & " extra wrap, lost wrap or active bus around reset" severity failure;
                assert ((now - LAST_CLOCK_RISE) = ((((OFFSETS(trial) + 2) mod 8) * TICK) + 1 fs))
                    report CASE_NAME & " target must be a rising AY CLOCK edge" severity failure;
                low_time := ((32_767 - OFFSETS(trial)) * TICK);
                report CASE_NAME & " trial " & integer'image(trial + 1) & " ticks " & integer'image(OFFSETS(trial)) &
                    " shape " & integer'image(setup_values(6)) & " R15 " & time'image(shape_at) &
                    " zero " & time'image(level_at) & " CLOCK " & time'image(target_at) &
                    " reset " & time'image(reset_at) & " rise " & time'image(high_at) & " low " & time'image(low_time);
            end loop;
            wait until rising_edge(AY_RESET_N);
            assert (((now - reset_at) = low_time) and (LEVEL_A = x"0") and (BDIR'last_event > low_time) and
                    (BC1'last_event > low_time) and (TRANSFER_ENABLE_N'last_event > low_time) and
                    (TRANSFER_DIRECTION'last_event > low_time) and (AY_PIN_DATA'last_event > low_time))
                report CASE_NAME & " last measured reset failed to complete" severity failure;
            CHECK_REGISTER_WRITE(7, 63);
            wait until falling_edge(AY_RESET_N);
            report CASE_NAME & " final park " & time'image(now);
            wait for 100 us;
            CHECK_ISOLATED;
            assert ((BUS_STROBES = 214) and (LEVEL_A = x"0") and (DEVICE_DRIVE = '0') and
                    (AY_PIN_DATA = RELEASED) and (AY_CLOCK'last_event <= (4 * TICK)))
                report CASE_NAME & " bus count or parked output changed" severity failure;
        end procedure;

        procedure CHECK_NOISE_PREFIX is
            constant BIT_TIME : time := (3968 * TICK);
            variable history : std_logic_vector(16 downto 0) := (others => '0');
            variable expected_level : unsigned(3 downto 0);
            variable marker_time, first_high : time;
        begin
            wait until rising_edge(TRIGGER);
            marker_time := now;
            wait for 1 ns;
            assert ((BDIR = '0') and (BDIR'last_event = 1 ns) and (LEVEL_A = x"0"))
                report "Noise marker did not start at the final write" severity failure;
            wait until (LEVEL_A = x"F");
            first_high := now;
            assert (abs ((first_high - marker_time) - 4_634_349 ns) <= (2 * CORE_PERIOD))
                report "First case 15 noise high has a different phase from the case 14 setup" severity failure;
            -- The independent output recurrence uses samples 17 and 14 shifts back.
            for shift_number in 17 to 144 loop
                history := (history(15 downto 0) & (history(16) xnor history(13)));
                expected_level := (others => history(0));
                wait for ((first_high + ((shift_number - 17) * BIT_TIME) + (BIT_TIME / 2)) - now);
                assert ((LEVEL_A = expected_level) and (AY_RESET_N = '1') and (TRIGGER = '1') and
                        (BDIR = '0') and (BC1 = '0') and (TRANSFER_ENABLE_N = '1') and
                        (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED) and (AY_PIN_DATA = RELEASED))
                    report "Wrong case 15 noise bit or bus ownership at shift " & integer'image(shift_number) severity failure;
            end loop;
            assert ((TRIGGER'last_event = (now - marker_time)) and (BDIR'last_event = (now - marker_time)))
                report "Unexpected marker or bus command during the noise prefix" severity failure;
        end procedure;
    begin
        wait for 15 ns;
        CHECK_ISOLATED;
        assert (TRANSFER_DIRECTION = '0') report "Wrong power-up direction" severity failure;
        if DELAYED_CLOCK then
            wait for 25 us;
            CHECK_ISOLATED;
            assert (AY_CLOCK = '0') report "AY clock started without oscillator edges" severity failure;
        end if;
        -- The two startup edges release the controller before the timed AY reset.
        for edge_index in 1 to (RESET_LENGTH(MODE) + 1) loop
            wait until rising_edge(STIMULUS_CLK);
            wait for 1 ns;
            CHECK_ISOLATED;
            if (edge_index <= 2) then
                assert (AY_CLOCK = '0') report "Divider started during controller reset" severity failure;
            else
                assert ((AY_CLOCK = '1') = ((((edge_index - 2) / 4) mod 2) = 1))
                    report "AY clock is not the divide-by-eight of STIMULUS_CLK" severity failure;
            end if;
        end loop;
        wait until rising_edge(STIMULUS_CLK);
        wait for 1 ns;
        assert (AY_RESET_N = '1') report "AY reset did not release on its scheduled oscillator edge" severity failure;
        if (MODE = 3) then
            wait until rising_edge(TRIGGER);
            assert ((HOST_BUS = x"5A") and (DEVICE_DRIVE = '1') and (TRANSFER_DIRECTION = '0'))
                report "First byte did not come from the replica" severity failure;
            wait until rising_edge(TRIGGER);
            assert ((HOST_BUS = x"A5") and (DEVICE_DRIVE = '1') and (TRANSFER_DIRECTION = '0'))
                report "Second byte did not come from the replica" severity failure;
            wait until falling_edge(AY_RESET_N);
            wait for (4 * TICK);
            CHECK_ISOLATED;
            assert (TRANSFER_DIRECTION = '0') report "Wrong parked direction" severity failure;
            assert (TRIGGER = '0') report "Readback reported failure" severity failure;
        elsif (MODE = 9) then
            for code in 0 to 15 loop
                CHECK_FIXED_LEVEL(code);
            end loop;
            for code in 14 downto 0 loop
                CHECK_FIXED_LEVEL(code);
            end loop;
            wait until falling_edge(AY_RESET_N);
            wait for (4 * TICK);
            CHECK_ISOLATED;
        elsif (MODE = 15) then
            CHECK_NOISE_PREFIX;
        elsif (MODE = 22) then
            CHECK_PAIR_PHASE(LEVEL_B, "A/B", AB_REGISTERS, 60);
        elsif (MODE = 23) then
            CHECK_PAIR_PHASE(LEVEL_C, "A/C", AC_REGISTERS, 58);
        elsif (MODE = 24) then
            CHECK_RUNNING_PERIOD;
        elsif (MODE = 25) then
            CHECK_TONE_BYTE_ORDER;
        elsif (MODE = 26) then
            CHECK_ENVELOPE_BYTE_ORDER;
        elsif (MODE = 27) then
            CHECK_TONE_MATCH_SWEEP((-64, -7, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 7, 64));
        elsif (MODE = 31) then
            CHECK_TONE_MATCH_SWEEP((64, -2, -1, 0, -1, 0, -2, 0, -2, -1, 0, -1, -2, -1, -2, 0, -64));
        elsif (MODE = 32) then
            CHECK_CHANNEL_C_DROPOUT;
        elsif (MODE = 40) then
            CHECK_NOISE_START_PHASES;
        elsif (MODE = 44) then
            CHECK_NOISE_SLOW_START_REPLAY;
        elsif (MODE = 41) then
            CHECK_NOISE_RESET_HISTORY;
        elsif (MODE = 28) then
            CHECK_ENVELOPE_MATCH_SWEEP;
        elsif (MODE = 29) then
            CHECK_RESET_AT_WRAP((2048, -512, 1, -2, -1, 0, 1, 2, 4, 8, 16, 64, -1, 0, 1),
                                (8, 8, 9, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 8));
        elsif (MODE = 30) then
            CHECK_RESET_AT_WRAP((2048, 2, 2, 3, 3, 4, 4, -512, 4, 4, 3, 3, 2, 2, 2048),
                                (8, 8, 9, 9, 8, 8, 9, 8, 9, 8, 8, 9, 9, 8, 8));
        elsif (MODE = 21) then
            CHECK_TONE_PHASE;
        elsif (MODE = 20) then
            CHECK_ANALOG_RESET;
        elsif (MODE = 19) then
            CHECK_FAST_ENVELOPE(2);
            wait until falling_edge(AY_RESET_N);
            wait for (4 * TICK);
            CHECK_ISOLATED;
            wait until rising_edge(AY_RESET_N);
            CHECK_FAST_ENVELOPE(1);
            wait until rising_edge(TRIGGER);
            report "case 19 live zero begins at replica code " & integer'image(to_integer(LEVEL_A));
            for step_index in 1 to 2 loop
                edge_time := now;
                wait on LEVEL_A for 600 ms;
                assert (LEVEL_A'event and (TRIGGER = '1') and (AY_RESET_N = '1') and
                        (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
                    report "Missing live-zero replica step or bus activity during the dwell" severity failure;
                report "case 19 live zero reaches replica code " & integer'image(to_integer(LEVEL_A)) &
                       " after " & time'image(now - edge_time);
            end loop;
        elsif (MODE >= 16) then
            for trial in 1 to 3 loop
                wait until falling_edge(AY_RESET_N);
                wait for (4 * TICK);
                CHECK_ISOLATED;
                assert (LEVEL_A = x"0") report "Reset did not mute Channel A" severity failure;
            end loop;
        elsif (MODE = 14) then
            for trial in 1 to 2 loop
                wait until falling_edge(AY_RESET_N);
                wait for (4 * TICK);
                CHECK_ISOLATED;
                assert (LEVEL_A = x"0") report "Reset did not mute the noise output" severity failure;
            end loop;
        elsif (MODE = 13) then
            for shape_index in TRACES'range loop
                CHECK_SHAPE(shape_index);
            end loop;
            for code in 0 to 15 loop
                CHECK_FIXED_LEVEL(code);
            end loop;
            wait until falling_edge(AY_RESET_N);
            wait for (4 * TICK);
            CHECK_ISOLATED;
        elsif ((MODE = 10) or (MODE = 12)) then
            wait until rising_edge(TRIGGER);
            for ramp_index in 1 to 2 loop
                edge_time := now;
                if ((MODE = 12) and (ramp_index = 2)) then
                    CHECK_ENVELOPE_RAMP(6);
                    wait on LEVEL_A for ENVELOPE_STEP;
                    assert ((LEVEL_A = x"0") and (LEVEL_A'last_value = x"6") and (BDIR = '1') and (BC1 = '0'))
                        report "Mid-ramp rewrite did not take A directly from 6 to 0 during WRITE" severity failure;
                    blank_time := now;
                    wait until rising_edge(TRIGGER);
                    assert (((now - edge_time) = (214_773 * TICK)) and ((now - blank_time) <= (32 * TICK)))
                        report "Rewrite marker did not end the 15 ms trial at the expected WRITE" severity failure;
                    report "case 12 replica fell from 6 to 0 " & integer'image((now - blank_time) / 1 ns)
                        & " ns before the rewrite marker";
                    edge_time := now;
                end if;
                CHECK_ENVELOPE_RAMP;
                blank_time := now;
                report "E" & integer'image(MODE) & " replica ramp " & integer'image(ramp_index) & " blanked " &
                    integer'image((blank_time - edge_time) / 1 ns) & " ns after its host marker";
                if ((MODE = 12) and (ramp_index = 2)) then
                    wait on LEVEL_A for 10 ms;
                    assert ((LEVEL_A = x"1") and (BDIR = '1') and (BC1 = '0'))
                        report "Expected quiet until the fixed code 1 write" severity failure;
                    wait until rising_edge(TRIGGER);
                    assert (((now - edge_time) = (644_318 * TICK)) and (LEVEL_A = x"1")
                            and (LEVEL_A'last_event <= (32 * TICK)))
                        report "Fixed code 1 was not selected at the fourth marker" severity failure;
                    edge_time := now;
                    wait until falling_edge(AY_RESET_N);
                    assert (((now - edge_time) = (71_591 * TICK)) and (LEVEL_A = x"1")
                            and (LEVEL_A'last_event >= (now - edge_time)))
                        report "Fixed code 1 did not hold for 5 ms up to reset" severity failure;
                    exit;
                end if;
                if (ramp_index = 1) then
                    wait until rising_edge(TRIGGER);
                else
                    wait until falling_edge(AY_RESET_N);
                end if;
                assert (((now - edge_time) = (644_318 * TICK)) and (LEVEL_A = x"0")
                        and (LEVEL_A'last_event = (now - blank_time)))
                    report "Envelope failed to stay blank through the rest of the 45 ms dwell" severity failure;
            end loop;
            wait for (4 * TICK);
            CHECK_ISOLATED;
        else
            CHECK_TONE_BURST;
        end if;
        if ((MODE = 32) or (MODE = 14) or ((MODE >= 16) and (MODE <= 18)) or
            (MODE = 40) or (MODE = 41) or (MODE = 44)) then
            CHECK_CAPTURE <= true;
            wait for 1 fs;
            assert CAPTURE_CHECKED report "Incomplete pin comparison" severity failure;
        end if;
        report "PASS whole-chip case " & integer'image(MODE) & " delayed clock " & boolean'image(DELAYED_CLOCK);
        finish;
    end process;

    WATCHDOG : process
    begin
        if (MODE = 4) then
            wait for 201 ms;
        elsif (MODE = 9) then
            wait for 156 ms;
        elsif (MODE = 10) then
            wait for 99 ms;
        elsif (MODE = 12) then
            wait for 116 ms;
        elsif (MODE = 13) then
            wait for 1525 ms;
        elsif (MODE = 14) then
            wait for 115 ms;
        elsif (MODE = 15) then
            wait for 41 ms;
        elsif (MODE = 24) then
            wait for 49 ms;
        elsif (MODE = 25) then
            wait for 29 ms;
        elsif (MODE = 26) then
            wait for 54 ms;
        elsif (MODE = 40) then
            wait for 198 ms;
        elsif (MODE = 41) then
            wait for 53 ms;
        elsif (MODE = 32) then
            wait for 248 ms;
        elsif TONE_MATCH_RUN then
            wait for 106 ms;
        elsif (MODE = 28) then
            wait for 107 ms;
        elsif RESET_WRAP_RUN then
            wait for 112 ms;
        elsif PAIR_PHASE_RUN then
            wait for 20 ms;
        elsif (MODE = 21) then
            wait for 33 ms;
        elsif (MODE = 20) then
            wait for 87 ms;
        elsif (MODE = 19) then
            wait for 1220 ms;
        elsif (MODE >= 16) then
            wait for 169 ms;
        else
            wait for 6 ms;
        end if;
        assert false report "Host and replica did not finish" severity failure;
        wait;
    end process;
end architecture TESTBENCH;
