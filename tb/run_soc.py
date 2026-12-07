#!/usr/bin/env python3
"""SoC regression: assemble, serial-load, run, check. Usage: python3 tb/run_soc.py   (needs iverilog)"""
import subprocess, sys, re, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[1]
BUILD = ROOT / "sim_build_soc"; BUILD.mkdir(exist_ok=True)
sys.path.insert(0, str(ROOT / "tb")); from core_files import core_sources
CORE_NAME, CORE_SRC = core_sources()   # CORE=model (default) or CORE=<kriya-core folder>; see tb/core_files.py
print(f"CPU core: {CORE_NAME}")
SRC = [*CORE_SRC, "rtl/soc/kriya_pstore.sv", "rtl/soc/kriya_dbus.sv", "rtl/soc/kriya_soc.sv", "tb/tb_soc.sv"]
import os
DEFS = [f"-DRAM_CLKGATE={os.environ.get('RAM_CLKGATE', '0')}"]   # RAM_CLKGATE=1 python3 tb/run_soc.py tests the clock-gated RAM
subprocess.run(["iverilog", "-g2012", *DEFS, "-o", str(BUILD / "soc.vvp")] + [str(ROOT / s) for s in SRC],
               check=True, capture_output=True)

def assemble(name):
    hexf = BUILD / f"{name}.hex"
    r = subprocess.run(["python3", str(ROOT / "asm/asm8.py"), str(ROOT / f"asm/soc/{name}.asm"), "-o", str(hexf)],
                       capture_output=True, text=True, check=True)
    n = int(re.search(r"(\d+) bytes", r.stdout).group(1))
    assert n <= 64, f"{name}: {n} bytes > 64"
    return hexf, [int(l, 16) for l in hexf.read_text().split()], n

def run(hexf, cycles, drive="3c", extra=()):
    r = subprocess.run(["vvp", str(BUILD / "soc.vvp"), f"+hex={hexf}", f"+cycles={cycles}", f"+drive={drive}", *extra],
                       capture_output=True, text=True, check=True)
    return r.stdout

def parse(out):
    ram = [None if "x" in v.lower() or "z" in v.lower() else int(v, 16)
           for v in re.search(r"RAM:(.*)", out).group(1).split()]
    io = dict(re.findall(r"(\w+)=(\w+)", re.search(r"IO:(.*)", out).group(1)))
    return ram, io

fails = 0
def check(name, cond, detail=""):
    global fails
    print(("PASS  " if cond else "FAIL  ") + name + ("" if cond else "  " + detail)); fails += 0 if cond else 1

for name, cycles, exp in [
        ("smoke_r", 400, {0: 42}),
        ("gcd_r", 4000, {0: 6, 1: 6}),
        ("factorial5_r", 8000, {1: 120, 2: 120})]:
    hexf, prog, n = assemble(name)
    ram, io = parse(run(hexf, cycles))
    check(f"{name} ({n} B): RAM " + ", ".join(f"[0x{0x40+k:02X}]={v}" for k, v in exp.items()),
          all(ram[k] == v for k, v in exp.items()) and io["holdviol"] == "0", f"ram={ram} io={io}")

hexf, prog, n = assemble("map_test")
ram, io = parse(run(hexf, 600))
check("map_test: ROM window read of byte 0", ram[0] == prog[0], f"ram={ram}")
check("map_test: ROM write ignored", ram[1] == prog[0], f"ram={ram}")
check("map_test: reserved 0x50/0x7F/0x84/0xFF read 0", ram[2:6] == [0, 0, 0, 0], f"ram={ram}")

hexf, prog, n = assemble("io_test")
ram, io = parse(run(hexf, 800, drive="3c"))
check("io_test: PORT_IN before DIR = 0x3C", ram[0] == 0x3C, f"ram={ram}")
check("io_test: PORT_IN with DIR=F0 OUT=A5 = 0xAC (pins read back)", ram[1] == 0xAC, f"ram={ram}")
check("io_test: PORT_OUT/PORT_DIR read back", ram[2] == 0xA5 and ram[3] == 0xF0, f"ram={ram}")
check("io_test: CTRL read/write (0x5A)", ram[4] == 0x5A, f"ram={ram}")
check("io_test: write to PORT_IN ignored", ram[5] == 0xAC, f"ram={ram}")
check("io_test: pins and STATUS", io["out"] == "a5" and io["oe"] == "f0" and io["status"] == "1" and io["ctrl"] == "01",
      f"io={io}")

# serial chain order + daisy-chain replay (pattern program: bytes i*7+3)
pat = BUILD / "pattern.hex"; pat.write_text("".join(f"{(i*7+3)&0xFF:02x}\n" for i in range(64)))
out = run(pat, 0, extra=("+test=chain",))
check("chain: CFG_DOUT replays the 512-bit stream (byte 63 first, MSB first), CFG_CKO = CFG_CLK",
      "CHAIN errors=0" in out, out.strip())
print(f"\n{'ALL PASS' if fails == 0 else str(fails) + ' FAILED'}")
sys.exit(1 if fails else 0)
