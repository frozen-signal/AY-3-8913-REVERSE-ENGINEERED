# DET.A data and address interface

DET.A is the interface between the eight external DA lines and the eight
internal data lines. Each cell can receive a pad level and drive a value back
onto that pad. The address-latch wiring assigns four cells to the register
number and four to the high-address check. All eight DA lines carry data
during normal reads and writes.

## Pads and internal data lines

The signal names below describe behavior in DET.A. The port and net
labels identify the corresponding records. The control effects are established for DA01 and DA07.
The comparison below records the limits for other cells.

| Signal in the analysis | Port and net | Behavior in this block |
| --- | --- | --- |
| `PAD` | PAD, net varies by cell | External bidirectional DA line |
| `DATA` | N4, net varies by cell | Internal bidirectional data line for that bit |
| `PAD_DRIVE_DISABLE_1` | P1 / U1087 | High turns both pad output devices off |
| `PAD_DRIVE_DISABLE_2` | P2 / U31 | High turns both pad output devices off |
| `RX_FORCE_LOW` | R4, also U03 | High forces the recovered receive level low |
| `RX_DRIVE_DISABLE` | R5, also U04 | High releases the receiver's drive onto `DATA` |
| `UPPER_ADDR_MATCH` | U38, on DA02–DA05 | Shared node pulled low by any high-address mismatch |

The PAD access and physical pad endpoint use the same accepted net in each
row. The DA bit order is inferred from the period-register and counter wiring
below. Package pin numbers follow GI's 8913 pinout. [DET registry](../netlist/catalogues/circuits.json) · [Pad connections](../netlist/catalogues/nets.json) · [GI pinout, p. 5-18][gi-datasheet]

| Signal | Package pin | Cell | Pad face | `PAD` net | Local `DATA` net | Address-latch use |
| --- | --- | --- | --- | --- | --- | --- |
| DA0 | 11 | DA08 | PAD_022 | U369 | U84 | Q1964 to U237 |
| DA1 | 10 | DA07 | PAD_023 | U363 | U239 | Q1926 to U238 |
| DA2 | 9 | DA06 | PAD_001 | U348 | U248 | Q1887 to U242 |
| DA3 | 8 | DA01 REF | PAD_002 | U345 | U247 | Q1844 to U241 |
| DA4 | 7 | DA02 | PAD_003 | U281 | U114 | Upper-address check |
| DA5 | 6 | DA03 | PAD_004 | U296 | U166 | Upper-address check |
| DA6 | 5 | DA04 | PAD_005 | U309 | U217 | Upper-address check |
| DA7 | 4 | DA05 | PAD_006 | U319 | U218 | Upper-address check |

When BDIR goes low after the address, R5 shuts off the input receiver.
On a read from either absent I/O port, U1087 then falls and the pad
driver can present internal DATA. The DA0 trace follows U84 to pin 11.
[R16 and R17 read path](register-address-latch-decoder.md#what-drives-the-bus-at-r16-and-r17)

### Evidence for bit order

The `DATA` net at each I cell's P7 connects that bus bit to the period
register. I02 shows how the register presents the bit to its counter
stage. When U800 enables Q1582 and Q1596, they pass complementary values
from U217 and U801 to U799 and U798. I02.P4 and P1 carry those two values
to E04-02.P10 and P9. Both links are recorded for all 16 I and E04 cell
pairs. The eight `DATA` nets repeat in the same order at I01–I08 and
I09–I16.

The E reference cell generates P1/P3 and receives P2/P4 on the gates of
Q0704 and Q0691. These gates control the local feedback path through
Q0739. In E04, every neighbor has the right cell's P1/P3 connected to the
left cell's P2/P4. For example, E04-16 feeds E04-15 on U479 and U480. The
right end is the low end of the count chain. That makes I16 and I08 the
low bits in their bytes, both on U84. Moving one cell left at a time
gives U239, U248, U247, U114, U166, U217, U218 in increasing bit order.

The register decoder cross-checks the two bytes. In latch order
U241/U242/U238/U237, U178 matches `1011` and U179 matches `1100` when
the shared decode clamps permit it. U178 goes through Q1841 and Q1952
toward U195 at I16.P5.B. U179 goes through Q1835 and Q1927 to U800 at
I02.P5. These reach the low and high halves of the 16-bit period row,
consistent with GI's envelope-period registers R13 and R14 ($0B and $0C).
The observed connectivity establishes the pad association in the
table. The counter significance and register identities are circuit
inferences from those connections. [DET registry](../netlist/catalogues/circuits.json) · [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json) · [GI register diagram and envelope period, pp. 5-20 and 5-21][gi-datasheet]

## How the DA01 reference cell works

The following logic uses the accepted `gate`, `T0`, and `T1` connections.
Treat VCC-connected devices whose gates are tied to the driven node as
pull-up loads and the other logic devices as switches. This gives a
steady-state Boolean model.
Thresholds, drive strengths, and switching delays still need their own evidence.
[DA01 stage records](../netlist/catalogues/circuits.json)

```mermaid
flowchart LR
    PAD["PAD_002 · U345"] --> RX["D01–D05 · receive and restore"]
    RX --> INNER["P19/P20 · drive internal data"]
    INNER --> DATA["DA01.DATA · U247"]
    DATA --> PRE["P01–P18 · read predriver"]
    PRE --> OUT["QH/QL · drive pad"]
    OUT --> PAD
    FORCE_LOW["RX_FORCE_LOW"] --> RX
    RX_DISABLE["RX_DRIVE_DISABLE"] --> INNER
    INHIBIT["PAD_DRIVE_DISABLE_1 and PAD_DRIVE_DISABLE_2"] --> PRE
```

**Receiving address or write data.** D01 pulls `PAD_SENSE_N` (U337) low
when the pad is high, and D02 loads it from VCC. D03 and D05 invert it again
onto `RX_LEVEL` (U338). D04 forces `RX_LEVEL` low when `RX_FORCE_LOW` is high.
P25/P26 and P22/P23 turn `RX_LEVEL` into complementary enables on U339 and U340
for the `DATA` pull-down P19 and pull-up P20. A high `RX_DRIVE_DISABLE`
pulls both enables low through P24 and P21, releasing `DATA` for circuitry
elsewhere on the die to drive.

| `RX_DRIVE_DISABLE` | `RX_FORCE_LOW` | Drive from the receiver onto `DATA` |
| --- | --- | --- |
| Low | Low | Pad level |
| Low | High | Low |
| High | Either | Neither receiver output switch conducts |

**Driving read data.** QH connects the pad toward VCC and QL toward GND.
With both pad-drive disable ports low, `DATA` selects which one conducts.
P18/P12 form its complement on U343. Each predriver branch uses a VCC load
and three pull-downs. U341 controls P01 to charge `PAD_LOW_GATE` (U336) on QL.
U344 controls P03 to charge `PAD_HIGH_GATE` (U342) on QH. The gate nodes
also have direct discharge paths under the same conditions as their
predriver nodes. With a stable `DATA` value, the Boolean model enables
at most one output switch.

| Pad-drive disable ports | `DATA` | QH and QL | Pad drive |
| --- | --- | --- | --- |
| Both low | Low | QH off, QL on | Low |
| Both low | High | QH on, QL off | High |
| Either high | Either | Both off | High impedance from the driver |

C01 is wired between the pad and GND with its gate at GND. Its device
role and the electrical model of the recorded R_IN strip remain open.
The tables describe the cell given its internal control levels. The
bus-control trace below shows how the chip generates them and which
internal switching times still need evidence.
 [GI bus functions, p. 5-19][gi-datasheet]

## What the three transistors do

DA02–DA05 tap their `PAD_SENSE_N` node before the receive-side controls
affect `DATA`. The first two extra devices invert that signal to restore
the pad polarity. The third uses that level to pull `UPPER_ADDR_MATCH`
low when the input is high. Q76 loads the shared node from VCC.

| Cell | `PAD_SENSE_N` net | Inverter pull-down | Inverter load | Restored level | U38 pull-down |
| --- | --- | --- | --- | --- | --- |
| DA02 | U276 | Q2903 | Q2914 | U280 | Q3593 |
| DA03 | U302 | Q0190 | Q0208 | U294 | Q0225 |
| DA04 | U303 | Q0189 | Q0215 | U305 | Q0226 |
| DA05 | U320 | Q104 | Q116 | U322 | Q119 |

### DA04 pad junction

The two route strokes already met in the input SVG. The end of
`review14-path5653` (U309) meets `review14-path5652` (U308) near
(6981.49, 1629.12) in original Metal-photo pixels. The centerlines are
0.21 pixels apart at the junction and the two 2-pixel strokes meet.
U309 continues to PAD_005 and Q0154.T0. The span formerly labeled U308
continues to Q0186's receiver gate and Q0156's low-side output.

The Removed photo shows a continuous exposed strip around the gate end
where the paths meet. It matches the mirrored bend in DA03, where the
corresponding spans on `review17-path16690` and `review14-path5622` are
both accepted as U296. This supports a common PAD connection in DA04.
The accepted junction now joins the spans on U309. U308 remains a lookup
alias. The three pin bindings formerly on U308 retain their reviewed
locations. [Companion die map](../AY-3-8913-companion.svg)

Two further branches pull `UPPER_ADDR_MATCH` low when PAD_012 (U41) is low
or PAD_013 (U40) is high. Q70/Q71 drive Q74 for the former. Q122/Q69 and
Q73/Q72 drive Q75 for the latter. This fits the A8 and A9 input polarities in
the datasheet. Evaluating all 64 combinations of the six local inputs gives
one high state. In order U281, U296, U309, U319, U41, U40, it is
`0, 0, 0, 0, 1, 0`. With the DA04 pad junction accepted, this corresponds to
the standard upper-address code with DA7–DA4 all zero, A8 high, and A9 low.
The datasheet describes factory mask programming
of the four high DA bits. [GI pin functions and address mask, pp. 5-18 and 5-19][gi-datasheet]

## Where the result goes

Q2001 inverts `UPPER_ADDR_MATCH` onto U243. `ADDR_LATCH_ENABLE` (U240)
opens Q1990 for the select latch and the four pass devices listed in the
pad table for the register-number latches. When Q1990 passes U243 to U244
with the other latch controls inactive, Q2027 and Q1982 carry that value
to `LATCHED_ADDR_MATCH_N` (N7). Q1985 feeds it back to U244 while the
latch holds. A high `LATCHED_ADDR_MATCH_N` inhibits read and write
through Q08 and Q11. The GI datasheet also specifies a separate external
chip-select input on the 8913 for read and write. [Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json) · [GI chip-select description, p. 5-19][gi-datasheet]

## Shared bus controls and timing

PAD_008 reaches N12 along the Q14/Q27 gate route. The saved U20 route
`review03-path52` ends inside PAD_009 at (15455.86, 3924.22). Decode
polarity identifies N12 as BC1 and U20 as BDIR. Q14/Q28 and Q27/Q29
give the low-true BC1 terms N13 and N8. Q56–Q59 produce the low-true
BDIR terms U16 and U17. Q18/Q19 give the high-true BDIR copy N9, and
Q53/Q55 and Q52/Q54 repeat low-true BDIR on U18. The BC1 terms U07/U08
are high-true, through Q21/Q46, Q42/Q45, and Q40/Q44 plus Q41/Q43.
Q12/Q20 and Q48/Q47 give a further low-true BC1 term on U10. The read,
write, and address-latch networks use those terms as follows.

| Command | BDIR | BC1 | What the extracted controls do |
| --- | --- | --- | --- |
| Inactive | Low | Low | N5 and U32 are low. The pad output remains off. |
| Read | Low | High | N5 rises when `LATCHED_ADDR_MATCH_N` is low. U1087 then falls through the read-enable network. U31 must also be low for the pad driver to conduct. |
| Write | High | Low | U32 rises when `LATCHED_ADDR_MATCH_N` and U31 are both low. `RX_DRIVE_DISABLE` ordinarily falls so the pad can drive `DATA`. |
| Latch address | High | High | With reset released, N11 rises, causing U240 to rise and open the address passes. When the command ends, U240 falls and the feedback paths hold the sampled values. |

Q08–Q10 and load Q77 form N5. Q11 and Q79–Q83 with load Q78 form
U32, including the U31 inhibit on Q81. The five pull-downs Q13 and
Q22–Q25 form N11 with load Q26. Q84/Q85 then pull U30/U29 low, and
Q1989 and Q1987 invert U29 to produce `ADDR_LATCH_ENABLE` on U240.
The latch passes are level-controlled directly by the bus command.

On an address-to-write transition, falling BC1 brings N8 and U10 high
to end the address-latch window. U32 can rise after both U08 and its
buffered copy U07 fall. Q124 then pulls U34 low. Q139 releases U35 to
its load Q136, and Q128/Q129 drop U37. U37 reaches write-path devices
such as Q1331/Q1332 and Q1421, which release their local nodes when it
falls. During reset, Q125 also pulls U34 low. These separate propagation
paths establish the control dependencies. They leave the interval
between latch closure and write-path release undetermined.

**Pad drive disable 1 (U1087).** When N5 rises, Q06 turns on and Q31
discharges U02. That releases Q30 so Q07 charges the control node N4
and CAP01. This N4 is the control-block capacitor node. Its rising
level turns on Q05 to complete the Q05/Q06 pull-down of N2. Q01–Q04
then drive U1087 low. At read exit Q06 opens as soon as N5 falls, breaking
that path while Q30 discharges the capacitor. N2 can then rise through
Q33 and U1087 disables the pad. Q92 also pulls N2 low when U31 is high,
while U31 itself keeps the pad disabled. The delayed read-enable path
accounts for asymmetric entry and exit at the switch level.

**Pad drive disable 2 (U31).** PAD_011's U22 is the active-low
chip-select input by its effect on Q60/Q67. With PAD_011 low, U21 is
high, so Q61 sinks U31 and Q65/Q66 sink the Q62 gate U23. With PAD_011
high, Q61 releases U31 and U23 can charge and drive Q62. Q64 feeds U31
back to the U23 node and limits that charging path. Q63.A and Q63.B
have their gates and one channel terminal tied to U31, and the other
channel terminal on GND. U31 inhibits both the pad drive and write
request. High TEST IN on PAD_019 lowers U05 through Q34 and weakens
both the Q36 pull-down and the Q39 pull-up on U31. The U31 logic level
under factory stimulus depends on their drive relative to the chip-select
driver. [Test input bias](test-pins-circuits.md#what-changes-on-u31)

**Receive controls (R4 and R5).** PAD_014/U44 is RESET_N. Q146/Q1740
and Q135/Q133 form the two polarities that drive Q145/Q148. R4 is high
when RESET_N is low. It clamps the recovered data low, inhibits the
address latch through Q22, and clears the address match through Q1986
on U245. With BDIR high, Q15 passes the Q87 pull-down to U26. With
BDIR low and R4 low, Q144 pulls U26 high. Thus the settled Boolean
relation is `U26 = !BDIR && !R4`. Q88/Q89, load Q143, Q90/Q142 and
Q91/Q138 implement `R5 = U26 || U31`. This releases the receiver
during read and idle and enables it for writes and address latch
when U31 is low. On an address-to-read transition with a latched match,
falling BDIR also starts the U1087 delay through N5, as the R5 path releases
`DATA`. The relative delay between these paths determines the internal
bus turnaround.

U31 also reaches Q89, Q2030 and DET.B P4.
Q61 and Q62 drive U31 from Chip Select. The branch near (12037, 6759)
reaches Q2030's gate. Its pull-down on U245 competes with Q2026.
The DC model retains both address histories across ordinary deselection,
matching the first read and write after reselection.
[Q1985 feedback and controls](register-address-latch-decoder.md#what-survives-ordinary-chip-select-reselection)
The six-cell P4 runner ends at B06's last gate. B06.P4.B is an explicit
no-connect. The branch timing remains open.

The Boolean check covered BC1, BDIR, R4, N7, capacitor-ready, and
each side of the U31 join as separate inputs. The joined circuit uses
one U31 value on both branches and agrees with the control equations. The
capacitor-ready input represents the observed charge path at the
logic level.

### Timing basis for the digital model

The die establishes the latch and enable sequence. The physical
turnaround margin depends on the relative delays of R5 and U1087.
Estimating CAP01's delay would require its effective capacitance,
Q07's charging current, and Q05's switching threshold. The photos give
geometry and connectivity. A quantitative timing model also needs
process parameters and the operating voltage, temperature, and load.

Use the 8913 pin limits to drive and check the VHDL equivalent. GI specifies
300 ns minimum address setup and 50 ns hold, a 1.8 µs minimum write pulse
with 50 ns data setup and 100 ns hold, and a 5 µs minimum reset pulse with
100 ns to the next bus command. The bus-control change window is up to 50 ns,
including skew. Read data must be valid within 350 ns, and the chip must
release the data bus within 400 ns of leaving read for inactive. Use the
diagrams for the edges that define these intervals. [GI 8913 electrical table and timing diagrams, pp. 5-24 and 5-25 (PDF pages 8 and 9)][gi-datasheet]

Implement the decoded command, latch, and output-enable behavior.
The 350 ns and 400 ns figures are pin deadlines. Verification can check
them against the implementation's actual timing. Bench measurements on
the original chip are deferred. Exact internal propagation delays can
stay open while the digital analysis proceeds.

The open TEST IN bias and U31 switching behavior remain unresolved.
[Factory test-pin analysis](test-pins-circuits.md)

## Comparing the base wiring

I checked the unmatched paths in the native Metal and Removed views
alongside the corresponding DA01 paths, mirrored or rotated to match
each cell. The common pattern is 34 marked devices with the same gate
connections and unordered channel pairs. Each of DA02–DA05 has three
additional sites for the upper-address check. The comparison fixes the
supplies, shared controls, pad, and local data line as corresponding
ports.

All eight base cells now match DA01 in the accepted netlist. The accepted DATA
joins map U297 to U166 in DA03 and U351 to U248 in DA06. The DA03 join
uses the same two-contact turn as `review15-path16551` in DA01. The
DA06 join reaches the via near (2980, 4593). The DA04 pad and
upper-address branch share U309 through the pad correction above.

### Verified joins

The November 17 check followed the remaining joins from the saved
routes to their physical contacts in Metal and Removed. The former
fragment labels in the table are accepted aliases. Coordinates
below use native Metal-photo pixels. The east-west U1087 route is
`review13-misplaced-review13-path156`. The two branches use the same
via-and-stripe layout as `review15-path16588` in DA01.
[Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg) · [Companion die map](../AY-3-8913-companion.svg)

| Cell | Saved nets on the same conductor | Contact check |
| --- | --- | --- |
| DA03 | U290 to U299 | The upper T0 landing at Q0211 reaches the gate through the Metal neck near (5770, 2725). `review14-path5616` reaches the gate and `review14-path5634` reaches T0. |
| DA03 | U291 to U1087 | From the Q0178 gate, Metal reaches `via-auto-00499` near (5496, 2490). The exposed stripe runs north to `via-auto-00379` near (5496, 2206) on U1087. |
| DA04 | U313 to U306 | The Metal neck near (7500, 2700) runs from Q0216's load landing to the lower end of Q0207's gate. The saved approaches are `review14-path5649` and `path5662`. |
| DA04 | U314 to DATA U217 | The Q0195 gate Metal turns down and west to `via-auto-00560` near (7684, 2752), at the end of the lower DATA stripe. The upper U314 branch reaches the gate from `via-auto-00506` near (7658, 2528). |
| DA05 | U329 to U328 | The Q0181.T0 stripe reaches the same Q0221 contact as the Q0184 and Q0201 branches. The via is `via-review-00555` near (9370, 2702), above the saved Q0221.T0 marker near (9363, 2726). |
| DA05 | U330 to U332 | The Q106 gate Metal turns into `via-review-00539` near (9894, 2678). Removed shows the stripe from that contact to Q107.T0 and the Q114 load. |
| DA05 | U331 to U1087 | The Q0180 gate reaches `via-auto-00503` near (9544, 2490). The exposed stripe runs to `via-auto-00371` near (9542, 2204) on U1087. |
| DA05 | U333 to DATA U218 | The Q107 gate Metal turns down and east into `via-auto-00556` near (10036, 2748). The saved U333 and U218 routes both land there. |
| DA08 | U370 to U367 | The vertical Metal neck near x2931, y8450–8550 continues from Q3051's load landing into Q3058's gate. `review15-path16645` and `review15-path16654` approach opposite ends. |

### Terminal splits

**DA02 receiver high-drive enable U1100.** Q2896.T0, Q2901.T0,
Q2912's gate and T0, and Q2919's gate form the local equivalent of
DA01's U340.
`review13-path162` follows the branch into the Q2912 load, and the
Metal neck by (3550, 2710) reaches Q2919's gate. The revised
`review13-path147` follows the gate approach beside the Q2919 DATA
terminal marker. Removed shows the separate
DATA stripe at Q2919.T0 near (3541, 2736). That stripe also carries
Q2911.T0 toward the DATA via near (3622, 2752).

**DA02 low-side pad predriver U1101.** Q2899.T0, Q2900.T0, Q2908.T0,
Q2921's gate and T0, and Q2922's gate form the local equivalent of DA01's U341.
`review14-path5607` follows the lower Metal from Q2921 into Q2922's
gate near (4543, 2756). The revised `review13-path144`
ends at the T0 marker near (4545, 2736).
Removed shows the distinct channel stripe north of Q2922 at T0 on
the pad low-drive gate U277.

**DA06 inverted DATA U1102.** Q2952.T0, Q2954's gate and T0, and the gates of
Q2956 and Q2959 form the local equivalent of DA01's U343.
`path16670`, `path16671` and `review15-path16617` follow this branch.
At Q2959, the Metal gate approach near (2323, 4934) comes from
the east and its channel stripe near (2305, 4907) runs south on
`review15-path16602`. U353 is that stripe's net. It carries Q2959.T0,
Q2925's gate and the T0 pull-downs of Q2962, Q2963 and Q2964.
[Metal photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photo](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg) · [Accepted DA01 pins](../netlist/catalogues/devices.json)

The accepted netlist matches all 34 DA01 base-device connections in
each cell with pad, DATA, supplies and shared controls fixed and
either T0/T1 order allowed. The upper-address branch taps the first
inverted receiver level before the two receive controls.

### How DA2 drives a zero on read

When the host sends the R6 address, DA2 is high. On a read of R6 containing
`$01`, the address switch Q1887 is open and R5 releases the DA06 input
receiver. C03 can now pull the internal DA2 line U248 low. With the two
pad inhibits U1087 and U31 low, Q2968 is off and load Q2965 raises U354.
Q2970 then raises U352, turning on the pad pull-down Q2924. On the other
branch, Q2952 is off, Q2954 raises U1102 and Q2959 pulls U353 low. That
keeps the pad pull-up Q2925 off. Both output switches meet U348, the
accepted lead to PAD_001 and package pin 9. An asserted pad inhibit
releases both switches. [DA06 inverted DATA contact](#terminal-splits)
[Devices](../netlist/catalogues/devices.json) and [nets](../netlist/catalogues/nets.json)
[R6 readback and measured DA2 timing](DET-C-noise-period.md#when-r6-returned-an-extra-bit)

## Extraction evidence

- DA04's paired photos show the mirrored layout of the DA03 branch.
  Promotion 26 accepts the receiver tie on `path1003` and Q0189's
  ground-side terminal. U312 is an alias of U303.
- Q3593's U38 terminal is recorded in promotion 18. Its separate source
  outline is absent from the analysis SVG.
- DA01 stays REF. The DA02–DA05 captions identify the variant, and each
  cell retains its native detail.

For a terminal-by-terminal check, run these from `die-analysis/netlist`. The first
two show DA01's receiver drive and the third shows the shared upper-address
pull-downs.

```powershell
python -B tools/die_netlist.py device P19
python -B tools/die_netlist.py net U247
python -B tools/die_netlist.py net U38
```

[gi-datasheet]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
