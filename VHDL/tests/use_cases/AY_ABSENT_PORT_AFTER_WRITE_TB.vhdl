--------------------------------------------------------------------------------
-- File: AY_ABSENT_PORT_AFTER_WRITE_TB.vhdl
-- Description: case 48/retained-byte reference: held and fresh absent-port
--              READs after a normal WRITE.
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

entity AY_ABSENT_PORT_AFTER_WRITE_TB is
    generic (
        SYS_CLK_HZ       : positive := 150_000_000;
        EXTRA_IDLE_TICKS : natural := 0  -- case 48's measured WRITE-to-READ gap is about two ticks longer.
    );
end entity AY_ABSENT_PORT_AFTER_WRITE_TB;

architecture TESTBENCH of AY_ABSENT_PORT_AFTER_WRITE_TB is
    constant HOST_TICK : time := 69_841_280 fs;
    constant COMMAND_DELAY : time := 12 ns;
    constant DATA_DELAY : time := 8 ns;
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    type BYTE_PAIR is array (0 to 1) of BUS_BYTE;
    constant ADDRESSES : BYTE_PAIR := (x"0E", x"0F");
    constant PATTERNS : BYTE_PAIR := (x"A5", x"5A");
    constant RELEASED : BUS_BYTE := (others => 'Z');
    type BUS_SAMPLE is record
        value, driven_bits : BUS_BYTE;
        write_to_entry, write_to_sample : time;
    end record;
    signal STIMULUS_CLK, CORE_CLK, AY_CLOCK, RESET_N, START : std_logic := '0';
    signal READ_REQUEST, LATCH_ENABLE, READ_ENABLE : std_logic := '0';
    signal HOST_DRIVE, TRANSFER_ENABLE_N, READ_SAMPLED, DONE, DA_OE, AY_PIN_RESET_N : std_logic;
    signal ADDRESS_BYTE, PAYLOAD : BUS_BYTE := x"00";
    signal TX_DATA, RX_DATA, READ_DATA, DA_OUT, AY_PIN_TX, AY_PIN_DATA : BUS_BYTE;
    signal COMMAND, AY_PIN_COMMAND : std_logic_vector(1 downto 0);
    signal ADDRESS_COUNT, WRITE_COUNT, READ_COUNT : natural := 0;
    signal LAST_WRITE_EXIT, LAST_READ_ENTRY : time := 0 ns;
begin
    STIMULUS_CLK <= (not STIMULUS_CLK) after (HOST_TICK / 2);
    CORE_CLK <= (not CORE_CLK) after ((1 sec / SYS_CLK_HZ) / 2);
    AY_CLOCK <= (not AY_CLOCK) after (4 * HOST_TICK);
    U_HOST : entity work.AY_BENCH_BUS(TESTBENCH)
        port map (
            CLK => STIMULUS_CLK, RESET_N => RESET_N, START => START, READ_REQUEST => READ_REQUEST,
            ADDRESS_PREFIX => ADDRESS_BYTE(7 downto 4), REGISTER_NUMBER => ADDRESS_BYTE(3 downto 0),
            WRITE_DATA => PAYLOAD, DATA_IN => RX_DATA, READ_DATA => READ_DATA, DATA_OUT => TX_DATA,
            COMMAND => COMMAND, HOST_DRIVE => HOST_DRIVE, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N,
            PRIME_READ => READ_REQUEST, ADDRESS_STROBE_ENABLE => LATCH_ENABLE,
            READ_STROBE_ENABLE => READ_ENABLE, WRITE_ENDED => open, READ_SAMPLED => READ_SAMPLED,
            DONE => DONE
        );
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (
            SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N, CHIP_SELECT_N => '0',
            BDIR => AY_PIN_COMMAND(1), BC1 => AY_PIN_COMMAND(0), A8 => '1', A9_N => '0',
            DA_IN => AY_PIN_DATA, DA_OUT => DA_OUT, DA_OE => DA_OE,
            LEVEL_A => open, LEVEL_B => open, LEVEL_C => open
        );

    AY_PIN_RESET_N <= transport RESET_N after COMMAND_DELAY;
    AY_PIN_COMMAND <= transport COMMAND after COMMAND_DELAY;
    AY_PIN_TX <= transport TX_DATA after DATA_DELAY when ((HOST_DRIVE = '1') and (TRANSFER_ENABLE_N = '0'))
                 else RELEASED after DATA_DELAY;
    AY_PIN_DATA <= AY_PIN_TX;
    AY_PIN_DATA <= DA_OUT when (DA_OE = '1') else RELEASED;
    RX_DATA <= transport to_x01(AY_PIN_DATA) after DATA_DELAY when ((HOST_DRIVE = '0') and (TRANSFER_ENABLE_N = '0'))
               else RELEASED after DATA_DELAY;
    process (AY_PIN_DATA)
        variable retained : BUS_BYTE := (others => 'L');
    begin
        for bit_index in retained'range loop
            case AY_PIN_DATA(bit_index) is
                when '0' => retained(bit_index) := 'L';
                when '1' => retained(bit_index) := 'H';
                when others => null;
            end case;
        end loop;
        AY_PIN_DATA <= retained;
    end process;
    assert ((DA_OE /= '1') or (AY_PIN_TX = RELEASED))
        report "AY and host driving the same pins" severity failure;

    -- Count the AY bus strobes independently of the requested operation.
    process (AY_PIN_COMMAND)
        variable write_entry : time;
    begin
        if (AY_PIN_COMMAND'event and (AY_PIN_RESET_N = '1')) then
            case AY_PIN_COMMAND is
                when "11" =>
                    assert (AY_PIN_DATA = ADDRESS_BYTE) report "Wrong byte on address strobe" severity failure;
                    ADDRESS_COUNT <= (ADDRESS_COUNT + 1);
                when "10" =>
                    assert (AY_PIN_DATA = PAYLOAD) report "Wrong byte on WRITE entry" severity failure;
                    write_entry := now;
                    WRITE_COUNT <= (WRITE_COUNT + 1);
                when "01" =>
                    LAST_READ_ENTRY <= now;
                    READ_COUNT <= (READ_COUNT + 1);
                when "00" =>
                    if (AY_PIN_COMMAND'last_value = "10") then
                        assert ((AY_PIN_DATA = PAYLOAD) and ((now - write_entry) = (32 * HOST_TICK)))
                            report "Wrong byte or pulse width on WRITE exit" severity failure;
                        LAST_WRITE_EXIT <= now;
                    end if;
                when others =>
                    assert false report "Unknown AY pins command" severity failure;
            end case;
        end if;
    end process;

    process
        procedure start_access(address_data, data_byte : BUS_BYTE; latch, sample, strobe : boolean) is
        begin
            wait until falling_edge(STIMULUS_CLK);
            ADDRESS_BYTE <= address_data;
            PAYLOAD <= data_byte;
            LATCH_ENABLE <= '1' when latch else '0';
            READ_REQUEST <= '1' when sample else '0';
            READ_ENABLE <= '1' when strobe else '0';
            START <= '1';
            wait until falling_edge(STIMULUS_CLK);
            START <= '0';
        end procedure;

        procedure write_register(address_data, data_byte : BUS_BYTE) is
            constant BEFORE_ADDRESS : natural := ADDRESS_COUNT;
            constant BEFORE_WRITE : natural := WRITE_COUNT;
            constant BEFORE_READ : natural := READ_COUNT;
        begin
            start_access(address_data, data_byte, true, false, false);
            wait until (AY_PIN_COMMAND = "11");
            assert (WRITE_COUNT = BEFORE_WRITE) report "WRITE preceded the address" severity failure;
            wait until (AY_PIN_COMMAND = "10");
            wait until rising_edge(DONE);
            assert ((ADDRESS_COUNT = (BEFORE_ADDRESS + 1)) and (WRITE_COUNT = (BEFORE_WRITE + 1)) and
                    (READ_COUNT = BEFORE_READ)) report "Expected exactly one address and one WRITE" severity failure;
        end procedure;

        procedure sample_bus(address_data, prime : BUS_BYTE; latch, strobe : boolean; result : out BUS_SAMPLE) is
            constant BEFORE_ADDRESS : natural := ADDRESS_COUNT;
            constant BEFORE_WRITE : natural := WRITE_COUNT;
            constant BEFORE_READ : natural := READ_COUNT;
        begin
            wait for (EXTRA_IDLE_TICKS * HOST_TICK);
            -- With the latch suppressed, present only the prime throughout host drive.
            if latch then
                start_access(address_data, prime, true, true, strobe);
            else
                start_access(prime, prime, false, true, strobe);
            end if;
            wait until rising_edge(TRANSFER_ENABLE_N);
            assert ((AY_PIN_COMMAND = "00") and (AY_PIN_DATA = prime) and (DA_OE = '0'))
                report "Idle prime missing before turnaround" severity failure;
            wait until rising_edge(READ_SAMPLED);
            result.value := READ_DATA;
            result.write_to_sample := (now - LAST_WRITE_EXIT);
            result.write_to_entry := 0 ns;
            assert ((HOST_DRIVE = '0') and (TRANSFER_ENABLE_N = '0') and (AY_PIN_TX = RELEASED) and
                    (not is_x(READ_DATA)) and (READ_DATA = to_x01(AY_PIN_DATA)))
                report "Receiver and package pins disagree at sample" severity failure;
            for bit_index in AY_PIN_DATA'range loop
                result.driven_bits(bit_index) := '1' when ((AY_PIN_DATA(bit_index) = '0') or
                                                           (AY_PIN_DATA(bit_index) = '1')) else '0';
            end loop;
            if strobe then
                assert ((AY_PIN_COMMAND = "01") and ((now - LAST_READ_ENTRY) = ((16 * HOST_TICK) - COMMAND_DELAY)))
                    report "Incorrect READ sample timing" severity failure;
                result.write_to_entry := (LAST_READ_ENTRY - LAST_WRITE_EXIT);
            else
                assert ((AY_PIN_COMMAND = "00") and (DA_OE = '0') and (result.driven_bits = x"00") and
                        (result.value = prime)) report "Idle sample did not keep the external prime" severity failure;
            end if;
            wait until rising_edge(DONE);
            assert ((ADDRESS_COUNT = (BEFORE_ADDRESS + boolean'pos(latch))) and (WRITE_COUNT = BEFORE_WRITE) and
                    (READ_COUNT = (BEFORE_READ + boolean'pos(strobe))))
                report "Unexpected package strobe between WRITE and sample" severity failure;
        end procedure;

        variable held_read, idle, fresh, same_byte, stored : BUS_SAMPLE;
        variable prime : BUS_BYTE;
    begin
        wait for (256 * HOST_TICK);
        RESET_N <= '1';
        wait for (8 * HOST_TICK);
        write_register(x"00", x"C3");
        sample_bus(x"00", x"3C", false, true, stored);
        assert ((stored.value = x"C3") and (stored.driven_bits = x"FF"))
            report "Mapped R0 held read failed" severity failure;
        for address_index in ADDRESSES'range loop
            for pattern_index in PATTERNS'range loop
                prime := (not PATTERNS(pattern_index));
                write_register(ADDRESSES(address_index), PATTERNS(pattern_index));
                sample_bus(ADDRESSES(address_index), prime, false, true, held_read);
                write_register(ADDRESSES(address_index), PATTERNS(pattern_index));
                sample_bus(ADDRESSES(address_index), prime, false, false, idle);
                write_register(ADDRESSES(address_index), PATTERNS(pattern_index));
                sample_bus(ADDRESSES(address_index), prime, true, true, fresh);
                write_register(ADDRESSES(address_index), ADDRESSES(address_index));
                sample_bus(ADDRESSES(address_index), prime, false, true, same_byte);
                assert ((fresh.value = ADDRESSES(address_index)) and (fresh.driven_bits = x"FF"))
                    report "Fresh address control failed" severity failure;
                assert ((idle.write_to_sample = held_read.write_to_sample) and
                        (fresh.write_to_sample = held_read.write_to_sample) and
                        (same_byte.write_to_entry = held_read.write_to_entry) and
                        (same_byte.write_to_sample = held_read.write_to_sample))
                    report "WRITE-to-sample intervals differ between paired trials" severity failure;
                report "HELD_RESULT addr=" & to_hstring(ADDRESSES(address_index)) &
                       " write=" & to_hstring(PATTERNS(pattern_index)) & " prime=" & to_hstring(prime) &
                       " read=" & to_hstring(held_read.value) & " driven=" & to_hstring(held_read.driven_bits) &
                       " idle=" & to_hstring(idle.value) & " fresh=" & to_hstring(fresh.value) &
                       " address_as_data=" & to_hstring(same_byte.value) &
                       " control_driven=" & to_hstring(same_byte.driven_bits) &
                       " write_to_read=" & time'image(held_read.write_to_entry) &
                       " write_to_sample=" & time'image(held_read.write_to_sample);
                assert ((held_read.value = PATTERNS(pattern_index)) and (held_read.driven_bits = x"FF"))
                    report "Held READ at $" & to_hstring(ADDRESSES(address_index)) &
                           " expected " & to_hstring(PATTERNS(pattern_index)) &
                           ", got " & to_hstring(held_read.value) & " with drive mask " &
                           to_hstring(held_read.driven_bits) severity failure;
                assert ((same_byte.value = ADDRESSES(address_index)) and (same_byte.driven_bits = x"FF"))
                    report "Address-as-data control failed" severity failure;
            end loop;
        end loop;
        sample_bus(x"00", x"3C", true, true, stored);
        assert ((stored.value = x"C3") and (stored.driven_bits = x"FF"))
            report "R0 changed after absent-port WRITEs" severity failure;
        report "PASS held R16/R17 comparison and R0 controls at " & positive'image(SYS_CLK_HZ) & " Hz";
        std.env.stop;
        wait;
    end process;
end architecture TESTBENCH;
