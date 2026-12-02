--------------------------------------------------------------------------------
-- File: AY_BUS_SURVEY_TB.vhdl
-- Description: Check bus command qualification and register readback across
--              address, data and reset trials.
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

entity AY_BUS_SURVEY_TB is
    generic (MODE : positive range 10 to 11 := 11;
             SYS_CLK_HZ : positive := 150_000_000);
end entity AY_BUS_SURVEY_TB;

architecture TESTBENCH of AY_BUS_SURVEY_TB is
    constant TICK : time := 69_841_280 fs;
    constant RELEASED : std_logic_vector(7 downto 0) := (others => 'Z');
    signal CLK, CORE_CLK : std_logic := '0';
    signal HOST_BUS, AY_PIN_DATA, DEVICE_DATA : std_logic_vector(7 downto 0);
    signal BDIR, BC1, AY_CLOCK, AY_CS_N, AY_RESET_N, TRANSFER_DIRECTION, TRANSFER_ENABLE_N, TRIGGER : std_logic;
    signal AY_PIN_CS_N, AY_PIN_RESET_N, TX_ENABLED, RX_ENABLED, DEVICE_DRIVE : std_logic;
    signal COMMAND, AY_PIN_COMMAND : std_logic_vector(1 downto 0);
    signal LEVEL_A : unsigned(3 downto 0);
    signal READ_EXIT : time := 0 ns;
    signal SURVEY_CHECKED : boolean := false;
    signal FINISHED : boolean := false;
begin
    CLK <= (not CLK) after (TICK / 2);
    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => MODE)
        port map (STIMULUS_CLK => CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
                  AY_RESET_N => AY_RESET_N, AY_CS_N => AY_CS_N, AY_CLOCK => AY_CLOCK,
                  TRANSFER_DIRECTION => TRANSFER_DIRECTION, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, TRIGGER => TRIGGER);

    -- Representative propagation for ordering checks only.
    COMMAND <= (BDIR & BC1);
    AY_PIN_COMMAND <= transport COMMAND after 12 ns;
    AY_PIN_CS_N <= transport AY_CS_N after 12 ns;
    AY_PIN_RESET_N <= transport AY_RESET_N after 12 ns;
    TX_ENABLED <= transport (TRANSFER_DIRECTION and (not TRANSFER_ENABLE_N)) after 7 ns;
    RX_ENABLED <= transport ((not TRANSFER_DIRECTION) and (not TRANSFER_ENABLE_N)) after 7 ns;
    AY_PIN_DATA <= transport HOST_BUS after 3 ns when (TX_ENABLED = '1') else RELEASED after 3 ns;
    HOST_BUS <= transport AY_PIN_DATA after 3 ns when (RX_ENABLED = '1') else RELEASED after 3 ns;
    CORE_CLK <= (not CORE_CLK) after ((1 sec / SYS_CLK_HZ) / 2);
    AY_PIN_DATA <= DEVICE_DATA when (DEVICE_DRIVE = '1') else RELEASED;
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N,
                  CHIP_SELECT_N => AY_PIN_CS_N, BDIR => AY_PIN_COMMAND(1), BC1 => AY_PIN_COMMAND(0),
                  A8 => '1', A9_N => '0', DA_IN => AY_PIN_DATA, DA_OUT => DEVICE_DATA,
                  DA_OE => DEVICE_DRIVE, LEVEL_A => LEVEL_A, LEVEL_B => open, LEVEL_C => open);
    assert ((DEVICE_DRIVE /= '1') or (TX_ENABLED /= '1'))
        report "AY and host driver drove the AY pins together" severity failure;
    process (AY_PIN_RESET_N, AY_PIN_CS_N, AY_PIN_COMMAND, TRIGGER)
        variable matched : boolean := false;
    begin
        if (AY_PIN_RESET_N = '0') then
            matched := false;
        elsif ((AY_PIN_CS_N = '0') and AY_PIN_COMMAND'event and (AY_PIN_COMMAND'last_value = "11") and (AY_PIN_COMMAND = "00")) then
            matched := (AY_PIN_DATA(7 downto 4) = x"0");
        elsif ((MODE = 11) and (AY_PIN_COMMAND = "01") and rising_edge(TRIGGER)) then
            assert ((DEVICE_DRIVE = '1') = (matched and (AY_PIN_CS_N = '0')))
                report "Replica DA output enable disagrees with the last address/reset/select" severity failure;
        end if;
    end process;

    process (AY_PIN_COMMAND)
        variable entry_time : time;
    begin
        if (AY_PIN_COMMAND'event and (now > 1 us)) then
            if (AY_PIN_COMMAND /= "00") then
                assert ((AY_PIN_RESET_N = '1') and (AY_PIN_CS_N = '0') and (AY_PIN_COMMAND'last_value = "00"))
                    report "Command entered without selection, recovery or INACTIVE" severity failure;
                if (AY_PIN_COMMAND = "01") then
                    assert ((TX_ENABLED = '0') and (RX_ENABLED = '0') and (HOST_BUS = RELEASED))
                        report "Host driving at READ entry" severity failure;
                else
                    assert (TX_ENABLED = '1') report "Host isolated at LATCH/WRITE" severity failure;
                end if;
                entry_time := now;
            else
                case AY_PIN_COMMAND'last_value is
                    when "11" =>
                        assert (((now - entry_time) = (8 * TICK)) and (AY_PIN_DATA'last_event >= 300 ns))
                            report "Invalid address pulse or setup" severity failure;
                    when "10" =>
                        assert (((now - entry_time) = (32 * TICK)) and (AY_PIN_DATA'last_event >= (32 * TICK)))
                            report "Invalid WRITE width or data hold" severity failure;
                    when "01" =>
                        assert (((now - entry_time) = (18 * TICK)) and (RX_ENABLED = '0'))
                            report "Invalid READ width or exit" severity failure;
                        READ_EXIT <= now;
                    when others => null;
                end case;
            end if;
        end if;
    end process;

    process (TRANSFER_DIRECTION, TRIGGER, COMMAND)
        variable first_latch_seen : boolean := false;
    begin
        if (COMMAND = "11") then
            first_latch_seen := true;
        end if;
        if (TRANSFER_DIRECTION'event and (now > 1 us)) then
            assert ((TRANSFER_ENABLE_N = '1') and (TRANSFER_ENABLE_N'last_event >= (4 * TICK)))
                report "DIR changed before isolation" severity failure;
            if ((TRANSFER_DIRECTION = '1') and (READ_EXIT /= 0 ns)) then
                assert ((now - READ_EXIT) >= (16 * TICK)) report "Host reclaimed DA too early" severity failure;
            end if;
        end if;
        if ((MODE = 11) and first_latch_seen and rising_edge(TRIGGER)) then
            assert ((COMMAND = "01") and (COMMAND'last_event = (16 * TICK)) and (RX_ENABLED = '1'))
                report "Read-sample marker misplaced" severity failure;
        end if;
    end process;

    process
        variable reset_start : time;
    begin
        wait until rising_edge(AY_RESET_N);
        if (MODE = 11) then
            for trial in 1 to 2 loop
                wait until falling_edge(AY_RESET_N);
                assert (LEVEL_A = x"F") report "Missing pre-reset A landmark" severity failure;
                reset_start := now;
                wait until rising_edge(AY_RESET_N);
                assert (((now - reset_start) = (256 * TICK)) and (COMMAND = "00") and (HOST_BUS = RELEASED))
                    report "Incorrect warm reset or bus ownership" severity failure;
                assert (LEVEL_A = x"0") report "Replica A still active after warm reset" severity failure;
            end loop;
        end if;
        wait until falling_edge(AY_RESET_N);
        wait for 25 us;
        assert ((AY_RESET_N = '0') and (AY_CS_N = '0') and (COMMAND = "00") and
                (TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED) and (TRIGGER = '0'))
            report "case 11 did not park" severity failure;
        FINISHED <= true;
        wait;
    end process;

    -- Read the resolved DA bus at each marked
    -- sample, including held addresses, inactive primes and both reset trials.
    SURVEY : if (MODE = 11) generate
        constant MASKS : integer_vector(0 to 13) := (255, 15, 255, 15, 255, 15, 31, 63, 31, 31, 31, 255, 255, 15);
        constant MASKED_REGISTERS : integer_vector := (1, 3, 5, 6, 7, 8, 9, 10, 13);
        type RESET_SEEDS is array (1 to 2) of integer_vector(0 to 13);
        constant SEEDS : RESET_SEEDS := ((90, 5, 60, 6, 165, 9, 18, 63, 15, 7, 3, 195, 60, 15),
                                         (165, 10, 195, 9, 90, 6, 13, 63, 31, 31, 31, 60, 195, 11));
        signal STARTUP_CHECKED : boolean := false;
        signal ADDRESSES, WRITES, READS, MARKS, DESELECTS : natural := 0;
    begin
        process (COMMAND, TRIGGER, AY_CS_N)
        begin
            if COMMAND'event then
                case COMMAND is
                    when "11" => ADDRESSES <= (ADDRESSES + 1);
                    when "10" => WRITES <= (WRITES + 1);
                    when "01" => READS <= (READS + 1);
                    when others => null;
                end case;
            end if;
            if (rising_edge(TRIGGER) and (ADDRESSES > 0)) then
                MARKS <= (MARKS + 1);
            end if;
            if rising_edge(AY_CS_N) then
                DESELECTS <= (DESELECTS + 1);
            end if;
        end process;

        process (AY_CLOCK)
            variable previous : time := 0 ns;
        begin
            if ((rising_edge(AY_CLOCK) or falling_edge(AY_CLOCK)) and (AY_RESET_N = '1')) then
                if (AY_RESET_N'last_event > (4 * TICK)) then
                    assert ((now - previous) = (4 * TICK)) report "case 11 AY clock interrupted" severity failure;
                end if;
                previous := now;
            end if;
        end process;

        process
            variable released_at : time;
        begin
            wait until rising_edge(AY_RESET_N);
            released_at := now;
            wait until COMMAND = "11";
            assert ((now - released_at >= 100 ns) and (HOST_BUS = x"07"))
                report "Expected R7 address after the reset recovery interval" severity failure;
            STARTUP_CHECKED <= true;
            wait;
        end process;

        process
            variable expected_reads, value, seed : natural := 0;
            variable idle_since : time;
            function BYTE_OF(number : natural) return std_logic_vector is
            begin
                return std_logic_vector(to_unsigned(number, 8));
            end function;
            procedure ADDRESS(number : natural) is
            begin
                wait until (COMMAND = "11");
                wait until (COMMAND = "00");
                assert ((HOST_BUS = BYTE_OF(number)) and (AY_PIN_DATA = BYTE_OF(number)) and
                        (TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0'))
                    report "case 11 wrong address, expected " & REGISTER_NAME(number) severity failure;
            end procedure;
            procedure WRITE_REG(number, data : natural) is
                variable exit_at : time;
            begin
                ADDRESS(number);
                wait until (COMMAND = "10");
                wait until (COMMAND = "00");
                assert ((HOST_BUS = BYTE_OF(data)) and (AY_PIN_DATA = BYTE_OF(data)))
                    report "case 11 wrong WRITE to " & REGISTER_NAME(number) severity failure;
                exit_at := now;
                wait until rising_edge(TRANSFER_ENABLE_N);
                assert ((now - exit_at) = (4 * TICK)) report "case 11 WRITE isolation" severity failure;
                wait until falling_edge(TRANSFER_DIRECTION);
                assert ((now - exit_at) = (9 * TICK)) report "case 11 WRITE turnaround" severity failure;
                idle_since := now;
            end procedure;
            procedure READ_REG(number : natural; expected : integer; held : boolean := false; prime : integer := -1) is
                variable latch_exit, entry_at : time;
                variable hold_ticks, bus_value : natural;
            begin
                if (not held) then
                    ADDRESS(number);
                    latch_exit := now;
                    hold_ticks := 4;
                    bus_value := number;
                    if (prime >= 0) then
                        hold_ticks := 8;
                        bus_value := prime;
                    end if;
                    wait for ((hold_ticks - 2) * TICK);
                    assert ((TRANSFER_DIRECTION = '1') and (HOST_BUS = BYTE_OF(bus_value)) and (AY_PIN_DATA = BYTE_OF(bus_value)))
                        report "case 11 wrong inactive DA" severity failure;
                    wait until rising_edge(TRANSFER_ENABLE_N);
                    assert ((now - latch_exit) = (hold_ticks * TICK)) report "case 11 address isolation" severity failure;
                end if;
                wait until (COMMAND = "01");
                entry_at := now;
                if held then
                    assert ((TRANSFER_ENABLE_N'last_event >= (now - idle_since)) and (TRANSFER_DIRECTION'last_event >= (now - idle_since)))
                        report "case 11 held READ lost isolation" severity failure;
                end if;
                assert ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '1')) report "case 11 READ entry ownership" severity failure;
                wait until falling_edge(TRANSFER_ENABLE_N);
                assert ((now - entry_at) = (12 * TICK)) report "case 11 receive enable" severity failure;
                wait until rising_edge(TRIGGER);
                assert ((now - entry_at) = (16 * TICK)) report "case 11 sample marker" severity failure;
                wait for TICK;
                if (expected >= 0) then
                    assert ((AY_PIN_DATA = BYTE_OF(expected)) and (AY_PIN_DATA'last_event >= TICK))
                        report "case 11 " & REGISTER_NAME(number) & " expected " & integer'image(expected) &
                               ", observed " & to_hstring(AY_PIN_DATA) severity failure;
                end if;
                wait for 1 fs;
                assert ((TRANSFER_ENABLE_N = '1') and (TRANSFER_ENABLE_N'last_event = 1 fs) and (TRIGGER = '0') and
                        (TRIGGER'last_event = 1 fs) and (TRANSFER_DIRECTION'last_event >= (now - entry_at)))
                    report "case 11 READ marker width or isolation" severity failure;
                expected_reads := (expected_reads + 1);
            end procedure;
            procedure CHECK_ISOLATED(start_at : time) is
                variable duration : time := (now - start_at);
            begin
                assert ((COMMAND = "00") and (COMMAND'last_event >= duration) and
                        (TRIGGER = '0') and (TRIGGER'last_event >= duration) and
                        (TRANSFER_ENABLE_N = '1') and (TRANSFER_ENABLE_N'last_event >= duration) and
                        (TRANSFER_DIRECTION = '0') and (TRANSFER_DIRECTION'last_event >= duration))
                    report "case 11 unexpected bus activity during reset or deselection" severity failure;
            end procedure;
            variable pulse_at : time;
        begin
            wait until rising_edge(AY_RESET_N);
            CHECK_ISOLATED(now - (16 * TICK));
            WRITE_REG(7, 63);
            for reg in 8 to 10 loop WRITE_REG(reg, 0); end loop;
            for pass in 1 to 2 loop
                seed := SEEDS(pass)(0);
                WRITE_REG(0, seed);
                READ_REG(0, seed, prime => (255 - seed));
                READ_REG(0, seed);
            end loop;
            for pass in 1 to 2 loop
                seed := SEEDS(pass)(0);
                for high in 0 to 15 loop
                    WRITE_REG(0, seed);
                    WRITE_REG(2, 60);
                    WRITE_REG((16 * high), (255 - seed));
                    if (high = 0) then READ_REG(0, (255 - seed)); else READ_REG(0, seed); end if;
                    READ_REG(2, 60);
                end loop;
            end loop;
            for index in MASKED_REGISTERS'range loop
                for pass in 0 to 1 loop
                    value := MASKS(MASKED_REGISTERS(index));
                    if (MASKED_REGISTERS(index) <= 5) then value := 5; end if;
                    WRITE_REG(MASKED_REGISTERS(index), (value + (pass * (255 - MASKS(MASKED_REGISTERS(index))))));
                    if (MASKED_REGISTERS(index) <= 5) then READ_REG(MASKED_REGISTERS(index), value, held => true); end if;
                    READ_REG(MASKED_REGISTERS(index), value);
                end loop;
            end loop;
            for reg in 14 to 15 loop
                for pass in 1 to 2 loop
                    READ_REG(reg, reg, prime => SEEDS(pass)(0));
                    READ_REG(reg, reg);
                end loop;
            end loop;
            for pass in 1 to 2 loop
                seed := SEEDS(pass)(0);
                WRITE_REG(0, seed);
                READ_REG(0, seed);
                wait until rising_edge(AY_CS_N);
                pulse_at := now;
                wait until falling_edge(AY_CS_N);
                assert ((now - pulse_at) = (64 * TICK)) report "case 11 deselect width" severity failure;
                CHECK_ISOLATED(pulse_at);
                idle_since := now;
                READ_REG(0, seed, held => true);
                READ_REG(0, seed);
            end loop;
            for pass in 1 to 2 loop
                for reg in 0 to 13 loop WRITE_REG(reg, SEEDS(pass)(reg)); end loop;
                for reg in 1 to 13 loop READ_REG(reg, SEEDS(pass)(reg)); end loop;
                READ_REG(0, SEEDS(pass)(0));
                wait until falling_edge(AY_RESET_N);
                pulse_at := now;
                wait until rising_edge(AY_RESET_N);
                CHECK_ISOLATED(pulse_at);
                idle_since := now;
                READ_REG(0, -1, held => true);
                for reg in 0 to 13 loop READ_REG(reg, 0); end loop;
                WRITE_REG(0, SEEDS(pass)(0));
                READ_REG(0, SEEDS(pass)(0));
            end loop;
            wait until falling_edge(AY_RESET_N);
            pulse_at := now;
            wait until FINISHED;
            CHECK_ISOLATED(pulse_at);
            assert ((ADDRESSES = 308) and (WRITES = 152) and (READS = expected_reads) and
                    (MARKS = READS) and (DESELECTS = 2) and STARTUP_CHECKED)
                report "case 11 extra or missing command, sample marker or select pulse" severity failure;
            SURVEY_CHECKED <= true;
            wait;
        end process;
    end generate;

    process
    begin
        wait until FINISHED;
        wait for 1 fs;
        assert ((MODE /= 11) or SURVEY_CHECKED)
            report "case 11 survey did not complete" severity failure;
        report "PASS bus qualification and readback case " & integer'image(MODE);
        finish;
    end process;

    process
    begin
        if (MODE = 10) then
            wait for 99 ms;
        else
            wait for 4 ms;
        end if;
        assert false report "Bus sequence failed to reach final park" severity failure;
        wait;
    end process;
end architecture TESTBENCH;
