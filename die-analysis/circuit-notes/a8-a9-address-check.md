# AY-3-8913 A8/A9 address check

A8 and the active-low A9 pin contribute two of the six conditions
on `UPPER_ADDR_MATCH` (`U38`). On this die, the match requires a
high A8 pin, a low A9 pin, and DA7–DA4 all low. The address latch
saves the result for later reads and writes.

## Die footprint and input pads

The nine-device bank sits against the lower-right edge of the
Bus Control Decoder. Its stepped polygon on **ANALYSIS DONE**
covers Q69–Q76 and Q122, within H 13,908–14,668 and V 2,854–3,406
in original Metal-photo pixels.

Q122 is the long upright device at the right edge. Q69 is its
load, above it. Q70 has the longer horizontal channel near the
middle, Q74 and Q75 are side by side near the bottom, and the
upright Q76 is at the west edge of the bank. These landmarks
identify the same layout in Metal and Removed.
[Companion die map][svg] · [Metal photo][metal] · [Removed photo][removed]

| Signal | AY-3-8913 package pin | Accepted die path | Local gate |
| --- | ---: | --- | --- |
| A8 | 23 | PAD_012 on `U41` via `accepted-padlead-path72` | Q70 |
| A9, shown with an overbar in the pinout | 22 | PAD_013 on `U40` via `accepted-padlead-path71` | Q122 |

The physical pad bindings come from the accepted pad record. The
signal names follow the logic described below, and the package
pin numbers come from General Instrument's pinout. Promotion 40
also records symbolic leads from the photographed pad
wiring to the two pad faces. [Pad connections][pads]
 [GI pinout, PDF p. 2][gi]

Near PAD_012, Q2646 ties its gate and one channel terminal to
`U41`, with the other channel terminal on VCC. Near PAD_013,
Q2886 ties its gate and one terminal to `U40`, with the other
terminal on GND. These paths agree with GI's stated A8 pull-up
and A9 pull-down. Each pin also connects to two grounded-gate
devices (Q2543/Q3229 on `U41` and Q2878/Q3349 on `U40`). The
shunts sit on separate folded arms from each pad. The bias devices
are on the outer arms. [Input-pad branch topology](input-pad-branches.md#chip-select-a8-a9-and-reset) · [Devices](../netlist/catalogues/devices.json) and [nets][nets] · [GI pin functions, PDF p. 2][gi]

## Local mismatch branches

Each branch sinks the shared match line when its pin has the
wrong level. The table uses the accepted gate and unordered
channel connections. The settled switch interpretation treats
a device from the driven node to VCC with its gate on that node
as a load.

| Device | Gate | Channel pair | Effect |
| --- | --- | --- | --- |
| Q70 | `U41` | `U378` / GND | Pulls the A8 mismatch low when A8 is high. |
| Q71 | `U378` | `U378` / VCC | Loads `U378` so it rises when A8 is low. |
| Q74 | `U378` | `U38` / GND | Sinks the match line on an A8 mismatch. |
| Q122 | `U40` | `U377` / GND | Grounds the first A9 buffer node when the A9 pin is high. |
| Q69 | `U377` | `U377` / VCC | Loads `U377`, the inverted A9 pin level. |
| Q73 | `U377` | `U39` / GND | Sinks `U39` when the A9 pin is low. |
| Q72 | `U39` | `U39` / VCC | Loads `U39` so it follows the A9 pin after two inversions. |
| Q75 | `U39` | `U38` / GND | Sinks the match line when the A9 pin is high. |
| Q76 | `U38` | `U38` / VCC | Loads the common match line. |

The A8 mismatch on `U378` is high for a low pin. The A9
mismatch on `U39` is high for a high pin. Q74 and Q75 have
parallel pull-down paths, so either one can veto the match.

## The shared match line

The four upper DA cells add four more pull-downs to the same
`U38` load. Each cell taps its first pad-sense inverter and
inverts it again to recover the pad polarity. A high at any of
these four pads therefore grounds `U38`.

| Data bit | Cell and pad | Pad net | Inverted sense → restored level | Sink on `U38` |
| --- | --- | --- | --- | --- |
| DA4 | DA02, PAD_003 | `U281` | `U276` → `U280` | Q3593 |
| DA5 | DA03, PAD_004 | `U296` | `U302` → `U294` | Q0225 |
| DA6 | DA04, PAD_005 | `U309` | `U303` → `U305` | Q0226 |
| DA7 | DA05, PAD_006 | `U319` | `U320` → `U322` | Q119 |

These taps see pad levels before DET.A's receive controls gate
the recovered data onto the internal bus. DA01, DA06, DA07 and
DA08 supply the register-number bits DA3–DA0 during address
latch. [DET.A pad map and address branches][da]

Here `A9_PIN` is the electrical level at the package pin marked
with the A9 overbar.

```text
A8_MISMATCH (U378) = !A8_PIN
A9_MISMATCH (U39)  = A9_PIN
UPPER_ADDR_MATCH   = A8_PIN && !A9_PIN && !(DA7 || DA6 || DA5 || DA4)
```

| A9 pin | A8 pin | `U38` when DA7–DA4 are all low | `U38` when any of DA7–DA4 is high |
| ---: | ---: | ---: | ---: |
| 0 | 0 | 0 | 0 |
| 0 | 1 | 1 | 0 |
| 1 | 0 | 0 | 0 |
| 1 | 1 | 0 | 0 |

```mermaid
flowchart LR
    A8["A8 pin · U41"] --> M8["Q70/Q71 · U378"] --> P8["Q74"]
    A9["A9 pin · U40"] --> M9["Q122/Q69/Q73/Q72 · U39"] --> P9["Q75"]
    DA["DA7–DA4 pad senses"] --> PD["Q119/Q0226/Q0225/Q3593"]
    P8 --> MATCH["U38 · Q76 load"]
    P9 --> MATCH
    PD --> MATCH
    MATCH --> L["Address-match latch"] --> N7["N7 · saved mismatch"]
    N7 --> BUS["Read and write qualification"]
```

## Saving the result

1. Q2001 and load Q1992 invert `U38` onto `U243`. High `U243`
   is a live upper-address mismatch.
2. During LATCH ADDRESS, `N11` goes high, Q85 drives `U29` low,
   and Q1989/Q1987 let `U240` rise. Q1990 then passes `U243`
   onto `U244`. Q2027 with Q2026 inverts `U244` onto `U245`,
   and Q1982 with Q2028 inverts `U245` onto `N7`.
3. When LATCH ADDRESS ends, `U240` goes low and Q1990 turns off.
   High `U29` turns on Q1985, feeding `N7` back to `U244`.
   The saved mismatch then persists as DA changes for data
   transfers.
4. High `N7` turns on Q08 and Q11 to inhibit the Decoder's read
   and write requests (`N5` and `U32`). Active-low chip select on
   PAD_011 supplies its own qualification through `U31`.

Q1986 on `R4` and Q2030 on `U31` both pull against the load on
`U245`. Reset also inhibits `N11` and closes the sampling gate.
The first held READ after warm reset left DA released. Across an
ordinary /CS pulse the last address still qualified both READ and WRITE.
Q2030 has to overcome Q2026 and drive the feedback loop past its
switching point to overwrite that address match. The loaded Chip Select
driver can leave it below that point.
[Q1985 trace and replay](register-address-latch-decoder.md#what-survives-ordinary-chip-select-reselection) · [Accepted net catalogue][nets]

## Verification against General Instrument

The accepted switch connections give exactly one match among the
64 binary combinations of the six upper address inputs. In GI's
order, A9 pin, A8 pin, DA7–DA4, the match is **0 1 0 0 0 0**.
This agrees with the register-array table on printed p. 5-19
(PDF p. 3). GI describes the standard DA7–DA4 pattern as zero
and allows factory mask variants of those four data-address bits.
The result here is for the extracted die.
[GI register array and chip select, PDF p. 3][gi]

A separate switch check evaluated 128 combinations of BDIR, BC1,
the live match, the previous `N7` state, `R4`, and the two sides of the U31 join
using the accepted latch and command-bank devices. It confirmed
transparent sampling in address mode with reset and `U31` released,
feedback hold afterwards, and read/write inhibition when the stored mismatch is high. This
accounts for GI's description of repeated accesses using a saved
address. The voltage levels and propagation times of the input
bias and latch circuitry still need quantitative evidence.

[svg]: ../AY-3-8913-companion.svg
[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg
[pads]: ../netlist/catalogues/nets.json
[nets]: ../netlist/catalogues/nets.json
[da]: DET-A-address-check.md

[bus]: bus-control.md#address-latch-write-and-receive-controls

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
