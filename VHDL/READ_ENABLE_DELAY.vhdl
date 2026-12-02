--------------------------------------------------------------------------------
-- File: READ_ENABLE_DELAY.vhdl
-- Description: Arm the DA drivers on SYS_CLK after a qualified READ (Figs.
--              23-24). Ending the raw read, deselecting the chip or asserting
--              reset disarms both stages immediately. This models driver
--              ordering. The on-die delay is unknown.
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

entity READ_ENABLE_DELAY is
    port (
        SYS_CLK          : in  std_logic;
        RAW_READ_REQUEST : in  std_logic;  -- Raw pins request a selected read with reset released.
        READ_ACTIVE      : in  std_logic;  -- Decoder has qualified the command and saved match.
        DA_OE            : out std_logic
    );
end entity READ_ENABLE_DELAY;

architecture RTL of READ_ENABLE_DELAY is
    signal PAD_PERMIT_META, READ_DRIVER_ARMED : std_logic;
begin
    -- Clear both stages on a raw read exit. Re-entry must pass through SYS_CLK.
    process (SYS_CLK, RAW_READ_REQUEST)
    begin
        if (RAW_READ_REQUEST = '0') then
            PAD_PERMIT_META <= '0';
            READ_DRIVER_ARMED <= '0';
        elsif rising_edge(SYS_CLK) then
            PAD_PERMIT_META <= '1';
            READ_DRIVER_ARMED <= (PAD_PERMIT_META and READ_ACTIVE);
        end if;
    end process;

    DA_OE <= (READ_DRIVER_ARMED and READ_ACTIVE);
end architecture RTL;
