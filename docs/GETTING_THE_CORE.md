# Running the tests on the core RTL. PRELIMINARY

The silicon CPU core RTL is kept in a separate private repository (`kriya-core`) by its owners (see AUTHORS.md).
Everything else needed to rebuild the OS0204 SoC is in this repository.

## 1. Run everything on the public model
    python3 run_all.py
Expected last line: `RESULT: ALL PASS with the behavioural model`.

## 2. Ask for the core RTL
Open an issue in this repository titled "Core RTL request" with who you are and what you want to build
(research, teaching, a new chip). The owners will reply with the terms. Core licence terms are still being decided; this repository itself is Apache-2.0.

## 3. Run the same tests on the core RTL
    git clone <kriya-core URL you were given> ../kriya-core
    CORE=../kriya-core python3 run_all.py
Expected last line: `RESULT: ALL PASS with the core RTL from .../kriya-core/rtl`.
The same tests, programs and expected results are used in both runs; only the core source files change
(`tb/core_files.py` picks them).

## 4. Build a chip
See `docs/DERIVATIVES.md`.
