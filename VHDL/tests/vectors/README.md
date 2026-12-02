# AY-3-8913 test vectors

Each `-input-pins.txt.gz` file gives the time between digital input changes in femtoseconds and the new pin state. Its companion table supplies the unpacked input SHA-256, the trial count, the expected output intervals in AY clocks, and any allowed differences tied to a particular fabric rate and phase. The files with `-and-reads` also give four expected register bytes per trial.

| Data | What it contains |
| --- | --- |
| [Channel A noise bits](channel-a-noise-bits-through-first-repeat.txt) | 131,071 bits plus the first 495 bits of the next sequence. |
| [Channel A noise startup](channel-a-noise-startup-recharge-samples.txt) | Output-rise times in seven windows, in 32 ns units relative to the indicated WRITE marker. |
| [Tone and envelope writes at nominal timing](tone-and-envelope-period-writes-nominal-intervals.txt) | Tone-rise and envelope-step intervals for writes from 32 to 96 and same-value writes. |
| [Tone-period writes](tone-period-writes/) | Channel A intervals around a live WRITE and subsequent intervals on A and C. |
| [Envelope-period writes](envelope-period-writes/) | Wrap-to-step and subsequent step intervals, including minimum and maximum modeled input delay. |
| [Tone-period writes with readback](tone-period-write-readback/) | Channel A and C rise intervals, target clock and register bytes for a coarse control, six offset sweeps and six repeats. |

In the readback group, each timing offset is one 62.5 ns tick. Wide sweeps use −9, +9, 0, −2 ticks, early sweeps use −6, −4, −3, −2, and near-zero sweeps use −1, 0, +1, +3. Reversed sweeps apply the same offsets in reverse order. The input stream gives the actual pin timing.
