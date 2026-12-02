--------------------------------------------------------------------------------
-- File: BUS_INTERFACE.vhdl
-- Description: Sample DA, address qualifiers and bus controls together on
--              SYS_CLK (Figs. 13, 23). A selected address matches A8 high, A9_N
--              low and DA[7:4] zero on this die. The raw pins can still release
--              the DA drivers between fabric clock edges.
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

entity BUS_INTERFACE is
    generic (
        SYS_CLK_HZ : positive := 150_000_000
    );
    port (
        SYS_CLK             : in  std_logic;
        SYS_RESET_N         : in  std_logic;  -- Shared reset for selection and command decoding
        RESET_N             : in  std_logic;  -- Raw pin for immediate DA driver release

        -- The pin wrapper drives the AY data pins from DA_OUT while DA_OE is high.
        CHIP_SELECT_N       : in  std_logic;
        BDIR                : in  std_logic;
        BC1                 : in  std_logic;
        A8                  : in  std_logic;
        A9_N                : in  std_logic;
        DA_IN               : in  std_logic_vector(7 downto 0);
        DA_OUT              : out std_logic_vector(7 downto 0);
        DA_OE               : out std_logic;

        -- REGISTER_ACCESS owns the address latches and the masked readback byte.
        SAVED_ADDRESS_MATCH : in  std_logic;
        REGISTER_READ_DATA  : in  std_logic_vector(7 downto 0);
        RECEIVED_DATA       : out std_logic_vector(7 downto 0);
        LIVE_ADDRESS_MATCH  : out std_logic;
        CLEAR_ADDRESS_MATCH : out std_logic;
        LATCH_ADDRESS       : out std_logic;
        WRITE_ACTIVE        : out std_logic
    );
end entity BUS_INTERFACE;

architecture RTL of BUS_INTERFACE is
    type BUS_PINS is record
        BDIR          : std_logic;
        BC1           : std_logic;
        CHIP_SELECT_N : std_logic;
        A8            : std_logic;
        A9_N          : std_logic;
        DA            : std_logic_vector(7 downto 0);
    end record;

    signal PINS_META, PINS_SYNC          : BUS_PINS;
    signal SELECTED                      : std_logic;
    signal READ_ACTIVE, RAW_READ_REQUEST : std_logic;
begin
    -- Sample the data, address qualifiers and control pins at the same depth.
    process (SYS_CLK)
    begin
        if rising_edge(SYS_CLK) then
            PINS_META <= (
                            BDIR => BDIR,
                            BC1 => BC1,
                            CHIP_SELECT_N => CHIP_SELECT_N,
                            A8 => A8,
                            A9_N => A9_N,
                            DA => DA_IN
                         );
            PINS_SYNC <= PINS_META;
        end if;
    end process;

    SELECTED <= '1' when ((SYS_RESET_N = '1') and (PINS_SYNC.CHIP_SELECT_N = '0')) else '0';
    -- Deselection closes the command windows. Reset clears the saved address match.
    CLEAR_ADDRESS_MATCH <= (not SYS_RESET_N);

    -- The receiver supplies the same sampled byte for address and write windows.
    RECEIVED_DATA <= PINS_SYNC.DA when ((SELECTED = '1') and (PINS_SYNC.BDIR = '1')) else x"00";
    LIVE_ADDRESS_MATCH <= '1' when ((PINS_SYNC.A8 = '1') and (PINS_SYNC.A9_N = '0')
                                    and (PINS_SYNC.DA(7 downto 4) = x"0")) else '0';

    DA_OUT <= REGISTER_READ_DATA;

    U_BUS_CONTROL_DECODER : entity work.BUS_CONTROL_DECODER(RTL)
        generic map (
            SYS_CLK_HZ => SYS_CLK_HZ
        )
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            SELECTED            => SELECTED,
            BDIR                => PINS_SYNC.BDIR,
            BC1                 => PINS_SYNC.BC1,
            SAVED_ADDRESS_MATCH => SAVED_ADDRESS_MATCH,
            LATCH_ADDRESS       => LATCH_ADDRESS,
            READ_ACTIVE         => READ_ACTIVE,
            WRITE_ACTIVE        => WRITE_ACTIVE
        );

    -- The unsampled pins can release DA between SYS_CLK edges.
    RAW_READ_REQUEST <= '1' when ((RESET_N = '1') and (CHIP_SELECT_N = '0')
                                  and (BDIR = '0') and (BC1 = '1')) else '0';

    U_READ_ENABLE_DELAY : entity work.READ_ENABLE_DELAY(RTL)
        port map (
            SYS_CLK          => SYS_CLK,
            RAW_READ_REQUEST => RAW_READ_REQUEST,
            READ_ACTIVE      => READ_ACTIVE,
            DA_OE            => DA_OE
        );
end architecture RTL;
