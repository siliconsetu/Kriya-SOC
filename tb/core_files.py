"""Picks the CPU core sources for every test.
CORE unset or CORE=model : the public behavioural model (rtl/core_model/kriya_core_bhv.sv)
CORE=<folder>             : a core RTL checkout, for example a licensed copy of kriya-core;
                            every .sv file in <folder>/rtl (top level only) is used. Its top must be
                            module kriya_core with the ports in docs/CORE_INTERFACE.md."""
import os, pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parents[1]
def core_sources():
    c = os.environ.get("CORE", "model")
    if c == "model":
        return "behavioural model", [str(ROOT / "rtl/core_model/kriya_core_bhv.sv")]
    d = pathlib.Path(c).expanduser().resolve() / "rtl"
    files = sorted(str(p) for p in d.glob("*.sv"))
    if not files or not any("module kriya_core" in open(f).read() for f in files):
        sys.exit(f"CORE={c}: no module kriya_core found in {d}/*.sv")
    return f"core RTL from {d}", files
if __name__ == "__main__":
    name, files = core_sources(); print(" ".join(files))
