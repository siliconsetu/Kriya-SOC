# Kriya SoC: program store, RAM and data bus, code walkthrough

> Public repository note: the silicon core RTL (`rtl/kriya_core.sv`, `cpu.sv` and so on) is kept in a separate private repository. Here the core is `rtl/core_model/kriya_core_bhv.sv`, a behavioural model with the same ports and the same cycle-by-cycle behaviour; the signal names quoted below refer to the silicon core.

PRELIMINARY, 28 Nov 2026, Silicon Setu. Applies to branch `feature/kriya-soc-on-v0.22` (core tag `Base-Core-v0.22`).
Line numbers refer to the files in this branch.

## 1. Where things are

| File | What it holds |
|---|---|
| `rtl/soc/kriya_pstore.sv` | **Program memory ("ROM").** 64 bytes held in a 512-flip-flop shift chain, loaded serially, one combinational read port |
| `rtl/soc/kriya_dbus.sv` | **Data memory and IO.** Address decode, 16-byte **RAM**, ROM window, PORT_IN/OUT/DIR, CTRL, read mux |
| `rtl/soc/kriya_soc.sv` | Top level. Wires the core to the two memories, shares the program read port, makes the core reset |
| `rtl/kriya_core.sv` | Core boundary = `pc` + `cpu`. No memory inside. Exports `d_rd` (high during a LD) |
| `tb/models/*.sv` | The partner's behavioural `instr_mem`, `data_mem` and `processor`, used **only** by the partner regression (`make`) and GLS. Not part of the chip |

The partner's `rtl/instr_mem.sv` and `rtl/data_mem.sv` model 64 KB arrays. They are test models, not hardware, so they moved to `tb/models/`. On the chip they are replaced by `kriya_pstore` (program) and `kriya_dbus` (data).

```
            CFG_CLK, CFG_DIN ──► kriya_pstore (512-flop chain) ──► CFG_DOUT
                                     ▲ rd_a[5:0]        │ rd_q[7:0]
   pc[5:0] ──┐                       │                  ├──► instr ──► core
             ├─ mux (d_rd) ──────────┘                  └──► rom_q ──► kriya_dbus (ROM window)
 d_addr[5:0]─┘
   core d_addr, d_wdata, d_we ──► kriya_dbus: RAM 16 B, PORT_*, CTRL ──► d_rdata ──► core
```

## 2. Program store (`kriya_pstore.sv`)

- **Storage (line 11):** `chain <= {chain[510:0], cfg_din}` on every rising edge of CFG_CLK. There is no enable and no reset. The chain shifts only while the loader toggles CFG_CLK, and CFG_CLK idles low in run mode, so the program stays put. RST_N does not clear it.
- **Bit order (header comment):** the loader sends byte 63 first, MSB first. After 512 clocks, program byte *a* sits in `chain[a*8 +: 8]`.
- **Chain output (lines 13 to 15):** `cfg_dout` is re-timed on the **falling** edge of CFG_CLK. The next chip (Kriti) samples on the rising edge of the forwarded clock `cfg_cko`, so each hop has half a period of margin. It also lets the loader read the whole program back.
- **Read port (line 17):** `rd_q = chain[{rd_a, 3'b000} +: 8]`. This is a 64-to-1 byte multiplexer straight off the flip-flops, with no clock and no wait state. This mux is a large part of the SoC area, which is why there is only one read port.
- **No write port in run mode:** software cannot change its own program. A store to 0x00 to 0x3F is ignored (see section 4).

## 3. Shared read port (`kriya_soc.sv`, lines 28 to 32)

```
assign rd_a  = d_rd ? d_addr[5:0] : pc[5:0];
kriya_pstore u_pstore (... .rd_a(rd_a), .rd_q(instr));
assign rom_q = instr;
```
- Normally the read address is the PC, so `instr` is the instruction byte or immediate.
- During a LD, `d_rd` = `isLd` is high (core `cpu.sv`: `assign d_rd = isLd;`). It stays high for the whole LD (EXECUTE_MEM and REGWRITE). The port then reads the data address, so a LD from 0x00 to 0x3F returns a program byte through `rom_q`.
- **Why this is safe:** the opcode was captured in the instruction register `ir` at FETCH. During EXECUTE_MEM and REGWRITE the core does not look at `instr`, so it doesn't matter that `instr` carries data. This is checked by `map_test` ("ROM window read of byte 0") and by the reference waveform `ref_load_ld`.
- **Gain:** one 64:1 mux instead of two. That saves about 7 points of core density (our Yosys estimate, ±2%).

## 4. Data bus (`kriya_dbus.sv`)

### 4.1 Decode (lines 23 to 26)
| Signal | Condition | Range |
|---|---|---|
| `sel_rom` | `d_addr[7:6] == 00` | 0x00 to 0x3F |
| `sel_ram` | `d_addr[7:4] == 0100` | 0x40 to 0x4F |
| `sel_io` | `d_addr[7:2] == 100000` | 0x80 to 0x83 |
| none | anything else | 0x50 to 0x7F, 0x84 to 0xFF: read 0x00, writes ignored |

Writes are gated by the select lines. No write path exists for `sel_rom`, so the ROM window is read-only by construction.

### 4.2 RAM (lines 28 to 46)
- `logic [7:0] ram [0:15]` is 128 flip-flops, because the process has no SRAM macro. Read (line 31) is combinational: `ram_q = ram[d_addr[3:0]]`. There is no reset, so RAM content is undefined after power-up and software must initialise it (stated in the datasheet).
- **RAM_CLKGATE = 0 (default, lines 33 to 35):** `if (d_we && sel_ram) ram[addr] <= d_wdata` on `clk`. Synthesis gives each bit a flip-flop with an enable, which is a flip-flop plus a 2:1 recirculation mux.
- **RAM_CLKGATE = 1 (lines 36 to 45):** one clock per byte, `gclk = clk | ~(d_we && sel_ram && addr == i)`. That costs one OR gate per byte instead of 8 muxes, about 1.7 points less density. It is glitch-free because the enable comes from flip-flops: it changes just after the rising edge, while `clk` is high and the OR output is already high. It must be stable before the falling edge, which is a half-cycle timing path. These 16 small clocks get no CTS tree in the SCL flow, so STA must show clean clock-gating and hold checks before this option is chosen (tracker K07 and K40).

### 4.3 IO and CTRL registers (lines 48 to 65)
- `port_out`, `port_dir` and `ctrl` reset to 0 on the core reset, so every pin is an input after reset. They are written when `d_we && sel_io` and `d_addr[1:0]` = 1, 2 or 3. A write to 0x80 (PORT_IN) is ignored.
- `in_s0`, `in_s1` form a 2-flop synchroniser on the pins (line 61). PORT_IN reads `in_s1`, so a pin change shows after two clocks. PORT_IN reads the pin even when it is an output (loop-back).
- `io_out` and `io_oe` go to the pad ring. There are **no tri-states in the core**; the bidirectional pad does the driving.
- `status = ctrl[0]`. With `CTRL_EN = 0` the CTRL flip-flops disappear and STATUS is tied low (the area fallback agreed earlier).

### 4.4 Read mux (lines 67 to 80)
Priority: ROM window, then RAM, then IO (by `d_addr[1:0]`). The default is 0x00, so reserved addresses read 0 and never X.

## 5. Reset (`kriya_soc.sv`, lines 14 to 19)
- `rst_raw = rst_n & cfg_ld`. The core is held in reset while RST_N is low **or** while loading (CFG_LD low).
- `rs0` and `rst_core` assert at once (asynchronously) and release two `clk` edges later (synchronously). `rst_core` drives the core and the dbus registers.
- What reset clears: PC, flags, control FSM, `port_out`, `port_dir`, `ctrl`. What it keeps: registers X0 to X7, RAM and the program store.

## 6. Timing paths to watch (for our STA)
1. **Fetch:** `pc` flip-flops, `rd_a` mux, 64:1 byte mux, `instr`, then `ir` or control and next-PC logic. This is the longest CLK path in the SoC.
2. **LD from the ROM window:** `d_addr`, `rd_a` mux, 64:1 mux, `rom_q`, `d_rdata` mux, register-file write.
3. **RAM_CLKGATE = 1:** the enable to OR-gate half-cycle path, and hold on the RAM flip-flops.
4. **CFG_CLK domain:** 512-flop shift (hold matters: neighbour-to-neighbour paths), and `cfg_dout` on the falling edge.

## 7. How it is verified (`tb/`, `verif/ref_waves/`)
| Test | Covers |
|---|---|
| `make` (partner regression, `tb/models`) | Core alone: 5 programs, cycle counts 37, 282, 1182, 307, 221 |
| `tb/run_soc.py` (`RAM_CLKGATE=0` and `1`) | Serial load and CFG_DOUT replay of all 512 bits, smoke/gcd/factorial5 from the program store, memory map (ROM window read, ROM write ignored, reserved reads 0), IO (PORT_IN before and after DIR, read-back, CTRL, STATUS), no core activity while CFG_LD is low |
| `verif/ref_waves/run_ref.py` | Clock-by-clock traces of add, and, branch, load, store |

## 8. Waveforms (`docs/soc_waveforms/`, regenerate with `verif/soc_waves/run_wave.sh`)
RTL simulation of `kriya_soc` (Icarus, zero delay, 100 ns clock) running `verif/soc_waves/wave_demo.asm`:
`trf #64; trf x0; trf #42; st [x0]; trf #0; ld [x0]; loop`. Pink "X" = value not yet defined (flip-flops without reset, by design).

| Figure | What to look at |
|---|---|
| `1_rom_load.png` | Last 10 bits of the 512-bit load. Program byte 0 (`chain[7:0]`) fills last and becomes 0x18 (`trf #`) on the final CFG_CLK; byte 63 arrives at the top of the chain at the same moment. CFG_DOUT is X until the first loaded bit reaches the end of the chain. After CFG_LD rises, `rst_core` releases on the 2nd CLK edge and the FSM leaves RESET |
| `2_immediate_load.png` | `trf #64` at PC 0: FETCH reads 0x18 into `ir`; FETCH_IMM moves PC to 1 and the read port delivers the immediate 0x40; REGWRITE writes X7 = 0x40 at the next edge (4 clocks) |
| `3_instruction_fetch.png` | `trf x0` at PC 2: single-byte instruction; `rd_a` = PC, `instr` = 0x08 is captured in `ir` at the end of FETCH |
| `4_ram_write.png` | `st [x0]` at PC 5: `d_addr` = 0x40 selects RAM (`sel_ram`), `d_wdata` = 0x2A is valid from DECODE, `d_we` is high in EXECUTE_MEM and RAM[0x40] takes 0x2A at the edge that ends it (3 clocks) |
| `5_ram_read.png` | `ld [x0]` at PC 8: `d_rd` goes high in EXECUTE_MEM and REGWRITE, so the shared read port switches from the PC to `d_addr[5:0]`; `d_rdata` = RAM[0x40] = 0x2A and X7 takes it at the end of REGWRITE (4 clocks) |
