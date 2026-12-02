--------------------------------------------------------------------------------
-- File: REGISTER_ACCESS.vhdl
-- Description: Decode writes to R0-R15 and select the readback byte (Figs. 13,
--              25). R16/R17 have no storage. A fresh address reads back its own
--              byte. A held READ after a qualified WRITE returns the written
--              byte.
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

entity REGISTER_ACCESS is
    port (
        SYS_CLK               : in  std_logic;

        -- Connections to BUS_INTERFACE.
        RECEIVED_DATA         : in  std_logic_vector(7 downto 0);
        LATCH_ADDRESS         : in  std_logic;
        LIVE_ADDRESS_MATCH    : in  std_logic;
        CLEAR_ADDRESS_MATCH   : in  std_logic;
        WRITE_ACTIVE          : in  std_logic;
        SAVED_ADDRESS_MATCH   : out std_logic;
        REGISTER_READ_DATA    : out std_logic_vector(7 downto 0);

        -- Programmed fields from their owners, used for ordinary readback.
        TONE_PERIOD_A         : in  std_logic_vector(11 downto 0);
        TONE_PERIOD_B         : in  std_logic_vector(11 downto 0);
        TONE_PERIOD_C         : in  std_logic_vector(11 downto 0);
        NOISE_PERIOD          : in  std_logic_vector(4 downto 0);
        MIXER_DISABLE         : in  std_logic_vector(5 downto 0);
        AMPLITUDE_A           : in  std_logic_vector(4 downto 0);
        AMPLITUDE_B           : in  std_logic_vector(4 downto 0);
        AMPLITUDE_C           : in  std_logic_vector(4 downto 0);
        ENVELOPE_PERIOD       : in  std_logic_vector(15 downto 0);
        ENVELOPE_SHAPE        : in  std_logic_vector(3 downto 0);

        -- One write window per register, indexed by register number.
        REGISTER_WRITE_ENABLE : out std_logic_vector(13 downto 0)
    );
end entity REGISTER_ACCESS;

architecture RTL of REGISTER_ACCESS is
    signal REGISTER_NUMBER : std_logic_vector(3 downto 0);
    signal DECODE_ENABLED  : std_logic;
    signal LAST_ACCEPTED_BYTE : std_logic_vector(7 downto 0);
begin
    U_REGISTER_ADDRESS_LATCH : entity work.REGISTER_ADDRESS_LATCH(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            LATCH_ADDRESS       => LATCH_ADDRESS,
            CLEAR_ADDRESS_MATCH => CLEAR_ADDRESS_MATCH,
            RECEIVED_ADDRESS    => RECEIVED_DATA(3 downto 0),
            LIVE_ADDRESS_MATCH  => LIVE_ADDRESS_MATCH,
            REGISTER_NUMBER     => REGISTER_NUMBER,
            SAVED_ADDRESS_MATCH => SAVED_ADDRESS_MATCH
        );

    -- The select matrix is inhibited while the address latches are open.
    DECODE_ENABLED <= '1' when ((LATCH_ADDRESS = '0') and (CLEAR_ADDRESS_MATCH = '0')
                                and (SAVED_ADDRESS_MATCH = '1')) else '0';

    -- A qualified WRITE updates the byte seen at an absent port while
    -- the address stays latched. A fresh matching address supplies its own byte.
    -- After reset a new matching address is required before READ can drive DA.
    process (SYS_CLK)
    begin
        if rising_edge(SYS_CLK) then
            if (((LATCH_ADDRESS = '1') and (LIVE_ADDRESS_MATCH = '1')) or (WRITE_ACTIVE = '1')) then
                LAST_ACCEPTED_BYTE <= RECEIVED_DATA;
            end if;
        end if;
    end process;

    WRITE_WINDOWS : for register_index in REGISTER_WRITE_ENABLE'range generate
        constant ADDRESS_CODE : std_logic_vector(REGISTER_NUMBER'range) :=
            std_logic_vector(to_unsigned(register_index, REGISTER_NUMBER'length));
    begin
        REGISTER_WRITE_ENABLE(register_index) <= '1' when
            ((DECODE_ENABLED = '1') and (WRITE_ACTIVE = '1') and (REGISTER_NUMBER = ADDRESS_CODE)) else '0';
    end generate WRITE_WINDOWS;

    U_REGISTER_READBACK : entity work.REGISTER_READBACK(RTL)
        port map (
            DECODE_ENABLED     => DECODE_ENABLED,
            REGISTER_NUMBER    => REGISTER_NUMBER,
            ABSENT_READ_BYTE   => LAST_ACCEPTED_BYTE,
            TONE_PERIOD_A      => TONE_PERIOD_A,
            TONE_PERIOD_B      => TONE_PERIOD_B,
            TONE_PERIOD_C      => TONE_PERIOD_C,
            NOISE_PERIOD       => NOISE_PERIOD,
            MIXER_DISABLE      => MIXER_DISABLE,
            AMPLITUDE_A        => AMPLITUDE_A,
            AMPLITUDE_B        => AMPLITUDE_B,
            AMPLITUDE_C        => AMPLITUDE_C,
            ENVELOPE_PERIOD    => ENVELOPE_PERIOD,
            ENVELOPE_SHAPE     => ENVELOPE_SHAPE,
            REGISTER_READ_DATA => REGISTER_READ_DATA
        );
end architecture RTL;
