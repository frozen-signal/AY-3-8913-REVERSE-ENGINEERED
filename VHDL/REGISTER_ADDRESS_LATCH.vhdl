--------------------------------------------------------------------------------
-- File: REGISTER_ADDRESS_LATCH.vhdl
-- Description: Latch the register number together with its upper-address match
--              (Fig. 25). Both survive chip deselection. Reset invalidates the
--              match, so a new valid address is required before the next READ
--              or WRITE.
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

entity REGISTER_ADDRESS_LATCH is
    port (
        SYS_CLK             : in  std_logic;
        LATCH_ADDRESS       : in  std_logic;
        CLEAR_ADDRESS_MATCH : in  std_logic;
        RECEIVED_ADDRESS    : in  std_logic_vector(3 downto 0);
        LIVE_ADDRESS_MATCH  : in  std_logic;
        REGISTER_NUMBER     : out std_logic_vector(3 downto 0);
        SAVED_ADDRESS_MATCH : out std_logic
    );
end entity REGISTER_ADDRESS_LATCH;

architecture RTL of REGISTER_ADDRESS_LATCH is
begin
    -- Figure 25. Each edge in the capture window updates the four address bits.
    process (SYS_CLK)
    begin
        if rising_edge(SYS_CLK) then
            if ((LATCH_ADDRESS = '1') and (CLEAR_ADDRESS_MATCH = '0')) then
                REGISTER_NUMBER <= RECEIVED_ADDRESS;
            end if;
        end if;
    end process;

    -- Reset invalidates the match independently of the held register number.
    process (SYS_CLK, CLEAR_ADDRESS_MATCH)
    begin
        if (CLEAR_ADDRESS_MATCH = '1') then
            SAVED_ADDRESS_MATCH <= '0';
        elsif rising_edge(SYS_CLK) then
            if (LATCH_ADDRESS = '1') then
                SAVED_ADDRESS_MATCH <= LIVE_ADDRESS_MATCH;
            end if;
        end if;
    end process;
end architecture RTL;
