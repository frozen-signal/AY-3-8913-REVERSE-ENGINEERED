# AY-3-8913 VHDL core

`AY8913` is a synthesizable VHDL-2008 recreation of the chip's digital circuitry. It accepts the AY bus and clock signals and produces three channel levels. The figure numbers in the RTL headers refer to the circuit reference. [Top-level entity](AY8913.vhdl) · [Signal path, Figure 2](../die-analysis/AY-3-8913-reference.pdf#page=8)

## Choosing the clocks

Drive `CLOCK` at the original system's AY clock rate. It sets tone pitch, noise timing and envelope speed. Drive `SYS_CLK` with the FPGA fabric clock and set `SYS_CLK_HZ` to that frequency in hertz.

| What are you building? | How to choose `SYS_CLK` |
| --- | --- |
| A replacement AY that runs existing software | Start with the 150 MHz default. If your design already runs at 100 MHz, keep it if it meets your host's bus timing. Both rates have broad original-chip capture coverage. Verify timing after place and route. |
| A music player where you control register access | Try your existing fabric clock. At 25 MHz, steady tone, noise and envelope playback passed. Check the shortest address and WRITE cycles your player sends. If it reads registers, check when it samples DA. |
| Software that times a period change to a particular AY clock edge | Replay that WRITE at the proposed fabric clock and compare the affected tone or envelope interval with the original-chip capture. Even at 150 MHz, the model can produce a different interval. |

From `VHDL`, run `bash tests/run.sh all 50000000` to exercise the full unit and use-case suite at 50 MHz. Substitute your fabric frequency in hertz. The summary lists observed known AY differences and new failures separately. The [clock test guide](tests/README.md#choosing-sys_clk) also shows how to check your host's READ deadline.

## Connecting the core

<a id="reset-synchronizer"></a>

- **Reset.** Pull `RESET_N` low to reset the core and release the data bus immediately. A single internal synchronizer releases reset on the second rising edge of `SYS_CLK`.
- **Address.** For this die, set `A8` high and `A9_N` low. During an address latch, the upper four bits of DA must be zero. A valid latched address survives deselection. Latch a new address after reset.
- **Data bus.** Connect the bidirectional package pins to the three DA ports in the board wrapper. The core drives the pins only while `DA_OE` is high.

```vhdl
DA_IN <= DA;
DA <= DA_OUT when (DA_OE = '1') else (others => 'Z');
```

## Digital output contract

`LEVEL_A`, `LEVEL_B` and `LEVEL_C` are continuously available four-bit AY volume codes (0–15). A register write can change a level between generator steps. An audio renderer can sample all three together and apply the AY level-to-amplitude curve when converting to PCM.

## Chip behavior and tests

Register names follow General Instrument's **octal** numbering. For example, the envelope-shape register R15 uses bus address `$0D` (decimal 13). [Bus commands (p. 3)][gi-bus] · [Register fields (p. 5)][gi-registers] · [AY-3-8913 pin timing (p. 8)][gi-timing]

For behavior established on the original chip, including R16/R17 readback and live period writes near a counter match, see the [functional reference](../die-analysis/AY-3-8913-functional-reference.md). The [test guide](tests/README.md) identifies the measured trials where the recreation still differs.

<a id="three-channel-integration-test"></a>

From this directory, run the component tests or exercise the complete chip through its bus and all three outputs.

```bash
bash tests/run.sh unit
bash tests/run.sh integration
```

[gi-bus]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf#page=3
[gi-registers]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf#page=5
[gi-timing]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf#page=8
