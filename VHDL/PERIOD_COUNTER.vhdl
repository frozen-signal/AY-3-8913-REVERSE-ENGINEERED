--------------------------------------------------------------------------------
-- File: PERIOD_COUNTER.vhdl
-- Description: Keep a programmed period and its running count (Figs. 25, 28).
--              Fine and coarse writes update independently. Writing below the
--              current count can defer the next match until wraparound. Tone
--              rows model match-line settling. The envelope row compares the
--              live values.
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

entity PERIOD_COUNTER is
    generic (
        WIDTH           : positive range 9 to 16 := 12;  -- 12 for a tone row, 16 for the envelope
        TONE_SYS_CLK_HZ : natural := 0                  -- Zero selects live equality for the envelope
    );
    port (
        SYS_CLK             : in  std_logic;
        SYS_RESET_N         : in  std_logic;
        RECEIVED_DATA       : in  std_logic_vector(7 downto 0);
        FINE_WRITE_ENABLE   : in  std_logic;
        COARSE_WRITE_ENABLE : in  std_logic;
        SAMPLE_WINDOW       : in  std_logic;  -- Local row sample (P5)
        CLEAR_COUNT         : in  std_logic;  -- Clear from the tone or envelope control (P6)
        PROGRAMMED_PERIOD   : out std_logic_vector((WIDTH - 1) downto 0);
        PERIOD_MATCH        : out std_logic   -- Live equality (P7)
    );
end entity PERIOD_COUNTER;

architecture RTL of PERIOD_COUNTER is
    signal PREVIOUS_SAMPLE_WINDOW : std_logic;
    signal RUNNING_COUNT          : unsigned((WIDTH - 1) downto 0);
begin
    -- Figure 25. Each byte write reaches its own lanes in the period row.
    U_FINE_PERIOD : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => 8)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => FINE_WRITE_ENABLE,
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => PROGRAMMED_PERIOD(7 downto 0)
        );

    U_COARSE_PERIOD : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => (WIDTH - 8))
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => COARSE_WRITE_ENABLE,
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => PROGRAMMED_PERIOD(PROGRAMMED_PERIOD'high downto 8)
        );

    -- Figure 28. With clear released, the falling transition of P5 transfers one increment.
    process (SYS_CLK, SYS_RESET_N)
    begin
        if (SYS_RESET_N = '0') then
            PREVIOUS_SAMPLE_WINDOW <= '0';
            RUNNING_COUNT <= (others => '0');
        elsif rising_edge(SYS_CLK) then
            PREVIOUS_SAMPLE_WINDOW <= SAMPLE_WINDOW;
            if (CLEAR_COUNT = '1') then
                RUNNING_COUNT <= (others => '0');
            elsif ((PREVIOUS_SAMPLE_WINDOW = '1') and (SAMPLE_WINDOW = '0')) then
                RUNNING_COUNT <= (RUNNING_COUNT + 1);
            end if;
        end if;
    end process;

    -- Each mismatching bit pulls P7 low. The parent samples this level and returns clear.
    TONE_ROW : if (TONE_SYS_CLK_HZ > 0) generate
        U_TONE_MATCH_PARALLEL : entity work.TONE_MATCH_PARALLEL(RTL)
            generic map (SYS_CLK_HZ => TONE_SYS_CLK_HZ)
            port map (
                SYS_CLK      => SYS_CLK,
                SYS_RESET_N  => SYS_RESET_N,
                UNEQUAL_BITS => (PROGRAMMED_PERIOD xor std_logic_vector(RUNNING_COUNT)),
                PERIOD_MATCH => PERIOD_MATCH
            );
    else generate
        PERIOD_MATCH <= (and (PROGRAMMED_PERIOD xnor std_logic_vector(RUNNING_COUNT)));
    end generate;
end architecture RTL;
