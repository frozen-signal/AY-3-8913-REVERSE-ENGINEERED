# AY-3-8913 reverse engineering

This repository contains a circuit reconstruction of the General Instrument AY-3-8913 reverse-engineered from die photographs and a faithful VHDL implementation of its digital logic.

| Start here | Contents |
| --- | --- |
| [Functional reference](die-analysis/AY-3-8913-functional-reference.md) | Describes how the AY-3-8913 operates, based on die analysis and measurements of the original chip. |
| [Circuit reference (PDF)](die-analysis/AY-3-8913-reference.pdf) and [die companion (SVG)](die-analysis/AY-3-8913-companion.svg) | An analysis of the circuits on the die (PDF) and an annotated map of the die (SVG). |
| [Die analysis](die-analysis/README.md) | Circuit notes indexed by function, figures from the die photographs, and a searchable netlist. |
| [Transistor netlist (EDIF 2.0.0)](die-analysis/netlist/edif/AY-3-8913.edf) and [evidence guide](die-analysis/netlist/README.md#hierarchical-edif-200) | Whole-chip wiring across 134 circuit instances, with all 10,958 catalogued device terminals assigned. |
| [VHDL core](VHDL/README.md) and [tests](VHDL/tests/README.md) | The synthesizable design, component tests, whole-chip bus programs and original-chip timing expectations. |

## Project status
![Status](https://img.shields.io/badge/Status-Not_tested_on_hardware-red)<br/>

## Run the tests

Run these commands from the repository root with Bash and GHDL. The benches check the AY outputs directly in VHDL. Timed input vectors also use gzip and a SHA-256 utility.

~~~bash
bash VHDL/tests/run.sh unit
bash VHDL/tests/run.sh integration
bash VHDL/tests/run.sh 48
~~~

Use `bash VHDL/tests/run.sh all 50000000` for the complete suite at 50 MHz. Replace `50000000` with your FPGA fabric frequency in hertz, or omit the frequency to run the reference settings. The summary lists known original-chip differences and new failures separately. The noise-repeat test simulates a full sequence and the zero-period envelope test follows two zero-period envelope ramps. They simulate about 36 and 41 seconds of chip operation, respectively. The test inputs and measured expectations are included. See the [tests README](VHDL/tests/README.md) for details.

## Fidelity

The register and sound behavior is based on the GI specification, the extracted die and measurements of an original AY. A running period write close to a counter match can produce a different result on the replica. The R0 and R13 tests identify the trials and phases where that occurs. Case 20 is a simulation-only comparison. Analog voltage, loading and exact internal decision times remain separate from the digital outputs. [Whole-chip checks](VHDL/tests/README.md) · [Open measurement questions](die-analysis/AY-3-8913-functional-reference.md#remaining-timing-and-measurements)

## Die photographs

Sean Riddle photographed the Metal and Removed views of die `90-32120 001`. The links below lead to the full-resolution originals on Wikimedia Commons. The drawings use aligned, cropped, reduced, grayscale or annotated versions. The photographs are licensed under CC BY 4.0. [Specimen record](https://seanriddledecap.blogspot.com/2023/12/gi-ay-3-8913-sound-generator-ay-3-8913.html) · [Metal photograph](https://commons.wikimedia.org/wiki/File:Ay-3-8913metal.jpg) · [Removed photograph](https://commons.wikimedia.org/wiki/File:Ay-3-8913acid.jpg) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
