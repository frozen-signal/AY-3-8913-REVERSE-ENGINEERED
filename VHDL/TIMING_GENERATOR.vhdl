--------------------------------------------------------------------------------
-- File: TIMING_GENERATOR.vhdl
-- Description: Derive the divide-by-eight sample window from the AY CLOCK pin
--              (Figs. 21-22). The clock sampler keeps tracking the pin during
--              reset. The divider starts with the window open and the noise
--              counter held clear.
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

entity TIMING_GENERATOR is
    port (
        SYS_CLK             : in  std_logic;  -- FPGA system clock
        CLOCK               : in  std_logic;  -- AY package clock, pin 20
        SYS_RESET_N         : in  std_logic;
        SAMPLE_WINDOW       : out std_logic;
        NOISE_CLEAR_RELEASE : out std_logic
    );
end entity TIMING_GENERATOR;

architecture RTL of TIMING_GENERATOR is
    signal CLOCK_META, CLOCK_SYNC, CLOCK_PREVIOUS : std_logic;
    signal CHIP_CLOCK_RISE, CHIP_CLOCK_FALL      : std_logic;

    -- Figure 22 maps bits 1 and 0 of the ring to U45 and U50, and the third stage to U61.
    signal RING_STATE    : std_logic_vector(1 downto 0);
    signal THIRD_STAGE   : std_logic;
    signal WINDOW_ACTIVE : std_logic;
begin
    -- Track the AY clock during reset as well, so the edge history follows the pin.
    process (SYS_CLK)
    begin
        if rising_edge(SYS_CLK) then
            CLOCK_META <= CLOCK;
            CLOCK_SYNC <= CLOCK_META;
            CLOCK_PREVIOUS <= CLOCK_SYNC;
        end if;
    end process;

    CHIP_CLOCK_RISE <= (CLOCK_SYNC and (not CLOCK_PREVIOUS));
    CHIP_CLOCK_FALL <= ((not CLOCK_SYNC) and CLOCK_PREVIOUS);

    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            RING_STATE <= "11";
            THIRD_STAGE <= '1';
            WINDOW_ACTIVE <= '1';
        elsif rising_edge(SYS_CLK) then
            if (CHIP_CLOCK_FALL = '1') then
                -- Transfer the ring through 11, 10, 00, 01, and back to 11.
                RING_STATE <= (RING_STATE(0) & (not RING_STATE(1)));
            end if;

            if (CHIP_CLOCK_RISE = '1') then
                -- U61 holds its sampled value from 11 until the inverse writeback at 00.
                if (RING_STATE = "00") then
                    THIRD_STAGE <= (not THIRD_STAGE);
                end if;
                WINDOW_ACTIVE <= (THIRD_STAGE and (RING_STATE(1) and RING_STATE(0)));
            end if;
        end if;
    end process;

    SAMPLE_WINDOW <= WINDOW_ACTIVE;
    NOISE_CLEAR_RELEASE <= (not WINDOW_ACTIVE);
end architecture RTL;
