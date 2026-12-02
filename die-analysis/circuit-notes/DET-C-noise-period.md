# DET.C noise period register and divider

DET.C stores the five-bit noise period in **R6 (`$06`)**. The same row
contains a five-bit counter and the switches that compare it to the stored
period. C05 at the right takes DA0 and is the low end of the count chain.
C01 REF at the left takes DA4. The period-match circuit west of C01 returns
a clear to the row and connects to the DET.D control circuitry. [GI noise period control, pp. 5-20 and 5-21][gi]

## Why this is R6

The decoder node U188 has load Q1993 and five pull-downs. Q1850, Q1897,
Q1913 and Q1929 take the address mismatch terms U175, U221, U223 and U224.
With reset released, all four switches are off for exactly one address in
DA3-to-DA0 order, `0110`. The fifth switch, Q1970, inhibits the decode
when U201 is high. Q1794 and Q1773 invert the decoded result onto
`R6_SELECT_N` (U162). The five DATA lanes have the same bit order as
DET.A's independently traced DA bus. [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json) · [DET.A bit order](DET-A-address-check.md#pads-and-internal-data-lines)

## Reference cell and bus controls

This model treats the VCC-connected loads as weak pull-ups and the NMOS
logic devices as switches. The table uses the C01 REF net labels. C05.P12
is the west access for the inverted sample that C05 sends to C04.

| Port | C01 net | Function |
| --- | --- | --- |
| P1 | U114 | Bidirectional internal DATA. C01 takes DA4. |
| P2 | U118 | `READBACK_DISABLE`. High grounds both read driver gates. |
| P3 | U98 | `DATA_LOAD`. High passes P1 to the register latch. |
| P4 | U99 | `HOLD_FEEDBACK`. High closes the register latch feedback. |
| P5 | U124 | `PERIOD_MATCH`. Each bit can pull this line low on a mismatch. |
| P6 | U121 | `COUNT_CLEAR`. High clears the counter and its sample when P7 is high. |
| P7 | U109 | `COUNT_SAMPLE`. High samples the counter bit and closes its clear path. Low permits the next count transfer. |
| P8 | U132 | O1 inhibits the count transfer if the next lower bit was sampled low. |
| P9 | U133 | O2 inhibits the count transfer while the next lower bit's U128 counterpart is high. |
| P10 | U134 | Through line to the DET.D control. High turns on C01's Q0488. |
| P11 | U135 | C01-only connection to the west match/clear circuit. Q0488 can pull it low. |
| C05.P12 | U110 in C05 | The inverted sample from the low bit, sent to C04.P8. |

### Storing and reading the period bit

```mermaid
flowchart LR
    DATA["P1 DATA"] --> LOAD["Q0362 pass · P3"] --> X["U126"]
    X --> INV["Q0341/Q0256 invert · U125"]
    INV --> INV2["Q0348/Q0261 invert · U115"]
    INV2 --> HOLD["Q0372 feedback pass · P4"] --> X
    INV --> RD["Q0277/Q0287 read driver"]
    INV2 --> RD
    DIS["P2 readback disable"] --> RD
    RD --> DATA
```

Q0362 loads DATA onto U126. Q0341 and load Q0256 invert it on U125.
The Metal lead on U119 lands on the same exposed stripe as U125 at the
contact near (7290, 4593). That join lets Q0348 and Q0261 restore the
original polarity on U115. Q0372 returns it to U126 while P4 is high.
The former reference C05 has the same contact near (9173, 4590), where
its U97 and U105 meet. The accepted extraction keeps U119 as an alias of
U125 within C01 and U97 as an alias of U105 within C05. The original
switch model already included both contacts. The first extraction marked
the two crossing paths separately, and the C01 reference copy inherited
the omission.
[The C05 and C01 latch contacts](figures/r6-latch-contacts.png) · [Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg)

With P2 low, U115 high enables Q0277 and U115 low enables Q0287, so the
stored bit appears on P1 with the polarity in which it was written.
Q0312.A/B ground both driver gates when P2 is high.

### R6 Read/Write Controls

This group in **ANALYSIS DONE → DET.C** follows the control
devices to the right of C05, including the Q1794/Q1773 select
buffer farther east.

| Control | Local switch path | Settled level |
| --- | --- | --- |
| R6 deselect, U162 | Q1794 sinks U162 on U188. Q1773 supplies the load. | `not U188` |
| R6 readback inhibit, U96 | Q0403 on U162 or Q0431 on U160 sinks U155. Q0310 loads it. Q1747/Q1748 invert U155 onto C05.P2. | `U162 or U160` |
| Data load, U98 (U156) | Q0404 on U162 or Q0416 on U180 sinks U98. Q0352 loads it. | `U188 and not U180` |
| Latch feedback enable, U99 | Q0303 on U98 sinks U99. Q1751 loads it. | `not U98` |

The decoder raises U188 for R6. The shared-control photo trace
connects U160 to the common readback inhibit U33 and U180 to
the common write/reset inhibit U37. For a selected R6 read,
low U160 allows the five stored bits to drive the internal DA
bus. DET.A qualifies and drives the pads. A qualified R6 write
takes U180 low and lets U98 rise.
[Register-select matrix](register-address-latch-decoder.md#address-bits-and-the-select-matrix) · [Shared-control photo trace](DET-I-period-register-interface.md#how-the-two-byte-controls-are-made) · [DET.A shared controls](DET-A-address-check.md#shared-bus-controls-and-timing)

#### U98 approach to Q0352

The Metal runner branches from the Q0303 gate approach near
(9,962, 4,368). It runs south and turns west near (9,962, 4,554)
toward Q0352. In the Removed view, the U99 channel stripe goes
under the north end of that runner and reaches its own via
near (9,900, 4,406). The two lines at the crossing follow the
edges of the lower stripe.

The user confirmed that Q0303's gate connects to Q0352's gate
and T0. The saved `path5932` joins their gate markers, landing
near (9,832.5, 4,573.4) at Q0352. Both drawings carry this route
in **ACCEPTED NET**. The U99 crossing near (9,965.5, 4,385.0)
is an overpass. It keeps the P4 feedback line separate.

U156 is now an alias of U98. The merged net connects the Q0352
load and the Q0404/Q0416 pull-downs to Q0303's gate and the five
P3 accesses. [Metal photo][metal] · [Removed photo][removed]

The **U98 approach to Q0352** rectangle marks the visible part
of the west-going Metal runner between the existing outlines.
It is under **ANALYSIS DONE → DET.C → R6 Read/Write Controls**.
[Companion die map][svg]

#### Write and reset into the five latches

The P3 runner follows the upper switch gates across the four
cell gaps. The lower P4 runner reaches the separate feedback
window in each cell. The DATA stripe reaches one terminal of
each P3 switch. The other terminal continues to the latch's
first inverter input and the P4 feedback switch. C02's
feedback window near (7,898, 4,674) is visible in Removed.
Its gate lies on the P4 Metal run.
[Metal photo][metal] · [Removed photo][removed]

| Cell | R6 bit and internal DATA | P3 write switch | P4 feedback switch |
| --- | --- | --- | --- |
| C05 | DA0 / U84 via the U92 strip | Q0361 | Q0369 |
| C04 | DA1 / U239 | Q0360 | Q0371 |
| C03 | DA2 / U248 | Q0364 | Q0370 |
| C02 | DA3 / U247 | Q0363 | C02-OM02 near (7,898, 4,674) |
| C01 | DA4 / U114 | Q0362 | Q0372 |

High P3 connects DATA to the input of the two-inverter latch.
It also turns on Q0303 and takes P4 low, opening the feedback
path. When P3 falls, Q1751 raises P4 and restores that path.
The two inverters return the data to its original polarity.

During RESET, R4 clears both polarities of the address terms
and releases the decode inhibit U201. U188 rises. R4 also
takes U37 low, so Q0416 releases U98. With U31 low in
ordinary bus operation, DET.A drives zero on all five DATA
lines and U33 inhibits readback. The same P3 path then loads
zeros while P4 is low.
[Reset address decode](register-address-latch-decoder.md#datasheet-check-and-digital-model) · [Write/Reset](bus-control.md#writereset)

| Settled condition | P3 / U98 | P4 / U99 | R6 bits 4–0 |
| --- | ---: | ---: | --- |
| Qualified write to $06 | 1 | 0 | Follow internal DA4–DA0. |
| RESET in ordinary bus operation | 1 | 0 | Clear to zero. |
| R6 read or a command without an R6 write | 0 | 1 | Hold the previous word. |

The switch check verified 75 accepted pins in the select row,
local controls and reference latches. It used the now-accepted
Q0352 join to check 512 command, address and reset cases with every
prior five-bit word and every five-bit DATA value, for 524,288
transitions. The load range and reset result agree with GI.
P3/P4 overlap at a write or reset edge is a deferred
[hardware measurement](../AY-3-8913-functional-reference.md#remaining-timing-and-measurements).
[GI register map, reset and write timing, PDF pp. 3–5 and 8–9][gi]

### Does reading R6 change the noise rate?

The five R6 latches feed both the period comparator and the read drivers.
A READ puts their stored value on the bus while the noise counter keeps
running. At period one, a noise bit lasts 16 AY clocks. At zero, the
five-bit counter goes through all 32 counts between matches, giving
512 clocks per bit. The production VHDL uses the same five bits for both
paths. [Noise counter and comparator](../../VHDL/NOISE_PERIOD.vhdl) · [Register readback](../../VHDL/REGISTER_READBACK.vhdl)

R6 normally returns its programmed value while the noise continues at its programmed rate.

### When R6 returned an extra bit

Two reads returned `$05` at the period-one cadence of about 8.94 µs per bit. Other reads returned `$01` at that same cadence. A stored period of five would take five times as long. The cause of the extra bit remains unknown.

**Where the returned bit comes from.** On a qualified R6 read the address decoder selects U188, the R6 read inhibit U96 goes low, and the write gate U98 stays low. The same stored bit feeds both the period comparison and the read driver. In C01, the extracted reference cell, a stored zero raises U125 and lowers U115. Q0328 then holds the high driver Q0277 off. Q0329 releases the low driver's gate U116, and Q0281 pulls it up. Q0287 now pulls DATA to ground. Raising the read inhibit turns off both output devices. [Reference latch and read drivers](#storing-and-reading-the-period-bit) · [R6 read and write controls](#r6-readwrite-controls)

Bit 2 is in C03. The Metal and Removed photos show its upper and lower read switches Q0279 and Q0289 in the same arrangement as Q0277 and Q0287 in C01. Q0289 is centered near (8413, 4227) in Metal-photo coordinates. Its DATA stripe also reaches the load switch Q0364. The accepted external route `path16568` binds C03.P1 to DA2 on U248. The P2 read-inhibit runner reaches C03 as U1047. The local switch roles here come from comparing both photos with C01. The C03 device records carry site locations and the accepted pin-level circuit is in the reference cell. U248 continues to the DA06 output driver, which pulls pin 9 low when the stored bit is zero. [Paired photos of the two cells](figures/r6-da2-read-drivers.jpg) · [Cell connections](#connections-in-each-cell) · [DA2 pad driver](DET-A-address-check.md#how-da2-drives-a-zero-on-read)

## How the counter advances

In C01, the counter bit is U122. Q0418 and load Q0497 give its complement
U120. Q0406 and Q0407 sink U128 when U120 or P6 is high, so U128 gives
the live bit with clear applied. P7 high turns on both sides of Q0472.
Q0472.A connects the bit to U128 and Q0472.B takes the same level into
the sample node U131. Clear can therefore pull both nodes low in this
phase. Q0444 and Q0491 invert U131 onto U129 for the next transfer.

```mermaid
flowchart LR
    X["Counter bit · U122"] --> LIVE["Live bit with clear · U128"]
    CLEAR["P6 COUNT_CLEAR"] --> LIVE
    LIVE --> SAMP["Q0472.B samples on P7 · U131"]
    LIVE --> CL["Q0472.A clears bit on P7"] --> X
    SAMP --> INV["Inverted sample · U129"] --> XFER["Q0423 transfer"] --> X
    PH["P7 high inhibits transfer"] --> XFER
    LOW["P8 inverted sample and P9 live bit from next lower cell"] --> XFER
```

When P7 falls, the low cell C05 can transfer its inverted sample through
Q0426. It toggles on every count cycle with clear inactive. The upper
cells have two additional pull-downs on the transfer enable. In C01,
O1 Q0432 takes P8 from the lower cell's inverted sample, and O2 Q0453
takes P9 from the lower cell's live bit. Both inputs are low when the
lower bit was sampled high and has since changed to low. That is the
carry condition for an increment. The carry can propagate through several
cells, for example from `01111` to `10000`. C05 has the base P7-controlled
transfer gate because DA0 is the low bit.

### How the programmed period stops the count

With P6 low, Q0378 and Q0427 can pull P5 down for stored `0`, count `1`.
Q0385 and Q0399 can pull it down for stored `1`, count `0`. The five
pull-down paths share a Metal runner with load Q0494, so P5 is high when
all five counter bits equal their programmed bits. C01 uses the shifted
Q0427 gate approach for the same comparator role as C05's Q0451.
[Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json)

#### Match and Clear

The 20-device bank below B05–B06 and immediately west of C01
is marked **Match and Clear** under **ANALYSIS DONE → DET.C**.
It samples the common period match, holds the counter clear,
and drives U134 and U153 toward DET.D. The Removed photo shows
the pass stripes around Q0436, Q0457 and Q0460 above the load
row. The Metal contacts locate the joins to C01 and the sample
and release routes.
[Companion die map](../AY-3-8913-companion.svg) · [Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg)

| Function | Device path |
| --- | --- |
| Sample the match | Q0417 on P5/U124 and Q0465 on P7/U109 form a series ground path from U135 through U168 when both gates are high. |
| Hold clear | Q0440 on U149 sinks U135. Q0459 on U135 sinks U149. Q0485 and Q0495 load the two nodes. |
| Release input | The divider output U56 turns on Q0428 to sink U149. |
| Drive the counter clear | Q0443 and load Q0504 invert U135 onto U121, the active-high clear on P6. |
| Reinforce clear from the phase output | C01's O3 Q0488 sinks U135 on P10/U134. |

With the loads treated as weak pull-ups, the settled relations are

```text
U135 = not ((U124 and U109) or U149 or U134)
U149 = not (U135 or U56)
U121 = not U135
```

The phase circuit uses U152 to control Q0458. That switch and
load Q0487 invert U152 onto U134. Q0430 and load Q0507 invert
U134 onto U153. The latch selects which path drives U152.

- **Run.** High U135 turns on Q0457 and Q0460, joining U152
  and U150 to U153. In the settled run state, Q0430 is off,
  so Q0486 and Q0507 hold these nodes high and U134 stays low.
- **Clear held.** With U56 low, low U135 lets U149 rise.
  Q0457 and Q0460 open. Q0486 holds U150 high, so Q0429
  pulls U151 low against load Q0496. Q0436 on U149 takes
  that low to U152. U134 rises, sinks U153 through Q0430,
  and reinforces the low on U135 through Q0488.

U134 reaches Q1771 and Q1772 in DET.D's shift-phase drivers.
U153 reaches Q1770 and Q0398. The accepted switch model gives
the following settled states with U56 low. An asserted sampled
match allows only the clear state.
[DET.D phase drivers](DET-D-noise-generator.md#shift-phase-drivers) · [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json)

| State | U135 | U149 | U121 clear | U152 | U134 | U153 |
| --- | --- | --- | --- | --- | --- | --- |
| Run | 1 | 0 | 0 | 1 | 0 | 1 |
| Clear held | 0 | 1 | 1 | 0 | 1 | 0 |

When U56 rises during clear, Q0428 pulls U149 low. While U135
is still low, both passes into U152 are off. That node can hold
its previous low level, keeping U134 high and Q0488 on. The
4,096 candidate switch assignments confirm the clear and phase
states. The corrected divider drives the sample on U54 and the
release on U56 through separate paths from decode U58. Rising U56
removes the U149 feedback through Q0428. U134 can still hold U135
low through Q0488 until U152 rises. The edge order at DET.C and
the timing that restores U152 are deferred hardware experiments.
[Clock divider output stage](reset-and-clock-divider.md#sample-output-and-downstream-clocks) · [Hardware Measurements](../AY-3-8913-functional-reference.md#remaining-timing-and-measurements)

### Noise startup at period one

Period one normally produces a first noise high between rising AY clocks 273 and 274 after warm reset. A slower start once resembled period zero after a WRITE of one. The die identifies separate read, write and reset paths, and the available evidence does not establish an additional R6 reset condition. [Divider and first noise bit](noise-start-after-reset.md)

## Connections in each cell

C04 Q0314 contains two P2-controlled switches with a common GND center. Its west channel (U1120) joins the strapped gate and channel of Q0268 and the west channel of Q0335. Its east channel (U1121) joins the strapped gate and channel of Q0284 and the east channel of Q0336. The other channels of Q0268 and Q0284 reach Vcc. The marked gate tap lies on the existing west P2 lead U1047. C04’s east P2 lead is U1052. Both are part of the photographed U96 runner. Q0280.gate and Q0290.gate retain their C05 evidence.

C04 Q0475 contains two P7/U109 switches. The center channel (U1051) reaches Q0411 right, Q0412 left, Q0449.gate, and the upper channel and gate of Q0500. Its contact at (8686, 5224) connects to the existing C03.P9 lead. C04.P9 carries U1053. The west channel (U1122) reaches Q0420.gate and Q0425 right. The east channel (U1123) reaches Q0450.gate. Q0470.gate joins P7 and Q0500’s lower channel reaches Vcc. [Both C04 traces and die photos](figures/c04-double-nmos-traces.png)

C03 Q0474 has two gates on P7/U109. The center stripe feeds the strapped gate and channel of Q0489, Q0447.gate and C02/Q0454.gate through C02.P9 on U1046. The left outer stripe U1118 reaches Q0419.gate and the right channel of Q0424. The right outer stripe U1119 reaches Q0448.gate. [Q0474 and Q0476](figures/c03-q0474-vs-c05-q0476.png) · [Q0419 and Q0424](figures/c03-q0419-q0424-channel-comparison.png)

The saved C03 trace connects the U1046 contact at (8214, 5224) to the two facing channels, Q0414 right and Q0410 left. At the other end, Q0489 has its gate and upper channel on U1046 and its lower channel on Vcc. Q0469.gate joins both Q0474 gates on P7/U109. The U1046 lead crosses C02.P9 to C02/Q0454.gate. C03.P9 carries U1051. [Saved C03 trace and both die photos](figures/c03-q0474-saved-trace.png) · [Center stripe and P9 contact](figures/c03-q0474-p9-branches.png) · [C03 and C05 channel comparison](figures/c03-q0414-q0410-channel-comparison.png)

C03 Q0311 contains two P2-controlled readback switches. One metal sheet connects both gates to P2 (local U1047, through wire U96). Both switches reach GND at the center stripe. Q0311.A reaches U1116 at the left stripe, along with the gate and strapped channel of Q0264 and the left channel of Q0333. Q0311.B reaches U1117 at the right stripe, along with the right channel of Q0327 and the strapped channel and gate of Q0283. The Q0279 and Q0289 gate assignments on these nets come from the C05 comparison. [Q0311 and its C05 counterpart](figures/c03-q0311-vs-c05-q0309.png) The Removed photo shows the right diffusion running from Q0311.B into Q0327.T0. [Q0327 and the traced Q0339 channel](figures/c03-q0327-channel-comparison.png)

C02 Q0473 has two gates on P7/U109, along with Q0467.gate. Both switches share the center U133 channel. It reaches Q0505.T0, the left channel of Q0409, Q0445.gate and C01/Q0453.gate through C01.P9. The left outer channel of Q0473.A reaches Q0422.gate on U1113. The right outer channel of Q0473.B reaches Q0446.gate on U1114. The saved C02 trace places U133 on the two facing channels, Q0408 right and Q0409 left. Q0505 has its gate and upper channel tied to U133 and its lower channel on Vcc. [Saved trace and both die photos](figures/c02-q0473-saved-trace.png) · [Q0473 comparison](figures/c02-q0473-vs-c05-q0476.png)

The unboxed transistor east of Q0422 near (7908, 5072) is the counterpart of C01 Q0423. Its electrical lookup ID is C02-OM01. Its east channel shares U1113 with Q0473.A. Its west diffusion extends down past the U132 contact to the west channel of Q0446 and connects through C01.P8. The gate reaches the optional-switch east stripe on U1115 via (7986, 5072). [Q0423 and the unboxed site](figures/c02-transfer-vs-c01-q0423.png) · [West diffusion and P8 contact](figures/c02-transfer-p8-channel.png)

C02 Q0313 contains two P2-controlled readback switches. One metal sheet connects both gates to P2 (local U1042, through wire U96). Both switches reach GND at the center stripe. Q0313.A reaches U1111 at the left stripe, along with the gate and strapped channel of Q0262 and the left channel of Q0330. Q0313.B reaches U1112 at the right stripe, along with the right channel of Q0331 and the strapped channel and gate of Q0282. The Q0278 and Q0288 gate assignments on these nets come from the C05 comparison. [Q0313 and its C05 counterpart](figures/c02-q0313-vs-c05-q0309.png)

The five north DATA strips reach the same three channel contacts in
each copy, as in Q0277/Q0287/Q0362 in C01. In C05, the Removed image
shows one continuous exposed strip through (9437, 3940) from U84 into
the old U92 reference trace. The analysis uses this local join. The
accepted frame record gives U84, and the archived terminals still
carry U92.

| Cell | P1 and DATA route | P2 lead | P5 lead | P6 lead | Optional sites |
| --- | --- | --- | --- | --- | --- |
| C01 REF | DA4 / U114, `detc-c01-path15441` | U118 | U124 | U121 | O1 Q0432, O2 Q0453, O3 Q0488 |
| C02 | DA3 / U247, `path16567` | U1042 | U1040 | U1041 | O1 Q0433, O2 Q0454 |
| C03 | DA2 / U248, `path16568` | U1047 | U1043 | U1044 | O1 Q0434, O2 Q0455 |
| C04 | DA1 / U239, `path16569` | U1052 | U1048 | U1049 | O1 Q0435, O2 Q0456 |
| C05 former REF | DA0 / U84, `path16570` | U96 | U104 | U101 | Base low-bit cell |

P3/U98, P4/U99, P7/U109 and P10/U134 are the accepted through lines.

U109 now includes the U54 divider branch at Q1796.T0 and Q1842.T0.
The sample arrives at Q0465 and the C-cell P7 accesses through this
conductor. The separate U56 release at Q0428 can remove the U149 hold
before U152 rises and U134 falls. With R6 at one, the replica's first
two matches are on clocks 8 and 16 if the divider accepts the adjacent
fall, or 9 and 17 if it waits. The pin measurements place the first
visible high much later, after 17 modeled shifts.
 [Both startup schedules](noise-start-after-reset.md#from-the-divider-to-d17)

### Shared runners and optional count switches

The November 17 check followed P2, P5 and P6 through all four cell gaps
in Metal and checked their landings in Removed. Each runner is continuous
from C01 to C05. Coordinates use native Metal-photo pixels.
 [Metal photo][metal] · [Removed photo][removed]

| Runner | Route through the row |
| --- | --- |
| P2 readback inhibit | From U96 at the east, Metal joins the folded read-disable gates at Q0309, Q0314, Q0311, Q0313 and Q0312. It jogs between y4370 and y4428 at the internal gaps. At C01's east frame, the Metal crosses near (7556.5, 4428). The saved `detc-c01-path15446` and C01.P2 circle cross at (7556.5, 4450.2). |
| P5 period match | From U124 at the west, Metal reaches the comparator branches through the vias near x7186, 7657, 8127, 8599 and 9069 at y4840. It crosses each cell gap near y4829 and caps inside the east edge of C05. |
| P6 counter clear | From U121 at the west, the lower Metal zigzag crosses the gaps near y4879–4905. Its downward tees reach Q0407, Q0408, Q0414, Q0411 and Q0415. The runner caps inside the east edge of C05. |

The 15 saved P2/P5/P6 accesses attach to their expected local paths.
The drawing and accepted catalogue still use the fragment labels in the
table above. C01.P2 attaches to the copied line at its saved offset.
[Companion die map][svg]

The longer P8 Metal near y5175 joins each O1 gate to a contact on the
inverted-sample stripe of the next lower cell. In Removed, that stripe
runs to the sample inverter's channel and the local transfer switch.
P9 takes the shorter run near y5285 from the O2 gate to the next cell's
left comparator gate. Metal turns at that gate and reaches the live-bit
via. The stripe under that via connects to the channel of the lower
cell's P6 clear switch. The via points below are approximate centres.
 [Metal photo][metal] · [Removed photo][removed]

| Cell to next lower cell | O1 gate and lower inverted-sample connection | O2 gate and lower live-bit connection |
| --- | --- | --- |
| C01 to C02 | Q0432 on U132 to Q0446's channel via (7904, 5144) | Q0453 on U133 to Q0445's gate and Q0408's channel via (7744, 5224) |
| C02 to C03 | Q0433 on U1045 to Q0448's channel via (8372, 5144) | Q0454 on U1046 to Q0447's gate and Q0414's channel via (8214, 5224) |
| C03 to C04 | Q0434 on U1050 to Q0450's channel via (8842, 5142) | Q0455 on U1051 to Q0449's gate and Q0411's channel via (8686, 5224) |
| C04 to C05 | Q0435 on U110 through C05.P12 to Q0452's channel via (9316, 5144) | Q0456 on U1053 to Q0451's gate and Q0415's channel on U108 via (9158, 5224) |

In C02–C04 the two optional switches share their west channel stripe
with the P7 clamp and the ground contact below it. Their east channel
stripe reaches the via above O1. Metal from that via reaches the
transfer-switch gate. This is the same local connection as U130 in C01.
 [Metal photo][metal] · [Removed photo][removed]

| Cell | Ground via on the west stripe | East stripe via to the transfer gate |
| --- | --- | --- |
| C02 | (7948, 5444), below Q0467 | (7986, 5072), to the unboxed switch near (7908, 5072) |
| C03 | (8418, 5444), below Q0469 | (8458, 5074), to Q0424 |
| C04 | (8890, 5444), below Q0470 | (8930, 5074), to Q0425 |

C02's feedback switch near (7898, 4674) and its transfer switch near
(7908, 5072) are visible in Removed as unboxed windows. The C02–C04
optional-switch pin connections above are photo findings. Their device
entries still show the located sites, and C01 supplies the accepted
optional pin assignments.

## Traced switches without outlines

C02-OM02 is the P4 feedback switch near (7898, 4674), corresponding to C05/Q0369. Its gate connects to U99. The west channel on U1137 shares Q0349’s channel, Q0263’s load strap and the Q0331 and Q0380 gates. The east channel on U1138 reaches Q0363 and the gate of Q0332. C02-OM01 near (7908, 5072) remains the separate transfer switch. [Metal, Removed and the reviewed paths](figures/five-unboxed-switch-traces.png)

## Datasheet cross-check and digital model

GI's register map and noise-generator text assign R6 bits 0 through 4 to
the noise period. The die matches that address, width and bit order. GI
marks R6 bits 5 through 7 unused. The upper DA clamps ground those
three bits during settled R6 readback. [GI register map and noise period, pp. 5-20 and 5-21][gi] · [Upper DA clamps](bus-control.md#upper-da-clamps)

The [R6 reset path](#write-and-reset-into-the-five-latches) gives
the register clear specified by GI. The accepted U98/U156 connection
carries the write-enable level to all five P3 switches. [GI reset, p. 5-19][gi]

For a positive period `NP`, GI specifies a divide by 16 of the input
clock followed by division by `NP`. The extracted counter increments
and compares against `NP`, then clears on a sampled match. The VHDL
model can use a prescaled tick and a period-match event. The DET.F
clock trace follows U109, which also reaches E01.P5 and F01.P3, to the
U54 driver on the divide-by-eight decoder. On the tested chip, steady shifts took 16 clocks at period one and
512 at period zero. The [slow-start comparison](#noise-startup-at-period-one) tests the fully running counter against both rates.
The timing of U56/U134 at clear release and the first internal transfer
after reset or a live write remain open. [GI noise period and bus timing, pp. 5-21 and 5-24 to 5-25][gi] · [DET.F clock trace](DET-F-tone-output-control.md#where-the-sample-phase-comes-from)

The checks covered 68 port accesses in the current SVG, all 28 C01/C05
core site pairs, the 16 decoder addresses, all 32 count transitions with
clear inactive and all 1,024 count/period pairs. The switch checks use
the photo-supported latch joins, common compare/clear lines and
interstage connections described above.

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
[svg]: ../AY-3-8913-companion.svg
[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg
