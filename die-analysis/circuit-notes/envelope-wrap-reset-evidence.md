# Reset at the end of a descending envelope

A descending repeat (`$08`) jumps from zero to 15 at wrap. A descending hold (`$09`) stays at zero. When reset arrives close to the jump, the duration of the high request and the analog response both affect the voltage on Channel A.

## From the counter to pin 17

| Stage | What the die shows |
| --- | --- |
| Last count transition | With U445 low, J01–J04 can carry from count 15 to 0. The J04 live bit U849 falls while its inverted sample U850 is still low. The two stripes reach Q1059 and Q1047 at J05 and the separate wrap detectors Q3034/Q3038 and Q3047/Q3048. Both shapes reach this count transition. |
| Which level follows | Both shapes have CONTINUE set, so Q1096 holds the common blanking line U446 low. For `$08`, HOLD and ALTERNATE are both zero. Direction stays unchanged, and count 0 requests level 15 on the descending ramp. For `$09`, HOLD is one and ALTERNATE is zero. Direction reverses at the wrap and J05 holds the new endpoint, level zero. |
| Transfer the four bits | Q0793, Q0860, Q0925 and Q0987 pass the four bits while U445 is high. During the preceding low phase their stored outputs can still represent the old level. The shared **inverted** lanes U87, U288, U467 and U468 are all low for level 15 and all high for zero. |
| Select the envelope at A | With R7 at `$3F` and R10 at `$10`, envelope mode is selected. The mixer bypasses are on, and U941 enables Q3563, Q3554, Q3561 and Q3562 at K02. When all four bits request 15, Q3412/Q3453/Q3487/Q3519 release U902. Load Q3353 raises it and Q3566 can supply U1018, PAD_017, package pin 17. |
| Clear the mode and release the pad | The /RESET pad drives active-high reset. Q125 and the write/reset driver take U37 low. With /CS low, reset enables the register selects and drives the internal write data low. With U210 and U37 low, Q1417 and Q1421 release the R10 write-enable U965. The G03 mode bit clears through the Q3285 write position. U941 falls and U935 rises, selecting the fixed nibble, already zero. Level zero releases all 15 output branches. The voltage at the loaded pin can take time to settle. |
| Restart the envelope | The R15 write/reset path also opens. Q1172 raises U440, which clears the live count and saved direction and can open the sample phase through Q1109, U1015 and Q1116. The R10 mode switches and the R15 restart circuit have separate routes. A quiet pin alone cannot time them. |

The paired Metal and Removed views below show the bit-3 sample switch,
one pair of K02 input switches and the level-15 output branch. The four
sample switches and their lane assignments are listed in the
[envelope lane table](DET-J-envelope-generator.md#attack-selection-and-the-four-dac-lanes).
At J05 the Q1047/Q1059 gate approaches and at G03 the Q3285 write
position follow the existing photo and cell records. Their individual
terminal records are still partial or location-only. The K02 selector,
the four U445 sample switches and Q3566 have accepted terminal assignments.
[Paired die photos](figures/envelope-wrap-reset-photos.png) · [Wrap and direction](DET-J-envelope-generator.md#wrap-and-direction-state) · [R10 reset and selection](DET-G-amplitude-and-envelope-registers.md#channel-a-and-b-amplitude) · [K02 output branches](DET-K-output-level-decoder.md#the-15-decoder-columns-and-output-branches)

## Where fixed tone and envelope meet in Channel A

**K02 can select level 15 as soon as the last of its four mismatch inputs releases.** The die wiring supports the phase order already used in the replica for both rising edges. It also shows why the two physical rises can take different times within that phase. [K02 and its 15 outputs](DET-K-output-level-decoder.md#the-15-decoder-columns-and-output-branches)

**Fixed tone.** R10 holds `$0F` and R7 holds `$3E`. All four fixed bits already request 15. The noise bypass keeps U141 low. U764 opens the F03 match path. The held match flips the tone bit at F03.P6/U262 once. Q0718 then lowers U138, U268 rises, and Q0767 lowers the common mute U265. Its four pull-downs release the four true decoder rails. The fixed inputs and the mode switches keep their prior values throughout this rise. F03's sample, match and output have accepted external bindings. The internal toggle follows the extracted F01 reference and the matching F03 switch windows in Metal and Removed. Individual terminal assignments inside F03 remain incomplete. [F01 toggle and F03 comparison](DET-F-tone-output-control.md#how-one-match-flips-the-tone-bit) · [Channel A mixer](DET-B-mixer-enable.md#the-three-mixers-and-dac-banks)

**Descending envelope.** R7 holds `$3F` and keeps U265 low. R10 holds `$10` and keeps the four envelope selectors on via U941. With shape `$08`, the live count rolls from 15 to 0 while U445 is low and its four output switches are off. The approaching sample is already asking for level 15. U764 reaches U445 through the U1015 stage. When U445 goes high, the four switches pass the prepared bits. Their stored gate nodes rise, their four shared inverse outputs fall, and the selected inverse inputs inside K02 fall. This releases the same four true rails, through a different set of pull-downs. Shape `$09` also wraps its count, but holds the output at zero. ATTACK and blanking select the data ahead of the four physical sample switches. The replica applies ATTACK to the sampled ramp at its output. Here ATTACK stays zero through wrap and reset. A write that changes ATTACK also opens the physical sample via U440 and is a separate timing case. [U445 phase driver](DET-J-envelope-generator.md#sample-phase-and-counter-clear) · [Direction, blanking and the four sample switches](DET-J-envelope-generator.md#attack-selection-and-the-four-dac-lanes)

| Bit | U445 switch → held node | Shared inverse → selected inverse through U941 | Pull-down on selected inverse / pull-down on U265 | First common true rail → complement | Switch holding U902 low |
| ---: | --- | --- | --- | --- | --- |
| 0 | Q0793 → U449 | U87 → U981 | Q3511 / Q3434 | U920 → U976 | Q3412 |
| 1 | Q0860 → U454 | U288 → U978 | Q3484 / Q3431 | U917 → U975 | Q3453 |
| 2 | Q0925 → U456 | U467 → U979 | Q3539 / Q3429 | U918 → U974 | Q3487 |
| 3 | Q0987 → U989 | U468 → U980 | Q3540 / Q3430 | U919 → U977 | Q3519 |

![Metal and Removed crops of the two bit-0 pull-downs and the four level-15 mismatch switches.](figures/channel-a-level15-rails.png)

Each held node has one channel connection, its U445 switch, and feeds the gate of its output inverter. Beyond the already-enabled mode switches, the true rails, complements and U902 have loads and ground switches. There is no further clock or feedback latch in those K02 drivers. All four complements must fall before load Q3353 can raise U902 and turn on Q3566 to feed U1018, PAD_017, AY pin 17. If the bits arrive at different times, an intermediate code could briefly select another of the 15 output branches. The intermediate internal codes remain unknown. The catalogue check walks the actual drivers and reproduces all 1,024 settled combinations of fixed level, envelope level, mode and mute. Zero releases all 15 branches. [Accepted terminals and pad query](../netlist/tools/die_netlist.py) · [Input switches and decoder columns](DET-K-output-level-decoder.md#k02-ref-level-selection) · [Sample, selector and pad photos](figures/envelope-wrap-reset-photos.png)

### How global reset and an R10 mute end the pulse

Global reset clears the amplitude registers and restarts the envelope. A WRITE of zero to R10 selects the fixed zero level on A while the shared envelope and Channel B continue. Both routes ultimately turn off the channel's DAC branches. The four-bit model indicates when the drive is enabled. The pin's decay depends on the output load. [Envelope-shape control](DET-J-envelope-generator.md#when-reset-arrives-at-a-descending-wrap) · [Digital output contract](../../VHDL/README.md#digital-output-contract)
