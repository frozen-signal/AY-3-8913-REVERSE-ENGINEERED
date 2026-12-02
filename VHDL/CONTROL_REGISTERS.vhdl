--------------------------------------------------------------------------------
-- File: CONTROL_REGISTERS.vhdl
-- Description: Hold R7, R10-R12 and R15 for playback and readback (Figs.
--              26-27). The R15 write window restarts the envelope even when the
--              shape byte is unchanged.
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

entity CONTROL_REGISTERS is
    port (
        SYS_CLK               : in  std_logic;
        SYS_RESET_N           : in  std_logic;
        RECEIVED_DATA         : in  std_logic_vector(7 downto 0);   -- From BUS_INTERFACE
        REGISTER_WRITE_ENABLE : in  std_logic_vector(13 downto 0);  -- From REGISTER_ACCESS

        -- Programmed fields feed both the sound logic and REGISTER_ACCESS readback.
        MIXER_DISABLE         : out std_logic_vector(5 downto 0);
        AMPLITUDE_A           : out std_logic_vector(4 downto 0);
        AMPLITUDE_B           : out std_logic_vector(4 downto 0);
        AMPLITUDE_C           : out std_logic_vector(4 downto 0);
        ENVELOPE_SHAPE        : out std_logic_vector(3 downto 0);
        ENVELOPE_RESTART      : out std_logic
    );
end entity CONTROL_REGISTERS;

architecture RTL of CONTROL_REGISTERS is
begin
    -- Figure 26. Bits 0, 1, 2 disable tone A, B, C. Bits 3, 4, 5 disable noise A, B, C.
    U_R7_MIXER : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => MIXER_DISABLE'length)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => REGISTER_WRITE_ENABLE(7),
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => MIXER_DISABLE
        );

    -- Figure 27. Bit 4 selects the envelope. Bits 3:0 hold the fixed level.
    U_R10_AMPLITUDE_A : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => AMPLITUDE_A'length)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => REGISTER_WRITE_ENABLE(8),
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => AMPLITUDE_A
        );

    U_R11_AMPLITUDE_B : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => AMPLITUDE_B'length)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => REGISTER_WRITE_ENABLE(9),
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => AMPLITUDE_B
        );

    U_R12_AMPLITUDE_C : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => AMPLITUDE_C'length)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => REGISTER_WRITE_ENABLE(10),
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => AMPLITUDE_C
        );

    U_R15_SHAPE : entity work.REGISTER_FIELD(RTL)
        generic map (WIDTH => ENVELOPE_SHAPE'length)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            WRITE_ENABLE  => REGISTER_WRITE_ENABLE(13),
            RECEIVED_DATA => RECEIVED_DATA,
            STORED_VALUE  => ENVELOPE_SHAPE
        );

    -- Figure 34. The R15 load gate restarts the envelope even for a repeated shape.
    ENVELOPE_RESTART <= REGISTER_WRITE_ENABLE(13) when (SYS_RESET_N = '1') else '0';
end architecture RTL;
