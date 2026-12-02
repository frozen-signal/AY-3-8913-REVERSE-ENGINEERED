# DET.I period register interface

DET.I connects the eight internal DA lines to the programmed-period
latches in DET.E. I01–I08 serve the high byte and I09–I16 serve the
low byte. A write drives two complementary lines into each selected
period latch. A read senses the inverted line and returns the true
value to DA. A shared Metal runner precharges both lines during the
address-latch phase. [DET.A bus controls][da] · [DET.E latches and vertical lanes][det-e]

## I02 REF

| Port | Net | Function at I02 |
| --- | --- | --- |
| P1 | U798 | Inverted period data. Q1596 drives it during write and Q1605 senses it during read. It reaches E04-02.P9. |
| P4 | U799 | True period data. Q1582 drives it from DA6 during write. It reaches E04-02.P10. |
| P5 | U800 | High enables the two write switches Q1596 and Q1582. |
| P6 | U172 | High inhibits readback by turning on Q1610 and Q1611. |
| P7 | U217 | Internal DA6, the shared write input and readback output. |
| P8 | U973 | High precharges both period lines through Q1524 and Q1525. |

```mermaid
flowchart LR
    DA["P7 / U217 · DA6"] --- WT["Q1582 · P5 high"] --- T["P4 / U799 · true"]
    DA --> INV["Q1651 + Q1559 · invert"] --> DQ["U801"] --- WN["Q1596 · P5 high"] --- N["P1 / U798 · inverse"]
    V["VCC"] --- PT["Q1525 · P8 high"] --- T
    V --- PN["Q1524 · P8 high"] --- N
    N --> UP["Q1605 + Q1611 + Q1543 · NOR"] --> GUP["U803 enables Q1567 · VCC to DA6"] --> DA
    UP --> DOWN["Q1659 + Q1610 + Q1538 · NOR"] --> GDN["U802 enables Q1642 · DA6 to ground"] --> DA
    INH["P6 / U172 · readback inhibit"] --> UP
    INH --> DOWN
```

On write, Q1582 passes DA6 straight to P4. Q1651 and load Q1559
invert DA6 on U801, which Q1596 passes to P1. The two DET.E access
switches connect those levels to the selected latch while its
own P8 row enable is high.

For readback, P5 is low and the selected latch provides the two
levels through the same row switches. With P6 low and P1 low,
U803 goes high and Q1567 pulls DA6 high. With P6 low and P1 high,
U803 falls, U802 rises, and Q1642 pulls DA6 low. A high P6 grounds
both driver gates. The settled sense relations are
`U803 = not (P1 or P6)` and `U802 = not (U803 or P6)`.
DET.A controls when the package DA pins drive.
 [Accepted nets][nets]

## How the two byte controls are made

With the common inhibit U201 low, U181 selects the even tone
addresses `$00/$02/$04` and U182 the odd tone addresses
`$01/$03/$05`. The U188 and U174 branches exclude `$06` and
`$07` respectively. U178 selects envelope fine at `$0B` and U179
selects envelope coarse at `$0C`. The row decoders select the
corresponding DET.E latch row. Byte selection separately determines
which eight DET.I columns can drive or sense it. These drivers are
marked **Byte Access** under **ANALYSIS DONE → DET.I**.
[Register-select matrix](register-address-latch-decoder.md#address-bits-and-the-select-matrix) · [DET.E decoder][decode] · [Accepted nets][nets]

| Byte control | Device path |
| --- | --- |
| High-byte P5, U800 | Q1835 and Q1884 sink U169 on U179 and U182. Q1817 loads U169. Q1927 on U169 and Q1950.A on U180 can sink U800. The same two conditions sink U193 through Q1937 and Q1950.B. Load Q2014 raises U193 when both are released, and Q2003 passes VCC to U800. |
| Low-byte P5, U195 | Q1841 and Q1886 sink U170 on U178 and U181. Q1818 loads U170. Q1952 on U170 and Q1867 on U180 can sink U195. Q1966 and Q1951 sink U194 under the same conditions. Load Q2019 and Q2000 provide the complementary VCC path. |
| High-byte P6, U172 | Q1836 or Q1898 grounds U219 on U179 or U182. Q1868 passes the low to U173 when U183 is high. Q1814 loads U173. Q1965/Q1997 and Q1924/Q1795 copy that polarity through U196 to U171. The photo join at U171 feeds U172. |
| Low-byte P6, U200 | Q1843 or Q1895 grounds U220 on U178 or U181. Q1869 passes the low to U198 when U183 is high. Q2005 loads U198. Q1999 raises U200 when U198 is high. Q1960 and load Q1994 invert U198 onto U197 so Q1953 pulls U200 low when U198 is low. |

Three route continuations connect these drivers to the accepted
local nets. Coordinates in this note use the Metal photo.

- **U180 to U37.** The U37 Metal bend meets the contact near
  (9920, 3830). The Removed stripe turns down to the contact
  near (9870, 5180). Its Metal runner goes to Q0416 and the
  U180 route to the byte write drivers.
- **U160 to U33.** The neighboring U33 bend meets the contact near
  (9846, 3900). A separate Removed stripe drops to the contact
  near (9715, 5220). The Metal continues to the Q0431 and Q0477
  gate approaches on U160.
- **U172 to U171.** The U172 Metal runner ends on the contact near
  (10908, 5914). The exposed stripe continues south to the right
  channel of Q1924 on U171.

[Metal photo][metal] · [Removed photo][removed] · [Accepted nets][nets]

Q0477 and load Q0503 give `U183 = not U160`. The photo joins
therefore give the following settled controls, with the U-numbers
above locating the accepted conductor fragments.

```text
high_byte_selected = U182 or U179
low_byte_selected  = U181 or U178

P5 = byte_selected and not U37
P6 = not (byte_selected and not U33)

U37 = not (U32 or R4)
U33 = BDIR or R4
```

A qualified write U32 opens P5 on the addressed byte and keeps
P6 high. While BDIR is low and reset is released, the selected
byte can present its data internally. DET.A qualifies the external
READ. In reset, the mismatch branches and U201 go low, both
envelope-byte selects rise, and all four row enables are available.
U37 falls to turn on both byte write paths while U33 inhibits
readback. DET.A forces DA low and the period latches clear.
[DET.A bus and reset controls][da] · [DET.B shared bus equations][bus]

The local switch check covered all 64 combinations of the four
byte selects and U160/U180. It confirmed that P5 opens only for a
selected write byte and that P6 falls only for a selected read
byte. Each byte's read and write paths preserve the polarity in
the table above.

## When the period lines precharge

The **Period-Line Precharge** group under **ANALYSIS DONE → DET.I**
marks the U78, U228 and U226 drivers northeast of the address
latches. P8 is U226 at the east feed. The narrow Metal near y12555 runs
through both byte groups. It meets the U973 reference span on the
same runner on the west, and stops at the first precharge gate
in I01 near (6465, 12556). At the east the lead turns down to the
contact near (13274, 12642) before it continues to the U226 drivers.
The Metal crosses I08/I09 continuously while P5 and P6 end on
either side of that boundary. [Metal photo][metal] · [Removed photo][removed]

Q1742 loads U78. Q147, Q1741, Q1743 and Q1746 ground it whenever
one of the four period row enables U74–U77 is high. Q1820 also
grounds it when U30 is high. Q1791 and Q1815 invert U78 onto U228.
Q1792 then raises U226 on U78 and Q1785 grounds U226 on U228.
U226 in turn inhibits the period-row decoders through Q1954–Q1958.
The 32 settled switch cases give `U226 = not (U30 or U74 or U75 or U76 or U77)`.

1. During address latch, N11 brings U30 low through Q84. Q2020
   opens and Q2021 raises U201, causing the row selects to release.
   With the row enables low, U78 and U226 rise. Both lines in each
   column charge toward VCC while the period latches are isolated.
2. When address latch ends, U30 rises. Q1820 pulls U78 low and
   Q1785 pulls U226 low. Q2020 can now pass the address qualifier
   onto U201. The decoded period row can connect its stored
   value to the columns after the precharge path releases.
3. In the held-address phase, a subsequent write or read uses P5
   or the P6-controlled sense drivers. The row latches retain the
   period between writes. Their selected low side discharges the
   corresponding precharged line during readback.

The conductor trace and switch states establish the sequence.
Propagation delays between precharge release, row selection and
valid DA levels remain open. [DET.A address latch][da] · [Accepted nets][nets]

## Connections across the 16 cells

Each row below gives the drawn P1/P4 pair to P9/P10 of the
same-numbered E04 cell and the P7 branch to the internal DA bus.
For I05–I16 the pair also extends through the three tone rows,
with I05 on E01-01, E02-01 and E03-01. I01–I04 reach the envelope
row only. [DET.E vertical lanes][lanes]

| Cell | Period bit | P7, DA line | P1 / P4 to DET.E |
| --- | ---: | --- | --- |
| I01 | 15 | DA7 / U218 | U804 / U805 |
| I02 REF | 14 | DA6 / U217 | U798 / U799 |
| I03 | 13 | DA5 / U166 | U806 / U807 |
| I04 | 12 | DA4 / U114 | U808 / U809 |
| I05 | 11 | DA3 / U247 | U393 / U392 |
| I06 | 10 | DA2 / U248 | U810 / U811 |
| I07 | 9 | DA1 / U239 | U812 / U813 |
| I08 | 8 | DA0 / U84 | U814 / U815 |
| I09 | 7 | DA7 / U218 | U816 / U817 |
| I10 | 6 | DA6 / U217 | U818 / U819 |
| I11 | 5 | DA5 / U166 | U820 / U821 |
| I12 | 4 | DA4 / U114 | U822 / U823 |
| I13 | 3 | DA3 / U247 | U824 / U825 |
| I14 | 2 | DA2 / U248 | U826 / U827 |
| I15 | 1 | DA1 / U239 | U828 / U829 |
| I16 | 0 | DA0 / U84 | U830 / U831 |

These are the gate positions seen on the three runners, in west-to-east
order inside each cell. At P5, the local westward jog gives the gate
contact of the cell it turns into. P6 has a separate pair of contact
patches lower in the cell. The I16 west P8 window near (12831, 12554)
is the user-confirmed source-outline omission.
[Metal photo][metal] · [Removed photo][removed] · [Reference and omission record][blocks]

| Cell | P5 write switches | P6 readback clamps | P8 precharge switches |
| --- | --- | --- | --- |
| I01 | Q1598 / Q1587 | Q1609 / Q1622 | Q1533 / Q1523 |
| I02 | Q1596 / Q1582 | Q1610 / Q1611 | Q1524 / Q1525 |
| I03 | Q1591 / Q1583 | Q1623 / Q1612 | Q1739 / Q1519 |
| I04 | Q1592 / Q1584 | Q1607 / Q1613 | Q1520 / Q1521 |
| I05 | Q1590 / Q1585 | Q1614 / Q1615 | Q1526 / Q1527 |
| I06 | Q1593 / Q1588 | Q1616 / Q1617 | Q1528 / Q1529 |
| I07 | Q1597 / Q1589 | Q1618 / Q1619 | Q1530 / Q1531 |
| I08 | Q1594 / Q1586 | Q1620 / Q1621 | Q1532 / Q1522 |
| I09 | Q1595 / Q2825 | Q1608 / Q2855 | Q1534 / Q2781 |
| I10 | Q2833 / Q2826 | Q2848 / Q2856 | Q2782 / Q2783 |
| I11 | Q2834 / Q2827 | Q2849 / Q2857 | Q2784 / Q2785 |
| I12 | Q2835 / Q2831 | Q2858 / Q2859 | Q2786 / Q2791 |
| I13 | Q2838 / Q2832 | Q2860 / Q2861 | Q2792 / Q2793 |
| I14 | Q2839 / Q2828 | Q2850 / Q2862 | Q2794 / Q2787 |
| I15 | Q2836 / Q2829 | Q2851 / Q2852 | Q2788 / Q2789 |
| I16 | Q2837 / Q2830 | Q2853 / Q2854 | I16-OM01 / Q2790 |

During the Channel A write from `$70` to `$A0`, I09 delivered DA7,
I10 delivered DA6 and I12 delivered DA4 to the period row. Their
write switches and the resulting two mismatch polarities are traced
through to the tone latch.
[Three changed R0 bits](DET-E-tone-and-envelope-periods.md#the-three-bits-in-a-live-r0-write)

### Byte breaks and end connections

The November 17 paired-photo check matched both gate approaches on each
runner in all 16 cells to I02. The west precharge window in I16 is the
user-confirmed outline omission I16-OM01. Its gate lies on the same
Metal as Q2790. The points below use native Metal-photo coordinates.
[Metal photo][metal] · [Removed photo][removed] · [DET registry][blocks]

| Runner | Feed and photographed termination |
| --- | --- |
| P5 high byte, U800 | The west feed turns east near (6405, 12754) into I01 at Q1598. The runner passes the I02 reference gates and caps beside Q1586 in I08. The saved feed includes the lower-layer bridge near F01 at x8107, y7024–7518. |
| P5 low byte, U195 | The east feed turns west near (13333, 12753) into I16 at Q2830. The same runner carries the saved U833 and U834 spans and caps at Q1595 in I09. |
| P6 high byte, U172 | The lower-layer stripe west of I01 reaches the via near (6415, 12910). Metal continues east through Q1609 and Q1622, then through the I02 reference pair and ends beside Q1621 in I08. At the driver end the contact near (10908, 5914) reaches the U171 stripe to Q1924. |
| P6 low byte, U200 | The east feed turns west near (13380, 12879) into I16. The same runner carries the saved U832 and U835 spans and ends on the lead just west of Q1608 in I09. |
| Shared P8, U226 and U973 | The east feed crosses the lower-layer stripe between the contacts near (13439, 12643) and (13273, 12642). Metal runs west from I16 through I08/I09 and the I02/U973 span, then caps at Q1533 in I01 near (6465, 12556). |

The P5 break is between Q1586 and Q1595 near x9800–9840, y12755.
The P6 break is between the Q1621 end and the Q1608 lead near
x9640–9840, y12883. The Removed view shows the distinct stripes below
both breaks. The P8 band stays continuous at y12551–12556 above them.
[Metal photo][metal] · [Removed photo][removed]

All 32 saved P1/P4 data leads match the corresponding southern P9/P10
accesses in E04. The two joins at I05 carry U393 and U392. The 72
saved leads across the three adjoining DET.E row boundaries match
in the 12 columns that reach the tone rows. E04-01 through E04-04
have capped upper leads and serve the envelope period alone. All 16
P7 connections match their expected DA branches.
[DET.E vertical lanes][lanes]

The current SVG audit shows 73 attached accesses out of 139. The 66
pending circles mark spans still missing from the drawing (20 on P5,
20 on P6 and 26 on P8). The photo connections above still appear as
separate spans in the saved control routes, including U973 and U226.
The six control gate assignments in I02 remain the accepted reference.
 [DET registry][blocks]

## Traced switches without outlines

I16-OM01 near (12831, 12554) is the west P8 precharge switch. Its gate shares U226 with Q2790. Its west channel is on P1/U830 with Q2837 and Q2842’s gate, and its east channel is on Vcc. Q2790 uses the separate P4/U831 data lane and Vcc. The saved north leads meet the previously accepted tips of the two data lanes. The west P8 access now reaches the gate Metal, and the east access joins the accepted U226 feed. [Metal, Removed and the reviewed paths](figures/five-unboxed-switch-traces.png)

## Datasheet check and digital model

| DET.E period | Fine address and used bits | Coarse address and used bits |
| --- | --- | --- |
| Tone A | `$00`, DA[7:0] | `$01`, DA[3:0] |
| Tone B | `$02`, DA[7:0] | `$03`, DA[3:0] |
| Tone C | `$04`, DA[7:0] | `$05`, DA[3:0] |
| Envelope | `$0B`, DA[7:0] | `$0C`, DA[7:0] |

GI's period diagrams give the same four byte pairs and bit order.
The envelope entries are R13/R14 in GI's octal notation. Its
READ, WRITE and RESET descriptions agree with the data path.
For the digital equivalent, use the table to update or return the
selected portion of each period. Preserve the other byte during
an ordinary write. RESET clears both portions.
[GI register map and bus controls, PDF pp. 3–5, printed pp. 5-19–5-21][gi]

On a tone coarse access the upper four DA lines reach I01–I04,
whose only period latches are in the unselected envelope row.
Both lanes in those columns begin high after a precharge. A
subsequent write can drive them while the envelope row remains
isolated, so retained charge can affect a later read after
the write drivers release. GI marks these four bits unused.
The upper DA clamps supply a ground path for DA7–DA4 during tone
coarse readback. A new address latch precharges the unused sense lines
high, so their local read drivers also drive zero. A read at the held
address exercises a different history. [Upper DA clamps](bus-control.md#upper-da-clamps)

The settled model check covered 256 address and command cases,
all four local read-sense states and the 48 saved data routes.
It uses the U160–U33, U180–U37, U171–U172 and U973–U226
photo joins.

### Reading a tone coarse byte without resending its address

After a WRITE of `$F5` to R1, R3 or R5, a held READ returns `$05`. The upper nibble also reads as zero after a fresh address latch. Both the coarse-cell read drivers and the upper DA clamps can contribute to the low level. Their relative drive strengths remain unknown.

DA6 shows where the internal uncertainty arises. Q1596 can write low
onto U798 when DA6 is high. After WRITE, Q1605 senses U798. If U798
stays low when high-byte readback is enabled, Q1567 can pull U217
(internal DA6) up while Q1766 pulls it down. If U798 has risen enough,
Q1642 also pulls U217 down. Either history can give the measured zero.
The two photos show both branches. The charge-retention time of U798 and the current through either output device remain unknown.
[I02 reference circuit](#i02-ref) · [Four upper DA clamps](bus-control.md#upper-da-clamps)

| Metal and Removed landmarks | Accepted terminal in Metal-photo coordinates |
| --- | --- |
| I02 inverted write line and sense gate | Q1596 T0 on U798 at (6874, 12753), drawing site `cr05-component-144`. Q1605 gate on U798 at (7115, 12816), `cr05-component-153`. |
| I02 read drivers | Q1567 T0 on U217 at (7156, 12701), `cr05-component-115`. Q1642 T0 on the same net at (7187, 12960), `cr05-component-190`. Their other terminals go to VCC and GND respectively. |
| DA6 upper-bit clamp | Q1766 gate on U190 at (10576, 4858), T0 on U217 at (10591, 4811), T1 on GND at (10550, 4860), `cr06-component-027`. Q1777, Q1797 and Q1778 supply the corresponding ground paths for DA4, DA5 and DA7. |

![Metal and Removed views of the DA6 sense and output devices and the four upper data-bit clamps.](figures/tone-coarse-read-photos.png)

Photographs by Sean Riddle, cropped, resized and annotated here.
[Original photographs](https://seanriddledecap.blogspot.com/2023/12/gi-ay-3-8913-sound-generator-ay-3-8913.html) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

[da]: DET-A-address-check.md#shared-bus-controls-and-timing
[bus]: DET-B-mixer-enable.md#shared-controls-and-address-decode
[det-e]: DET-E-tone-and-envelope-periods.md
[decode]: DET-E-tone-and-envelope-periods.md#fine-and-coarse-byte-selection
[lanes]: DET-E-tone-and-envelope-periods.md#vertical-data-lanes
[nets]: ../netlist/catalogues/nets.json
[blocks]: ../netlist/catalogues/circuits.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
