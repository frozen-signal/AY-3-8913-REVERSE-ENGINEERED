# AY-3-8913 die analysis

Read the [functional reference](AY-3-8913-functional-reference.md) for chip behavior and measured timing. The [illustrated circuit reference (PDF)](AY-3-8913-reference.pdf) shows the circuits behind that behavior. Open the [companion die map (SVG)](AY-3-8913-companion.svg) alongside it to locate circuits on the die.

Use the [searchable netlist](netlist/README.md) to look up a device, net or die coordinate. The circuit notes below include the relevant figures. [Full-resolution die photographs and credits](../README.md#die-photographs)

The whole-chip EDIF covers all 24 package positions and all 10,958 catalogued device terminals. Its companion JSON identifies the physical site or repeated-cell reference for each assignment. [Chip EDIF](netlist/edif/AY-3-8913.edf) · [Hierarchical netlist, evidence and verification](netlist/README.md#hierarchical-edif-200)

## Bus, addressing and input pads

- [Input-pad branches](circuit-notes/input-pad-branches.md)
- [A8/A9 address check](circuit-notes/a8-a9-address-check.md)
- [Bus control](circuit-notes/bus-control.md)
- [DET.A data and address interface](circuit-notes/DET-A-address-check.md)
- [Register address latch and decoder](circuit-notes/register-address-latch-decoder.md)
- [DET.I period register interface](circuit-notes/DET-I-period-register-interface.md)

## Clock, reset and test pins

- [RESET input buffer and clock divider](circuit-notes/reset-and-clock-divider.md)
- [Test-pin circuits](circuit-notes/test-pins-circuits.md)

## Tone and period counters

- [DET.E tone and envelope period counters](circuit-notes/DET-E-tone-and-envelope-periods.md)
- [DET.F tone output and counter clear](circuit-notes/DET-F-tone-output-control.md)

## Noise generator

- [DET.C noise period register and divider](circuit-notes/DET-C-noise-period.md)
- [DET.D noise shift register](circuit-notes/DET-D-noise-generator.md)
- [The first noise transition after warm reset](circuit-notes/noise-start-after-reset.md)

## Envelope generator

- [DET.J envelope generator](circuit-notes/DET-J-envelope-generator.md)
- [Reset at the end of a descending envelope](circuit-notes/envelope-wrap-reset-evidence.md)

## Mixer, amplitude registers and DACs

- [DET.B mixer enable register](circuit-notes/DET-B-mixer-enable.md)
- [DET.G amplitude and envelope shape registers](circuit-notes/DET-G-amplitude-and-envelope-registers.md)
- [DET.H channel C amplitude register](circuit-notes/DET-H-channel-c-amplitude.md)
- [DET.K output level decoder and DAC](circuit-notes/DET-K-output-level-decoder.md)
