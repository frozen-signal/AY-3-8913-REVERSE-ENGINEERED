# DET.E tone and envelope period counters

DET.E holds four programmable periods and four counters. The three
12-bit rows feed the tone controls in DET.F. From top to bottom they
are channels C, B and A. The 16-bit bottom row holds the envelope
period. In all four rows the rightmost cell is bit 0. Each cell stores
one programmed bit and compares it with one counter bit.
[DET.A data and address trace][da] · [DET.B channel routes][mixer] · [GI block diagram and register map][gi]

| Row | Programmed period, octal register numbers | Row access enable | Counter control connection |
| --- | --- | --- | --- |
| E01, 12 bits | Tone C, R4 fine and R5 coarse | U77 from U203 through Q1810/Q1782 | F01, whose U264 goes to the channel C mixer |
| E02, 12 bits | Tone B, R2 fine and R3 coarse | U76 from U202 through Q1809/Q1781 | F02, whose U263 goes to the channel B mixer |
| E03, 12 bits | Tone A, R0 fine and R1 coarse | U75 from U189 through Q1808/Q1780 | F03, whose U262 goes to the channel A mixer |
| E04, 16 bits | Envelope, R13 fine and R14 coarse | U74 from U178/U179 through U213 and U227, then Q1752/Q1757 | U445 sample phase, U1007 clear and U795 match at the west end |

## E01-01 REF and the data path

The table uses the accepted E01-01 lookup names. P2/P4 receive the
two carry inputs from the cell to the right. P1/P3 take the corresponding
levels to the cell on the left. E01-01's left P1/P3 accesses are marked
NC at the end of the row.

| Port | E01-01 net | Switch-level role |
| --- | --- | --- |
| P1 | U399 | Live count bit. Q0754 inverts U398, and Q0763 pulls P1 low on clear. |
| P2 | U403 | Live count bit of the next lower stage. Q0691 inhibits transfer while it is high. |
| P3 | U400 | Complement of the sampled count bit, from Q0689 and load Q0669. |
| P4 | U402 | Inverted sample from the next lower stage. Q0704 inhibits transfer while it is high. |
| P5 | U109 | High closes the sample and counter feedback switches and inhibits count transfer. |
| P6 | U394 | High clears the counter. It acts at Q0763 in this cell. |
| P7 | U416 | Period match. Each cell can pull down the shared row track for either polarity of mismatch. |
| P8 | U77 (formerly U389 at E01-01) | Enables both period-latch access switches. |
| P9 | U393 | Inverted data lane from DET.I, through Q0838 to U390. |
| P10 | U392 | True data lane from DET.I, through Q3595 to U391. |

Q0813 and Q0825 cross-couple U390 and U391 with their VCC loads
Q0845 and Q0847. P8 enables both access switches. Q0838 passes P9 to
U390 and Q3595 passes P10 to U391. Q3595 is the switch at the east
edge of E01-01 near (8509, 8211). Its terminals are accepted in the
device catalogue, and the external P10 route is recorded separately
from E01-01's 23-site member list. [Devices](../netlist/catalogues/devices.json) and [nets][nets] · [Removed photo][removed]

```mermaid
flowchart LR
    D0["P9 · inverted data"] --- SW0["Q0838 · P8"] --- S0["U390 · inverse period bit"]
    D1["P10 · true data"] --- SW1["Q3595 · P8"] --- S1["U391 · true period bit"]
    S0 --> INV1["Q0825 / Q0847 · invert"] --> S1
    S1 --> INV0["Q0813 / Q0845 · invert"] --> S0
```

I02 gives the data polarity independently. U217 is DA6. It controls
Q1651, which sinks U801 against load Q1559. During a write, I02 passes
U217 onto I02.P4 through Q1582 and its complement onto I02.P1 through
Q1596. Those ports feed E04-02.P10/U799 and P9/U798. The same true
and inverted lanes run through the three tone rows in columns aligned
with I05–I16. The register access is a two-wire path to the held bit.
The exact read, write and precharge phases belong to the DET.I interface.
[DET.A bit order][da] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

### Fine and coarse byte selection

With U201 and U226 low, the pull-downs on U189, U202 and U203
decode the three upper address bits as 000, 001 and 010.
The three outputs select whole tone rows. U178 and U179 decode the
complete envelope addresses $0B and $0C. Either of these pulls U213
low through Q1813 or Q1812, which enables the envelope row through
U227 and the U74 drivers. [Devices](../netlist/catalogues/devices.json) and [nets][nets]

| Local high-true decode | Address test with the shared inhibits released | Mismatch gates before the common inhibits |
| --- | --- | --- |
| U189 | $00/$01 | Q1851/U175, Q1877/U177, Q1909/U222 |
| U202 | $02/$03 | Q1852/U175, Q1878/U177, Q1914/U223 |
| U203 | $04/$05 | Q1853/U175, Q1890/U221, Q1907/U222 |
| U178 | $0B | Q1862/U176, Q1882/U177, Q1915/U223, Q1938/U225 |
| U179 | $0C | Q1861/U176, Q1889/U221, Q1906/U222, Q1932/U224 |

The byte decode is separate from the row decode. U181 selects the
even tone addresses and uses the R6 select U188 to exclude $06. U182
selects the odd tone addresses and uses the R7 select U174 to exclude
$07. U181 and U178 share the low-byte control path through U170 and
the U195 drivers. U182 and U179 share the high-byte path through U169
and the U800 drivers. U180 also clamps these interface controls.
Thus a fine tone access uses I09–I16, and a coarse tone access uses
I05–I08 via the high byte. The four leftmost I columns only reach the
16-bit E04 row. [DET.A byte trace][da] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

## Count, carry and compare

In E01-01 the counter's internal held node is U401. Q0744 and Q0667
invert it onto U398. Q0754 and Q0668 invert that level again onto
P1/U399, with Q0763 able to clear P1 on P6.

```mermaid
flowchart LR
    X["Held bit · U401"] --> I1["Q0744 / Q0667 · invert"] --> XB["U398"]
    XB --> I2["Q0754 / Q0668 · invert with P6 clear"] --> Q["P1 · live count"]
    Q --- H["Q0722 · P5 high"] --- X
    Q --- S["Q0721 · P5 high"] --- SV["U419 · sample"]
    SV --> I3["Q0689 / Q0669 · invert"] --> SB["P3 · inverted sample"]
    SB --- T["Q0739 · U395"] --- X
    EN["Q0670 load, Q0691 / Q0704 / Q0727 pull-downs"] --> T
```

With P5 high, Q0722 closes the holding loop, Q0721 captures the live
count, and Q0727 holds the transfer gate off. While P5 is high, a
clear on P6 forces the live bit, held bit and sample low. With P5 low,
load Q0670 can raise U395 and enable Q0739. In an ordinary cell that
also requires P2 and P4 low. The next lower bit must have been sampled
high and then fallen low. That condition carries an increment into
the next cell to the left. It can propagate through several cells, as
in count $00F becoming $010. [Devices](../netlist/catalogues/devices.json) and [nets][nets] · [Metal photo][metal]

The two comparison branches pull P7 low for opposite mismatches.
Q0778 and Q0819 conduct together for count 1 and stored period 0.
Q0791 and Q0799 conduct together for count 0 and stored period 1.
Their gates use the true and inverted count and period nodes above.
The two switches coupled to P7 share the exposed branch at the via
near (8399, 7789). When the counter is settled, all 12 or 16 cells
release P7 high only for exact equality. [Removed photo][removed] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

### What changes at the right end

E01-12 END REF retains the two data switches, the period latch and
both comparison branches. The ordinary Q0691 and Q0704 positions are
omitted at the end of the carry chain. Its U424 transfer enable
therefore needs only its load Q2066 and the P5-controlled pull-down
Q2111. Q2121 transfers the complement of the sampled bit when P5
falls, making this the bit that toggles on each clear-free step.
Q2088 inverts the sample U421 onto U422. These changes account for
the 22-device end circuit shared by the four row ends.

Both drawings and the live catalogue distinguish the count bit,
its complement and the row clear. The earlier E01-12 U420 group
contained all three, and promotion 40 aliased the group to U394
on the P6 stripe. The correction keeps U420 for the live count,
assigns U1083 to the inverted count and keeps U394 on clear. It
removes the false junction at the Metal crossing and trims the
inverted-count route to the Q2142 gate branch.
 [Metal photo][metal] · [Removed photo][removed]

| Conductor | Accepted E01-12 terminals | Native photo evidence |
| --- | --- | --- |
| Live count, P1/U420 | Q2069.G/T0, Q2105.T0, Q2110.T1, Q2142.T0, Q2144.T0 and Q2157.G | Upper P1 Metal turns into Q2069 near (12985, 7110). The exposed center strip continues through the two pull-downs and reaches the lower Metal gate return through the via near (12949, 7840). |
| Inverted count, U1083 | Q2056.G/T0, Q2134.T0, Q2142.G and Q2162.G | Left strip descends from Q2056 and Q2134 to the via near (12864, 7607). The Metal spur near y7559 reaches Q2142's gate. The strip continues to the left lower via near (12882, 7840) and the Q2162 gate return. |
| Row clear, P6/U394 | Q2144.G | The separate horizontal Metal near y7674 approaches Q2144 from below. Q2144's channel on the center strip pulls the live count down. |

The capital G in the table denotes a gate. P5/U109 still reaches
Q2105, Q2110 and Q2111. At the E01-11/12 boundary, the upper P2 to
P1 connection carries the live bit on U420. The lower P4 to P3
connection carries the inverted sample on U422. The remaining
END differences are in the
external leads, including the E02-12 P8 jog and the two capped north
data accesses at E01-12.

## Connections across and between the rows

I checked the two carry routes at each of the 48 gaps. The top Metal
span runs from the left cell's P2 gate to the right cell's P1 load
return. The lower one joins the left P4 gate to the right P3 via.
Each entry is in P2/P1, then P4/P3 order. The final connection in each
row reaches its low-bit variant. [Metal photo][metal]

| Cell gap within a row | E01 | E02 | E03 | E04 |
| --- | --- | --- | --- | --- |
| 01–02 | U403 / U402 | U756 / U757 | U762 / U763 | U786 / U790 |
| 02–03 | U408 / U409 | U684 / U683 | U672 / U671 | U787 / U788 |
| 03–04 | U691 / U692 | U687 / U686 | U673 / U674 | U782 / U781 |
| 04–05 | U604 / U608 | U616 / U617 | U628 / U629 | U783 / U784 |
| 05–06 | U605 / U606 | U621 / U620 | U633 / U632 | U768 / U769 |
| 06–07 | U602 / U601 | U590 / U589 | U576 / U575 | U660 / U659 |
| 07–08 | U603 / U600 | U591 / U588 | U577 / U578 | U661 / U662 |
| 08–09 | U508 / U511 | U520 / U522 | U532 / U536 | U640 / U641 |
| 09–10 | U509 / U510 | U521 / U525 | U533 / U534 | U645 / U644 |
| 10–11 | U507 / U506 | U501 / U500 | U495 / U494 | U566 / U563 |
| 11–12 | U420 / U422 | U469 / U470 | U474 / U475 | U567 / U565 |
| 12–13 | — | — | — | U544 / U546 |
| 13–14 | — | — | — | U545 / U548 |
| 14–15 | — | — | — | U489 / U488 |
| 15–16 | — | — | — | U479 / U480 |

Across the cells, P7 is the Metal stripe immediately below the broad
ground band. The row check followed this stripe through each cell's
Metal landing. In Removed, the contact leads to the local comparison
branch, including the previously held tees at E01-11 near (12646, 7788)
and E04-01 near (6708, 11912). Each row has one continuous match runner.
The table maps the saved P7 labels onto those four runners.
[Metal photo][metal] · [Removed photo][removed]

| Row | West match and approximate y | Saved P7 labels west to east |
| --- | --- | --- |
| E01 | F01.P5/U416, y7790 | U416, U689, U611, U613, U594, U595, U517, U516, U503, U429 |
| E02 | F02.P5/U968, y9166 | U968, U760, U678, U681, U625, U624, U582, U583, U528, U529, U497, U473 |
| E03 | F03.P5/U970, y10542 | U970, U766, U666, U667, U635, U636, U570, U571, U539, U540, U491, U478 |
| E04 | Q1389.T0/U795, y11918 | U795, U794, U776, U777, U772, U655, U656, U647, U648, U558, U559, U553, U552, U485, U483 |

| Row | P5 sample tracks | P6 clear | P8 access enable |
| --- | --- | --- | --- |
| E01 | U109 to F01.P3 and DET.C P7. | U394 from F01.P4. | U77. |
| E02 | U764 from F02.P3 through both E02-09.P5 accesses to the east end. U966 was the west-span label. | U967 from F02.P4. | U76. |
| E03 | U764 through the row and around the east turn shared with E02. The accepted west fork at (8,105, 10,123) joins the F03.P3 branch, formerly U971. | U969 from F03.P4. | U75. |
| E04 | U445 west from the U1015/Q1116 circuit. The Metal bend through E04-15 joins the U481 span entering E04-16. | U1007 from Q1216/Q1217. | U74. |

In E02-09, P5.A and P5.B share the Metal between `review20-path443` and `review20-path444`. On the original photo grid the three gate centers, west to east, are Q2301 (11643, 8752), Q2287 (11719, 8744) and Q2296 (11867, 8771). [Annotated Metal and Removed views](figures/e02-09-p5-gates.png)

Q2301 has both channel connections. Its west channel (T0) reaches Q2269.gate on local net U1103. Its east channel (T1) shares U520 with the north channel of Q2287 (T1). Follow U520 north to the lower channel of Q2253 (T0) and its gate. The Metal entering E02-09.P1 from the west reaches the same contact near (11704, 8492). To the south, U520 reaches the west channels of Q2323 and Q2332 (both T0), then crosses to Metal at (11680, 9214) and ends on Q2342.gate. [Metal and Removed channel traces](figures/e02-09-channel-contacts.png)

Q2287’s south channel (T0) shares U1104 with the lower channel of Q2310 (T0). Metal leaves their diffusion contact at (11720, 8822) and runs west to Q2318.gate.

Q2296’s west channel (T1) shares GND with the west channels of Q2265 and Q2276. The common diffusion reaches the horizontal GND Metal at (11764, 9096) and (11870, 9096). Their east channels (T0) share U1105 with the lower channel and gate of Q2255. At (11870, 8978) that strip meets the Metal return to Q2310.gate. Q2301, Q2287 and Q2296 now each have a gate and both channels individually traced. [Q2287 and Q2296 in Metal and Removed](figures/e02-09-q2287-q2296-channels.png)

Q2310’s upper channel (T1) reaches the P3 contact near (11790, 8680). In Removed, the active stripe continues through Q2269’s west channel (T0) to Q2254’s lower channel (T0). Metal straps that channel to the Q2254 gate at the contact near (11778, 8494). The westbound Metal from the P3 contact joins the existing U522 lead between E02-09.P3 and E02-08.P4. Q2310 now has its gate on U1105, its lower channel on U1104 and its upper channel on U522. [Q2310 upper channel in Metal and Removed](figures/e02-09-q2310-upper-channel.png)

Q2269’s east channel (T1) is on GND. In Removed, it shares a continuous diffusion island with Q2265’s west channel. Following that island south reaches the contacts at (11764, 9096) and (11870, 9096). Metal shows both on the horizontal GND rail. Q2269’s west channel (T0) is on U522 and its gate is on U1103. [Q2269 in Metal and Removed](figures/e02-09-q2269-ground.png)

The matching bend in E04-15 runs near
(12509, 11503) to (12582, 11500) between `review20-path407` and
`review20-path400`. The latter segment crosses into E04-16. The
P5 tap to Q2302 in E02-05 is visible on the east gate plate near
(10170, 8770).
[Metal photo][metal] · [Removed photo][removed]

P6 branches north from its horizontal runner to the clear gate in
all 52 cells. The four runners are near y7674, y9049, y10425 and
y11801. E01-12 uses the separate U394 Metal approach to Q2144 from
below. Its inverted count stripe is U1083.
[Metal photo][metal]

At the E01 west end, Q0771 sinks U397 on match. Q0736 passes
that low level when P5 is high, setting the F01 U386/U387 latch.
With U386 low, Q0700 releases the loaded U394 clear line high. U384
opens the reset-release path through Q0726 on the other phase. This
establishes how a DET.E match resets its counter at the F01 interface.
The two lower tone rows have the same three kinds of external leads
to F02 and F03. Their internal controller timing belongs to DET.F.
 [Devices](../netlist/catalogues/devices.json) and [nets][nets]

At E04 the P7 conductor reaches the lower channel of Q1389 via the
contact near (6396, 11722). The DET.J photo trace supports a short
Metal bridge there from U795 to the Q1389 gate on U1008. The
U1008 return goes to Q1233. Q1233 and the P5-controlled Q1234
can pull U999 low. That turns Q1217 off, letting Q1216 raise
E04.P6/U1007. The pulse edges remain open.
 [DET.J match and clear](DET-J-envelope-generator.md#period-match-clear-and-step)

### Accepted P8 row runners

P8 runs across the two lower period-access gates in each cell.
The November 17 integration closed nine user-confirmed intervals
and the two intervals with visible Metal edges in E02-10 and
E03-08. The E02-01 west span reaches the local cap inside the frame.

| Row | Accepted P8 enable | Former fragment labels |
| --- | --- | --- |
| E01 | U77 | U389, U592, U519, U502 |
| E02 | U76 | U581, U531 |
| E03 | U75 | U665, U569, U542 |
| E04 | U74 | U556 |

The former labels are searchable aliases. The integration record
lists each bridge, the native endpoints and the evidence used.

### The three bits in a live R0 write

In this example, Channel A's R0 changes from `$70` to `$A0` with R1
at zero. The host had already latched address 0. U189 selects row E03
through Q1808/Q1780 on U75 (P8). When BDIR rises with BC1 low, the
qualified write U32 pulls U37/U180 low through the bus write driver.
U181 selects the even tone byte. With U170 and U180 low, the low-byte
driver raises U195 (P5 on I09–I16). The selected cells now drive the
true and inverted data lanes into the open period-latch switches.
[Bus command and write driver](DET-A-address-check.md) · [Byte driver and write switches](DET-I-period-register-interface.md#how-the-two-byte-controls-are-made)

| R0 bit at count `$070` | DA net and write cell | Write switch pair | Inverted / true at I (P1/P4) | Inverted / true at E03 south (P9/P10) | Match stripe west / east (P7) |
| --- | --- | --- | --- | --- | --- |
| 7, 0 → 1 | U218, I09 | Q1595 / Q2825 | U816 / U817 | E03-05, U737 / U738 | U635 / U636 |
| 6, 1 → 0 | U217, I10 | Q2833 / Q2826 | U818 / U819 | E03-06, U739 / U740 | U636 / U570 |
| 4, 1 → 0 | U114, I12 | Q2835 / Q2831 | U822 / U823 | E03-08, U742 / U743 | U571 / U539 |

The first pair of lane labels is at I, the second at E03 after the
lanes pass through E04. At the E01-01 reference, Q0838 passes P9 into
the inverted storage node U390, and Q3595 passes P10 into the true
node U391. With count held at `$070`, bit 7 can now pull the match
line low through the count-0/stored-1 branch (Q0791 and Q0799 in the
reference). Bits 6 and 4 can each pull it low through the opposite
branch (Q0778 and Q0819). Bit 5 stays high. One conducting branch
suffices to cancel equality. Simultaneous switching of all three bits
is unnecessary. [Reference circuit and net catalogue][nets]

On the Metal photo the stripe just below the wide ground rail runs
west through all three cells to F03.P5/U970. The Removed photo shows
the contact and the two compare paths beneath each landing. The
catalogue retains local labels for the spans in the table. In E03-06
the count-1 and stored-0 windows line up with Q2521 and Q2556.
In E03-08 they line up with Q2522 and Q2552. The count-0/stored-1
branch in E03-05 lines up with Q2531 and the single photographed
window at Q1199. Its E02-09 counterpart is Q2358. Q1201 marks an adjacent
non-transistor outline. The next vertical switch is Q2531.
[Side-by-side Metal and Removed photos](figures/e03-05-q1199-q1201-vs-e02-09-q2358.png)
[Matched photo details](figures/tone-write-match-photos.png) · [Match stripe across the row](#connections-across-and-between-the-rows) · [Channel A match capture](DET-F-tone-output-control.md#which-tone-edge-follows-a-live-r0-write)

### When bit 6 rises at count 32

Changing a fine period from `$20` to `$60` leaves every bit except bit 6
alone. At the old count of 32, bit 6 is zero. Its count-zero switch is
already on. Writing a one turns on the second switch in series and gives
the row's match line a path to ground. Both the tone A row and the
envelope row have this path. Whether the old event still happens depends
on whether its controller has already captured the match.

Both WRITEs use DA6/U217 at I10.P7. R0's even-byte decode U181 and
R13's fine-byte decode U178 converge on U170. With the WRITE inhibit
U180 low, U195 enables the same I10 write pair. The true lane rises
through the Q2826 position. The inverse lane is driven low through the
Q2871/Q2810 inverter and Q2833 positions. P1/P4 at I10 join P9/P10
at the south of E04-10 on U818/U819 (`review23-path744/745`). The
same two columns continue north to E03-06 on U739/U740
(`review20-path661/662`). Each row taps the columns through its own
access switches. The R0 address opens U75 in E03, and the R13 address
opens U74 in E04. Each selected latch receives both polarities, so
either the rising true lane or the falling inverse lane can start it
switching. The data reaches tone A without going through the envelope's
storage latch. [Byte driver and I02 reference](DET-I-period-register-interface.md) · [Row decoding](#fine-and-coarse-byte-selection) · [Vertical data lanes](#vertical-data-lanes)

| Part of the path | E01-01 reference | Tone A, E03-06 | Envelope, E04-10 |
| --- | --- | --- | --- |
| Inverse / true period access | Q0838 / Q3595 | Q2581 / Q2567 | Q2755 / Q2756 |
| Count-zero / stored-one switches | Q0791 / Q0799 | Q2532 / Q2536 | Q2715 / Q2721 |
| Count-one / stored-zero switches, for the reverse mismatch | Q0778 / Q0819 | Q2521 / Q2556 | Q2708 / Q2736 |
| P7 match landing, native pixels (approx.) | (8399, 7789) | (10524, 10543) | (10524, 11918) |

The E01-01 terminals identify the switch roles. U398, the complement
of the live count bit, enables Q0791 between P7/U416 and U418. The true
stored bit U391 enables Q0799 between U418 and ground. In each target
cell the Removed photo shows the fork below the P7 contact and the short
diffusion joining the count-zero window to the stored-one window. From
the other side of the stored-one window the common diffusion continues
to a contact under the broad ground rail. The opposite pair stays open
at its count-one switch during this WRITE. [Accepted reference terminals][nets] · [Removed photo][removed]

![Native Metal and Removed crops of the reference, tone and envelope cells. The upper row marks the return from the true storage contact to its comparison gate. The lower row marks the two series switches between the row-match contact and ground.](figures/matched-period-bit6-paths.png)

The November 14 review had left the exact turn in the stored-bit return
open in **both** target cells. On Removed, the latch side of the eastern
write switch (W) branches to the right-hand contact (V on Metal).
From V the Metal runs north, turns west at T, then widens into the
stored-one gate (S). The turn is near **(10581, 10777)** for tone and
**(10582, 12150)** for envelope. The separate strip just below it
leads back to the other latch node. Following the edges around the
turn on each original resolves the conductor for this comparison.
The target Q numbers locate corresponding photographed windows. The
accepted individual terminals are those of E01-01, and the accepted
external routes identify the two target rows.

**Where the two decisions separate.** On tone A, P7 leaves E03-06 on
its west span U636 and reaches F03.P5/U970. Q1168 loads the runner,
Q1173 senses it, and Q1133 on U764 passes a match into the Q1105/Q1111
feedback pair. These F03 positions correspond to the accepted F01
circuit. On the envelope, the separate E04 runner leaves E04-10
on U648 and reaches Q1389 on U795. The short Metal at Q1389 joins the
match contact to the U1008 gate lead that controls Q1233. The catalogue
retains both net labels there. Q1234 samples the result on U445 into
U999, where Q1236 can hold it through the rest of the sample. In this
R13 example U445 comes from U764 through Q1106, U1015 and Q1116. The shape
restart input is inactive. The target is the second period match, which
allows the envelope's first upward level step after wrap.

[Tone sense and retention](DET-F-tone-output-control.md#which-tone-edge-follows-a-live-r0-write) · [Envelope period match](DET-J-envelope-generator.md#period-match-clear-and-step)

The two rows share a write lane but have separate match controllers. A write to bit 6 can therefore preserve the old tone edge and postpone the envelope step. The delays of the individual storage nodes and feedback switches remain unknown.

### Vertical data lanes

For each of the 12 overlapping columns, the accepted P9/P10 south
leads at E01, E02 and E03 use the same net as the corresponding
north lead in the next row. That is 72 inter-row connections.
The four extra E04 cells start their data lanes at E04. Below E04,
both lanes reach the corresponding DET.I cell. This table gives the
lookup pair at the I boundary and the resulting bit significance.
 [DET.A byte trace][da]

| E04 column and I cell number | Period bit | Data bit | P9 / P10 at I |
| --- | ---: | --- | --- |
| 01 | 15 | DA7 | U804 / U805 |
| 02 | 14 | DA6 | U798 / U799 |
| 03 | 13 | DA5 | U806 / U807 |
| 04 | 12 | DA4 | U808 / U809 |
| 05 | 11 | DA3 | U393 / U392 |
| 06 | 10 | DA2 | U810 / U811 |
| 07 | 9 | DA1 | U812 / U813 |
| 08 | 8 | DA0 | U814 / U815 |
| 09 | 7 | DA7 | U816 / U817 |
| 10 | 6 | DA6 | U818 / U819 |
| 11 | 5 | DA5 | U820 / U821 |
| 12 | 4 | DA4 | U822 / U823 |
| 13 | 3 | DA3 | U824 / U825 |
| 14 | 2 | DA2 | U826 / U827 |
| 15 | 1 | DA1 | U828 / U829 |
| 16 | 0 | DA0 | U830 / U831 |

The current SVG has 771 attached and 61 explicit NC accesses for
these 52 cells. Every attached access matched its promotion 40 frame
route. P1/P3 at the left ends and P2/P4 at the right ends account for
the carry termination marks. Row 1 has capped upper data approaches,
and the four extra E04 cells also have capped upper data approaches.
Physical taps and source-outline questions retain their individual
records, including the east switch at E03-01, the Q0727-position
window at E04-08, and the confirmed non-transistor outline Q1201 at
E03-05.

### E02-09 transistor connections

All 24 devices in E02-09 have individually traced gate and channel connections. The Removed photo shows the diffusion between terminals. Metal identifies the gate leads and the contacts to the signal and supply conductors. Q2318’s east channel (T1) reaches the GND contact at (11656, 9096). The four upper loads share VCC, as do the inward-facing channels of the two bottom loads. [Annotated Metal and Removed photographs](figures/e02-09-complete-cell.png)

Follow P7 through the contact at (11798, 9162) to Q2342.T1 and Q2351.T1. The two vertical data lanes reach Q2393.T0 on P9 and Q2394.T1 on P10. The physical catalogue joins U529 to U528 at P7, U719 to U706 at P9, and U718 to U707 at P10. The whole-chip EDIF calls these three conductors U968, U824 and U825, respectively. P2 reaches Q2265.gate, P4 reaches Q2276.gate, P6 reaches Q2332.gate, and P8 reaches Q2393.gate and Q2394.gate.

The table uses physical catalogue labels. T0 and T1 are unordered channel terminals.

| Device | Gate | T0 | T1 |
| --- | --- | --- | --- |
| Q2250 | U1106 | U1106 | Vcc |
| Q2253 | U520 | U520 | Vcc |
| Q2254 | U522 | U522 | Vcc |
| Q2255 | U1105 | U1105 | Vcc |
| Q2265 | U521 | U1105 | GND |
| Q2269 | U1103 | U522 | GND |
| Q2276 | U525 | U1105 | GND |
| Q2287 | U764 | U1104 | U520 |
| Q2296 | U764 | U1105 | GND |
| Q2301 | U764 | U1103 | U520 |
| Q2310 | U1105 | U1104 | U522 |
| Q2318 | U1104 | U1106 | GND |
| Q2323 | U1106 | U520 | GND |
| Q2332 | U967 | U520 | GND |
| Q2342 | U520 | U1108 | U528 |
| Q2351 | U1106 | U1107 | U528 |
| Q2358 | U1110 | U1107 | GND |
| Q2363 | U1110 | U1109 | GND |
| Q2371 | U1109 | U1108 | GND |
| Q2380 | U1109 | U1110 | GND |
| Q2393 | U76 | U706 | U1109 |
| Q2394 | U76 | U1110 | U707 |
| Q2398 | U1110 | U1110 | Vcc |
| Q2412 | U1109 | U1109 | Vcc |


### E02-10 reference mapping

E02-10 uses the 24-transistor circuit traced in E02-09. The EDIF retains the E02-10 device labels and maps all 72 terminals through their photographed counterparts. Its eight internal conductors have instance-local names, from `E02-10::U1103` through `E02-10::U1110`. For example, Q2403 and Q2404 are the two bottom loads in E02-10. Their gate straps reach separate storage nodes, just as Q2412 and Q2398 do in E02-09. [Paired Metal and Removed photos](figures/e02-09-e02-10-comparison.png)

| Port | E02-09 | E02-10 |
| --- | --- | --- |
| P1 / P3, west carry | U520 / U522 | U521 / U525 |
| P2 / P4, east carry | U521 / U525 | U501 / U500 |
| P5 / P6, sample and clear | U764 / U967 | U764 / U967 |
| P7 / P8, match and access enable | U968 / U76 | U968 / U76 |
| P9 / P10, inverted and true data | U824 / U825 (bit 3) | U826 / U827 (bit 2) |

## Traced switches without outlines

E03-01-OM01 is the east data switch near (8505, 10961). P8/U75 drives its gate. Its west channel on U1139 reaches Q1243’s load strap and Q1218’s channel, and its east channel meets P10/U392. The west data switch Q1225 connects its separate P9/U393 lane to U1140. E04-08-OM01 is the third P5 pull-down near (9744, 11509). P5/U445 drives its gate, its west channel is grounded and its east channel shares U1141 with Q1301, Q1329, the Q1289 load and Q1370’s gate. The two neighboring P5 switches also have independently traced branches, U1142 to Q1316’s gate and U1143 to Q1375’s gate. [Metal, Removed and the reviewed paths](figures/five-unboxed-switch-traces.png)

## Datasheet cross-check and VHDL model

GI's register map and period diagrams agree with the three 12-bit tone
periods and the 16-bit envelope period. The tone fine registers each
hold eight bits and the coarse registers each use the lowest four
data bits. The envelope uses two full bytes. GI labels them R13/R14
in octal, at bus addresses $0B/$0C. The E rows' widths, byte
order and decoder tests reproduce that map. [GI datasheet, pp. 5-20 and 5-21][gi]

For positive programmed periods GI specifies a full tone square-wave
frequency of input clock divided by 16 and by the tone period. The
envelope section gives an envelope-period rate of input clock divided
by 256 and by the programmed envelope period. These are external
division targets. A DET.E sample phase, a period match and a complete
tone waveform cycle are distinct events. The DET.F trace locates the
divide-by-eight decode feeding the U109 sample line. DET.J advances the
16-state envelope on every second period match. The exact compare and
clear timing and the timing immediately after reset or a live register
write remain open. [GI datasheet, p. 5-21][gi] · [DET.F clock trace](DET-F-tone-output-control.md#where-the-sample-phase-comes-from) · [DET.J step divider](DET-J-envelope-generator.md#period-match-clear-and-step)

For VHDL, the ideal DET.E behavior consists of a writable unsigned
period, a counter that increments on a completed transfer when clear
is inactive, and an equality comparator. The controller must retain
the sampling and clear boundary. The die's comparator sees the
stored period directly, so a write can change the comparison before
the following counter interval has finished. At a 1.790 MHz input clock and period zero, Channel A changes level about every 18.31 ms, consistent with a full 12-bit wrap. A zero envelope period likewise counts through all 65,536 values. The exact internal timing of match and clear release remains open.

The ideal switch checks covered all 4,096 12-bit and 65,536 16-bit
count transitions, including wraparound, all four bit combinations
in the comparator, and all 16 decoder addresses with the shared
inhibits released. These checks use the corrected end-cell nets and
the photo-supported shared match tracks.

[da]: DET-A-address-check.md#evidence-for-bit-order
[mixer]: DET-B-mixer-enable.md#the-three-mixers-and-dac-banks
[nets]: ../netlist/catalogues/nets.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
