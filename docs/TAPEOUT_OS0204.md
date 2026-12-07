# Kriya tape-out record: OS0204, SCL 0.8 um MPW, December 2026. PRELIMINARY
- Submitted file: OS0204_Kriya8uC_04122026_V2.gds, MD5 aa52c6221ca8e2b31199f709241359d1 (not in this repository: it contains SCL data).
- Contents: rtl/soc and rtl/chip of this repository, with the silicon CPU core (modelled here by rtl/core_model).
  64-byte program store, 16-byte RAM, PC_W = 6, RAM clock gating off. 52-pin DIP chip-on-board, SCL 5 x 5 mm frame.
- Checks on the submitted layout: DRC one SCL guideline note only; full-chip LVS match; chip-level GLS 13 of 13 at the pins.
- Timing (static analysis, estimated wiring): about 3.5 MHz slow corner, 6.2 MHz typical, 8.3 MHz fast; datasheet rating
  3 MHz guaranteed, 6 MHz typical.
