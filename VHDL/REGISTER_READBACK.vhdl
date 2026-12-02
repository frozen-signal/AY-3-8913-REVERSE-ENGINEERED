--------------------------------------------------------------------------------
-- File: REGISTER_READBACK.vhdl
-- Description: Return the programmed register fields on DA (Figs. 13, 25-27).
--              Period reads expose the programmed bytes independently of the
--              running counters. R16/R17 use the last accepted bus byte
--              supplied by REGISTER_ACCESS.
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

entity REGISTER_READBACK is
    port (
        DECODE_ENABLED     : in  std_logic;
        REGISTER_NUMBER    : in  std_logic_vector(3 downto 0);
        ABSENT_READ_BYTE   : in  std_logic_vector(7 downto 0);
        TONE_PERIOD_A      : in  std_logic_vector(11 downto 0);
        TONE_PERIOD_B      : in  std_logic_vector(11 downto 0);
        TONE_PERIOD_C      : in  std_logic_vector(11 downto 0);
        NOISE_PERIOD       : in  std_logic_vector(4 downto 0);
        MIXER_DISABLE      : in  std_logic_vector(5 downto 0);
        AMPLITUDE_A        : in  std_logic_vector(4 downto 0);
        AMPLITUDE_B        : in  std_logic_vector(4 downto 0);
        AMPLITUDE_C        : in  std_logic_vector(4 downto 0);
        ENVELOPE_PERIOD    : in  std_logic_vector(15 downto 0);
        ENVELOPE_SHAPE     : in  std_logic_vector(3 downto 0);
        REGISTER_READ_DATA : out std_logic_vector(7 downto 0)
    );
end entity REGISTER_READBACK;

architecture RTL of REGISTER_READBACK is
    signal SELECTED_BYTE : std_logic_vector(7 downto 0);
begin
    -- Figures 13 and 25. The ordinary read path zero-fills unused upper bits.
    with REGISTER_NUMBER select
        SELECTED_BYTE <= TONE_PERIOD_A(7 downto 0)          when x"0",
                         (x"0" & TONE_PERIOD_A(11 downto 8)) when x"1",
                         TONE_PERIOD_B(7 downto 0)          when x"2",
                         (x"0" & TONE_PERIOD_B(11 downto 8)) when x"3",
                         TONE_PERIOD_C(7 downto 0)          when x"4",
                         (x"0" & TONE_PERIOD_C(11 downto 8)) when x"5",
                         ("000" & NOISE_PERIOD)             when x"6",
                         ("00" & MIXER_DISABLE)             when x"7",
                         ("000" & AMPLITUDE_A)              when x"8",
                         ("000" & AMPLITUDE_B)              when x"9",
                         ("000" & AMPLITUDE_C)              when x"A",
                         ENVELOPE_PERIOD(7 downto 0)        when x"B",
                         ENVELOPE_PERIOD(15 downto 8)       when x"C",
                         (x"0" & ENVELOPE_SHAPE)            when x"D",
                         ABSENT_READ_BYTE                   when x"E" | x"F",
                         (others => '-')                    when others;

    REGISTER_READ_DATA <= SELECTED_BYTE when (DECODE_ENABLED = '1') else x"00";
end architecture RTL;
