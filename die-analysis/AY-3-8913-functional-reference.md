# AY-3-8913 functional reference

These findings apply to die `90-32120 001`. Register names follow GI's octal notation. The envelope-shape register R15, for example, is at bus address `$0D`. [GI datasheet](https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf) · [Die drawings and circuit notes](README.md)

## Address retention and readback

On this die, the upper address matches with A9 low, A8 high and DA[7:4] zero. The register number and match follow the inputs during LATCH ADDRESS and are held on exit. Each new latch replaces both, including when the address misses. [Address check](circuit-notes/a8-a9-address-check.md#saving-the-result)

### Does the host need to send the register address again?

After ordinary deselection, **no**. With BDIR and BC1 inactive through a 4.47 µs /CS pulse, the first READ returned the register last *addressed*, even when the last register *read* was different. A WRITE likewise went to the last addressed register. A rejected address stayed rejected across reselection. During deselection the die can drive alternate data on its internal bus while the package drivers are off. Whether that data briefly reaches the pins at reselection remains open. [Address latch](circuit-notes/register-address-latch-decoder.md#what-survives-ordinary-chip-select-reselection) · [Chip-select handoff](circuit-notes/bus-control.md#handoff-with-ordinary-bus-access)

After warm reset, **yes**. Reset clears the match. A READ before a fresh valid address leaves DA released, so a line can still show its previous level. Once addressed again, the mapped registers read zero.

**Unused register bits read as zero**, including on a READ without relatching. For example, writing `$F5` to R1, R3 or R5 and reading the held address returns `$05`. The amplitude registers return the stored fixed nibble even while the envelope controls the output. [Coarse-byte readback](circuit-notes/DET-I-period-register-interface.md#reading-a-tone-coarse-byte-without-resending-its-address)

**R16 and R17 have no storage, but the chip drives a byte on READ.** Immediately after latching either address, READ returns its address byte (`$0E` or `$0F`). With /CS held low, a WRITE followed about 2.79 µs later by a READ at the held address returned the written byte, even after the host drove its complement during INACTIVE. Relatching the address restored the address byte. The internal source and maximum retention time remain unknown. [Absent-register readback](circuit-notes/register-address-latch-decoder.md#reading-an-absent-port-after-a-write)

### AY-3-8913 pin timing

Bus commands are asynchronous to the generator CLOCK. At 2.5 MHz a CLOCK cycle lasts 400 ns, already longer than GI's 350 ns READ-access limit. A replica that updates DA only once per AY clock can miss the host's deadline. [GI timing limits and diagrams](https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf#page=8) · [Choosing SYS_CLK](../VHDL/tests/README.md#choosing-sys_clk)

## Tone

The die produces one sample window every eight input clocks. A sampled equality clears the tone counter and toggles the channel. The die model settles the tone bits high during reset with CLOCK running. Tone and noise continue counting while bypassed by the mixer and while the chip is deselected. [Clock divider](circuit-notes/reset-and-clock-divider.md#sample-output-and-downstream-clocks) · [Tone toggle and reset](circuit-notes/DET-F-tone-output-control.md#how-one-match-flips-the-tone-bit)

**Period zero takes a full 12-bit count.** Channel A toggled every 32,768 input clocks, about 18.31 ms at 1.790 MHz. A live WRITE that shortens a period below the current count can also force a wrap. Changing Channel C from 81 to 60 produced 33,728 clocks between rises, one full counter wrap longer than its ordinary 960-clock cycle.

**Byte order affects phase.** With 768 clocks between writes changing A from `$070` to `$150`, writing R0 first made A rise 108.71 µs into the gap. Writing R1 first kept A low through the gap, with its first rise 824.43 µs after R0. Both final cycles took 5,376 clocks. Channels can also stay aligned across staggered writes. At period 112, A/B and A/C ran in phase with the two channels programmed 224 input clocks apart in either order. [Period counters and comparison](circuit-notes/DET-E-tone-and-envelope-periods.md#count-carry-and-compare)

### Changing R0 at a running tone match

With A and C playing together at period 112, writing 160 to A can leave its next rise aligned with C or postpone it by 384 input clocks. In the latter case A counts the extra 48 increments before toggling. In both cases the WRITE succeeds and the next full A cycle takes 2,560 clocks.

The table gives the time from WRITE entry to the target rising AY clock. At some leads the original chip produced both outcomes.

| R0 change | WRITE lead (ns) | A cycle spanning the target (AY clocks) | Next A cycle (AY clocks) |
| --- | ---: | ---: | ---: |
| `$20` → `$40` | 110 | 512 or 768 | 1,024 |
| `$20` → `$40` | 124 | 768 | 1,024 |
| `$20` → `$E0` | 110 | 512 | 3,584 |
| `$20` → `$E0` | 124 | 512 or 2,048 | 3,584 |

A same-value WRITE preserved the cadence. The VHDL models the old match persisting for 28 ns divided by the number of unequal bits, followed by a 20 ns sense delay. These are model parameters. The die's switching times remain unknown. [Tone match circuit](circuit-notes/DET-F-tone-output-control.md#which-tone-edge-follows-a-live-r0-write) · [Known differences](../VHDL/tests/README.md#interpreting-the-results)

## Noise

The shift register has 17 bits. Bit 0 feeds the mixer. Each shift uses the previous state for both assignments.

```text
next[16]   = state[0] XNOR state[3]
next[15:0] = state[16:1]
```

In the switch model, reset during the hold phase clears the register. The first three shifts give `$10000`, `$18000` and `$1C000`. The first high reaches bit 0 on shift 17. At R6 = 1, the first high on Channel A fell between rising AY clocks 273 and 274 in eight warm starts. The exact time of the first internal shift remains unknown. [Reset and first shift](circuit-notes/DET-D-noise-generator.md#reset-and-the-first-sample)

**R6 = 0 gives 512 input clocks per shift**, compared with 16 at period one. At R6 = `$1F`, the sequence repeated after 131,071 shifts, with 36.324328 s between corresponding rising edges. The next 495 bits also matched the start. [Full sequence and repeat](../VHDL/tests/vectors/channel-a-noise-bits-through-first-repeat.txt)

Reading R6 normally left the noise rate unchanged. Two reads returned `$05` with `$01` programmed while the output continued at the period-one cadence. Other reads returned `$01`. The extra bit and an isolated slow start remain unexplained. [R6 readback circuit](circuit-notes/DET-C-noise-period.md#does-reading-r6-change-the-noise-rate)

## Envelope

**Writing R15 restarts the envelope even when the shape byte is unchanged.** The restart is active during WRITE and resets the period counter, step divider, envelope count and shape state. In the settled model, the first step follows the second period match after restart. At period 16 and 1.790 MHz, rewriting shape `$0C` produced the first new step about 147 µs after WRITE ended and a wrap about 2.293 ms after WRITE ended. Alternating shapes `$A` and `$E` spend two full step intervals at each reversal endpoint. [Restart circuit](circuit-notes/DET-J-envelope-generator.md#step-hold-and-shape-restart) · [Wrap and direction](circuit-notes/DET-J-envelope-generator.md#wrap-and-direction-state)

**Period zero behaves as 65,536.** At 1.789745 MHz, each step took about 585.880 ms and a 16-step ramp took 9.37408 s. Writing zero to a running period-one envelope preserved its phase. Starting at zero after reset began in the low slot. After restoring period one at the observed phase, the first fast wrap came about 4.619 ms later.

**A live period write can change the next step.** Changing the period from 96 to 320 with 768 clocks between bytes gave different phases. R13 first produced an intermediate period of 64 and a rise about 180 µs into the gap. R14 first produced an intermediate period of 352 and a rise about 895 µs after the second WRITE. Both orders settled to a step every 2.86 ms.

When R13 changed from 32 to 96 near a match, the first step after wrap came after either 512 or 1,024 clocks. Later steps were 1,536 clocks apart. Rewriting 32 kept the 512-clock interval. The VHDL approximates this boundary with a two-SYS_CLK-cycle delay. [Envelope match circuit](circuit-notes/DET-J-envelope-generator.md#period-match-clear-and-step)

**Reset can truncate a rise already in progress.** Near the wrap of descending shape `$08`, reset can interrupt the jump from zero to 15. Shape `$09` stays at zero. Writing zero to R10 instead mutes A while B continues following the shared envelope. A brief level-15 request can produce a partial rise at the loaded pin. At code zero all 15 DAC pull-up paths are off. [Channel A at envelope wrap](circuit-notes/envelope-wrap-reset-evidence.md) · [DAC output circuit](circuit-notes/DET-K-output-level-decoder.md)

## How the values were determined

Generator intervals come from counting AY CLOCK cycles between corresponding output transitions. For live tone writes, an unchanged channel identified the edge that the written channel kept or skipped. For bus reads, driving the opposite level during the preceding idle interval distinguished active drive from residual charge. Analog transition times include propagation to the observation point and depend on the output level, load and threshold.

## Remaining timing and measurements

Power-up state before reset, internal address-match retention during deselection, DA driver turn-on and release times, and the decision time for writes near a counter match remain open. The four-bit output model ends at the DAC inputs. Output delay, loading and channel-to-channel matching remain uncharacterized. [VHDL output contract](../VHDL/README.md#digital-output-contract) · [Whole-chip checks](../VHDL/tests/README.md)
