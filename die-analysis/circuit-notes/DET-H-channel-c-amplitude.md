# DET.H channel C amplitude register

DET.H holds the five writable bits of channel C's amplitude register
at address `$0A`. H01 holds the mode bit and H02–H05 hold the four
fixed-level bits in descending order. The DA lanes give the bit
numbers, the latched-address decoder gives the address, and the
outputs feed the K03 DAC bank at PAD_016. The corresponding channel
A and B registers are in DET.G. [DET.A DA lanes][da] · [Mixer and DAC bank trace][mixer] · [DET.G registers][detg]

## H01 REF

| Port | Net | Function in H01 |
| --- | --- | --- |
| P1 | U114 | Internal DA4, the write data and readback line. Q1689 can pull it up and Q1693 can pull it down. |
| P2 | U879 | Readback inhibit. High turns on Q1718 and Q1722 to shut off both DA drivers. |
| P3 | U881 | Write enable. High turns on Q1729 to pass P1 to the held node. |
| P4 | U880 | Hold enable. High turns on Q1735 to feed the true stored bit back. |
| P5 | U1026 | Held node at the Q1713 gate and the common side of Q1729 and Q1735. The west Metal link is part of this latch. |
| P6 | U1022 | Inverted stored bit from Q1713 and load Q1670. High selects the fixed inputs in K03. |
| P7 | U1025 | True stored bit from Q1711 and load Q1673. High selects the envelope inputs in K03. |

```mermaid
flowchart LR
    DA["P1 / U114 · DA4"] --- W["Q1729 · P3 high"] --- H["P5 / U1026 · held bit"]
    H --> N1["Q1713 + Q1670 · invert"] --> QN["P6 / U1022 · inverted bit"]
    QN --> N2["Q1711 + Q1673 · invert"] --> Q["P7 / U1025 · true bit"]
    Q --- FB["Q1735 · P4 high"] --- H
    QN --> PU["Q1703 + Q1718 + Q1671 · NOR"] --> UP["Q1689 connects VCC"] --> DA
    Q --> PD["Q1694 + Q1722 + Q1672 · NOR"] --> DN["Q1693 connects ground"] --> DA
    BLOCK["P2 / U879 · inhibit"] --> PU
    BLOCK --> PD
```

During a write, P3 is high and P4 is low. DA4 reaches P5 through
Q1729. When the write ends, Q1735 reconnects P7 to P5, completing
the loop through the two inverters. In readback, P2 is low.
For a stored one, P6 is low and U1023 rises to turn on Q1689.
For a stored zero, P7 is low and U1024 rises to turn on Q1693.
High P2 pulls both U1023 and U1024 low while P6 and P7 retain
their storage and DAC functions. [Devices](../netlist/catalogues/devices.json) and [nets][nets]

## Address and control

Q1998 loads U207. Its four address mismatch pull-downs are
Q1860 on U176, Q1880 on U177, Q1917 on U223, and Q1931 on U224.
They release U207 for latched bits `1010` in the order
`U241/U242/U238/U237`. Q1977 sinks U207 when the common
decode inhibit U201 is high. Q1802 and load Q1769 invert
U207 onto U212, the active-low `R12_SELECT_N`.
[Devices](../netlist/catalogues/devices.json) and [nets][nets] · [DET.A address latch][da]

| Shared port | Settled logic | Driver and local routing |
| --- | --- | --- |
| P2 / U879 | `U212 or U33` | Q3195 on U212 and Q3212 on U33 pull U878 down against load Q3182. Q3225 and load Q3189 invert U878 and drive `review32-path1116`. |
| P3 / U881 | `not (U212 or U37)` | Q1261 on U212 and Q1332 on U37 pull down against load Q3183. `review24-path854` enters H01.P3.C from the north, then meets the shared east runner `review24-path855`. |
| P4 / U880 | `not P3` | Q3230 and load Q3181 invert U881 and drive `review24-path812`. |

U33 is high when BDIR or internal reset R4 is high. U37 is
low during a qualified write U32 or during reset. The selected
cell therefore drives its internal DA line when BDIR is low and
reset is released. DET.A enables the package outputs for a
qualified READ. During reset, the decoder mismatch branches and
U201 are forced low, U37 is low, and DET.A forces the receive
values low. P3 turns on the write switch to clear the stored bit
while P2 keeps both readback drivers off.
[DET.B shared bus and reset trace][bus] · [DET.A bus controls][da]

## H02–H05 and the frame routes

The paired views give the following correspondence for the switch
windows and loads. The four candidate cells have local route and
photo evidence alongside the accepted H01 pins.
[Metal photo][metal] · [Removed photo][removed] · [DET registry][blocks]

| Circuit position | H01 REF | H02 | H03 | H04 | H05 |
| --- | --- | --- | --- | --- | --- |
| P1 read pull-up / pull-down | Q1689 / Q1693 | Q1690 / Q1695 | Q1692 / Q1697 | Q1691 / Q1698 | Q1688 / Q1700 |
| P2 readback inhibit | Q1718 / Q1722 | Q1719 / Q1723 | Q1724 / Q1725 | Q1726 / Q1727 | Q1720 / Q1721 |
| P3 write switch / P4 hold switch | Q1729 / Q1735 | Q1730 / Q1733 | Q1731 / Q1736 | Q1732 / Q1737 | Q1728 / Q1734 |
| First / second storage inverter pull-down | Q1713 / Q1711 | Q1715 / Q1708 | Q1716 / Q1709 | Q1717 / Q1710 | Q1714 / Q1712 |
| First / second storage inverter load | Q1670 / Q1673 | Q1674 / Q1677 | Q1678 / Q1681 | Q1682 / Q1687 | Q1668 / Q1669 |
| Read-enable pull-downs from stored bits | Q1703 / Q1694 | Q1704 / Q1696 | Q1705 / Q1702 | Q1706 / Q1699 | Q1707 / Q1701 |
| Read-enable loads | Q1671 / Q1672 | Q1675 / Q1676 | Q1679 / Q1680 | Q1683 / Q1684 | Q1685 / Q1686 |

| Cell | P1 and stored bit | P6 and K03 entry | P6 route from the cell |
| --- | --- | --- | --- |
| H01 REF | U114 (DA4), mode | U1022 to K03.P8 · `review32-path1105` | West at y14544. P7 also exits west near y14597 on U1025 to K03.P7. |
| H02 | U247 (DA3), level bit 3 | U1038 to K03.P19 · `review36-path1140` | Exposed stripe drops to the lower contact near (5529, 14629). |
| H03 | U248 (DA2), level bit 2 | U1037 to K03.P18 · `review36a-path1139` | Exposed stripe drops to the lower contact near (6136, 14630). |
| H04 | U239 (DA1), level bit 1 | U1036 to K03.P17 · `review36-path1138` | Exposed stripe drops to the lower contact near (6743, 14630). |
| H05 | U84 (DA0), level bit 0 | U1035 to K03.P16 · `review36-path1136` | Exposed stripe reaches the contact near (7349, 14584), where Metal carries it west. |

Each candidate P1 follows its own vertical stripe from the top
edge to the channel sides of the readback drivers and write switch.
The H02–H04 P6 stripes cross the lower H05 output Metal on their
way to the bottom contacts. The paired views show the output
change to Metal at the individual contact in each cell.

### The local P5 links

H01.P5 uses a short horizontal Metal link from the west contact
near (4854, 14414) to the inner contact near (4957, 14414).
The west stripe rises to the Q1713 gate approach. The inside
stripe runs to the common channel of Q1729 and Q1735. Each
candidate has its own bridge in the same place relative to its
frame. The coordinates below give the two contact centers for
each bridge, in Metal-photo pixels.
[Metal photo][metal] · [Removed photo][removed]

| Cell | West contact to the first inverter gate | Inner contact to the write and hold switches |
| --- | --- | --- |
| H02 | (5484, 14421) → Q1715 | (5599, 14419) → Q1730 and Q1733 |
| H03 | (6091, 14418) → Q1716 | (6209, 14416) → Q1731 and Q1736 |
| H04 | (6699, 14418) → Q1717 | (6808, 14417) → Q1732 and Q1737 |
| H05 | (7300, 14418) → Q1714 | (7414, 14418) → Q1728 and Q1734 |

The four P5 bridges are drawn and bound in H02–H05 on U1092–U1095,
respectively. Each uses its own held-node net.
 [DET registry][blocks]

### H05 control runner ends

The three shared Metal runners enter H05 from H04 and end inside
the H05 frame. The paired photos show the gate landings and the
approximate ends below.
[Metal photo][metal] · [Removed photo][removed]

| Access and net | H05 gate landings | Metal end (x, y) |
| --- | --- | --- |
| P2, U879 | Q1720 and Q1721 | (7850, 14366) |
| P3, U881 | Q1728 | (7855, 14421) |
| P4, U880 | Q1734 | (7855, 14532) |

The saved U879 span `review32-path1116` ends near (7367, 14364).
The continuation to both readback gates is visible in Metal. The
saved P3 and P4 routes reach the short fingers near the east ends.
The earlier drawn tails extended past those ends. The archived
`path855` also marks the four candidate write-gate taps.

## Fixed and envelope level selection in K03

H01's inverted mode U1022 drives the four fixed-input switch gates.
Its true mode U1025 drives the four envelope-input switch gates.
For mode zero the DAC gets the four inverted stored level bits
on P6 of H02–H05. For mode one it gets the four shared envelope
lanes. The pairs below meet on the DAC side of the switches.
[Devices](../netlist/catalogues/devices.json) and [nets][nets] · [Metal photo][metal] · [Removed photo][removed]

| Level bit | Fixed input switch and net | Envelope input switch and net | Common side of the two switches |
| --- | --- | --- | --- |
| 0 | Q3596, U1035 from H05 | Q3546, U87 | U1039 in the catalogue |
| 1 | Q3565, U1036 from H04 | Q3543, U288 | U1028 in the catalogue |
| 2 | Q3573, U1037 from H03 | Q3544, U467 | U1090, exposed stripe between Q3544 and Q3573 |
| 3 | Q3580, U1038 from H02 | Q3545, U468 | U1091, exposed stripe between Q3545 and Q3580 |

The extraction drawing records both spans under **Channel C DAC**. U1090 is the group **K03 level bit 2 · Q3544 to
Q3573** near (4458, 14709). U1091 is **K03 level bit 3 · Q3545 to
Q3580** near (4538, 14709). These spans were added after the
saved Net highlights layer. The paired photos follow U1090 north
to Q3535 and U1091 to Q3536.
[Companion die map](../AY-3-8913-companion.svg) · [K03 inverter and mute check](DET-K-output-level-decoder.md#channel-c-mux-and-mute-taps)

The two joins pair E2 and E3 with the matching fixed bits. U87,
U288, U467 and U468 are the shared envelope lanes in increasing
bit order. The summed output reaches PAD_016 on U1019.
[Envelope outputs](DET-J-envelope-generator.md#direction-alternate-and-the-dac-lanes) · [Mixer and DAC bank trace][mixer]

## Datasheet check and digital model

The GI amplitude diagram lists R12 in octal, which is `$0A`,
for channel C. It gives B4 to amplitude mode and B3–B0 to the
fixed level, matching the five H cells and their K03 inputs.
B7–B5 are marked unused. The block diagram shows the
four envelope lanes feeding the amplitude selection ahead of the
DAC, and the pinout gives channel C at package pin 18.
The RESET description and the 8913 bus table agree with the
clearing, qualified WRITE and qualified READ paths above.
[GI datasheet, PDF pp. 2–5, printed pp. 5-18–5-21][gi]

For the digital equivalent, clear R12[4:0] on reset, latch DA[4:0]
on a qualified `$0A` write, and return those five bits on a qualified
read. Choose the envelope level when R12[4] is high and R12[3:0]
when it is low. Apply the channel C mixer gate to that selected
level. The settled switch check covered 512 address/control cases,
16 stored-bit and data cases, and all 512 combinations of the
amplitude word and a four-bit envelope level. The upper DA clamps
ground DA7–DA5 on ordinary readback. The analog switching delays
remain open. [Upper DA clamps](bus-control.md#upper-da-clamps)

[da]: DET-A-address-check.md
[bus]: DET-B-mixer-enable.md#shared-controls-and-address-decode
[mixer]: DET-B-mixer-enable.md#the-three-mixers-and-dac-banks
[detg]: DET-G-amplitude-and-envelope-registers.md
[nets]: ../netlist/catalogues/nets.json
[blocks]: ../netlist/catalogues/circuits.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
