# DET.K output level decoder and DAC

DET.K selects the four-bit fixed or envelope level for each
channel, applies the mixer mute, and decodes the result into
one of 15 output transistor branches. Level zero releases all
15. K02 is the fully connected reference for channel A. K01
is channel B and K03 is channel C. [DET.B mixer trace][b] · [DET.G amplitude registers][g] · [DET.H amplitude register][h] · [DET.J envelope outputs][j]

| Channel | Bank | Active-high mute | Pad route | AY-3-8913 package output |
| --- | --- | --- | --- | --- |
| A | K02 REF | U265 at P6 | P1/U1018 to PAD_017, `review32-path1094` | Pin 17 |
| B | K01 | U270 at P6 | P1/U1034 to PAD_018, `review36-path1153` | Pin 15 |
| C | K03 | U269 at P6 | P1/U1019 to PAD_016, `review32-path1103` | Pin 18 |

[Pad connections][pads] · [GI pinout, PDF p. 2][gi]

## K02 REF level selection

U935 is high when A's amplitude bit 4 is zero and turns on
the four fixed-level switches. U941 is high when bit 4 is one
and turns on the four envelope switches. Both sets carry
inverted level bits. Each selected bit feeds an inverter with
a second pull-down controlled by U265. A second inverter makes
the complementary decoder rail. [Devices](../netlist/catalogues/devices.json) and [nets][nets]

| Bit | Fixed input and switch | Envelope input and switch | Selected inverse | True decoder rail and pull-downs | Complementary rail and inverter |
| --- | --- | --- | --- | --- | --- |
| 0 | U938 via P12, Q3586 | U87 via P5, Q3563 | U981 | U920, Q3511 and Q3434 | U976, Q3396 |
| 1 | U937 via P11, Q3574 | U288 via P3, Q3554 | U978 | U917, Q3484 and Q3431 | U975, Q3437 |
| 2 | U954 via P15, Q3575 | U467 via P9, Q3561 | U979 | U918, Q3539 and Q3429 | U974, Q3483 |
| 3 | U936 via P10, Q3581 | U468 via P4, Q3562 | U980 | U919, Q3540 and Q3430 | U977, Q3537 |

The true rails take their loads from Q3357, Q3390, Q3355 and
Q3356 in bit order. The complementary loads are Q3352, Q3351,
Q3350 and Q3541. When U265 goes high, the four mute switches
ground the true rails. The complementary rails rise, which
makes the decoder see `0000` regardless of the level source.
 [Accepted nets][nets]

```mermaid
flowchart LR
    F["Inverted fixed bits"] --- SWF["Four switches · U935"] --- D["Inverted selected bits"]
    E["Inverted envelope bits"] --- SWE["Four switches · U941"] --- D
    D --> NOR["Four NOR stages"]
    M["U265 · mute"] --> NOR
    NOR --> T["True bits"]
    T --> N["Four inverters"] --> C["Complementary bits"]
    T --> DEC["15 four-input NOR decoders"]
    C --> DEC
    DEC --> OUT["15 individual VCC-to-pad switches"] --> P["P1 / U1018 · PAD_017"]
```

In the descending-envelope reset trials, level 15 could reach A only
while U941 selected the envelope and the mixer allowed it through.
The four low inverted inputs then release the U902 decoder output
and Q3566 can supply pin 17. Reset clears R10 bit 4 and selects the
already-zero fixed nibble. All output branches then release the pad.
The loaded pin has its own voltage response. A rise crossing a
threshold after reset leaves the earlier state of U902 undetermined.
[Pin response during an envelope wrap](envelope-wrap-reset-evidence.md#from-the-counter-to-pin-17)

## The 15 decoder columns and output branches

Each column has a load to VCC and four pull-downs. One mismatch
on any bit sinks its output. For example, U902 is loaded by Q3353.
Q3412, Q3453, Q3487 and Q3519 can ground it on U976, U975,
U974 and U977 respectively. All four are low for level 15,
so U902 rises and Q3566 conducts from VCC to U1018. In the
level-14 column, Q3397 checks true bit 0 and the other three
switches still check the complements. This selects `1110`.
The same check across the array gives descending levels
15 through 1 from west to east in K02. [Metal photo][metal]

Each decoded gate selects a separate VCC-to-output transistor.
All 15 K02 channel terminals toward the pad are recorded on
U1018. K01 rows run from level 15 at the top to level 1 at the
bottom. Turning K01 90° counterclockwise lines up that order
with K02. K03 reroutes the five highest levels locally. The K01
via points below are approximate centers of the VIA boxes in
the analysis SVG.
[Metal photo][metal] · [Removed photo][removed]

| Level | K02 decoder and load | A, K02 output | B, K01 load → output gate | K01 west via (x, y) | C, K03 output |
| ---: | --- | --- | --- | --- | --- |
| 15 | U902, Q3353 | Q3566 | Q3165 → Q3166 | (1816, 10828) | Q3569 + Q3571 |
| 14 | U903, Q3354 | Q3576 | Q3170 → Q3180 | (1816, 10894) | Q3572 |
| 13 | U904, Q3367 | Q3589 | Q3179 → Q3208 | (1816, 10984) | Q3568 |
| 12 | U905, Q3368 | Q3582 | Q3184 → Q3196 | (1812, 11052) | Q3583 |
| 11 | U906, Q3369 | Q3567 | Q3193 → Q3197 | (1816, 11138) | Q3570 |
| 10 | U907, Q3370 | Q3587 | Q3198 → Q3223 | (1810, 11210) | Q3588 |
| 9 | U908, Q3371 | Q3584 | Q3205 → Q3214 | (1810, 11296) | Q3585 |
| 8 | U909, Q3372 | Q3578 | Q3209 → Q3213 | (1812, 11364) | Q3579 |
| 7 | U910, Q3373 | Q3564 | Q3217 → Q3218 | (1810, 11454) | Q3547 |
| 6 | U911, Q3374 | Q3555 | Q3221 → Q3226 | (1814, 11524) | Q3548 |
| 5 | U912, Q3375 | Q3556 | Q3234 → Q3235 | (1816, 11614) | Q3549 |
| 4 | U913, Q3376 | Q3557 | Q3237 → Q3241 | (1818, 11680) | Q3550 |
| 3 | U914, Q3389 | Q3558 | Q3246 → Q3247 | (1816, 11770) | Q3551 |
| 2 | U915, Q3377 | Q3559 | Q3249 → Q3254 | (1814, 11838) | Q3553 |
| 1 | U916, Q3378 | Q3560 | Q3256 → Q3258 | (1816, 11928) | Q3552 |

The K01 level-8 row now includes Q3597 and Q3598 at the
formerly unnumbered windows. They occupy the Q3442 and Q3526
positions of the Channel A reference. The four upper channel
terminals at Q3598, Q3210, Q3597 and Q3211 share U1088. Their
lower channel terminals join the ground return at the contact
near (2385, 11414). Q3597's gate is on U897, and Q3211's
gate is on U900. Q3598 and the neighboring Q3204 gate share
a reviewed Metal span on U1089. The row pattern identifies
the U1089 rail as the inverted bit-3 check for `1000`.
U1088 extends east to Q3209's channel. At the west via near
(1814, 11368), it follows the accepted Metal route to Q3213's gate.
This carries the level-8 select from Q3598.T0 to the output switch.
Q3210's gate is on U1096, the true bit-2 rail.
U1099 carries true bit 3 from the Q3275/Q3276 channel junction and
the Q3274 load to Q3147's gate and seven decoder gates. Q3147 and
its Q3156 load drive the complementary U1089 rail to eight decoder
gates, including Q3204 and Q3598.
Bit-3 decoder rails
Q3213 gate integration
Level-8 extraction

The bank-side Metal at (1198, 11911) meets the accepted
U1034 pad lead. The November 17 review confirmed that the pad-side
channel terminal of each of the 15 K01 output devices in the table
shares P1/U1034. All 15 pad-side contact locations are now recorded
as T0 in the catalogue. For example, Q3213.T0 is near (1542, 11483)
and Q3213's gate is on the level-8 select U1088.
The U01 branch at P13 is a local addition at Q3150 and Q3153 whose
function remains open.

[Metal photo][metal] · [Removed photo][removed] · [Accepted pad leads][pads]

K03's two level-15 windows share U1029 at their gates,
VCC on one side, and U1019 on the output side. Q3569 and
Q3571 therefore act as parallel fingers of the same
selection. The next four column gates U1030–U1033 reach
Q3572, Q3568, Q3583 and Q3570 on the reworked Metal in
the lower-left bank. All six devices have their output
terminals accepted on U1019. The other ten output
positions follow the common bank pattern in the photos.
 [Metal photo][metal] · [Removed photo][removed]

### Channel B gate route check

The November 17 photo check used the four gate positions in each
decoder row to match its level to K02. In Removed, each row runs
from its load to a separate west contact. The upper Metal runners
reach the gates expected from K02. The level-13 runner bends south
into Q3208. The level-10 runner makes a separate jog farther down
to Q3223.
[Metal photo][metal] · [Removed photo][removed]

Levels 7 through 1 have the same straight layout as K02 after
rotation. For level 4, Removed shows Q3237's row reaching
`via-auto-03335`, and Metal shows Q3241's straight gate runner
approaching its west edge. A dark spot covers part of the Metal
landing at (1818, 11680).
[Companion die map](../AY-3-8913-companion.svg) · [Metal photo][metal] · [Removed photo][removed]

### Traced decoder gates in K01 and K03

K01 Q3241’s gate reaches the strapped gate and channel of Q3237 on U1132. Removed shows the level-4 diffusion continuing through Q3242, Q3240, Q3238 and Q3239 to the west contact at (1818, 11680). Metal and the saved trace identify the Q3241 runner at that contact.

| K03 rail | Previously open gates | Traced load |
| --- | --- | --- |
| U1133, true bit 0 | Q3407 | Q3366 |
| U1134, true bit 2 | Q3479, Q3480, Q3482 | Q3393 |
| U1135, complementary bit 2 | Q3497, Q3498, Q3499 | Q3358 |
| U1136, complementary bit 3 | Q3532, Q3533 | Q3542 |

Q3485’s gate is on U1134 and its west channel is on U1135. Two contacts on the east side connect gate Metal to the local diffusion at (4634, 14132) for U1133 and (4476, 14280) for U1134. Q3542 has its gate and left channel on U1136 and its right channel on Vcc. [Metal and Removed with the accepted paths](figures/k01-k03-decoder-traces.png)

## Input paths for K01 and K03

The B and C mode switches select the same pair of sources
as K02. K01 uses U898 for fixed level and U899 for envelope.
K03 uses U1022 for fixed level and U1025 for envelope. The
table follows the points where the fixed and envelope
switches meet before the inverter and mute stage.
[DET.G B amplitude paths][g] · [DET.H C amplitude paths][h] · [Accepted nets][nets]

| Bit | Envelope net (port on all banks) | K01 fixed net and its switch | K01 envelope switch / mute clamp | K03 fixed net and its switch | K03 envelope switch / mute clamp |
| --- | --- | --- | --- | --- | --- |
| 0 | U87 (P5) | U891 via P14, Q3279.T1 | Q3284 / Q3282 | U1035 via P16, Q3596 | Q3546 / Q3436 |
| 1 | U288 (P3) | U886 via P2, Q3263 | Q3265 / Q3267 | U1036 via P17, Q3565 | Q3543 / Q3435 |
| 2 | U467 (P9) | G09.P1.B U926, Q3268.T0 | Q3269 / Q3270 | U1037 via P18, Q3573 | Q3544 / Q3432 |
| 3 | U468 (P4) | G08 inverse U921 to Q3273 | Q3277 / Q3276 | U1038 via P19, Q3580 | Q3545 / Q3433 |

In K01 the bit-1 switch pair meets on U896, and Q3266
inverts it onto U897. The bit-0 pair meets on U901, and
Q3281 inverts it onto U900.

The bit-2 switches Q3268 and Q3269 share U1098 at their selected-side
channel ends. U1098 reaches Q3272's gate through the west contact near
(1918, 12174) and the user-confirmed Metal continuation.

The four mute clamps lie along the
U270 Metal runner at their true-bit outputs. U1096 connects the Q3272
and Q3270 channel taps and the Q3271 load to the bit-2 decoder gates.
G08.P1.B carries U921 to Q3273.T0 past the dust speck. Q3273.T1 is on
U1097, the selected inverse bit-3 branch to Q3275's gate.
 [Paired die routing][metal] · [Removed photo][removed] · [DET.G western branches][g]

In K03, Q3596 is the accepted switch at the former unboxed
bit-0 position, with the U1022 gate approach confirmed in
promotion 40.
[K03 input trace][h] · [Metal photo][metal]

All 44 K accesses attach to their saved drawing routes.
K02 has all 118 local devices recorded. K01 and K03 have
the pad, port and terminal evidence described above and
photo correspondences for the rest of the array.
 [DET registry][blocks]

### Channel C mux and mute taps

In Removed, the selected-side stripe at each envelope switch
continues north to a contact. In Metal, a short runner from that
contact reaches the first inverter gate. The via points below
are approximate centers of the VIA boxes in the analysis SVG.
[K03 switch locations][h] · [Removed photo][removed] · [Metal photo][metal]

| Bit | K03 selected input | Via to Metal (x, y) | Inverter gate | Load and mute clamp on its true-level output | K02 input → true level |
| ---: | --- | --- | --- | --- | --- |
| 0 | U1039 | (4638, 14530) | Q3503 | Q3366 and Q3436 | U981 → U920 |
| 1 | U1028 | (4296, 14422) | Q3486 | Q3392 and Q3435 on U1027 | U978 → U917 |
| 2 | U1090 | (4472, 14632), `via-auto-04244` | Q3535 | Q3393 and Q3432 | U979 → U918 |
| 3 | U1091 | (4550, 14636), `via-auto-04257` | Q3536 | Q3388 and Q3433 | U980 → U919 |

The four mux-to-inverter connections match their K02 counterparts.
The bit-1 gate approach changes shape at Q3486, where Metal reaches
the contact west of the gate. At its K02 counterpart Q3484 the
contact is below the gate. The joins at Q3544/Q3573 and Q3545/Q3580
are already drawn. The northward handoffs to Q3535 and Q3536 are
recorded here from the paired photos.

U269 runs in Metal across the four clamp gates. In Removed, the
true-level channel stripe is east of both the inverter and clamp
in bits 0 and 2, and west of both in bits 1 and 3. The other
channel sides return to ground through the contacts near
(4436, 14058) for bits 1 and 2 and (4598, 14058) for bits 0 and 3.
That gives each bit the same two pull-downs as in K02. High U269
grounds all four true-level outputs.
[Metal photo][metal] · [Removed photo][removed]

## Datasheet check and digital output

GI shows three DACs with 16 levels. The amplitude section
gives each a fixed four-bit level or the shared four-bit
envelope. Figure 3 shows the normalized output climbing
in logarithmic steps from level 0 through 15 when the mixer
passes the envelope. The die decoder gives those same
16 codes and selects output devices with different channel
geometries. The geometry and logical connections establish
which branch a code selects. The voltage for each code
depends on the device characteristics and the output load.
The exact levels and matching between the banks remain open.
[GI amplitude and DAC diagrams, PDF pp. 4–6, printed pp. 5-20–5-22][gi]

For the digital equivalent, each channel's four-bit output is
zero while its mixer mute is high. Otherwise it is the envelope
level when the amplitude register's mode bit is high and the
fixed level when that bit is low. The reference check covered
all 1,024 combinations of the two four-bit inputs, mode and
mute. It selected exactly the expected branch for each
nonzero code and released all branches for zero.

[b]: DET-B-mixer-enable.md#the-three-mixers-and-dac-banks
[g]: DET-G-amplitude-and-envelope-registers.md#channel-a-and-b-amplitude
[h]: DET-H-channel-c-amplitude.md#fixed-and-envelope-level-selection-in-k03
[j]: DET-J-envelope-generator.md#direction-alternate-and-the-dac-lanes
[nets]: ../netlist/catalogues/nets.json
[blocks]: ../netlist/catalogues/circuits.json
[pads]: ../netlist/catalogues/nets.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
