# AY-3-8913 Bus Control

The Decoder turns BDIR and BC1 into three requests. `N5` starts
the Read-Enable Delay, which controls when the DA pads can drive
read data. `N11` opens the address latches and `U32` enables writes
to the selected register.

## Location on the die

The **Bus Control** group under **ANALYSIS DONE** marks four
subcircuits. The Decoder and the main bus driver banks sit in the
upper-right corner. The table gives their outer bounds in original
Metal-photo pixels.

| Subcircuit | H | V | Locator |
| --- | --- | --- | --- |
| Decoder command bank | 12,250–14,600 | 1,520–3,230 | Stepped outline inward from PAD_008 and PAD_009. |
| Decoder address-latch output buffers | 11,987–12,140 | 3,086–3,670 | Q84/Q85 above Q131/Q132, west of the command rows. |
| Read-Enable Delay | 10,924–11,733 | 1,523–2,779 | Just to the right of DA05, around CAP01. |
| Receive/Readback | 10,579–11,976 | 2,870–3,906 | Stepped main bank with a separate Q123 outline to the west. |
| Receive/Readback upper DA clamps | 10,066–12,295 | 4,660–6,745 | Device envelopes east of C05 and D17 END. |
| Write/Reset | 10,710–11,203 | 3,233–3,886 | Stepped bank just west of the receive drivers. |

The BC1 buffers sit at the upper left of the command bank, the
BDIR buffers at the upper right, and the chip-select circuit starts
below the BDIR buffers. The three command rows run horizontally near
the bottom. In the Removed photo, the row channels and crossing gate
strips stand out below the upper buffer banks. Use the strip and
contact shapes to match landmarks between the views.
[Companion die map][svg] · [Die-coordinate lookup][lookup]

The outline steps around the A8/A9 input check at Q69–Q76 and Q122.
The upper step covers the chip-select load Q68, and the lower step
follows the command rows. The address-check devices contribute to
`U38`, which the address latch uses to produce the saved mismatch
`N7`. That signal qualifies the Decoder read and write requests.
[DET.A upper-address check][da-address]

## Decoder

### Inputs and buffering

| Signal | Die evidence | Role |
| --- | --- | --- |
| BC1, package pin 3 | PAD_008 through the folded input path to `N12` at Q14 and Q27 | When high, selects read with BDIR low and address latch with BDIR high. |
| BDIR, package pin 2 | `U20` at Q56 and Q57. The accepted SVG route `review03-path52` enters the PAD_009 face at H 15,455.86, V 3,924.22. | Distinguishes the two commands that take input on DA from inactive and read. |
| Active-low chip select, package pin 24 | PAD_011 to `U22` at Q60 | The local circuit drives `U31`, which inhibits write and DA pad drive when high. |
| Active-low RESET, package pin 21 | PAD_014 to `U44` | Q146/Q1740 produce `U43`, Q135/Q133 invert it onto `U42`, and Q145/Q148 deliver high-true reset on `R4`. |
| Saved high-address mismatch | `N7` from the select latch near Q1982 and Q2028 | High inhibits read and write. |

The PAD_008 photo trace reaches the common gate metal through the
contact near H 12,999, V 1,595. The BC1 and BDIR names follow from
the polarities and destinations of the three decoded requests.
Their drawing captions carry question marks pending independent
package-bond confirmation.
 [GI pinout, PDF p. 2][gi]

The folded routes and grounded-gate shunts on BC1 and BDIR share
the perimeter with the Chip Select pull-down Q2366 and its two
shunts. [Input-pad branch analysis](input-pad-branches.md)

The table gives the settled switch interpretation of the accepted
gate and channel assignments. A VCC device with its gate tied to
the driven node serves as a load in this model.

| Output | Driving devices | Settled level |
| --- | --- | --- |
| `N13` | Q14 pulls down on `N12`. Q28 loads `N13`. | Inverted BC1 |
| `N8` | Q27 pulls down on `N12`. Q29 pulls up on `N13`. | Inverted BC1 |
| `N10`, then `U10` | Q12/Q20 invert `N8` onto `N10`. Q48/Q47 invert `N10` onto `U10`. | `U10` is inverted BC1 |
| `U09` and `U08` | Q21/Q46 invert `N13` onto `U09`. Q42 pulls `U08` down on `N13` and Q45 pulls it up on `U09`. | Both follow BC1 |
| `U11`, then `U07` | Q40/Q44 invert `U08`. Q41/Q43 invert `U11`. | `U07` follows BC1 |
| `U17` and `U16` | Q57 pulls `U17` down on `U20` with load Q59. Q56 pulls `U16` down on `U20` and Q58 pulls it up on `U17`. | Both are inverted BDIR |
| `U15` and `N9` | Q51/Q50 invert `U17` onto `U15`. Q18 pulls `N9` down on `U17` and Q19 pulls it up on `U15`. | Both follow BDIR |
| `U19`, then `U18` | Q53/Q55 invert `U16`. Q52/Q54 invert `U19`. | `U18` is inverted BDIR |
| `U13`, then `U14` | Q17/Q98 invert `N9`. Q49/Q97 invert `U13`. | `U14` follows BDIR |

The logic copies reach separate transistor gates. For example,
`U16` and `U18` agree after settling, and their separate paths can
switch at different times. [Devices](../netlist/catalogues/devices.json) and [nets][nets]

### Three command rows

Each row has a VCC load and parallel switches to GND. Any high
pull-down gate makes the row output low. The loads form a column
near H 13,700.

| Row, top to bottom | Approx. V | Ground branches from left to right, with gate nets | VCC load |
| --- | ---: | --- | --- |
| Read request, `N5` | 2,992 | Q08 `N7`, Q09 `N8`, Q10 `N9` | Q77 |
| Address-latch request, `N11` | 3,076 | Q22 `R4`, Q23 `U10`, Q13 `N8`, Q24 `U18`, Q25 `U16` | Q26 |
| Qualified write, `U32` | 3,155 | Q11 `N7`, Q81 `U31`, Q82 `U07`, Q83 `U08`, Q80 `U18`, Q79 `U16` | Q78 |

Substituting the settled input-buffer levels gives these relations.

```text
N5  = !BDIR &&  BC1 && !N7
N11 =  BDIR &&  BC1 && !R4
U32 =  BDIR && !BC1 && !N7 && !U31
```

```mermaid
flowchart LR
    PINS["BDIR and BC1"] --> BUFFERS["Input buffers"]
    BUFFERS --> RD["Read NOR · N5"]
    BUFFERS --> LA["Latch-address NOR · N11"]
    BUFFERS --> WR["Write NOR · U32"]
    MISS["Saved address miss · N7"] --> RD
    MISS --> WR
    RESET["Reset active · R4"] --> LA
    RESET --> GATE["Write/reset control · U37"]
    SELECT["Chip select · U22"] --> INHIBIT["Pad inhibit · U31"]
    INHIBIT --> WR
    INHIBIT --> OE["DA pad drive"]
    RD --> DELAY["Read-Enable Delay · CAP01 and U1087"]
    DELAY --> OE
    LA --> LATBUF["Address-latch output buffers"]
    LATBUF -->|"U29"| LATCH["Address feedback and input enable · U240"]
    LATBUF -->|"U30"| PRECHARGE["Register qualification and precharge"]
    WR --> GATE
```

### Chip select and the two effects of U31

Q60 and load Q67 invert `U22` onto `U21`. With the chip selected
(`U22` low), high `U21` turns on Q61 to pull `U31` low. It also
turns on Q65/Q66 to pull `U23` low, turning off the Q62 pull-up.
With the chip deselected, Q61 and Q65/Q66 release their nodes.
Load Q68 charges `U23` and turns on Q62 to raise `U31`. As `U31`
rises, Q64 pulls down on `U23` to limit the charging path. Q63.A and Q63.B each tie their gate and
one channel terminal to `U31` and their other terminal to GND.

High `U31` inhibits `U32` through Q81 and disables the eight DET.A
pad drivers at P2. U31 also drives Q2030 at the address latch. This
pull-down competes with Q2026 on U245. Its effect on N7 depends on
the voltage delivered by the Chip Select driver.
High TEST IN on PAD_019 turns on Q34 and lowers U05. This weakens
both the Q36 pull-down and the Q39 pull-up on U31. Whether this
changes the logic state of U31 depends on device strengths and
thresholds. [Test input bias](test-pins-circuits.md#what-changes-on-u31) · [DET.A pad controls][da]

### Address-latch, write and receive controls

#### Address-latch output buffers

`N11` drives two loaded inverters. Q84 pulls `U30` to GND
and Q85 pulls `U29` to GND. Their VCC loads Q131 and Q132
each tie their gate to the output they load.

| Output | Pull-down on `N11` | Gate-tied VCC load | Accepted downstream gates |
| --- | --- | --- | --- |
| `U30` | Q84 | Q131 | Q1820 and Q2020 |
| `U29` | Q85 | Q132 | Q1840, Q1876, Q1923, Q1963, Q1985 and Q1989 |

The two output runs are visible from the upper devices to the
loads below. The left run is `U30` on `review03-path249`.
The right run is `U29` on `review03-path248`.
[Devices](../netlist/catalogues/devices.json) and [nets][nets] · [Metal photo][metal]
[Removed photo][removed]

| Decoder state | `N11` | `U29` and `U30` | `U240` |
| --- | ---: | ---: | ---: |
| Latch address, reset released | 1 | 0 | 1 |
| Latch command inactive | 0 | 1 | 0 |

**U29 and address capture.** Q1989 and load Q1987 invert `U29`
onto `U240`. During the command `U240` is high and turns on
the input switches. Low `U29` releases the feedback switches.
At command exit `U240` falls and high `U29` reconnects each
feedback path. The five paths are:

| Value | Input net | Input switch on `U240` | Latch node | Feedback switch on `U29` | Feedback net |
| --- | --- | --- | --- | --- | --- |
| DA3 | `U247` | Q1844 | `U241` | Q1840 | `U230` |
| DA2 | `U248` | Q1887 | `U242` | Q1876 | `U232` |
| DA1 | `U239` | Q1926 | `U238` | Q1923 | `U234` |
| DA0 | `U84` | Q1964 | `U237` | Q1963 | `U236` |
| High-address mismatch | `U243` | Q1990 | `U244` | Q1985 | `N7` |

Q2027 and Q1982 carry the `U244` value to `N7` when the
latch pull-downs are released. Q1986 on reset and Q2030 on `U31`
have separate gates and both draw current from `U245`. To change the
saved match, the pull-down must make `N7` rise far enough for Q2027
to take over through Q1985.
The saved mismatch qualifies subsequent read and write requests.
[DET.A address operation][da] · [DET.A saved address match][da-address]

**U30 and decode/precharge.** During address capture, low `U30`
turns Q2020 off. Load Q2021 raises `U201` and inhibits the
register selects. Low `U30` also turns Q1820 off, allowing
`U78` and its buffered copy `U226` to rise while the period
row enables `U74`–`U77` are low. This precharges the period
register lines during the address window.

At command exit `U30` rises. Q1820 sinks `U78`, dropping
`U226` and releasing precharge. Q2020 connects `U246` to
`U201` so the saved address can qualify the selects. Q1981
pulls `U246` low on the saved match `U245`. Q1980 provides
the reset path to ground on the same node.
[Register Address Latch/Decoder](register-address-latch-decoder.md) · [DET.I period precharge and byte controls][det-i]

The settled switch check covered all 512 combinations of the
five `N11` inhibit inputs and four period-row enables. It
confirmed the polarities at `U29`, `U30` and `U240`, and the
precharge condition at `U78` and `U226`. The datasheet block diagram shows Bus
Control Decode driving the address latch/decoder. Figure 9
places valid address levels across the end of the latch command,
with 300 ns minimum setup and 50 ns minimum hold for the 8913.
The relative edge timing of `U29`, `U30` and `U240` remains
open. [GI block diagram and address timing, PDF pp. 4 and 8–9][gi]

The shared [Receive/Readback](#receivereadback) and
[Write/Reset](#writereset) drivers act on the internal DA and
register paths below the command rows.

## Read-Enable Delay

`N5` runs left to Q06 and Q31. When it rises, Q31
discharges `U02`, so Q30 releases the CAP01 node `N4` and Q07
charges it. When `N4` reaches Q05's turn-on level, Q05 and Q06
can pull `N2` low against load Q33. Q04/Q03 invert `N2` onto
`N1`, and Q01/Q02 use the two polarities to drive `U1087` low.
With `U1087` and `U31` both low, DET.A can drive the bus. When `N5`
falls, Q06 turns off and Q32 raises `U02` so Q30
discharges `N4`. Q92 can pull `N2` low with `U31` high, in which
case `U31` itself keeps the pads disabled. With `CAP_READY`
representing Q05's threshold, the switch model gives
`DA_PAD_OE = N5 && CAP_READY && !U31`. [DET.A pad controls][da]

## Receive/Readback

The receive driver determines when DET.A may put the incoming
pad levels onto the internal DA lines. The readback driver
inhibits the ordinary register sense paths when the bus is
receiving. Each driver uses the Decoder's two settled copies
of BDIR, `N9` and `U14`.

```mermaid
flowchart LR
    BDIR["BDIR · N9 and U14"] --> RECEIVE["Receive driver · R5"]
    BDIR --> READBACK["Readback driver · U33"]
    RST["Reset active · R4"] --> RECEIVE
    RST --> READBACK
    RST --> WRITE["Write/Reset · U37"]
    OTHER["U31"] --> RECEIVE
    REQ["Qualified write · U32"] --> WRITE
    RECEIVE --> DA["DET.A receive drivers"]
    READBACK --> SENSE["Register readback gates"]
    WRITE --> LOAD["Register write gates"]
```

### Receive driver and the eight DA cells

| Node | Local conduction paths |
| --- | --- |
| `U26` | Q144 loads it. Q126 sinks it on `R4`. Q15 on `N9` passes `U26` to `U25`, which Q87 sinks on `U14`. |
| `U27` | Q88 on `U26` and Q89 on `U31` sink it. Q143 loads it. |
| `U28` | Q90 sinks it on `U27`. Q142 loads it. |
| `R5` | Q91 sinks it on `U27`. Q138 supplies VCC on `U28`. |

The series ground path through Q15/Q87 needs both BDIR copies
high. Q126 gives reset its own ground path. Q90/Q142 and
Q91/Q138 then drive `R5 = U26 || U31`. High `R5` releases the
receiver's drive of the internal bus. With `R5` low, the receiver
drives the pad level when reset is released and a forced zero
when `R4` is high. Chip deselection raises `U31`,
which releases the receiver through Q89. [U31 trace](#u31-distribution) · [DET.A receiver and shared controls][da]

Each DET.A cell has an accepted R5 access with two ground
switches controlled by the shared line. In DA01, these switches
discharge `U339` and `U340` to turn off both receive output
devices.

| Cell | DA bit | Accepted R5 gate destinations |
| --- | ---: | --- |
| DA01 | 3 | P21 and P24 |
| DA02 | 4 | Q2896 and Q2897 |
| DA03 | 5 | Q0173 and Q0175 |
| DA04 | 6 | Q0172 and Q0174 |
| DA05 | 7 | Q100 and Q101 |
| DA06 | 2 | Q2938 and Q2947 |
| DA07 | 1 | Q3006 and Q3013 |
| DA08 | 0 | Q3052 and Q3061 |

### Internal register readback inhibit

Q16 (`N9`), Q86 (`U14`) and Q127 (`R4`) are parallel
pulldowns on `U24`, loaded by Q130. Q121/Q141 invert `U24`
onto `U36`, which drives the upper switch Q137. Q123 sinks
`U33` when `U24` is high. Thus `U36` is the local pull-up
control and `U33` is the distributed output. High `U33`
inhibits ordinary register readback.

```text
R5  = !((N9 && U14) || R4) || U31
U33 = N9 || U14 || R4
```

With reset released and the two copies both settled to BDIR,
high BDIR enables receive when `U31` is low and inhibits
readback. Low BDIR releases the receiver and permits readback
from the addressed register. If the two copies disagree outside
reset, both `R5` and `U33` are high in the switch model. Both
ordinary internal drive paths are then inhibited. This describes
the settled states for a split BDIR level. The actual handoff
interval depends on the relative delays of the two copies
and the driver stages. [Accepted pin catalogue](../netlist/catalogues/devices.json)

### Alternate readback

The two output branches west of DET.E add Tone B and Tone C to the
six live signals that DET.B can put on the internal DA bus. The
19-device circuit consists of the three-device enable near
H 4,023–4,575, V 7,430–7,683 and the two output branches near
H 5,469–6,542, V 10,229–10,715. Coordinates are Metal-photo pixels.
Three shapes under **ANALYSIS DONE → Bus Control → Receive/Readback → Alternate Readback**
mark the two enable locations and the output bank for Tone B and Tone C. The Q3020 outline
follows its photographed window where the Q3018 and Q3020 catalogue boxes overlap.
[Companion die map][svg] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

#### Common enable

Q3024 loads U842. Q3020 on U37 connects U842 to U841, and Q3027
on U31 grounds U841. Both switches must conduct to pull U842 low.
The accepted route `review26-path1035` carries U842 south from Q3024
and `review26-path1034` reaches the four gate taps in the output bank.
Q3015 and Q3018 use the same U31 and U37 series condition to pull
U91 low and enable DET.B readback. High U31 selects P6 in all six DET.B
cells and releases the DET.A input drivers through R5.
[DET.B shared controls][det-b] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

```text
ALTERNATE_READBACK_ENABLE = U31 and U37
U842                     = not ALTERNATE_READBACK_ENABLE
U37                      = not (U32 or R4)
```

High U31 inhibits U32 and holds the DA pad drivers off. With reset
released, U37 is high and the alternate bank is enabled.
[U31 source trace](#u31-distribution)

#### Tone B and Tone C drivers

Each output uses two loaded NOR stages. U842 high grounds both
output gates, releasing that driver pair. With U842 low, the pull-up
gate follows the input and the pull-down gate takes its inverse.

| Output gate | VCC load | Ground switches |
| --- | --- | --- |
| U998, DA6 pull-down | Q1165 | Q1166 on U842 and Q1167 on U1014 |
| U997, DA6 pull-up | Q1178 | Q1175 on U842 and Q1176 on U998 |
| U994, DA7 pull-down | Q1145 | Q1151 on U842 and Q1152 on U1013 |
| U995, DA7 pull-up | Q1162 | Q1160 on U842 and Q1161 on U994 |

Q1188 and Q1190 drive DA6 on U217. Q1169 and Q1170 drive the
second output, U1010, onto DA7 through the photo-supported join below.
The local switch check used the accepted pins of all 19 sites and
covered all 16 combinations of U31, U37 and the two data inputs.
It reproduced both input levels with the bank enabled and released
both outputs with the bank disabled. [Accepted pins](../netlist/catalogues/devices.json)

| Join used in the analysis | Accepted route | Landing in the paired views |
| --- | --- | --- |
| Tone B, U263 to U1014 | `review11-path16526` from F02.P6 and the Q0703 mixer input | The Metal lead turns down to Q1167's gate at about (6,366, 10,486). |
| Tone C, U264 to U1013 | `review11-path16527` from F01.P6 and the Q0692 mixer input | The Metal lead from the east lands on Q1152's gate at about (5,953, 10,341). |
| DA7, U1010 to U218 | `review23-path720` from the DA7 runner | It ends at Q1170's lower channel near (5,982, 10,544). In Removed, that exposed strip continues to Q1169's lower channel on `review26-q1169-q1170`. |

The tone leads land on the same gate approaches recorded for
U1013 and U1014. The DA7 lead lands on the shared output stripe.
The catalogue keeps the local fragment labels. The switch model
uses these three joins. [Metal photo][metal] · [Removed photo][removed] · [DET.F tone routes](DET-F-tone-output-control.md#f02-and-f03) · [DET.A DA map](DET-A-address-check.md#pads-and-internal-data-lines)

#### Internal DA map and package behavior

With U31 and U37 high, the six DET.B P6 paths and the two drivers
above give this internal readback map. The first four lanes carry
the same inverted envelope level bits used at the DAC inputs.
[DET.B per-cell P6 traces](DET-B-mixer-enable.md#connections-at-each-copy) · [DET.J DAC-level lanes](DET-J-envelope-generator.md#direction-alternate-and-the-dac-lanes)

| DA bit | Source | Source net |
| --- | --- | --- |
| DA0 | Inverted envelope level bit 0 | U87 |
| DA1 | Inverted envelope level bit 1 | U288 |
| DA2 | Inverted envelope level bit 2 | U467 |
| DA3 | Inverted envelope level bit 3 | U468 |
| DA4 | Noise | U167 |
| DA5 | Tone A | U262 |
| DA6 | Tone B | U263 via U1014 |
| DA7 | Tone C | U264 via U1013, output U1010 to U218 |

#### U31 distribution

The U31 runner reaches the gates of Q89, Q0366 in B01 REF, Q2030,
Q2998, Q3015 and Q3027. It supplies P4 at B01–B06. The Metal runner ends at the
last gate lead in B06. B06.P4.B is the explicit no-connect.

[Accepted nets][nets] · [DET.B repeat traces](DET-B-mixer-enable.md#connections-at-each-copy)

| Span followed in the paired photos | Contact or branch |
| --- | --- |
| Chip Select driver to the runner | The new trace starts on the common Metal contact at `rect851` near (11,876, 2,726). The Removed view follows the exposed stripe south to `rect856` near (11,911, 3,121). The lower metal edge of that contact joins the U31 runner at the marked tee near (11,901, 3,157). |
| Q89 to the east-side stripe | `review03-path255` leaves Q89's gate near (11,568, 3,130) and reaches `rect893` near (13,411, 3,319). The exposed stripe turns south along the east edge and back west to `via-auto-01434` near (12,034, 6,752), where `review10-path13652` reaches Q2030's gate. |
| Across the die | Metal runs west from that contact to `via-auto-01435` near (10,560, 6,754). The exposed stripe continues west near V 6,862 to `via-auto-01497` near (6,990, 6,920). The returning Metal runner reaches `via-auto-01350` near (4,606, 6,530). |
| West fork to the DET.B cells | The stripe from the fork runs north on `review08-path15510` to `rect1113` near (4,517, 4,644). The Metal runner there carries P4 from B01 through B06. |
| West fork to the control switches | A turn south from the same fork reaches `via-auto-01439` near (4,642, 6,772). Metal through that contact reaches the gate branches of Q2998, Q3015 and Q3027 on `review23-path787` and `review23-path793`. |

The coordinates are approximate Metal-photo pixel locations. The paired
views follow the runner through these layer changes and locate the
known gate taps. Q61 pulls U31 low on selection. Q62 raises it
on deselection.
**ANALYSIS DONE → Bus Control →
Receive/Readback → Alternate Readback** includes rectangles for Q2998
and Q3015. The other four catalogue sites are already covered.
[Metal photo][metal] · [Removed photo][removed] · [Companion die map][svg]

#### Handoff with ordinary bus access

With reset released, deselection raises U31. The U31 branch through
Q89 inhibits the eight DET.A receivers via R5. Q81 provides a direct
WRITE inhibit and P2 reaches the package DA drivers. When BDIR and BC1 are low during deselection, the command rows already keep N5 and U32 low. The states of the internal register select U201 and mismatch node N7 during the pulse remain unknown.
[Receive/Readback](#receivereadback) · [Address match feedback](register-address-latch-decoder.md#saving-the-upper-address-match) · [Read-Enable Delay](#read-enable-delay)

When U32 and R4 are both low, U37 is high. Q3015 and Q3018 then pull
U91 low to enable DET.B's six alternate outputs. High U31 also turns
on Q2998, which pulls U90 low and disconnects the stored R7 bits from
the readback sense nodes. The P4 switches select P6 in each cell.
Q3027 and Q3020 pull U842 low to enable the Tone B and Tone C drivers
on DA6 and DA7. If R4 goes high while U31 is high, U37 drops and
releases all eight alternate outputs. R5 stays high in this state.
[DET.B select and enable](DET-B-mixer-enable.md#shared-controls-and-address-decode) · [Common enable](#common-enable)

The original switch model made Q2030 force U245 to ground whenever
U31 rose. Q2028 then raised N7 and Q1985 fed a mismatch back to U244.
That model predicted loss of the match. The measured first READ and
first WRITE after reselection still followed the last address latch,
including rejection of `$10`. The DC check shows that the loaded U31
driver can turn Q2030 on weakly enough for Q2026 and Q1982 to keep a
valid match. A previously saved mismatch already has Q2027 on.
After U31 falls, these two states allow or inhibit register selection,
WRITE and DA output together. The voltage reached during the pulse
and the edge timing of the handoff remain open.
[Q1985 photo trace, model and capture replay](register-address-latch-decoder.md#what-survives-ordinary-chip-select-reselection)

The original ideal-switch check used 69 accepted pin assignments and the six P4
bindings. The check varied R4, BDIR, BC1, the saved and incoming mismatch
states, R7 selection, and each side of the U31 join. Six sequences
covered U31 release after closed feedback in idle, read or write,
followed by valid or invalid address capture. The joined circuit uses
one U31 value on both sides. In the modeled alternate
readback state, the ordinary internal receivers, register readback
and pad drivers were all off.

GI documents the ordinary READ as a register read after a valid address
latch. That agrees with the normal path through N7 and N5. GI specifies
active-low Chip Select on the AY-3-8913, which agrees with the settled
U31 driver. GI reserves
the TEST pins for factory use and says to leave them open during
operation. Package access to the alternate data is still open.
[GI datasheet, PDF p. 3][gi] · [Factory test-pin notes](test-pins-circuits.md)

### Upper DA Clamps

Four NMOS provide paths to ground for the unused high bits of the
internal DA bus during ordinary register readback. Their control devices are
interleaved with the period-byte drivers east of C05 and
D17 END. The **Upper DA Clamps** shapes sit under
**ANALYSIS DONE → Bus Control → Receive/Readback**.
[Companion die map][svg] · [DET.A internal DA map](DET-A-address-check.md#pads-and-internal-data-lines)

| Bits clamped | Gate | Output switches and DA nets |
| --- | --- | --- |
| DA4 | U163 | Q1777 sinks U114. |
| DA5 | U165 | Q1797 sinks U166. |
| DA6, DA7 | U190 | Q1766 sinks U217 and Q1778 sinks U218. |

Q1838 sinks U163 when U160, the eastern continuation of U33,
inhibits readback. Q2022 supplies its load. Q1776 on U214
otherwise lets Q1764 on U74 or Q1873 on U172 ground U163
through U161. U74 is the envelope period-row select, and
low U172 is the high-byte read enable. Together they distinguish
a full-width envelope read from a tone coarse read. Selecting
R15 makes U214 low and opens Q1776, allowing the DA4 clamp.
[DET.I read controls](DET-I-period-register-interface.md#how-the-two-byte-controls-are-made) · [DET.G R15 select trace](DET-G-amplitude-and-envelope-registers.md#register-selection-and-shared-controls)

Q1822–Q1826 and load Q1827 combine U163 with the R6 and
amplitude selects on U184. Q1829 on U184 and Q1839 on U160
sink U165, with load Q2023. Q1763/Q1762 give the active-high
R7 select U185 from U136. Q1811/Q1821 with load Q2002 combine
U165 and U185 on U191. Q1793 on U191 and Q1837 on U160 sink
U190, with load Q2013. These are the settled clamp enables.

```text
U163 = not (U160 or (U214 and (U74 or U172)))
U165 = not U160 and (U163 or U188 or U205 or U206 or U207)
U190 = not U160 and (U165 or U185)
U185 = not U136
```

| Selected register | Clamp mask on DA[7:0] | Bits grounded |
| --- | --- | --- |
| R0, R2, R4, R13, R14 | $00 | None |
| R1, R3, R5, R15 | $F0 | DA7–DA4 |
| R6, R10, R11, R12 | $E0 | DA7–DA5 |
| R7 | $C0 | DA7–DA6 |

The accepted pin model agrees with the equations for all 512
clamp input combinations and gives these masks for all 14
mapped ordinary register reads. The masks match the unused
bits in GI's tone, noise, amplitude and envelope diagrams.
GI assigns R7's top two bits to the parallel I/O controls on
the family variants that have those ports. The 8913 pinout
omits them, and this die's R7 readback clamps both bits. This
gives the zero-fill mask for ordinary digital readback.
[Accepted pins](../netlist/catalogues/devices.json) · [Register-select matrix](register-address-latch-decoder.md#address-bits-and-the-select-matrix) · [GI pinout and bit fields, PDF pp. 2 and 5][gi]

At R16 and R17 both period-byte read paths are inhibited. U172 and
U214 are high, so Q1873 grounds U161 and Q1776 conducts that low to
U163. U184 and U191 are high, bringing U165 and U190 low through
Q1829 and Q1793. All four upper-bit clamp switches are off. A fresh
address puts zeros on these four lines, and both ports read back those
zeros. After a WRITE of `$A5` or `$5A` without a new address, the same
four lines returned the written upper nibble in all four held reads.
[Read path and controls](register-address-latch-decoder.md#what-drives-the-bus-at-r16-and-r17)

For a freshly latched tone coarse address, DET.I precharges the
unused inverted lines high so their read drivers also pull low.
A write followed by a read of the same held address can leave
one of those lines low and enable a competing sense pull-up.
The clamp is on in either case. After writing `$F5` to R1, R3 or R5,
the tested chip returned `$05` on the next READ without relatching.
All four upper pins started high and fell before receive opened. The
pin levels leave the retained charge, relative drive strengths and
clamp turn-on time open.
[I02 sense and clamp trace](DET-I-period-register-interface.md#reading-a-tone-coarse-byte-without-resending-its-address)

## Write/Reset

`U32` comes from the Decoder after command, saved-address and
chip-select qualification. Reset `R4` enters this circuit on
its own branch.

| Node | Local conduction paths |
| --- | --- |
| `U34` | Q124 sinks it on `U32` and Q125 sinks it on `R4`. Q134 loads it. |
| `U35` | Q139 sinks it on `U34`. Q136 loads it. |
| `U37` | Q128 and Q129 sink it in parallel on `U35`. Q140 supplies VCC on `U34`. |

The output follows `U34`, so `U37 = !(U32 || R4)`. A low
output permits the selected register write paths. During reset
`U37` is low, `U33` is high and `R5` follows `U31`. With
`U31` low, DET.A supplies zero and the reset address controls
open the register load paths. This gives the register-clear
behavior specified for active-low RESET.
[RESET buffer and distribution][reset] · [GI reset description, PDF p. 3][gi]

### Where U33 and U37 go

These are the accepted direct gate connections from the shared
drivers to the register paths. Local address qualifiers combine
with them at each destination.

| Register path | Readback inhibit `U33` | Write/reset control `U37` |
| --- | --- | --- |
| R7 mixer enable | Q2995 on `U840` | Q2931 on `U88` |
| R10 channel A amplitude | Q1405 on `U1021` | Q1421 on `U965` |
| R11 channel B amplitude | Q1320 on `U884` | Q1331 on `U883` |
| R12 channel C amplitude | Q3212 on `U878` | Q1332 on `U881` |
| R15 envelope shape | Q3085 on `U857` | Q3055 on `U993` |

`U37` also reaches Q3018 on `U839` in the alternate DET.B
readback path and the gate of Q3020 between `U841` and `U842`.
Q2931 and Q2942 pull R7's local load gate U88 to ground. Its metal
crossing with U91 and the two ground contacts are visible in the mixer photos.
[DET.B write and readback][det-b] · [DET.B photo checks][det-b-p5]
[DET.G shared controls][det-g] · [DET.H shared controls][det-h]

Two neighboring conductor drops link the drivers to the noise-
and period-register circuits. In Metal, `U37` and `U33` land at
different contacts near (9920, 3830) and (9846, 3900). Separate
stripes in Removed descend from those contacts toward (9870,
5180) and (9715, 5220). The first continues on `U180` to
Q0416 and the byte write controls. The second continues on
`U160` to Q0431/Q0477 and the readback controls. The handoffs
are supported by the photos and retain their separate net
labels in the accepted catalogue.
[Metal photo][metal] · [Removed photo][removed]
[DET.C register controls][det-c] · [DET.I conductor handoffs][det-i]

The local switch check evaluated the accepted pins of all 27
driver devices for all 32 combinations of `N9`, `U14`, `R4`,
`U31` and `U32`. Gate-tied VCC transistors serve as weak loads
in this model. The check also matched each direct `R5`,
`U33`, `U36` and `U37` gate destination to the accepted
records. [Accepted pin catalogue](../netlist/catalogues/devices.json)

## Check against the datasheet

GI's family block diagram shows Bus Control Decode feeding the
bidirectional buffers and register-address latch/decoder. For the
8913, GI specifies BC2 pulled high internally and gives the
following four external command states. The internal drive states
below assume reset released and `U31` low.
[GI command table and PSG block diagram, PDF pp. 3–4][gi]

| BDIR | BC1 | GI command | Extracted behavior |
| ---: | ---: | --- | --- |
| 0 | 0 | Inactive | `R5` releases the receiver. `U33` permits selected-register readback internally. `N5` stays low and the DA pads are high impedance. |
| 0 | 1 | Read | The receiver releases the bus and the selected register can drive it. A saved address match raises `N5`. Pad drive also requires chip select and the delayed enable. |
| 1 | 0 | Write | The receiver passes DA data inward and `U33` inhibits readback. `U32` rises for a saved address match and active chip select, pulling `U37` low. The register decoder selects the write destination. |
| 1 | 1 | Latch address | The receiver passes DA inward and `U33` inhibits readback. `U37` is high. `N11` and `U240` open the address latches, which hold after the command ends. |

The switch model evaluated the accepted gate and channel connections
with BDIR, BC1, `R4`, `N7`, `CAP_READY`,
and the two sides of the U31 join varied as separate inputs. The check also covered `U240`,
`U37`, `U1087`, pad output enable, `R5`, and `U33`. `N7` represents
the saved high-address mismatch, `U31` the chip-select circuit's
output and `CAP_READY` the capacitor-controlled switch state.
Every combination agreed with the derived relations.

The 8913 timing table gives 300 ns minimum address setup and
50 ns hold, a 1.8 µs minimum write pulse with 50 ns data setup
and 100 ns hold, and a 50 ns maximum bus-control change window
including skew. Reset requires a 5 µs minimum pulse and 100 ns
minimum to the next bus command. Read access is 350 ns maximum
and release to high impedance is 400 ns maximum, measured
at the edges shown in Figure 11. The
CAP01 delay and the relative delays of latch closure, write enable,
and bus turnaround still need quantitative evidence.
[GI electrical table and timing diagrams, PDF pp. 8–9][gi]

[svg]: ../AY-3-8913-companion.svg
[lookup]: ../netlist/README.md
[nets]: ../netlist/catalogues/nets.json
[pads]: ../netlist/catalogues/nets.json

[da]: DET-A-address-check.md#shared-bus-controls-and-timing
[da-address]: DET-A-address-check.md#where-the-result-goes
[det-b]: DET-B-mixer-enable.md#shared-controls-and-address-decode
[det-i]: DET-I-period-register-interface.md

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
[det-b-p5]: DET-B-mixer-enable.md#photo-checks-on-the-p5-driver
[det-c]: DET-C-noise-period.md
[det-g]: DET-G-amplitude-and-envelope-registers.md
[det-h]: DET-H-channel-c-amplitude.md
[reset]: reset-and-clock-divider.md#reset-input-buffer
[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg
