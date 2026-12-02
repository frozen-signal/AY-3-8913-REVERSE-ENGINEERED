--------------------------------------------------------------------------------
-- File: NOISE_SHIFT_TB.vhdl
-- Description: Check noise startup from reset, pauses between advances and the
--              full 131071-shift sequence.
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
use std.env.finish;

entity NOISE_SHIFT_TB is
    generic (SYS_CLK_HZ : positive := 150_000_000);
end entity NOISE_SHIFT_TB;

architecture TESTBENCH of NOISE_SHIFT_TB is
    constant SYS_CLK_PERIOD  : time := (1 sec / SYS_CLK_HZ);
    constant SEQUENCE_LENGTH : positive := 131_071;
    constant ZERO_HISTORY    : std_logic_vector(16 downto 0) := (others => '0');

    signal SYS_CLK       : std_logic := '0';
    signal RESET_N       : std_logic := '0';
    signal SYS_RESET_N   : std_logic;
    signal SHIFT_ADVANCE : std_logic := '1';
    signal NOISE_BIT     : std_logic;
begin
    SYS_CLK <= (not SYS_CLK) after (SYS_CLK_PERIOD / 2);

    U_RESET_SYNCHRONIZER : entity work.RESET_SYNCHRONIZER(RTL)
        port map (
            SYS_CLK     => SYS_CLK,
            RESET_N     => RESET_N,
            SYS_RESET_N => SYS_RESET_N
        );

    U_NOISE_SHIFT : entity work.NOISE_SHIFT(RTL)
        port map (
            SYS_CLK       => SYS_CLK,
            SYS_RESET_N   => SYS_RESET_N,
            SHIFT_ADVANCE => SHIFT_ADVANCE,
            NOISE_BIT     => NOISE_BIT
        );

    CHECK_TRANSITIONS : process (NOISE_BIT)
    begin
        if (NOISE_BIT'event and (RESET_N = '1')) then
            assert ((SYS_CLK = '1') and (SYS_CLK'last_event = 0 ns) and (SHIFT_ADVANCE = '1'))
                report "NOISE_BIT changed outside an enabled SYS_CLK rising edge" severity failure;
        end if;
    end process;

    STIMULUS : process
        variable recent_outputs : std_logic_vector(ZERO_HISTORY'range) := ZERO_HISTORY;
        variable expected_bit   : std_logic;

        procedure CHECK_EDGE (constant EXPECTED : in std_logic; constant ADVANCES : in natural) is
        begin
            wait until rising_edge(SYS_CLK);
            wait for 1 ps;
            assert (NOISE_BIT = EXPECTED)
                report "After " & integer'image(ADVANCES) & " advances, expected NOISE_BIT "
                    & std_logic'image(EXPECTED) & ", got " & std_logic'image(NOISE_BIT) severity failure;
        end procedure;

        procedure HOLD_OUTPUT (
            constant EXPECTED : in std_logic;
            constant ADVANCES : in natural;
            constant CLOCKS   : in positive
        ) is
        begin
            SHIFT_ADVANCE <= '0';
            for clock_index in 1 to CLOCKS loop
                CHECK_EDGE(EXPECTED, ADVANCES);
            end loop;
        end procedure;

        procedure CHECK_STARTUP is
        begin
            RESET_N <= '0';
            wait for 1 ps;
            assert (NOISE_BIT = '0') report "Reset must clear NOISE_BIT between clock edges" severity failure;
            SHIFT_ADVANCE <= '1';
            for clock_index in 1 to 18 loop
                CHECK_EDGE('0', 0);
            end loop;

            wait until falling_edge(SYS_CLK);
            RESET_N <= '1';
            CHECK_EDGE('0', 0);  -- Two rising edges release the reset synchronizer.
            CHECK_EDGE('0', 0);
            for advance_number in 1 to 16 loop
                CHECK_EDGE('0', advance_number);
            end loop;

            -- The next accepted advance must be the first high. Pause right before it.
            HOLD_OUTPUT('0', 16, 8);
            wait until falling_edge(SYS_CLK);
            SHIFT_ADVANCE <= '1';
            wait for (SYS_CLK_PERIOD / 4);
            SHIFT_ADVANCE <= '0';
            CHECK_EDGE('0', 16);
            SHIFT_ADVANCE <= '1';
            CHECK_EDGE('1', 17);
        end procedure;
    begin
        CHECK_STARTUP;
        recent_outputs(0) := NOISE_BIT;
        HOLD_OUTPUT('1', 17, 32);
        SHIFT_ADVANCE <= '1';

        -- Allow --stop-time=1ms. The output at advance n comes from taps 0 and 3
        -- of the word at n-17. Those taps appear at the output at n-17 and n-14.
        for advance_number in 18 to (SEQUENCE_LENGTH + 16) loop
            if ((advance_number mod 1024) = 0) then
                HOLD_OUTPUT(recent_outputs(0), (advance_number - 1), 3);
                SHIFT_ADVANCE <= '1';
            end if;
            expected_bit := (recent_outputs(16) xnor recent_outputs(13));
            CHECK_EDGE(expected_bit, advance_number);
            recent_outputs := (recent_outputs(15 downto 0) & NOISE_BIT);

            -- Seventeen successive zeros expose the whole cleared word, starting 16 advances ago.
            if (recent_outputs = ZERO_HISTORY) then
                assert ((advance_number - 16) = SEQUENCE_LENGTH)
                    report "Cleared word repeated early after " & integer'image(advance_number - 16)
                        & " advances" severity failure;
            end if;
        end loop;
        assert (recent_outputs = ZERO_HISTORY)
            report "Expected the cleared word to recur after 131071 advances" severity failure;
        CHECK_EDGE('1', (SEQUENCE_LENGTH + 17));

        -- Reset from a held high output between rising edges and verify the sequence restarts.
        HOLD_OUTPUT('1', (SEQUENCE_LENGTH + 17), 2);
        wait until falling_edge(SYS_CLK);
        CHECK_STARTUP;
        report "NOISE_SHIFT_TB passed" severity note;
        finish;
        wait;
    end process;
end architecture TESTBENCH;
