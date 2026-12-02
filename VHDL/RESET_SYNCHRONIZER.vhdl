--------------------------------------------------------------------------------
-- File: RESET_SYNCHRONIZER.vhdl
-- Description: Assert the shared reset asynchronously. After RESET_N goes high,
--              the second rising SYS_CLK edge releases SYS_RESET_N. A
--              downstream register can first accept a write on the third edge.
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

entity RESET_SYNCHRONIZER is
    port (
        SYS_CLK     : in  std_logic;
        RESET_N     : in  std_logic;
        SYS_RESET_N : out std_logic
    );
end entity RESET_SYNCHRONIZER;

architecture RTL of RESET_SYNCHRONIZER is
    signal RESET_META_N : std_logic;
begin
    process (SYS_CLK, RESET_N)
    begin
        if (RESET_N = '0') then
            RESET_META_N <= '0';
            SYS_RESET_N <= '0';
        elsif rising_edge(SYS_CLK) then
            RESET_META_N <= '1';
            SYS_RESET_N <= RESET_META_N;
        end if;
    end process;
end architecture RTL;
