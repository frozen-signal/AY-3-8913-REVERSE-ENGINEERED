--------------------------------------------------------------------------------
-- File: CHANNEL_MIXER.vhdl
-- Description: Gate one channel with its tone bit and the shared noise bit
--              (Fig. 4). Bypassing both sources in R7 leaves the channel open
--              at its selected level. The generators keep running while
--              bypassed.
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

entity CHANNEL_MIXER is
    port (
        TONE_BIT      : in  std_logic;
        NOISE_BIT     : in  std_logic;
        TONE_DISABLE  : in  std_logic;
        NOISE_DISABLE : in  std_logic;
        MUTE          : out std_logic
    );
end entity CHANNEL_MIXER;

architecture RTL of CHANNEL_MIXER is
begin
    -- Figure 4. A low generator bit mutes the channel unless R7 bypasses it.
    MUTE <= (not ((TONE_BIT or TONE_DISABLE) and (NOISE_BIT or NOISE_DISABLE)));
end architecture RTL;
