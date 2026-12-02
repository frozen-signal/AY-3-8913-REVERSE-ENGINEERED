--------------------------------------------------------------------------------
-- File: BUS_CONTROL_DECODER.vhdl
-- Description: Qualify BDIR and BC1 after both pins have settled (Circuit
--              Reference, Fig. 24). A sampled command change closes the
--              previous window. A new address can latch even if the previous
--              address missed. READ and WRITE require a saved match.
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

entity BUS_CONTROL_DECODER is
    generic (
        SYS_CLK_HZ : positive := 150_000_000
    );
    port (
        SYS_CLK             : in  std_logic;
        SYS_RESET_N         : in  std_logic;
        -- BUS_INTERFACE samples the command pins and qualifies SELECTED with reset.
        SELECTED            : in  std_logic;
        BDIR                : in  std_logic;
        BC1                 : in  std_logic;
        SAVED_ADDRESS_MATCH : in  std_logic;
        LATCH_ADDRESS       : out std_logic;
        READ_ACTIVE         : out std_logic;
        WRITE_ACTIVE        : out std_logic
    );
end entity BUS_CONTROL_DECODER;

architecture RTL of BUS_CONTROL_DECODER is
    subtype BUS_COMMAND is std_logic_vector(1 downto 0);
    constant CMD_INACTIVE : BUS_COMMAND := "00";
    constant CMD_READ     : BUS_COMMAND := "01";
    constant CMD_WRITE    : BUS_COMMAND := "10";
    constant CMD_LATCH    : BUS_COMMAND := "11";

    -- Figure 24 gives BDIR and BC1 up to 50 ns to settle, including skew.
    -- N samples span N - 1 periods. Allow one extra period for sampling uncertainty.
    constant MAX_CONTROL_TRANSITION : time := 50 ns;
    constant REQUIRED_SAMPLES : positive := ((SYS_CLK_HZ / (1 sec / MAX_CONTROL_TRANSITION)) + 3);

    signal SAMPLED_COMMAND, PREVIOUS_COMMAND, QUALIFIED_COMMAND : BUS_COMMAND;
    signal STABLE_SAMPLES : natural range 0 to REQUIRED_SAMPLES;
begin
    SAMPLED_COMMAND <= (BDIR & BC1) when (SELECTED = '1') else CMD_INACTIVE;

    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            PREVIOUS_COMMAND <= CMD_INACTIVE;
            STABLE_SAMPLES <= 0;
        elsif rising_edge(SYS_CLK) then
            PREVIOUS_COMMAND <= SAMPLED_COMMAND;
            if (SAMPLED_COMMAND /= PREVIOUS_COMMAND) then
                STABLE_SAMPLES <= 1;
            elsif (STABLE_SAMPLES < REQUIRED_SAMPLES) then
                STABLE_SAMPLES <= (STABLE_SAMPLES + 1);
            end if;
        end if;
    end process;

    -- Decode the command that earned the count. A new pin code closes that
    -- window immediately and must qualify before it can open another one.
    QUALIFIED_COMMAND <= PREVIOUS_COMMAND when ((SAMPLED_COMMAND = PREVIOUS_COMMAND)
                                                and (STABLE_SAMPLES = REQUIRED_SAMPLES))
                         else CMD_INACTIVE;
    LATCH_ADDRESS <= '1' when (QUALIFIED_COMMAND = CMD_LATCH) else '0';
    READ_ACTIVE <= '1' when ((QUALIFIED_COMMAND = CMD_READ) and (SAVED_ADDRESS_MATCH = '1')) else '0';
    WRITE_ACTIVE <= '1' when ((QUALIFIED_COMMAND = CMD_WRITE) and (SAVED_ADDRESS_MATCH = '1')) else '0';
end architecture RTL;
