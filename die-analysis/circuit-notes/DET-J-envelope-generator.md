# DET.J envelope generator

J01–J04 form the envelope's four-bit count. J05 holds the
end-of-cycle state used by HOLD. The count steps on every second
DET.E envelope-period match. The ATTACK and ALTERNATE paths choose
the ramp direction, and four sampled lines carry the level to the
DAC banks. [DET.E period counter][e] · [DET.G shape register][g] · [DET.H DAC input pairing][h]

## J01 REF and the count chain

| Port | Net | Function at J01 |
| --- | --- | --- |
| P1 | U432 | Live count bit. The west lead feeds the output selector and the lower lead goes to J02. |
| P2 | U441 | Inverted live bit. It feeds the other polarity of the output selector and Q0808. |
| P3 | U440 | Shape-write restart. High turns on Q0789 to clear the live bit. |
| P4 | U435 | J05 live bit returned to inhibit the first stage after HOLD takes effect. |
| P5 | U379 | Step inhibit from the period-match divider. Low allows the first stage to step. |
| P6 | U434 | Restart inhibit. Q0769 raises it on U440 and Q0768 discharges it on U379. |
| P7 | U436 | Sample and feedback phase. The Metal runner joins U445 lower in the stack. |
| P8 | U437 | Inverted sample of the previous count bit, carried into J02. |

```mermaid
flowchart LR
    S["U439 · held bit"] --> INV1["Q0823 / Q0816 · invert"] --> N["P2 / U441 · inverse"]
    N --> INV2["Q0808 / Q0772 · invert"] --> Q["P1 / U432 · live"]
    Q --- H["Q0817 · P7 high"] --- S
    Q --- A["Q0774 · P7 high"] --- OLD["U438 · old bit"]
    OLD --> INV3["Q0790 / Q0805 · invert"] --> B["P8 / U437 · inverse sample"]
    B --- T["Q0809 · U433 high"] --- S
    INH["Q0784–Q0787 · P7, P4, P5, P6"] --> T
    Q --> NEXT["Next stage live input"]
    B --> NEXT2["Next stage sample input"]
```

High P7 turns on Q0774 and Q0817. The latch holds its live value
and takes a separate sample. Q0784 keeps Q0809 off in that phase.
When P7 falls, U433 can rise against load Q0783. Q0809 transfers
the inverted sample to U439 and the bit changes once. High P4,
P5 or P6 keeps this transfer off in J01. The old sample stays
isolated while the live value changes. [Accepted nets][nets]

In J02–J05 the two ordinary transfer inhibits come from the
preceding stage. Both are low when the previous live bit falls
from a sampled one to zero. This advances the next bit, and a
carry reaches J05 on the four-bit wrap from 15 to 0.

| Cell | Live and inverse outputs to the level selector | Transfer-inhibit inputs in the next cell |
| --- | --- | --- |
| J01, bit 0 | U432 and U441 to Q0773 and Q0782 | Live U432 to Q0857, inverted sample U437 to Q0854 |
| J02, bit 1 | U1016 and U459 to Q0830 and Q0843 | Live runner to Q0923, inverted sample runner to Q0922 |
| J03, bit 2 | U461 and U462 to Q0905 and Q0915 | Live runner to Q0984, inverted sample runner to Q0985 |
| J04, bit 3 | U463 and U465 to Q0975 and Q0981 | Live runner U849 to Q1059, inverted sample U850 to Q1047 |
| J05, end state | Live output along the U435 return to J01 | Q1060 adds the HOLD inhibit to the J05 transfer |

The live carry Metal crosses the four gaps near x6593 and the
inverted sample near x6450. Each connects to its own gate in the
next cell. The sample phase near x6404 reaches all five cells,
including the U445 branch near (6403, 9401). The U440 restart
runner near x6138 reaches Q0789, Q0841, Q0912, Q0979 and Q1031
in order.
[Metal photo][metal] · [Removed photo][removed] · [DET registry][blocks]

### J05 hold and lower accesses

The paired photos show the J04 live and inverted-sample nodes
continuing to separate gates in J05. The four pull-downs in the
table share U442 at their upper channel ends. Their lower channel
ends sit on the same ground stripe as Q1060's accepted GND terminal.
[Metal photo][metal] · [Removed photo][removed] · [Accepted nets][nets]

| J05 gate | Photo route |
| --- | --- |
| Q1046 | U445 from P7.A on the Metal runner near x6404. |
| Q1047 | U850 from the Q0986/Q0992 inverted-sample stripe in J04, through the contact near (6468, 9182) and P8.A. |
| Q1059 | U849 from the J04 live node at Q1002's east channel, through the contact near (6538, 9220) and P1.A. |
| Q1060 | U443, the inverse of HOLD, through P9. |

Q1066's north channel shares J05's inverted sample with Q1058
and load Q1063. Its south channel goes to the west side of Q1078
and, through the contact near (6216, 9794), to Q1092's gate. This
matches Q0809 in J01, where U437 feeds one side and the held node
U439 connects the other side to Q0817 and Q0823.
 [Metal photo][metal] · [Removed photo][removed]

The J05 live stripe runs west from Q1030 past the east channel of
Q1033 to the contact near (6050, 9517). From that contact, the
saved U435 Metal route `review19-path334` runs up the west side of
the stack and reaches Q0785's gate at J01.P4. Q0785 sinks U433
when U435 is high, inhibiting the next step.
[Companion die map][svg] · [Metal photo][metal] · [Removed photo][removed]

| Lower marker | What the photos show |
| --- | --- |
| J05.P1.B at (6593, 9922) | The nearby horizontal Metal is the U443 elbow just below the frame. U443 crosses the frame farther east at P9, near (6689, 9922). |
| J05.P8.B at (6450, 9922) | The J05 inverted-sample stripe reaches the via near (6464, 9732). The Metal from that via crosses the lower frame and ends near (6450, 9932) as a short tab. P8.A above carries J04's inverted sample. |

[Metal photo][metal] · [Removed photo][removed]

P9 of J05 is U443, the inverse of HOLD. With HOLD low, Q1060
sinks U442 and inhibits Q1066. With HOLD high, the first wrap
can transfer through Q1066 and set the J05 live bit. Its U435
return then holds J01 off and the four count bits stay at zero
after the wrap. J05's extra Q1094 loads the clock control U1015,
which reaches both P10 accesses. [J05 local terminals][nets] · [DET.G shape bits][g]

## Period match, clear and step

The 31 sites are marked under **ANALYSIS DONE → DET.J → Period Match
and Step Control**. The group covers the sample driver below J05,
the divider and step switches west of E03/E04, and the match-line
load beside E04. Q1094, the sample driver's load, is already inside
the J05 outline. [Companion die map][svg] · [Metal photo][metal] · [Removed photo][removed]

```mermaid
flowchart LR
    CLOCK["F03.P3 / U764"] --> SAMPLE["Sample phase · U445 and U1015"]
    RESET["Shape-write restart · U440"] --> SAMPLE
    RESET --> LATCH
    SAMPLE --> LATCH["Match and clear latch · U999 and U1000"]
    E["E04.P7 · period match"] --> LATCH
    LATCH --> CLEAR["U1007 · clear E04"]
    LATCH --> DIV["Divider · U972"]
    RESET --> DIV
    DIV --> REQ["U1005 · held step request"]
    SAMPLE --> HOLD["U1006 · discharge control"]
    LATCH --> HOLD
    HOLD --> REQ
    REQ --> J["U379 · J01.P5 step inhibit"]
```

### Sample phase and counter clear

F03.P3 on U764 turns on Q1106. A shape write on U440 turns on
Q1109. Either switch sinks U1015 against load Q1094. Q1116 and
load Q1108 invert U1015 onto U445, so either input starts a sample.
U445 reaches E04.P5 and the sample runner through J01–J05.
[DET.F master sample][f] · [DET.E period counter][e] · [Accepted nets][nets]

The Metal at Q1389 bridges its U1008 gate contact near (6388, 11689)
to the lower contact near (6396, 11722). The lower Removed stripe
continues to the via near (6415, 11907) and the accepted E04.P7
route on U795. This supports a common match line, with Q1389
as its load and U1008 reaching Q1233. The model uses that photo
join and the catalogue retains the two net IDs.
[Metal photo][metal] · [Removed photo][removed]

High U1008 sinks U1017 through Q1233. During high U445, Q1234
passes that low to U999. A restart can also sink U999 directly
through Q1235. Q1237 loads U999. Low U999 releases Q1217, so
load Q1216 raises U1007 on all 16 E04.P6 clear inputs.

While U1015 and U999 are both low, Q1222 and Q1224 release U1000
and load Q1223 raises it. Q1236 feeds back from high U1000 to keep
U999 low even when clearing E04 removes equality. When U445 falls,
high U1015 turns on Q1222 and drops U1000. U999 then rises, and
Q1217 pulls U1007 low to release E04. [Accepted local pins](../netlist/catalogues/devices.json)

### Divider latch

Q1177 with load Q1134 inverts U1002 onto U1001. Q1179 with
load Q1051 inverts U1001 onto the live divider bit U972. While
U999 is high, Q1174.A feeds U972 back to U1002 and Q1174.B copies
it to U1003. Both members share U972 at the middle contact.
[Accepted Q1174 members][nets]

A match lowers U999 and opens both Q1174 channels. This breaks
the feedback and leaves the old bit held on U1003. Q1163 with
load Q1150 inverts U1003 onto U1004. High U1000 turns on Q1187
to write U1004 to U1002 and Q1189 to copy it to U1005. U972
now holds the opposite bit. When the sample ends, U1000 drops
and the transfer switches open. High U999 restores feedback and
copies the new divider bit to U1003 for the next match.

### Step hold and shape restart

Q1204 loads U1006. Q1205 sinks it while U1000 is high, and Q1208
sinks it while U1015 is high. Q1208's gate branches from the accepted
U1015 route near (7412, 10845) on `review31-path1081`. High U1006
turns on Q1203 and discharges U1005. Q1202 with load Q1093 inverts
U1005 onto the active-high J01 step inhibit U379.
 [Accepted nets][nets]

| Phase after settling | U999 | U1000 | U1006 | Effect on U1005 |
| --- | --- | --- | --- | --- |
| Sample with a captured match or restart | 0 | 1 | 0 | Q1189 writes U1004. |
| End of sample, U445 low | 1 | 0 | 0 | Q1189 and Q1203 release the node. It holds the step request through J01's transfer phase. |
| Later sample without a match or restart | 1 | 0 | 1 | Q1203 drops the request, and high U379 inhibits J01. |

A shape write raises U445 and sets the clear latch through Q1235.
While feedback is open, U440 turns on Q1171 and grounds U1003.
That writes a one to U972 and U1005. U379 falls, but Q0769 charges
U434 to inhibit J01 through the restart. Q0768 discharges U434
on the next high U379. The other restart branches clear the five
live J bits and direction state U877.
[DET.G shape-write driver][g] · [Accepted nets][nets]

| Event after a completed sample | U972 | U379 | Effect at J01 |
| --- | --- | --- | --- |
| Shape restart | 1 | 0 | U434 inhibits the step. |
| First period match | 0 | 1 | Clears E04. U379 inhibits the step and releases U434. |
| Second period match | 1 | 0 | Clears E04. J01 steps when U445 falls if the J05 HOLD return U435 is low. |

A later non-matching sample also raises U379 and can release U434.
The phase model checked all eight starting combinations of U972,
U1005 and U434 on restart. It checked all 256 eight-sample match
patterns with U435 low and with U435 high. The results give one
divider change per match and one J01 step per second match while
U435 is low.

### A live R13 write at period match

The running counter compares the stored period under the sample phase U445. Near a change from 32 to 96, the first post-wrap step can keep its 512-clock interval or arrive after 1,024 clocks. Subsequent steps use the new 1,536-clock interval. The digital model waits two fabric-clock edges before qualifying ordinary equality. R15 has a direct restart path. [Envelope timing](../AY-3-8913-functional-reference.md#envelope) · [Envelope generator](../../VHDL/ENVELOPE_GENERATOR.vhdl)

### Rewriting R15 while the envelope is running

Writing the same shape again restarts the ramp. Q1172 raises U440 for
each qualified R15 WRITE. The four stored shape bits travel on separate
lines. The production VHDL likewise starts the envelope from the R15
write enable, even when the data equals the previous value.
[Shape-register wiring](DET-G-amplitude-and-envelope-registers.md#envelope-shape) · [R15 write enable](../../VHDL/CONTROL_REGISTERS.vhdl) · [Envelope generator](../../VHDL/ENVELOPE_GENERATOR.vhdl)

At period 16 and a 1.790 MHz clock, a same-shape rewrite of `$0C` restarted Channel A. Its first upward step began about 147 µs after WRITE ended and the new ramp wrapped about 2.293 ms after WRITE ended.

### Datasheet rate and open timing

For a fixed positive envelope period `EP`, using one sample per
eight input clocks and one match per `EP` samples gives a match
every `8 × EP` clocks. The divider gives a step every `16 × EP`
clocks and a 16-step ramp every `256 × EP` clocks. This agrees
with the GI datasheet's divide-by-256 envelope rate.
[GI envelope rate, PDF p. 5, printed p. 5-21][gi]

The user confirmed the U764-to-U971 junction at (8,105, 10,123) at
the west E03 approach. The accepted join carries the sample phase to
F03.P3 and Q1106. U971 is an alias of U764.

The phase model leaves the exact clear-release and feedback-switch
ordering open, including how
long U1005 holds through the falling sample and when J01 sees U379.
The check covers positive, fixed periods. Zero and live period
writes remain open. [DET.F master sample][f] · [Metal photo][metal] · [Removed photo][removed]

## Direction, alternate and the DAC lanes

The 79 supporting sites are marked under **ANALYSIS DONE → DET.J →
End-of-Shape and DAC-Level Logic**. They include the restart switches,
the end-of-shape latch, the direction latch and its ALT/HOLD and ATTACK
controls, and the four DAC-level paths. The shapes follow the devices
west of J01–J05 and the two restart-switch locations just above the row.
[Companion die map][svg] · [Metal photo][metal] · [Removed photo][removed]

### Wrap and direction state

At the J04-to-J05 boundary, U849 carries the live bit and U850 carries
the inverted sample. In the paired photos the two Metal runners near
H 6,593 and H 6,451 continue through their separate branches toward
Q1059 and Q1047. Both are low after the live bit falls from a sampled
one. With U445 low, that is the wrap from count 15 to 0. Q3034/Q3038
and Q3047/Q3048 take those same two inputs into the two wrap detectors.
[Accepted routes][nets] · [Metal photo][metal] · [Removed photo][removed]

Q1032 on U858 passes ALT from U861 to U984 when HOLD is high.
Q1095 on U443 passes inverted ALT from U985 when HOLD is low.
The G12 photo bridge links U985 to U864. Q3047 through Q3050 sink
U875 on U849, U850, U445 and U984 respectively. Q3046 loads it.
The direction pulse therefore rises on a wrap when ALT and HOLD
differ. [DET.G ALT and HOLD traces][g] · [Devices](../netlist/catalogues/devices.json) and [nets][nets]

```text
wrap = not (U849 or U850 or U445)
U875 = wrap and not U984
U847 = wrap and not U446
```

During the sample phase, Q0862 and Q0902 copy U877 to U983 and U982.
Q0880 and load Q3056 invert U983 onto U1011. The accepted U876 load
route `review23-path851` ends at the Q0880 contact near (4,969, 8,445).
That stripe continues to Q0894 on `review26-q880-q894`, so the model
uses U876 and U1011 as one node. On U875 high, Q0894 feeds the inverted
sample back to U982. Q0911/Q3059 and Q0893/Q3045 carry it through two
inverters to U877, changing the direction. Q0861 sinks U877 on U440
to restart from the programmed ATTACK direction.
[Metal photo][metal] · [Removed photo][removed] · [Accepted nets][nets]

### ATTACK selection and the four DAC lanes

Q3070 on inverted ATTACK U988 selects U874, the inverse of the
direction state. Q3075 on ATTACK U865 selects U877. The result is
on U986. Q1062/Q1061 invert it onto U451. Q1028 and Q1029 sink
U450 on U448 and U451, with load Q1023. Q1045 and Q1064 sink U448
on U450 and U986, with load Q1043. The two settled select outputs
are U450 = U986 and U448 = its inverse. U450 selects the live count
and U448 selects its inverse. [DET.G ATTACK trace][g] · [Accepted nets][nets]

| Level bit | Live and inverse switches | First inverter and blank clamp | Sample on U445 | Output inverter and shared lane |
| --- | --- | --- | --- | --- |
| 0 | Q0773/Q0782 to U447 | Q0795 with Q0776 load, Q0794 on U446 → U444 | Q0793 to U449 | Q0810 with Q0807 load → U87 |
| 1 | Q0830/Q0843 to U458 | Q0859 with Q0831 load, Q0858 on U446 → U453 | Q0860 to U454 | Q0878 with Q0788 load → U288 |
| 2 | Q0905/Q0915 to U460 | Q0927 with Q0907 load, Q0926 on U446 → U455 | Q0925 to U456 | Q0958 with Q0932 load → U467 |
| 3 | Q0975/Q0981 to U464 | Q0988 with Q0976 load, Q0989 on U446 → U466 | Q0987 to U989 | Q0996 with Q0977 load → U468 |

Each lane inverts the selected bit, samples it on U445, then inverts
it again to drive the shared inverted DAC input. High blanking sinks
the first inverter output. The sampled DAC input then rises, which
represents a zero in that level bit. With blanking released, ATTACK
XOR the direction state selects the rising level `count` or the falling
level `15 − count`. The four lane connections and all 256 combinations
of count, ATTACK, direction and the two blanking levels agree with these
relations. [DET.K level selection](DET-K-output-level-decoder.md#k02-ref-level-selection) · [Accepted nets][nets]

### End-of-shape latch and CONT blanking

Q3034, Q3035, Q3037 and Q3038 can sink U847 on U849, U445, U446
and U850 respectively. Q3036 loads U847. A wrap with U446 low opens
Q0802 to copy U843 into the blanking latch node U844. Q0777 and Q3028
invert U844 to U457. Q0806 on U457 and Q0824 on the restart pulse U440
can sink U846, with load Q3040. High U445 closes Q0798 between U846
and U844. That path holds the saved state or takes it low on restart.
The Q0798 left-channel connection to U846 is the Review 40 join.
[Accepted pins](../netlist/catalogues/devices.json)

The paired photos show Q0829's left stripe on U846 and its gate and
right stripe on U848. The right stripe reaches the contact near
(4,947, 8,151). Metal continues north from there into Q0818's gate
near (4,945, 8,097). This is the local feedback path that biases U848
from U846. Q0818 sinks U843 if U848 is high, and Q3032 loads U843
when Q0818 releases it. A low U848 lets the first wrap set U844 high.
With U844 high and U440 released, U846 can rise and feed back to U848.
The exact transfer level and settling of this gate-tied device still
need evidence. [Metal photo][metal] · [Removed photo][removed]

Q0961 and load Q0974 drive U446, the common blanking line for all
four DAC bits. With U844 high, U457 falls and lets the load raise
U446. High U446 also sinks U847 through Q3037, holding the
blanking state through later wraps. High CONT on U869 turns on
Q1096, which sinks U446 and releases the four bit clamps.

#### U446 and U990 in the paired die photos

At Q0974, `review19-path352` ends near (5,609, 9,036). The lower
Metal lobe contains `via-review-02295` near (5,610, 9,052). In Removed,
the exposed U446 stripe from that lobe turns east and then north to
Q0961.T0 near (5,686, 8,884), following `review19-path385`. The Metal
bus to the north reaches the Q0926, Q0858 and Q0794 gate taps. Its
west branch leaves at `via-auto-02138` near (5,618, 8,544), follows the
exposed turns to `via-auto-01814` near (4,860, 7,742), and reaches
Q3037's gate on Metal. [Metal photo][metal] · [Removed photo][removed]

The user-confirmed join, saved as `path59` in the analysis SVG,
starts on Q0974's tied gate and T0 node near (5,607, 9,027). It
jogs west near H 5,577 and returns east to Q0989's gate near
(5,608, 9,126). The accepted drawings retain those four native
points. The route crosses U466 in the drawing near (5,579, 9,096)
with an unmarked crossing. In Removed, U466 follows Q0989's upper
channel west through Q0987 to Q0976 on `review19-path382`.
The adjacent west Metal run reaches Q0987's U445 gate. The east
contact near (5,720, 9,048) leads to Q0988's U464 gate.
 [Metal photo][metal] · [Removed photo][removed]

The former U990 lead continues south from Q0989's gate to Q1096.T0
on `review26-path1022`. Metal turns west
into `via-auto-02447` near (5,494, 9,466). The exposed stripe jogs
east in Removed and returns to Metal at `via-auto-02478` near
(5,928, 9,518). That runner heads south near H 5,940 and then turns west
to `via-auto-02681` near (5,842, 9,960). The short exposed stripe
from that contact reaches Q1096.T0 near (5,774, 9,947). The CONT lead
on U869 approaches Q1096's gate separately from the west.
[Metal photo][metal] · [Removed photo][removed]

U446 is the accepted net name for the joined line. U990 remains
a lookup alias. The Q0974 load supplies the high level and Q1096
provides the CONT pull-down. All coordinates are approximate
Metal-photo pixels. [Companion die map][svg] · [Accepted nets][nets]

## When reset arrives at a descending wrap

The count and the level sent to the output banks change on different
phases. J01–J04 carry from 15 to 0 while U445 is low. The four output
switches hold the preceding level until U445 is high. At that opening
shape `$08` can send level 15 on the shared lanes. Shape `$09` has
also wrapped its four-bit count, but its direction and HOLD state keep
the output at zero. Both shapes have CONTINUE set and release blanking
before reset. [Wrap and direction](#wrap-and-direction-state) · [The four DAC lanes](#attack-selection-and-the-four-dac-lanes)

Reset clears the envelope-enable bit in R10 and also restarts the shared envelope through R15. The two paths can interrupt a rise already in progress. The internal order and duration of a transient level request remain open. [From the count to the output pad](envelope-wrap-reset-evidence.md#from-the-counter-to-pin-17)

## Datasheet check and digital state

The 16 codes agree with GI's Fig. 1 in the switch model with the
accepted common blanking line. The model assumes Q0829 lets U848
follow the settled U846 level. High CONT holds U446 low through Q1096.
With CONT low, the first wrap sets blanking and the DAC level stays zero.
HOLD uses the separate J05 return U435 to stop the count. Fig. 2's two
successive zero levels on the `1010` triangle follow from the count
wrapping to zero as the direction reverses.
[GI envelope shapes, PDF pp. 5–6, printed pp. 5-21–5-22][gi]

The comparison checked three ramp-length intervals for each of the
16 codes, a total of 768 settled DAC levels. The local switch checks also covered all
237 gate and channel assignments in the 79 sites, 64 wrap cases and
eight U848-feedback cases. With the common line released for
shape `$8`, the next falling ramp starts at level 15, as GI shows.
The exact U848 transfer level and settling time are tracked under
[Hardware Measurements](../AY-3-8913-functional-reference.md#remaining-timing-and-measurements).

For the digital equivalent, restart count, end state and direction
on a shape write. Step the four-bit count on the DET.J step event.
Select the ramp direction with ATTACK XOR the saved direction.
On a wrap, toggle direction when ALT and HOLD differ. HOLD keeps the
new endpoint. CONT low gives zero after the first ramp as specified by
GI. The [period and step circuit](#period-match-clear-and-step) gives the
settled restart and clear sequence. It leaves the exact internal
edge timing open.

The drawing has 38 attached and 14 pending accesses. The photo
walk accounts for the four carry pairs and the sample runner.
The two lower J05 circles are pending drawing attachments, with
their nearby conductors identified in the [hold check](#j05-hold-and-lower-accesses).
 [DET registry][blocks]

[svg]: ../AY-3-8913-companion.svg
[e]: DET-E-tone-and-envelope-periods.md
[f]: DET-F-tone-output-control.md#where-the-sample-phase-comes-from
[g]: DET-G-amplitude-and-envelope-registers.md#envelope-shape
[h]: DET-H-channel-c-amplitude.md#fixed-and-envelope-level-selection-in-k03
[nets]: ../netlist/catalogues/nets.json
[blocks]: ../netlist/catalogues/circuits.json

[metal]: https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg
[removed]: https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg

[gi]: https://downloads.reactivemicro.com/Apple%20II%20Items/Hardware/Mockingboard_A/Datasheet/AY-3-8913%20Data%20Sheet.pdf
