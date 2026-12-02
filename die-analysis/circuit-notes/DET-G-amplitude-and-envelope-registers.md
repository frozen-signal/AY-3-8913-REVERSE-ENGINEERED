# DET.G amplitude and envelope shape registers

DET.G holds 14 writable bits with readback. G03–G07 hold channel A's
amplitude at `$08`. G01, G02 and G08–G10 hold channel B's amplitude at
`$09`. G11–G14 hold the envelope shape at `$0D`. The latched-address
decode and the DA lanes give the register and bit numbers. The outputs
lead to the two DAC banks and the envelope controls.
[DET.A bus and address latch][da] · [DAC bank identities][mixer]

## G02 REF

| Node | Net | Function in the reference circuit |
| --- | --- | --- |
| P1 | U891 | Stored bit inverted. Q1395 sinks it when the held bit is high. Q1253 loads it. |
| P2 | U892 | Readback pull-up enable. It opens the VCC path to P3 through Q1260. |
| P3 | U84 | Internal DA0. Q1392 takes write data from this line, and the readback drivers return the stored bit to it. |
| P4 | U893 | Readback pull-down enable. It turns on the parallel Q1305/Q1306 paths from P3 to ground. |
| P5 | U894 | True stored bit. Q1362 and load Q1256 invert P1. |
| P6 | U885 | Readback inhibit, high to release both drive paths. |
| P7 | U882 | Hold enable. High closes Q1380 and feeds P5 back to U895. |
| P8 | U883 | Write enable. High closes Q1392 from P3 to U895. |

```mermaid
flowchart LR
    DA["P3 / U84 · DA0"] --- W["Q1392 · P8 high"] --- H["U895 · held bit"]
    H --> N1["Q1395 + Q1253 · invert"] --> QN["P1 / U891 · inverted bit"]
    QN --> N2["Q1362 + Q1256 · invert"] --> Q["P5 / U894 · true bit"]
    Q --- FB["Q1380 · P7 high"] --- H
    QN --> PU["Q1361 + Q1328 + Q1254 · NOR"] --> P2["P2 / U892"]
    Q --> PD["Q1335 + Q1319 + Q1255 · NOR"] --> P4["P4 / U893"]
    HIZ["P6 / U885 · inhibit"] --> PU
    HIZ --> PD
    P2 --> UP["Q1260 connects VCC"] --> DA
    P4 --> DN["Q1305 / Q1306 connect ground"] --> DA
```

With P8 high and P7 low, the bit follows P3 through the write switch.
When P8 falls and P7 rises, the two inverters and Q1380 hold the value.
The expanded G02 reference contains 15 outlined devices. Q1253–Q1256
are the four node loads, and Q1260 pulls up DA0 during readback. With P6 low, P2
goes high for a stored one and P4 for a stored zero. With P6 high,
Q1328 and Q1319 force both enables low. DET.A turns that internal
readback into a package bus drive during a qualified READ.
 [Accepted nets][nets] · [DET.A bus controls][da]

Each DET.G frame includes its own five-device load bank. P2 and P4
now identify internal enables. P3 carries data in both directions.
P1 leads to the inverted output where traced. P5 leaves G03, G10 and
G11–G14, where other circuits use the true bit. The shared P6–P8
control drivers are outside the cells.

## Register selection and shared controls

With reset released, each high-true address decode is a loaded node
with five pull-downs. Four watch the latched address
`U241/U242/U238/U237` from bit 3 to bit 0. The fifth watches the
common decode inhibit U201.

| Register address | Mismatch gates in bit order, then inhibit | Select and inverted select |
| --- | --- | --- |
| `$08` (1000) | U176, U177, U222, U224, U201 | U205, inverted to U210 by Q1800/Q1774 |
| `$09` (1001) | U176, U177, U222, U225, U201 | U206, inverted to U211 by Q1801/Q1787 |
| `$0D` (1101) | U176, U221, U222, U225, U201 | U204, inverted to U209 by Q1799/Q1789 |

The R15 controller takes its inverted select on U214. The Removed
view shows a stripe between the contact near (10855, 4578) on the
U214 leg and the contact near (11731, 4618). From the east contact,
Metal runs south to the U209 gate contact of load Q1789 near
(11718, 4975). The line approaches the load across the supply stripe
and reaches the gate contact. This spans the gap between
`review10-path13588` and `review09-path15849`.
[Metal photo][metal] · [Removed photo][removed] · [Accepted nets][nets]

For the settled switch model, `U37 = not (U32 or R4)` and
`U33 = BDIR or R4`. U32 is the qualified write command and R4 is the
high-true reset. With the local active-low select called `select_n`,
the three groups implement these relations.

```text
P8 = not (select_n or U37)    write enable
P7 = not P8                   hold enable
P6 = select_n or U33          readback inhibit
```

| Group | P8 load and pull-downs | P7 load and pull-down | P6 driver and its input |
| --- | --- | --- | --- |
| R10 | U965 · Q1407, Q1417 on U210, Q1421 on U37 | U964 · Q1416, Q1435 on U965 | U963 · Q3257/Q1406 invert U1021, loaded by Q3259 and sunk by Q1404 on U210 and Q1405 on U33 |
| R11 | U883 · Q1247, Q1308 on U211, Q1331 on U37 | U882 · Q1257, Q1382 on U883 | U885 · Q1258/Q1302 invert U884, loaded by Q1248 and sunk by Q1309 on U211 and Q1320 on U33 |
| R15 | U993 · Q3066, Q3067 on U214, Q3055 on U37 | U991 · Q1164, Q1197 on U993 | U987 · Q3071/Q3076 invert U857, loaded by Q3074 and sunk by Q3079 on U214 and Q3085 on U33 |

The R15 hold inverter also uses the photographed return from
Q1197.T0 (U996). It rises along the outer edge of G14 to about
(4913, 10572), then turns west into the broad return on the ground
side of Q1185 and Q3161. With that join, Q1197 pulls U991 low during
write and Q1164 raises it again for hold. U214 and U996 identify the
endpoints of these photo joins in the current catalogue.
[Metal photo][metal] · [Removed photo][removed]

When selected and writing, P8 is high, P7 is low and P6 blocks
readback. When selected with BDIR low, the group can drive the
internal bus even in idle. DET.A's read qualifier controls the
package output. In reset the address mismatch branches and U201
are forced low, U37 falls, and DET.A forces the DA receive values low.
The selected write paths then clear all three registers while U33
keeps their readback drivers off.
[DET.B decode and reset trace][bus] · [DET.A bus controls][da]

## Instance-by-instance connections

The U-numbers in the table identify saved local routes. An arrow in
P3 records a further join found in the photos. In P1, two labels
identify the saved load-side and output-side routes. The two upright cells are
G01/G02. G03–G10 mirror the reference vertically and G11–G14 rotate
it 90° counterclockwise. The scope of accepted pin assignments is
recorded separately for each physical cell.
[DET registry][blocks]

| Cell | Stored bit | P1, inverse | P2 | P3, internal DA | P4 | P5, true | Output continuation |
| --- | --- | --- | --- | --- | --- | --- | --- |
| G01 | R11 bit 1 | U886 | U887 | DA1 U239 | U889 | U890 | P1 to K01.P2 and Q3263 |
| G02 REF | R11 bit 0 | U891 | U892 | DA0 U84 | U893 | U894 | P1 to K01.P14 and Q3279.T1 |
| G03 | R10 bit 4, mode | U935 | U939 | DA4 U114 | U940 | U941 | P1 to K02.P8, P5 to K02.P7 |
| G04 | R10 bit 3 | U936 | U942 | DA3 U247 | U943 | U944 | P1 to K02.P10 and Q3581 |
| G05 | R10 bit 2 | U954 | U945 | DA2 U248 | U946 | U947 | P1 to K02.P15 and Q3575 |
| G06 | R10 bit 1 | U937 | U948 | DA1 U239 | U949 | U950 | P1 to K02.P11 and Q3574 |
| G07 | R10 bit 0 | U938 | U951 | DA0 U84 | U952 | U953 | P1 to K02.P12 and Q3586 |
| G08 | R11 bit 3 | U921 | U922 | U923 → DA3 U247 | U924 | U925 | P1.B to Q3273.T0 |
| G09 | R11 bit 2 | U926 | U927 | U928 → DA2 U248 | U929 | U930 | P1.B to Q3268.T0 |
| G10 | R11 bit 4, mode | U931 / U898 | U932 | U933 → DA4 U114 | U934 | U899 | P1.B to K01.P7, P5 to K01.P8 |
| G11 | R15 bit 0, HOLD | U443 | U860 | DA0 U84 | U859 | U858 | P1 to J05.P9 and Q1095 gate, P5 to Q1032 gate |
| G12 | R15 bit 1, ALT | U864 / U985 | U863 | DA1 U239 | U862 | U861 | P1.B to Q1095 channel, P5 to Q1032 channel |
| G13 | R15 bit 2, ATT | U868 / U988 | U867 | DA2 U248 | U866 | U865 | P1.B to Q3070 gate, P5 to Q3075 gate |
| G14 | R15 bit 3, CONT | U872, local feedback | U871 | DA3 U247 | U870 | U869 | P5.B to Q1096 gate |

### Channel A and B amplitude

For R10, the lower Metal runner along y12635 connects the five
P6 segments. The runner near y12431 connects the five P7 segments.
U965 drops from the end of the saved G03 span near (4234, 12244),
then turns east into the stepped P8 runner. In Metal, each step
lands on its write gate. Removed shows the individual gate windows
at those landings. The runner ends near (6210, 12355), east of Q1485
inside G07. [Metal photo][metal] · [Removed photo][removed]

| Cell | P6 route labels at the frame | P7 route labels at the frame | P8 access center (x, y) | P8 gate on U965 |
| --- | --- | --- | --- | --- |
| G03 | U963 / U958 | U964 / U959 | (4234, 12215.5) | Q3285 |
| G04 | U958 / U957 | U959 / U960 | (4614, 12356) | Q1484 |
| G05 | U957 / U956 | U960 / U961 | (5012.5, 12355) | Q1483 |
| G06 | U956 / U955 | U961 / U962 | (5411.5, 12355) | Q1486 |
| G07 | U955 | U962 | (5811.5, 12355) | Q1485 |

For R11, the accepted U885, U882 and U883 routes reach each of
G01, G02, G08, G09 and G10. At the western cells the stepped write
runner crosses near y12890, the hold runner near y12970 and the
readback-inhibit runner near y13175. They reach separate gate rows.
[Metal photo][metal] · [Removed photo][removed]

The three western P3 leads follow separate stripes in the Removed
view before they meet the Metal DA runs. G08's U923 leaves the
Q3338 branch near x1384, turns east near y13725, and steps north
to the DA3 via near (3740, 12910). G09's U928 leaves Q3339 near
x1784, turns east near y13685 and reaches the DA2 via near
(3787, 12840). G10's U933 leaves Q3337 near x2189, turns east near
y13642, and reaches the DA4 via near (3690, 12710). In Metal these
taps are on the U247, U248 and U114 runners respectively.
[Metal photo][metal] · [Removed photo][removed] · [Accepted DA lanes][da]

The G08 and G09 P1.B stripes rise from the two local inverse-bit
outputs at Q3297 and Q3298. G08 approaches a contact near
(1404, 12423) and then the Q3273 channel stripe via (1555, 12190).
In the November 17 review, the dark speck near (1190, 12580) in
the Removed photo was identified as dust and the route across
it was confirmed. U921 is recorded at G08.P1.B and Q3273.T0.

G09 reaches (1510, 12550), where Metal takes it to the contact
near (1442, 12149) on the Q3268 channel stripe. U926 is recorded at
G09.P1.B and Q3268.T0.

G10's U931 and
U898 join on the Removed stripe through (1990, 13036) to Q3299
and the upper via near (2014, 12710). These observations keep the
three mirrored cells tied to their own DAC leads.
[Metal photo][metal] · [Removed photo][removed]

In K02, U935 enables the four fixed-level paths and U941 enables
the envelope paths. K01 uses U898 and U899 in the same roles.
Thus bit 4 low selects the stored four-bit level and bit 4 high
selects the envelope. The DAC inputs shown from P1 carry the inverted
bits. They represent the same four-bit level as the true values at P5
after accounting for that polarity. [DAC bank identities][mixer] · [Accepted nets][nets]

In the reset-at-wrap trials, R10 held `$10`. Its fixed nibble was
already zero, so clearing G03 alone could remove the envelope from
Channel A. As U941 falls and U935 rises, K02 switches to that zero.
At the same time the R15 write/reset driver can raise U440 and reopen
the envelope sample path. The die connects these controls through
separate devices, and their relative timing near reset remains open.
[Reset paths and paired trials](envelope-wrap-reset-evidence.md#from-the-counter-to-pin-17)

### Envelope shape

U987, U991 and U993 run down the rotated stack as P6, P7 and P8.
The accepted U993 route includes the earlier U873 section on the
G14 turn. G11 and G12 take their P3 from the
Q3099.T0 and Q3119.T0 runs. Q3119's gate is on U863, the G12
readback pull-up enable. G12's unboxed window beside Q3114
corresponds to the Q1319 readback-inhibit position. The registry
records the window near (4515, 9673) with its source outline omitted.
 [DET registry][blocks] · [Accepted nets][nets] · [Metal photo][metal]

The G12 and G13 P1 stripes each turn around a contact near x4640,
at about y9921 and y10323 respectively. The G12 stripe joins
U864 to the Q1095 channel lead U985. The G13 stripe joins U868
to U988, which leads to Q3070.
[Removed photo][removed]

Q1172 charges U440 while the shape write is active and Q1186
discharges it during hold. U440 reaches P3 in DET.J, providing a
shape-write signal to the envelope control circuit. The stored
HOLD, ALT, ATT and CONT bits reach other parts of that circuit
through the P1 and P5 leads listed above. The first envelope step
after a shape write depends on how DET.J uses those signals.
[Accepted nets][nets] · [DET registry][blocks]

#### G14 output and readback routes

U872 is local to G14. Its Removed stripe runs from the Q3163 load
and turns north to Q1185's east channel inside the frame. The via
near (4642, 10722) also takes U872 up in Metal to the gates of
Q3161 and Q3142. The G14.P1.B circle at (4894, 10572) sits on the
U996 return from Q1197. The external CONT lead uses P5.B on U869
and reaches Q1096's gate.
 [Removed photo][removed] · [Metal photo][metal]

The saved U987 route `review30-path1075` stops near (4507, 10417).
Metal continues south from there to Q3146 and Q3162. Below Q3162,
the short Metal tip reaches the P6.A circle at (4510, 10746) and
ends near (4510, 10749). Removed shows U872 crossing beneath
the U987 tip.
[Metal photo][metal] · [Removed photo][removed] · [DET registry][blocks]

## Traced switches without outlines

G12-OM01 near (4515, 9673) has its gate on P6/U987, its south channel on U862 and its north channel on GND. The saved squares, ground stars and paths establish the channels beside Q3114. On Metal, the vertical P6 runner widens into the gate over the horizontal channel window seen in Removed. A separately recorded photo-derived triangle marks that gate. Q3114’s own gate is on U861. U862 is the local readback pull-down enable. G02 exposes its counterpart on P4, while G12 has no separate P4 access. [Metal, Removed and the reviewed paths](figures/five-unboxed-switch-traces.png)

## Datasheet check and digital model

| Die finding | General Instrument AY-3-8913 datasheet |
| --- | --- |
| `$08` feeds A and `$09` feeds B. Both use B0–B3 for the fixed level and B4 for mode. | GI's octal R10 and R11 have the same channel and bit assignments. B5–B7 are marked unused. The third amplitude register is `$0A`, octal R12. PDF pp. 4–5, printed pp. 5-20–5-21. |
| `$0D` stores HOLD, ALT, ATT and CONT on B0 through B3 and drives the envelope controls. | The octal R15 diagram shows the same four positions with B4–B7 unused. The shape plots show their effect, including the repeating down/up shape for `1010`. PDF pp. 5–6, printed pp. 5-21–5-22. |
| A qualified write loads the data bit and reset clears it. Readback goes to the internal DA bus. | The register diagram shows read/write storage and register reset. The 8913 bus table gives BDIR/BC1 `10` for WRITE and `01` for READ. PDF pp. 3–4, printed pp. 5-19–5-20. |

[Local GI datasheet][gi]

For the digital equivalent, clear these 14 stored bits on reset
and latch DA[4:0], DA[4:0], or DA[3:0] on the corresponding qualified
write. Return the stored bits on a qualified read. Outside the bus
interface, the mode bit chooses between the fixed and envelope
levels for each channel. A shape write also signals DET.J through
U440. The upper DA clamps supply zeros for the unused upper bits
on ordinary reads. The internal switching delays and envelope
restart sequence remain open. [Upper DA clamps](bus-control.md#upper-da-clamps)

The settled Boolean check covered 96 decoder cases, 24 phase
control cases and 16 stored-bit/data cases. The R15 control check
uses the U209–U214 and U996–GND photo joins.

The current SVG attachment check reports 101 attached and five
pending accesses for DET.G. The pending circles are G04–G07.P8
and G14.P6.A. The reported attachment at G14.P1.B is to U996.
 [DET registry][blocks]

[da]: DET-A-address-check.md
[bus]: DET-B-mixer-enable.md#shared-controls-and-address-decode
[mixer]: DET-B-mixer-enable.md#the-three-mixers-and-dac-banks
[nets]: ../netlist/catalogues/nets.json
[blocks]: ../netlist/catalogues/circuits.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
