# Source data for the AY-3-8913 netlist

To explore the finished circuit, open [AY-3-8913.edf](../edif/AY-3-8913.edf) in an EDIF reader. That file contains the complete chip hierarchy and wiring.

Use the four JSON files in this folder to locate a transistor on the die or follow a connection to a circuit, wire or pad. For example, to find transistor Q1858 and its connections, run this command from the parent `netlist` directory.

```sh
python -B tools/die_netlist.py device Q1858
```

For a repeated cell in `circuits.json`, open the `source` in its `repeat_terminal_evidence` record. Under `devices`, select keys beginning with that cell's `device_key_prefix` (for example, `C02/`). Each pin with `repeat_evidence` identifies the reference device, terminal and net. The pin's `net` gives the connection in the target cell.

The private extraction recorded these mappings in `repeat-wiring.json` under `instances/<cell ID>`. The original I16.P8.A and I16.P8.B trace records are in the private `working-unboxed-switch-traces-20261201.json`. Their catalogue entries link to the published review of both accesses.

[What each catalogue contains](../README.md#source-catalogues) · [How to trace a terminal](../README.md#trace-a-terminal)
