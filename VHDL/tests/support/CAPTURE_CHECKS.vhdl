--------------------------------------------------------------------------------
-- File: CAPTURE_CHECKS.vhdl
-- Description: Common TextIO and clock-count operations for the original-chip
--              replay benches.
-- Author: frozen-signal
-- Project: AY-3-8913-REVERSE-ENGINEERED
-- Project location: https://github.com/frozen-signal/AY-3-8913-REVERSE-ENGINEERED/
--
-- This work is licensed under the Creative Commons CC0 1.0 Universal license.
-- To view a copy of this license, visit:
-- https://github.com/frozen-signal/AY-3-8913-REVERSE-ENGINEERED/blob/master/LICENSE
--------------------------------------------------------------------------------

library std;
use std.textio.all;

package CAPTURE_CHECKS is
    type CLOCK_EDGE is record
        stamp : time;
        ordinal : natural;
    end record;
    type CLOCK_EDGES is array (positive range <>) of CLOCK_EDGE;
    procedure APPEND_EDGE(variable edges : inout CLOCK_EDGES; variable count : inout natural;
                          stamp : time; ordinal : natural);
    procedure NEXT_DATA(file source : text; variable row : inout line);
    procedure NEXT_FIELD(variable row : inout line; variable field : out character);
    procedure EXPECT(condition : boolean; detail : string; variable errors : inout natural);
end package;

package body CAPTURE_CHECKS is
    procedure APPEND_EDGE(variable edges : inout CLOCK_EDGES; variable count : inout natural;
                          stamp : time; ordinal : natural) is
    begin
        assert (count < edges'length) report "Too many transitions in a capture window" severity failure;
        count := (count + 1);
        edges(count) := (stamp, ordinal);
    end procedure;

    procedure NEXT_DATA(file source : text; variable row : inout line) is
    begin
        deallocate(row);
        while (not endfile(source)) loop
            readline(source, row);
            if (row.all'length > 0) then
                if (row.all(row.all'left) /= '#') then
                    return;
                end if;
            end if;
            deallocate(row);
        end loop;
    end procedure;

    procedure NEXT_FIELD(variable row : inout line; variable field : out character) is
    begin
        loop
            read(row, field);
            exit when ((field /= ' ') and (field /= HT));
        end loop;
    end procedure;

    procedure EXPECT(condition : boolean; detail : string; variable errors : inout natural) is
    begin
        if (not condition) then
            errors := (errors + 1);
            report "NEW FAILURE " & detail severity warning;
        end if;
    end procedure;
end package body;
