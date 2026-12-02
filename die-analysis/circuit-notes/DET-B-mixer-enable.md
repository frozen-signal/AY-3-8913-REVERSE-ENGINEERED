# DET.B mixer enable register

DET.B stores the six tone and noise disable bits of register **R7 ($07)**.
B01 through B06 carry bits 0 through 5 in order. Each cell returns its
stored bit to the internal DA bus on a normal read. Its other readback
path lets U31 select a live signal on P6 in place of the stored bit.
The stored bits go to the three mixers, whose outputs control the three
amplitude banks. [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json) · [GI register map and mixer diagram, pp. 5-20 to 5-21][gi]

## B01 storage and readback

The circuit below treats the VCC-connected loads as weak pull-ups and the
NMOS logic devices as switches. The pin and device IDs are from B01 REF.
B02 through B06 use this core with their own data and signal connections.
[Device terminals](../netlist/catalogues/devices.json) · [DET registry](../netlist/catalogues/circuits.json)

| Port | B01 net | Function in the cell |
| --- | --- | --- |
| P1 | U84 | `DATA`, the bidirectional internal DA0 line in B01 |
| P2 | U91 | `READBACK_DISABLE`. High turns off both DATA drivers in the cell. |
| P3 | U90 | `STORED_SELECT`. High connects P7 to the readback sense node U85 through Q2951. |
| P4 | U31 | High connects P6 to U85 through Q0366. The same signal turns off the P3 path through Q2998. |
| P5 | U88 | `DATA_LOAD`. High turns on Q2955 to pass DATA to U86. |
| P6 | U87 | Alternate readback source. The connected signal varies by cell. |
| P7 | U81 | Stored R7 bit, high to disable this generator's contribution to the mixer. |
| P8 | U113 | `HOLD_FEEDBACK`. High closes the feedback loop through Q2953. |

P8 is part of the accepted reference interface. It carries the complement
of P5 from Q2967 and load Q2971. The write and hold paths need both controls.

```mermaid
flowchart LR
    DATA["P1 DATA (U84)"] --> LOAD["Q2955 pass · P5"] --> X["U86"]
    X --> INV1["Invert · Q2958/Q2930"] --> INV2["Invert · Q2943/Q2928"] --> Q["P7 stored bit (U81)"]
    Q --> HOLD["Q2953 feedback pass · P8"] --> X
    Q --> STORE["Q2951 pass · P3"] --> SENSE["U85"]
    ALT["P6"] --> LIVE["Q0366 pass · P4"] --> SENSE
    SENSE --> NOR["NOR · Q2946/Q2936/Q2929"]
    DIS["P2 readback disable"] --> NOR
    NOR --> PD["U82 drives Q0322 pull-down"] --> DATA
    NOR --> HIGH["NOR · Q0315/Q0292/Q0235"]
    DIS --> HIGH
    HIGH --> PU["U83 drives Q0271 pull-up"] --> DATA
```

During a load, P5 is high and P8 is low. P7 follows DATA through the two
inverters and retains that level when P5 falls and P8 closes the loop.
For readback, U85 carries the selected bit. Q0322's gate receives
`U82 = !(P2 || U85)`. Q0292, Q0315 and load Q0235 give
`U83 = !(P2 || U82)` at Q0271's gate. With P2 low, a high U85 turns
on Q0271 to pull DATA high, and a low U85 turns on Q0322 to pull DATA
low. With P2 high, both switches release DATA.

### U83 branch and Q0271 gate

The exposed U83 stripe runs from Q0235's via `via-review-00678` near
(4856, 4132) through Q0292.T0 to its south end at Q0315.T0 near
(4840, 4447). The U82 Metal crosses above that stripe on its way to
the Q0315 and Q0322 gates.
[Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg)

The accepted USER trace `path16777` meets the existing
`review07-path15428` at Q0235's gate near (4853, 4074). That lead
connects the gate to the via. The new trace follows Metal east to
(4888, 4081), south to (4892, 4132), and east onto Q0271's central
gate near (4933, 4128). Removed shows the separate DATA stripe on
the right at Q0271.T0 and VCC on the left at Q0271.T1. The two DATA
routes meet inside the T0 square near (4951, 4123).
[Companion die map](../AY-3-8913-companion.svg)

## Shared controls and address decode

U174 is the high-true select for R7. With reset released, the five
pull-downs of U174 are the address mismatches for bits 3 through 0 and
the shared decode inhibit U201. The first four gates are U175, U221,
U223 and U225. They require the latch outputs U241/U242/U238/U237 to be
`0/1/1/1` respectively. Q1969 requires U201 low. Q1798 and load Q1786
invert U174 onto `R7_SELECT_N` (U136). The address table has exactly one
matching value among the 16 low addresses when U201 is low. [Accepted net catalogue](../netlist/catalogues/nets.json) · [DET.A bus and address latch](DET-A-address-check.md)

These equations follow the accepted gate and channel connections. `R4` is high during
reset, `U32` is the qualified write command, and `U37 = !(U32 || R4)`.
Q123 and Q137 invert U24 to give `U33 = BDIR || R4`.

| Control | Settled relation | Device evidence |
| --- | --- | --- |
| P2 / U91 | `not ((U174 and not BDIR and not R4) or (U31 and U37))` | Q2992/Q2995/Q3002 form the U840 term. Q3011 sinks U91 on U840. Q3015 and Q3018 give the second sink path. Q3010 loads U91. |
| P3 / U90 | `not U31` | Q2998 pulls down and Q2975 loads. |
| P5 / U88 | `U174 and (U32 or R4)` | Q2931 and Q2942 sink U88 on U37 and U136 respectively. Q2937 loads U88. |
| P8 / U113 | `not P5` | Q2967 pulls down and Q2971 loads. |

With U31 low, a selected write loads all six DA levels into the six
latches. When BDIR is low and R7 remains selected, the cell can present
its value internally during read or idle. DET.A controls when the pads
drive. In reset, R4 suppresses the four address mismatch terms and Q1980
pulls U246 low for Q2020 to pass to U201. That selects the cell and opens
its load path while the receiver forces DATA low. This clears the six
latches under the normal bus conditions. [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json) · [DET.A bus controls](DET-A-address-check.md#shared-bus-controls-and-timing)

With U31 high, Q0366 selects P6 and Q2998 removes the P7 path. Outside
reset, U31 also releases DET.A's receiver through Q89 and disables its
normal pad drivers. U31 also drives the gate of Q2030 in the saved-match
feedback circuit. With U37 high, Q3015 and Q3018 enable
the alternate readback internally. The paired photos show the U31 turn
at (10560, 6754), the Q2030 gate branch near (12037, 6759), and the contact
near (4600, 6532) into the west control area. Q61/Q62 drive U31.
The settled circuit selects P6 when the chip is deselected. The TEST IN branch changes the bias on
U31. Whether it can switch U31, the U31 edge timing and package-pin
readout through the alternate DA path remain open.
[Saved-match circuit](register-address-latch-decoder.md#what-survives-ordinary-chip-select-reselection) · [Test input bias](test-pins-circuits.md#what-changes-on-u31) · [DET.A shared controls](DET-A-address-check.md#shared-bus-controls-and-timing)

The same U31 and U37 condition enables two separate drivers for
DA6 and DA7. Those drivers add Tone B and Tone C to the six P6
signals listed below. [Bus Control alternate readback](bus-control.md#alternate-readback)

### Photo checks on the P5 driver

Q2931.T1 and Q2942.T1 connect to GND. In Removed,
their right channel regions near (3846, 4051) and (4155, 4377) are on one
continuous exposed island. Its middle and lower contacts near (4335,
4280) and (4335, 4378) land on the same GND Metal strip, outlined by
`rect542`, which turns into the GND runner `rect612` across the cells.
Q2937 has its own contact near (4468, 4120) on the other side of the
Metal gap, on VCC. The earlier supply markers put both terminals on VCC.
That left the model with a pull-up through Q2937 and no path to pull U88
low during hold. Either Q2931 or Q2942 can provide that path to ground.
[Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg)

The Q3592 outline sits at the corner where U91 Metal crosses the
vertical U88 strip. Around (4522, 4525), Removed shows U88 continuing
through the crossing with no gate stripe, channel break or contact.
The U91 Metal turns into its own contact near (4461, 4528). The first
extraction treated that contact, the turn and the underlying strip as
three transistor terminals. The physical outline remains a locator for
the crossing. U88 controls the mixer write switch Q2955 and U91 controls
readback. At R16 and R17, U88 is low and keeps the mixer latch off DA0.
U91 is high and turns off both mixer read drivers. The switch model now
obtains these connections directly from the accepted catalogue.
[Paired photos of the supply island and crossing](figures/mixer-control-review-photos.png) · Accepted pin and crossing record
[Absent-port path](register-address-latch-decoder.md#what-drives-the-bus-at-r16-and-r17)
[Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg)

## Connections at each copy

I checked the north DATA approach, the south P6 Metal landing, and the
separate P7 run in the paired photos of each cell. P7 continues on the
exposed strip in Removed where the neighboring P6 route uses Metal.
The table gives the route touching each saved port circle and the
destination from the accepted net records. The DA bit follows the
independent DET.A pad and register-bit map. [Companion die map](../AY-3-8913-companion.svg) · [DET.A bit order](DET-A-address-check.md#pads-and-internal-data-lines)

| Cell | P1 internal DATA and route | P6 alternate input and route | P7 stored output and route |
| --- | --- | --- | --- |
| B01 REF | DA0 / U84 · `review07-path15440` | U87, envelope-level line to K01/K02/K03.P5 · `review07-path15434` | R7[0], tone A disable / U81 to Q0466 · `review07-path15423` |
| B02 | DA1 / U239 · `path16561` | U288, envelope-level line to K01/K02/K03.P3 · `path16559` | R7[1], tone B disable / U144 to Q0461 · `review08-path12144` |
| B03 | DA2 / U248 · `path16562` | U467, envelope-level line to K01/K02/K03.P9 · `path16558` | R7[2], tone C disable / U145 to Q0442 · `review08-path15511` |
| B04 | DA3 / U247 · `path16563` | U468, envelope-level line to K01/K02/K03.P4 · `review13-path16557` | R7[3], noise A disable / U146 to Q0437 · `review08-path15512` |
| B05 | DA4 / U114 · `path16564` | `NOISE` / U167, also on Q0462/Q0463/Q0464 and the D01 output-stage branch through Q0562 · `accepted-correction-B05-P6-20261109` | R7[4], noise B disable / U147 to Q0438 · `review08-path15513` |
| B06 | DA5 / U166 · `path16565` | `TONE_A` / U262 from F03.P6, also to Q0718 · `review11-path16524` | R7[5], noise C disable / U148 to Q0439 · `review08-path15514` |

The four envelope lines go through four switches with a common enable
U941 in K02. Q3563, Q3554, Q3561 and Q3562 connect them to the same four
level inputs served by the fixed-amplitude switches on U935. This is
the alternate level source in GI's block diagram. The bit significance
of the four envelope lines remains open in this trace. [GI amplitude control, pp. 5-20 to 5-22][gi]

I followed five horizontal Metal runners across each gap, at native
x pairs 4972/4974, 5388/5390, 5804/5806, 6220/6222 and 6637/6641.
Top to bottom they are P2/U91, P3/U90, P4/U31, P8/U113 and P5/U88.
The local taps repeat at the same gate approaches, including the P4
tap to the P6 pass device in each cell. B01 through B05 have both frame
accesses for all five runners. B06's P2.B reaches the short Metal tip
near (7066, 4327). B06.P3.B, P4.B, P5.B and P8.B are the four explicit
east-side no-connects. Their Metal stops at a local tap before the
frame, and their west connections remain active. The current geometry
and accepted route IDs agree for all 74 attached accesses and four
no-connects. Physical pin extraction for the 80 archived repeat sites
remains at its recorded status.

## The three mixers and DAC banks

### Mixer Inputs

The six input NORs occupy two physical banks. Below B03–B04 are the
six R7-controlled switches and the three switches on the shared noise
line. The three tone switches and six VCC loads sit below DET.D.
Both groups are marked under **ANALYSIS DONE → DET.B → Mixer Inputs**.
[Companion die map](../AY-3-8913-companion.svg) · [Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg)

| Term | Disable input and switch | Generator input and switch | Load | NOR output |
| --- | --- | --- | --- | --- |
| Tone A | B01.P7 / U81, Q0466 | F03.P6 / U262, Q0718 | Q0719 | U138 |
| Tone B | B02.P7 / U144, Q0461 | F02.P6 / U263, Q0703 | Q0713 | U139 |
| Tone C | B03.P7 / U145, Q0442 | F01.P6 / U264, Q0692 | Q0714 | U140 |
| Noise A | B04.P7 / U146, Q0437 | U167, Q0462 | Q0715 | U141 |
| Noise B | B05.P7 / U147, Q0438 | U167, Q0463 | Q0716 | U142 |
| Noise C | B06.P7 / U148, Q0439 | U167, Q0464 | Q0710 | U143 |

Each output has two parallel ground paths and one VCC load. In the
Removed photo, the three noise pairs share one output stripe per
channel. The Metal and accepted routes carry those stripes and the
tone outputs south to the load strip. A high generator level or a
high disable bit pulls its NOR output low. With the disable bit
high, changes in that generator no longer affect the mixer.
[Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json)

### Mixer output and DAC mute

For each channel a second NOR combines its two input terms. An
inverter drives the active-high mute input at DET.K. Channel A
shows the connections from R7 and the generators to the DAC.

```mermaid
flowchart LR
    T["Tone A · U262"] --> TN["NOR · U138"]
    DT["B01.P7 · R7 bit 0"] --> TN
    N["Noise · U167"] --> NN["NOR · U141"]
    DN["B04.P7 · R7 bit 3"] --> NN
    TN --> M["NOR · U268"]
    NN --> M
    M --> INV["Invert · Q0767/Q0753"] --> K["K02.P6 mute · U265"]
```

| Channel | Combine NOR pull-downs and load | Mixer on | DAC mute and output route |
| --- | --- | --- | --- |
| A | Q0752 on U138, Q0751 on U141, load Q0750 | U268 | Q0767/Q0753 give U265 at K02.P6. K02.P1 / U1018 reaches PAD_017. |
| B | Q0738 on U139, Q0737 on U142, load Q0742 | U267 | Q0762/Q0758 give U270 at K01.P6. K01.P1 / U1034 reaches PAD_018. |
| C | Q0712 on U140, Q0711 on U143, load Q0709 | U266 | Q0717/Q0749 give U269 at K03.P6. K03.P1 / U1019 reaches PAD_016. |

These channel identities follow the R7 bit order and mute connections.
In K02, high U265 turns on Q3431, Q3429, Q3430 and Q3434 to ground
U917 through U920. That selects the zero level with all 15 output
devices off in the switch model. The pad routes are already accepted.
The channel-to-package pin numbers come from GI's 8913 pinout. [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json) · [Pad connections](../netlist/catalogues/nets.json) · [GI pinout, p. 5-18][gi]

## Datasheet cross-check and digital model

| Check | Comparison with the local GI datasheet |
| --- | --- |
| Register and bit order | The address decode gives $07. The register diagram and mixer description put tone A/B/C on R7 bits 0/1/2 and noise A/B/C on 3/4/5. Both match the six DA-to-mixer paths. GI assigns bits 6 and 7 to the family I/O ports, which the 8913 omits. The [upper DA clamps](bus-control.md#upper-da-clamps) ground those bits during ordinary R7 readback. PDF pp. 2, 4-5. |
| Enable polarity | The die gives active-high **disable** bits. With both bits high, the mixer passes the selected amplitude without a tone or noise gate. This agrees with GI's envelope-only output in Fig. 3 with tone and noise disabled. The internal NOR equations come from the die. PDF pp. 5-6. |
| Bus operation and reset | DET.A decodes BDIR/BC1 `10` for write and `01` for read, matching GI's command table for the 8913. Both package operations require a latched address match and active chip select. Reset clears the six stored bits, consistent with GI's register reset description. The 8913-specific table sets 1.8 µs minimum write pulse, 50 ns data setup and 100 ns hold, 350 ns maximum read access, and 400 ns maximum release to high impedance. These are package requirements. Internal pass-gate delays remain open. PDF pp. 3, 8-9. |
| Channels and outputs | The die gives A = K02/PAD_017, B = K01/PAD_018, and C = K03/PAD_016. GI's package diagram labels the three outputs A = pin 17, B = pin 15 and C = pin 18. PDF p. 2. |

[Local General Instrument AY-3-8913 datasheet][gi]

For the digital equivalent, reset R7[5:0] to zero, load DA[5:0] on the
qualified R7 write, and return the stored bits through the normal DA
read path. For channel index `k = 0, 1, 2`, send the selected amplitude
when `mixer_on(k)` is high and digital level zero when it is low.

```text
mixer_on(k) = (tone(k) OR R7[k]) AND (noise OR R7[k+3])
```

The equations were checked against the reference switch connections for
all 16 address values and 256 control/data combinations. The mixer check
evaluated all six input NOR outputs, the three combine outputs and the three
mute signals from the accepted switches. The results agreed with the
equations for all 1,024 combinations of R7, the three tones and noise. The K02 switch model
also checked all 16 amplitude codes with mute high and low. The storage
check uses the P5 driver photo interpretations above and settled switch
levels.

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
