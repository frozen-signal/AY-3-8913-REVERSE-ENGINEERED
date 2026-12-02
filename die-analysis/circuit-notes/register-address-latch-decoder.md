# AY-3-8913 Register Address Latch/Decoder

This circuit stores DA3–DA0 as the register number and saves whether
the upper address matched the chip. Its decoder combines that saved
address with the bus-control and precharge signals. The outputs go to
the five register families and the byte drivers for the period registers.

The **Register Address Latch/Decoder** group under **ANALYSIS DONE**
marks the latch bank, saved address-match circuit, address-bit
drivers, select matrix and output buffers. The latches are at the east
edge of the bank right of C05 and D17 END. The matrix is immediately
west, around H 11,180–12,143 and V 5,560–6,588 in Metal-photo pixels.
The output buffers sit above it. The saved-match latch extends below the
four address latches. [Companion die map][svg] · [Metal photo][metal] · [Removed photo][removed]

```mermaid
flowchart LR
    BC["Bus Control Decoder · N11"] --> P["Address phases · U29, U30, U240"]
    DA["Internal DA3–DA0"] --> HOLD["Four register-number latches"]
    MATCH["Upper-address match · U38"] --> QUAL["Saved address match · N7"]
    P --> HOLD
    P --> QUAL
    QUAL -->|"Decode inhibit U201"| DEC["Register-select matrix"]
    HOLD --> BITS["True and inverted address bits"]
    BITS --> DEC
    P --> PC["DET.I period-line precharge"]
    PC -->|"Period-select inhibit U226"| DEC
    DEC --> BANKS["Tone, noise, mixer, amplitude and envelope"]
    DEC --> BYTES["DET.I byte access"]
```

## Capturing and holding the register number

While the bus requests LATCH ADDRESS, N11 pulls U29 and U30 low
through Q85 and Q84. Q1989 and load Q1987 then raise U240. The
U240 switches pass the four DA bits to the latch inputs. Each bit
goes through two loaded inverters so the feedback value has the same
polarity as the input. At command exit, U240 falls and U29 rises.
The U29 switches feed the restored values back to their inputs.
[Bus Control address-latch output buffers][bus] · [DET.A pad and bit map][da] · [Accepted pins](../netlist/catalogues/devices.json)

| Bit | Received net → latch input | Capture on U240 | First inverter and output | Second inverter and output | Feedback on U29 |
| --- | --- | --- | --- | --- | --- |
| DA3 | U247 → U241 | Q1844 | Q1832/Q1831 → U229 | Q1834/Q1833 → U230 | Q1840 |
| DA2 | U248 → U242 | Q1887 | Q1856/Q1855 → U231 | Q1871/Q1866 → U232 | Q1876 |
| DA1 | U239 → U238 | Q1926 | Q1900/Q1899 → U233 | Q1916/Q1910 → U234 | Q1923 |
| DA0 | U84 → U237 | Q1964 | Q1941/Q1939 → U235 | Q1959/Q1949 → U236 | Q1963 |

## Saving the upper-address match

Q2001 with load Q1992 inverts the upper-address match U38 onto
U243. Q1990 samples U243 onto U244 when U240 is high. Q2027/Q2026
invert U244 onto U245, and Q1982/Q2028 invert U245 onto N7. Q1985
returns N7 to U244 when U29 is high. A high N7 represents a saved
mismatch. Q1986 on R4 and Q2030 on U31 provide separate pull-down paths
on U245. Q2026 pulls that node up. Whether a pull-down changes the
stored bit depends on how far U245 falls. N7 goes back to the Decoder
to qualify package reads and writes. [Upper-address check][upper] · [Accepted pins](../netlist/catalogues/devices.json)

U201 is the common register-decode inhibit. During capture, U30
is low, so Q2020 opens and Q2021 raises U201. After capture, U30
goes high and Q2020 connects U201 to U246. Q1981 sinks U246 while
U245 is high. Q1980 gives reset its own ground path. The old
ideal-switch calculation used these relations

```text
N7   = U244 or R4 or U31
U201 = not (U30 and (R4 or not N7))
```

The first equation assumes that Q2030 can pull U245 low enough to flip
the latch whenever U31 rises. The second uses the same digital
approximation for the two receivers of U245, Q1981 and Q1982. A partly
discharged U245 has to be considered at each receiver.

U30 also controls Q1820 in the DET.I precharge driver. The resulting
U226 pulse inhibits the five period-select rows while DET.I charges
the data lines. [Period-line precharge][precharge]

## What survives ordinary Chip Select reselection

During an inactive /CS pulse of about 4.47 µs, the address qualification survives. On reselection, a valid address still selects its register and a rejected address still suppresses access. The Q2030 branch has a different electrical effect from reset.

![Metal and Removed views of the Q1985 feedback switch above, and of the Q2030 branch beside Q2027 below.](figures/q1985-feedback-photos.png)

| Path | What can be followed in Metal and Removed, in Metal-photo pixels |
| --- | --- |
| Capture and feedback | At Q1985 the Metal gate lead comes from the U29 runner at about (12669, 6386), on `review10-path13631`. In Removed, the left stripe at (12648, 6389) continues toward Q1982 on N7. The right stripe at (12691, 6388) reaches the input shared with Q1990. Its contact near (12699, 6700) returns by Metal to Q2027's gate. The N7 and U244 routes are `review10-path13641` and `review10-path13645`. |
| Chip Select | From the runner contact near (12034, 6752), the Metal lead runs east, turns north and reaches the gate of Q2030 at (12418, 6723), on `review10-path13652`. Removed shows consecutive gates Q2030 and Q2027 on the same pair of stripes. The upper stripe joins Q2026 and U245. The lower stripe is their common GND return. |
| Reset and the return inverter | U245 continues north to the left terminal of Q1986 and to the gates of Q1981 and Q1982 on `review10-path13646` and `review10-path13647`. Q1986 has a separate R4 gate at (12555, 6407). Q1982 pulls N7 down and Q2028 loads N7 from VCC. Q1985 closes that loop during hold. |

The Metal and Removed views have a small local offset. Use the gate windows,
contact islands and bends to match them. The current pin catalogue and the
original approved routes give the same three terminals at Q1985 and Q2030.
The companion and Figure 25 show those connections. [Figure 25](../AY-3-8913-reference.pdf#page=33)
[Companion](../AY-3-8913-companion.svg) · [Metal photo][metal]
[Removed photo][removed] · Accepted U31 source and runner
[Sean Riddle's die photographs](https://seanriddledecap.blogspot.com/2023/12/gi-ay-3-8913-sound-generator-ay-3-8913.html)

**Tracing the pulse.** During address capture Q1990 passes the live mismatch
onto U244. For a valid address, U244 and N7 are low and U245 is high. For
`$10`, U244 and N7 are high and U245 is low. At command exit Q1990 turns off,
isolating the latch from later changes on DA. Q1985 turns on. The four
register-number latches also enter feedback. While /CS is high,
BDIR and BC1 stay low, N11 stays low, and there is no new address command.
Q61 releases U31 and Q62 raises it. Q63.A/B load U31 toward GND and Q64
reduces Q62's gate drive as U31 rises. Q2030 therefore sees the voltage on
this loaded internal line. Its gate has a different driver from Q1986's
buffered R4 reset. [Chip Select driver](test-pins-circuits.md#u31-with-both-drivers-in-the-model)
[Reset buffer](reset-and-clock-divider.md) · [Address phases](bus-control.md#address-latch-output-buffers)

Starting with a valid match, Q2030 must overcome load Q2026 far enough to
weaken Q1982. Only then can Q2028 raise N7 far enough through Q1985 to turn on
Q2027 and keep U245 down after /CS returns. If this sequence stops short,
Q2026 restores U245 and Q1982 keeps N7 low. Starting with a rejected address,
Q2027 already holds U245 low. These two starting conditions explain why a
rejected address also survives the pulse.

**The first access.** During the inactive pulse the command rows already
suppress N5 and U32. U31 also goes directly to the Q81 WRITE inhibit and
the P2 inhibits on the eight DA pad drivers. GI specifies that pin 24 must
be low for a read or write to a valid address. An inactive /CS pulse preserves the valid match for either command after reselection.
[GI pin 24 and bus commands](https://amigan.yatho.com/AY-3-8910.pdf#page=2)

After reselection, a valid U245 high
enables Q1981 to pull U201 low through U246 and Q2020. With precharge
released, the saved low bits select R0 on U189 → U75 or R2 on U202 → U76.
U181 selects the low byte in either case. On READ, low N7 releases Q08
and the request on N5 can propagate through CAP01 to lower U1087. With U31
also low the DA driver presents the selected data. On WRITE, Q11 and Q81
release U32, the command drives U37 low and the low-byte write path U195
opens for the selected row. After `$10`, high N7 inhibits both commands
and low U245 leaves the ordinary selects inhibited. [Command rows](bus-control.md#three-command-rows)
[Pad drive](bus-control.md#read-enable-delay) · [Byte controls][byte]

### Checking the switching assumption

The feedback model checks the accepted
terminals and balances the pull-up and pull-down currents at U245 and N7.
It starts the loop in each captured state, applies the deselected U31 level
from the existing driver model, then returns
U31 to its selected level. The source-follower limit of Q1985 bounds a rising
U244. The width-to-length estimates from the Removed windows are about 0.49
and 0.50 for loads Q2026 and Q2028, 2.7 for Q2027, 1.9 each for Q1982 and
Q2030, and 2.0 for Q1986. Q2030 and Q1986 have similar visible channels.

At 5 V, with assumed enhancement and depletion thresholds of +1.0 and −2.5 V,
the four Q39/Q62 mode combinations gave deselected U31 levels from 1.123 to
1.835 V. From a valid address, U245 stayed at 3.841–4.981 V and N7 at
0.213–0.301 V in those examples. From a rejected address, N7 stayed high.
All 36 combinations of the three enhancement thresholds, three depletion
thresholds and four driver modes recovered the original state after /CS.
An assumed 3.3 V internal R4 pulse through Q1986 left a stored mismatch.
These are settled model voltages. The storage capacitances, effective
thresholds, gate voltages and time spent at each level were not measured.

A countercheck with the same local circuit shows what the earlier prediction
requires. An assumed 2.00 V on Q2030's gate preserved a valid address after
release. At 2.15 V it flipped. Doubling Q2030's assumed drive at 1.835 V
also flipped it. These examples locate the uncertainty in the relative drive
of Q2030, Q2026 and the feedback pair. They give no measured trip voltage or
delay for the original chip.

The feedback loop can hold a valid state or restore it after a transient. Ordinary access at the pins establishes the saved match after reselection. It leaves the internal voltage during deselection unresolved.

## Address bits and the select matrix

The latch supplies both polarities of each bit. For example, Q1846
sinks U175 on U229, the inverted DA3 value, while Q1864 sinks
U176 on U230, the true DA3 value. Each output has its own load
and an R4 pull-down. Reset therefore takes both polarities low.
[Accepted pins](../netlist/catalogues/devices.json)

| Saved bit | True output and device pair to GND | Inverted output and device pair to GND |
| --- | --- | --- |
| A3 | U175, Q1846 on U229 and Q1847 on R4 | U176, Q1864 on U230 and Q1863 on R4 |
| A2 | U177, Q1874 on U231 and Q1875 on R4 | U221, Q1893 on U232 and Q1892 on R4 |
| A1 | U222, Q1902 on U233 and Q1903 on R4 | U223, Q1918 on U234 and Q1919 on R4 |
| A0 | U224, Q1933 on U235 and Q1934 on R4 | U225, Q1942 on U236 and Q1943 on R4 |

A select rises when all its mismatch gates are low. For example,
Q1858 on U176 pulls U205 low if A3 is zero. The other U205 pull-downs
test A2, A1, A0 and U201, leaving U205 high only for an enabled $08
access with reset released. Every select in the table has a U201
pull-down. The five period rows marked in the last column have a
second inhibit on U226. [Accepted pins](../netlist/catalogues/devices.json)

| Active-high select | Address with reset released | Destination | Other pull-down gates | U226 inhibit |
| --- | --- | --- | --- | --- |
| U189 | $00/$01 | Tone A period row via U75 | U175, U177, U222 | Yes |
| U202 | $02/$03 | Tone B period row via U76 | U175, U177, U223 | Yes |
| U203 | $04/$05 | Tone C period row via U77 | U175, U221, U222 | Yes |
| U188 | $06 | R6 noise period via U162 | U175, U221, U223, U224 | |
| U174 | $07 | R7 mixer enables via U136 | U175, U221, U223, U225 | |
| U205 | $08 | Channel A amplitude via U210 | U176, U177, U222, U224 | |
| U206 | $09 | Channel B amplitude via U211 | U176, U177, U222, U225 | |
| U207 | $0A | Channel C amplitude via U212 | U176, U177, U223, U224 | |
| U178 | $0B | Envelope fine byte and period row | U176, U177, U223, U225 | Yes |
| U179 | $0C | Envelope coarse byte and period row | U176, U221, U222, U224 | Yes |
| U204 | $0D | Envelope shape via U209 | U176, U221, U222, U225 | |
| U181 | $00/$02/$04 | DET.I low-byte select | U175, U224, U188 | |
| U182 | $01/$03/$05 | DET.I high-byte select | U175, U225, U174 | |

U188 and U174 exclude $06 and $07 from the low- and high-byte
tone selects. DET.I combines U181 with U178 and U182 with U179
to share the byte drivers between the tone and envelope rows.
[DET.I byte access][byte]

The buffered period enables keep the high-true sense of the matrix.
U75, U76 and U77 follow U189, U202 and U203. U74 is high when
either U178 or U179 is high. Q1812/Q1813 sink U213 on those two
selects. Q1761/Q1750 invert it onto U227. Q1752 and Q1757 drive
the two sides of U74. The noise, mixer, amplitude and envelope shape stores use
active-low select inputs. Their buffer outputs are U162, U136,
U210–U212 and U209. The R15 Metal and Removed continuation links
U209 to U214 at the DET.G control. [DET.E row enables][rows] · [DET.G R15 select trace][shape]

## What drives the bus at R16 and R17?

On the tested 8913, a read after addressing R16 returned `$0E`. The
same sequence at R17 returned `$0F`. No sound register is selected at
either address. The original readback model left all eight bits unspecified
when no register was selected. On the die, the register select controls
who can put data on the **internal** bus.
A valid chip address and a READ command can still turn on the **package**
drivers.
[Read-enable circuit](bus-control.md#read-enable-delay)

**Follow bit 0.** With Chip Select low and reset released, sending the
address enables the eight input receivers. In DA08, Q3057 can pull U84
high and Q3058 can pull it low. Q1964 also passes U84 into the address
latch at U237. When the address command ends, U240 falls and Q1964
opens. Q1963 closes the feedback loop on the latch side. The saved bit
continues to control the decoder. That loop has no conducting return to
U84 through Q1964 during the subsequent read. The other three address
passes Q1926, Q1887 and Q1844 open in the same way.
[Address capture and feedback](#capturing-and-holding-the-register-number)

| Phase with Chip Select held low | What happens to DA0 |
| --- | --- |
| Send the address | DA08 drives the address bit onto U84. It is low for R16 and high for R17. The pad output is off. |
| Set an external starting level in idle | R5 turns on Q3052 and Q3061, grounding the gates of Q3058 and Q3057. The host can change pin 11 while the input receiver has released U84. U1087 keeps the pad output off. |
| Read after the host releases the pins | U1087 falls after the read-enable delay. The pad predriver senses U84 at transistor gates, including Q3063. For a low internal bit the output pulls pin 11 down through Q3031. For a high bit it pulls the pin up through Q3030. |

The Metal and Removed views locate these paths. The two U84 receiver
terminals share `review15-path16646` near (2920, 8562) and (2982, 8561).
At Q1964, `review10-path13636` reaches the gate near (12881, 6266) and
`review11-path13656` reaches U84 near (12887, 6288). The U84 approach
to the Q3063 gate is `review25f03-path11766` near (2320, 8720).
Coordinates are in the Metal photo. Match the contact islands and gate
windows locally in Removed. [DA cell and pad map](DET-A-address-check.md#pads-and-internal-data-lines)

![Metal and Removed views of the DA0 receiver, address switch, pad predriver and two upper-bit clamps. Letters locate the recorded pins in Metal.](figures/absent-readback-photos.png)

**Check the rest of the byte.** In DA0–DA7 order the internal lines are
U84, U239, U248, U247, U114, U166, U217 and U218. The receiver puts the
whole address byte on them. At either absent address, all 13 outputs of
the select matrix are low. Both period-byte read inhibits are high,
the noise, mixer, amplitude and shape registers have their read drivers
off, and low U31 disables alternate readback. The four upper-bit clamps
are also off. In the accepted R7 extraction, Q2931 and Q2942 pull U88
to ground and U91 crosses it at Q3592. The mixer write switch and both
read drivers are off at these addresses. [Upper DA clamps](bus-control.md#upper-da-clamps)
[Mixer controls in the die photographs](DET-B-mixer-enable.md#photo-checks-on-the-p5-driver)

A physical explanation is that charge on the released internal lines
keeps their last levels long enough for the pad predrivers to sense them.
The switch check reproduces the measured bytes when it lets a released
line keep its last value. The voltages on those lines, their leakage and
the time they stay above or below the switching thresholds were not
measured. A transient that restores the address before the pins drive
would give the same result in these trials.

### Reading an absent port after a write

Suppose the host addresses R16, writes `$A5`, then reads without sending
another address. During WRITE, R5 goes low and all eight input receivers
drive the write byte onto the internal data lines. U240 stays low, so
Q1964 stays open and the saved address still selects R16. The switch
check finds no selected register row or upper-bit clamp at R16 or R17
during either WRITE or READ. When the host drives `$5A` during idle,
the receivers are off. If the internal lines keep the write data until
READ, the pad drivers should return `$A5`. A source that puts the saved
address back on those lines would give `$0E`. The accepted wiring shows
no steady return path through the four address switches.
[Receiver and pad photographs](figures/absent-readback-photos.png)

Both R16 and R17 return the written byte after WRITE followed by a held READ about 2.79 µs later, including `$A5` and `$5A`. A new address latch restores the address byte. This is an observed turnaround interval. The maximum time the internal bus retains data is unknown. [Register access in the replica](../../VHDL/REGISTER_ACCESS.vhdl)

## Datasheet check and digital model

GI shows DA3–DA0 selecting the register and the upper address
qualifying the chip. Its block diagram and period diagrams agree
with the decoded destinations above. The amplitude labels R10–R12
and envelope labels R13–R15 on printed page 5-21 use octal register
numbers. In hexadecimal they are $08–$0D. The last two addresses,
$0E and $0F, leave the mapped storage selects low. These are the
family I/O-port addresses, and the 8913 pinout has no I/O ports.
For the measured fresh-address sequence their package readback was
respectively `$0E` and `$0F`. [Absent-port read path](#what-drives-the-bus-at-r16-and-r17)
[GI pinout, address format and register diagrams, PDF pp. 2–5][gi]

During reset, R4 clears both sides of the address drivers and
Q1980 makes U201 low when U30 is high. With U226 low, all the
individual register and period-row selects are high. U181
and U182 stay low because U188 and U174 are high, while U178
and U179 enable both period bytes. This gives reset access to the
stores while DET.A supplies zero. The accepted U98/U156 join at
Q0352 carries the R6 enable to the five P3 switches. [Bus Control write/reset][reset] · [DET.C R6 controls][r6]

The switch check covered all 128 combinations of the four saved
bits, R4, U201 and U226, and 32 saved-match and qualification
cases. For a digital equivalent, hold the register number and
address match after LATCH ADDRESS, then qualify register access
from that saved state. The relative delays of the capture and
feedback switches, precharge release, and decoded enables
remain open. [GI address setup and hold, PDF pp. 8–9][gi]

[svg]: ../AY-3-8913-companion.svg
[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg
[da]: DET-A-address-check.md#pads-and-internal-data-lines
[bus]: bus-control.md#address-latch-output-buffers
[upper]: a8-a9-address-check.md#saving-the-result
[precharge]: DET-I-period-register-interface.md#when-the-period-lines-precharge
[byte]: DET-I-period-register-interface.md#how-the-two-byte-controls-are-made
[rows]: DET-E-tone-and-envelope-periods.md#fine-and-coarse-byte-selection
[shape]: DET-G-amplitude-and-envelope-registers.md#register-selection-and-shared-controls
[reset]: bus-control.md#writereset
[r6]: DET-C-noise-period.md#r6-readwrite-controls
[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
