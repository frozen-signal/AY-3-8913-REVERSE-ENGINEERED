--------------------------------------------------------------------------------
-- File: AY_HELD_WRITE_TB.vhdl
-- Description: Check which register a WRITE updates after deselection by
--              reading back held and freshly latched addresses.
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

entity AY_HELD_WRITE_TB is
    generic (
        WRITE_RULE : string := "replica";
        SYS_CLK_HZ : positive := 150_000_000
    );
end entity AY_HELD_WRITE_TB;

architecture TESTBENCH of AY_HELD_WRITE_TB is
    constant TICK : time := 69_841_280 fs;
    subtype BYTE_VALUE is std_logic_vector(7 downto 0);
    constant RELEASED : BYTE_VALUE := (others => 'Z');
    signal STIMULUS_CLK : std_logic := '0';
    signal AY_CLOCK, AY_RESET_N, AY_CS_N, BDIR, BC1, TRANSFER_DIRECTION, TRANSFER_ENABLE_N, TRIGGER : std_logic;
    signal COMMAND, AY_PIN_COMMAND : std_logic_vector(1 downto 0);
    signal AY_PIN_RESET_N, AY_PIN_CS_N, DEVICE_DRIVE : std_logic;
    signal HOST_BUS, AY_PIN_DATA, DEVICE_DATA : BYTE_VALUE;
begin
    STIMULUS_CLK <= (not STIMULUS_CLK) after (TICK / 2);
    U_HOST : entity work.AY_TEST_HOST(TESTBENCH)
        generic map (PROGRAM_ID => 39)
        port map (STIMULUS_CLK => STIMULUS_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
                  AY_RESET_N => AY_RESET_N, AY_CS_N => AY_CS_N, AY_CLOCK => AY_CLOCK,
                  TRANSFER_DIRECTION => TRANSFER_DIRECTION, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, TRIGGER => TRIGGER);
    COMMAND <= (BDIR & BC1);
    AY_PIN_COMMAND <= transport COMMAND after 12 ns;
    AY_PIN_RESET_N <= transport AY_RESET_N after 12 ns;
    AY_PIN_CS_N <= transport AY_CS_N after 12 ns;
    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    HOST_BUS <= transport to_x01(AY_PIN_DATA) after 8 ns when ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    AY_PIN_DATA <= DEVICE_DATA when (DEVICE_DRIVE = '1') else RELEASED;

    REPLICA_CASE : if (WRITE_RULE = "replica") generate
        signal CORE_CLK : std_logic := '0';
    begin
        CORE_CLK <= (not CORE_CLK) after ((1 sec / SYS_CLK_HZ) / 2);
        U_AY : entity work.AY8913(RTL)
            generic map (SYS_CLK_HZ => SYS_CLK_HZ)
            port map (SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N,
                      CHIP_SELECT_N => AY_PIN_CS_N, BDIR => AY_PIN_COMMAND(1), BC1 => AY_PIN_COMMAND(0),
                      A8 => '1', A9_N => '0', DA_IN => AY_PIN_DATA, DA_OUT => DEVICE_DATA,
                      DA_OE => DEVICE_DRIVE, LEVEL_A => open, LEVEL_B => open, LEVEL_C => open);
    else generate
        -- These witnesses change storage on actual pin-level WRITE pulses.
        -- All subsequent READs return whatever was stored there.
        type REGISTER_FILE is array (0 to 15) of BYTE_VALUE;
        signal REGISTERS : REGISTER_FILE;
        signal ADDRESS_INDEX : natural range 0 to 15;
        signal ADDRESS_VALID : boolean;
    begin
        assert ((WRITE_RULE = "qualified") or (WRITE_RULE = "previous") or
                (WRITE_RULE = "ignore_prefix") or (WRITE_RULE = "both"))
            report "Unknown case 39 witness model" severity failure;
        DEVICE_DRIVE <= '1' when ((AY_PIN_RESET_N = '1') and (AY_PIN_CS_N = '0') and
                                  (AY_PIN_COMMAND = "01") and ADDRESS_VALID) else '0';
        DEVICE_DATA <= REGISTERS(ADDRESS_INDEX);
        process (AY_PIN_RESET_N, AY_PIN_CS_N, AY_PIN_COMMAND)
            variable after_deselect : boolean := false;
            variable last_read : natural range 0 to 15 := 0;
        begin
            if (AY_PIN_RESET_N = '0') then
                REGISTERS <= (others => (others => '0'));
                ADDRESS_INDEX <= 0;
                ADDRESS_VALID <= false;
                after_deselect := false;
                last_read := 0;
            elsif (AY_PIN_CS_N = '1') then
                after_deselect := true;
            elsif (AY_PIN_COMMAND'event and (AY_PIN_COMMAND = "00")) then
                case AY_PIN_COMMAND'last_value is
                    when "11" =>
                        ADDRESS_INDEX <= to_integer(unsigned(AY_PIN_DATA(3 downto 0)));
                        ADDRESS_VALID <= (AY_PIN_DATA(7 downto 4) = x"0");
                        after_deselect := false;
                    when "01" =>
                        last_read := ADDRESS_INDEX;
                    when "10" =>
                        if (after_deselect and (WRITE_RULE = "both")) then
                            REGISTERS(0) <= AY_PIN_DATA;
                            REGISTERS(2) <= AY_PIN_DATA;
                        elsif (after_deselect and (WRITE_RULE = "previous")) then
                            REGISTERS(last_read) <= AY_PIN_DATA;
                        elsif (ADDRESS_VALID or (after_deselect and (WRITE_RULE = "ignore_prefix"))) then
                            REGISTERS(ADDRESS_INDEX) <= AY_PIN_DATA;
                        end if;
                    when others => null;
                end case;
            end if;
        end process;
    end generate;

    assert ((DEVICE_DRIVE /= '1') or (TRANSFER_DIRECTION /= '1') or (TRANSFER_ENABLE_N /= '0'))
        report "Simultaneous AY and host drive" severity failure;

    process (STIMULUS_CLK)
        variable tick_number, start_tick, release_tick, transaction, trial, slot, age : natural := 0;
        variable last_tx, is_read, latch, do_write, selected, idle : boolean := false;
        variable tx, receive_window, cs_high, marker_high : boolean;
        variable address, data, reply, seed0, seed2, target, bare, r0, r2 : natural := 0;
        variable expected_cmd : std_logic_vector(1 downto 0);
        variable driven : BYTE_VALUE;
        variable frame : std_logic_vector(10 downto 0);
        variable prior_reset, prior_dir : std_logic := '0';
        variable disabled_ticks : natural := 0;
    begin
        if falling_edge(STIMULUS_CLK) then
            tx := ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0'));
            if ((AY_RESET_N = '1') and (prior_reset = '0')) then
                assert (transaction = 0) report "case 39 extra reset release" severity failure;
                release_tick := tick_number;
            end if;
            if (tx and (not last_tx)) then
                if is_read then
                    assert ((tick_number - start_tick) >= (42 + (11 * 128))) report "case 39 previous report cut short" severity failure;
                elsif do_write then
                    assert ((tick_number - start_tick) >= 116) report "case 39 previous WRITE marker cut short" severity failure;
                end if;
                transaction := (transaction + 1);
                trial := ((transaction - 1) / 10);
                slot := ((transaction - 1) mod 10);
                assert (transaction <= 121) report "case 39 extra transmit window" severity failure;
                if (transaction = 1) then
                    assert ((tick_number - release_tick) = 21) report "case 39 startup timing" severity failure;
                elsif (slot = 5) then
                    assert ((tick_number - start_tick) = 2128) report "case 39 held address spacing" severity failure;
                elsif (slot = 6) then
                    assert ((tick_number - start_tick) = 2048) report "case 39 fresh READ spacing" severity failure;
                end if;
                start_tick := tick_number;
                seed0 := 165; seed2 := 91; target := 60;
                if (trial >= 6) then seed0 := 90; seed2 := 164; target := 195; end if;
                bare := (16 * (trial mod 2));
                selected := (((trial mod 6) / 2) = 1);
                idle := (((trial mod 6) / 2) = 2);
                r0 := seed0;
                r2 := seed2;
                if (selected and (bare = 0)) then
                    r0 := target;
                elsif ((not idle) and (not selected)) then
                    if (WRITE_RULE = "both") then
                        r0 := target; r2 := target;
                    elsif (WRITE_RULE = "previous") then
                        r2 := target;
                    elsif ((WRITE_RULE = "ignore_prefix") or (bare = 0)) then
                        r0 := target;
                    end if;
                end if;
                is_read := ((slot = 2) or (slot = 3) or (slot >= 6));
                latch := (slot /= 5);
                do_write := ((slot <= 1) or ((slot = 5) and (not idle)));
                case slot is
                    when 0 => address := 0; data := seed0;
                    when 1 => address := 2; data := seed2;
                    when 2 => address := 0; data := target; reply := seed0;
                    when 3 => address := 2; data := target; reply := seed2;
                    when 4 => address := bare; data := bare;
                    when 5 => address := target; data := target;
                    when 6 | 7 => address := 0; data := (60 + (slot mod 2)); reply := r0;
                    when others => address := 2; data := (60 + (slot mod 2)); reply := r2;
                end case;
                if (transaction = 121) then address := 7; data := 63; end if;
            end if;
            age := (tick_number - start_tick);
            if (transaction > 0) then
                assert (tx = ((is_read and (age < 20)) or ((not is_read) and (age < 56))))
                    report "case 39 wrong transmit width" severity failure;
                if tx then
                    driven := std_logic_vector(to_unsigned(data, 8));
                    if (age < 16) then driven := std_logic_vector(to_unsigned(address, 8)); end if;
                    assert ((DEVICE_DRIVE = '0') and (HOST_BUS = driven) and (AY_PIN_DATA = driven))
                        report "case 39 host drive or data mismatch" severity failure;
                end if;
            end if;
            expected_cmd := "00";
            if (latch and (age >= 4) and (age < 12)) then expected_cmd := "11"; end if;
            if (do_write and (age >= 20) and (age < 52)) then expected_cmd := "10"; end if;
            if (is_read and (age >= 25) and (age < 43)) then expected_cmd := "01"; end if;
            assert (COMMAND = expected_cmd) report "case 39 unexpected bus command" severity failure;
            receive_window := (is_read and (age >= 37) and (age < 42));
            assert (receive_window = ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')))
                report "case 39 wrong receive window" severity failure;
            if receive_window then
                driven := std_logic_vector(to_unsigned(reply, 8));
                assert ((DEVICE_DRIVE = '1') and (HOST_BUS = driven) and (AY_PIN_DATA = driven))
                    report "case 39 trial " & integer'image(trial + 1) & " wrong " & REGISTER_NAME(address) &
                           " readback, expected " & to_hstring(driven) & ", got " & to_hstring(HOST_BUS) severity failure;
            elsif (is_read and (age = 25)) then
                assert ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
                    report "case 39 host active at READ entry" severity failure;
            end if;
            cs_high := false;
            if ((slot = 4) and (age >= 2043) and (age < 2107)) then
                cs_high := (not selected);
                assert ((COMMAND = "00") and (TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '1') and
                        (DEVICE_DRIVE = '0') and (HOST_BUS = RELEASED)) report "case 39 pause ownership" severity failure;
            end if;
            assert ((AY_CS_N = '1') = cs_high) report "case 39 select pulse" severity failure;
            marker_high := (do_write and (age >= 52) and (age < 116));
            if (is_read and (age >= 42) and (age < (42 + (11 * 128)))) then
                frame := ("10" & std_logic_vector(to_unsigned(reply, 8)) & '1');
                marker_high := (frame((age - 42) / 128) = '1');
            end if;
            assert ((TRIGGER = '1') = marker_high) report "case 39 unexpected marker report bit" severity failure;
            if (TRANSFER_DIRECTION /= prior_dir) then
                assert ((disabled_ticks >= 4) and (TRANSFER_ENABLE_N = '1')) report "case 39 DIR without isolation" severity failure;
            end if;
            if (TRANSFER_ENABLE_N = '1') then disabled_ticks := (disabled_ticks + 1); else disabled_ticks := 0; end if;
            if ((AY_RESET_N = '0') and (prior_reset = '1')) then
                assert ((transaction = 121) and (age = 2100) and (DEVICE_DRIVE = '0') and
                        (AY_PIN_DATA = RELEASED) and (HOST_BUS = RELEASED))
                    report "case 39 missing transactions or wrong final park" severity failure;
            end if;
            last_tx := tx;
            prior_dir := TRANSFER_DIRECTION;
            prior_reset := AY_RESET_N;
            tick_number := (tick_number + 1);
        end if;
    end process;

    process
    begin
        wait until rising_edge(AY_RESET_N);
        wait until falling_edge(AY_RESET_N);
        wait for (80 * TICK);
        assert ((AY_RESET_N = '0') and (COMMAND = "00") and (TRANSFER_ENABLE_N = '1') and (HOST_BUS = RELEASED))
            report "Incorrect case 39 final park" severity failure;
        report "PASS case 39 parked, " & WRITE_RULE;
        std.env.stop;
        wait;
    end process;
end architecture TESTBENCH;
