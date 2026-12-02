--------------------------------------------------------------------------------
-- File: CHANNEL_A_INTEGRATION_TB.vhdl
-- Description: Exercise the complete AY through its bus and check READ timing,
--              channel independence and all three output levels.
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

entity CHANNEL_A_INTEGRATION_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity CHANNEL_A_INTEGRATION_TB;

architecture TESTBENCH of CHANNEL_A_INTEGRATION_TB is
    constant SYS_CLK_HALF_PERIOD  : time := (500 ms / SYS_CLK_HZ);
    constant SYS_CLK_PERIOD       : time := (2 * SYS_CLK_HALF_PERIOD);
    constant AY_CLOCK_PERIOD      : time := 1 us;
    constant TONE_HALF_PERIOD     : time := (800 * AY_CLOCK_PERIOD);  -- 8 clocks x period 100
    constant NOISE_SHIFT_PERIOD   : time := (16 * AY_CLOCK_PERIOD);   -- R6 = 1
    constant ENVELOPE_STEP_PERIOD : time := (16 * AY_CLOCK_PERIOD);   -- 16 clocks x period 1
    constant READ_ACCESS_LIMIT    : time := 350 ns;
    constant READ_RELEASE_LIMIT   : time := 400 ns;  -- READ to INACTIVE
    constant READ_PHASES          : time_vector := ((SYS_CLK_PERIOD / 8), (SYS_CLK_PERIOD / 2),
                                                     ((7 * SYS_CLK_PERIOD) / 8), 1 fs,
                                                     (SYS_CLK_PERIOD - 1 fs));
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    subtype LEVEL_CODE is unsigned(3 downto 0);
    -- Indices 0, 1 and 2 correspond to channels A, B and C.
    type LEVEL_ARRAY is array (0 to 2) of LEVEL_CODE;
    type OUTPUT_CHECK is (IDLE, A_ONLY, INDEPENDENT_TONES, SHARED_NOISE, SHARED_ENVELOPE);
    constant RELEASED : BUS_BYTE := (others => 'Z');
    constant FIXED_LEVELS : LEVEL_ARRAY := (x"3", x"7", x"B");
    constant CHANNEL_NAMES : string(1 to 3) := "ABC";

    signal SYS_CLK, AY_CLOCK, RESET_N : std_logic := '0';
    signal COMMAND : std_logic_vector(1 downto 0) := "00";  -- BDIR, BC1
    signal CHIP_SELECT_N, A9_N : std_logic := '0';
    signal A8 : std_logic := '1';
    signal HOST_DATA : BUS_BYTE := RELEASED;
    signal DA_BUS : BUS_BYTE;
    signal READ_MAY_DRIVE : boolean := false;
    signal DA_OUT : BUS_BYTE;
    signal DA_OE : std_logic;
    signal LEVELS : LEVEL_ARRAY;
    alias LEVEL_A : LEVEL_CODE is LEVELS(0);

    signal CHECK_MODE : OUTPUT_CHECK := IDLE;
    signal FIXED_CHANNEL : natural range 0 to 2 := 2;
    signal TONE_SPACING : time_vector(0 to 2) := (200 us, 400 us, 800 us);
    signal TONE_EDGES : integer_vector(0 to 2) := (others => 0);

    procedure CHECK_LEVELS (constant EXPECTED : in LEVEL_ARRAY) is
    begin
        for channel_index in EXPECTED'range loop
            assert (LEVELS(channel_index) = EXPECTED(channel_index))
                report "Channel " & CHANNEL_NAMES(channel_index + 1) & " expected level $"
                    & to_hstring(EXPECTED(channel_index)) & ", got $" & to_hstring(LEVELS(channel_index))
                severity failure;
        end loop;
    end procedure;
begin
    SYS_CLK <= (not SYS_CLK) after SYS_CLK_HALF_PERIOD;
    AY_CLOCK <= (not AY_CLOCK) after (AY_CLOCK_PERIOD / 2);
    DA_BUS <= HOST_DATA;
    DA_BUS <= DA_OUT when (DA_OE = '1') else RELEASED;
    assert ((HOST_DATA = RELEASED) or (DA_OE /= '1'))
        report "Host and AY drove DA at the same time" severity failure;
    assert (READ_MAY_DRIVE or (DA_OE /= '1'))
        report "AY drove DA outside a qualified read or its release interval" severity failure;

    U_AY8913 : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (
            SYS_CLK       => SYS_CLK,
            CLOCK         => AY_CLOCK,
            RESET_N       => RESET_N,
            CHIP_SELECT_N => CHIP_SELECT_N,
            BDIR          => COMMAND(1),
            BC1           => COMMAND(0),
            A8            => A8,
            A9_N          => A9_N,
            DA_IN         => DA_BUS,
            DA_OUT        => DA_OUT,
            DA_OE         => DA_OE,
            LEVEL_A       => LEVELS(0),
            LEVEL_B       => LEVELS(1),
            LEVEL_C       => LEVELS(2)
        );

    TONE_MONITORS : for channel_index in LEVELS'range generate
        -- Each channel keeps its own edge history while the host writes to B.
        TONE_CADENCE : process (CHECK_MODE, LEVELS(channel_index))
            variable previous_edge : time;
        begin
            if (CHECK_MODE /= INDEPENDENT_TONES) then
                TONE_EDGES(channel_index) <= 0;
            elsif LEVELS(channel_index)'event then
                assert ((LEVELS(channel_index) = x"0") or (LEVELS(channel_index) = FIXED_LEVELS(channel_index)))
                    report "Unexpected tone level on channel " & CHANNEL_NAMES(channel_index + 1) severity failure;
                if (TONE_EDGES(channel_index) > 0) then
                    assert ((abs ((now - previous_edge) - TONE_SPACING(channel_index))) <= SYS_CLK_PERIOD)
                        report "Channel " & CHANNEL_NAMES(channel_index + 1) & " expected tone edge spacing "
                            & time'image(TONE_SPACING(channel_index)) & ", got " & time'image(now - previous_edge)
                        severity failure;
                end if;
                previous_edge := now;
                TONE_EDGES(channel_index) <= (TONE_EDGES(channel_index) + 1);
            end if;
        end process;
    end generate;

    -- B follows the shared source in both routing cases. Compare all three settled output pins.
    SHARED_OUTPUTS : postponed process (CHECK_MODE, FIXED_CHANNEL, LEVELS)
        variable expected : LEVEL_ARRAY;
    begin
        case CHECK_MODE is
            when A_ONLY =>
                assert ((LEVELS(1) = x"0") and (LEVELS(2) = x"0"))
                    report "Programming only A changed B or C" severity failure;
            when SHARED_NOISE =>
                if (LEVELS(1) = FIXED_LEVELS(1)) then
                    expected := FIXED_LEVELS;
                else
                    expected := (others => x"0");
                    expected(FIXED_CHANNEL) := FIXED_LEVELS(FIXED_CHANNEL);
                end if;
                CHECK_LEVELS(expected);
            when SHARED_ENVELOPE =>
                expected := (others => LEVELS(1));
                expected(FIXED_CHANNEL) := FIXED_LEVELS(FIXED_CHANNEL);
                CHECK_LEVELS(expected);
            when others =>
                null;
        end case;
    end process;

    STIMULUS : process
        variable last_address : BUS_BYTE;
        variable read_deadline : time;
        variable worst_access, worst_release : time := 0 ns;

        procedure LATCH_BYTE (constant ADDRESS_BYTE : in BUS_BYTE) is
        begin
            last_address := ADDRESS_BYTE;
            HOST_DATA <= ADDRESS_BYTE;
            wait for 400 ns;
            COMMAND <= "11";  -- Latch the address.
            wait for 600 ns;
            COMMAND <= "00";
            wait for 250 ns;
            HOST_DATA <= RELEASED;
        end procedure;

        procedure WRITE_BYTE (constant DATA_BYTE : in BUS_BYTE) is
        begin
            HOST_DATA <= DATA_BYTE;
            wait for 200 ns;
            COMMAND <= "10";  -- Write the data.
            wait for 2 us;
            COMMAND <= "00";
            wait for 250 ns;
            HOST_DATA <= RELEASED;
            wait for 100 ns;
        end procedure;

        procedure WRITE_REGISTER (constant REGISTER_NUMBER : in natural; constant DATA_BYTE : in BUS_BYTE) is
        begin
            LATCH_BYTE(std_logic_vector(to_unsigned(REGISTER_NUMBER, BUS_BYTE'length)));
            WRITE_BYTE(DATA_BYTE);
        end procedure;

        procedure CHECK_DA_BY (
            constant EXPECTED : in BUS_BYTE;
            constant LIMIT    : in time;
            constant ACTION   : in string;
            variable worst_delay : inout time
        ) is
            -- Observe all delta cycles at the deadline, including a transition exactly on it.
            constant SETTLE : time := 1 ps;
            variable settled_after : time;
        begin
            wait for (LIMIT + SETTLE);
            assert ((DA_BUS = EXPECTED) and (DA_BUS'last_event >= SETTLE))
                report ACTION & " after latch $" & to_hstring(last_address) & " expected DA="
                    & to_hstring(EXPECTED) & " within " & to_string(LIMIT, ns) & ", got " & to_hstring(DA_BUS)
                severity failure;
            settled_after := ((LIMIT + SETTLE) - DA_BUS'last_event);
            if (settled_after > worst_delay) then
                worst_delay := settled_after;
            end if;
        end procedure;

        procedure BEGIN_READ (constant EXPECTED : in BUS_BYTE; constant PHASE : in time) is
        begin
            wait until rising_edge(SYS_CLK);
            wait for PHASE;
            assert ((HOST_DATA = RELEASED) and (DA_BUS = RELEASED))
                report "DA must be released before READ" severity failure;
            READ_MAY_DRIVE <= (EXPECTED /= RELEASED);
            COMMAND <= "01";
            read_deadline := (now + READ_ACCESS_LIMIT);
            CHECK_DA_BY(EXPECTED, READ_ACCESS_LIMIT, "READ", worst_access);
        end procedure;

        procedure END_READ (constant PHASE : in time) is
        begin
            wait for 250 ns;
            wait until rising_edge(SYS_CLK);
            wait for PHASE;
            assert (DA_BUS'last_event >= (now - read_deadline))
                report "DA changed during READ after latch $" & to_hstring(last_address) severity failure;
            COMMAND <= "00";
            CHECK_DA_BY(RELEASED, READ_RELEASE_LIMIT, "READ to INACTIVE", worst_release);
            READ_MAY_DRIVE <= false;
        end procedure;

        procedure CHECK_READ (constant EXPECTED : in BUS_BYTE; constant PHASE : in time := READ_PHASES(0)) is
        begin
            BEGIN_READ(EXPECTED, PHASE);
            END_READ(PHASE);
        end procedure;

        procedure RESET_CHIP is
        begin
            RESET_N <= '0';
            wait for 6250 ns;
            CHECK_LEVELS((others => x"0"));
            RESET_N <= '1';
            wait for 1 us;
            CHECK_LEVELS((others => x"0"));
        end procedure;

        procedure WAIT_FOR_LEVEL_CHANGE (signal CHANNEL_OUTPUT : in LEVEL_CODE; constant TIMEOUT : in time) is
        begin
            wait on CHANNEL_OUTPUT for TIMEOUT;
            assert CHANNEL_OUTPUT'event
                report "Channel level stayed at $" & to_hstring(CHANNEL_OUTPUT) & " for " & time'image(TIMEOUT)
                severity failure;
        end procedure;

        procedure CHECK_NEXT_EDGE (
            signal CHANNEL_OUTPUT : in LEVEL_CODE;
            constant EXPECTED     : in LEVEL_CODE;
            constant SPACING      : in time
        ) is
            constant PREVIOUS_EDGE : time := now;
        begin
            WAIT_FOR_LEVEL_CHANGE(CHANNEL_OUTPUT, (SPACING + (2 * SYS_CLK_PERIOD)));
            assert (CHANNEL_OUTPUT = EXPECTED)
                report "Expected channel level $" & to_hstring(EXPECTED) & ", got $" & to_hstring(CHANNEL_OUTPUT)
                severity failure;
            assert ((abs ((now - PREVIOUS_EDGE) - SPACING)) <= SYS_CLK_PERIOD)
                report "Expected edge spacing " & time'image(SPACING) & ", got " & time'image(now - PREVIOUS_EDGE)
                severity failure;
        end procedure;

        procedure CHECK_TONE_BYPASS is
            variable tone_edge : time;
            variable level_at_edge : LEVEL_CODE;
        begin
            WRITE_REGISTER(7, x"3E");
            WAIT_FOR_LEVEL_CHANGE(LEVEL_A, (2 * TONE_HALF_PERIOD));
            tone_edge := now;
            level_at_edge := LEVEL_A;

            WRITE_REGISTER(7, x"3F");
            assert (LEVEL_A = x"9") report "Expected fixed level 9 with both sources bypassed" severity failure;
            wait on LEVEL_A for ((5 * TONE_HALF_PERIOD) / 2);
            assert (not LEVEL_A'event) report "Bypassed tone or noise changed the fixed level" severity failure;

            -- Two hidden flips return A to its previous level. The third is still due on the original cadence.
            WRITE_REGISTER(7, x"3E");
            assert (LEVEL_A = level_at_edge) report "Wrong tone level on leaving bypass" severity failure;
            WAIT_FOR_LEVEL_CHANGE(LEVEL_A, TONE_HALF_PERIOD);
            assert ((abs ((now - tone_edge) - (3 * TONE_HALF_PERIOD))) <= SYS_CLK_PERIOD)
                report "Channel A lost its tone phase while bypassed" severity failure;
            WRITE_REGISTER(7, x"3F");
        end procedure;

        procedure CHECK_NOISE_BYPASS is
            variable first_high : time;
        begin
            WRITE_REGISTER(7, x"27");  -- A and B expose noise before its first high bit after reset.
            CHECK_LEVELS((x"0", x"0", FIXED_LEVELS(2)));
            WAIT_FOR_LEVEL_CHANGE(LEVELS(1), 1 ms);
            first_high := now;
            CHECK_LEVELS(FIXED_LEVELS);

            -- From the cleared shift register the first high run is 14 shifts, followed by three low.
            WRITE_REGISTER(7, x"3F");
            CHECK_LEVELS(FIXED_LEVELS);
            wait on LEVELS for ((first_high + (15 * NOISE_SHIFT_PERIOD)) - now);
            assert (not LEVELS'event) report "A channel changed while noise was bypassed" severity failure;
            WRITE_REGISTER(7, x"27");  -- Reconnect in the middle of the low run.
            CHECK_LEVELS((x"0", x"0", FIXED_LEVELS(2)));
            WAIT_FOR_LEVEL_CHANGE(LEVELS(1), (3 * NOISE_SHIFT_PERIOD));
            assert ((abs ((now - first_high) - (17 * NOISE_SHIFT_PERIOD))) <= SYS_CLK_PERIOD)
                report "Shared noise lost its phase while bypassed" severity failure;
            CHECK_LEVELS(FIXED_LEVELS);
        end procedure;

        procedure OBSERVE_TONES is
            constant DURATION : time := (3 * TONE_HALF_PERIOD);
            constant START_EDGES : integer_vector(TONE_EDGES'range) := TONE_EDGES;
        begin
            wait for (DURATION + (2 * SYS_CLK_PERIOD));
            for channel_index in TONE_EDGES'range loop
                assert ((TONE_EDGES(channel_index) - START_EDGES(channel_index)) >= (DURATION / TONE_SPACING(channel_index)))
                    report "Too few tone edges on channel " & CHANNEL_NAMES(channel_index + 1) severity failure;
            end loop;
        end procedure;

        procedure OBSERVE_NOISE (constant BYPASSED_CHANNEL : in natural) is
        begin
            FIXED_CHANNEL <= BYPASSED_CHANNEL;
            CHECK_MODE <= SHARED_NOISE;
            for edge_index in 1 to 8 loop
                -- A shift can leave the noise bit unchanged. Allow a full 17-bit run.
                WAIT_FOR_LEVEL_CHANGE(LEVELS(1), (18 * NOISE_SHIFT_PERIOD));
            end loop;
            wait until falling_edge(SYS_CLK);  -- Check the settled outputs of the last shift.
            CHECK_MODE <= IDLE;
        end procedure;

        procedure CHECK_MIXED_CHANNEL (constant MIXED_CHANNEL : in natural; constant AMPLITUDE : in BUS_BYTE) is
            constant TONE_CHANNEL  : natural := ((MIXED_CHANNEL + 1) mod 3);
            constant NOISE_CHANNEL : natural := ((MIXED_CHANNEL + 2) mod 3);
            variable mixer_disable : BUS_BYTE := x"00";
            variable input_pair : unsigned(1 downto 0);
            variable pairs_seen : std_logic_vector(3 downto 0) := (others => '0');
            variable levels_seen : std_logic_vector(15 downto 0) := (others => '0');
            variable expected : LEVEL_CODE;
            variable observe_until : time;
        begin
            -- All three tones have the same phase. One output exposes tone at the
            -- chosen amplitude, another exposes noise at full level, and the third mixes them.
            mixer_disable(TONE_CHANNEL + 3) := '1';
            mixer_disable(NOISE_CHANNEL) := '1';
            WRITE_REGISTER(8 + TONE_CHANNEL, AMPLITUDE);
            WRITE_REGISTER(8 + NOISE_CHANNEL, x"0F");
            WRITE_REGISTER(8 + MIXED_CHANNEL, AMPLITUDE);
            WRITE_REGISTER(7, mixer_disable);

            observe_until := (now + (640 * AY_CLOCK_PERIOD));
            while (now < observe_until) loop
                wait until falling_edge(SYS_CLK);
                assert ((LEVELS(NOISE_CHANNEL) = x"0") or (LEVELS(NOISE_CHANNEL) = x"F"))
                    report "Unexpected level on the noise-only channel" severity failure;
                input_pair(1) := (or LEVELS(TONE_CHANNEL));
                input_pair(0) := LEVELS(NOISE_CHANNEL)(3);
                pairs_seen(to_integer(input_pair)) := '1';
                expected := x"0";
                if (input_pair(0) = '1') then
                    expected := LEVELS(TONE_CHANNEL);
                end if;
                assert (LEVELS(MIXED_CHANNEL) = expected)
                    report "Mixed channel " & CHANNEL_NAMES(MIXED_CHANNEL + 1) & " expected $"
                        & to_hstring(expected) & ", got $" & to_hstring(LEVELS(MIXED_CHANNEL)) severity failure;
                levels_seen(to_integer(expected)) := '1';
            end loop;
            assert (pairs_seen = "1111") report "Missing tone/noise input combination" severity failure;
            if (AMPLITUDE(4) = '1') then
                assert (((or levels_seen(7 downto 1)) and (or levels_seen(15 downto 8))) = '1')
                    report "Mixed envelope did not pass both low and high levels" severity failure;
            else
                assert (levels_seen(to_integer(unsigned(AMPLITUDE(3 downto 0)))) = '1')
                    report "Mixed output did not reach its fixed level" severity failure;
            end if;
        end procedure;

        procedure CHECK_RISING_ENVELOPE (constant LAST_LEVEL : in positive) is
        begin
            CHECK_LEVELS((x"0", x"0", FIXED_LEVELS(2)));
            WAIT_FOR_LEVEL_CHANGE(LEVEL_A, (3 * ENVELOPE_STEP_PERIOD));
            CHECK_LEVELS((x"1", x"1", FIXED_LEVELS(2)));
            for step_index in 2 to LAST_LEVEL loop
                CHECK_NEXT_EDGE(LEVEL_A, to_unsigned(step_index, LEVEL_CODE'length), ENVELOPE_STEP_PERIOD);
            end loop;
        end procedure;

        procedure CHECK_REGISTER_READBACK is
            type REGISTER_CASE is record
                WRITTEN, EXPECTED : BUS_BYTE;
            end record;
            type CASE_TABLE is array (0 to 13) of REGISTER_CASE;
            -- The host sets the unused bits to one. All fourteen expected bytes are distinct after masking.
            constant CASES : CASE_TABLE := (
                 0 => (x"34", x"34"),  1 => (x"F2", x"02"),  -- Tone A
                 2 => (x"A5", x"A5"),  3 => (x"F5", x"05"),  -- Tone B
                 4 => (x"6B", x"6B"),  5 => (x"FA", x"0A"),  -- Tone C
                 6 => (x"F3", x"13"),  7 => (x"FF", x"3F"),  -- Noise and mixer
                 8 => (x"F9", x"19"),  9 => (x"E6", x"06"), 10 => (x"FD", x"1D"),
                11 => (x"5A", x"5A"), 12 => (x"C3", x"C3"), 13 => (x"FC", x"0C")
            );

            procedure CHECK_MISMATCH (constant ADDRESS_BYTE : in BUS_BYTE) is
            begin
                LATCH_BYTE(ADDRESS_BYTE);
                A8 <= '1';
                A9_N <= '0';  -- Restore the pin levels with the mismatch still latched.
                CHIP_SELECT_N <= '1';
                wait for 4480 ns;
                CHIP_SELECT_N <= '0';
                wait for 1 us;
                CHECK_READ(RELEASED);
                WRITE_BYTE(x"FE");
                LATCH_BYTE(x"07");
                CHECK_READ(x"01");  -- A valid latch restores access to the preserved R7.
            end procedure;
        begin
            for register_index in CASES'range loop
                WRITE_REGISTER(register_index, CASES(register_index).WRITTEN);
            end loop;

            LATCH_BYTE(x"07");
            CHECK_READ(x"3F");
            WRITE_BYTE(x"C1");  -- Reuse the latched address across READ and WRITE.
            CHECK_READ(x"01");
            CHECK_MISMATCH(x"F7");
            A8 <= '0';
            CHECK_MISMATCH(x"07");
            A9_N <= '1';
            CHECK_MISMATCH(x"07");

            CHIP_SELECT_N <= '1';
            wait for 1 us;
            CHECK_READ(RELEASED);
            WRITE_BYTE(x"CC");
            LATCH_BYTE(x"02");  -- Address and data strobes while deselected must leave R7 intact.
            CHIP_SELECT_N <= '0';
            wait for 1 us;
            CHECK_READ(x"01");
            WRITE_BYTE(x"E0");
            LATCH_BYTE(x"07");
            CHECK_READ(x"20");
            WRITE_BYTE(x"FF");

            -- Writes to the absent ports have no register enable. Read their addresses back,
            -- then check all fourteen programmed registers for accidental writes.
            WRITE_REGISTER(14, x"A5");
            LATCH_BYTE(x"0E");
            CHECK_READ(x"0E");
            WRITE_REGISTER(15, x"5A");
            LATCH_BYTE(x"0F");
            CHECK_READ(x"0F");

            -- A fresh latch gives ordinary masked readback for every tone coarse byte.
            for register_index in CASES'reverse_range loop
                LATCH_BYTE(std_logic_vector(to_unsigned(register_index, BUS_BYTE'length)));
                for phase_index in READ_PHASES'range loop
                    CHECK_READ(CASES(register_index).EXPECTED, READ_PHASES(phase_index));
                end loop;
            end loop;
            WRITE_REGISTER(0, x"56");
            LATCH_BYTE(x"01");
            CHECK_READ(x"02");  -- The later fine write preserved the coarse nibble.
            LATCH_BYTE(x"00");
            CHECK_READ(x"56");

            -- Reset previously nonzero fields and invalidate the last valid address.
            RESET_CHIP;
            CHECK_READ(RELEASED);
            for register_index in CASES'range loop
                LATCH_BYTE(std_logic_vector(to_unsigned(register_index, BUS_BYTE'length)));
                CHECK_READ(x"00");
            end loop;
        end procedure;
    begin
        RESET_CHIP;
        LATCH_BYTE(x"00");
        CHECK_READ(x"00");
        CHECK_MODE <= A_ONLY;

        -- Only A has a nonzero amplitude. Observe its tone on each side of the bypass interval.
        WRITE_REGISTER(0, x"64");
        WRITE_REGISTER(1, x"00");
        WRITE_REGISTER(6, x"01");
        WRITE_REGISTER(7, x"3F");
        WRITE_REGISTER(8, x"09");
        assert (LEVEL_A = x"9") report "Expected fixed channel A level 9" severity failure;
        CHECK_TONE_BYPASS;

        -- Shape $0C repeats 0 through 15. Start measuring on an observed edge.
        WRITE_REGISTER(11, x"01");
        WRITE_REGISTER(12, x"00");
        WRITE_REGISTER(13, x"0C");
        WRITE_REGISTER(8, x"19");
        assert (LEVEL_A = x"0") report "Expected the rising envelope to start at zero on A" severity failure;
        -- The host reads the stored R10 byte through a full ramp on the channel output.
        BEGIN_READ(x"19", READ_PHASES(1));
        WAIT_FOR_LEVEL_CHANGE(LEVEL_A, (3 * ENVELOPE_STEP_PERIOD));
        assert (LEVEL_A = x"1") report "Expected the first envelope step at level 1" severity failure;
        for step_index in 1 to 16 loop
            CHECK_NEXT_EDGE(LEVEL_A, (LEVEL_A + 1), ENVELOPE_STEP_PERIOD);
        end loop;
        END_READ(READ_PHASES(1));

        -- R0/R1 still hold period 100. Observe four steady half-cycles (two full waves).
        WRITE_REGISTER(7, x"3E");
        WRITE_REGISTER(8, x"0F");
        WAIT_FOR_LEVEL_CHANGE(LEVEL_A, (2 * TONE_HALF_PERIOD));
        assert ((LEVEL_A = x"0") or (LEVEL_A = x"F"))
            report "Expected a tone edge at level 0 or 15, got $" & to_hstring(LEVEL_A) severity failure;
        for edge_index in 1 to 4 loop
            CHECK_NEXT_EDGE(LEVEL_A, (not LEVEL_A), TONE_HALF_PERIOD);
        end loop;

        -- Start the three tone counters together, then check all three levels after each amplitude write.
        RESET_CHIP;
        CHECK_MODE <= IDLE;
        WRITE_REGISTER(7, x"3F");
        WRITE_REGISTER(8, x"03");
        CHECK_LEVELS((x"3", x"0", x"0"));
        WRITE_REGISTER(9, x"07");
        CHECK_LEVELS((x"3", x"7", x"0"));
        WRITE_REGISTER(10, x"0B");
        CHECK_LEVELS(FIXED_LEVELS);

        -- The coarse bytes are zero from reset. A, B and C use periods 25, 50 and 100.
        WRITE_REGISTER(0, x"19");
        WRITE_REGISTER(2, x"32");
        WRITE_REGISTER(4, x"64");
        WRITE_REGISTER(6, x"01");
        CHECK_NOISE_BYPASS;
        WRITE_REGISTER(7, x"38");
        CHECK_MODE <= INDEPENDENT_TONES;
        OBSERVE_TONES;
        WAIT_FOR_LEVEL_CHANGE(LEVELS(1), (2 * TONE_SPACING(1)));
        -- Write just after B flips. Its next half-cycle is 600 us, A and C keep their phase.
        TONE_SPACING(1) <= 600 us;
        WRITE_REGISTER(2, x"4B");
        OBSERVE_TONES;
        CHECK_MODE <= IDLE;

        WRITE_REGISTER(7, x"27");  -- Noise on A and B, C fixed.
        OBSERVE_NOISE(2);
        WRITE_REGISTER(7, x"0F");  -- Noise on B and C, A fixed.
        OBSERVE_NOISE(0);

        WRITE_REGISTER(7, x"3F");
        WRITE_REGISTER(11, x"01");
        WRITE_REGISTER(12, x"00");
        WRITE_REGISTER(8, x"13");
        WRITE_REGISTER(9, x"17");
        FIXED_CHANNEL <= 2;
        CHECK_MODE <= SHARED_ENVELOPE;
        WRITE_REGISTER(13, x"0C");
        CHECK_RISING_ENVELOPE(6);
        WRITE_REGISTER(13, x"0C");  -- Restart A and B together from the middle of the ramp.
        CHECK_RISING_ENVELOPE(4);

        CHECK_MODE <= IDLE;
        WRITE_REGISTER(8, x"03");
        WRITE_REGISTER(10, x"1B");
        -- Both writes fit inside level 4's 16 us slot. C joins the ramp already in progress.
        CHECK_LEVELS((FIXED_LEVELS(0), x"4", x"4"));
        FIXED_CHANNEL <= 0;
        CHECK_MODE <= SHARED_ENVELOPE;
        WAIT_FOR_LEVEL_CHANGE(LEVELS(2), (2 * ENVELOPE_STEP_PERIOD));
        for edge_index in 1 to 3 loop
            CHECK_NEXT_EDGE(LEVELS(2), (LEVELS(2) + 1), ENVELOPE_STEP_PERIOD);
        end loop;
        wait until falling_edge(SYS_CLK);

        CHECK_MODE <= IDLE;
        CHECK_REGISTER_READBACK;
        -- Set equal periods before the first period-7 match after reset so
        -- each tone can serve as the reference for the other channels.
        RESET_CHIP;
        for channel_index in LEVELS'range loop
            WRITE_REGISTER(2 * channel_index, x"07");
        end loop;
        WRITE_REGISTER(6, x"01");
        WRITE_REGISTER(11, x"01");
        WRITE_REGISTER(13, x"0C");
        for channel_index in LEVELS'range loop
            CHECK_MIXED_CHANNEL(channel_index, x"0B");
            CHECK_MIXED_CHANNEL(channel_index, x"10");
        end loop;
        report "Worst simulated DA read access " & to_string(worst_access, ns)
            & ", READ-to-INACTIVE release " & to_string(worst_release, ns) severity note;
        report "CHANNEL_A_INTEGRATION_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
