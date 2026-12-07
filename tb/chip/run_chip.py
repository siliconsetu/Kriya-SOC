#!/usr/bin/env python3
"""Kriya chip-level test through the package pins only (13 checks: smoke, gcd, factorial, map test, IO test, serial chain).
RAM results are read back through the IO pins (dump6.asm), so no internal names are used; works on RTL or any netlist.
RTL:  python3 tb/chip/run_chip.py --netlist rtl/chip/kriya_chip.v --cells rtl/core_model/kriya_core_bhv.sv rtl/soc/*.sv
          --pads sim/pad_models_sim.v --repo .
Netlist: --netlist <routed kriya_chip netlist> --cells <cell model file(s)> --pads <empty file if the cell file has the pads>
Masters with no model get empty stubs (listed). --specify uses the cell models' specify delays."""
import subprocess, sys, re, pathlib, argparse
HERE = pathlib.Path(__file__).resolve().parent
ap = argparse.ArgumentParser()
ap.add_argument('--netlist', required=True); ap.add_argument('--cells', required=True, nargs='+')
ap.add_argument('--pads', required=True); ap.add_argument('--top', default='kriya_chip')
ap.add_argument('--repo', default=str(pathlib.Path.home() / 'Kriya/Clones/Kriya-Processor-'))
ap.add_argument('--specify', action='store_true')
a = ap.parse_args()
ROOT = pathlib.Path(a.repo).expanduser().resolve()
BUILD = pathlib.Path.cwd() / "sim_build_gls_chip"; BUILD.mkdir(exist_ok=True)

# ---- find masters with no model and stub them ----
KW = {'module', 'endmodule', 'input', 'output', 'inout', 'wire', 'reg', 'assign', 'supply0', 'supply1', 'tri',
      'parameter', 'localparam', 'always', 'initial', 'specify', 'endspecify', 'primitive', 'endprimitive', 'table',
      'endtable', 'integer', 'genvar', 'generate', 'endgenerate', 'defparam', 'function', 'endfunction', 'task',
      'endtask', 'begin', 'end', 'if', 'else', 'case', 'endcase', 'default', 'buf', 'not', 'and', 'or', 'nand', 'nor',
      'xor', 'xnor', 'bufif0', 'bufif1', 'notif0', 'notif1', 'pullup', 'pulldown', 'timescale', 'celldefine'}
def strip_comments(s):
    return re.sub(r'//[^\n]*', '', re.sub(r'/\*.*?\*/', '', s, flags=re.S))
defined = set()
for f in [*a.cells, a.pads]:
    defined |= set(re.findall(r'^\s*(?:module|primitive)\s+(\\?\S+?)\s*[(#;]', strip_comments(open(f, errors='replace').read()), re.M))
net = strip_comments(open(a.netlist, errors='replace').read())
tops = re.findall(r'^\s*module\s+(\\?\S+?)\s*\(', net, re.M)
if a.top not in tops: sys.exit(f"ERROR: module {a.top} not found in {a.netlist} (modules: {tops[:5]})")
defined |= set(tops)
used = {}
for st in net.split(';'):
    m = re.match(r'\s*(\\\S+|[A-Za-z_][\w$]*)\s+(\\\S+|[A-Za-z_][\w$]*)\s*\((.*)\)\s*$', st, re.S)
    if not m or m.group(1) in KW: continue
    used.setdefault(m.group(1), set()).update(re.findall(r'\.\s*(\\\S+|\w+)\s*\(', m.group(3)))
missing = {k: v for k, v in used.items() if k not in defined}
stub = BUILD / "stubs.v"
with open(stub, 'w') as f:
    f.write("// empty stubs for netlist masters with no simulation model (written by run_gls_chip.py)\n")
    for k, ports in sorted(missing.items()):
        p = sorted(ports); f.write(f"module {k} ({', '.join(p)});" + "".join(f" inout {x};" for x in p) + " endmodule\n")
print(f"netlist masters: {len(used)}, instances checked; stubbed (no model): " +
      (", ".join(f"{k}({len(v)} pins)" for k, v in sorted(missing.items())) or "none"))
sig = [k for k, v in missing.items() if v - {'VDD', 'VSS', 'GND', 'VCC', 'vdd', 'vss', 'gnd', 'OUT1', 'PAD', 'PADIN', 'PADIO'}]
if sig: print("WARNING-KY stubbed masters with logic pins (expected only for physical/placeholder cells): " + ", ".join(sorted(sig)))
ios = sorted(k for k in used if re.match(r'(IPSH00|IPPD00|OTPD02|BPT102)$', k))
print("pad masters in netlist: " + ", ".join(f"{k} x{len(re.findall(r'^\s*' + k + r'\s', net, re.M))}" for k in ios))

cmd = ["iverilog", "-g2012", "-o", str(BUILD / "gls.vvp"), "-s", "tb_chip"] + (["-gspecify"] if a.specify else []) + \
      [*a.cells, a.pads, str(stub), a.netlist, str(HERE / "tb_chip.sv")]
r = subprocess.run(cmd, capture_output=True, text=True)
if r.returncode: print(r.stdout[-3000:], r.stderr[-3000:]); sys.exit(2)

def assemble(path, name):
    hexf = BUILD / f"{name}.hex"
    r = subprocess.run(["python3", str(ROOT / "asm/asm8.py"), str(path), "-o", str(hexf)], capture_output=True, text=True, check=True)
    n = int(re.search(r"(\d+) bytes", r.stdout).group(1))
    return hexf, [int(l, 16) for l in hexf.read_text().split()], n
dumphex, _, dn = assemble(HERE / "dump6.asm", "dump6")
assert dn == 64

def run(hexf, cycles, drive="3c", extra=()):
    return subprocess.run(["vvp", str(BUILD / "gls.vvp"), f"+hex={hexf}", f"+dump={dumphex}", f"+cycles={cycles}",
                           f"+drive={drive}", *extra], capture_output=True, text=True, check=True).stdout
def parse(out):
    ram = [None if re.search('[xz]', v, re.I) else int(v, 16) for v in re.search(r"RAM:(.*)", out).group(1).split()]
    io = dict(re.findall(r"(\w+)=(\w+)", re.search(r"IO:(.*)", out).group(1)))
    return ram, io

import concurrent.futures as cf, os, time
progs = {n: assemble(ROOT / f"asm/soc/{n}.asm", n) for n in ("smoke_r", "gcd_r", "factorial5_r", "map_test", "io_test")}
pat = BUILD / "pattern.hex"; pat.write_text("".join(f"{(i*7+3)&0xFF:02x}\n" for i in range(64)))
jobs = {"smoke_r": (progs["smoke_r"][0], 400, "3c", ()), "gcd_r": (progs["gcd_r"][0], 4000, "3c", ()),
        "factorial5_r": (progs["factorial5_r"][0], 8000, "3c", ()), "map_test": (progs["map_test"][0], 600, "3c", ()),
        "io_test": (progs["io_test"][0], 800, "3c", ()), "chain": (pat, 0, "3c", ("+test=chain",))}
t0 = time.time(); print(f"running {len(jobs)} simulations in parallel (each loads 512 bits through CFG_DIN; a few minutes)...", flush=True)
with cf.ThreadPoolExecutor(max_workers=min(len(jobs), os.cpu_count() or 2)) as ex:
    fut = {k: ex.submit(run, *v) for k, v in jobs.items()}
    outs = {k: f.result() for k, f in fut.items()}
print(f"simulations done in {time.time()-t0:.0f} s\n")

fails = 0
def check(name, cond, detail=""):
    global fails
    print(("PASS  " if cond else "FAIL  ") + name + ("" if cond else "  " + detail)); fails += 0 if cond else 1
def q(io): return io["quietviol"] == "0" and io["strobes"] == "6"
for name, exp in [("smoke_r", {0: 42}), ("gcd_r", {0: 6, 1: 6}), ("factorial5_r", {1: 120, 2: 120})]:
    n = progs[name][2]; ram, io = parse(outs[name])
    check(f"{name} ({n} B): RAM " + ", ".join(f"[0x{0x40+k:02X}]={v}" for k, v in exp.items()) + " (read via pins), pins quiet in load mode",
          all(ram[k] == v for k, v in exp.items()) and q(io), f"ram={ram} io={io}")
prog = progs["map_test"][1]; ram, io = parse(outs["map_test"])
check("map_test: ROM window read of byte 0", ram[0] == prog[0] and q(io), f"ram={ram} io={io}")
check("map_test: ROM write ignored", ram[1] == prog[0], f"ram={ram}")
check("map_test: reserved 0x50/0x7F/0x84/0xFF read 0", ram[2:6] == [0, 0, 0, 0], f"ram={ram}")
ram, io = parse(outs["io_test"])
check("io_test: PORT_IN before DIR = 0x3C", ram[0] == 0x3C and q(io), f"ram={ram} io={io}")
check("io_test: PORT_IN with DIR=F0 OUT=A5 = 0xAC (pins read back)", ram[1] == 0xAC, f"ram={ram}")
check("io_test: PORT_OUT/PORT_DIR read back", ram[2] == 0xA5 and ram[3] == 0xF0, f"ram={ram}")
check("io_test: CTRL read/write (0x5A)", ram[4] == 0x5A, f"ram={ram}")
check("io_test: write to PORT_IN ignored", ram[5] == 0xAC, f"ram={ram}")
check("io_test: package pins IO = 0xAC (IO7-4 driven A, IO3-0 input), 0xA3 with the pull flipped, STATUS pin = 1",
      io["pins"] == "ac" and io["pins_flip"] == "a3" and io["status"] == "1", f"io={io}")
check("chain: CFG_DOUT pin replays the 512-bit stream (byte 63 first, MSB first), CFG_CKO pin = CFG_CLK",
      "CHAIN errors=0" in outs["chain"], outs["chain"].strip())
print(f"\n{'ALL PASS' if fails == 0 else str(fails) + ' FAILED'} (chip level, zero delay, behavioural pad models)")
sys.exit(1 if fails else 0)
