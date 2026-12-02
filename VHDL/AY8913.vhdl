--------------------------------------------------------------------------------
-- File: AY8913.vhdl
-- Description: Digital AY-3-8913 core (Circuit Reference, Fig. 2). Each channel
--              has its own tone generator, mixer and level selector. All three
--              share noise and envelope. Each output carries the four-bit code
--              at that channel's DAC input.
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

entity AY8913 is
    generic (
        SYS_CLK_HZ : positive := 150_000_000
    );
    port (
        SYS_CLK       : in  std_logic;  -- FPGA fabric clock
        CLOCK         : in  std_logic;  -- AY clock pin
        RESET_N       : in  std_logic;
        CHIP_SELECT_N : in  std_logic;
        BDIR          : in  std_logic;
        BC1           : in  std_logic;
        A8            : in  std_logic;
        A9_N          : in  std_logic;
        DA_IN         : in  std_logic_vector(7 downto 0);
        DA_OUT        : out std_logic_vector(7 downto 0);
        DA_OE         : out std_logic;  -- High when the core drives DA
        LEVEL_A       : out unsigned(3 downto 0);
        LEVEL_B       : out unsigned(3 downto 0);
        LEVEL_C       : out unsigned(3 downto 0)
    );
end entity AY8913;

architecture RTL of AY8913 is
    -- Channel indices 0, 1 and 2 correspond to A, B and C in the register map.
    type TONE_PERIOD_ARRAY is array (0 to 2) of std_logic_vector(11 downto 0);
    type AMPLITUDE_ARRAY is array (0 to 2) of std_logic_vector(4 downto 0);
    type LEVEL_ARRAY is array (0 to 2) of unsigned(3 downto 0);

    signal SYS_RESET_N, SAMPLE_WINDOW, NOISE_CLEAR_RELEASE : std_logic;
    signal RECEIVED_DATA, REGISTER_READ_DATA : std_logic_vector(7 downto 0);
    signal LATCH_ADDRESS, LIVE_ADDRESS_MATCH, SAVED_ADDRESS_MATCH, CLEAR_ADDRESS_MATCH, WRITE_ACTIVE : std_logic;
    signal REGISTER_WRITE_ENABLE : std_logic_vector(13 downto 0);

    signal TONE_PERIODS : TONE_PERIOD_ARRAY;
    signal NOISE_PERIOD : std_logic_vector(4 downto 0);
    signal ENVELOPE_PERIOD : std_logic_vector(15 downto 0);
    signal ENVELOPE_SHAPE, ENVELOPE_LEVEL : std_logic_vector(3 downto 0);
    signal SHIFT_ADVANCE, NOISE_BIT, ENVELOPE_RESTART : std_logic;
    signal MIXER_DISABLE : std_logic_vector(5 downto 0);
    signal AMPLITUDES : AMPLITUDE_ARRAY;
    signal LEVELS : LEVEL_ARRAY;
begin
    -- The raw reset also reaches the bus interface for immediate DA release.
    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_TIMING_GENERATOR : entity work.TIMING_GENERATOR(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            CLOCK               => CLOCK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            NOISE_CLEAR_RELEASE => NOISE_CLEAR_RELEASE
        );

    U_BUS_INTERFACE : entity work.BUS_INTERFACE(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            RESET_N             => RESET_N,
            CHIP_SELECT_N       => CHIP_SELECT_N,
            BDIR                => BDIR,
            BC1                 => BC1,
            A8                  => A8,
            A9_N                => A9_N,
            DA_IN               => DA_IN,
            DA_OUT              => DA_OUT,
            DA_OE               => DA_OE,
            SAVED_ADDRESS_MATCH => SAVED_ADDRESS_MATCH,
            REGISTER_READ_DATA  => REGISTER_READ_DATA,
            RECEIVED_DATA       => RECEIVED_DATA,
            LIVE_ADDRESS_MATCH  => LIVE_ADDRESS_MATCH,
            CLEAR_ADDRESS_MATCH => CLEAR_ADDRESS_MATCH,
            LATCH_ADDRESS       => LATCH_ADDRESS,
            WRITE_ACTIVE        => WRITE_ACTIVE
        );

    U_REGISTER_ACCESS : entity work.REGISTER_ACCESS(RTL)
        port map (
            SYS_CLK               => SYS_CLK,
            RECEIVED_DATA         => RECEIVED_DATA,
            LATCH_ADDRESS         => LATCH_ADDRESS,
            LIVE_ADDRESS_MATCH    => LIVE_ADDRESS_MATCH,
            CLEAR_ADDRESS_MATCH   => CLEAR_ADDRESS_MATCH,
            WRITE_ACTIVE          => WRITE_ACTIVE,
            SAVED_ADDRESS_MATCH   => SAVED_ADDRESS_MATCH,
            REGISTER_READ_DATA    => REGISTER_READ_DATA,
            TONE_PERIOD_A         => TONE_PERIODS(0),
            TONE_PERIOD_B         => TONE_PERIODS(1),
            TONE_PERIOD_C         => TONE_PERIODS(2),
            NOISE_PERIOD          => NOISE_PERIOD,
            MIXER_DISABLE         => MIXER_DISABLE,
            AMPLITUDE_A           => AMPLITUDES(0),
            AMPLITUDE_B           => AMPLITUDES(1),
            AMPLITUDE_C           => AMPLITUDES(2),
            ENVELOPE_PERIOD       => ENVELOPE_PERIOD,
            ENVELOPE_SHAPE        => ENVELOPE_SHAPE,
            REGISTER_WRITE_ENABLE => REGISTER_WRITE_ENABLE
        );

    U_CONTROL_REGISTERS : entity work.CONTROL_REGISTERS(RTL)
        port map (
            SYS_CLK               => SYS_CLK,
            SYS_RESET_N           => SYS_RESET_N,
            RECEIVED_DATA         => RECEIVED_DATA,
            REGISTER_WRITE_ENABLE => REGISTER_WRITE_ENABLE,
            MIXER_DISABLE         => MIXER_DISABLE,
            AMPLITUDE_A           => AMPLITUDES(0),
            AMPLITUDE_B           => AMPLITUDES(1),
            AMPLITUDE_C           => AMPLITUDES(2),
            ENVELOPE_SHAPE        => ENVELOPE_SHAPE,
            ENVELOPE_RESTART      => ENVELOPE_RESTART
        );

    U_NOISE_PERIOD : entity work.NOISE_PERIOD(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            NOISE_CLEAR_RELEASE => NOISE_CLEAR_RELEASE,
            RECEIVED_DATA       => RECEIVED_DATA,
            WRITE_ENABLE        => REGISTER_WRITE_ENABLE(6),
            PROGRAMMED_PERIOD   => NOISE_PERIOD,
            SHIFT_ADVANCE       => SHIFT_ADVANCE
        );

    U_NOISE_SHIFT : entity work.NOISE_SHIFT(RTL)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            SHIFT_ADVANCE => SHIFT_ADVANCE,
            NOISE_BIT     => NOISE_BIT
        );

    U_ENVELOPE_GENERATOR : entity work.ENVELOPE_GENERATOR(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            RECEIVED_DATA       => RECEIVED_DATA,
            FINE_WRITE_ENABLE   => REGISTER_WRITE_ENABLE(11),
            COARSE_WRITE_ENABLE => REGISTER_WRITE_ENABLE(12),
            ENVELOPE_SHAPE      => ENVELOPE_SHAPE,
            ENVELOPE_RESTART    => ENVELOPE_RESTART,
            PROGRAMMED_PERIOD   => ENVELOPE_PERIOD,
            ENVELOPE_LEVEL      => ENVELOPE_LEVEL
        );

    CHANNELS : for channel_index in LEVELS'range generate
        signal TONE_BIT, MUTE : std_logic;
    begin
        U_TONE_GENERATOR : entity work.TONE_GENERATOR(RTL)
            generic map (SYS_CLK_HZ => SYS_CLK_HZ)
            port map (
                SYS_CLK             => SYS_CLK,
                SYS_RESET_N         => SYS_RESET_N,
                SAMPLE_WINDOW       => SAMPLE_WINDOW,
                RECEIVED_DATA       => RECEIVED_DATA,
                FINE_WRITE_ENABLE   => REGISTER_WRITE_ENABLE(2 * channel_index),
                COARSE_WRITE_ENABLE => REGISTER_WRITE_ENABLE((2 * channel_index) + 1),
                PROGRAMMED_PERIOD   => TONE_PERIODS(channel_index),
                TONE_BIT            => TONE_BIT
            );

        U_CHANNEL_MIXER : entity work.CHANNEL_MIXER(RTL)
            port map (
                TONE_BIT      => TONE_BIT,
                NOISE_BIT     => NOISE_BIT,
                TONE_DISABLE  => MIXER_DISABLE(channel_index),
                NOISE_DISABLE => MIXER_DISABLE(channel_index + 3),
                MUTE          => MUTE
            );

        U_CHANNEL_LEVEL : entity work.CHANNEL_LEVEL(RTL)
            port map (
                MUTE           => MUTE,
                AMPLITUDE      => AMPLITUDES(channel_index),
                ENVELOPE_LEVEL => ENVELOPE_LEVEL,
                LEVEL          => LEVELS(channel_index)
            );
    end generate CHANNELS;

    LEVEL_A <= LEVELS(0);
    LEVEL_B <= LEVELS(1);
    LEVEL_C <= LEVELS(2);
end architecture RTL;
