--------------------------------------------------------------------------------
-- File: TONE_MATCH_PARALLEL_TB.vhdl
-- Description: Compare the clocked tone match line with a timed reference as
--              the number of unequal bits changes.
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
use std.env.all;

entity TONE_MATCH_PARALLEL_TB is
    generic (
        SYS_CLK_HZ : positive := 150_000_000
    );
end entity TONE_MATCH_PARALLEL_TB;

architecture TESTBENCH of TONE_MATCH_PARALLEL_TB is
    constant CORE_PERIOD : time := (1 sec / SYS_CLK_HZ);
    -- Keep mismatches driven past the longest 28 ns hold at faster clocks.
    constant HOLD_SAMPLES : positive := maximum(6, ((28 ns / CORE_PERIOD) + 2));
    signal SYS_CLK       : std_logic := '0';
    signal SYS_RESET_N   : std_logic := '0';
    signal UNEQUAL_BITS  : std_logic_vector(11 downto 0) := x"000";
    signal PERIOD_MATCH, TIMED_MATCH : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (CORE_PERIOD / 2);
    U_MATCH : entity work.TONE_MATCH_PARALLEL(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (SYS_CLK => SYS_CLK, SYS_RESET_N => SYS_RESET_N,
                  UNEQUAL_BITS => UNEQUAL_BITS, PERIOD_MATCH => PERIOD_MATCH);

    -- Independent time-domain reference from the research period counter.
    process (UNEQUAL_BITS)
        variable mismatches : natural range 0 to UNEQUAL_BITS'length;
    begin
        mismatches := 0;
        for bit_index in UNEQUAL_BITS'range loop
            if (UNEQUAL_BITS(bit_index) = '1') then
                mismatches := (mismatches + 1);
            end if;
        end loop;
        if (mismatches = 0) then
            TIMED_MATCH <= '1';
        else
            TIMED_MATCH <= '0' after (28 ns / mismatches);
        end if;
    end process;

    process
        variable samples : natural := 0;
        procedure sample_and_drive(constant mask : in natural) is
        begin
            wait until rising_edge(SYS_CLK);
            assert (PERIOD_MATCH = TIMED_MATCH)
                report "Mismatch at sample " & integer'image(samples) & " on " & to_hstring(UNEQUAL_BITS)
                severity failure;
            samples := (samples + 1);
            UNEQUAL_BITS <= std_logic_vector(to_unsigned(mask, UNEQUAL_BITS'length));
        end procedure;
    begin
        sample_and_drive(0);
        SYS_RESET_N <= '1';
        for mask in 0 to ((2 ** UNEQUAL_BITS'length) - 1) loop
            sample_and_drive(0);
            for age in 1 to HOLD_SAMPLES loop
                sample_and_drive(mask);
            end loop;
        end loop;
        -- Change the number of conducting lanes while a fall may be pending.
        for first_count in 0 to UNEQUAL_BITS'length loop
            for second_count in 0 to UNEQUAL_BITS'length loop
                for age in 1 to 5 loop
                    sample_and_drive(0);
                    for step in 1 to age loop
                        sample_and_drive((2 ** first_count) - 1);
                    end loop;
                    for step in 1 to HOLD_SAMPLES loop
                        sample_and_drive((2 ** second_count) - 1);
                    end loop;
                end loop;
            end loop;
        end loop;
        sample_and_drive(0);
        report "PASS clocked and timed match agreed on " & integer'image(samples) & " core samples";
        finish;
        wait;
    end process;
end architecture TESTBENCH;
