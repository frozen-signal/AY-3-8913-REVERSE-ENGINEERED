--------------------------------------------------------------------------------
-- File: REGISTER_ACCESS_TB.vhdl
-- Description: Check register selection, write enables and readback, including
--              reads from the absent R16 and R17 ports.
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

entity REGISTER_ACCESS_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity REGISTER_ACCESS_TB;

architecture TESTBENCH of REGISTER_ACCESS_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    subtype WRITE_ENABLES is std_logic_vector(13 downto 0);
    type ADDRESS_BYTES is array (0 to 15) of BUS_BYTE;
    constant NO_WRITES   : WRITE_ENABLES := (others => '0');
    -- Distinct programmed fields expose swapped channels, period halves, and mux inputs.
    constant INITIAL_READS : ADDRESS_BYTES := (
        x"A5", x"03", x"5A", x"0C", x"E1", x"07", x"1B", x"35",
        x"13", x"09", x"1E", x"24", x"C8", x"0D", x"0E", x"0F"
    );

    signal SYS_CLK               : std_logic := '0';
    signal RECEIVED_DATA         : BUS_BYTE := x"00";
    signal LATCH_ADDRESS         : std_logic := '0';
    signal LIVE_ADDRESS_MATCH    : std_logic := '0';
    signal CLEAR_ADDRESS_MATCH   : std_logic := '1';
    signal WRITE_ACTIVE          : std_logic := '0';
    signal SAVED_ADDRESS_MATCH   : std_logic;
    signal REGISTER_READ_DATA    : BUS_BYTE;
    signal REGISTER_WRITE_ENABLE : WRITE_ENABLES;
    signal TONE_PERIOD_A         : std_logic_vector(11 downto 0) := x"3A5";
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_REGISTER_ACCESS : entity work.REGISTER_ACCESS(RTL)
        port map (
            SYS_CLK               => SYS_CLK,
            RECEIVED_DATA         => RECEIVED_DATA,
            LATCH_ADDRESS         => LATCH_ADDRESS,
            LIVE_ADDRESS_MATCH    => LIVE_ADDRESS_MATCH,
            CLEAR_ADDRESS_MATCH   => CLEAR_ADDRESS_MATCH,
            WRITE_ACTIVE          => WRITE_ACTIVE,
            SAVED_ADDRESS_MATCH   => SAVED_ADDRESS_MATCH,
            REGISTER_READ_DATA    => REGISTER_READ_DATA,
            TONE_PERIOD_A         => TONE_PERIOD_A,
            TONE_PERIOD_B         => x"C5A",
            TONE_PERIOD_C         => x"7E1",
            NOISE_PERIOD          => "11011",
            MIXER_DISABLE         => "110101",
            AMPLITUDE_A           => "10011",
            AMPLITUDE_B           => "01001",
            AMPLITUDE_C           => "11110",
            ENVELOPE_PERIOD       => x"C824",
            ENVELOPE_SHAPE        => x"D",
            REGISTER_WRITE_ENABLE => REGISTER_WRITE_ENABLE
        );

    -- One writable owner exercises fine/coarse writes and immediate readback.
    TONE_A_STORAGE : process (SYS_CLK)
    begin
        if rising_edge(SYS_CLK) then
            if (REGISTER_WRITE_ENABLE(0) = '1') then
                TONE_PERIOD_A(7 downto 0) <= RECEIVED_DATA;
            end if;
            if (REGISTER_WRITE_ENABLE(1) = '1') then
                TONE_PERIOD_A(11 downto 8) <= RECEIVED_DATA(3 downto 0);
            end if;
        end if;
    end process;

    STIMULUS : process
        procedure CHECK_DECODE (
            constant EXPECTED_READ   : in BUS_BYTE;
            constant EXPECTED_WRITES : in WRITE_ENABLES := NO_WRITES
        ) is
        begin
            wait for 1 ps;
            assert (REGISTER_WRITE_ENABLE = EXPECTED_WRITES)
                report "Expected write enables " & to_string(EXPECTED_WRITES)
                    & ", got " & to_string(REGISTER_WRITE_ENABLE) severity failure;
            assert (REGISTER_READ_DATA = EXPECTED_READ)
                report "Expected read data " & to_string(EXPECTED_READ)
                    & ", got " & to_string(REGISTER_READ_DATA) severity failure;
        end procedure;

        procedure LATCH_BYTE (constant ADDRESS_BYTE : in BUS_BYTE; constant MATCH : in std_logic) is
        begin
            LATCH_ADDRESS <= '1';
            RECEIVED_DATA <= ADDRESS_BYTE;
            LIVE_ADDRESS_MATCH <= MATCH;
            CHECK_DECODE(x"00");
            wait until rising_edge(SYS_CLK);
            CHECK_DECODE(x"00");
            assert (SAVED_ADDRESS_MATCH = MATCH)
                report "Wrong saved match for address byte " & to_hstring(ADDRESS_BYTE) severity failure;
            LATCH_ADDRESS <= '0';
        end procedure;

        variable expected_enables : WRITE_ENABLES;
    begin
        CHECK_DECODE(x"00");
        assert (SAVED_ADDRESS_MATCH = '0') report "Expected clear match at startup" severity failure;
        CLEAR_ADDRESS_MATCH <= '0';
        LIVE_ADDRESS_MATCH <= '1';
        WRITE_ACTIVE <= '1';
        CHECK_DECODE(x"00");

        -- Check every write line before the next rising edge can update the owner.
        for register_index in INITIAL_READS'range loop
            WRITE_ACTIVE <= '1';
            LATCH_BYTE(std_logic_vector(to_unsigned(register_index, RECEIVED_DATA'length)), '1');
            RECEIVED_DATA <= std_logic_vector(to_unsigned((255 - register_index), RECEIVED_DATA'length));
            LIVE_ADDRESS_MATCH <= '0';
            expected_enables := NO_WRITES;
            if (register_index <= expected_enables'high) then
                expected_enables(register_index) := '1';
            end if;
            CHECK_DECODE(INITIAL_READS(register_index), expected_enables);
            WRITE_ACTIVE <= '0';
            CHECK_DECODE(INITIAL_READS(register_index));
        end loop;

        LATCH_BYTE(x"00", '1');
        RECEIVED_DATA <= x"E7";
        LIVE_ADDRESS_MATCH <= '0';
        WRITE_ACTIVE <= '1';
        CHECK_DECODE(x"A5", (0 => '1', others => '0'));
        wait until rising_edge(SYS_CLK);
        CHECK_DECODE(x"E7", (0 => '1', others => '0'));
        RECEIVED_DATA <= x"5C";
        wait until rising_edge(SYS_CLK);
        CHECK_DECODE(x"5C", (0 => '1', others => '0'));

        LATCH_BYTE(x"01", '1');
        RECEIVED_DATA <= x"F9";
        CHECK_DECODE(x"03", (1 => '1', others => '0'));
        wait until rising_edge(SYS_CLK);
        CHECK_DECODE(x"09", (1 => '1', others => '0'));
        WRITE_ACTIVE <= '0';
        LATCH_BYTE(x"00", '1');
        CHECK_DECODE(x"5C");  -- The R1 write preserved R0.

        -- The accepted WRITE replaces the absent-port read byte without enabling a register.
        LATCH_BYTE(x"0E", '1');
        CHECK_DECODE(x"0E");
        RECEIVED_DATA <= x"A5";
        LIVE_ADDRESS_MATCH <= '0';
        WRITE_ACTIVE <= '1';
        CHECK_DECODE(x"0E");
        wait until rising_edge(SYS_CLK);
        WRITE_ACTIVE <= '0';
        RECEIVED_DATA <= x"5A";  -- Opposite idle prime.
        wait until rising_edge(SYS_CLK);
        CHECK_DECODE(x"A5");
        LATCH_BYTE(x"0F", '1');
        CHECK_DECODE(x"0F");

        -- A later live match cannot undo a captured miss or an explicit clear.
        WRITE_ACTIVE <= '1';
        LATCH_BYTE(x"F7", '0');
        LIVE_ADDRESS_MATCH <= '1';
        CHECK_DECODE(x"00");
        wait until rising_edge(SYS_CLK);
        CHECK_DECODE(x"00");
        LATCH_BYTE(x"07", '1');
        CHECK_DECODE(x"35", (7 => '1', others => '0'));
        wait until falling_edge(SYS_CLK);
        CLEAR_ADDRESS_MATCH <= '1';
        CHECK_DECODE(x"00");
        assert (SAVED_ADDRESS_MATCH = '0') report "Clear must invalidate the match immediately" severity failure;
        CLEAR_ADDRESS_MATCH <= '0';
        CHECK_DECODE(x"00");
        wait until rising_edge(SYS_CLK);
        CHECK_DECODE(x"00");

        -- Consecutive writes of the same shape each open a distinct R15 restart window.
        WRITE_ACTIVE <= '0';
        LATCH_BYTE(x"0D", '1');
        RECEIVED_DATA <= x"0D";
        CHECK_DECODE(x"0D");
        for write_index in 1 to 2 loop
            WRITE_ACTIVE <= '1';
            CHECK_DECODE(x"0D", (13 => '1', others => '0'));
            wait until rising_edge(SYS_CLK);
            CHECK_DECODE(x"0D", (13 => '1', others => '0'));
            WRITE_ACTIVE <= '0';
            CHECK_DECODE(x"0D");
            wait until rising_edge(SYS_CLK);
            CHECK_DECODE(x"0D");
        end loop;
        report "REGISTER_ACCESS_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
