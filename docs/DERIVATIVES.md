# Building another chip from the Kriya SoC. PRELIMINARY

The SoC RTL (`rtl/soc/`) is plain synthesisable SystemVerilog with no memory macros or technology cells. All
technology-specific parts are in the chip top (`rtl/chip/kriya_chip.v`: pads and the IO-enable inverters).

## Ground rules
- Keep `python3 run_all.py` passing on the model, and on the core RTL if you have it. Add tests for every new feature.
- Keep the core interface (`docs/CORE_INTERFACE.md`), or change the SoC with it.
- Give your chip a new name and part number; OS0204 is the reference.

## Where to change what
| Enhancement | Where | Notes |
|---|---|---|
| Bigger program | `kriya_pstore.sv` (chain length, `rd_a` width), `PC_W` in `kriya_soc.sv`, `asm/asm8.py` size check | The core supports PC_W up to 16. The serial chain grows by 8 flip-flops per byte; the load time grows with it. A real ROM, SRAM or flash macro can replace the chain in a process that has one. |
| ROM window for loads | `kriya_dbus.sv` decode, `rd_a` steering in `kriya_soc.sv` | Data space is 8-bit (256 bytes). The window is 0x00 to 0x3F today. |
| More RAM | `kriya_dbus.sv` | 0x50 to 0x7F is reserved for RAM growth (up to 64 bytes in total at 0x40 to 0x7F). RAM is flip-flops today; use a macro if the process has one. `RAM_CLKGATE=1` gives a smaller clock-gated RAM. |
| More IO | `kriya_dbus.sv`, `kriya_chip.v`, pin map | 0x84 to 0xFF is reserved for more ports or peripherals (timer, UART and so on). Each new pin needs a pad and a package pin. |
| Another process | `kriya_chip.v`, `sim/pad_models_sim.v` | Swap the pad cells and inverters for the new library's cells and models. The SoC RTL does not change. Check the reset synchroniser and the CFG_DOUT falling-edge launch in STA. |
| Faster core | private `kriya-core` | See "Same cycle timing or same results?" in `docs/CORE_INTERFACE.md`. |

## What the OS0204 reference gives you
The tape-out record (`docs/TAPEOUT_OS0204.md`), the 52-pin pin map, and a chip-level test that runs through the pins
only, so it can be reused on any netlist of a derivative chip (`tb/chip/run_chip.py --netlist ...`).
