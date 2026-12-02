# AY-3-8913 transistor netlist

## Hierarchical EDIF 2.0.0

Open [AY-3-8913.edf](edif/AY-3-8913.edf) in an EDIF reader to explore the complete chip wiring. The file stands on its own. Independent verification found 3,652 NMOS transistors, one capacitor and 1,394 nets, with all 10,958 device terminals assigned. [Verification and checksums](edif/verification.json)

## Trace a terminal

In the [terminal evidence](edif/AY-3-8913.evidence.json), find a device under `devices` and read its `pins`. For an NMOS transistor, `gate` is the control terminal and `t0` and `t1` are the two unordered channel ends. Each pin’s `net` identifies its connection.

Of the 10,958 terminals, 5,466 use a matching reference cell. For example, the `gate` entry for `C02/Q0254` includes `repeat_evidence` naming the reference transistor, terminal and net.

## Coordinate lookup

Run these commands from this directory with Python 3. Coordinates are pixels measured from the top-left of the Metal die photograph.

```sh
python -B tools/die_netlist.py device Q1858
python -B tools/die_netlist.py net U205
python -B tools/die_netlist.py near 11829 5629 --radius 75
```

## Source catalogues

The lookup uses four catalogues for [device terminals](catalogues/devices.json), [net names and routes](catalogues/nets.json), [cell ports](catalogues/circuits.json), and [pad locations and photo coordinates](catalogues/AY-3-8913-die-map.json).
