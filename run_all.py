#!/usr/bin/env python3
"""Runs every Kriya SoC test: the SoC regression and the chip-level test at the pins.
    python3 run_all.py                        # with the public behavioural core model
    CORE=../kriya-core python3 run_all.py     # with core RTL (a licensed kriya-core checkout)
Needs Python 3 and Icarus Verilog. Prints ALL PASS or the failing checks; exit code 0 only if everything passes."""
import subprocess, sys, pathlib, os
ROOT = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tb")); from core_files import core_sources
name, core = core_sources()
print(f"== CPU core: {name}")
soc = ["rtl/soc/kriya_pstore.sv", "rtl/soc/kriya_dbus.sv", "rtl/soc/kriya_soc.sv"]
runs = [("SoC regression", [sys.executable, "tb/run_soc.py"]),
        ("Chip-level test (pins only)", [sys.executable, "tb/chip/run_chip.py", "--netlist", "rtl/chip/kriya_chip.v",
          "--cells", *core, *soc, "--pads", "sim/pad_models_sim.v", "--repo", "."])]
bad = 0
for title, cmd in runs:
    print(f"== {title}")
    r = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=True)
    out = r.stdout + r.stderr
    print("\n".join(l for l in out.splitlines() if l.startswith(("PASS", "FAIL", "ALL", "CPU core", "ERROR"))))
    ok = r.returncode == 0 and "ALL PASS" in out and "FAIL " not in out
    bad += 0 if ok else 1
    if not ok: print(out[-2000:])
print("== RESULT: " + ("ALL PASS" if bad == 0 else f"{bad} suite(s) FAILED") + f" with the {name}")
sys.exit(1 if bad else 0)
