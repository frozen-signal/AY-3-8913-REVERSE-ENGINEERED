# DET.D noise shift register

DET.D generates the shared noise bit on U167. The 17 stages run from
the output at D01 on the left to the feedback input at D17 on the right.
DET.C supplies the noise-step controls, and U167 goes to all three
DET.B noise gates. D01 and D04 feed the D17 END cell. During a settled
sample, D17 takes the XNOR of those two state bits. A reset that clears
the 17 state bits gives a one at D17 on the first complete shift.
[D17 circuit](#d17-re-extraction) · [Reset and first sample](#reset-and-the-first-sample)
[DET.C noise period](DET-C-noise-period.md) · [DET.B mixer paths](DET-B-mixer-enable.md#the-three-mixers-and-dac-banks)

## D01 REF

| Port | Accepted net | Role in the ordinary cell |
| --- | --- | --- |
| P1 | U250 | True state bit. Q0593 senses it and Q0513 connects it to C1 on P8. |
| P2 | U251 | Closes Q0606 between C1 and P4 during neighbor feedback. |
| P3 | U252 | Inverted state bit from Q0593 and VCC load Q0632. |
| P4 | U254 | Reaches the next cell's true state bit at its P1 counterpart. |
| P5 | R4 (U255) | High-true reset. Q0619 pulls C1 to ground. |
| P6 | U257 | Inverted bit from the next cell's P3. |
| P7 | U252 (also U258) | Local inverted bit returned to the cell on P9. Also drives Q0509 at D01. |
| P8 | U259 | Q0513 transfers C1 to P1 and closes the local loop. |
| P9 | U260 | Q0529 passes P7 to the C1 inverter input U256. |
| P10 | U261 | Q0548 passes P6 to U256. Also closes the Q0562 output feedback at D01. |
| P12 | NC | D03 alone uses this access to tap its C1 counterpart. |

```mermaid
flowchart LR
    P1["P1 · state bit"] --> I1["Q0593 / Q0632 · invert"] --> P3["P3 · inverted bit"]
    P3 ---|Metal strap| P7["P7"]
    P7 --- L["Q0529 · P9"] --- IN["U256"]
    P6["P6 · next inverted bit"] --- N["Q0548 · P10"] --- IN
    IN --> I2["Q0564 / Q0631 · invert"] --> C1["C1 · U253"]
    C1 --- T["Q0513 · P8"] --- P1
    C1 --- R["Q0606 · P2"] --- P4["P4 · next P1"]
    C1 --- Z["Q0619 · reset P5"] --- G["GND"]
```

D01–D16 each have a separate Metal strap between P3 and P7 near y5940.
In every ordinary cell, Metal bridges two contact windows. Removed shows
the separate stripes that run from the contacts to the inverse-state output
and the local hold switch. In D01 the strap joins U252 and its former
label U258. In D04 it joins U1069 and its former label U380.
Both former labels remain searchable. D17 closes the same part of its
holding loop on the continuous U274 strip. [Net and route catalogue](../netlist/catalogues/nets.json)

![Metal and Removed photo crops at the feedback return in each of the 17 noise stages.](figures/det-d-feedback-straps.jpg)

Paired crops from Sean Riddle’s [Metal][metal] and [Removed][removed]
photographs, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

With P8 and P9 high, Q0513 joins C1 to the local true bit, and Q0529
feeds its complement back through Q0564. With those switches open,
P10 lets C1 take the true level of the next cell. P6 supplies its
complement, which Q0564 inverts. P2 then lets this C1 hold the next
cell's existing P1 through Q0606 while that cell's own C1 takes a new
sample. Closing the local loop again copies the samples into their new
positions. This moves the bits from D17 toward D01. The transfer
description assumes the sampled values settle before the holding paths
close. [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json)

D01 uses Q0511 and load Q0662 to invert P3 again, yielding `U167 = P1`
at steady logic levels. Q0562 closes the feedback from U167 to D01.P1
on P10, replacing the holding path that an ordinary cell gets from
its left neighbor. D01.P1.B ends at the short lower gate lead near
(5399, 6292). The external output is U167 on B05.P6 and the gates of
Q0462, Q0463 and Q0464. [Metal photo][metal] · [DET.B mixer paths](DET-B-mixer-enable.md#the-three-mixers-and-dac-banks)

## Connections across the row

I checked the Metal and Removed views at all 16 gaps. P4 uses the short
Metal lead near y6292 from the left cell's lower pass switch to the
right cell's state-node gate. The P6 branch crosses near y6156, where
the exposed strip from the left cell's P10-controlled switch joins the
right cell's inverted-output stripe. The five shared controls cross
each gap in their own tracks. P8 and P9 run near y6007 and y6055. P10
uses the jog near y6175, then P2 and P5 run near y6360 and y6434.
[Metal photo][metal] · [Removed photo][removed]

| Left cell | Right cell | Frame x, approx. | Left P4 to right state bit | Left P6 to right inverted bit |
| --- | --- | ---: | --- | --- |
| D01 | D02 | 5656 | U254 | U257 |
| D02 | D03 | 5924 | U1054 | U1068 |
| D03 | D04 | 6192 | U1055 | U1069 |
| D04 | D05 | 6459 | U1056 | U1070 |
| D05 | D06 | 6726 | U1057 | U1071 |
| D06 | D07 | 6992 | U1058 | U1072 |
| D07 | D08 | 7260 | U1059 | U1073 |
| D08 | D09 | 7526 | U1060 | U1074 |
| D09 | D10 | 7794 | U1061 | U1075 |
| D10 | D11 | 8060 | U1062 | U1076 |
| D11 | D12 | 8326 | U1063 | U1077 |
| D12 | D13 | 8594 | U1064 | U1078 |
| D13 | D14 | 8862 | U1065 | U1079 |
| D14 | D15 | 9129 | U1066 | U1080 |
| D15 | D16 | 9396 | U1067 | U1081 |
| D16 | D17 END | 9663 | U1082 to Q0512 and the Q0591 gate at D17.P1. | U274 to the Q0591 left channel and Q0535 at D17.P3.B. |

D02–D16 each use P1.A and P3.B on the left, P4 and P6 on the right,
and two accesses for each shared control. Their extra P1.B and P3.A
accesses are marked NC. D04 uses the top P7 access for U1069, and D03
uses P12 for U376. The other ordinary repeats' P7 and P12 accesses have
NC marks. Those marks describe external access use. The local P3 to P7
straps still close the cells' holding loops. The geometry check found 240
attached and 61 explicit NC accesses across the 17 cells. [DET registry](../netlist/catalogues/circuits.json)

## D17 END and the feedback taps

### D17 re-extraction

D17 END was independently traced and integrated in **ACCEPTED NET**.
Both die photos were checked against the saved user artwork. All ten
sites have a gate and both channel terminals recorded. D01 REF describes
the ordinary stage. D17 END shows the feedback input and its own
connections. [Companion die map][svg] · [Metal photo][metal] · [Removed photo][removed]

| D17 access | Accepted net | Connection |
| --- | --- | --- |
| P1 | U1082 | The two lower trace pieces meet at Q0591's gate. Q0512's left terminal and D16.P4 share the net. |
| P2 | U251 through | The phase runner crosses the area with no local device tap. |
| P3.B | U274 | D16.P6 reaches Q0591's left terminal, Q0656 and Q0535. |
| P3.A | NC | The user confirmed that P3.B is the only U274 boundary crossing. The X marks the unused access. |
| P4, P6, P7 | No separate access | The next-cell leads end at this stage. The local inverted-state return from Q0591 reaches Q0535 on U274. |
| P5.A and P5.B | R4 | Both ends of the reset runner reach Q0622's gate. |
| P8.A and P8.B | U259 | Both ends reach Q0512's gate. |
| P9.A and P9.B | U260 | Both ends reach Q0535's gate. |
| P10.A and P10.B | U261 | Both ends reach Q0561's gate. |
| P11 | U272 | The separate upper-west continuation reaches Q0510's gate. The spare P11 marker was moved here. |
| P12 | NC | The existing explicit X marks the unused access. |

The through routes establish U255 as an alias of R4 and U157, U158
and U159 as aliases of U259, U260 and U261, respectively. U274 is
continuous across the D16–D17 gap in the Removed photo. The P10 runner
uses the separate Metal conductor just below it.

| Device | Gate | T0 | T1 |
| --- | --- | --- | --- |
| Q0510 | U272 | U1084 | GND |
| Q0512 | U259 | U1082 | U1086 |
| Q0535 | U260 | U274 | U1085 |
| Q0561 | U261 | U1085 | U1084 |
| Q0591 | U1082 | U274 | GND |
| Q0592 | U1085 | U1086 | GND |
| Q0622 | R4 | U1086 | GND |
| Q0640 | U1084 | U1084 | Vcc |
| Q0656 | U274 | U274 | Vcc |
| Q0661 | U1086 | U1086 | Vcc |

U272 drives Q0510 at the upper-west P11 entrance. Q0510 and load Q0640
invert it onto U1084. During P10, Q0561 passes U1084 to U1085. Q0592
and load Q0661 invert U1085 onto C1/U1086, giving C1 the same logic level
as U272. P8 connects C1 to the true state U1082. In hold, Q0591 and
load Q0656 make the inverted state U274, which Q0535 passes back on P9.

```mermaid
flowchart LR
    S["D03.C1 · U376"] --- T["Q0508 · gate U167"] --- FB["U272 · P11"]
    B["D04 inverted state · U1069"] --- N["Q0509 · gate U252"] --- FB
    FB --> FI["Q0510 / Q0640"]
    FI --> OUT["Inverted feedback · U1084"]
    OUT --- SAMPLE["Q0561 · P10"] --- IN["Sense input · U1085"]
    IN --> INV["Q0592 / Q0661"] --> C1["C1 · U1086"]
    C1 --- CAP["Q0512 · P8"] --- STATE["D17 true state · U1082"]
    STATE --> BITINV["Q0591 / Q0656"] --> P3["Inverted state · U274 · P3.B"]
    P3 --- HOLD["Q0535 · P9"] --- IN
    C1 --- RST["Q0622 · R4"] --- GND["GND"]
```

The black rectangle under **ANALYSIS DONE → DET.D → D17 END** follows
the D17 frame. Q0508 and Q0509 remain covered under **Feedback Taps**.
The U167 inverter, load and holding switch are under **Noise Output**.
The earlier D17 trace, port geometry and coverage rectangle are in
the reset archive. [Companion die map][svg]

### D01 and D04 feedback taps

- Q0508 passes D03.C1 on U376 when the true D01 bit U167 is high.
  The Removed view follows Q0508's left terminal near (6094, 5820)
  down to Q0515's right channel near (6103, 5984). During P10, D03
  inverts the D04 complement received at D03.P6, so D03.C1 is the
  true D04 bit. The P2 switch also connects it to D04's true state.
- Q0509 passes the D04 inverse on U1069 (also U380) when the D01 inverse
  on U252 (also U258) is high. D04's P7 tap and D03.P6 both reach that
  same D04 node. The straps stay separate from stage to stage.
- The two switches share U272. The Metal runner near y5887 carries
  it to the Q0510 gate in D17. During P10, Q0562 holds the D01 bit
  through U167. The interstage P2 switches hold the other true bits
  while C1 takes the next state's value.

[Metal photo][metal] · [Removed photo][removed] · [Accepted nets](../netlist/catalogues/nets.json)

When D01 is high, U272 takes D04's true bit. When D01 is low, U272
takes D04's inverted bit. U272 and the sampled D17.C1 are high when
the two bits match. The D03.C1 tap carries D04's bit during the sample
phase. In the settled hold phase it carries D03's own state.

| D01 | D04 | Selected switch | U272 | U1084 and U1085 | D17.C1 on P10 |
| ---: | ---: | --- | ---: | ---: | ---: |
| 0 | 0 | Q0509 | 1 | 0 | 1 |
| 0 | 1 | Q0509 | 0 | 1 | 0 |
| 1 | 0 | Q0508 | 0 | 1 | 0 |
| 1 | 1 | Q0508 | 1 | 0 | 1 |

### Reset and the first sample

R4 turns on Q0622 and the equivalent pull-downs in the first 16
stages. With P8 high during reset, each C1 is held low and the
P8 switches carry those lows to the true state nodes. The settled
word is `0x00000`, and U167 is low. When R4 falls with hold still
active, P9 returns each stage's own inverted bit to its sense
inverter. The stored zero holds until sampling begins.

On the first settled P10 sample after that reset, P8 and P9 are
open. The zero D01 bit enables Q0509 through U252. The inverted
D04 bit supplies `U272 = 1`. Q0510 pulls U1084 low, Q0561 passes
that low to U1085, and Q0661 raises C1 to one. In the other 16
stages, the C1 samples are zero. At the handoff, P8 copies C1 to
U1082, giving `0x10000`. P9 closes the local holding loop around
the new bit. The handoff model assumes C1 reaches the state node
before the P9 loop can restore the old bit. The injected one
takes 16 further shifts to reach D01. U167 first goes high on the
17th completed shift counted from the cleared state.

| Condition | R4 | DET.D controls in the settled model | Result |
| --- | ---: | --- | --- |
| Reset with hold active | 1 | P8/P9 high, P2/P10 low | C1 and the state bits clear to zero. |
| Hold after release | 0 | P8/P9 high, P2/P10 low | The zero word holds. |
| First sample | 0 | P8/P9 low, P2/P10 high | D17.C1 rises while the state bits hold. |
| First capture | 0 | P8/P9 high, P2/P10 low | D17 captures the one. |

The reset prediction assumes R4 stays high through a hold interval.
During a sample interval with P8 open, the R4 pull-down reaches
C1. D01 can still hold its prior bit through Q0562. The divider
model gives U109 high and U56 low during settled RESET, and R6
clears to zero. A zero count or an already-held clear gives the
DET.C clear state and the DET.D hold phase. The starting count
and clear state affect whether that hold occurs during a particular
reset. On release, U56 can remove the U149 hold while U152 still
holds low. U134 then stays high and can extend the hold interval.
The logic gives the first bit once the phases complete. At R6 = one the original output rose between clocks 273 and 274
at both tested release phases, using the 1.5 V crossing on A. The
replica captures its first one at D17 on clock 16 if the divider
accepts the adjacent fall, or 17 if it waits. Sixteen further shifts
put the first high at D01 on clock 272 or 273. Skipping the fall at
both phases fits their common output timing. The capture at Q0512 and
the order of the startup switches remain internal timing questions.
[Paired photos, clock counts and measured rises](noise-start-after-reset.md)
[Clock divider and RESET](reset-and-clock-divider.md#u58-drives-the-sample-and-release-paths) · [DET.C match and clear](DET-C-noise-period.md#match-and-clear) · [Deferred measurements](../AY-3-8913-functional-reference.md#remaining-timing-and-measurements)

## Clock and reset from the surrounding circuit

The table pairs each phase driver with its D17 approach. The older route
records use the east-end labels U157, U158 and U159. The accepted joins
give the current labels U259, U260 and U261.

| DET.D control | East-end conductor check | Driver or path |
| --- | --- | --- |
| P10 / U261 | U159 via near (10063, 6160), `review08-path130` | Q1771 pulls this low on DET.C P10/U134. Q1755 loads it from VCC and Q1790 provides a ground branch. |
| P2 / U251 | Accepted route to Q1772 and Q1816 | Q1772 pulls it low on U134. Q1816 connects it to U159 with its gate tied to U251. |
| P8 / U259 | U157 Metal bend near (10080, 6007), `review08-path126` | Q1756 loads it from VCC. Q1804 pulls it low on U159, and Q1770 pulls it low on U153. |
| P9 / U260 | U158 via near (10044, 6056), `review08-path127` | Q0398 pulls it low on U153. Q0441 connects it to U157 with its gate tied to U158. |
| P5 / R4 | R4 Metal at the Q0622 gate near (9843, 6435), `review13-path16572` | R4 is high during package reset. The ordinary Q0619 counterparts and D17 Q0622 pull C1 down. |

### Shift-Phase Drivers

The ten-device driver bank sits east of C05, above D17 END.
It is marked under **ANALYSIS DONE → DET.D**. The four routes
in the table enter DET.D at its east end. P5 comes separately
from the active-high reset R4. [Companion die map][svg] · [Metal photo][metal] · [Removed photo][removed] · [DET.A reset path](DET-A-address-check.md#shared-bus-controls-and-timing)

High U134 turns on Q1771 and Q1772, sinking P10 and P2. It also
sinks U153 through Q0430 west of DET.C. Low U159 and U153 release
both sinks on U157, so Q1756 can raise P8. Low U153 releases
the P9 sink Q0398 as well. Q0441 couples P9 to P8 when it
conducts, with its gate tied to P9.

When U134 falls, it releases the direct P10 and P2 sinks.
Load Q1755 can raise U159 while Q1790 provides a self-gated
path to ground. High U159 sinks P8 through Q1804. Q1816 can
couple P2 to U159 with its gate tied to P2. U153 has its own
load Q0507 and routes into the DET.C match/clear network.
[DET.C match and clear](DET-C-noise-period.md#how-the-programmed-period-stops-the-count) · [Device terminals](../netlist/catalogues/devices.json)

The settled model uses P8/P9 for hold and P2/P10 for sampling.
Q0441 couples P9 to P8, and Q1816 couples P2 to P10. The timing of
the handoff, the high levels through those devices and any overlap
between the phases remain hardware questions.

## Datasheet cross-check and digital model

GI describes a pseudo-random output with varying pulse widths on printed
page 5-19 and shows one source feeding all three mixers on page 5-20. The
chain and its U167 fan-out match those descriptions. Page 5-21 puts the
noise source after a divide by 16 and a divide by the five-bit period in
R6. That matches the division of work between DET.C's period comparator
and DET.D's shift controls. For `NP > 0`, the datasheet target is one
noise-step opportunity per `16 × NP` input clocks. The output bit can
hold its level across successive steps. The recorded period-one spacing is 16 clocks per shift.
The first internal shift still depends on the startup and clear phases. GI gives the external
active-low register reset on page 5-19. The sheet leaves the internal
noise taps, reset seed and sequence unspecified.
[GI datasheet, pp. 5-19 to 5-21][gi]

Number the settled true bits from D01 at bit 0 to D17 at bit 16.
A complete sample and capture gives this update.

```text
U167 = state[0]
next[16] = state[0] XNOR state[3]
next[15:0] = state[16:1]
```

The ideal switch check verified 40 device signatures in the accepted
netlist and both interstage routes across all 16 gaps. It treats the
gate-tied VCC devices as weak pull-ups and the selected pass gates
as transferring a settled logic level. Using the D01 circuit for
the ordinary stages and D17's own wiring for the end, it checked
hold, reset with hold active, and the P10/P8 update for all 131,072
prior words. From zero, the first words are `0x10000`, `0x18000` and
`0x1c000`. The cycle from zero contains 131,071 states. The all-ones
word is the remaining fixed point. [Searchable netlist](../netlist/README.md)

[svg]: ../AY-3-8913-companion.svg
[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
