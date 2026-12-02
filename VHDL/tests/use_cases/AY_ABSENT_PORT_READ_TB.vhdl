--------------------------------------------------------------------------------
-- File: AY_ABSENT_PORT_READ_TB.vhdl
-- Description: Compare reads from R16 and R17 with idle bus samples and R0
--              control reads after priming the data bus.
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

entity AY_ABSENT_PORT_READ_TB is
    generic (
        ABSENT_RULE : string := "replica";
        MODE : natural range 42 to 43 := 42;
        SYS_CLK_HZ : positive := 150_000_000
    );
end entity AY_ABSENT_PORT_READ_TB;

architecture TESTBENCH of AY_ABSENT_PORT_READ_TB is
    constant TICK : time := 69_841_280 fs;
    constant SLOT_TICKS : positive := 2048;
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    type MODE_PRIMES is array (42 to 43) of BUS_BYTE;
    constant EVEN_PRIMES : MODE_PRIMES := (42 => x"3C", 43 => x"5A");
    constant ODD_PRIMES : MODE_PRIMES := (42 => x"3D", 43 => x"A5");
    constant RELEASED : BUS_BYTE := (others => 'Z');
    type SLOT_KIND is (WRITE_SLOT, READ_SLOT, IDLE_SLOT);
    signal STIMULUS_CLK, CORE_CLK : std_logic := '0';
    signal BDIR, BC1, AY_CLOCK, AY_RESET_N, AY_CS_N, TRANSFER_DIRECTION, TRANSFER_ENABLE_N, TRIGGER : std_logic;
    signal COMMAND, AY_PIN_COMMAND : std_logic_vector(1 downto 0);
    signal AY_PIN_RESET_N, AY_PIN_CS_N, REPLICA_OE, DEVICE_OE : std_logic;
    signal HOST_BUS, AY_PIN_DATA, REPLICA_DATA, DEVICE_DATA, LATCHED_ADDRESS : BUS_BYTE;
    signal ABSENT_SELECTED : boolean;
begin
    assert ((ABSENT_RULE = "replica") or (ABSENT_RULE = "address") or (ABSENT_RULE = "da0_only") or (ABSENT_RULE = "release"))
        report "Unknown absent-port model" severity failure;
    STIMULUS_CLK <= (not STIMULUS_CLK) after (TICK / 2);
    CORE_CLK <= (not CORE_CLK) after ((1 sec / SYS_CLK_HZ) / 2);
    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => MODE)
        port map (STIMULUS_CLK => STIMULUS_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
                  AY_CLOCK => AY_CLOCK, AY_CS_N => AY_CS_N, AY_RESET_N => AY_RESET_N,
                  TRANSFER_DIRECTION => TRANSFER_DIRECTION, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, TRIGGER => TRIGGER);
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N,
                  CHIP_SELECT_N => AY_PIN_CS_N, BDIR => AY_PIN_COMMAND(1), BC1 => AY_PIN_COMMAND(0),
                  A8 => '1', A9_N => '0', DA_IN => AY_PIN_DATA, DA_OUT => REPLICA_DATA,
                  DA_OE => REPLICA_OE, LEVEL_A => open, LEVEL_B => open, LEVEL_C => open);

    COMMAND <= (BDIR & BC1);
    AY_PIN_COMMAND <= transport COMMAND after 12 ns;
    AY_PIN_RESET_N <= transport AY_RESET_N after 12 ns;
    AY_PIN_CS_N <= transport AY_CS_N after 12 ns;
    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    HOST_BUS <= transport to_x01(AY_PIN_DATA) after 8 ns when ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;

    process (AY_PIN_COMMAND, AY_PIN_RESET_N)
    begin
        if (AY_PIN_RESET_N = '0') then
            LATCHED_ADDRESS <= x"00";
        elsif (AY_PIN_COMMAND'event and (AY_PIN_COMMAND'last_value = "11") and (AY_PIN_COMMAND = "00")) then
            LATCHED_ADDRESS <= AY_PIN_DATA;
        end if;
    end process;
    ABSENT_SELECTED <= ((LATCHED_ADDRESS = x"0E") or (LATCHED_ADDRESS = x"0F"));
    DEVICE_OE <= '0' when (ABSENT_SELECTED and (ABSENT_RULE = "release")) else REPLICA_OE;
    DEVICE_DATA <= LATCHED_ADDRESS when (ABSENT_SELECTED and (ABSENT_RULE = "address")) else
                   ("ZZZZZZZ" & LATCHED_ADDRESS(0)) when (ABSENT_SELECTED and (ABSENT_RULE = "da0_only")) else REPLICA_DATA;
    AY_PIN_DATA <= DEVICE_DATA when (DEVICE_OE = '1') else RELEASED;

    process (AY_PIN_DATA)
        variable retained : BUS_BYTE := (others => 'L');
    begin
        for bit_index in retained'range loop
            case AY_PIN_DATA(bit_index) is
                when '1' => retained(bit_index) := 'H';
                when '0' => retained(bit_index) := 'L';
                when others => null;
            end case;
        end loop;
        AY_PIN_DATA <= retained;
    end process;

    assert ((DEVICE_OE /= '1') or (TRANSFER_DIRECTION /= '1') or (TRANSFER_ENABLE_N /= '0'))
        report "AY and transmitter enabled together" severity failure;
    assert (AY_CS_N /= '1') report "Absent-register use case deselected the AY" severity failure;

    process (STIMULUS_CLK)
        variable startup_ticks : natural := 0;
        variable starting : boolean := true;
    begin
        if falling_edge(STIMULUS_CLK) then
            if (AY_RESET_N = '0') then
                assert ((AY_CS_N = '0') and (COMMAND = "00") and (TRANSFER_ENABLE_N = '1') and
                        (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED) and (TRIGGER = '0'))
                    report "Bus active during startup or final reset" severity failure;
                if starting then
                    startup_ticks := (startup_ticks + 1);
                end if;
            elsif starting then
                assert (startup_ticks = 257) report "Incorrect startup reset hold" severity failure;
                starting := false;
            end if;
        end if;
    end process;

    process (AY_CLOCK)
        variable last_edge : time := 0 ns;
    begin
        if (rising_edge(AY_CLOCK) or falling_edge(AY_CLOCK)) then
            if (last_edge /= 0 ns) then
                assert ((now - last_edge) = (4 * TICK)) report "AY clock half-period changed" severity failure;
            end if;
            last_edge := now;
        end if;
    end process;

    process
        variable origin, first_tx, reset_release : time;
        variable slot_count, real_reads, idle_windows, writes : natural := 0;

        procedure check_slot(kind : SLOT_KIND; address_byte, payload, expected_byte : BUS_BYTE;
                             final_slot : boolean := false) is
            variable tx_end : positive := 20;
            variable command_bits : std_logic_vector(1 downto 0);
            variable enabled, transmitting, receiving, ay_reply : boolean;
            variable marker_bit : std_logic;
            variable frame_cell : natural;
            variable entry_time : time;
        begin
            if (kind = WRITE_SLOT) then
                tx_end := 56;
                writes := (writes + 1);
            elsif (kind = READ_SLOT) then
                real_reads := (real_reads + 1);
            else
                idle_windows := (idle_windows + 1);
            end if;
            for tick_index in 0 to (SLOT_TICKS - 1) loop
                wait until falling_edge(STIMULUS_CLK);
                command_bits := "00";
                if ((tick_index >= 4) and (tick_index < 12)) then
                    command_bits := "11";
                elsif ((kind = WRITE_SLOT) and (tick_index >= 20) and (tick_index < 52)) then
                    command_bits := "10";
                elsif ((kind = READ_SLOT) and (tick_index >= 25) and (tick_index < 43)) then
                    command_bits := "01";
                end if;
                receiving := ((kind /= WRITE_SLOT) and (tick_index >= 37) and (tick_index < 42));
                enabled := ((tick_index < tx_end) or receiving);
                transmitting := ((tick_index < (tx_end + 5)) or ((not final_slot) and (tick_index >= (SLOT_TICKS - 3))));
                assert ((AY_PIN_COMMAND = command_bits) and (AY_PIN_CS_N = '0') and (AY_PIN_RESET_N = '1') and
                        (not is_x(TRANSFER_DIRECTION & TRANSFER_ENABLE_N)) and
                        ((TRANSFER_ENABLE_N = '0') = enabled) and ((TRANSFER_DIRECTION = '1') = transmitting))
                    report "Command, selection, reset or turnaround at slot " & natural'image(slot_count + 1) &
                           " tick " & natural'image(tick_index) severity failure;
                if (tick_index < 16) then
                    assert ((HOST_BUS = address_byte) and (AY_PIN_DATA = address_byte))
                        report "Wrong full address or address hold" severity failure;
                elsif (tick_index < tx_end) then
                    assert ((HOST_BUS = payload) and (AY_PIN_DATA = payload))
                        report "Wrong prime or WRITE data" severity failure;
                elsif ((tick_index < (tx_end + 5)) and (kind /= WRITE_SLOT)) then
                    assert ((to_x01(AY_PIN_DATA) = payload) and (DEVICE_OE = '0'))
                        report "Prime lost before command entry" severity failure;
                    for bit_index in AY_PIN_DATA'range loop
                        assert ((AY_PIN_DATA(bit_index) = 'L') or (AY_PIN_DATA(bit_index) = 'H'))
                            report "Bus still strongly driven after host isolation" severity failure;
                    end loop;
                end if;
                if ((tick_index >= (tx_end + 4)) and (tick_index < (SLOT_TICKS - 4)) and (not receiving)) then
                    assert (HOST_BUS = RELEASED) report "host still driving while isolated" severity failure;
                end if;
                if ((kind /= WRITE_SLOT) and (tick_index >= 32) and (tick_index < 42)) then
                    ay_reply := ((kind = READ_SLOT) and ((address_byte = x"00") or (ABSENT_RULE /= "release")));
                    assert (((DEVICE_OE = '1') = ay_reply) and (to_x01(AY_PIN_DATA) = expected_byte))
                        report "Unexpected AY pins reply before or during receive" severity failure;
                    if receiving then
                        assert (HOST_BUS = expected_byte) report "Unexpected host receive byte" severity failure;
                    end if;
                end if;
                marker_bit := '0';
                if ((kind = WRITE_SLOT) and (tick_index >= 52) and (tick_index < 116)) then
                    marker_bit := '1';
                elsif ((kind /= WRITE_SLOT) and (tick_index >= 42)) then
                    frame_cell := ((tick_index - 42) / 128);
                    case frame_cell is
                        when 0 | 10 => marker_bit := '1';
                        when 1 to 8 => marker_bit := expected_byte(frame_cell - 1);
                        when others => null;
                    end case;
                end if;
                assert (TRIGGER = marker_bit) report "marker marker or sampled byte mismatch" severity failure;
                if ((kind /= WRITE_SLOT) and (tick_index = 25)) then
                    entry_time := (now - (TICK / 2) - origin);
                    report SLOT_KIND'image(kind) & " " & REGISTER_NAME(address_byte) & " prime=" & to_hstring(payload) &
                           " entry_fs=" & time'image(entry_time) & " sample=" & to_string(expected_byte);
                end if;
            end loop;
            slot_count := (slot_count + 1);
        end procedure;

        procedure check_pair(address_byte, prime_byte, r0_byte : BUS_BYTE; idle_first : boolean) is
            variable reply : BUS_BYTE := prime_byte;
        begin
            if (address_byte = x"00") then
                reply := r0_byte;
            elsif ((ABSENT_RULE = "address") or (ABSENT_RULE = "replica")) then
                reply := address_byte;
            elsif (ABSENT_RULE = "da0_only") then
                reply := (prime_byte(7 downto 1) & address_byte(0));
            end if;
            if idle_first then
                check_slot(IDLE_SLOT, address_byte, prime_byte, prime_byte);
            end if;
            check_slot(READ_SLOT, address_byte, prime_byte, reply);
            if (not idle_first) then
                check_slot(IDLE_SLOT, address_byte, prime_byte, prime_byte);
            end if;
        end procedure;
    begin
        wait until rising_edge(AY_RESET_N);
        reset_release := now;
        wait until falling_edge(TRANSFER_ENABLE_N);
        first_tx := now;
        origin := (first_tx + (4 * TICK)); -- first BDIR rise, checked on the actual pins
        assert ((origin - reset_release) = (25 * TICK)) report "Incorrect startup recovery" severity failure;
        check_slot(WRITE_SLOT, x"00", x"A5", x"00");
        check_pair(x"00", EVEN_PRIMES(MODE), x"A5", false);
        check_pair(x"0E", ODD_PRIMES(MODE), x"A5", false);
        check_pair(x"0E", EVEN_PRIMES(MODE), x"A5", false);
        check_pair(x"0F", EVEN_PRIMES(MODE), x"A5", false);
        check_pair(x"0F", ODD_PRIMES(MODE), x"A5", false);
        check_slot(WRITE_SLOT, x"00", x"5A", x"00");
        check_pair(x"00", ODD_PRIMES(MODE), x"5A", true);
        check_pair(x"0F", ODD_PRIMES(MODE), x"5A", true);
        check_pair(x"0F", EVEN_PRIMES(MODE), x"5A", true);
        check_pair(x"0E", EVEN_PRIMES(MODE), x"5A", true);
        check_pair(x"0E", ODD_PRIMES(MODE), x"5A", true);
        check_slot(WRITE_SLOT, x"07", x"3F", x"00", final_slot => true);
        wait until falling_edge(AY_RESET_N);
        assert ((now - first_tx) = (((23 * SLOT_TICKS) + 52) * TICK)) report "Incorrect final reset time" severity failure;
        report "park from first BDIR=" & time'image(now - origin);
        for clock_index in 1 to 4 loop
            wait until rising_edge(AY_CLOCK);
            assert ((AY_RESET_N = '0') and (AY_CS_N = '0') and (COMMAND = "00") and (TRANSFER_DIRECTION = '0') and
                    (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED) and (TRIGGER = '0')) report "Incorrect park" severity failure;
        end loop;
        assert ((slot_count = 23) and (real_reads = 10) and (idle_windows = 10) and (writes = 3)) severity failure;
        report "PASS E" & natural'image(MODE) & " " & ABSENT_RULE & " 23 addresses, 3 writes, 10 READs, 10 matched idle windows";
        std.env.stop;
        wait;
    end process;
end architecture TESTBENCH;
