--------------------------------------------------------------------------------
-- File: NOISE_PERIOD_TB.vhdl
-- Description: Check noise shift timing for all 32 R6 values, including zero
--              and changes during playback.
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
use std.env.finish;

entity NOISE_PERIOD_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity NOISE_PERIOD_TB;

architecture TESTBENCH of NOISE_PERIOD_TB is
    constant SYS_CLK_HALF_PERIOD : time := (500 ms / SYS_CLK_HZ);
    constant SYS_CLK_PERIOD      : time := (2 * SYS_CLK_HALF_PERIOD);
    constant AY_CLK_PERIOD       : time := 1 us;
    subtype R6_FIELD is std_logic_vector(4 downto 0);

    signal SYS_CLK, AY_CLOCK       : std_logic := '0';
    signal RATE_RESET_N            : std_logic := '0';
    signal RATE_SYS_RESET_N        : std_logic;
    signal RATE_WRITE_ENABLE       : std_logic := '1';
    signal DIVIDER_WINDOW          : std_logic;
    signal DIVIDER_CLEAR_RELEASE   : std_logic;
    signal RATE_DONE               : std_logic_vector(0 to 31) := (others => '0');

    signal RESET_N                 : std_logic := '0';
    signal SYS_RESET_N             : std_logic;
    signal SAMPLE_WINDOW           : std_logic := '1';
    signal NOISE_CLEAR_RELEASE     : std_logic := '0';
    signal RECEIVED_DATA           : std_logic_vector(7 downto 0) := x"00";
    signal WRITE_ENABLE            : std_logic := '0';
    signal PROGRAMMED_PERIOD       : R6_FIELD;
    signal SHIFT_ADVANCE           : std_logic;
    signal DIRECTED_DONE           : boolean := false;
begin
    SYS_CLK <= (not SYS_CLK) after SYS_CLK_HALF_PERIOD;
    AY_CLOCK <= (not AY_CLOCK) after (AY_CLK_PERIOD / 2);

    -- Write all 32 R6 values through reset release, before the first window closes.
    RATE_RESET_N <= '1' after (2 * AY_CLK_PERIOD);
    RATE_WRITE_ENABLE <= '0' after ((2 * AY_CLK_PERIOD) + (4 * SYS_CLK_PERIOD));

    U_RATE_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RATE_RESET_N,
            SYS_RESET_N => RATE_SYS_RESET_N
        );

    U_TIMING_GENERATOR : entity work.TIMING_GENERATOR(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            CLOCK               => AY_CLOCK,
            SYS_RESET_N         => RATE_SYS_RESET_N,
            SAMPLE_WINDOW       => DIVIDER_WINDOW,
            NOISE_CLEAR_RELEASE => DIVIDER_CLEAR_RELEASE
        );

    RATE_CASES : for period_value in RATE_DONE'range generate
        constant R6_VALUE : R6_FIELD := std_logic_vector(to_unsigned(period_value, R6_FIELD'length));
        constant CASE_NAME : string := "R6 " & integer'image(period_value);
        signal STORED_PERIOD : R6_FIELD;
        signal ADVANCE       : std_logic;
    begin
        U_RATE_PERIOD : entity work.NOISE_PERIOD(RTL)
            port map (
                SYS_CLK             => SYS_CLK,
                SYS_RESET_N         => RATE_SYS_RESET_N,
                SAMPLE_WINDOW       => DIVIDER_WINDOW,
                NOISE_CLEAR_RELEASE => DIVIDER_CLEAR_RELEASE,
                RECEIVED_DATA       => ("111" & R6_VALUE),
                WRITE_ENABLE        => RATE_WRITE_ENABLE,
                PROGRAMMED_PERIOD   => STORED_PERIOD,
                SHIFT_ADVANCE       => ADVANCE
            );

        CHECK_PULSES : process
            variable expected_spacing : time := ((16 * period_value) * AY_CLK_PERIOD);
            variable pulse_start      : time;
        begin
            if (period_value = 0) then
                -- Two matches on wrap, each after 32 divide-by-eight windows.
                expected_spacing := (512 * AY_CLK_PERIOD);
            end if;
            wait until falling_edge(RATE_WRITE_ENABLE);
            assert (STORED_PERIOD = R6_VALUE)
                report CASE_NAME & " read back as $" & to_hstring(STORED_PERIOD) severity failure;

            for pulse_index in 1 to 4 loop
                wait on ADVANCE for (expected_spacing + (8 * AY_CLK_PERIOD));
                assert (ADVANCE'event and (ADVANCE = '1'))
                    report CASE_NAME & " missing SHIFT_ADVANCE pulse " & integer'image(pulse_index) severity failure;
                assert ((DIVIDER_WINDOW = '1') and (SYS_CLK = '1') and (SYS_CLK'last_event = 0 ns))
                    report CASE_NAME & " pulse must start on a SYS_CLK rising edge in an open window" severity failure;
                if (pulse_index > 1) then
                    -- Synchronizing the AY clock can move a window by one SYS_CLK period.
                    assert ((abs ((now - pulse_start) - expected_spacing)) <= SYS_CLK_PERIOD)
                        report CASE_NAME & " expected pulse spacing " & time'image(expected_spacing)
                            & ", got " & time'image(now - pulse_start) severity failure;
                end if;
                pulse_start := now;
                wait on ADVANCE for (2 * SYS_CLK_PERIOD);
                assert (ADVANCE'event and (ADVANCE = '0') and ((now - pulse_start) = SYS_CLK_PERIOD))
                    report CASE_NAME & " expected pulse width " & time'image(SYS_CLK_PERIOD)
                        & ", observed high for " & time'image(now - pulse_start) severity failure;
            end loop;
            RATE_DONE(period_value) <= '1';
            wait;
        end process;
    end generate RATE_CASES;

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    -- Drive the two timing inputs independently for the release and live-write checks.
    U_NOISE_PERIOD : entity work.NOISE_PERIOD(RTL)
        port map (
            SYS_CLK             => SYS_CLK,
            SYS_RESET_N         => SYS_RESET_N,
            SAMPLE_WINDOW       => SAMPLE_WINDOW,
            NOISE_CLEAR_RELEASE => NOISE_CLEAR_RELEASE,
            RECEIVED_DATA       => RECEIVED_DATA,
            WRITE_ENABLE        => WRITE_ENABLE,
            PROGRAMMED_PERIOD   => PROGRAMMED_PERIOD,
            SHIFT_ADVANCE       => SHIFT_ADVANCE
        );

    STIMULUS : process
        procedure CHECK_OUTPUTS (constant EXPECTED_R6 : in natural; constant EXPECTED_ADVANCE : in std_logic := '0') is
        begin
            wait for 1 ps;
            assert (PROGRAMMED_PERIOD = std_logic_vector(to_unsigned(EXPECTED_R6, R6_FIELD'length)))
                report "Expected R6 " & integer'image(EXPECTED_R6)
                    & ", got $" & to_hstring(PROGRAMMED_PERIOD) severity failure;
            assert (SHIFT_ADVANCE = EXPECTED_ADVANCE)
                report "R6 " & integer'image(EXPECTED_R6) & ", window " & std_logic'image(SAMPLE_WINDOW)
                    & ", release " & std_logic'image(NOISE_CLEAR_RELEASE)
                    & " expected SHIFT_ADVANCE " & std_logic'image(EXPECTED_ADVANCE)
                    & ", got " & std_logic'image(SHIFT_ADVANCE) severity failure;
        end procedure;

        procedure NEXT_EDGE (constant EXPECTED_R6 : in natural; constant EXPECTED_ADVANCE : in std_logic := '0') is
        begin
            wait until rising_edge(SYS_CLK);
            CHECK_OUTPUTS(EXPECTED_R6, EXPECTED_ADVANCE);
        end procedure;

        procedure OPEN_WINDOW (constant EXPECTED_R6 : in natural; constant EXPECTED_ADVANCE : in std_logic := '0') is
        begin
            SAMPLE_WINDOW <= '1';
            NOISE_CLEAR_RELEASE <= '0';
            NEXT_EDGE(EXPECTED_R6, EXPECTED_ADVANCE);
        end procedure;

        procedure CLOSE_WINDOW (constant EXPECTED_R6 : in natural; constant RELEASE_CLEAR : in std_logic := '1') is
        begin
            SAMPLE_WINDOW <= '0';
            NOISE_CLEAR_RELEASE <= RELEASE_CLEAR;
            NEXT_EDGE(EXPECTED_R6);
        end procedure;

        procedure WRITE_R6 (
            constant DATA_BYTE : in std_logic_vector(7 downto 0);
            constant EXPECTED_ADVANCE : in std_logic := '0'
        ) is
        begin
            RECEIVED_DATA <= DATA_BYTE;
            WRITE_ENABLE <= '1';
            NEXT_EDGE(to_integer(unsigned(DATA_BYTE(4 downto 0))), EXPECTED_ADVANCE);
            WRITE_ENABLE <= '0';
        end procedure;

        procedure RELEASE_RESET is
        begin
            RECEIVED_DATA <= x"E1";
            WRITE_ENABLE <= '1';
            NEXT_EDGE(0);
            RESET_N <= '1';
            NEXT_EDGE(0);
            NEXT_EDGE(0);
            NEXT_EDGE(1);
            WRITE_ENABLE <= '0';
            RECEIVED_DATA <= x"FF";
            NEXT_EDGE(1);
        end procedure;
    begin
        CHECK_OUTPUTS(0);
        RELEASE_RESET;
        CLOSE_WINDOW(1);
        OPEN_WINDOW(1);  -- The first match arms the shift and clears the count.
        WRITE_R6(x"E0"); -- The cleared count now matches the new R6 in the same window.
        NEXT_EDGE(0);
        NOISE_CLEAR_RELEASE <= '1';
        NEXT_EDGE(0);    -- A release while open leaves clear held.
        NEXT_EDGE(0);

        CLOSE_WINDOW(0, RELEASE_CLEAR => '0');
        OPEN_WINDOW(0);
        CLOSE_WINDOW(0, RELEASE_CLEAR => '0');
        NEXT_EDGE(0);
        NOISE_CLEAR_RELEASE <= '1';
        NEXT_EDGE(0);    -- Late release rearms the counter with its count still zero.
        OPEN_WINDOW(0, '1');
        NEXT_EDGE(0);

        -- A live write creates equality at count one. The following edge accepts it.
        WRITE_R6(x"E1");
        CLOSE_WINDOW(1);
        OPEN_WINDOW(1);  -- Arm the next shift.
        WRITE_R6(x"E5");
        CLOSE_WINDOW(5);
        OPEN_WINDOW(5);
        WRITE_R6(x"E1");
        NEXT_EDGE(1, '1');
        NEXT_EDGE(1);

        -- Lower R6 below count two while a shift is armed. Count through 3..31 and 0.
        CLOSE_WINDOW(1);
        OPEN_WINDOW(1);
        WRITE_R6(x"FF");
        for count_value in 1 to 2 loop
            CLOSE_WINDOW(31);
            OPEN_WINDOW(31);
        end loop;
        WRITE_R6(x"E1");
        for window_index in 1 to 30 loop
            CLOSE_WINDOW(1);
            OPEN_WINDOW(1);
        end loop;
        CLOSE_WINDOW(1);
        SAMPLE_WINDOW <= '1';
        NOISE_CLEAR_RELEASE <= '0';
        WRITE_R6(x"F2", '1');  -- The old R6 matches on the write edge. The new R6 reads 18.

        -- Assert reset between edges with a pulse high, then again with a shift armed at count one.
        wait for (SYS_CLK_PERIOD / 4);
        RESET_N <= '0';
        CHECK_OUTPUTS(0);
        RELEASE_RESET;
        CLOSE_WINDOW(1);
        OPEN_WINDOW(1);
        CLOSE_WINDOW(1);
        RESET_N <= '0';
        CHECK_OUTPUTS(0);
        RELEASE_RESET;
        OPEN_WINDOW(1);  -- Count zero after reset.
        CLOSE_WINDOW(1);
        OPEN_WINDOW(1);  -- The first fresh match only arms.
        CLOSE_WINDOW(1);
        OPEN_WINDOW(1, '1');
        NEXT_EDGE(1);
        DIRECTED_DONE <= true;
        wait;
    end process;

    COMPLETION : process
    begin
        -- Allow --stop-time=3ms for the four pulses at R6 = 0.
        wait until (DIRECTED_DONE and ((and RATE_DONE) = '1')) for 2500 us;
        assert DIRECTED_DONE report "The reset, write, and release checks timed out" severity failure;
        assert ((and RATE_DONE) = '1') report "Incomplete R6 rate checks, completion bits $" & to_hstring(RATE_DONE)
            severity failure;
        report "NOISE_PERIOD_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
