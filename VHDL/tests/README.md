# Testing the AY-3-8913

From the `VHDL` directory, run `bash tests/run.sh all 50000000` to test the complete core at a 50 MHz `SYS_CLK`. Supply another frequency in whole hertz, or omit it to use the reference settings. The 22 unit benches exercise the components individually. Integration and use-case benches drive `AY8913` and check its outputs directly in VHDL-2008. Changing `SYS_CLK` preserves the AY clock and the timing of the host inputs.

The runner uses Bash and GHDL. Timed input vectors also require `gzip` and either `sha256sum` or `shasum`. Each simulation has a time limit, a delta-cycle limit and a completion check. The runner prints the log directory. Exit 0 means all selected checks completed with no new failures, 1 indicates a failed check and 2 indicates invalid arguments.

Register names use GI's octal notation (R10 is address `$08`). To run a single whole-chip test, choose its case number from [Whole-chip coverage](#whole-chip-coverage) and pass it as the first argument to `tests/run.sh`.

| Command from `VHDL` | Coverage |
| --- | --- |
| `bash tests/run.sh unit` | The 22 components below the top level. |
| `bash tests/run.sh integration` | Three output levels, the resolved DA bus and bus timing. |
| `bash tests/run.sh use-cases` | Integration, the numbered cases and Channel A tone writes with readback. |
| `bash tests/run.sh tone-period-write-readback` | A coarse timing control, six four-offset sweeps and six repeats, with Channel C as a timing reference. |
| `bash tests/run.sh 15` | **Case 15** checks every bit of the complete noise sequence and 495 bits of the next repeat. |
| `bash tests/run.sh 19` | **Case 19** checks both full zero-period envelope runs and the return to period one. |
| `bash tests/run.sh 48` | **Case 48** compares R16/R17 reads immediately after a WRITE with reads after selecting the address again. |
| `bash tests/run.sh clock 25000000` | Strict READ timing and two four-phase write comparisons at 25 MHz. |

Append a frequency to any of these commands to reproduce a result. The noise-repeat and zero-period envelope tests simulate about 36 and 41 seconds of chip operation. Both can take substantial wall time.

## Whole-chip coverage

| Case numbers | Behavior |
| --- | --- |
| 3, 4, 9–15 | R0 readback, the complete 100-pulse tone burst and parked silence, fixed levels, register selection, all envelope shapes, noise startup and repeat. |
| 16–32 | Zero periods, reset and channel phase, live one- and two-byte period writes, envelope recovery and readback during playback. Case 20 is simulation-only. |
| 33–48 | Address retention, reset and reselection, held writes, partial or absent registers, bus release and same-value R15 restart. |
| 49–51 | R6 readback and noise startup, reset near a tone rise or envelope wrap, and muting A with R10 while B continues. |
| 52–57 | Tone writes crossing a counter match, subsequent A and C intervals, and R13 writes near the first envelope step after wrap. |

Cases 27 and 31 compare against 51 timing trials. An unavailable Channel C interval is marked `UNMEASURED`. Case 49 checks 2,108 Channel A rises in seven windows. The full envelope case checks 34 steps after a live write of zero, 33 after a fresh start at zero and 242 wraps after restoring one. [Tone-write expectations](support/TONE_WRITE_MEASUREMENTS.vhdl) · [Envelope times](support/ENVELOPE_STEP_TIMES.vhdl) · [Vector index](vectors/README.md)

## Interpreting the results

To check a VHDL change, run the same tests with the same clock settings before and after the edit. The hardware comparison tests compare the simulated outputs with measurements from an original AY-3-8913. If a trial matched the chip before the edit and now reports a difference, the edit changed that behavior.

- **Known differences from original AY** lists mismatches observed in this run that have already been documented for that trial, `SYS_CLK` frequency and phase (when the first clock edge occurs). The suite reports each such mismatch and can still pass.
- **New failures** lists checks that found an unexpected result or failed to finish. Either makes the suite fail. The runner continues with the remaining independent checks. For a failed simulation, open the `sim-N.log` with the same number as the reported `check-N.log` to see the full GHDL output.

For example, in case 52 the original chip took 512 AY clocks between Channel A rising edges in trials 4 and 21. At the nominal timing with a 150 MHz `SYS_CLK`, the test counts 512 as a match, reports 1,024 as a known difference, and fails on any other interval. If your change brings the interval back to 512 clocks, that trial drops off the list of known differences. [Case 52 measurements](vectors/tone-and-envelope-period-writes-nominal-intervals.txt)

The `tone-period-write-readback` tests check every complete A and C interval, the clock of the fifth C rise and the register bytes read back. Three of the 48 sweep and repeat trials have a documented difference at one or more reference phases. The separate `clock` command gives strict original-chip match counts for its tone and envelope write comparisons.

## Choosing SYS_CLK

With the period registers held constant, the replica kept the expected tone, noise and envelope timing in **all 88 steady-playback simulations**. At each `SYS_CLK` frequency, the tests ran the AY `CLOCK` at 1 and 2.5 MHz, each at 40% and 60% duty cycle. Each combination ran once with a tone on Channel A and once with noise. Both runs checked the repeating envelope on Channel C.

The table shows how many playback simulations passed at each FPGA clock frequency and how long a host may have to wait for valid data after asserting READ.

| SYS_CLK (MHz) | Steady-playback simulations passed | Worst RTL READ access (ns, calculated) |
| ---: | ---: | ---: |
| 12 | 8/8 | 500 |
| 18 | 8/8 | 333.3 |
| 20 | 8/8 | 350 |
| 25 | 8/8 | 280 |
| 50 | 8/8 | 160 |
| 75 | 8/8 | 120 |
| 95 | 8/8 | 105.3 |
| 100 | 8/8 | 110 |
| 125 | 8/8 | 96 |
| 150 | 8/8 | 86.7 |
| 200 | 8/8 | 80 |

**Timing edge case when a write coincides with a counter match.** Four trials changed the same Channel A tone period from 32 to 96 at slightly different times. Each ran at four FPGA clock phases. At 75 MHz, 12 of those 16 combinations matched the original chip exactly. At 150 and 200 MHz, eight did. Trial 2 accounts for the four extra matches at 75 MHz. Across the write, the original chip and the 75 MHz replica took 512 AY clocks between rising edges. At 150 and 200 MHz the replica took 1,024. The next three cycles took 1,536 AY clocks on both the chip and the replica at all three frequencies. The replica samples the write and rounds its modeled comparator delays to whole FPGA clocks, so changing `SYS_CLK` can shift whether the next tone edge occurs as scheduled or is postponed. [Tone-write measurements](vectors/tone-period-write-readback/early-offset-sweep-expected-intervals-and-reads.txt) · [Tone comparator](../TONE_MATCH_PARALLEL.vhdl)

<details>
<summary>Exact matches to the chip for writes near a tone or envelope counter match</summary>

The tone column counts four R0 write timings at four phases. A match requires all measured A and C intervals, the target clock and all four register readbacks. The envelope column counts twenty R13 write trials at the same four phases and checks the wrap and step intervals. The first rising `SYS_CLK` edge is at 1/8, 3/8, 5/8 or 7/8 of a clock period. [Envelope-write measurements](vectors/envelope-period-writes/write-boundary-minimum-input-delay-expected-intervals.txt)

| SYS_CLK (MHz) | Tone-write timing matches (of 16) | Envelope-write timing matches (of 80) |
| ---: | ---: | ---: |
| 12 | 9 | 70 |
| 18 | 9 | 68 |
| 20 | 10 | 69 |
| 25 | 10 | 73 |
| 50 | 11 | 75 |
| 75 | 12 | 76 |
| 95 | 8 | 76 |
| 100 | 10 | 76 |
| 150 | 8 | 80 |
| 200 | 8 | 80 |

At 150 MHz all 80 envelope comparisons matched. An additional run with the first edge at half a clock period matched 19 of 20. The envelope comparator waits two FPGA clocks. [Envelope comparator](../ENVELOPE_GENERATOR.vhdl)

</details>

### Host READ timing and clock selection

Use the [integration guide](../README.md#choosing-the-clocks) to pick a candidate. If the host reads registers, find the earliest time it samples DA after asserting READ. Subtract the host's setup time, the outgoing and return path delays, and clock uncertainty. The remaining time is the budget for the RTL. For a pin-compatible replacement, also check GI's access and release deadlines at the pins. [AY pin timing](../../die-analysis/AY-3-8913-functional-reference.md#ay-3-8913-pin-timing)

For example, suppose a host samples DA 250 ns after asserting READ and needs 40 ns in total for setup, path delays and clock uncertainty. That leaves **210 ns** for the RTL. The 50 MHz design takes at most **160 ns**, leaving 50 ns spare. At 25 MHz it takes **280 ns** and misses this host's deadline by 70 ns. For a write-only player, exercise its shortest address and WRITE sequence at the target AY clock and check the resulting channel levels.

**Bus timing.** GI allows 350 ns from READ to valid data. With the chip already selected and the address matched, a READ arriving just after a fabric edge takes up to `(N + 3) / f` seconds in the RTL. Here `f` is the actual fabric frequency in hertz with a matching generic, and `N = floor(f / 20_000_000) + 3` is the number of stable command samples. Two edges sample the pins and one more arms the data output. The integration bench starts READ 1 fs on either side of a fabric edge as well as at three interior phases. [GI bus timing, PDF p. 8](https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf#page=8) · [Command qualification](../BUS_CONTROL_DECODER.vhdl) · [READ enable](../READ_ENABLE_DELAY.vhdl)

The first integer frequency meeting 350 ns in ideal RTL is **17,142,858 Hz**. Simulation failed at 17.140 MHz and passed at 17.143 MHz. At exactly 20 MHz the qualifier adds a sample and consumes the full 350 ns. At 25 MHz the worst READ took 280 ns. The remaining 70 ns must cover the physical implementation, including clock tolerance, FPGA and board delays. Check those delays and timing closure on the target.

To evaluate another frequency, run `bash tests/run.sh clock 25000000` from `VHDL`, substituting your frequency in hertz. It runs the integration bench and both four-phase period-write comparisons. Read the integration result and the two match counts separately. A missed READ deadline matters to a host that needs that timing. A reported R0 or R13 mismatch identifies a live tone or envelope WRITE to compare with your software's timing. The command returns a nonzero status for either result, including known differences at the default clock.
