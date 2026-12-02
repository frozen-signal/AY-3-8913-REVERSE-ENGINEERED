--------------------------------------------------------------------------------
-- File: PERIOD_COUNTER_TB.vhdl
-- Description: Check fine and coarse writes, count transfers, wraparound and
--              equality for tone and envelope period counters.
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

entity PERIOD_COUNTER_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity PERIOD_COUNTER_TB;

architecture TESTBENCH of PERIOD_COUNTER_TB is
    constant SYS_CLK_PERIOD : time := (1 sec / SYS_CLK_HZ);
    constant COUNTER_WIDTHS : integer_vector := (12, 16);
    subtype BUS_BYTE is std_logic_vector(7 downto 0);
    subtype PERIOD_WORD is std_logic_vector(15 downto 0);
    signal SYS_CLK : std_logic := '0';
    signal DONE    : std_logic_vector(COUNTER_WIDTHS'range) := (others => '0');
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    ROWS : for row_index in COUNTER_WIDTHS'range generate
        constant WIDTH     : positive := COUNTER_WIDTHS(row_index);
        constant MAX_COUNT : positive := ((2 ** WIDTH) - 1);
        signal RESET_N             : std_logic := '0';
        signal SYS_RESET_N         : std_logic;
        signal RECEIVED_DATA       : BUS_BYTE := x"5A";
        signal FINE_WRITE_ENABLE   : std_logic := '1';
        signal COARSE_WRITE_ENABLE : std_logic := '0';
        signal SAMPLE_WINDOW       : std_logic := '0';
        signal CLEAR_COUNT         : std_logic := '0';
        signal PROGRAMMED_PERIOD   : std_logic_vector((WIDTH - 1) downto 0);
        signal PERIOD_MATCH        : std_logic;
    begin
        U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
            port map (
                SYS_CLK     => SYS_CLK,
                RESET_N     => RESET_N,
                SYS_RESET_N => SYS_RESET_N
            );

        U_PERIOD_COUNTER : entity work.PERIOD_COUNTER(RTL)
            generic map (WIDTH => WIDTH)
            port map (
                SYS_CLK             => SYS_CLK,
                SYS_RESET_N         => SYS_RESET_N,
                RECEIVED_DATA       => RECEIVED_DATA,
                FINE_WRITE_ENABLE   => FINE_WRITE_ENABLE,
                COARSE_WRITE_ENABLE => COARSE_WRITE_ENABLE,
                SAMPLE_WINDOW       => SAMPLE_WINDOW,
                CLEAR_COUNT         => CLEAR_COUNT,
                PROGRAMMED_PERIOD   => PROGRAMMED_PERIOD,
                PERIOD_MATCH        => PERIOD_MATCH
            );

        STIMULUS : process
            procedure CHECK_OUTPUTS (constant PERIOD_VALUE : in PERIOD_WORD; constant COUNT_VALUE : in natural) is
                constant EXPECTED_PERIOD : std_logic_vector(PROGRAMMED_PERIOD'range) :=
                    PERIOD_VALUE(PROGRAMMED_PERIOD'range);
                variable expected_match : std_logic;
            begin
                expected_match := '1' when (COUNT_VALUE = to_integer(unsigned(EXPECTED_PERIOD))) else '0';
                assert (PROGRAMMED_PERIOD = EXPECTED_PERIOD)
                    report "WIDTH=" & integer'image(WIDTH) & " expected period $" & to_hstring(EXPECTED_PERIOD)
                        & ", got $" & to_hstring(PROGRAMMED_PERIOD) severity failure;
                assert (PERIOD_MATCH = expected_match)
                    report "WIDTH=" & integer'image(WIDTH) & " count=" & integer'image(COUNT_VALUE)
                        & " period=$" & to_hstring(EXPECTED_PERIOD) & " expected PERIOD_MATCH "
                        & std_logic'image(expected_match) & ", got " & std_logic'image(PERIOD_MATCH) severity failure;
            end procedure;

            procedure NEXT_EDGE (constant PERIOD_VALUE : in PERIOD_WORD; constant COUNT_VALUE : in natural) is
            begin
                wait until rising_edge(SYS_CLK);
                wait for 1 ps;
                CHECK_OUTPUTS(PERIOD_VALUE, COUNT_VALUE);
            end procedure;

            procedure WRITE_BYTE (
                signal   ENABLE       : out std_logic;
                constant DATA_BYTE    : in  BUS_BYTE;
                constant PERIOD_VALUE : in  PERIOD_WORD;
                constant COUNT_VALUE  : in  natural
            ) is
            begin
                ENABLE <= '1';
                RECEIVED_DATA <= DATA_BYTE;
                NEXT_EDGE(PERIOD_VALUE, COUNT_VALUE);
                ENABLE <= '0';
            end procedure;

            variable previous_word : PERIOD_WORD := x"0000";
            variable next_word     : PERIOD_WORD;
        begin
            -- A pending write is accepted on the third rising edge after reset release.
            wait for 1 ps;
            CHECK_OUTPUTS(x"0000", 0);
            NEXT_EDGE(x"0000", 0);
            RESET_N <= '1';
            NEXT_EDGE(x"0000", 0);
            NEXT_EDGE(x"0000", 0);
            NEXT_EDGE(x"005A", 0);
            FINE_WRITE_ENABLE <= '0';

            WRITE_BYTE(COARSE_WRITE_ENABLE, x"A3", x"A35A", 0);
            WRITE_BYTE(FINE_WRITE_ENABLE, x"C6", x"A3C6", 0);
            RECEIVED_DATA <= x"FF";
            NEXT_EDGE(x"A3C6", 0);
            WRITE_BYTE(COARSE_WRITE_ENABLE, x"00", x"00C6", 0);
            WRITE_BYTE(FINE_WRITE_ENABLE, x"00", x"0000", 0);

            -- A window between rising edges is missed. A sampled window transfers once on close.
            SAMPLE_WINDOW <= '1';
            wait until falling_edge(SYS_CLK);
            SAMPLE_WINDOW <= '0';
            NEXT_EDGE(x"0000", 0);
            SAMPLE_WINDOW <= '1';
            NEXT_EDGE(x"0000", 0);
            NEXT_EDGE(x"0000", 0);
            SAMPLE_WINDOW <= '0';
            wait until falling_edge(SYS_CLK);
            CHECK_OUTPUTS(x"0000", 0);
            NEXT_EDGE(x"0000", 1);
            NEXT_EDGE(x"0000", 1);

            -- At count one, a fine write creates equality. A clocked reader sees the old
            -- match on the coarse-write edge. Only the 16-bit row stores DA[7:4] here.
            WRITE_BYTE(FINE_WRITE_ENABLE, x"01", x"0001", 1);
            COARSE_WRITE_ENABLE <= '1';
            RECEIVED_DATA <= x"F0";
            wait until rising_edge(SYS_CLK);
            CHECK_OUTPUTS(x"0001", 1);
            wait for 1 ps;
            CHECK_OUTPUTS(x"F001", 1);
            RECEIVED_DATA <= x"F3";
            NEXT_EDGE(x"F301", 1);
            RECEIVED_DATA <= x"00";
            NEXT_EDGE(x"0001", 1);
            COARSE_WRITE_ENABLE <= '0';

            -- Lower the period below the count. The next close still advances from one to two.
            WRITE_BYTE(FINE_WRITE_ENABLE, x"00", x"0000", 1);
            SAMPLE_WINDOW <= '1';
            NEXT_EDGE(x"0000", 1);
            SAMPLE_WINDOW <= '0';
            NEXT_EDGE(x"0000", 2);
            WRITE_BYTE(FINE_WRITE_ENABLE, x"02", x"0002", 2);

            -- Clear during a held high window preserves the period. Keep clear asserted
            -- at close and write zero there so equality proves that clear beat the increment.
            SAMPLE_WINDOW <= '1';
            NEXT_EDGE(x"0002", 2);
            CLEAR_COUNT <= '1';
            wait until falling_edge(SYS_CLK);
            CHECK_OUTPUTS(x"0002", 2);
            NEXT_EDGE(x"0002", 0);
            SAMPLE_WINDOW <= '0';
            WRITE_BYTE(FINE_WRITE_ENABLE, x"00", x"0000", 0);
            CLEAR_COUNT <= '0';
            NEXT_EDGE(x"0000", 0);

            -- A write and an enabled transfer can also take effect on the same edge.
            SAMPLE_WINDOW <= '1';
            NEXT_EDGE(x"0000", 0);
            SAMPLE_WINDOW <= '0';
            WRITE_BYTE(FINE_WRITE_ENABLE, x"01", x"0001", 1);
            WRITE_BYTE(COARSE_WRITE_ENABLE, x"FF", x"FF01", 1);
            WRITE_BYTE(FINE_WRITE_ENABLE, x"FF", x"FFFF", 1);

            -- Reset a nonzero count and both full fields between clocks. Keep the window
            -- high through release so that only its eventual close can advance the count.
            SAMPLE_WINDOW <= '1';
            NEXT_EDGE(x"FFFF", 1);
            wait for (SYS_CLK_PERIOD / 4);
            RESET_N <= '0';
            wait for 1 ps;
            CHECK_OUTPUTS(x"0000", 0);
            NEXT_EDGE(x"0000", 0);
            RESET_N <= '1';
            NEXT_EDGE(x"0000", 0);
            NEXT_EDGE(x"0000", 0);
            NEXT_EDGE(x"0000", 0);

            -- Program each next target while the count is held. Its match must rise
            -- on the close, with both write enables low. Allow --stop-time=1ms for 16 bits.
            for count_value in 1 to MAX_COUNT loop
                next_word := std_logic_vector(to_unsigned(count_value, next_word'length));
                SAMPLE_WINDOW <= '1';
                WRITE_BYTE(FINE_WRITE_ENABLE, next_word(7 downto 0),
                           (previous_word(15 downto 8) & next_word(7 downto 0)), (count_value - 1));
                if (next_word(15 downto 8) /= previous_word(15 downto 8)) then
                    WRITE_BYTE(COARSE_WRITE_ENABLE, next_word(15 downto 8), next_word, (count_value - 1));
                end if;
                SAMPLE_WINDOW <= '0';
                NEXT_EDGE(next_word, count_value);
                previous_word := next_word;
            end loop;

            SAMPLE_WINDOW <= '1';
            NEXT_EDGE(previous_word, MAX_COUNT);
            SAMPLE_WINDOW <= '0';
            NEXT_EDGE(previous_word, 0);
            WRITE_BYTE(FINE_WRITE_ENABLE, x"00", (previous_word(15 downto 8) & x"00"), 0);
            WRITE_BYTE(COARSE_WRITE_ENABLE, x"00", x"0000", 0);

            DONE(row_index) <= '1';
            wait;
        end process;
    end generate ROWS;

    COMPLETE : process
    begin
        wait until (DONE = "11");
        report "PERIOD_COUNTER_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
