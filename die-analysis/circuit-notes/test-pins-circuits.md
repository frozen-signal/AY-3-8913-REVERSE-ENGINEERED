# AY-3-8913 test-pin circuits

**TEST IN** (pin 14) is PAD_019. It controls the output
driver on **TEST OUT** (pin 12, PAD_021) and changes the bias on the
shared DA inhibit line U31. The pad count and the traced input and
output circuits establish both assignments on die `90-32120 001`.
GI reserves both pins for factory use and specifies leaving them open.
[Pin assignment by elimination](#pin-assignment-by-elimination) · [GI pinout and test pins, PDF pp. 2–3][gi]

## PAD_019 branch into U31

The accepted PAD_019 lead `review13-path16579` is on `U01`. In
Metal, two contacts near (466, 10,754) and (641, 10,754) share the pad
extension. In Removed, the exposed stripe from that contact island
folds at H 905 and H 320, then runs east near V 10,567 into the
signal-side channels of Q3153 and Q3150. The visible spur turns
north at H 1,751 and joins the route to the gates of Q3117 and Q34.
Coordinates are approximate Metal-photo pixels. The fold places a
long strip between the pad and those gates.
[Pad endpoints][pads] · [Metal photo][metal] · [Removed photo][removed]

### Open-pin bias

Q3153 matches the broad grounded-gate shunts on the other inputs.
The visible channel window of Q3150 is about 20 pixels wide and
50 pixels long. It resembles the narrow channels of Q2366 and Q2886,
the bias devices for Chip Select and A9. On Q3150, both the gate and
the far channel terminal are tied to GND. That connection gives a
weak pull-down if Q3150 conducts at zero gate-to-source voltage.
The accepted U01 branches end at the two grounded shunts and the
two insulated gates. This makes **low the likely open-pin level**.
The zero-bias conduction of Q3150 and the actual open-pin voltage
remain unverified.
[Devices](../netlist/catalogues/devices.json) and [nets][nets] · [Input-pad comparison](input-pad-branches.md)

Tandy's Speech/Sound Cartridge schematic uses the AY-3-8913 with
both test pins open, consistent with GI's instructions and ordinary
operation on the board family that supplied Riddle's specimen.
[Tandy service manual, p. 18][tandy] · [GI test pins][gi] · [Riddle's decap record][riddle]

| Device | Gate | Channel connects |
| --- | --- | --- |
| Q34 | `U01` | `U05` to GND |
| Q35 | `U05` | `U05` to GND |
| Q37, Q38 | `U05` | `U05` to VCC |
| Q36 | `U05` | `U31` to GND |
| Q39 | `U05` | `U31` to VCC |

The Removed photo shows the channel shapes of Q34–Q39 and the
exposed segments between contacts. The accepted U05 route runs from
Q34's right channel at about (11,823, 2,062) through the Q35 and
Q37/Q38 ties. It fans out to the Q36 and Q39 gates near
(11,994, 2,122) and (11,998, 2,295). The two U31 contacts are on the
left of those gates, on the vertical stripe headed toward rect851.
Coordinates are original Metal-photo pixels.
[Metal photo][metal] · [Removed photo][removed]

### What changes on U31

A high PAD_019 turns on Q34 and lowers U05. Q37/Q38 have their
gates tied to their U05 channel terminals, consistent with loads
that conduct at zero gate-to-channel voltage. Q35 ties its gate and
one channel terminal to U05 and its other terminal to GND. Q36 shares
that gate voltage and the ground return, as in a current mirror.
With matching thresholds and both devices in saturation, Q36 would
sink a scaled copy of Q35's current. When Q34 pulls U05 down, it
reduces the gate drive to both Q36 and Q39.

At a fixed U31 voltage, Q36 has a gate-to-source voltage of U05.
Q39 has U05 minus U31 when it draws from VCC. Reducing U05 weakens
both the Q36 pull-down and the Q39 pull-up wherever they conduct.
Near ground, Q36 has little voltage across its channel, so removing
Q39 drive can reduce the net current into U31. Where Q39 is already
off, weakening Q36 increases the net current into U31 by removing
some of the ground load.

### U31 with both drivers in the model

The current-balance check includes the Q34–Q39 bias branch and
the Q60–Q68 Chip Select driver. Q61 pulls U31 low on selection
(`U22 = 0`). The Removed image shows its two long folded gate
segments, about ten times Q39's total width with a similar gate
length. On deselection, Q62 raises U31. Q63.A/B draw current toward
GND, and Q64 reduces Q62's gate voltage as U31 rises.
[Devices](../netlist/catalogues/devices.json) and [nets][nets] · [Removed photo][removed] · [Bus Control chip-select trace][bus]

The model checks all 48 pin assignments against the catalogue
and solves for the voltages where the pull-up and pull-down currents
balance. It estimates relative drive from visible channel dimensions and
uses a square-law NMOS equation with body effect and a small
channel-length correction. It treats the four gate-tied VCC loads as
depletion devices. It tries both modes for Q39 and Q62. The model drives
the internal U01 node directly. The folded pad lead and its shunts set
how much of an external TEST IN voltage would reach U01.

| Q39 / Q62 mode in the 5 V model | U31 selected, U01 low then high | U31 deselected, U01 low then high |
| --- | --- | --- |
| Enhancement / enhancement | 0.036 → 0.000 V | 1.123 → 1.526 V |
| Enhancement / depletion | 0.113 → 0.091 V | 1.758 → 1.849 V |
| Depletion / enhancement | 0.236 → 0.066 V | 1.562 → 1.546 V |
| Depletion / depletion | 0.298 → 0.148 V | 1.835 → 1.850 V |

In these four examples, U05 falls from 3.047 V to 0.156 V as U01
goes from 0 to 5 V. Across 432 model cases, raising U01 to VCC
lowered selected U31 by 6–322 mV. Deselected U31 changed by −141 mV
to +947 mV. The sweep uses 4.75/5/5.25 V supply, a common
enhancement threshold of 0.6/1.0/1.4 V, a depletion threshold of
−1.5/−2.5/−3.5 V, body-effect coefficients of 0/0.5 V½ and
Q39 drive factors of 0.8/1.2 times its width-based estimate.
The device parameters are assumptions for this check.

With U01 low, 402 cases placed selected U31 below the assumed
enhancement turn-on voltage and deselected U31 above it. Current
bounds across the whole U01 range kept all 402 on their original
sides of that voltage. A receiving circuit's actual switching point
also depends on its load. For example, one case has deselected U31
fall from 1.904 to 1.763 V, which crosses a hypothetical 1.80 V
receiver trip. The model supports Chip Select retaining control
and TEST IN changing the margin. The actual receiving thresholds,
Q39/Q62 device modes and driven U31 logic state still need evidence.

High U31 disables the eight DA pad drivers and inhibits writes through
Q81. Its U31 branch selects the alternate path onto the internal DA bus
when reset is released. [Bus Control chip-select trace][bus] · [Alternate readback](bus-control.md#common-enable)

### Alternate readback at chip-select edges

While the chip is deselected, high U31 also turns on Q92, which pulls
N2 low and keeps U1087 low. The direct U31 inhibit holds the DA pad
drivers off. On reselection with the bus inactive, falling U31
releases the direct inhibit and turns off Q92. Load Q33 can then
charge N2 until U1087 rises and inhibits the drivers again.

A pad could briefly drive alternate data if its driver turns on
before U1087 rises and while the alternate data is still valid on the
internal DA line. The ordering and any pulse at the pad depend on
switching levels, propagation delays and loading. Chip Select
provides the edge in this hypothesis. TEST IN changes the U31 bias.
[Read-enable circuit](bus-control.md#read-enable-delay) · [Alternate readback handoff](bus-control.md#handoff-with-ordinary-bus-access)

## PAD_021 output driver

The other `U01` branch reaches Q3117. The driver also receives
`U379` at Q3087. `U379` is the envelope step-inhibit signal
at DET.J J01.P5. The accepted PAD_021 lead
`review40f01-path809-pad_021` is on `U851` at Q3016 and Q3078.
[Envelope step control][det-j] · [Accepted PAD_021 lead][pads]

| Node | Local circuit | Settled relation |
| --- | --- | --- |
| `U854` | Q3117 sinks on `U01`. Q3116 loads from VCC. | `not U01` |
| `U852` | Q3094 sinks on `U854` and Q3087 sinks on `U379`. Q3080 loads from VCC. | `U01 and not U379` |
| `U853` | Q3107 sinks on `U852`. Q3096 loads from VCC. | `not U852` |
| `U855` | Q3089 supplies VCC on `U852`. Q3100 sinks on `U853`. | `U852` |
| `U851` | Q3078 supplies VCC on `U853`. Q3016 sinks on `U855`. | `not U01 or U379` |

The settled switch check used gate-tied VCC devices as weak
loads. All four combinations of `U01` and `U379` agreed
with the relation above.

| PAD_019 | `U379` | PAD_021 |
| ---: | ---: | ---: |
| 0 | 0 | 1 |
| 0 | 1 | 1 |
| 1 | 0 | 0 |
| 1 | 1 | 1 |

A high PAD_019 therefore lets PAD_021 follow the envelope
step-inhibit level in the settled model. With PAD_019 low, the
modeled output stays high.

### What TEST OUT shows

With the test output enabled, low means the U379 inhibit is
inactive. A shape write brings TEST OUT low while the separate
restart inhibit U434 holds the count. On the first period match
after restart, TEST OUT is high. On the second, it is low and the
count advances when U445 falls, provided the HOLD return U435 is
low.
[DET.J step hold and shape restart](DET-J-envelope-generator.md#step-hold-and-shape-restart)

This tap could let a factory tester check the period and restart
logic independently of the envelope count and analog output. GI's
datasheet identifies the pins as factory test pins and specifies
leaving them open. The factory procedure and electrical limits for
these pins remain unknown.
[GI test pins][gi]

For the original chip, capture CLOCK, the shape write to R15
(`$0D`) and the analog staircase with the channel set to envelope
and tone and noise disabled. Measure the first timed level change
after restart and the spacing of the following steps. Compare
those edges with the modeled step request and J01 count change.
[Hardware measurements](../AY-3-8913-functional-reference.md#remaining-timing-and-measurements)

## Pin assignment by elimination

The die map has 23 pads. The 24-pin GI package has 23 functional
pins, with pin 16 shown as N.C. The traced ordinary circuits and
the supply rails account for 21 pads.
[Die pad inventory](../netlist/catalogues/AY-3-8913-die-map.json) · [GI pinout, PDF p. 2][gi]

| Function | Die pads | Package pins |
| --- | --- | --- |
| DA0–DA7 | PAD_022, PAD_023, PAD_001–PAD_006 in bit order | 11 down to 4 |
| BC1, BDIR | PAD_008, PAD_009 | 3, 2 |
| Chip Select, A8, A9, RESET, CLOCK | PAD_011–PAD_015 in order | 24 down to 20 |
| Analog C, A, B | PAD_016, PAD_017, PAD_018 | 18, 17, 15 |
| VSS | PAD_007 and PAD_010 | 1 and 19 as a pair |
| VCC | PAD_020 | 13 |

[DA bit order](DET-A-address-check.md#pads-and-internal-data-lines) · [Control inputs](input-pad-branches.md#device-and-pin-map) · [Analog outputs](DET-K-output-level-decoder.md)

The Metal photo shows PAD_007 feeding Q94's ground return and
PAD_010 feeding Q2274's ground return. The PAD_020 metal strap runs
south along the left edge to about V 10,043, east to H 1,194, then
north to `via-auto-02553` near (1,194, 9,698). The Removed photo
shows the exposed stripe running west from there to Q3116's accepted
VCC terminal near (1,061, 9,701). These rail paths account for both grounds
and the power pad before assigning the test pins.
[Metal photo][metal] · [Removed photo][removed] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

That leaves PAD_019 and PAD_021 for pins 14 and 12. PAD_019 carries
U01 into the gates of Q34 and Q3117 and has two grounded shunt
devices. That gives **PAD_019 → pin 14, TEST IN**. PAD_021 carries
U851 from the Q3078 pull-up and Q3016 pull-down. That gives
**PAD_021 → pin 12, TEST OUT**.

## Package bond check

Travis Goodspeed decapped and imaged the AY-3-8913 marked
`GI 8328 C-A TAIWAN 8418`. Vince Weaver's README in
`AYdecapped.7z` identifies the specimen and credits Goodspeed.
The die in `ay-3-8913.jpeg` reads `90-32120 001` and
`© 1982`. Rotating that image 180° matches the pad layout in
Sean Riddle's Metal view of the separately marked `TAIWAN 8415`
specimen. Both optical images show bond marks on PAD_019 and PAD_021.
[Goodspeed photo archive][goodspeed] · [Riddle's decap record][riddle]

`xray3.png` is the 24-lead package view in the archive. Rotate it
about 4.75° clockwise to straighten the lead rows. Stretching the
grays around 210–240 on the 0–255 scale brings out the wires in the
gaps. Pin 1 is at the upper right in this view. The left row runs
from pin 24 to pin 13. The fourth lead up from the lower left is the
one with no wire visible across the gap, in the N.C. position for
pin 16 in GI's pinout.

Follow the three lowest leads on each side toward the paddle. Each
has its own wire across the gap. Their order from left to right
matches the six pads along the left edge of the Riddle die from
bottom to top. Channel B, VCC, DA0 and DA1 anchor the order.

| Lead in the X-ray | GI pin name | Matching die pad |
| ---: | --- | --- |
| 15 | Analog B | PAD_018 |
| **14** | **TEST IN** | **PAD_019 / U01** |
| 13 | VCC | PAD_020 |
| **12** | **TEST OUT** | **PAD_021 / U851** |
| 11 | DA0 | PAD_022 |
| 10 | DA1 | PAD_023 |

In original `xray3.png` pixels, pin 14's wire crosses the gap
around H 570, V 579, and pin 12's wire crosses around H 614, V 578.
The lead order and individual bond marks corroborate the two assignments.
[GI pinout, PDF p. 2][gi] · [Channel B trace](DET-K-output-level-decoder.md) · [DA0 and DA1 traces](DET-A-address-check.md#pads-and-internal-data-lines)

The three X-rays in the supplied folder match the public archive
byte for byte. The user's higher-contrast view shows
the six wires in the gap and a round package feature near
(660, 236), beside the lead identified as pin 1. Across 7,280
pixels inside the paddle (H 550–640, V 468–547), the enhanced
image is all white. In the raw view, 7,263 of those pixels fall
at adjacent gray levels 250 and 251. Stretching the raw paddle
range shows background texture. Both test-wire traces disappear
at the edge of the paddle. The circuit and pinout supply the test-pad
identities by elimination.
 [Goodspeed photo archive][goodspeed]

The inspected archive's SHA-256 is
`11749326e281d8553ff1ccbe21e8dc7d187bf8d7440bf384089e3c24fd2dcc07`.

## Die locations

The **Test Pin Circuits** group in **ANALYSIS DONE** marks
the traced logic in original Metal-photo pixels. The output
polygon follows the long Q3016 site north of the driver bank.

| Shape | H bounds | V bounds | Sites |
| --- | --- | --- | --- |
| PAD_019 branch into U31 | 11,745–12,048 | 1,922–2,341 | Q34–Q39 |
| PAD_021 output driver | 659–1,317 | 7,268–9,751 | Q3016, Q3078, Q3080, Q3087, Q3089, Q3094, Q3096, Q3100, Q3107, Q3116, Q3117 |

[Companion die map][svg] · [Die-coordinate lookup][guide]

[svg]: ../AY-3-8913-companion.svg
[guide]: ../netlist/README.md
[bus]: bus-control.md#chip-select-and-the-two-effects-of-u31
[det-j]: DET-J-envelope-generator.md
[nets]: ../netlist/catalogues/nets.json
[pads]: ../netlist/catalogues/nets.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
[tandy]: https://tlindner.macmess.org/wp-content/uploads/2006/09/speechsoundcartridge.pdf#page=18
[goodspeed]: https://ay.strangled.net/elect_e.htm
[riddle]: https://seanriddledecap.blogspot.com/2023/12/gi-ay-3-8913-sound-generator-ay-3-8913.html
