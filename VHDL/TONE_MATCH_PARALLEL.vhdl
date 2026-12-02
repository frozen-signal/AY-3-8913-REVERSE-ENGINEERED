--------------------------------------------------------------------------------
-- File: TONE_MATCH_PARALLEL.vhdl
-- Description: Model the tone row's shared match line (Figs. 28-29). At the
--              first mismatch, the fitted hold time is 28 ns divided by the
--              number of unequal bits. Further mismatches can shorten a pending
--              hold. Equality rearms it. The 28 ns value approximates the
--              observed behavior. The on-die delay remains unknown.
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

entity TONE_MATCH_PARALLEL is
    generic (
        SYS_CLK_HZ : positive
    );
    port (
        SYS_CLK      : in  std_logic;
        SYS_RESET_N  : in  std_logic;
        UNEQUAL_BITS : in  std_logic_vector(11 downto 0);
        PERIOD_MATCH : out std_logic
    );
end entity TONE_MATCH_PARALLEL;

architecture RTL of TONE_MATCH_PARALLEL is
    constant SINGLE_BIT_FALL : time := 28 ns;
    constant CORE_PERIOD     : time := (1 sec / SYS_CLK_HZ);
    subtype HOLD_COUNT is natural range 0 to ((SINGLE_BIT_FALL - 1 fs) / CORE_PERIOD);
    type HOLD_TABLE is array (0 to UNEQUAL_BITS'length) of HOLD_COUNT;

    function sample_limits return HOLD_TABLE is
        variable limits : HOLD_TABLE;
    begin
        limits(0) := HOLD_COUNT'high;
        for count in 1 to UNEQUAL_BITS'length loop
            -- A sample exactly at the fall already sees the mismatch.
            limits(count) := (((SINGLE_BIT_FALL / count) - 1 fs) / CORE_PERIOD);
        end loop;
        return limits;
    end function;

    constant HOLD_SAMPLES : HOLD_TABLE := sample_limits;
    signal REMAINING_SAMPLES, NEXT_REMAINING_SAMPLES : HOLD_COUNT;
begin
    process (all)
        variable unequal_count : natural range 0 to UNEQUAL_BITS'length;
        variable samples_left  : HOLD_COUNT;
    begin
        unequal_count := 0;
        for bit_index in UNEQUAL_BITS'range loop
            if (UNEQUAL_BITS(bit_index) = '1') then
                unequal_count := (unequal_count + 1);
            end if;
        end loop;

        if (unequal_count = 0) then
            PERIOD_MATCH <= (not (or UNEQUAL_BITS));
            NEXT_REMAINING_SAMPLES <= HOLD_COUNT'high;
        else
            -- Another mismatch can bring the pending fall forward. Only
            -- equality can recharge the line or start a new hold interval.
            samples_left := HOLD_SAMPLES(unequal_count);
            if (REMAINING_SAMPLES < samples_left) then
                samples_left := REMAINING_SAMPLES;
            end if;
            if (samples_left > 0) then
                PERIOD_MATCH <= '1';
                NEXT_REMAINING_SAMPLES <= (samples_left - 1);
            else
                PERIOD_MATCH <= '0';
                NEXT_REMAINING_SAMPLES <= 0;
            end if;
        end if;
    end process;

    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            REMAINING_SAMPLES <= HOLD_COUNT'high;
        elsif rising_edge(SYS_CLK) then
            REMAINING_SAMPLES <= NEXT_REMAINING_SAMPLES;
        end if;
    end process;
end architecture RTL;
