--------------------------------------------------------------------------------
-- File: TONE_GENERATOR.vhdl
-- Description: Generate one square wave from a 12-bit period row (Figs. 15-16,
--              28-29). The row's match reaches the tone latch through a 20 ns
--              sense allowance rounded up to fabric clocks. This is a model
--              parameter for live writes.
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

entity TONE_GENERATOR is
    generic (
        SYS_CLK_HZ : positive := 150_000_000
    );
    port (
        SYS_CLK             : in  std_logic;
        SYS_RESET_N         : in  std_logic;
        SAMPLE_WINDOW       : in  std_logic;
        RECEIVED_DATA       : in  std_logic_vector(7 downto 0);
        FINE_WRITE_ENABLE   : in  std_logic;
        COARSE_WRITE_ENABLE : in  std_logic;
        PROGRAMMED_PERIOD   : out std_logic_vector(11 downto 0);  -- To REGISTER_ACCESS
        TONE_BIT            : out std_logic                       -- To the channel mixer
    );
end entity TONE_GENERATOR;

architecture RTL of TONE_GENERATOR is
    -- Model settling between P7 and the tone latch. The write sweep establishes
    -- the order of the events. The 20 ns allowance is a digital model choice.
    constant MATCH_SENSE_TIME : time := 20 ns;
    constant SENSE_STAGES     : positive := (1 + ((SYS_CLK_HZ - 1) / (1 sec / MATCH_SENSE_TIME)));
    signal PERIOD_MATCH, CLEAR_COUNT : std_logic;
    signal MATCH_SAMPLES : std_logic_vector(1 to SENSE_STAGES);
begin
    -- Figures 15 and 16 pair one 12-bit period row with one tone control per channel.
    U_PERIOD_COUNTER : entity work.PERIOD_COUNTER(RTL)
        generic map (
            WIDTH           => PROGRAMMED_PERIOD'length,
            TONE_SYS_CLK_HZ => SYS_CLK_HZ
        )
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            RECEIVED_DATA       => RECEIVED_DATA,
            FINE_WRITE_ENABLE   => FINE_WRITE_ENABLE,
            COARSE_WRITE_ENABLE => COARSE_WRITE_ENABLE,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            CLEAR_COUNT         => CLEAR_COUNT,
            PROGRAMMED_PERIOD   => PROGRAMMED_PERIOD,
            PERIOD_MATCH        => PERIOD_MATCH
        );

    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            -- Both the reset period and the reset count are zero.
            MATCH_SAMPLES <= (others => '1');
        elsif rising_edge(SYS_CLK) then
            MATCH_SAMPLES(1) <= PERIOD_MATCH;
            for stage in 2 to SENSE_STAGES loop
                MATCH_SAMPLES(stage) <= MATCH_SAMPLES(stage - 1);
            end loop;
        end if;
    end process;

    U_TONE_CONTROL : entity work.TONE_CONTROL(RTL)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            SAMPLE_WINDOW => SAMPLE_WINDOW,
            PERIOD_MATCH  => MATCH_SAMPLES(SENSE_STAGES),
            CLEAR_COUNT   => CLEAR_COUNT,
            TONE_BIT      => TONE_BIT
        );
end architecture RTL;
