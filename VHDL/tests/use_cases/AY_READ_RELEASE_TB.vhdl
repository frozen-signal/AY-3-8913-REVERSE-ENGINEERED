--------------------------------------------------------------------------------
-- File: AY_READ_RELEASE_TB.vhdl
-- Description: Check DA bus ownership and release timing around isolated READs
--              and chip-select pulses.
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

entity AY_READ_RELEASE_TB is
    generic (
        RELEASE_DELAY_NS : natural range 0 to 400 := 0;
        SYS_CLK_HZ : positive := 150_000_000
    );
end entity AY_READ_RELEASE_TB;

architecture TESTBENCH of AY_READ_RELEASE_TB is
    constant TICK : time := 69_841_280 fs;
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    constant RELEASED : BUS_BYTE := (others => 'Z');
    type SLOT_KIND is (SEED_WRITE, CONTROL_READ, OPPOSITE_READ, OPPOSITE_IDLE,
                       SAME_READ, SAME_IDLE, HANDOFF, MUTE_WRITE);
    type SLOT_LIST is array (natural range <>) of SLOT_KIND;
    constant TRIAL : SLOT_LIST := (SEED_WRITE, CONTROL_READ, OPPOSITE_READ, OPPOSITE_IDLE,
        SAME_READ, HANDOFF, SAME_IDLE, HANDOFF, OPPOSITE_IDLE, OPPOSITE_READ,
        SAME_IDLE, HANDOFF, SAME_READ, HANDOFF);
    constant PROGRAM : SLOT_LIST := (TRIAL & TRIAL & MUTE_WRITE);
    signal STIMULUS_CLK, CORE_CLK : std_logic := '0';
    signal BDIR, BC1, AY_CLOCK, AY_RESET_N, AY_CS_N, TRANSFER_DIRECTION, TRANSFER_ENABLE_N, TRIGGER : std_logic;
    signal AY_PIN_RESET_N, AY_PIN_CS_N, HOST_ACTIVE, AY_PIN_OE : std_logic;
    signal AY_PIN_COMMAND : std_logic_vector(1 downto 0);
    signal HOST_BUS, AY_PIN_DATA : BUS_BYTE;
    signal ADDRESSES, WRITES, READS, DESELECTS : natural := 0;
begin
    STIMULUS_CLK <= (not STIMULUS_CLK) after (TICK / 2);
    CORE_CLK <= (not CORE_CLK) after ((1 sec / SYS_CLK_HZ) / 2);
    U_HOST : entity work.AY_TEST_HOST
        generic map (PROGRAM_ID => 46)
        port map (STIMULUS_CLK => STIMULUS_CLK, DA => HOST_BUS, BDIR => BDIR, BC1 => BC1,
                  AY_CLOCK => AY_CLOCK, AY_CS_N => AY_CS_N, AY_RESET_N => AY_RESET_N,
                  TRANSFER_DIRECTION => TRANSFER_DIRECTION, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, TRIGGER => TRIGGER);

    AY_PIN_COMMAND <= transport (BDIR & BC1) after 12 ns;
    AY_PIN_RESET_N <= transport AY_RESET_N after 12 ns;
    AY_PIN_CS_N <= transport AY_CS_N after 12 ns;
    HOST_ACTIVE <= transport (TRANSFER_DIRECTION and (not TRANSFER_ENABLE_N)) after 8 ns;
    AY_PIN_DATA <= transport HOST_BUS after 8 ns when ((TRANSFER_DIRECTION = '1') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;
    HOST_BUS <= transport to_x01(AY_PIN_DATA) after 8 ns when ((TRANSFER_DIRECTION = '0') and (TRANSFER_ENABLE_N = '0')) else RELEASED after 8 ns;

    AY_DEVICE : block
        signal DEVICE_OE : std_logic;
        signal DEVICE_DATA, HELD_DATA : BUS_BYTE;
    begin
        U_AY : entity work.AY8913(RTL)
            generic map (SYS_CLK_HZ => SYS_CLK_HZ)
            port map (SYS_CLK => CORE_CLK, CLOCK => AY_CLOCK, RESET_N => AY_PIN_RESET_N, CHIP_SELECT_N => AY_PIN_CS_N,
                      BDIR => AY_PIN_COMMAND(1), BC1 => AY_PIN_COMMAND(0), A8 => '1', A9_N => '0',
                      DA_IN => AY_PIN_DATA, DA_OUT => DEVICE_DATA, DA_OE => DEVICE_OE,
                      LEVEL_A => open, LEVEL_B => open, LEVEL_C => open);
        process (all)
        begin
            if (DEVICE_OE = '1') then
                HELD_DATA <= DEVICE_DATA;
            end if;
        end process;
        AY_PIN_OE <= '1' when (DEVICE_OE = '1') else '0' after (RELEASE_DELAY_NS * 1 ns);
        AY_PIN_DATA <= HELD_DATA when (AY_PIN_OE = '1') else RELEASED;
    end block;
    assert (not ((AY_PIN_OE = '1') and (HOST_ACTIVE = '1')))
        report "Simultaneous host and AY drive" severity failure;

    process (AY_PIN_COMMAND)
    begin
        if (AY_PIN_COMMAND'event) then
            case AY_PIN_COMMAND is
                when "11" => ADDRESSES <= (ADDRESSES + 1);
                when "10" => WRITES <= (WRITES + 1);
                when "01" => READS <= (READS + 1);
                when others => null;
            end case;
        end if;
    end process;
    process (AY_PIN_CS_N)
    begin
        if rising_edge(AY_PIN_CS_N) then
            DESELECTS <= (DESELECTS + 1);
        end if;
    end process;

    process
        variable addr, seed, payload, reply : BUS_BYTE;
        variable command : std_logic_vector(1 downto 0);
        variable ordinary_write, ordinary_read, isolated_read, rx, tx, selected : boolean;
        variable duration, disable_tick, frame_cell, isolated_reads, idle_slots : natural := 0;
        variable marker : std_logic;
    begin
        wait until rising_edge(AY_RESET_N);
        assert (now >= (256 * TICK)) report "Initial reset too short" severity failure;
        wait for (16 * TICK);
        for slot in PROGRAM'range loop
            addr := x"00";
            seed := x"A5";
            if (slot >= TRIAL'length) then
                seed := x"5A";
            end if;
            reply := seed;
            payload := seed;
            ordinary_write := ((PROGRAM(slot) = SEED_WRITE) or (PROGRAM(slot) = MUTE_WRITE));
            ordinary_read := (PROGRAM(slot) = CONTROL_READ);
            isolated_read := ((PROGRAM(slot) = OPPOSITE_READ) or (PROGRAM(slot) = SAME_READ));
            duration := 256;
            disable_tick := 25;
            case PROGRAM(slot) is
                when MUTE_WRITE => addr := x"07"; payload := x"3F"; duration := 313; disable_tick := 61;
                when SEED_WRITE => disable_tick := 61;
                when CONTROL_READ => duration := 2048; disable_tick := 21;
                when HANDOFF => duration := 80;
                when OPPOSITE_READ | OPPOSITE_IDLE => payload := (not seed);
                when others => null;
            end case;
            if isolated_read then
                isolated_reads := (isolated_reads + 1);
            elsif ((PROGRAM(slot) = SAME_IDLE) or (PROGRAM(slot) = OPPOSITE_IDLE)) then
                idle_slots := (idle_slots + 1);
            end if;
            for elapsed in 0 to (duration - 1) loop
                wait until falling_edge(STIMULUS_CLK);
                command := "00";
                selected := ((PROGRAM(slot) /= HANDOFF) or (elapsed >= 64));
                rx := (ordinary_read and (elapsed >= 38) and (elapsed < 43));
                tx := ((PROGRAM(slot) /= HANDOFF) and (elapsed >= 5) and (elapsed < disable_tick));
                if ((PROGRAM(slot) /= HANDOFF) and (elapsed >= 9) and (elapsed < 17)) then
                    command := "11";
                elsif (ordinary_write and (elapsed >= 25) and (elapsed < 57)) then
                    command := "10";
                elsif ((ordinary_read and (elapsed >= 26) and (elapsed < 44)) or
                       (isolated_read and (elapsed >= 30) and (elapsed < 48))) then
                    command := "01";
                end if;
                assert ((AY_PIN_COMMAND = command) and ((AY_PIN_CS_N = '0') = selected) and
                        (AY_PIN_RESET_N = '1') and ((TRANSFER_ENABLE_N = '0') = (tx or rx)) and
                        ((TRANSFER_DIRECTION = '1') = ((PROGRAM(slot) /= HANDOFF) and (elapsed >= 2) and (elapsed < (disable_tick + 5)))))
                    report "Command, select or host driver at slot " & natural'image(slot) & " tick " & natural'image(elapsed)
                    severity failure;
                if ((PROGRAM(slot) /= HANDOFF) and (elapsed >= 1) and (elapsed < (disable_tick + 4))) then
                    if (elapsed < 21) then
                        assert (HOST_BUS = addr) report "Incorrect address" severity failure;
                    elsif (not ordinary_read) then
                        assert (HOST_BUS = payload) report "Incorrect WRITE or prime" severity failure;
                    end if;
                elsif rx then
                    assert (HOST_BUS = reply) report "Fresh control readback" severity failure;
                else
                    assert (HOST_BUS = RELEASED) report "host still driving" severity failure;
                end if;
                if tx then
                    assert (AY_PIN_DATA = HOST_BUS) report "Host byte did not reach AY pins" severity failure;
                elsif (isolated_read and (elapsed >= 40) and (elapsed < 48)) then
                    assert ((AY_PIN_OE = '1') and (AY_PIN_DATA = seed)) report "Known R0 bit did not take ownership" severity failure;
                elsif (isolated_read and (elapsed = 51) and ((RELEASE_DELAY_NS = 0) or (RELEASE_DELAY_NS = 400))) then
                    assert ((AY_PIN_OE = '1') = (RELEASE_DELAY_NS = 400)) report "Release witness missed" severity failure;
                elsif ((PROGRAM(slot) = SAME_IDLE) or (PROGRAM(slot) = OPPOSITE_IDLE) or
                       (PROGRAM(slot) = HANDOFF) or (isolated_read and (elapsed >= 58))) then
                    assert (AY_PIN_OE = '0') report "Unexpected AY pins driver" severity failure;
                end if;
                marker := '0';
                if (ordinary_write and (elapsed >= 57) and (elapsed < 121)) then
                    marker := '1';
                elsif (ordinary_read and (elapsed >= 43)) then
                    frame_cell := ((elapsed - 43) / 128);
                    case frame_cell is
                        when 0 | 10 => marker := '1';
                        when 1 to 8 => marker := reply(frame_cell - 1);
                        when others => null;
                    end case;
                end if;
                assert (TRIGGER = marker) report "Unexpected marker data or observation-window marker" severity failure;
            end loop;
        end loop;
        for index in 1 to 128 loop
            wait until falling_edge(STIMULUS_CLK);
            assert ((AY_PIN_RESET_N = '0') and (AY_PIN_CS_N = '0') and (AY_PIN_COMMAND = "00") and
                    (TRANSFER_ENABLE_N = '1') and (TRANSFER_DIRECTION = '0') and (HOST_BUS = RELEASED) and (TRIGGER = '0'))
                report "Incorrect final park" severity failure;
        end loop;
        assert ((ADDRESSES = 21) and (WRITES = 3) and (READS = 10) and (DESELECTS = 8) and
                (isolated_reads = 8) and (idle_slots = 8)) report "Incomplete case 46 sequence" severity failure;
        report "PASS case 46 21 addresses, 3 normal WRITEs, 2 full R0 controls, 8 isolated READs, 8 matched idle slots and 8 inactive /CS pulses. Extra release ns=" & natural'image(RELEASE_DELAY_NS);
        std.env.stop;
        wait;
    end process;
end architecture TESTBENCH;
