--------------------------------------------------------------------------------
-- File: AY_TEST_HOST.vhdl
-- Description: Timed host for AY register transactions and channel-output
--              checks.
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

entity AY_TEST_HOST is
    generic (
        PROGRAM_ID : positive range 3 to 52 := 52
    );
    port (
        STIMULUS_CLK        : in    std_logic;

        DA                  : inout std_logic_vector(7 downto 0);
        BDIR                : out   std_logic;
        BC1                 : out   std_logic;
        AY_RESET_N          : out   std_logic;
        AY_CS_N             : out   std_logic;
        TRANSFER_DIRECTION  : out   std_logic;
        TRANSFER_ENABLE_N   : out   std_logic;
        AY_CLOCK            : out   std_logic;
        TRIGGER             : out   std_logic
    );
end entity AY_TEST_HOST;

architecture TESTBENCH of AY_TEST_HOST is
    signal STARTUP_RELEASE : std_logic_vector(1 downto 0) := "00";
    signal HOST_DRIVE : std_logic;
    signal DATA_OUT : std_logic_vector(7 downto 0);
    signal COMMAND : std_logic_vector(1 downto 0);
begin
    process (STIMULUS_CLK)
    begin
        if rising_edge(STIMULUS_CLK) then
            STARTUP_RELEASE <= (STARTUP_RELEASE(0) & '1');
        end if;
    end process;

    BDIR    <= COMMAND(1);
    BC1     <= COMMAND(0);
    DA      <= DATA_OUT when (HOST_DRIVE = '1') else (others => 'Z');

    U_SEQUENCER : entity work.AY_BENCH_SEQUENCER(TESTBENCH)
        generic map (PROGRAM_ID => PROGRAM_ID)
        port map (
            CLK => STIMULUS_CLK, RESET_N => STARTUP_RELEASE(1), DATA_IN => DA, DATA_OUT => DATA_OUT,
            HOST_DRIVE => HOST_DRIVE, AY_CLOCK => AY_CLOCK, AY_RESET_N => AY_RESET_N, AY_CS_N => AY_CS_N,
            COMMAND => COMMAND, TRANSFER_DIRECTION => TRANSFER_DIRECTION, TRANSFER_ENABLE_N => TRANSFER_ENABLE_N, TRIGGER => TRIGGER
        );
end architecture TESTBENCH;
