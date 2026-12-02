--------------------------------------------------------------------------------
-- File: REGISTER_FIELD.vhdl
-- Description: Store the implemented low bits of a register field (Figs.
--              25-28). On every enabled rising edge the field samples DA again,
--              so the last sample in a held WRITE determines the stored value.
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

entity REGISTER_FIELD is
    generic (
        WIDTH : positive range 1 to 8 := 8
    );
    port (
        SYS_CLK       : in  std_logic;
        SYS_RESET_N   : in  std_logic;
        WRITE_ENABLE  : in  std_logic;
        RECEIVED_DATA : in  std_logic_vector(7 downto 0);
        STORED_VALUE  : out std_logic_vector((WIDTH - 1) downto 0)
    );
end entity REGISTER_FIELD;

architecture RTL of REGISTER_FIELD is
begin
    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            STORED_VALUE <= (others => '0');
        elsif rising_edge(SYS_CLK) then
            if (WRITE_ENABLE = '1') then
                STORED_VALUE <= RECEIVED_DATA(STORED_VALUE'range);
            end if;
        end if;
    end process;
end architecture RTL;
