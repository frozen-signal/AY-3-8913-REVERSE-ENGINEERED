--------------------------------------------------------------------------------
-- File: AY_WRITE_WIDTH_TB.vhdl
-- Description: Vary the WRITE pulse width and check register transactions and
--              envelope restart timing after a same-value R15 write.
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

entity AY_WRITE_WIDTH_TB is
    generic (
        MODE      : positive := 45;
        SYS_CLK_HZ : positive := 150_000_000
    );
end entity AY_WRITE_WIDTH_TB;

architecture TESTBENCH of AY_WRITE_WIDTH_TB is
    constant TICK : time := 69_841_280 fs;
    constant CORE_TICK : time := (1 sec / SYS_CLK_HZ);
    constant SHORT_WRITES : positive := (2 + (4 * boolean'pos(MODE = 45)));
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    constant RELEASED : BUS_BYTE := (others => 'Z');
    type BYTES is array (natural range <>) of BUS_BYTE;
    constant ADDRESSES : BYTES := (x"00", x"00", x"00", x"00", x"07", x"0B", x"0C", x"08", x"0D", x"0D", x"08");
    constant PAYLOADS : BYTES := (x"A5", x"A5", x"5A", x"5A", x"3F", x"10", x"00", x"10", x"0C", x"0C", x"00");
    constant DWELLS : integer_vector := (256, 2048, 256, 2048, 256, 256, 256, 256, 21_504, 36_864, 256);
    signal STIMULUS_CLK, CORE_CLK : std_logic := '0';
    signal BDIR, BC1, AY_CLOCK, AY_RESET_N, AY_CS_N, TRANSFER_DIRECTION, TRANSFER_ENABLE_N, TRIGGER : std_logic;
    signal COMMAND, AY_PIN_COMMAND : std_logic_vector(1 downto 0);
    signal AY_PIN_RESET_N, DEVICE_OE : std_logic;
    signal HOST_BUS, AY_PIN_DATA, DEVICE_DATA : BUS_BYTE;
    signal LEVEL_A, LEVEL_B, LEVEL_C : unsigned(3 downto 0);
    signal ADDRESS_EDGES, WRITE_EDGES, READ_EDGES : natural := 0;
    signal MEASURED_RESTARTS : natural := 0;
begin
    assert ((MODE = 45) or (MODE = 47)) report "Expected write-width case case 45 or case 47" severity failure;
    STIMULUS_CLK <= (not STIMULUS_CLK) after (TICK / 2);
    CORE_CLK <= (not CORE_CLK) after (CORE_TICK / 2);
    U_HOST : entity work.AY_TEST_HOST
        generic map (PROGRAM_ID => MODE)
        port map (STIMULUS_CLK => STIMULUS_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
                  AY_CLOCK => AY_CLOCK, AY_CS_N => AY_CS_N, AY_RESET_N => AY_RESET_N,
                  TRANSFER_DIRECTION => TRANSFER_DIRECTION, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, TRIGGER => TRIGGER);
    COMMAND <= (BDIR & BC1);
    AY_PIN_COMMAND <= transport COMMAND after 12 ns;
    AY_PIN_RESET_N <= transport AY_RESET_N after 12 ns;
    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    HOST_BUS <= transport to_x01(AY_PIN_DATA) after 8 ns when ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N, CHIP_SELECT_N => AY_CS_N,
                  BDIR => AY_PIN_COMMAND(1), BC1 => AY_PIN_COMMAND(0), A8 => '1', A9_N => '0',
                  DA_IN => AY_PIN_DATA, DA_OUT => DEVICE_DATA, DA_OE => DEVICE_OE,
                  LEVEL_A => LEVEL_A, LEVEL_B => LEVEL_B, LEVEL_C => LEVEL_C);
    AY_PIN_DATA <= DEVICE_DATA when (DEVICE_OE = '1') else RELEASED;
    assert (not ((DEVICE_OE = '1') and (TRANSFER_ENABLE_N = '0') and (TRANSFER_DIRECTION = '1')))
        report "Both sides driving the AY bus" severity failure;

    process (AY_PIN_COMMAND)
    begin
        if (AY_PIN_COMMAND'event) then
            case AY_PIN_COMMAND is
                when "11" => ADDRESS_EDGES <= (ADDRESS_EDGES + 1);
                when "10" => WRITE_EDGES <= (WRITE_EDGES + 1);
                when "01" => READ_EDGES <= (READ_EDGES + 1);
                when others => null;
            end case;
        end if;
    end process;

    process (AY_CLOCK)
        variable prior_edge : time := 0 ns;
    begin
        if (rising_edge(AY_CLOCK) or falling_edge(AY_CLOCK)) then
            if (prior_edge /= 0 ns) then
                assert ((now - prior_edge) = (4 * TICK)) report "AY clock changed" severity failure;
            end if;
            prior_edge := now;
        end if;
    end process;

    process
        -- shape-restart reference fit the first step and wrap three ways, each relative to WRITE exit.
        type ONSET_TABLE is array (1 to 4) of time_vector(1 to 3);
        constant RESTART_FIRST_STEP : ONSET_TABLE :=
            ((147287485136 fs, 147387485136 fs, 147262485136 fs),
             (147334290745 fs, 147509290745 fs, 147159290745 fs),
             (147511455948 fs, 147586455948 fs, 147461455948 fs),
             (147535613120 fs, 147560613120 fs, 147435613120 fs));
        constant RESTART_WRAP : ONSET_TABLE :=
            ((2292991800526 fs, 2293266800526 fs, 2292941800526 fs),
             (2293145948827 fs, 2293095948827 fs, 2293345948827 fs),
             (2293130738684 fs, 2292855738684 fs, 2292855738684 fs),
             (2292860824859 fs, 2292810824859 fs, 2292610824859 fs));
        constant SHAPE_WRITE_WIDTH : integer_vector(1 to 4) := (32, 30, 30, 32);
        variable write_start, write_end, clear_at, first_step, wrap : time;
        variable reference_step, reference_wrap, reference_clock_phase : time;
        variable clock_phase, first_write_end : time;
    begin
        for trial in 1 to 4 loop
            -- The eighth of the nine WRITEs in each trial repeats R15.
            for write_number in 1 to 8 loop
                wait until (AY_PIN_COMMAND = "10");
                if (write_number = 7) then
                    wait until (AY_PIN_COMMAND /= "10");
                    first_write_end := now;
                end if;
            end loop;
            assert ((AY_PIN_DATA = x"0C") and (LEVEL_A = 10))
                report "R15 target did not start at level 10 with shape $0C" severity failure;
            write_start := now;
            wait until ((LEVEL_A = 0) or (AY_PIN_COMMAND /= "10"));
            assert ((LEVEL_A = 0) and (AY_PIN_COMMAND = "10"))
                report "R15 rewrite ended before the modeled level cleared" severity failure;
            clear_at := now;
            wait until (AY_PIN_COMMAND /= "10");
            write_end := now;
            clock_phase := AY_CLOCK'last_event;
            if (AY_CLOCK = '0') then
                clock_phase := (clock_phase + (4 * TICK));
            end if;
            wait until (LEVEL_A = 1);
            first_step := (now - write_end);
            wait until (LEVEL_A = 15);
            wait until (LEVEL_A = 0);
            wrap := (now - write_end);
            if (trial = 1) then
                reference_step := first_step;
                reference_wrap := wrap;
                reference_clock_phase := clock_phase;
            else
                assert ((clock_phase = reference_clock_phase) and
                        (abs(first_step - reference_step) <= CORE_TICK) and
                        (abs(wrap - reference_wrap) <= CORE_TICK))
                    report "R15 WRITE exit, next step or first wrap changed phase" severity failure;
            end if;
            if (MODE = 47) then
                assert ((write_end - first_write_end) = (2688 * 8 * TICK))
                    report "case 47 same-value R15 WRITEs must end 2688 AY clocks apart" severity failure;
                assert ((write_end - write_start) = (SHAPE_WRITE_WIDTH(trial) * TICK)) report "case 47 shape-restart reference WRITE width" severity failure;
                for fit in 1 to 3 loop
                    assert ((abs(first_step - RESTART_FIRST_STEP(trial)(fit)) <= 2 us) and
                            (abs(wrap - RESTART_WRAP(trial)(fit)) <= 2 us))
                        report "case 47 shape-restart reference trial " & integer'image(trial) & " first step " & time'image(first_step) &
                               ", wrap " & time'image(wrap) & " differ from pin fit " & integer'image(fit) severity failure;
                end loop;
            end if;
            report "R15 trial " & natural'image(trial) & " width " & time'image(write_end - write_start) &
                   " clear after entry " & time'image(clear_at - write_start) &
                   " exit after AY clock rise " & time'image(clock_phase) &
                   " first step after exit " & time'image(first_step) & " first wrap after exit " & time'image(wrap);
            MEASURED_RESTARTS <= trial;
            wait until (AY_PIN_COMMAND = "10"); -- R10 mute
        end loop;
        wait;
    end process;

    process
        variable release_at, tx_at, origin, expected_tx : time;
        variable read_slot, short_strobe, receive_enabled : boolean;
        variable entry_tick, disable_tick, frame_cell : natural;
        variable expected_command : std_logic_vector(1 downto 0);
        variable reply : BUS_BYTE;
        variable marker : std_logic;
        variable level, prior_level, changes, last_change, first_change, wrap : natural;
        variable reference_first_change, reference_wrap : natural := 0;
        variable controls_seen, candidates_seen : natural := 0;
    begin
        wait until rising_edge(AY_RESET_N);
        release_at := now;
        assert (release_at >= (8192 * TICK)) report "Startup reset too short" severity failure;
        expected_tx := (release_at + (21 * TICK));
        origin := (expected_tx + (4 * TICK));
        for trial in 0 to 3 loop
            for slot in ADDRESSES'range loop
                read_slot := ((slot = 1) or (slot = 3));
                short_strobe := (((trial = 1) or (trial = 2)) and
                                 ((slot = 9) or ((MODE = 45) and ((slot = 0) or (slot = 2)))));
                entry_tick := (20 + (2 * boolean'pos(short_strobe)));
                disable_tick := 56;
                if read_slot then
                    disable_tick := 16;
                end if;
                reply := PAYLOADS(slot);
                wait until falling_edge(TRANSFER_ENABLE_N);
                tx_at := now;
                assert (tx_at = expected_tx) report "Issue or following command moved" severity failure;
                if ((slot = 0) or (slot = 2) or (slot = 9)) then
                    if short_strobe then
                        candidates_seen := (candidates_seen + 1);
                    else
                        controls_seen := (controls_seen + 1);
                    end if;
                    report "trial " & natural'image(trial + 1) & " " & REGISTER_NAME(ADDRESSES(slot)) &
                           " WRITE end from first address " & time'image(tx_at + (52 * TICK) - origin) &
                           " width ticks " & natural'image(52 - entry_tick);
                end if;
                changes := 0;
                prior_level := 0;
                last_change := 0;
                first_change := 0;
                wrap := 0;
                for elapsed in 0 to (DWELLS(slot) - 6) loop
                    wait until falling_edge(STIMULUS_CLK);
                    expected_command := "00";
                    if ((elapsed >= 4) and (elapsed < 12)) then
                        expected_command := "11";
                    elsif ((not read_slot) and (elapsed >= entry_tick) and (elapsed < 52)) then
                        expected_command := "10";
                    elsif (read_slot and (elapsed >= 21) and (elapsed < 39)) then
                        expected_command := "01";
                    end if;
                    receive_enabled := (read_slot and (elapsed >= 33) and (elapsed < 38));
                    assert ((AY_PIN_COMMAND = expected_command) and (AY_CS_N = '0') and (AY_RESET_N = '1') and
                            ((TRANSFER_ENABLE_N = '0') = ((elapsed < disable_tick) or receive_enabled)) and
                            ((TRANSFER_DIRECTION = '1') = (elapsed < (disable_tick + 5))))
                        report "Command or ownership at trial " & natural'image(trial + 1) &
                               " slot " & natural'image(slot) & " tick " & natural'image(elapsed) &
                               " command " & to_string(AY_PIN_COMMAND) & " DIR " & std_logic'image(TRANSFER_DIRECTION) &
                               " /OE " & std_logic'image(TRANSFER_ENABLE_N) severity failure;
                    if (elapsed < 16) then
                        assert ((HOST_BUS = ADDRESSES(slot)) and (AY_PIN_DATA = ADDRESSES(slot))) severity failure;
                    elsif ((not read_slot) and (elapsed < 56)) then
                        assert ((HOST_BUS = PAYLOADS(slot)) and (AY_PIN_DATA = PAYLOADS(slot)))
                            report "Write data changed during setup, pulse or hold" severity failure;
                    elsif receive_enabled then
                        assert (HOST_BUS = reply) report "Incorrect return through the host driver" severity failure;
                    elsif (elapsed >= (disable_tick + 4)) then
                        assert (HOST_BUS = RELEASED) report "Host still driving after release" severity failure;
                    end if;
                    marker := '0';
                    if ((not read_slot) and (elapsed >= 52) and (elapsed < 116)) then
                        marker := '1';
                    elsif (read_slot and (elapsed >= 38)) then
                        frame_cell := ((elapsed - 38) / 128);
                        case frame_cell is
                            when 0 | 10 => marker := '1';
                            when 1 to 8 => marker := reply(frame_cell - 1);
                            when others => null;
                        end case;
                    end if;
                    assert (TRIGGER = marker) report "marker WRITE marker or full R0 frame changed" severity failure;
                    assert ((LEVEL_B = 0) and (LEVEL_C = 0)) report "Unwanted channel output" severity failure;
                    if (slot = 9) then
                        level := to_integer(LEVEL_A);
                        if (elapsed = 15) then
                            assert ((level >= 9) and (level <= 11)) report "R15 rewrite outside the running ramp" severity failure;
                        elsif (elapsed = 52) then
                            assert (level = 0) report "Envelope did not restart at zero" severity failure;
                        elsif ((elapsed > 52) and (level /= prior_level)) then
                            assert (level = ((prior_level + 1) mod 16)) report "Incorrect shape after R15" severity failure;
                            if (changes = 0) then
                                first_change := (elapsed - 52);
                            else
                                assert ((elapsed - last_change) >= 2047 and (elapsed - last_change) <= 2049)
                                    report "Wrong period after the restart" severity failure;
                            end if;
                            if (level = 0) then
                                wrap := (elapsed - 52);
                            end if;
                            changes := (changes + 1);
                            last_change := elapsed;
                            prior_level := level;
                        end if;
                    end if;
                end loop;
                if (slot = 9) then
                    assert ((first_change > 0) and (wrap > first_change) and (changes >= 17)) severity failure;
                    if (trial = 0) then
                        reference_first_change := first_change;
                        reference_wrap := wrap;
                    else
                        assert ((abs(first_change - reference_first_change) <= 1) and (abs(wrap - reference_wrap) <= 1))
                            report "Envelope phase differs from the first 32-tick control by more than one host tick" severity failure;
                    end if;
                    report "trial " & natural'image(trial + 1) & " first envelope step and wrap after R15 exit " &
                           time'image(first_change * TICK) & " " & time'image(wrap * TICK);
                end if;
                expected_tx := (tx_at + (DWELLS(slot) * TICK));
            end loop;
            wait until falling_edge(AY_RESET_N);
            if (trial < 3) then
                assert (now = (expected_tx - (5 * TICK))) severity failure;
                release_at := (now + (8192 * TICK));
                wait until rising_edge(AY_RESET_N);
                assert (now = release_at) report "Warm reset width changed" severity failure;
                expected_tx := (release_at + (21 * TICK));
            else
                assert (now = (expected_tx + (52 * TICK))) report "Final park time changed" severity failure;
            end if;
        end loop;
        for clock_index in 1 to 128 loop
            wait until falling_edge(STIMULUS_CLK);
            assert ((COMMAND = "00") and (AY_RESET_N = '0') and (AY_CS_N = '0') and (TRANSFER_ENABLE_N = '1') and
                    (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED) and (TRIGGER = '0')) severity failure;
        end loop;
        assert ((ADDRESS_EDGES = 44) and (WRITE_EDGES = 36) and (READ_EDGES = 8) and
                (controls_seen = (12 - SHORT_WRITES)) and (candidates_seen = SHORT_WRITES) and
                (MEASURED_RESTARTS = 4)) report "Unexpected bus edges or trial coverage" severity failure;
        report "PASS E" & positive'image(MODE) & " 44 addresses, 36 WRITEs (" & positive'image(SHORT_WRITES) &
               " short), eight R0 frames and four R15 rewrite commands.";
        std.env.stop;
        wait;
    end process;
end architecture TESTBENCH;
