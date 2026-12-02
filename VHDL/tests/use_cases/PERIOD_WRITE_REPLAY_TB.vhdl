--------------------------------------------------------------------------------
-- File: PERIOD_WRITE_REPLAY_TB.vhdl
-- Description: Replay captured input pins and compare the resulting tone or
--              envelope intervals and optional register reads with
--              measurements.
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
use std.textio.all;
use std.env.all;

entity PERIOD_WRITE_REPLAY_TB is
    generic (
        SYS_CLK_HZ    : positive;
        FIRST_RISE_FS : natural;
        STIMULUS      : string;
        REPORT_READS  : boolean := false;
        FIRST_RISE_US : natural := 0;
        MEASUREMENTS  : string;
        CAPTURE_NAME  : string;
        TRIAL_COUNT   : positive;
        STRICT        : boolean := false
    );
end entity PERIOD_WRITE_REPLAY_TB;

architecture TESTBENCH of PERIOD_WRITE_REPLAY_TB is
    constant FIRST_RISE : time := ((FIRST_RISE_US * 1 us) + (FIRST_RISE_FS * 1 fs));
    signal STREAM_DONE, CHECKED : boolean := false;
    signal READ_BYTE : std_logic_vector(7 downto 0);
    signal READ_SAMPLE : natural := 0;
    signal CORE_CLK    : std_logic := '0';
    signal PINS        : std_logic_vector(12 downto 0) := (others => '0');
    signal LEVEL_A     : unsigned(3 downto 0);
    signal LEVEL_C     : unsigned(3 downto 0);
    signal CLOCK_COUNT : natural := 0;
    signal DA_OUT : std_logic_vector(7 downto 0);
    signal DA_OE : std_logic;
begin
    U_AY : entity work.AY8913(RTL)
        generic map (SYS_CLK_HZ => SYS_CLK_HZ)
        port map (
            SYS_CLK => CORE_CLK, CLOCK => PINS(0), RESET_N => PINS(1),
            BDIR => PINS(2), BC1 => PINS(3), DA_IN => PINS(11 downto 4),
            CHIP_SELECT_N => PINS(12), A8 => '1', A9_N => '0',
            DA_OUT => DA_OUT, DA_OE => DA_OE, LEVEL_A => LEVEL_A,
            LEVEL_B => open, LEVEL_C => LEVEL_C
        );

    FABRIC_CLOCK : process
        -- Round each edge to the nearest femtosecond without accumulating drift.
        constant HALF_FLOOR : time := (500 ms / SYS_CLK_HZ);
        constant REMAINDER_FS : natural := ((500 ms - (HALF_FLOOR * SYS_CLK_HZ)) / 1 fs);
        variable fraction : natural := (SYS_CLK_HZ / 2);
    begin
        wait for FIRST_RISE;
        CORE_CLK <= '1';
        loop
            if (fraction >= (SYS_CLK_HZ - REMAINDER_FS)) then
                fraction := (fraction - (SYS_CLK_HZ - REMAINDER_FS));
                wait for (HALF_FLOOR + 1 fs);
            else
                fraction := (fraction + REMAINDER_FS);
                wait for HALF_FLOOR;
            end if;
            CORE_CLK <= (not CORE_CLK);
        end loop;
    end process;

    DRIVE_PINS : process
        file capture : text open read_mode is STIMULUS;
        variable row : line;
        variable elapsed_fs, state : natural;
    begin
        while (not endfile(capture)) loop
            readline(capture, row);
            read(row, elapsed_fs);
            read(row, state);
            wait for (elapsed_fs * 1 fs);
            if (((state mod 2) = 1) and (PINS(0) = '0')) then
                CLOCK_COUNT <= (CLOCK_COUNT + 1);
            end if;
            PINS <= std_logic_vector(to_unsigned(state, PINS'length));
        end loop;
        wait for 1 us;
        STREAM_DONE <= true;
        wait for 1 fs;
        assert CHECKED report CAPTURE_NAME & " ended before its comparison finished" severity failure;
        report "PASS " & CAPTURE_NAME & " period-write comparison";
        stop;
        wait;
    end process;

    -- Every output sample in a recorded pin replay must resolve, including
    -- the setup and reset intervals between measurement windows.
    process (LEVEL_A, LEVEL_C)
    begin
        if (now > 0 ns) then
            assert ((not is_x(LEVEL_A)) and (not is_x(LEVEL_C)))
                report CAPTURE_NAME & " indeterminate A or C output" severity failure;
        end if;
    end process;

    READBACK : if REPORT_READS generate
        signal READ_SELECTED : boolean;
    begin
        READ_SELECTED <= ((PINS(12) = '0') and (PINS(1) = '1') and (PINS(3 downto 2) = "10"));
        process
        begin
            wait until READ_SELECTED;
            wait for 1 us;
            assert (READ_SELECTED and (DA_OE = '1') and (not is_x(DA_OUT)))
                report "AY did not drive a valid byte during the selected READ" severity failure;
            READ_BYTE <= DA_OUT;
            READ_SAMPLE <= (READ_SAMPLE + 1);
        end process;
    end generate;

    TONE_AND_READBACK : if REPORT_READS generate
        U_CHECK : entity work.TONE_WRITE_READBACK_CHECK
            generic map (MEASUREMENTS, CAPTURE_NAME, SYS_CLK_HZ, FIRST_RISE, TRIAL_COUNT, STRICT)
            port map (PINS(2), CLOCK_COUNT, LEVEL_A, LEVEL_C, READ_SAMPLE, READ_BYTE, STREAM_DONE, CHECKED);
    else generate
        U_CHECK : entity work.PERIOD_CAPTURE_CHECK
            generic map (MEASUREMENTS => MEASUREMENTS, CAPTURE_NAME => CAPTURE_NAME, SYS_CLK_HZ => SYS_CLK_HZ,
                         FIRST_RISE => FIRST_RISE, TRIAL_COUNT => TRIAL_COUNT, STRICT => STRICT)
            port map (LEVEL_A, LEVEL_C, CLOCK_COUNT, PINS(2), PINS(3), PINS(11 downto 4), CHECKED);
    end generate;
end architecture TESTBENCH;
