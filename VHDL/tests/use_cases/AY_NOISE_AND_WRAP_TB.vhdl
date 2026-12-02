--------------------------------------------------------------------------------
-- File: AY_NOISE_AND_WRAP_TB.vhdl
-- Description: case 49 compares noise with and without an early R6 READ. case
--              50 and case 51 compare reset and a held R10 WRITE with a counted
--              tone or envelope edge.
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

entity AY_NOISE_AND_WRAP_TB is
    generic (PROGRAM_ID : positive range 49 to 51 := 49; DELAY_CLOCK : boolean := false;
             NOISE_RISE_TIMES_FILE : string := "channel-a-noise-startup-recharge-samples.txt";
             SYS_CLK_HZ : positive := 150_000_000);
end entity AY_NOISE_AND_WRAP_TB;

architecture TESTBENCH of AY_NOISE_AND_WRAP_TB is
    constant TICK : time := 69.842 ns;
    constant RELEASED : std_logic_vector(7 downto 0) := (others => 'Z');
    signal HOST_CLK, SYS_CLK : std_logic := '0';
    signal AY_CLOCK, PIN_CLOCK, RESET_N, PIN_RESET_N, CS_N, DIR, OE_N, BDIR, BC1, DA_OE : std_logic;
    signal COMMAND, PIN_COMMAND : std_logic_vector(1 downto 0);
    signal HOST_DA, PIN_DA, DA_OUT : std_logic_vector(7 downto 0);
    signal LEVEL_A, LEVEL_B, LEVEL_C : unsigned(3 downto 0);
begin
    HOST_CLK <= (not HOST_CLK) after (TICK / 2);
    SYS_CLK <= (not SYS_CLK) after (500 ms / SYS_CLK_HZ);
    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => PROGRAM_ID)
        port map (STIMULUS_CLK => HOST_CLK, DA => HOST_DA, BDIR => BDIR, BC1 => BC1,
                  AY_RESET_N => RESET_N, AY_CS_N => CS_N, AY_CLOCK => AY_CLOCK,
                  TRANSFER_DIRECTION => DIR, TRANSFER_ENABLE_N => OE_N, TRIGGER => open);
    COMMAND <= BDIR & BC1;
    PIN_COMMAND <= transport COMMAND after 12 ns;
    PIN_RESET_N <= transport RESET_N after 12 ns;
    PIN_CLOCK <= transport AY_CLOCK after 12 ns when DELAY_CLOCK else AY_CLOCK;
    PIN_DA <= transport HOST_DA after 8 ns when ((DIR = '1') and (OE_N = '0')) else RELEASED after 8 ns;
    HOST_DA <= transport PIN_DA after 8 ns when ((DIR = '0') and (OE_N = '0')) else RELEASED after 8 ns;
    PIN_DA <= DA_OUT when (DA_OE = '1') else RELEASED;
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (SYS_CLK => SYS_CLK, CLOCK => PIN_CLOCK, RESET_N => PIN_RESET_N,
                  CHIP_SELECT_N => CS_N, A8 => '1', A9_N => '0', BDIR => PIN_COMMAND(1),
                  BC1 => PIN_COMMAND(0), DA_IN => PIN_DA, DA_OUT => DA_OUT, DA_OE => DA_OE,
                  LEVEL_A => LEVEL_A, LEVEL_B => LEVEL_B, LEVEL_C => LEVEL_C);
    assert ((DA_OE /= '1') or (DIR /= '1') or (OE_N /= '0'))
        report "AY and host both drove DA" severity failure;

    NOISE_READBACK : if (PROGRAM_ID = 49) generate
        constant WRITE_MARKERS : integer_vector := (5, 10, 15, 20, 21, 22, 27);
        constant RISE_COUNTS : integer_vector := (234, 515, 234, 515, 36, 556, 18);
        -- The two live R6 WRITEs leave the output already playing. The other
        -- windows open R10 from silence and have an expected first rise.
        constant NOISE_FIRST_RISE : time_vector := (228.192 us, 76.192 us, 228.160 us, 76.224 us, 0 ns, 0 ns, 4787.488 us);
        constant REPEATED_FIRST_RISE : time_vector := (0 ns, 76.224 us, 0 ns, 76.192 us, 0 ns, 0 ns, 4787.488 us);
        signal READS_CHECKED : natural := 0;
        signal WRITES_ENDED : natural := 0;
        signal WINDOWS_CHECKED : std_logic_vector(WRITE_MARKERS'range) := (others => '0');
    begin
        process (PIN_COMMAND)
        begin
            if ((PIN_COMMAND'last_value = "10") and (PIN_COMMAND = "00")) then
                WRITES_ENDED <= (WRITES_ENDED + 1);
            end if;
        end process;
        CAPTURE_WINDOW : for window_index in WRITE_MARKERS'range generate
            constant MARKER : positive := WRITE_MARKERS(window_index);
        begin
            process
                file recording : text open read_mode is NOISE_RISE_TIMES_FILE;
                variable samples : line;
                variable sample_index : integer;
                variable extra_sample : boolean;
                variable marker_time, recorded_time, limit_time : time;
            begin
                for line_index in 0 to window_index loop
                    readline(recording, samples);
                end loop;
                wait until (WRITES_ENDED = MARKER);
                marker_time := now;
                for edge_index in 1 to RISE_COUNTS(window_index) loop
                    read(samples, sample_index);
                    recorded_time := (marker_time + sample_index * 32 ns);
                    wait until (LEVEL_A = 15) for ((recorded_time + 3 us) - now);
                    assert (LEVEL_A'event and (LEVEL_A = 15) and (abs (now - recorded_time) <= 3 us))
                        report "case 49 noise-start reference M" & integer'image(MARKER) & " recharge " & integer'image(edge_index) &
                               " differs from its measured time" severity failure;
                    if (edge_index = 1) then
                        assert ((NOISE_FIRST_RISE(window_index) = 0 ns) or
                                (abs (now - marker_time - NOISE_FIRST_RISE(window_index)) <= 1 us))
                            report "case 49 noise-start reference first rise differs at M" & integer'image(MARKER) severity failure;
                        assert ((REPEATED_FIRST_RISE(window_index) = 0 ns) or
                                (abs (now - marker_time - REPEATED_FIRST_RISE(window_index)) <= 1 us))
                            report "case 49 repeated first rise differs at M" & integer'image(MARKER) severity failure;
                    end if;
                end loop;
                read(samples, sample_index, extra_sample);
                assert (not extra_sample) report "Extra case 49 rise in capture vector" severity failure;
                if (MARKER = 21) then
                    wait until ((WRITES_ENDED = 22) or (LEVEL_A'event and (LEVEL_A = 15)));
                    assert ((WRITES_ENDED = 22) and (abs (now - marker_time - 49.419328 ms) <= 1 us))
                        report "case 49 live-zero window ended early or had an extra rise" severity failure;
                elsif (MARKER = 27) then
                    wait until ((PIN_RESET_N = '0') or (LEVEL_A'event and (LEVEL_A = 15)));
                    assert ((PIN_RESET_N = '0') and (abs (now - marker_time - 49.419296 ms) <= 1 us))
                        report "case 49 reset-zero window ended early or had an extra rise" severity failure;
                else
                    limit_time := (marker_time + 20 ms);
                    wait until (LEVEL_A = 15) for (limit_time - now);
                    assert (not (LEVEL_A'event and (LEVEL_A = 15)))
                        report "case 49 extra rise before the end of M" & integer'image(MARKER) severity failure;
                end if;
                WINDOWS_CHECKED(window_index) <= '1';
                wait;
            end process;
        end generate;
        process
            constant EXPECTED_R6 : integer_vector := (1, 1, 1, 0, 1);
        begin
            for trial in EXPECTED_R6'range loop
                wait until (PIN_COMMAND = "01");
                wait for (16 * TICK - 12 ns);
                assert ((DA_OE = '1') and (unsigned(PIN_DA) = EXPECTED_R6(trial)) and (HOST_DA = PIN_DA))
                    report "case 49 wrong R6 readback at sample " & integer'image(trial + 1) severity failure;
                READS_CHECKED <= (trial + 1);
            end loop;
            wait;
        end process;
        process
            constant CONTROL : positive := 286496;
            constant LIVE_ZERO : positive := 707584;
            constant RESET_GAP : positive := (32768 + 16);
            constant TARGET : positive := (8 * 256 + CONTROL + RESET_GAP);
            constant SECOND_ARM : positive := (TARGET + CONTROL + RESET_GAP);
            constant START_ZERO : positive := (SECOND_ARM + TARGET + CONTROL);
            constant START_ONE : positive := (START_ZERO + LIVE_ZERO);
            constant SECOND_RESET : positive := (START_ONE + CONTROL);
            constant RESET_ZERO : positive := (SECOND_RESET + RESET_GAP + 4 * 256 + 57);
            constant END_AUDIO : positive := (RESET_ZERO + LIVE_ZERO);
            variable edges : integer_vector(0 to CONTROL / 8);
            variable count, paired : natural := 0;
            variable previous : unsigned(3 downto 0) := x"0";
        begin
            wait until rising_edge(RESET_N);
            wait for (16 * TICK);
            for tick_index in 0 to (END_AUDIO + RESET_GAP + 4 * 256 + 57 + 128) loop
                wait until falling_edge(HOST_CLK);
                if (tick_index >= END_AUDIO + RESET_GAP) then
                    assert (LEVEL_A = 0) report "case 49 calibration should be silent" severity failure;
                end if;
                if (LEVEL_A /= previous) then
                    if ((tick_index >= TARGET + 57) and (tick_index < TARGET + CONTROL)) then
                        edges(count) := (tick_index - TARGET);
                        count := (count + 1);
                    elsif ((tick_index >= SECOND_ARM + TARGET + 57) and (tick_index < START_ZERO)) then
                        assert ((paired < count) and (abs (tick_index - SECOND_ARM - TARGET - edges(paired)) <= 1))
                            report "case 49 the extra R6 READ changed a noise edge" severity failure;
                        paired := (paired + 1);
                    end if;
                end if;
                previous := LEVEL_A;
            end loop;
            assert ((READS_CHECKED = 5) and (paired = count) and (paired >= 800) and (and WINDOWS_CHECKED) = '1')
                report "case 49 incomplete R6 reads, paired edges or capture windows" severity failure;
            report "PASS case 49 five R6 readbacks, 2108 expected Channel A rises, repeated first rises and " &
                   integer'image(paired) & " paired noise transitions";
            std.env.finish;
            wait;
        end process;
    end generate;

    WRAP_TEST : if (PROGRAM_ID >= 50) generate
        type SOURCE_KIND is (WRAP, HOLD_ZERO, TONE);
        type SOURCE_LIST is array (natural range <>) of SOURCE_KIND;
        constant RESET_SOURCE : SOURCE_LIST := (WRAP,TONE, WRAP,HOLD_ZERO,TONE, HOLD_ZERO,TONE,WRAP,
            TONE,WRAP,HOLD_ZERO, WRAP,TONE, HOLD_ZERO,WRAP,TONE, WRAP,TONE,HOLD_ZERO,
            TONE,HOLD_ZERO,WRAP, TONE,WRAP);
        constant RESET_OFFSET : integer_vector := (2048,2048,2,2,2,3,3,3,4,4,4,-512,-512,4,4,4,3,3,3,2,2,2,2048,2048);
        constant MUTE_WRITE_ENTRY : integer_vector := (1024,1024,-64,-36,-32,-28,-4,-1,0,1,2,3,4,8,64,2,3,4,3,2,1024);
        signal TARGET_TIME, LAST_RESET, LAST_LIVE_WRITE : time := 0 ns;
        signal TARGET_RISES, EARLY_RISES, EARLY_FALLS, B_RISES : natural := 0;
    begin
        assert ((now <= 1 us) or ((LEVEL_C = 0) and (DA_OE = '0') and ((PROGRAM_ID = 51) or (LEVEL_B = 0))))
            report "Unexpected C, B or bus activity in the write-only trial" severity failure;
        process (RESET_N)
        begin
            if falling_edge(RESET_N) then
                LAST_RESET <= now;
            end if;
        end process;
        process (COMMAND)
            variable address_byte : std_logic_vector(7 downto 0);
        begin
            if (COMMAND = "11") then
                address_byte := HOST_DA;
            elsif ((COMMAND = "10") and (address_byte = x"08")) then
                LAST_LIVE_WRITE <= now;
            end if;
        end process;
        process (LEVEL_A, LEVEL_B, TARGET_TIME)
            variable delta : time;
        begin
            if TARGET_TIME'event then
                TARGET_RISES <= 0;
                EARLY_RISES <= 0;
                EARLY_FALLS <= 0;
                B_RISES <= 0;
            elsif (TARGET_TIME > 0 ns) then
                delta := (now - TARGET_TIME);
                if (LEVEL_A'event and (LEVEL_A = 15)) then
                    if ((delta > -100 ns) and (delta < 2 us)) then
                        assert ((delta >= 0 ns) and (delta < TICK)) report "Late or premature A rise" severity failure;
                        TARGET_RISES <= (TARGET_RISES + 1);
                    elsif ((delta >= -1280 * 8 * TICK) and (delta < (-1280 * 8 + 1) * TICK)) then
                        EARLY_RISES <= (EARLY_RISES + 1);
                    end if;
                elsif (LEVEL_A'event and (LEVEL_A = 0) and (delta >= -640 * 8 * TICK) and
                       (delta < (-640 * 8 + 1) * TICK)) then
                    EARLY_FALLS <= (EARLY_FALLS + 1);
                end if;
                if (LEVEL_B'event and (LEVEL_B = 15) and (delta >= 0 ns) and (delta < TICK)) then
                    B_RISES <= (B_RISES + 1);
                end if;
            end if;
        end process;
        process
            variable address_byte, payload : std_logic_vector(7 downto 0);
            variable source : SOURCE_KIND;
            variable target, write_entry : time;
            variable clocks, trials : positive;
            variable wraps, playing : boolean;
        begin
            if (PROGRAM_ID = 50) then trials := RESET_SOURCE'length; else trials := MUTE_WRITE_ENTRY'length; end if;
            for trial in 0 to (trials - 1) loop
                -- Find the final setup WRITE at the pins. R7=$3E starts the
                -- fixed tone. An R15 WRITE starts either envelope control.
                loop
                    wait until (COMMAND = "11");
                    address_byte := HOST_DA;
                    wait until (COMMAND = "10");
                    payload := HOST_DA;
                    wait until (COMMAND = "00");
                    exit when ((address_byte = x"0D") or ((address_byte = x"07") and (payload = x"3E")));
                end loop;
                if (address_byte = x"07") then source := TONE;
                elsif (payload = x"08") then source := WRAP;
                else
                    assert (payload = x"09") report "Unexpected hold shape" severity failure;
                    source := HOLD_ZERO;
                end if;
                if (source = TONE) then clocks := 2501; else clocks := 8197; end if;
                wait until rising_edge(AY_CLOCK);
                target := (now + (clocks - 1) * 8 * TICK);
                TARGET_TIME <= target;
                wait for (target - now);
                wait for 1 ps;
                assert ((AY_CLOCK = '1') and (AY_CLOCK'last_event = 1 ps))
                    report "Target is not an AY clock rise" severity failure;
                if (PROGRAM_ID = 50) then
                    assert (source = RESET_SOURCE(trial)) report "Wrong case 50 setup" severity failure;
                    wait for (2500 * TICK);
                    assert ((LAST_RESET = target + RESET_OFFSET(trial) * TICK) and (LEVEL_A = 0) and
                            (TARGET_RISES = boolean'pos((source /= HOLD_ZERO) and (RESET_OFFSET(trial) > 0))))
                        report "case 50 reset or level-15 rise at trial " & integer'image(trial + 1) severity failure;
                    if (source = TONE) then
                        assert ((EARLY_RISES = 1) and (EARLY_FALLS = 1))
                            report "case 50 missing preceding period-80 cycle" severity failure;
                    end if;
                else
                    wraps := ((trial /= 1) and (trial /= 16));
                    assert ((source = WRAP) = wraps) report "Wrong case 51 shape" severity failure;
                    if (MUTE_WRITE_ENTRY(trial) = 2) then
                        -- mute timing reference trials 11 and 20 muted A during WRITE. Trial 16
                        -- wrote the existing envelope setting. B wrapped in all three.
                        if (trial = 15) then payload := x"10"; else payload := x"00"; end if;
                        wait for ((target + 2 us) - now);
                        write_entry := (now - PIN_COMMAND'last_event - target);
                        assert ((PIN_COMMAND = "10") and (write_entry >= 96 ns) and (write_entry <= 160 ns) and
                                (PIN_DA = payload) and (PIN_DA'last_event >= 1 us) and
                                (LEVEL_A = 15 * boolean'pos(payload = x"10")) and (LEVEL_A'last_event >= 1 us) and
                                (LEVEL_B = 15) and (LEVEL_B'last_event >= 1 us))
                            report "case 51 A/B did not distinguish the R10 data throughout the 1-2 us in-WRITE window at trial " &
                                   integer'image(trial + 1) severity failure;
                        wait on PIN_COMMAND for ((target + 2400 ns) - now);
                        assert ((PIN_COMMAND = "00") and ((now - target) >= 2336 ns) and ((now - target) <= 2400 ns))
                            report "case 51 +2 WRITE exit outside the mute timing reference timing window" severity failure;
                    end if;
                    for age_index in 0 to 1 loop
                        if (age_index = 0) then wait for ((target + 128 * TICK + 1 ps) - now);
                        else wait for (1920 * TICK); end if;
                        playing := ((trial = 15) or ((now - target) < MUTE_WRITE_ENTRY(trial) * TICK));
                        assert ((LEVEL_B = 15 * boolean'pos(wraps)) and (LEVEL_A = 15 * boolean'pos(wraps and playing)))
                            report "case 51 R10 mute changed the wrong channel at trial " & integer'image(trial + 1) severity failure;
                    end loop;
                    assert ((LAST_LIVE_WRITE = target + MUTE_WRITE_ENTRY(trial) * TICK) and
                            (B_RISES = boolean'pos(wraps)) and (wraps or (TARGET_RISES = 0)) and
                            ((MUTE_WRITE_ENTRY(trial) > -4) or (TARGET_RISES = 0)) and
                            ((not wraps) or (MUTE_WRITE_ENTRY(trial) < 2) or (TARGET_RISES = 1)))
                        report "case 51 unexpected wrap at trial " & integer'image(trial + 1) severity failure;
                end if;
            end loop;
            report "PASS E" & integer'image(PROGRAM_ID) & " checked " & integer'image(trials) & " targets";
            std.env.finish;
            wait;
        end process;
    end generate;
end architecture TESTBENCH;
