# DET.F tone output and counter clear

DET.F turns each DET.E tone-period match into one change of the tone bit
and a clear pulse back to the counter. F01 is channel C, F02 is B, and
F03 is A. Their tone bits reach the three DET.B mixer gates. The clock
trace follows F01's sample input back to the divide-by-eight decoder
driven from PAD_015. [DET.E period counters][periods] · [DET.B mixer paths][mixer]

## F01 REF

| Port | Accepted net | Role |
| --- | --- | --- |
| P1 | U384 | Release phase. High turns on Q0726 to return the match latch to its holding state. |
| P2 | U255 | High-true reset. It acts through Q0759 and Q0760. The wider reset trace reaches R4. |
| P3 | U109 | Match-sample phase. High enables Q0736. In F01 it also drives the Q0708 inverter that generates P1. |
| P4 | U394 | High-true counter clear to E01.P6. Q0684 loads it and Q0700 pulls it low in the holding state. |
| P5 | U416 | High-true period match from E01.P7. Q0770 loads the shared compare runner. |
| P6 | U264 | Channel C tone bit. Q0701 loads it and Q0761 can pull it low. |

Q0699 and Q0702 cross-couple U386 and U387, with loads Q0685 and
Q0686. In the holding state U386 is high and U387 is low. A high
P5 turns on Q0771 and grounds U397. While P3 is high, Q0736 passes
that low to U386. U387 rises and holds U386 low through Q0699 even
if the comparator releases P5 after clear. Q0700 turns off, so
P4 rises to clear the DET.E counter. P1 later turns on Q0726 to
pull down U387. The latch returns to holding and P4 falls.
 [Devices](../netlist/catalogues/devices.json) and [nets][nets]

```mermaid
flowchart LR
    M["E01 match · P5 / U416"] --> D["Q0771 grounds U397"]
    D --> S["Q0736 passes low on P3"] --> L["Q0699 / Q0702 · U386 low, U387 high"]
    L --> CL["Q0700 releases P4 high"] --> E["Clear E01 counter"]
    L --> CHANGE["Select the tone toggle path"]
    P1["P1 · U384"] --> R["Q0726 pulls U387 low"] --> HOLD["Hold tone and release clear"]
```

### How one match flips the tone bit

Q0720 contains two switch windows with a shared center channel.
The accepted members Q0720.A and Q0720.B both use U386 at their
gates. Q3594 is a separate switch just above and to the right, near
(7969, 7235), controlled by U387. It is individually accepted outside
the F01 member list. The model thus uses the 19 reference envelopes
and Q3594, with 21 logical devices after the Q0720 split.
 [Devices](../netlist/catalogues/devices.json) and [nets][nets]

```mermaid
flowchart LR
    T["P6 / U264 · tone"] --> INV1["Q0775 / Q0687 · invert"] --> B["U381"]
    B --- A["Q0720.A · U386"] --- X["U388 · sampled inverse tone"]
    B --- H["Q0720.B · U386"] --- G["U396 · output pull-down gate"]
    X --> INV2["Q0735 / Q0688 · invert"] --> OLD["U382 · sampled true tone"]
    OLD --- Q["Q3594 · U387"] --- G
    G --> INV3["Q0761 / Q0701 · invert"] --> T
```

1. **Hold.** With U386 high, Q0720.B connects U381 to U396. Q0761
   and Q0775 then form the two inverters of the tone latch. Q0720.A
   sends U381 to U388 as well, so U388 follows the complement of
   the current tone and U382 follows the tone itself.
2. **Match.** U386 falls, opening both Q0720 switches. U388 holds
   its previous value, and Q3594 connects U382 to U396. The output
   inverter now sees the previous true tone and produces its
   complement on P6. The new P6 level can change U381. The open
   Q0720.A keeps that change from reloading U388 during this pulse.
3. **Release.** U387 falls and Q3594 opens. Both Q0720 switches
   close again. Q0720.B holds the new tone and Q0720.A updates the
   sample for the next match.

P2 drives the counter-clear side of the latch through Q0759. Q0760
pulls U388 up during reset, which puts U382 low through Q0735.
When Q3594 is enabled during reset, that zero turns Q0761 off and
P6 settles high. With P3 high and the cleared counter matching the
cleared period, Q0736 and Q0771 still sink U386 after P2 falls.
The match latch stays set through the rest of the open window.
The digital match latch starts in this state to reproduce the first tone edge.

A reset asserted or released across a phase change needs
the analog timing of P1, U387 and the pass switches to locate the
first transition. [Devices](../netlist/catalogues/devices.json) and [nets][nets] · [R4 reset distribution][noise]

## F02 and F03

The local traces confirm the F01/Q0720 terminal order in both cells. The west member A and east member B share their gate wire. The center stripe connects A.T1 to B.T0. Each cell has four separate local conductors.

| Cell and site | Both gates | West channel A.T0 | Center A.T1 / B.T0 | East channel B.T1 |
| --- | --- | --- | --- | --- |
| F02 Q0933 | U1124 | U1125 | U1126 | U1127 |
| F03 Q1117 | U1128 | U1129 | U1130 | U1131 |

In F02, Q0908’s west channel and Q0933’s east channel share the diffusion to (7960, 8960). The contact feeds Q0968’s gate. In F03 the saved markers identify Q1452’s west channel, Q1117’s east channel and Q1155’s gate. The Removed photo shows the common diffusion reaching (7960, 10336), and Metal shows the lead continuing east into Q1155’s gate. The dashed line in the figure shows the branch added during review. [Both cells on Metal and Removed with the saved traces](figures/f02-f03-double-nmos-traces.png)

I compared the switch windows and their channel returns in both die
views. Q0933 and Q1117 have the same two windows and the same center
strip as Q0720. The separate sample-transfer switch is Q0908 in F02
and Q1452 in F03. Their horizontal Metal approaches come from the
Q0904 and Q1105 positions, the counterparts of the U387 branch at
Q0699. The small Q0888 and Q1091 rectangles cover only part of the
upper load position. Each photo shows the load continuing to its
contact below the rectangle. These are physical correspondences
for the circuit model. [Metal photo][metal] · [Removed photo][removed] · [Device inventory](../netlist/catalogues/devices.json)

| Circuit position | F01 | F02 | F03 |
| --- | --- | --- | --- |
| Clear load and pull-down | Q0684 / Q0700 | Q0887 / Q0906 | Q1087 / Q1107 |
| Match latch loads | Q0685 / Q0686 | Q0890 / Q0889 | Q1088 / Q1090 |
| Match latch pull-downs | Q0699 / Q0702 | Q0904 / Q0914 | Q1105 / Q1111 |
| Phase release and period-match switch | Q0726 / Q0736 | Q0938 / Q0946 | Q1122 / Q1133 |
| Reset switches | Q0759 / Q0760 | Q0967 / Q0969 | Q1153 / Q1154 |
| Match runner load and sense pull-down | Q0770 / Q0771 | Q0990 / Q0991 | Q1168 / Q1173 |
| Tone and complement loads | Q0701 / Q0687 | Q0910 / Q0888 | Q1110 / Q1091 |
| Tone and complement pull-downs | Q0761 / Q0775 | Q0968 / Q0994 | Q1155 / Q1180 |
| Sample inverter load and pull-down | Q0688 / Q0735 | Q0891 / Q0944 | Q1089 / Q1132 |
| Hold pair and separate sample transfer | Q0720 / Q3594 | Q0933 / Q0908 | Q1117 / Q1452 |

All 18 accesses meet their recorded route on the current SVG. The
two west-facing controls use separate vertical runs. P1's U384
branch meets F01 near (7528, 7516) and has its own side branches into
Q0938 and Q1122 below. P2's U255 turns into Q0967 near (7512, 8962)
and drops into Q1153 from the F03 west access near (7545, 10243).
The match Metal runs immediately below each wide ground rail.
The tone outputs turn out of the cells below those match lines.
 [Metal photo][metal]

| Port | F01, tone C | F02, tone B | F03, tone A |
| --- | --- | --- | --- |
| P1 | U384 to Q0726 · review18-path218 | U384 to Q0938 · review18-path213 | U384 to Q1122 · review18-path214 |
| P2 | U255 to Q0759/Q0760 · review18-path259 | U255 to Q0967/Q0969 · review25-path883 | U255 to Q1153/Q1154 · review13-path16554 |
| P3 | U109 at Q0736 and E01.P5 · review18-path215 | U764 (formerly U966) at Q0946 and west E02.P5 · review25-path879 | U764 at Q1133 and external Q1106 · review25-path885 (formerly U971) |
| P4 | U394 to E01.P6 · review18-path234 | U967 from clear load Q0887 to E02.P6 · review25-path880 | U969 from clear load Q1087 to E03.P6 · review25-path886 |
| P5 | U416 from E01.P7 to Q0770/Q0771 · review18-path295 | U968 from E02.P7 to Q0990/Q0991 · review25-path881 | U970 from E03.P7 to Q1168/Q1173 · review25-path887 |
| P6 | U264 to mixer Q0692 · review25-path884 and review11-path16527 | U263 to mixer Q0703 · review25-path882 and review11-path16526 | U262 to mixer Q0718 · review11-path16525 |

F02's output joins the longer U263 run on the south branch near
(7582, 9345). F03's U262 route continues west from the bottom
Q1180 gate approach through its turn near (7538, 10617). The
channel names follow these independent mixer connections.
[Metal photo][metal] · [DET.B mixer paths][mixer]

## Which tone edge follows a live R0 write?

A and C were running together at period 112. Only A received a new
period, 160. At count 112, A can either toggle alongside C or count
48 more increments before toggling. Each increment takes eight AY
clocks, so the two outcomes differ by 384 clocks. Both outcomes use
period 160 on the following full A cycle.
[Three changed R0 bits](DET-E-tone-and-envelope-periods.md#the-three-bits-in-a-live-r0-write)

Two paths meet at F03. On the **write path**, a changed period bit can
pull the shared E03.P7/F03.P5 line (U970) low and remove the old
equality. On the **clock path**, the divide-by-eight sample phase reaches
F03.P3 on U764. At the west end of the match line Q1168 is the load
and Q1173 senses a high match. While P3 is high, Q1133 passes the low
from the sense stage into the Q1105/Q1111 feedback pair. Once that
pair holds the match, a change on U970 can no longer cancel this
toggle. F03.P4/U969 clears the count, and F03.P6/U262 carries the
tone to the A mixer. Q1122 releases the latch on the other phase.
F01 supplies the accepted internal pin assignments. The photographs
supply the F03 device correspondence, and F03's five signal routes
in this account have accepted frame bindings (P1, P3, P4, P5 and P6).
[F01 and F03 device table](#f02-and-f03) · [Paired photographs](figures/tone-write-match-photos.png) · [Sample phase](#where-the-sample-phase-comes-from)

If a mismatch disables the sense path before the feedback pair has
set, A waits for 160. If the pair sets while it can still sense 112,
A takes the old edge. The latch can set during the open sample window.

![Simulated Channel A edges for two write leads, alongside unchanged Channel C.](figures/matched-period-tone-reference.png)

The horizontal axis counts AY clocks from the reference C rise. At a 150 MHz fabric clock, moving WRITE from one to two host ticks before the target shifts the simulated A edge by 384 AY clocks in this example. A host tick here is about 69.84 ns.

### The working model for a running R0 write

The tone comparator can retain the old equality while a fine-period WRITE is changing one or more bits. The replica evaluates the bit changes and the match latch in parallel. The paths through different bits can take different times. The chosen delays reproduce many boundary outcomes, but individual internal propagation times are unknown. The subsequent full cycle uses the new period in either case. [Changing R0 at a running tone match](../AY-3-8913-functional-reference.md#changing-r0-at-a-running-tone-match) · [Tone match model](../../VHDL/TONE_MATCH_PARALLEL.vhdl)

## Where the sample phase comes from

PAD_015 on U67 reaches the gates of Q2075, Q3001 and Q3004.
Its control of the master clock phase pair identifies the clock
input in the circuit, corresponding to AY-3-8913 package pin 20.
Q3001/Q3004 invert U67 onto U68 when R4 is released, and Q2035
inverts U68 onto U69. Q2073 and Q2068 form the startup latch.
After U67 takes U66 low through Q2075, U73 holds U66 low. The
mutually inhibiting U47 and U51 phases can then alternate. In
the settled switch model U47 is active during the low input
phase and U51 during the high phase. [Pad endpoints](../netlist/catalogues/nets.json) · [Devices](../netlist/catalogues/devices.json) and [nets][nets] · [GI clock pin, p. 5-19][gi]

R4 opens VCC paths to U45, U50 and U61 through Q1749, Q1765 and
Q1995 respectively. The divider model starts from those high bits.

| Divider operation | Devices and result |
| --- | --- |
| Sample the first two bits | U51 closes Q1760 and Q1830. The inverter paths give U46 the old U50 and U72 the old U45. U64 is the complement of U72. |
| Advance the four-state sequence | U47 closes Q3590 and Q2982. New U45 takes U46 and new U50 takes U64. The sequence from reset is 11, 10, 00, 01, then 11. |
| Toggle the third bit once per four ticks | U62 is high with U46 and U72 both high. Q3591 then samples U61 through its noninverting U71 branch onto U59. When both U46 and U72 are low, U70 enables Q2004 to write the inverted sample U60 back to U61. |
| Decode one sample window per eight input clocks | Q1911, Q1912 and Q2983 sink U58 on U63, U64 and U65 respectively. These are the complements of U61, U72 and U46. U58 goes high for one of the eight states. |

The connection from that decoder to DET.F is at Q1796. Q1883 and
load Q1891 invert U58 to U57. High U57 lets Q1796 sink U54.
Q1842 switches VCC to U54 on U58, the decode that also drives
Q1883. The former label U55 refers to the Q1842 and Q1828 gate
branch of U58. In the Removed photo, Q1796's right channel
follows the stripe north and turns west near (14109, 5027).
It meets the U109 vertical stripe near (13913, 5027). That
stripe turns into the via near (13859, 5090), where the Metal
lead runs south toward DET.E. The accepted branch joins U54 to U109
at (13913, 5027). Either name now finds the two divider terminals and
the downstream sample gates.
The timing between the sample and release edges on the die remains unknown.
[Clock divider output stage](reset-and-clock-divider.md#sample-output-and-downstream-clocks) · [Metal photo][metal] · [Removed photo][removed] · [Hardware Measurements](../AY-3-8913-functional-reference.md#remaining-timing-and-measurements)

The east-side phase bus also extends from E01 to the lower tone
rows. The E01.P5.B Removed stripe meets the via near
(13555, 7350). Its Metal runner descends through the E02 branch near
(13552, 8730) to the E03 branch near (13552, 10106). Both lower
branches use U764 in the catalogue. The accepted junction at
(8,105, 10,123) connects the west end of E03 to F03.P3. The
former U971 branch is now an alias of U764.

F02.P3 reaches the E02 sample-phase line on U764. The former west label U966 identifies the same conductor. At E02-09.P5 it drives the gates of Q2301, Q2287 and Q2296. [Three gate contacts](figures/e02-09-p5-gates.png)
U109 also uses the existing lead to DET.C.P7. [Metal photo][metal] · [Removed photo][removed] · [DET.E phase routes][periods] · [DET.C analysis][noisetimer]

## Datasheet cross-check and VHDL model

GI gives the full tone square-wave frequency as the input clock
divided by 16 and by the programmed 12-bit tone period. The die
trace accounts for the factor of 16. The decoded sample window
occurs every eight input clocks. DET.E and DET.F give one tone
transition per matched positive period, and two transitions form
a full cycle. For positive TP the steady-state model therefore
gives 8 × TP input clocks between consecutive flips and 16 × TP
between successive rising edges. [GI tone period control, p. 5-21][gi]

For VHDL, a qualified period match can invert the held tone bit
and clear the corresponding DET.E count in the same update. The
held tone bit feeds the digital mixer with the polarity on P6.
The ideal switch check exercised both toggle directions, no-match
holding, and the enabled reset branch. The divider model produced
one decode window every eight input clocks, and the combined
model checked the output spacing for positive periods 1, 2, 3, 17,
255 and 4095. The tests assume P3 charges in each U58 window and
clear settles before the count resumes. Channel A exhibits a falling edge followed by a rising edge at period zero, both after a live WRITE and after reset. Starting the digital match latch set during reset reproduces both edge directions. The first internal edge relative to package reset and the exact match-pulse timing remain open.

The shared U109 route alone leaves the DET.D shift cadence
to be checked through its own controls.

[nets]: ../netlist/catalogues/nets.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg
[periods]: DET-E-tone-and-envelope-periods.md
[noisetimer]: DET-C-noise-period.md
[noise]: DET-D-noise-generator.md#clock-and-reset-from-the-surrounding-circuit
[mixer]: DET-B-mixer-enable.md#the-three-mixers-and-dac-banks
[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
