# AY-3-8913 input-pad branches

Seven input pads have wide grounded-gate shunts. Chip Select, A8,
A9 and RESET also have a separate folded branch with a bias device
and a second shunt. The 14 newly marked devices are under
**ANALYSIS DONE → Input Pad Branches**. The RESET pull-up Q3420
is already marked under **RESET Input Buffer**.
[Companion die map][svg] · [Die-coordinate lookup][lookup]

## Device and pin map

| Signal and AY-3-8913 pin | Die pad and net | Receiver gates | Receiver-side shunt | Bias-side shunt | Bias device and undriven level |
| --- | --- | --- | --- | --- | --- |
| BC1, 3 | PAD_008 / N12 | Q14, Q27 | Q94 | — | Unspecified |
| BDIR, 2 | PAD_009 / U20 | Q56, Q57 | Q2981 | — | Unspecified |
| Active-low Chip Select, 24 | PAD_011 / U22 | Q60 | Q2274 | Q3113 | Q2366 to GND · low |
| A8, 23 | PAD_012 / U41 | Q70 | Q2543 | Q3229 | Q2646 to VCC · high |
| A9 with overbar, 22 | PAD_013 / U40 | Q122 | Q2878 | Q3349 | Q2886 to GND · low |
| Active-low RESET, 21 | PAD_014 / U44 | Q146 | Q3395 | Q3577 | Q3420 to VCC · high |
| CLOCK, 20 | PAD_015 / U67 | Q2075, Q3001, Q3004 | Q3394 | — | Unspecified |

For all 11 shunts the accepted pins are gate on GND, T0 on the
input net and T1 on GND. The Removed photo shows one wide window
with several contacts along the grounded side. This layout and the
grounded gate support a pad-to-ground protection role. The smaller
bias devices tie both gate and T0 to the input net. T1 reaches the
rail shown in the table. The local check accounts for 45 accepted
pins across the 14 sites and the existing RESET pull-up.
[Accepted pins](../netlist/catalogues/devices.json) · [Metal photo][metal] · [Removed photo][removed]

The package numbers are from GI. For BC1 and BDIR, the die
assignments follow the downstream command decode. An independent
package-bond check remains open for those two pads.
[Bus Control Decoder][bus] · [GI pinout, PDF pp. 2–3][gi]

## Chip Select, A8, A9 and RESET

In Metal, the contacts on the two branches reach the same pad face.
The Removed photo follows their separate folded conductors. The
receiver arm carries the pin level inward and passes the first shunt.
The other arm passes the second shunt and ends at the gate-tied bias
device. The catalogue uses one logical net per pad.

```mermaid
flowchart LR
    P["Bond pad"] --- R["Folded conductor"] --- I["Receiver arm"]
    I --- IN["Input buffer gate"]
    I --- G1["First shunt · gate at GND"] --- GND["GND"]
    P --- B["Folded conductor"] --- A["Bias arm"]
    A --- G2["Second shunt · gate at GND"] --- GND
    A --- Q["Bias device · gate tied to bias arm"] --- S["Bias rail · see table"]
```

- **Chip Select.** From the contacts below PAD_011, the inward
  fold returns west to Q2274 and up toward Q60. The outer stripe
  runs south, folds back west past Q3113, and reaches the lower
  Q2366 contact. Q2366's gate and lower channel are on U22.
  Its upper channel reaches GND. [Accepted pad lead][pads]
- **A8.** One fold from PAD_012 returns west through Q2543.
  The outer fold reaches Q3229 and continues left to Q2646.
  The gate/terminal tie is on U41 and the opposite terminal
  reaches VCC. [A8 trace and match logic][addr] · [Accepted pins](../netlist/catalogues/devices.json)
- **A9.** The inward PAD_013 fold meets Q2878. The outer fold
  reaches Q3349 and continues left and up to Q2886. Its U40
  gate and channel tie biases the pin toward GND.
  [A9 trace and match logic][addr] · [Accepted pins](../netlist/catalogues/devices.json)
- **RESET.** The contacts east of PAD_014 reach the fold up to
  Q3395 and toward Q146. The contacts west of the pad reach
  the longer folded stripe up past Q3577 to Q3420. The latter
  ties its gate to U44 and connects to VCC.
  [RESET input buffer][reset] · [Accepted pad lead][pads]

## BC1, BDIR and CLOCK

- **BC1.** PAD_008's Metal extension reaches the two contacts
  near H 15,375 and 15,445 at V 1,500. The folded conductor
  returns to Q94's N12 stripe near V 1,400, then runs west to
  the Q14/Q27 gate contact near (12,999, 1,595).
   [Metal photo][metal] · [Removed photo][removed]
- **BDIR.** The contacts below PAD_009 lead south and turn back
  near V 5,240. The return reaches Q2981's U20 stripe from the
  east and continues north toward Q56/Q57. The accepted
  `review03-path52` ends inside the PAD_009 face. Its drawn
  lead represents the connection across the fold.
   [Companion die map][svg] · [Removed photo][removed]
- **CLOCK.** The contacts east of PAD_015 reach a fold that runs
  north to Q3394. The same U67 stripe turns west and continues
  toward the three clock receiver gates.
  [Accepted pad endpoint][pads] · [Clock input and phase generator][clock] · [Removed photo][removed]

## Check against the GI datasheet

The four biases agree with GI. A8 and RESET pull high. A9
and Chip Select pull low. With the documented defaults, A8
and A9 meet their part of the upper-address check, RESET is
released, and Chip Select permits bus transfers. A high
Chip Select pin raises U31 in the settled Decoder, which inhibits
the write path and the DA pad drivers. Commands and the saved
address still qualify the transfer.
[GI pin functions, PDF pp. 2–3, printed pp. 5-18–5-19][gi] · [Bus Control chip select](bus-control.md#chip-select-and-the-two-effects-of-u31)

GI specifies input lows through 0.7 V and highs from 2.2 V to
VCC for this part. The digital model can use the resolved pin
levels and the four documented biases for open inputs. BC1,
BDIR and CLOCK have unspecified undriven levels. The paired
photos establish the folded routes and shunt topology. Bias
strength, series resistance, and the shunts' electrical
response to a transient remain open.
[GI electrical characteristics, PDF p. 8, printed p. 5-24][gi]

[svg]: ../AY-3-8913-companion.svg
[lookup]: ../netlist/tools/die_netlist.py
[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg
[pads]: ../netlist/catalogues/nets.json

[bus]: bus-control.md#inputs-and-buffering
[addr]: a8-a9-address-check.md#die-footprint-and-input-pads
[reset]: reset-and-clock-divider.md#reset-input-buffer
[clock]: reset-and-clock-divider.md#clock-input-and-phase-generator

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
