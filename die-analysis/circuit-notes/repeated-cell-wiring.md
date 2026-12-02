# Repeated-cell terminal wiring

The whole-chip EDIF assigns 10,958 of 10,958 catalogued terminal positions. For 5,466 of these positions, the published terminal evidence identifies a matching transistor in a traced reference cell. Each assignment keeps the physical target Q number, the reference Q number and terminal, and the conductor at both locations. The C02 reviews established 24 positions by user inspection and four more from the local photos, including the three terminals on the unboxed transfer switch. The Q0311 review added 12 individually identified positions in C03. The Q0474 review identified 12 C03 positions and C02/Q0454.gate. The C02 Q0473 drawing directly confirms three further positions (Q0408.T0, Q0505.gate and Q0505.T1). The saved C03 trace confirms four more positions, Q0414 right and Q0410 left on U1046, Q0469.gate on P7 and Q0489.T1 on Vcc. C04 has four individually traced NMOS switches in its two double outlines, with 18 neighboring terminal assignments now confirmed locally. The F02 and F03 traces resolve four hold switches and directly locate 32 neighboring pins. [Tone hold pairs](DET-F-tone-output-control.md#f02-and-f03) · [C02–C04 wiring](DET-C-noise-period.md#connections-in-each-cell) · [How to read a terminal assignment](../netlist/README.md#trace-a-terminal) · [Whole-chip terminal evidence](../netlist/edif/AY-3-8913.evidence.json)

| Family | Added positions | Open positions | Evidence used |
| --- | ---: | ---: | --- |
| C | 188 | 0 | C05 base switches, C01 optional count switches, the three through runners and the two distinct predecessor taps. |
| D | 405 | 0 | Nine devices per ordinary shift stage. Each local P3/P7 strap follows its own inverted bit. D03 takes its C1 tap out on U376. D04 uses its top P7 access. |
| E | 3,124 | 0 | E02-09 supplies the 24-device pattern. Carry follows each neighboring cell, P5–P8 follow their row, and P9/P10 follow their column. The west-end carry outputs have internal loads and capped outward accesses. |
| F | 82 | 0 | F01 supplies the ordinary switches and loads. Its separate Q3594 transfer switch corresponds to Q0908 and Q1452. |
| G | 369 | 0 | G02 supplies the switch and load positions. The mirrored and rotated copies use their own data, output and register-control runners. |
| H | 160 | 0 | Four level bits use their own P5 storage bridge and P6 DAC output. U880 is the shared hold control. H05 uses DA0/U84. |
| I | 533 | 0 | Each write pair, read-inhibit pair and precharge feeding the two period-data stripes follows its byte and DA bit. The P5/P6 drivers change at I08/I09. |
| J | 161 | 0 | The ordinary transfers use live and inverted-sample inputs from the preceding cell. Two previously unnamed interstage wires link J02 to J03 and J03 to J04. J05 has the extra HOLD inhibit. |
| K | 444 | 0 | The 15 decoder rows were checked against their loads, four mismatch windows, rails and DAC outputs. K03 reroutes the upper five levels and has two parallel level-15 output fingers. |

For example, E02-11 uses all 24 E02-09 transistor positions. Its west carry pair P1/P3 is U501/U500, and its east pair P2/P4 is U469/U470. At P9/P10 it takes the U828/U829 data pair. Its row controls P5–P8 are U764, U967, U968 and U76. Its eight private nets are scoped to E02-11. [Period array](DET-E-tone-and-envelope-periods.md)

## Reading the evidence

In the repeat catalogue, a target device names its reference. Each pin entry gives the reference pin, the reference conductor ID and the target conductor ID, in that order. Channel ends T0 and T1 are unordered. An existing local assignment fixes their order when present. A name such as `E02-11::N_EXTRACT_1106` denotes a conductor confined to that cell. Named shared wires appear across the hierarchy only where the circuit notes establish the connection. A successful EDIF import checks that the file carries these assignments. Physical interpretation rests on the Metal and Removed photos and the family circuit notes.

## Reviewed inventory windows

The seven saved paths establish the K01 level-4 select and four K03 decoder rails. The 55 marked terminals comprise ten formerly open gates and 45 positions previously assigned from K02. All 64 source objects are archived. [Decoder traces](DET-K-output-level-decoder.md#traced-decoder-gates-in-k01-and-k03)

The first photo pair shows E03-05 Q1199, the counterpart of E02-09 Q2358. Q1201 is a non-transistor outline. All 24 devices in E03-05 have assigned terminals. [Reference comparison](figures/e03-05-q1199-q1201-vs-e02-09-q2358.png) The remaining pairs show the earlier split-window and gate-landing questions, now resolved. Coordinates are native Metal-photo pixels. [Joint review photos](figures/repeat-review-sites.jpg)

The five unboxed windows are confirmed NMOS switches with all 15 terminals assigned. The saved artwork identifies 74 pin positions. A separate photo-derived G12 gate marker brings the local total to 75. Of the 60 neighboring pin positions, 59 previously relied on repeat-cell assignments and Q2790’s gate already had photo evidence. [Paired photos and accepted paths](figures/five-unboxed-switch-traces.png)
