# Kriya SoC (KY-CPU-08): public reference, as taped out on the SCL 0.8 um MPW (OS0204, Dec 2026). PRELIMINARY

Kriya is a small 8-bit programmable processor chip, the companion of the Kriti logic chip. This repository holds the
Kriya system-on-chip exactly as it went into the OS0204 chip, around a **behavioural model of the CPU core**, so that
anyone can simulate the chip, write programs for it, build boards around it and take part in the next design round.

## What is here
| Path | What it is |
|---|---|
| `rtl/soc/` | SoC RTL as in silicon: `kriya_soc.sv` (top, reset synchroniser, shared program read port), `kriya_pstore.sv` (64-byte serial-loaded program store, 512-flip-flop chain), `kriya_dbus.sv` (data map: ROM window, 16-byte RAM, IO ports, CTRL) |
| `rtl/core_model/kriya_core_bhv.sv` | CPU core behavioural model: same module name and ports as the silicon core, same value on every output on every clock cycle (see `docs/CORE_MODEL.md`) |
| `rtl/chip/kriya_chip.v` | Chip top as in silicon: SCL 5 x 5 mm pad frame, 52 pads, 16 signal pads; IO enable through an inverter (pad enable is active low) |
| `sim/pad_models_sim.v` | Behavioural models of the pad and inverter cells used by the chip top (function only) |
| `asm/asm8.py`, `asm/soc/` | Assembler and the SoC test programs |
| `tb/run_soc.py` | SoC regression (serial load and readback, memory map, IO, programs) |
| `tb/chip/run_chip.py` | Chip-level test through the package pins only (13 checks; the same kit was run on the routed silicon netlist) |
| `run_all.py`, `tb/core_files.py` | Run every test; `CORE=` picks the model (default) or a core RTL folder |
| `docs/CORE_INTERFACE.md` | The contract any core must keep to drop into the SoC |
| `docs/GETTING_THE_CORE.md` | How to ask for the core RTL and rerun the same tests on it |
| `docs/DERIVATIVES.md` | How to build another chip: more memory, more IO, another process, a faster core |
| `docs/` | 52-pin pin map and figures, tape-out record, core model notes, memory walkthrough, waveforms |

## Quick start (needs Python 3 and Icarus Verilog)
    python3 run_all.py                          # every test, on the behavioural core model: ALL PASS
    CORE=../kriya-core python3 run_all.py       # the same tests on the core RTL, if you have a copy
                                                # (see docs/GETTING_THE_CORE.md)
Single suites:
    python3 tb/run_soc.py                       # SoC regression: ALL PASS
    python3 tb/chip/run_chip.py --netlist rtl/chip/kriya_chip.v \
        --cells rtl/core_model/kriya_core_bhv.sv rtl/soc/kriya_pstore.sv rtl/soc/kriya_dbus.sv rtl/soc/kriya_soc.sv \
        --pads sim/pad_models_sim.v --repo .     # chip-level, pins only: ALL PASS
    python3 asm/asm8.py asm/soc/gcd_r.asm -o gcd.hex   # assemble a program (64 bytes max)

## What is not here
- The datasheet: a public edition is being prepared (the current one is marked for reviewers only).
- The silicon CPU core RTL. Its owners keep it in a private repository and develop it further; the model here matches the
  OS0204 core cycle for cycle. See docs/GETTING_THE_CORE.md to ask for it.
- Any SCL PDK file or layout data (no GDS, DEF, LEF, liberty, netlists or reports). The SCL cell names in the chip top
  are names only.

## Status and licence
PRELIMINARY: the chip is in fabrication; nothing has been measured on silicon yet.
Licensed under the Apache License 2.0 (see LICENSE and NOTICE). The licence covers this repository only; the CPU core
RTL is not part of it and is licensed separately by its owners (docs/GETTING_THE_CORE.md). The name "Kriya" is not
licensed for use on other chips.
