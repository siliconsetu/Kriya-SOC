# Kriya core behavioural model (rtl/core_model/kriya_core_bhv.sv). PRELIMINARY

## What it is
A drop-in replacement for the silicon CPU core of the OS0204 chip: same module name (`kriya_core`), parameter (`PC_W`)
and ports (`clk`, `rstn`, `pc_o`, `instr`, `d_addr`, `d_wdata`, `d_we`, `d_rd`, `d_rdata`). For any instruction byte,
including reserved ones, and from any reset, it drives the same value on every output on every clock cycle.
It is written for clarity and simulation, not as the silicon implementation.

## Behaviour in brief
- Instruction byte: op = bits 7:5, s1 = bit 4, s0 = bit 3, r = bits 2:0. Eight registers X0 to X7; X7 is the accumulator A.
- Every instruction starts with FETCH and DECODE; immediate forms then read the next byte; 3 to 5 clocks per instruction.
- Registers and the compare flags are not reset (as in silicon); programs must initialise what they use.
- The data side is combinational: d_addr, d_wdata, d_we and d_rd follow the current step; the SoC returns d_rdata the same cycle.
- d_rd is high for the whole of a load, so the SoC can share the program read port with the data side.

## How it was checked against the silicon core
- Lock-step simulation: silicon core RTL and model side by side, random instruction byte and random data every cycle,
  random resets; all outputs compared before and after every clock edge whenever the silicon value is fully known.
  6 runs, 6 million cycles, about 12 million comparisons, 0 mismatches (PC_W = 6 and 16).
- SoC regression and chip-level test pass with the model in place of the core (13 of 13 at the pins).
The lock-step bench lives with the silicon core, so any change to either side is re-checked.
