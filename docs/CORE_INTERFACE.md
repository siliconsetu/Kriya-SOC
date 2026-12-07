# Kriya CPU core interface (the contract between the SoC and any core). PRELIMINARY

Any core that keeps this contract can replace the behavioural model and must pass `run_all.py` unchanged.
The behavioural model in `rtl/core_model/` and the silicon core RTL in the private `kriya-core` repo both keep it.

## Module
    module kriya_core #(parameter PC_W = 16) (
        input  logic            clk,      // rising-edge clock
        input  logic            rstn,     // active-low reset (the SoC releases it synchronously to clk)
        output logic [PC_W-1:0] pc_o,     // address of the next program byte to read
        input  logic [7:0]      instr,    // program byte at pc_o, combinational, same cycle
        output logic [7:0]      d_addr,   // data address
        output logic [7:0]      d_wdata,  // store data
        output logic            d_we,     // store strobe, one clock
        output logic            d_rd,     // high for the whole of a load (the SoC then steers its program read port to d_addr)
        input  logic [7:0]      d_rdata); // load data, combinational, same cycle
The OS0204 SoC uses PC_W = 6 (64-byte program store).

## Timing rules the SoC relies on
1. Program and data reads are combinational: the core gets `instr` and `d_rdata` in the same cycle it drives the address.
2. While `d_rd` is high the core does not need `instr`: the SoC uses its single program read port for the load.
3. `d_we` is high for exactly one clock per store, with `d_addr` and `d_wdata` valid in that clock.
4. After `rstn` rises, the first fetch is from address 0.
5. Registers and flags need not be reset; programs initialise what they use.

A core that changes rule 1 or 2 (for example a pipelined core that fetches and loads in the same cycle) needs a
matching SoC change: a second program read port or wait states. Say so in the core's release notes.

## Same cycle timing or same results?
- **Cycle-accurate** (the model and the OS0204 core): same value on every output on every clock. Passes all tests,
  including the cycle counts the tests assume.
- **Result-compatible** (a faster or pipelined core): same program results, different clock counts. The program tests
  still pass. Any test that depends on exact cycle counts must be reviewed, and the datasheet timing changes.

## Instruction set
The instruction encoding is defined by the assembler `asm/asm8.py` and described in `docs/CORE_MODEL.md`.
