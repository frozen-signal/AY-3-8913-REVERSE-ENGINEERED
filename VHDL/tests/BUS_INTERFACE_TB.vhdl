--------------------------------------------------------------------------------
-- File: BUS_INTERFACE_TB.vhdl
-- Description: Check address and data sampling, command qualification and DA
--              bus ownership.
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

entity BUS_INTERFACE_TB is
    generic (
        SYS_CLK_HZ       : positive := 150_000_000;
        EXPECTED_SAMPLES : positive := ((SYS_CLK_HZ / 20_000_000) + 3)
    );
end entity BUS_INTERFACE_TB;

architecture TESTBENCH of BUS_INTERFACE_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    constant RELEASED : BUS_BYTE := (others => 'Z');

    -- Observable outputs are latch, write, and DA output-enable, in that order.
    subtype WINDOWS is std_logic_vector(2 downto 0);
    constant CLOSED     : WINDOWS := "000";
    constant LATCH_ONLY : WINDOWS := "100";
    constant WRITE_ONLY : WINDOWS := "010";
    constant DRIVE_ONLY : WINDOWS := "001";

    signal SYS_CLK       : std_logic := '0';
    signal RESET_N       : std_logic := '0';
    signal SYS_RESET_N   : std_logic;
    signal PAD_RESET_N   : std_logic := '1';  -- Independent stimulus for the raw DA driver path.
    signal CHIP_SELECT_N : std_logic := '0';
    signal COMMAND       : std_logic_vector(1 downto 0) := "00";
    signal A8            : std_logic := '1';
    signal A9_N          : std_logic := '0';
    signal HOST_DRIVE    : std_logic := '0';
    signal HOST_DATA     : BUS_BYTE := x"00";
    signal DA_BUS, DA_OUT, RECEIVED_DATA, REGISTER_READ_DATA : BUS_BYTE;
    signal DA_OE, LATCH_ADDRESS, WRITE_ACTIVE                : std_logic;
    signal LIVE_ADDRESS_MATCH, CLEAR_ADDRESS_MATCH           : std_logic;

    type TEST_REGISTERS is array (0 to 15) of BUS_BYTE;
    signal REGISTERS           : TEST_REGISTERS := (others => x"00");
    signal HELD_REGISTER       : natural range 0 to 15 := 0;
    signal SAVED_ADDRESS_MATCH : std_logic := '0';
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);
    DA_BUS <= HOST_DATA when (HOST_DRIVE = '1') else RELEASED;
    DA_BUS <= DA_OUT when (DA_OE = '1') else RELEASED;

    assert ((HOST_DRIVE /= '1') or (DA_OE /= '1'))
        report "Host and chip are driving DA at the same time" severity failure;

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_BUS_INTERFACE : entity work.BUS_INTERFACE(RTL)
        generic map (
            SYS_CLK_HZ => SYS_CLK_HZ
        )
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            RESET_N             => (RESET_N and PAD_RESET_N),
            CHIP_SELECT_N       => CHIP_SELECT_N,
            BDIR                => COMMAND(1),
            BC1                 => COMMAND(0),
            A8                  => A8,
            A9_N                => A9_N,
            DA_IN               => DA_BUS,
            DA_OUT              => DA_OUT,
            DA_OE               => DA_OE,
            SAVED_ADDRESS_MATCH => SAVED_ADDRESS_MATCH,
            REGISTER_READ_DATA  => REGISTER_READ_DATA,
            RECEIVED_DATA       => RECEIVED_DATA,
            LIVE_ADDRESS_MATCH  => LIVE_ADDRESS_MATCH,
            CLEAR_ADDRESS_MATCH => CLEAR_ADDRESS_MATCH,
            LATCH_ADDRESS       => LATCH_ADDRESS,
            WRITE_ACTIVE        => WRITE_ACTIVE
        );

    -- Test-side register storage closes the saved-match and readback paths.
    REGISTER_READ_DATA <= REGISTERS(HELD_REGISTER);
    REGISTER_MODEL : process (SYS_CLK)
    begin
        if rising_edge(SYS_CLK) then
            if (CLEAR_ADDRESS_MATCH = '1') then
                SAVED_ADDRESS_MATCH <= '0';
            elsif (LATCH_ADDRESS = '1') then
                HELD_REGISTER <= to_integer(unsigned(RECEIVED_DATA(3 downto 0)));
                SAVED_ADDRESS_MATCH <= LIVE_ADDRESS_MATCH;
            end if;
            if (WRITE_ACTIVE = '1') then
                REGISTERS(HELD_REGISTER) <= RECEIVED_DATA;
            end if;
        end if;
    end process;

    STIMULUS : process
        procedure CHECK_WINDOWS (constant EXPECTED : in WINDOWS) is
            variable observed : WINDOWS;
        begin
            observed := (LATCH_ADDRESS & WRITE_ACTIVE & DA_OE);
            assert (observed = EXPECTED)
                report "BDIR/BC1 " & to_string(COMMAND) & " expected latch/write/DA_OE "
                    & to_string(EXPECTED) & ", got " & to_string(observed)
                severity failure;
            assert (DA_OUT = REGISTER_READ_DATA)
                report "DA_OUT must follow the selected register byte" severity failure;
        end procedure;

        procedure CHECK_EDGES (constant COUNT : in natural; constant EXPECTED : in WINDOWS) is
        begin
            for sample_index in 1 to COUNT loop
                wait until rising_edge(SYS_CLK);
                wait for 1 ps;
                CHECK_WINDOWS(EXPECTED);
            end loop;
        end procedure;

        procedure CHECK_STABLE_FOR (constant DURATION : in time; constant EXPECTED : in WINDOWS) is
            constant END_TIME : time := (now + DURATION);
        begin
            CHECK_WINDOWS(EXPECTED);
            while (now < END_TIME) loop
                wait on LATCH_ADDRESS, WRITE_ACTIVE, DA_OE for (END_TIME - now);
                CHECK_WINDOWS(EXPECTED);
            end loop;
        end procedure;

        procedure LATCH_BYTE (
            constant ADDRESS_BYTE  : in BUS_BYTE;
            constant EXPECT_MATCH  : in std_logic;
            constant INTERMEDIATE  : in std_logic_vector(1 downto 0) := "00"
        ) is
        begin
            HOST_DRIVE <= '1';
            HOST_DATA <= (not ADDRESS_BYTE);
            wait until falling_edge(SYS_CLK);
            wait for 1 ns;
            COMMAND <= INTERMEDIATE;  -- One pin may settle 50 ns before the other.
            CHECK_STABLE_FOR(50 ns, CLOSED);
            COMMAND <= "11";
            CHECK_EDGES((EXPECTED_SAMPLES + 1), CLOSED);
            CHECK_EDGES(1, LATCH_ONLY);

            -- Change the address while the latch is open. Data and match must
            -- both describe the new address after the second sampler edge.
            wait until falling_edge(SYS_CLK);
            HOST_DATA <= ADDRESS_BYTE;
            CHECK_EDGES(1, LATCH_ONLY);
            assert (RECEIVED_DATA = (not ADDRESS_BYTE))
                report "DA changed before the second sampler edge" severity failure;
            CHECK_EDGES(1, LATCH_ONLY);
            assert ((RECEIVED_DATA = ADDRESS_BYTE) and (LIVE_ADDRESS_MATCH = EXPECT_MATCH))
                report "Wrong sampled byte or upper-address match for " & to_hstring(ADDRESS_BYTE)
                severity failure;
            CHECK_EDGES(1, LATCH_ONLY);
            assert ((HELD_REGISTER = to_integer(unsigned(ADDRESS_BYTE(3 downto 0))))
                    and (SAVED_ADDRESS_MATCH = EXPECT_MATCH))
                report "Wrong latched address or saved match" severity failure;
            CHECK_STABLE_FOR(300 ns, LATCH_ONLY);
            wait until falling_edge(SYS_CLK);
            COMMAND <= "00";
            CHECK_EDGES(1, LATCH_ONLY);
            CHECK_EDGES(1, CLOSED);
            wait for 50 ns;
            HOST_DRIVE <= '0';
        end procedure;

        procedure WRITE_BYTE (constant DATA_BYTE : in BUS_BYTE; constant EXPECTED : in WINDOWS) is
        begin
            HOST_DRIVE <= '1';
            HOST_DATA <= DATA_BYTE;
            wait for 50 ns;
            wait until falling_edge(SYS_CLK);
            COMMAND <= "10";
            CHECK_EDGES((EXPECTED_SAMPLES + 1), CLOSED);
            CHECK_EDGES(1, EXPECTED);
            assert (RECEIVED_DATA = DATA_BYTE) report "Wrong write byte" severity failure;
            CHECK_STABLE_FOR(1800 ns, EXPECTED);
            wait until falling_edge(SYS_CLK);
            COMMAND <= "00";
            CHECK_EDGES(1, EXPECTED);
            CHECK_EDGES(1, CLOSED);
            wait for 100 ns;
            HOST_DRIVE <= '0';
        end procedure;

        procedure BEGIN_READ (constant EXPECTED_DATA : in BUS_BYTE) is
            variable read_start : time;
        begin
            wait until falling_edge(SYS_CLK);
            wait for 1 ns;
            COMMAND <= "01";
            read_start := now;
            CHECK_EDGES((EXPECTED_SAMPLES + 2), CLOSED);
            CHECK_EDGES(1, DRIVE_ONLY);
            assert (((now - read_start) <= 350 ns) and (DA_BUS = EXPECTED_DATA))
                report "Expected " & to_hstring(EXPECTED_DATA) & " on DA within the read deadline"
                severity failure;
            assert (RECEIVED_DATA = x"00") report "Receiver active during READ" severity failure;
            CHECK_EDGES(2, DRIVE_ONLY);
        end procedure;

        procedure CHECK_RELEASE is
        begin
            wait for 1 ps;  -- Still between rising edges of SYS_CLK.
            CHECK_WINDOWS(CLOSED);
            assert (DA_BUS = RELEASED) report "DA drivers did not release" severity failure;
        end procedure;

        procedure CHECK_REJECTED_READ is
        begin
            COMMAND <= "01";
            CHECK_STABLE_FOR(400 ns, CLOSED);
            assert (DA_BUS = RELEASED) report "Unmatched read drove DA" severity failure;
            COMMAND <= "00";
            CHECK_EDGES(3, CLOSED);
        end procedure;
    begin
        wait for 1 ps;
        CHECK_STABLE_FOR(5 us, CLOSED);
        wait until falling_edge(SYS_CLK);
        RESET_N <= '1';
        CHECK_EDGES(1, CLOSED);
        assert (CLEAR_ADDRESS_MATCH = '1') report "Reset released early" severity failure;
        CHECK_EDGES(1, CLOSED);
        assert (CLEAR_ADDRESS_MATCH = '0') report "Reset release missed" severity failure;
        CHECK_STABLE_FOR(100 ns, CLOSED);
        CHECK_REJECTED_READ;

        LATCH_BYTE(x"00", '1');
        WRITE_BYTE(x"D3", WRITE_ONLY);  -- Write data has a different upper nibble from the address.
        LATCH_BYTE(x"02", '1', "10");   -- BDIR first could overwrite the previous register.
        WRITE_BYTE(x"5A", WRITE_ONLY);
        LATCH_BYTE(x"00", '1', "01");   -- BC1 first could drive DA against the host.
        BEGIN_READ(x"D3");
        -- Assert the raw reset port during a qualified read while the core stays active.
        wait until falling_edge(SYS_CLK);
        PAD_RESET_N <= '0';
        CHECK_RELEASE;
        assert ((SYS_RESET_N = '1') and (CLEAR_ADDRESS_MATCH = '0') and (SAVED_ADDRESS_MATCH = '1'))
            report "The raw DA reset invalidated the selected address" severity failure;
        CHECK_EDGES(2, CLOSED);
        PAD_RESET_N <= '1';
        CHECK_RELEASE;
        CHECK_EDGES(1, CLOSED);
        CHECK_EDGES(1, DRIVE_ONLY);
        assert (DA_BUS = x"D3") report "The qualified read failed to resume" severity failure;
        wait until falling_edge(SYS_CLK);
        COMMAND <= "00";
        CHECK_RELEASE;
        CHECK_EDGES(3, CLOSED);

        LATCH_BYTE(x"10", '0');         -- A new mismatch replaces the saved match.
        CHECK_REJECTED_READ;
        WRITE_BYTE(x"FF", CLOSED);
        A8 <= '0';
        LATCH_BYTE(x"00", '0');
        A8 <= '1';
        A9_N <= '1';
        LATCH_BYTE(x"00", '0');
        A9_N <= '0';
        LATCH_BYTE(x"02", '1');
        BEGIN_READ(x"5A");

        wait until falling_edge(SYS_CLK);
        CHIP_SELECT_N <= '1';
        CHECK_RELEASE;
        CHECK_EDGES(2, CLOSED);
        assert (CLEAR_ADDRESS_MATCH = '0') report "Deselection cleared the address match" severity failure;
        COMMAND <= "10";
        HOST_DRIVE <= '1';
        HOST_DATA <= x"F0";
        CHECK_EDGES((EXPECTED_SAMPLES + 3), CLOSED);
        assert ((RECEIVED_DATA = x"00") and (SAVED_ADDRESS_MATCH = '1'))
            report "Deselection must inhibit reception and retain the address match" severity failure;
        HOST_DRIVE <= '0';
        COMMAND <= "01";
        CHECK_EDGES(3, CLOSED);
        CHIP_SELECT_N <= '0';
        CHECK_EDGES((EXPECTED_SAMPLES + 2), CLOSED);
        CHECK_EDGES(1, DRIVE_ONLY);
        assert (DA_BUS = x"5A") report "Reselected READ lost the saved R2 address" severity failure;
        COMMAND <= "00";
        CHECK_RELEASE;
        CHECK_EDGES(3, CLOSED);

        LATCH_BYTE(x"00", '1');
        BEGIN_READ(x"D3");              -- The rejected write left R0 intact.
        -- Keep READ active and pulse raw reset entirely between two rising edges.
        wait until falling_edge(SYS_CLK);
        RESET_N <= '0';
        CHECK_RELEASE;
        assert (CLEAR_ADDRESS_MATCH = '1') report "Reset must invalidate the match" severity failure;
        wait for (SYS_CLK_PERIOD / 4);
        RESET_N <= '1';
        CHECK_RELEASE;
        CHECK_EDGES(1, CLOSED);
        assert (CLEAR_ADDRESS_MATCH = '1') report "Short reset pulse released early" severity failure;
        CHECK_EDGES(1, CLOSED);
        assert (CLEAR_ADDRESS_MATCH = '0') report "Short reset pulse failed to release" severity failure;
        CHECK_REJECTED_READ;
        LATCH_BYTE(x"00", '1');
        BEGIN_READ(x"D3");
        wait until falling_edge(SYS_CLK);
        RESET_N <= '0';
        CHECK_RELEASE;
        COMMAND <= "00";
        CHECK_STABLE_FOR(5 us, CLOSED);
        RESET_N <= '1';
        CHECK_STABLE_FOR(100 ns, CLOSED);
        CHECK_REJECTED_READ;
        report "BUS_INTERFACE_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
