# The first noise transition after warm reset

With R6 set to one, the first high on Channel A appeared between rising AY clocks 273 and 274 in eight warm starts. The divider can accept or skip the falling edge adjacent to reset release. Skipping it reproduces the common output timing. The internal switching order remains open.

## Which clock fall can move the divider?

The reset pad drives an internal signal called R4. High R4 holds U73 low through Q2067 and U68 low through Q2037. With CLOCK high, Q2075 also holds U66 low. U51 is then high, so the divider samples its reset state. U47 is low, so the two transfer switches Q3590 and Q2982 are off. These points can be followed in the two original photographs. [Paired die photos](figures/noise-start-after-reset-photos.png) · [Reset buffer and startup latch](reset-and-clock-divider.md#clock-input-and-phase-generator)

| Order at the circuit | What happens at the nearby CLOCK fall | What follows |
| --- | --- | --- |
| R4 falls while CLOCK still holds U66 low long enough | Q2039 can raise U73. Q2073 turns on and keeps U66 low after Q2075 turns off. U68 rises as CLOCK falls, the sample phase U51 falls, and the transfer phase U47 can rise. | The ring transfers from 11 to 10 at this fall. The first rising CLOCK after release samples 10. |
| CLOCK falls while reset still holds U73 low long enough | Q2075 turns off and load Q2074 raises U66. Q2032 holds U47 low. Releasing R4 while CLOCK remains low lets U51 fall, but U66 still inhibits transfer. | The ring holds 11. The next CLOCK high lets Q2075 pull U66 low and lets U73 rise. The following fall makes the first transfer. |

The two orders give different stable states with the **same external levels**, CLOCK low and reset released. At the boundary, the outcome depends on whether U73 rises enough to keep Q2073 on before U66 can inhibit the transfer. The routes identify both possibilities. Assigning an actual time would require the internal voltages and device delays. [Phase switch connections](reset-and-clock-divider.md#clock-input-and-phase-generator)

## From the divider to D17

1. **The divider sends the sample.** Q3590/Q2982 transfer the ring and the three divider bits produce one U58 window per eight clocks. Q1842 supplies the sample line, and Q1796 pulls it low between windows. Q1796's right channel runs north, turns west near (14109, 5027), and joins the north–south runner near (13913, 5027). The runner reaches the metal contact near (13859, 5090). The accepted extraction now names the entire conductor U109. U54 is the divider-side alias. The local Q1796–Q1842 trace and the long sample runner were accepted in separate batches. The circuit notes followed the short branch between them, but the extraction lacked the segment and its junction. This left two records for one conductor. [Divider outputs](reset-and-clock-divider.md#follow-the-outputs)
2. **The period counter controls the shift phases.** U109 enables Q0465 to sample equality with R6. The separate divider output U56 drives Q0428 to release U149. U152 can still hold low, keeping U134 high through Q0458's inverter and keeping Q0488's clear feedback active. With U134 high, Q1771/Q1772 hold the sample controls low and the register holds its bits. As U134 falls, P10/U261 can rise to sample. The subsequent P8/U259 phase stores the result. [Noise-period match and clear](DET-C-noise-period.md#match-and-clear) · [Shift-phase drivers](DET-D-noise-generator.md#shift-phase-drivers)
3. **The first shift is hidden at the output.** R4 on Q0622 clears D17's sample node during reset. With the register cleared, Q0509 selects the inverted D04 bit. Q0510 and the Q0561 sample path let C1/U1086 rise. Q0512 then copies that one to the D17 state node U1082. It takes 16 more completed shifts to reach D01 and the noise output U167, which feeds the mixers. [D17 feedback and first sample](DET-D-noise-generator.md#reset-and-the-first-sample)

The table counts **rising** AY clocks from reset release and gives the replica's digital events. R6 is one in the target runs. The replica requests a shift on every second accepted period match, giving one completed shift per 16 AY clocks once running. This use of alternate matches is a modeling choice. The delay from U56 releasing U149 to U152 changing state and the overlap of P10, P8 and P9 remain unmeasured on the die. [Period model](../../VHDL/NOISE_PERIOD.vhdl) · [Divider model](../../VHDL/TIMING_GENERATOR.vhdl)

| Adjacent fall in the model | First two period matches | First one captured at D17 | First high at D01 (shift 17) | Following highs at shifts 34, 51 and 62 |
| --- | --- | --- | --- | --- |
| Counted | 8, 16 | 16 | 272 | 544, 816, 992 |
| Skipped | 9, 17 | 17 | 273 | 545, 817, 993 |
