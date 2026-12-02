--------------------------------------------------------------------------------
-- File: TONE_WRITE_MEASUREMENTS.vhdl
-- Description: Channel A tone edges when R0 changes from 112 to 160. Offsets
--              are in 69.84 ns host ticks from the target AY CLOCK rise.
--              Intervals count complete AY clocks.
-- Author: frozen-signal
-- Project: AY-3-8913-REVERSE-ENGINEERED
-- Project location: https://github.com/frozen-signal/AY-3-8913-REVERSE-ENGINEERED/
--
-- This work is licensed under the Creative Commons CC0 1.0 Universal license.
-- To view a copy of this license, visit:
-- https://github.com/frozen-signal/AY-3-8913-REVERSE-ENGINEERED/blob/master/LICENSE
--------------------------------------------------------------------------------

package TONE_WRITE_MEASUREMENTS is
    type TONE_WRITE_RECORDING is (OFFSET_SWEEP_A_AND_C, REPEATED_OFFSETS_A_ONLY, REPEATED_OFFSETS_A_AND_C);
    type TONE_WRITE_TRIAL is record
        write_offset_ticks : integer;
        a_across_write, a_following : natural;
        c_across_write, c_following : integer;
    end record;
    type TONE_WRITE_TABLE is array (TONE_WRITE_RECORDING, 1 to 17) of TONE_WRITE_TRIAL;
    constant UNMEASURED : integer := -1;

    -- Trial => (write offset, A across WRITE, A following, C across WRITE, C following).
    constant MEASURED_TONE_WRITES : TONE_WRITE_TABLE := (
        -- case 27 / offset sweep.
        OFFSET_SWEEP_A_AND_C => (
             1 => (-64, 2176, 2560, 1792, 1792),
             2 => ( -7, 2176, 2560, 1792, 1792),
             3 => ( -6, 2176, 2560, 1792, 1792),
             4 => ( -5, 2176, 2560, 1792, 1792),
             5 => ( -4, 2176, 2560, 1792, 1792),
             6 => ( -3, 2176, 2560, 1792, 1792),
             7 => ( -2, 2176, 2560, 1792, 1792),
             8 => ( -1, 1792, 2560, 1792, 1792),
             9 => (  0, 1792, 2560, 1792, 1792),
            10 => (  1, 1792, 2560, 1792, 1792),
            11 => (  2, 1792, 2560, 1792, 1792),
            12 => (  3, 1792, 2560, 1792, 1792),
            13 => (  4, 1792, 2560, 1792, 1792),
            14 => (  5, 1792, 2560, 1792, 1792),
            15 => (  6, 1792, 2560, 1792, 1792),
            16 => (  7, 1792, 2560, 1792, 1792),
            17 => ( 64, 1792, 2560, 1792, 1792)
        ),
        REPEATED_OFFSETS_A_ONLY => (
             1 => ( 64, 1792, 2560, UNMEASURED, UNMEASURED),
             2 => ( -2, 2176, 2560, UNMEASURED, UNMEASURED),
             3 => ( -1, 1792, 2560, UNMEASURED, UNMEASURED),
             4 => (  0, 1792, 2560, UNMEASURED, UNMEASURED),
             5 => ( -1, 1792, 2560, UNMEASURED, UNMEASURED),
             6 => (  0, 1792, 2560, UNMEASURED, UNMEASURED),
             7 => ( -2, 2176, 2560, UNMEASURED, UNMEASURED),
             8 => (  0, 1792, 2560, UNMEASURED, UNMEASURED),
             9 => ( -2, 2176, 2560, UNMEASURED, UNMEASURED),
            10 => ( -1, 1792, 2560, UNMEASURED, UNMEASURED),
            11 => (  0, 1792, 2560, UNMEASURED, UNMEASURED),
            12 => ( -1, 1792, 2560, UNMEASURED, UNMEASURED),
            13 => ( -2, 2176, 2560, UNMEASURED, UNMEASURED),
            14 => ( -1, 1792, 2560, UNMEASURED, UNMEASURED),
            15 => ( -2, 2176, 2560, UNMEASURED, UNMEASURED),
            16 => (  0, 1792, 2560, UNMEASURED, UNMEASURED),
            17 => (-64, 2176, 2560, UNMEASURED, UNMEASURED)
        ),
        -- case 31 / repeated offsets.
        REPEATED_OFFSETS_A_AND_C => (
             1 => ( 64, 1792, 2560, 1792, 1792),
             2 => ( -2, 2176, 2560, 1792, 1792),
             3 => ( -1, 1792, 2560, 1792, 1792),
             4 => (  0, 1792, 2560, 1792, 1792),
             5 => ( -1, 1792, 2560, 1792, 1792),
             6 => (  0, 1792, 2560, 1792, 1792),
             7 => ( -2, 2176, 2560, 1792, 1792),
             8 => (  0, 1792, 2560, 1792, 1792),
             9 => ( -2, 2176, 2560, 1792, 1792),
            10 => ( -1, 1792, 2560, 1792, 1792),
            11 => (  0, 1792, 2560, 1792, 1792),
            12 => ( -1, 1792, 2560, 1792, 1792),
            13 => ( -2, 2176, 2560, 1792, 1792),
            14 => ( -1, 1792, 2560, 1792, 1792),
            15 => ( -2, 2176, 2560, 1792, 1792),
            16 => (  0, 1792, 2560, 1792, 1792),
            17 => (-64, 2176, 2560, 1792, 1792)
        )
    );
end package;
