# AY-3-8913 RESET input buffer and clock divider

PAD_014 supplies active-low RESET on `U44`. The buffer makes
the high-true internal reset `R4`. PAD_015 supplies CLOCK on
`U67`. The clock circuit uses two phases to run a three-node
divider and decodes one `U58` window every eight input clocks.

## RESET input buffer

The accepted lead `accepted-padlead-path15418` reaches PAD_014.
Q3420 near that pad ties its gate and one channel terminal to
`U44` and its other terminal to VCC. The gate-tied load topology
fits GI's on-chip reset pull-up. Q3395 and Q3577 also touch
`U44`, with a gate and one channel terminal at GND. Q3395 is
on the arm to the reset receiver. Q3577 is on the arm to the
Q3420 pull-up. [Input-pad branch topology](input-pad-branches.md#chip-select-a8-a9-and-reset)
[Pad endpoints][pads] · [Accepted gate and channel connections][nets]
[GI RESET pin, PDF p. 3][gi]

The six-device buffer is below the A8/A9 address check on the
east side. It buffers both polarities of the input before
driving the long reset line.

| Node | Accepted switch paths | Settled result |
| --- | --- | --- |
| `U43` | Q146 sinks it on `U44`. Q1740 loads it from VCC. | High during RESET |
| `U42` | Q135 sinks it on `U43`. Q133 loads it. | Follows the physical RESET pin level |
| `R4` | Q145 connects it to GND on `U42`. Q148 connects it to VCC on `U43`. | High during RESET |

| RESET pin `U44` | `U43` | `U42` | `R4` |
| ---: | ---: | ---: | ---: |
| 0 | 1 | 0 | 1 |
| 1 | 0 | 1 | 0 |

`R4` reaches all eight DET.A receive cells and forces the receive
level low. Q22 inhibits address latch and Q1986 clears the
saved address match through `U245`. Q125 makes the register
write/reset control `U37` low. With the normal receive path
enabled, the register latches can take the zero level during
reset. The divider uses Q1749, Q1765 and Q1995 to connect
`U45`, `U50` and `U61` to VCC, respectively.
[Bus Control reset paths][bus] · [Example register reset in DET.B][mixer]

## Clock divider

```mermaid
flowchart LR
    RP["PAD_014 · active-low RESET"] --> RB["Reset buffer · R4"]
    CP["PAD_015 · CLOCK"] --> PH["Input buffer, startup latch and phases"]
    RB --> PH
    RB --> DIV["Divider storage · U45, U50, U61"]
    PH -->|"U51 samples, U47 transfers"| DIV
    DIV --> DECODE["One window in eight · U58"]
    DECODE --> SINK["Q1883/Q1891 · U57 drives Q1796"]
    DECODE --> PULL["Q1842 · sample pull-up"]
    DECODE --> RELEASE["Q1828/Q1819 · U56 clear release"]
    SINK --> OUTPUT["U54 · photo route to U109"]
    PULL --> OUTPUT
```

### Clock input and phase generator

The accepted lead `accepted-padlead-path112` enters PAD_015 on
`U67`. Its gates are Q3001/Q3004 in the input inverter and
Q2075 in the startup latch. The folded route from PAD_015 passes
the grounded-gate shunt Q3394. [CLOCK pad branch](input-pad-branches.md#bc1-bdir-and-clock)

Q2037 pulls the inverter output
`U68` low while `R4` is high. Q2035/Q2036 invert `U68` onto
`U69`. [Pad endpoints][pads] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

| Output | Ground switches, with control in parentheses | VCC load |
| --- | --- | --- |
| `U68` | Q3001 and Q3004 (`U67`), Q2037 (`R4`) | Q2038 |
| `U66` | Q2073 (`U73`), Q2075 (`U67`) | Q2074 |
| `U73` | Q2068 (`U66`), Q2067 (`R4`) | Q2039 |
| Transfer phase `U47` | Q2032 (`U66`), Q2034 (`U69`), Q2996 (`U51`) | Q2033 |
| Sample phase `U51` | Q2031 (`U68`), Q2991 (`U47`) | Q2029 |

Q2073 and Q2068 cross-couple `U66` and `U73`. Reset holds `U73`
low. After release, a high CLOCK level pulls `U66` low through
Q2075. Its low level releases Q2068, so `U73` can rise and keep
`U66` low through Q2073 on later clock lows. If RESET is released
while CLOCK is stably low and `U66` is high, both phases stay
low until that first high CLOCK level.

In normal operation `U51` is high during the high CLOCK level
and `U47` is high during the low CLOCK level. Q2991 and Q2996
give the phases mutual inhibition. With reset asserted the settled
levels are `U68 = 0`, `U69 = 1`, `U47 = 0`, and `U51 = 1`.
That leaves the sample switches on and the transfer switches off
while the first two storage nodes rise. Their sampled high levels
keep the third-bit feedback switch off, so Q1995 can set `U61`
high. The photo wiring establishes the inhibit paths. Phase
overlap at an edge and the first transfer after RESET release
depend on internal delays. [Devices](../netlist/catalogues/devices.json) and [nets][nets]

### A falling CLOCK near reset release

With CLOCK still high, Q2075 holds U66 low. If R4 releases Q2067
in time, Q2039 raises U73 and Q2073 keeps U66 low through the fall.
The phase gates can then raise U47 and the ring transfers from 11 to 10.
If CLOCK falls while reset still holds U73 low, Q2074 can raise U66
first. Q2032 then inhibits transfer through the remainder of that low
phase. The ring holds 11 until the following fall.

This one fall moves the first modeled D17 capture from clock 16 to
17, and the first digital high from clock 272 to 273. At noise period
one the original Channel A output crossed 1.5 V between clocks 273
and 274 at both tested release phases. The timing fits a common first
transfer. The order of the two inputs at the latch remains open.
[Two startup paths and eight measured starts](noise-start-after-reset.md)

### First two stages

Q1744/Q1745 invert the stored `U45` onto `U53`. Q1758/Q1759
invert stored `U50` onto `U49`. With `U51` high, the two pass
devices feed these inverted values to separate sense stages.

| Sample path enabled by `U51` | Sense and load devices | Sample result |
| --- | --- | --- |
| Q1830 passes `U53` to `U52` | Q1803 and Q1775 | `U72 = old U45` |
| Q1760 passes `U49` to `U48` | Q1753 and Q1754 | `U46 = old U50` |

When `U51` goes low the sample inputs hold their levels over
the next phase. Q1768/Q1767 invert `U72` onto `U64`. Q1961/Q1962
invert `U46` onto `U65`. When `U47` is high, Q3590 passes `U46`
back to `U45` and Q2982 passes `U64` back to `U50`. Thus the
update is `(U45, U50) ← (old U50, not old U45)`. Starting at
`11`, the ring visits `10`, `00` and `01` before returning to `11`.
[Clock trace in the DET.F analysis][det-f]

### Third stage and divide-by-eight decode

Q2986/Q1988 invert `U61` onto `U63`. Q1984/Q1983 invert
`U63` onto `U71` to recover the same logic level as `U61`.

- **Sample the third bit.** Q1925 and Q1936 can pull `U62` low
  on `U65` or `U64`, with Q1940 as the load. `U62` is high
  when the sampled `U46` and `U72` are both high, so Q3591
  copies `U71` to `U59`.
- **Write back its inverse.** Q1991 and Q2018 invert `U59`
  onto `U60`. Q2025 and Q2988 can pull `U70` low on `U46`
  or `U72`, with load Q2024. When both sampled values are
  low, `U70` goes high and Q2004 copies `U60` to `U61`.
  This toggles `U61` once in each four-state ring cycle.
- **Decode the window.** Q1911, Q1912 and Q2983 sink `U58`
  on `U63`, `U64` or `U65`. With load Q1921, the settled
  relation is `U58 = U61 && U72 && U46`.

The following rows show the settled sample phase starting from
the modeled reset state. `U61` is shown after any Q2004 update
in that row. `U47` then transfers the ring to the next row.

| Input-clock index | `U45 U50` | `U46 U72` | `U59` | `U61` | `U58` |
| ---: | :---: | :---: | ---: | ---: | ---: |
| 0 | 11 | 11 | 1 | 1 | 1 |
| 1 | 10 | 01 | 1 | 1 | 0 |
| 2 | 00 | 00 | 1 | 0 | 0 |
| 3 | 01 | 10 | 1 | 0 | 0 |
| 4 | 11 | 11 | 0 | 0 | 0 |
| 5 | 10 | 01 | 0 | 0 | 0 |
| 6 | 00 | 00 | 0 | 1 | 0 |
| 7 | 01 | 10 | 0 | 1 | 0 |
| 8 | 11 | 11 | 1 | 1 | 1 |

The switch check used the accepted pins of 69 devices, including
the reset buffer and pad pull-up. It checked both pin levels in
and out of reset, the two stable startup latch choices for CLOCK
low with reset released, and both prior `U59` values. The model
found windows at indices 0, 8, 16 and 24. Gate-tied VCC devices
serve as weak loads and isolated pass-gate inputs hold their
Boolean values between updates in this model. The window indices
are relative to the modeled state. [Devices](../netlist/catalogues/devices.json) and [nets][nets]

### Sample output and downstream clocks

The six devices are under **ANALYSIS DONE → Clock Divider →
Sample and clear-release outputs**. Q1883 and load Q1891 invert the
one-in-eight decode `U58` to `U57`. High `U57` turns on Q1796
and sinks `U54`. High `U58` enables the VCC path through Q1842
to `U54`. The same decode drives Q1828, which pulls `U56` low
against load Q1819.
[Accepted pins](../netlist/catalogues/devices.json)

| Device | Gate | T0 | T1 |
| --- | --- | --- | --- |
| Q1883 | U58 | U57 | GND |
| Q1891 | U57 | U57 | VCC |
| Q1796 | U57 | U54 | GND |
| Q1842 | U58 (former U55) | U54 | VCC |
| Q1828 | U58 (former U55) | U56 | GND |
| Q1819 | U56 | U56 | VCC |

#### Follow the outputs

In the Removed photo, Q1796's U54 stripe heads north, then turns
west near (14,109, 5,027). It meets the vertical stripe near
H 13,913 and reaches the contact near (13,859, 5,090). The Metal
runner from that contact heads south along the accepted
`review13-path16571` approach. The accepted junction near (13,913, 5,027) joins the U54 divider
branch to U109. Both names now resolve to the full sample conductor. U109 reaches DET.C.P7, the E01.P5 sample gates and F01.P3.
The F02 and F03 extensions have separate checks in the DET.F note.
 [Metal photo][metal] · [Removed photo][removed] · [DET.F sample branches][det-f]

At Q1819, the local U56 trace joins the load gate and T0.
The long route `review08-path15524` meets it at the Q1819 gate
near (14,334, 5,199). It reaches Q0428 in DET.C near
(6,665, 5,096). High U56 turns on Q0428 and pulls U149 low,
releasing the U149 feedback branch of the noise-period clear latch.
 [DET.C clear latch][det-c]

#### U58 drives the sample and release paths

The user confirmed that Q1842's gate and its U54 channel terminal
are separate at the approach near (14,327, 5,520). The gate stem
formerly called U55 is part of U58. It reaches the gates of Q1842,
Q1828 and Q1883, the tied gate and T0 of load Q1921, and T0 of
Q1911, Q1912 and Q2983. The analysis SVG labels the saved gate
branch U58 and keeps its original route geometry. U55 remains a
lookup alias.

During the decode window, high U58 enables Q1842 and Q1828.
Q1883 pulls U57 low and releases Q1796. With the pull-down
released, Q1842 supplies U54 from VCC. Q1828 pulls U56 low
directly from U58.
Between windows, Q1796 pulls U54 low and Q1819 raises U56.
These are settled switch levels.

| Phase | U58 | U57 | U54 | U56 | Effect at DET.C |
| --- | ---: | ---: | ---: | ---: | --- |
| Between sample windows | 0 | 1 | 0 | 1 | Q0428 holds U149 low. |
| Sample window | 1 | 0 | 1 | 0 | U109 samples equality. High U149 can hold clear after a match. |

The updated switch check found eight U54 windows in 64 divider
samples. The sample and release travel through different device
paths, so the relative edge arrival and pulse widths at DET.C
remain unresolved. High U56 removes the U149 hold
through Q0428. If U152 retains its low level, U134 can keep the
counter clear through Q0488. The timing of that second release
remains unknown.
[DET.C release feedback][det-c] · [Hardware Measurements](../AY-3-8913-functional-reference.md#remaining-timing-and-measurements)

## Check against the General Instrument datasheet

- **RESET.** PDF pp. 2–3 identify pin 21, an active-low reset
  that clears the registers, and its on-chip pull-up. The Q3420
  topology and the `R4` trace agree. The AY-3-8913 timing table
  and Fig. 8 give a minimum 5 µs reset pulse and 100 ns from
  reset release to the next bus command, with the bus controls
  inactive during reset.
- **CLOCK.** PDF pp. 2–3 place CLOCK on pin 20. The AY-3-8913
  table on p. 8 and Fig. 7 on p. 9 specify 1–2.5 MHz, 40–60%
  duty cycle, and rise and fall times of at most 50 ns.
- **Tone rate.** For positive period TP, the `U58` decode
  provides an opportunity every eight input clocks. The DET.E
  comparison and DET.F toggle use TP opportunities per output
  transition. Two transitions give a full cycle, so the ideal
  rate is CLOCK / (16 × TP), in agreement with GI's tone formula.
  This uses the settled U58-controlled sample path and the
  U54-to-U109 handoff described above.
- **Noise and envelope.** GI describes a divide by 16 before
  the programmed noise period and a divide by 256 before the
  envelope period. The trace here establishes the eight-clock
  window and its DET.C and tone-side handoffs. At R6 = one the measured noise spacing is 16 input clocks per
  shift. The first hidden capture still depends on how the clear and
  shift phases settle. [Warm-reset comparison](noise-start-after-reset.md)

[GI reset, clock, period and timing data, PDF pp. 2–5 and 8–9][gi]

## Drawing locations

The coverage shapes are in **ANALYSIS DONE** in original
Metal-photo pixels. The divider polygons follow the east-side
banks and the separate `U51` sample devices beside the output
driver.

| Group | Shape | H bounds | V bounds |
| --- | --- | --- | --- |
| RESET Input Buffer | Core | 13,882–14,485 | 3,732–4,214 |
| RESET Input Buffer | Pad pull-up Q3420 | 13,049–13,198 | 14,142–14,222 |
| Clock Divider | First two divider stages | 13,997–14,722 | 4,218–5,407 |
| Clock Divider | Sample and clear-release outputs | 13,992–14,377 | 5,037–5,827 |
| Clock Divider | Third stage and divide-by-eight decode | 13,997–14,801 | 5,831–6,693 |
| Clock Divider | Clock input and phase generator | 13,992–14,754 | 6,652–7,169 |

[Companion die map][svg] · [Die-coordinate lookup][guide]

[svg]: ../AY-3-8913-companion.svg
[guide]: ../netlist/README.md
[pads]: ../netlist/catalogues/nets.json
[nets]: ../netlist/catalogues/nets.json
[bus]: bus-control.md#address-latch-write-and-receive-controls
[mixer]: DET-B-mixer-enable.md#shared-controls-and-address-decode
[det-c]: DET-C-noise-period.md#match-and-clear

[det-f]: DET-F-tone-output-control.md#where-the-sample-phase-comes-from
[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg
[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
