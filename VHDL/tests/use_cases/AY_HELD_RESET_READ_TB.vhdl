--------------------------------------------------------------------------------
-- File: AY_HELD_RESET_READ_TB.vhdl
-- Description: Check readback from a held register address across reset,
--              deselection and reselection.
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
use std.env.all;

entity AY_HELD_RESET_READ_TB is
    generic (
        DRIVE_FIRST_HELD_ZERO : boolean := false;
        MODE : natural range 33 to 38 := 33;
        DRIVE_SAVED_R0_AFTER_RESELECT : boolean := false;
        R2_RESELECT_REPLY : string := "replica";
        ADDRESS_ONLY_REPLY : string := "replica";
        REJECTED_ADDRESS_REPLY : string := "replica";
        SYS_CLK_HZ : positive := 150_000_000
    );
end entity AY_HELD_RESET_READ_TB;

architecture TESTBENCH of AY_HELD_RESET_READ_TB is
    constant TICK : time := 69_841_280 fs;
    constant MODE_NAME : string := "E" & natural'image(MODE);
    type WINDOW_KIND is (FIRST_READ, IDLE_WINDOW, FRESH_ZERO, FRESH_SEED, MATCHED_HELD, FRESH_R2, REJECTED_SELECTED);
    subtype BYTE_VALUE is std_logic_vector(7 downto 0);
    constant RELEASED : BYTE_VALUE := (others => 'Z');
    constant FORCE_RELEASE : boolean := (((MODE = 36) and (R2_RESELECT_REPLY = "release")) or
                                         ((MODE = 37) and (ADDRESS_ONLY_REPLY = "release")));
    signal STIMULUS_CLK, CORE_CLK : std_logic := '0';
    signal HOST_BUS, AY_PIN_DATA, DEVICE_DATA : BYTE_VALUE;
    signal BDIR, BC1, AY_CLOCK, AY_CS_N, AY_RESET_N, TRANSFER_DIRECTION, TRANSFER_ENABLE_N, TRIGGER : std_logic;
    signal DEVICE_DRIVE, AY_PIN_RESET_N, AY_PIN_CS_N : std_logic;
    signal COMMAND, AY_PIN_COMMAND : std_logic_vector(1 downto 0);
    signal FIRST_HELD : boolean := false;
    signal ALTERNATE_REPLY : boolean := (((MODE <= 34) and DRIVE_FIRST_HELD_ZERO) or
                                         ((MODE = 35) and DRIVE_SAVED_R0_AFTER_RESELECT) or
                                         ((MODE = 36) and ((R2_RESELECT_REPLY = "r0") or (R2_RESELECT_REPLY = "r2"))) or
                                         ((MODE = 37) and ((ADDRESS_ONLY_REPLY = "last_read") or (ADDRESS_ONLY_REPLY = "address"))));
    signal ALTERNATE_DATA : BYTE_VALUE := x"00";
    signal ALTERNATE_DRIVE : std_logic;
    signal DESELECT_PULSES, RESET_RELEASES : natural := 0;
    signal ADDRESS_STROBES, WRITE_STROBES, READ_STROBES, RECEIVE_WINDOWS : natural := 0;
begin
    STIMULUS_CLK <= (not STIMULUS_CLK) after (TICK / 2);
    CORE_CLK <= (not CORE_CLK) after ((1 sec / SYS_CLK_HZ) / 2);
    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => MODE)
        port map (STIMULUS_CLK => STIMULUS_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
                  AY_RESET_N => AY_RESET_N, AY_CS_N => AY_CS_N, AY_CLOCK => AY_CLOCK,
                  TRANSFER_DIRECTION => TRANSFER_DIRECTION, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, TRIGGER => TRIGGER);
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N,
                  CHIP_SELECT_N => AY_PIN_CS_N, BDIR => AY_PIN_COMMAND(1), BC1 => AY_PIN_COMMAND(0),
                  A8 => '1', A9_N => '0', DA_IN => AY_PIN_DATA, DA_OUT => DEVICE_DATA,
                  DA_OE => DEVICE_DRIVE, LEVEL_A => open, LEVEL_B => open, LEVEL_C => open);

    COMMAND <= (BDIR & BC1);
    AY_PIN_COMMAND <= transport COMMAND after 12 ns;
    AY_PIN_RESET_N <= transport AY_RESET_N after 12 ns;
    AY_PIN_CS_N <= transport AY_CS_N after 12 ns;
    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    HOST_BUS <= transport to_x01(AY_PIN_DATA) after 8 ns when ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    -- Only a requested comparison substitutes its first held reply for the production pins.
    AY_PIN_DATA <= ALTERNATE_DATA when (ALTERNATE_DRIVE = '1') else
                   DEVICE_DATA when ((DEVICE_DRIVE = '1') and (not (FIRST_HELD and FORCE_RELEASE))) else RELEASED;
    BUS_BASELINE : if (MODE = 33) generate
        AY_PIN_DATA <= "LLLLLLLH";
    else generate
        process (AY_PIN_DATA, AY_PIN_CS_N)
            variable retained : BYTE_VALUE := (others => 'L');
        begin
            if ((MODE = 35) and (AY_PIN_CS_N = '1')) then
                retained := (others => 'L');
            else
                for bit_index in retained'range loop
                    case AY_PIN_DATA(bit_index) is
                        when '1' => retained(bit_index) := 'H';
                        when '0' => retained(bit_index) := 'L';
                        when others => null;
                    end case;
                end loop;
            end if;
            AY_PIN_DATA <= retained;
        end process;
    end generate;
    -- Apply the comparison driver only to the first held READ in each trial.
    ALTERNATE_DRIVE <= '1' when (ALTERNATE_REPLY and FIRST_HELD and (AY_PIN_CS_N = '0') and
                                  (AY_PIN_RESET_N = '1') and (AY_PIN_COMMAND = "01")) else '0';

    process (AY_CS_N, AY_RESET_N)
    begin
        if rising_edge(AY_CS_N) then
            DESELECT_PULSES <= (DESELECT_PULSES + 1);
        end if;
        if rising_edge(AY_RESET_N) then
            RESET_RELEASES <= (RESET_RELEASES + 1);
        end if;
    end process;

    RESELECT_BUS : if (MODE >= 35) generate
        assert ((AY_CS_N /= '1') or ((AY_RESET_N = '1') and (COMMAND = "00") and
                (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED)))
            report "Bus moved during the /CS handoff" severity failure;
    end generate;

    process (COMMAND, TRANSFER_DIRECTION)
        variable read_exit : time := 0 ns;
    begin
        if (COMMAND'event and (now > 1 us)) then
            if (COMMAND /= "00") then
                assert ((COMMAND'last_value = "00") and (AY_RESET_N = '1') and (AY_CS_N = '0'))
                    report "Command outside selected, recovered INACTIVE" severity failure;
                case COMMAND is
                    when "11" => ADDRESS_STROBES <= (ADDRESS_STROBES + 1);
                    when "10" => WRITE_STROBES <= (WRITE_STROBES + 1);
                    when "01" =>
                        READ_STROBES <= (READ_STROBES + 1);
                        assert ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
                            report "Host still driving at READ entry" severity failure;
                    when others => assert false report "Unknown bus command" severity failure;
                end case;
            elsif (COMMAND'last_value = "01") then
                read_exit := now;
            end if;
        end if;
        if (TRANSFER_DIRECTION'event and (now > 1 us)) then
            assert ((TRANSFER_ENABLE_N = '1') and (TRANSFER_ENABLE_N'last_event >= (4 * TICK)))
                report "Direction changed before isolation" severity failure;
            if ((TRANSFER_DIRECTION = '1') and (read_exit /= 0 ns)) then
                assert ((now - read_exit) >= (16 * TICK)) report "Host reclaimed DA too soon" severity failure;
            end if;
        end if;
    end process;
    assert (((DEVICE_DRIVE /= '1') and (ALTERNATE_DRIVE /= '1')) or (TRANSFER_DIRECTION /= '1') or (TRANSFER_ENABLE_N /= '0'))
        report "AY and host enabled together" severity failure;

    process (STIMULUS_CLK)
        variable previous_command : std_logic_vector(1 downto 0) := "00";
        variable read_entry, write_exit : time := 0 ns;
        variable receiving, previously_receiving : boolean := false;
        variable sampled_byte : BYTE_VALUE := x"00";
        variable expected_level : std_logic;
        variable slot : natural;
    begin
        if (falling_edge(STIMULUS_CLK) and (now > 1 us)) then
            receiving := ((TRANSFER_ENABLE_N = '0') and (TRANSFER_DIRECTION = '0'));
            if (receiving and not previously_receiving) then
                -- The idle comparison also samples and reports the bus.
                read_entry := (now - (12 * TICK));
                RECEIVE_WINDOWS <= (RECEIVE_WINDOWS + 1);
            end if;
            previously_receiving := receiving;
            if ((COMMAND = "00") and (previous_command = "10")) then
                write_exit := now;
            end if;
            previous_command := COMMAND;
            expected_level := '0';
            if ((write_exit /= 0 ns) and ((now - write_exit) < (64 * TICK))) then
                expected_level := '1';
            end if;
            if ((read_entry /= 0 ns) and ((now - read_entry) = (16 * TICK))) then
                sampled_byte := HOST_BUS;
            elsif ((read_entry /= 0 ns) and ((now - read_entry) >= (17 * TICK))) then
                slot := (now - read_entry - (17 * TICK)) / (128 * TICK);
                case slot is
                    when 0 | 10 => expected_level := '1';
                    when 1 to 8 => expected_level := sampled_byte(slot - 1);
                    when others => null;
                end case;
            end if;
            assert (TRIGGER = expected_level) report "Incorrect marker write marker or sampled-byte frame" severity failure;
        end if;
    end process;

    process
        variable time_origin, last_handoff : time := 0 ns;
        variable read_number : natural := 0;

        procedure check_strobe(code : std_logic_vector(1 downto 0); data : BYTE_VALUE; ticks : positive) is
            variable entry_time : time;
        begin
            wait until (COMMAND /= "00");
            entry_time := now;
            if (time_origin = 0 ns) then
                time_origin := now;
            end if;
            assert ((COMMAND = code) and (AY_PIN_DATA = data) and (TRANSFER_ENABLE_N = '0') and (TRANSFER_DIRECTION = '1'))
                report "Unexpected address, write or bus owner" severity failure;
            wait until (COMMAND /= code);
            assert ((COMMAND = "00") and ((now - entry_time) = (ticks * TICK)) and (AY_PIN_DATA = data))
                report "Bad address/write width, data or exit" severity failure;
        end procedure;

        procedure check_read(expected_byte : BYTE_VALUE; matched : boolean) is
            variable entry_time : time;
        begin
            wait until (COMMAND /= "00");
            entry_time := now;
            read_number := (read_number + 1);
            assert ((COMMAND = "01") and ((MODE /= 33) or (AY_PIN_DATA(0) = 'H')))
                report "Missing held/primed entry or released DA0 before READ" severity failure;
            if FIRST_HELD then
                assert ((entry_time - last_handoff) >= (16 * TICK)) report "Short handoff recovery" severity failure;
            end if;
            if ((MODE = 35) and FIRST_HELD) then
                assert (((entry_time - last_handoff) = (21 * TICK)) and (to_x01(AY_PIN_DATA) = x"00"))
                    report "Wrong unprimed case 11 baseline or reselect-to-READ delay" severity failure;
                report MODE_NAME & " unprimed held entry " & time'image(entry_time - time_origin);
            end if;
            wait until falling_edge(TRANSFER_ENABLE_N);
            assert (((now - entry_time) = (12 * TICK)) and (TRANSFER_DIRECTION = '0')) report "Wrong receive window" severity failure;
            wait for (4 * TICK);
            assert (((DEVICE_DRIVE = '1') = matched) and (HOST_BUS = expected_byte))
                report "Unexpected device enable or sampled data at READ " & natural'image(read_number) severity failure;
            report MODE_NAME & " READ " & natural'image(read_number) & " entry " & time'image(entry_time - time_origin) &
                   " byte " & to_hstring(HOST_BUS);
            wait until (COMMAND /= "01");
            assert ((COMMAND = "00") and ((now - entry_time) = (18 * TICK)) and
                    (TRANSFER_ENABLE_N = '1') and (TRANSFER_ENABLE_N'last_event = TICK)) report "Bad READ exit" severity failure;
        end procedure;

        procedure check_primed_read(address_byte, expected_byte : BYTE_VALUE; matched : boolean) is
        begin
            check_strobe("11", address_byte, 8);
            wait for (6 * TICK);
            assert ((COMMAND = "00") and (AY_PIN_DATA = x"01") and (TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0'))
                report "Missing INACTIVE prime after the address" severity failure;
            check_read(expected_byte, matched);
        end procedure;

        procedure check_conditioned_window(kind : WINDOW_KIND; prime_byte, selected_byte : BYTE_VALUE;
                                           constant FIRST_ADDRESS_VALID : in boolean := (MODE >= 35)) is
            constant FRESH_ADDRESS : boolean := ((kind = FRESH_ZERO) or (kind = FRESH_SEED) or (kind = FRESH_R2));
            constant CORE_DRIVES : boolean := (FRESH_ADDRESS or (kind = MATCHED_HELD) or
                                               ((kind = FIRST_READ) and FIRST_ADDRESS_VALID));
            variable prime_time, entry_time : time;
            variable expected_code : std_logic_vector(1 downto 0) := "01";
            variable expected_byte : BYTE_VALUE := selected_byte;
            variable before_prime : BYTE_VALUE := (prime_byte xor x"01");
        begin
            if FRESH_ADDRESS then
                before_prime := x"00";
                if (kind = FRESH_R2) then
                    before_prime := x"02";
                end if;
                check_strobe("11", before_prime, 8);
            end if;
            if (kind = IDLE_WINDOW) then
                expected_code := "00";
            end if;
            if (((not CORE_DRIVES) and (not ((kind = FIRST_READ) and ALTERNATE_REPLY))) or
                ((kind = FIRST_READ) and FORCE_RELEASE)) then
                expected_byte := prime_byte;
            end if;
            wait until ((HOST_BUS = prime_byte) and (TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0'));
            prime_time := now;
            assert ((HOST_BUS'last_value = before_prime) and (COMMAND = "00") and (AY_CS_N = '0') and
                    (COMMAND'last_event >= (4 * TICK))) report "Wrong idle data or command at the prime edge" severity failure;
            wait for 9 ns;
            assert (AY_PIN_DATA = prime_byte) report "Prime failed to reach the AY bus" severity failure;
            wait until rising_edge(TRANSFER_ENABLE_N);
            assert (((now - prime_time) = (4 * TICK)) and (HOST_BUS = prime_byte) and
                    (AY_PIN_DATA = prime_byte) and (TRANSFER_DIRECTION = '1') and (COMMAND = "00"))
                report "Incorrect DA0 prime duration or command" severity failure;
            wait until (HOST_BUS = RELEASED);
            assert (((now - prime_time) = (8 * TICK)) and (TRANSFER_ENABLE_N = '1') and (COMMAND = "00"))
                report "host did not release before READ" severity failure;
            wait until falling_edge(TRANSFER_DIRECTION);
            entry_time := now;
            wait for 1 ns;
            assert (((entry_time - prime_time) = (9 * TICK)) and (COMMAND = expected_code) and
                    (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED) and (to_x01(AY_PIN_DATA) = prime_byte))
                report "Host or strobes incorrect at conditioned window entry" severity failure;
            for bit_index in AY_PIN_DATA'range loop
                assert ((AY_PIN_DATA(bit_index) = 'L') or (AY_PIN_DATA(bit_index) = 'H'))
                    report "Strong driver present before the command reached the AY pins" severity failure;
            end loop;
            if ((kind = FIRST_READ) or ((MODE >= 36) and (kind = IDLE_WINDOW)) or
                ((MODE >= 37) and ((kind = MATCHED_HELD) or (kind = REJECTED_SELECTED)))) then
                assert ((entry_time - last_handoff) = (46 * TICK))
                    report "Incorrect handoff-to-conditioned-READ delay" severity failure;
            end if;
            wait until falling_edge(TRANSFER_ENABLE_N);
            assert (((now - entry_time) = (12 * TICK)) and (TRANSFER_DIRECTION = '0') and (COMMAND = expected_code))
                report "Incorrect conditioned receiver enable" severity failure;
            wait for (4 * TICK);
            assert ((HOST_BUS = expected_byte) and ((DEVICE_DRIVE = '1') = CORE_DRIVES))
                report "Wrong conditioned drive or sampled byte for " & WINDOW_KIND'image(kind) severity failure;
            if (MODE = 38) then
                assert ((ALTERNATE_DRIVE = '1') = ((kind = FIRST_READ) and ALTERNATE_REPLY))
                    report "Unexpected simulated driver in an case 38 comparison" severity failure;
            end if;
            report MODE_NAME & " " & WINDOW_KIND'image(kind) & " entry " & time'image(entry_time - time_origin) &
                   " byte " & to_hstring(HOST_BUS);
            wait until rising_edge(TRANSFER_ENABLE_N);
            assert (((now - entry_time) = (17 * TICK)) and (COMMAND = expected_code))
                report "Incorrect conditioned receiver isolation" severity failure;
            wait for (TICK + 1 ns);
            assert ((COMMAND = "00") and (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED))
                report "Conditioned window did not finish isolated" severity failure;
            if (kind = IDLE_WINDOW) then
                assert (COMMAND'last_event >= (now - prime_time)) report "Command pulse in the idle control" severity failure;
            else
                assert (COMMAND'last_event = 1 ns) report "Bad conditioned READ width" severity failure;
            end if;
        end procedure;

        procedure check_deselect is
            variable start_time : time;
        begin
            wait until rising_edge(AY_CS_N);
            start_time := now;
            wait until falling_edge(AY_CS_N);
            last_handoff := now;
            assert (((now - start_time) = (64 * TICK)) and (AY_RESET_N = '1') and
                    (COMMAND = "00") and (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED))
                report "Bad deselect width or bus ownership at reselection" severity failure;
            report MODE_NAME & " /CS high " & time'image(start_time - time_origin) &
                   " reselected " & time'image(now - time_origin);
        end procedure;

        procedure check_r2_trial(r2_byte : BYTE_VALUE) is
            constant R0_BYTE : BYTE_VALUE := (not r2_byte);
            variable held_byte : BYTE_VALUE := r2_byte;

            procedure check_handoff(kind : WINDOW_KIND; prime_byte : BYTE_VALUE) is
            begin
                check_strobe("11", x"02", 8);
                check_read(r2_byte, true);
                check_deselect;
                FIRST_HELD <= true;
                check_conditioned_window(kind, prime_byte, held_byte);
                FIRST_HELD <= false;
            end procedure;

            procedure check_prime(prime_byte : BYTE_VALUE) is
            begin
                report "case 36 R2 " & to_hstring(r2_byte) & " R0 " & to_hstring(R0_BYTE) &
                       " prime " & to_hstring(prime_byte);
                check_handoff(FIRST_READ, prime_byte);
                check_handoff(IDLE_WINDOW, prime_byte);
                check_conditioned_window(FRESH_R2, prime_byte, r2_byte);
                check_conditioned_window(FRESH_SEED, prime_byte, R0_BYTE);
            end procedure;
        begin
            if (R2_RESELECT_REPLY = "r0") then
                held_byte := R0_BYTE;
            end if;
            ALTERNATE_DATA <= held_byte;
            check_strobe("11", x"00", 8);
            check_strobe("10", R0_BYTE, 32);
            check_strobe("11", x"02", 8);
            check_strobe("10", r2_byte, 32);
            check_strobe("11", x"00", 8);
            check_read(R0_BYTE, true);
            check_prime(x"3C");
            check_prime(x"3D");
        end procedure;

        procedure check_history_trial(r2_byte : BYTE_VALUE) is
            constant R0_BYTE : BYTE_VALUE := (not r2_byte);

            procedure check_group(prior_addr, target_addr, prior_byte, target_byte, prime_byte : BYTE_VALUE) is
                variable held_byte : BYTE_VALUE := target_byte;
                variable handoff_delay : time := 0 ns;

                procedure check_history(kind : WINDOW_KIND) is
                    variable address_exit : time;
                begin
                    check_strobe("11", prior_addr, 8);
                    check_read(prior_byte, true);
                    check_strobe("11", target_addr, 8);
                    address_exit := now;
                    wait until rising_edge(TRANSFER_ENABLE_N);
                    assert (((now - address_exit) = (44 * TICK)) and (COMMAND = "00") and
                            (COMMAND'last_event = (now - address_exit)) and (HOST_BUS = target_addr) and
                            (AY_PIN_DATA = target_addr) and (TRANSFER_DIRECTION = '1'))
                        report "Unexpected data transfer after the bare address latch" severity failure;
                    wait until falling_edge(TRANSFER_DIRECTION);
                    assert (((now - address_exit) = (49 * TICK)) and (HOST_BUS = RELEASED) and (TRANSFER_ENABLE_N = '1'))
                        report "Bare address did not finish isolated" severity failure;
                    if ((kind = MATCHED_HELD) or (kind = REJECTED_SELECTED)) then
                        -- Use the pulsed trial as the time reference for the continuously selected control.
                        last_handoff := (address_exit + handoff_delay);
                        check_conditioned_window(kind, prime_byte, target_byte);
                        assert ((AY_CS_N = '0') and (AY_CS_N'last_event >= (now - address_exit + (8 * TICK))))
                            report "Chip Select moved during the selected address-only control" severity failure;
                    else
                        check_deselect;
                        if (kind = FIRST_READ) then
                            handoff_delay := (last_handoff - address_exit);
                        end if;
                        assert (((last_handoff - address_exit) = handoff_delay) and
                                (COMMAND'last_event = (now - address_exit)))
                            report "The two pulsed histories differ before the primed window" severity failure;
                        FIRST_HELD <= true;
                        check_conditioned_window(kind, prime_byte, held_byte, (target_addr /= x"10"));
                        FIRST_HELD <= false;
                    end if;
                end procedure;
            begin
                if (MODE = 38) then
                    -- The three comparisons reproduce startup reference after a valid latch.
                    -- Only the reply to a rejected latch followed by /CS varies.
                    ALTERNATE_REPLY <= ((REJECTED_ADDRESS_REPLY /= "replica") and
                                        ((target_addr = x"00") or (REJECTED_ADDRESS_REPLY /= "prime")));
                end if;
                if (((MODE = 37) and (ADDRESS_ONLY_REPLY = "last_read")) or
                    ((MODE = 38) and (target_addr = x"10") and (REJECTED_ADDRESS_REPLY = "r2"))) then
                    held_byte := prior_byte;
                end if;
                ALTERNATE_DATA <= held_byte;
                report MODE_NAME & " previous " & to_hstring(prior_addr) & " target " & to_hstring(target_addr) &
                       " R0 " & to_hstring(R0_BYTE) & " R2 " & to_hstring(r2_byte) & " prime " & to_hstring(prime_byte);
                check_history(FIRST_READ);
                check_history(IDLE_WINDOW);
                if (target_addr = x"10") then
                    check_history(REJECTED_SELECTED);
                else
                    check_history(MATCHED_HELD);
                end if;
                if (target_addr = x"02") then
                    check_conditioned_window(FRESH_R2, prime_byte, target_byte);
                    check_conditioned_window(FRESH_SEED, prime_byte, prior_byte);
                else
                    check_conditioned_window(FRESH_SEED, prime_byte, target_byte);
                    check_conditioned_window(FRESH_R2, prime_byte, prior_byte);
                end if;
            end procedure;
        begin
            check_strobe("11", x"00", 8);
            check_strobe("10", R0_BYTE, 32);
            check_strobe("11", x"02", 8);
            check_strobe("10", r2_byte, 32);
            check_strobe("11", x"00", 8);
            check_read(R0_BYTE, true);
            check_strobe("11", x"02", 8);
            check_read(r2_byte, true);
            if (MODE = 38) then
                check_group(x"02", x"10", r2_byte, R0_BYTE, x"3C");
                check_group(x"02", x"10", r2_byte, R0_BYTE, x"3D");
            else
                check_group(x"00", x"02", R0_BYTE, r2_byte, x"3C");
                check_group(x"00", x"02", R0_BYTE, r2_byte, x"3D");
            end if;
            check_group(x"02", x"00", r2_byte, R0_BYTE, x"3C");
            check_group(x"02", x"00", r2_byte, R0_BYTE, x"3D");
        end procedure;

        procedure check_trial(seed : BYTE_VALUE) is
            variable reset_start : time;
            variable prime_byte : BYTE_VALUE := x"01";
            variable selected_byte : BYTE_VALUE := x"00";
            variable fresh_window : WINDOW_KIND := FRESH_ZERO;
        begin
            check_strobe("11", x"00", 8);
            check_strobe("10", seed, 32);
            check_strobe("11", x"00", 8);
            check_read(seed, true);
            if (MODE = 35) then
                ALTERNATE_DATA <= seed;
                check_deselect;
                FIRST_HELD <= true;
                check_read(seed, true);
                FIRST_HELD <= false;
                check_strobe("11", x"00", 8);
                check_read(seed, true);
                check_deselect;
                prime_byte := (not seed);
                selected_byte := seed;
                fresh_window := FRESH_SEED;
            else
                wait until falling_edge(AY_RESET_N);
                reset_start := now;
                assert ((COMMAND = "00") and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
                    report "Bus active at warm reset" severity failure;
                wait until rising_edge(AY_RESET_N);
                last_handoff := now;
                assert (((now - reset_start) = (256 * TICK)) and (TRANSFER_ENABLE_N = '1') and (COMMAND = "00"))
                    report "Bad warm reset" severity failure;
                report MODE_NAME & " warm reset asserted " & time'image(reset_start - time_origin) &
                       " released " & time'image(now - time_origin);
            end if;
            FIRST_HELD <= true;
            if (MODE >= 34) then
                check_conditioned_window(FIRST_READ, prime_byte, selected_byte);
                FIRST_HELD <= false;
                check_conditioned_window(IDLE_WINDOW, prime_byte, selected_byte);
                check_conditioned_window(fresh_window, prime_byte, selected_byte);
                check_conditioned_window(MATCHED_HELD, prime_byte, selected_byte);
            else
                if DRIVE_FIRST_HELD_ZERO then
                    check_read(x"00", false);
                else
                    check_read(x"01", false);
                end if;
                FIRST_HELD <= false;
                check_primed_read(x"00", x"00", true);
                check_read(x"00", true);
                check_primed_read(x"10", x"01", false);
            end if;
        end procedure;
    begin
        wait until rising_edge(AY_RESET_N);
        if (MODE >= 37) then
            if (MODE = 38) then
                assert ((REJECTED_ADDRESS_REPLY = "replica") or (REJECTED_ADDRESS_REPLY = "prime") or (REJECTED_ADDRESS_REPLY = "r0") or
                        (REJECTED_ADDRESS_REPLY = "r2")) report "Choose replica, prime, r0 or r2 for case 38" severity failure;
            else
                assert ((ADDRESS_ONLY_REPLY = "replica") or (ADDRESS_ONLY_REPLY = "release") or
                        (ADDRESS_ONLY_REPLY = "address") or (ADDRESS_ONLY_REPLY = "last_read"))
                    report "Choose replica, release, address or last_read for the case 37 first READ" severity failure;
            end if;
            check_history_trial(x"A5");
            check_history_trial(x"5A");
        elsif (MODE = 36) then
            assert ((R2_RESELECT_REPLY = "replica") or (R2_RESELECT_REPLY = "release") or
                    (R2_RESELECT_REPLY = "r2") or (R2_RESELECT_REPLY = "r0"))
                report "Choose replica, release, r2 or r0 for the case 36 first READ" severity failure;
            check_r2_trial(x"A5");
            check_r2_trial(x"5A");
        else
            check_trial(x"A5");
            check_trial(x"5A");
        end if;
        check_strobe("11", x"07", 8);
        check_strobe("10", x"3F", 32);
        wait until falling_edge(AY_RESET_N);
        report MODE_NAME & " final park " & time'image(now - time_origin);
        wait for 150 us;
        if (MODE >= 37) then
            assert ((WRITE_STROBES = 5) and (DESELECT_PULSES = 16) and (RESET_RELEASES = 1) and
                    (RECEIVE_WINDOWS = 68) and (ADDRESS_STROBES = 73) and (READ_STROBES = 60))
                report MODE_NAME & " wrong write, handoff, reset, address, READ or sample count" severity failure;
        elsif (MODE = 36) then
            assert ((WRITE_STROBES = 5) and (DESELECT_PULSES = 8) and (RESET_RELEASES = 1) and
                    (RECEIVE_WINDOWS = 26) and (ADDRESS_STROBES = 23) and (READ_STROBES = 22))
                report "Wrong case 36 write, handoff, reset, address, READ or sample count" severity failure;
        elsif (MODE = 35) then
            assert ((DESELECT_PULSES = 4) and (RESET_RELEASES = 1) and (RECEIVE_WINDOWS = 14) and
                    (ADDRESS_STROBES = 9) and (READ_STROBES = 12))
                report "Wrong reselect, reset, address, READ or sample count" severity failure;
        else
            assert ((DESELECT_PULSES = 0) and (RESET_RELEASES = 3) and (RECEIVE_WINDOWS = 10))
                report "Wrong reset, select or sample count" severity failure;
        end if;
        if (MODE < 36) then
            assert (WRITE_STROBES = 3) report "Wrong write count" severity failure;
        end if;
        if (MODE = 34) then
            assert ((ADDRESS_STROBES = 7) and (READ_STROBES = 8))
                report "Unexpected strobe in the held or idle comparison" severity failure;
        elsif (MODE = 33) then
            assert ((ADDRESS_STROBES = 9) and (READ_STROBES = 10))
                report "Unexpected bus activity outside the checked transactions" severity failure;
        end if;
        assert ((AY_RESET_N = '0') and (AY_CS_N = '0') and
                (COMMAND = "00") and (TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '1') and
                (HOST_BUS = RELEASED) and (TRIGGER = '0')) report "Bad final park" severity failure;
        if (MODE = 38) then
            report "PASS case 38 complete, first held response " & REJECTED_ADDRESS_REPLY;
        elsif (MODE = 37) then
            report "PASS case 37 complete, first held response " & ADDRESS_ONLY_REPLY;
        elsif (MODE = 36) then
            report "PASS case 36 complete, first held response " & R2_RESELECT_REPLY;
        elsif (MODE = 35) then
            report "PASS case 35 complete, timing model overriding the saved R0 reply " & boolean'image(DRIVE_SAVED_R0_AFTER_RESELECT);
        else
            report "PASS " & MODE_NAME & " complete, first held zero driver " & boolean'image(DRIVE_FIRST_HELD_ZERO);
        end if;
        finish;
    end process;

    process
    begin
        if (MODE >= 37) then
            wait for 18 ms;
        elsif (MODE = 36) then
            wait for 5500 us;
        else
            wait for 2900 us;
        end if;
        assert false report MODE_NAME & " did not finish both trials" severity failure;
        wait;
    end process;
end architecture TESTBENCH;
