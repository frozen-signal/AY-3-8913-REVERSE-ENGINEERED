# Source data for the AY-3-8913 netlist

To explore the finished circuit, open [AY-3-8913.edf](../edif/AY-3-8913.edf) in an EDIF reader. That file contains the complete chip hierarchy and wiring.

Use the four JSON files in this folder to locate a transistor on the die or follow a connection to a circuit, wire or pad. For example, to find transistor Q1858 and its connections, run this command from the parent `netlist` directory.

```sh
python -B tools/die_netlist.py device Q1858
```

[What each catalogue contains](../README.md#source-catalogues) · [How to trace a terminal](../README.md#trace-a-terminal)
