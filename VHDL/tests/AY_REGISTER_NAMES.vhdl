--------------------------------------------------------------------------------
-- File: AY_REGISTER_NAMES.vhdl
-- Description: Format test messages using GI's octal register names. An address
--              with a nonzero upper nibble does not select a register on the
--              AY-3-8913.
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

package AY_REGISTER_NAMES is
    function REGISTER_NAME (constant ADDRESS : in natural) return string;
    function REGISTER_NAME (constant ADDRESS : in std_logic_vector) return string;
end package;

package body AY_REGISTER_NAMES is
    function REGISTER_NAME (constant ADDRESS : in natural) return string is
    begin
        if (ADDRESS > 15) then
            return "address $" & to_hstring(to_unsigned(ADDRESS, 8));
        elsif (ADDRESS < 8) then
            return "R" & natural'image(ADDRESS);
        end if;
        return "R" & to_ostring(to_unsigned(ADDRESS, 4));
    end function;

    function REGISTER_NAME (constant ADDRESS : in std_logic_vector) return string is
    begin
        if (is_x(ADDRESS)) then
            return "address $" & to_hstring(ADDRESS);
        end if;
        return REGISTER_NAME(to_integer(unsigned(ADDRESS)));
    end function;
end package body;
