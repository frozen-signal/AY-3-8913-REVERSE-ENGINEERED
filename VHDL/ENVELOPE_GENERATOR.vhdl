--------------------------------------------------------------------------------
-- File: ENVELOPE_GENERATOR.vhdl
-- Description: Generate the shared envelope from R13/R14 and the R15 shape
--              (Figs. 19, 34). The ordinary period match uses SAMPLE_WINDOW
--              delayed by two SYS_CLK edges, an approximation of the R13 write
--              timing. Count and level transfer use the undelayed local window,
--              and an R15 restart acts directly.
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

entity ENVELOPE_GENERATOR is
    port (
        SYS_CLK             : in  std_logic;
        SYS_RESET_N         : in  std_logic;
        SAMPLE_WINDOW       : in  std_logic;
        RECEIVED_DATA       : in  std_logic_vector(7 downto 0);
        FINE_WRITE_ENABLE   : in  std_logic;                      -- R13
        COARSE_WRITE_ENABLE : in  std_logic;                      -- R14
        ENVELOPE_SHAPE      : in  std_logic_vector(3 downto 0);   -- R15
        ENVELOPE_RESTART    : in  std_logic;                      -- Full R15 write window
        PROGRAMMED_PERIOD   : out std_logic_vector(15 downto 0);  -- To REGISTER_ACCESS
        ENVELOPE_LEVEL      : out std_logic_vector(3 downto 0)    -- Shared by all three channels
    );
end entity ENVELOPE_GENERATOR;

architecture RTL of ENVELOPE_GENERATOR is
    signal ENVELOPE_WINDOW, PERIOD_MATCH, CLEAR_COUNT : std_logic;
    signal SAMPLE_WINDOW_HISTORY : std_logic_vector(1 to 2);
begin
    -- Figure 34. Either the generator sample or an R15 write opens the local window.
    ENVELOPE_WINDOW <= (SAMPLE_WINDOW or ENVELOPE_RESTART);

    U_PERIOD_COUNTER : entity work.PERIOD_COUNTER(RTL)
        generic map (WIDTH => PROGRAMMED_PERIOD'length)
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            RECEIVED_DATA       => RECEIVED_DATA,
            FINE_WRITE_ENABLE   => FINE_WRITE_ENABLE,
            COARSE_WRITE_ENABLE => COARSE_WRITE_ENABLE,
            SAMPLE_WINDOW       => ENVELOPE_WINDOW,
            CLEAR_COUNT         => CLEAR_COUNT,
            PROGRAMMED_PERIOD   => PROGRAMMED_PERIOD,
            PERIOD_MATCH        => PERIOD_MATCH
        );

    -- Approximate the ordinary match sampling delay. The divider window starts open on reset.
    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            SAMPLE_WINDOW_HISTORY <= (others => '1');
        elsif rising_edge(SYS_CLK) then
            SAMPLE_WINDOW_HISTORY(1) <= SAMPLE_WINDOW;
            SAMPLE_WINDOW_HISTORY(2) <= SAMPLE_WINDOW_HISTORY(1);
        end if;
    end process;

    U_ENVELOPE_CONTROL : entity work.ENVELOPE_CONTROL(RTL)
        port map (
            SYS_CLK          => SYS_CLK,
            SYS_RESET_N      => SYS_RESET_N,
            ENVELOPE_WINDOW  => ENVELOPE_WINDOW,
            PERIOD_MATCH     => (PERIOD_MATCH and SAMPLE_WINDOW_HISTORY(2)),
            ENVELOPE_SHAPE   => ENVELOPE_SHAPE,
            ENVELOPE_RESTART => ENVELOPE_RESTART,
            CLEAR_COUNT      => CLEAR_COUNT,
            ENVELOPE_LEVEL   => ENVELOPE_LEVEL
        );
end architecture RTL;
