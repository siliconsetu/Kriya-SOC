# Kriya KY-CPU-08: 52-pin DIP (CoB) pin map on the SCL 5 x 5 mm frame, as built in OS0204 (4 Dec 2026). PRELIMINARY

Basis: SCL drawing "Bonding Diagram & Device Drawing For 52 Pads die designs" sheet 2 (pin = die pad + 20, wrapping; die pad 1 =
bottom-left, counter-clockwise). Power pads are fixed by the frame. Signal order follows Kriti's 28-pad layout: configuration, reset
and clock on the bottom side in the same order, STATUS first on the east side, IO0..IO7 on the top side right to left, starting at die pad 28 (v0.10.2, 4 Dec: die pad 27 at the top-right corner left unused, because the core power ring corner blocks routing to a 3-pin IO pad there).

| DIP pin | Die pad | Frame pad | Side | Signal | Pad cell |
|---|---|---|---|---|---|
| 21 | 1 | PAD1 | bottom | CFG_CLK | SPAD00 (input; partner chip top) |
| 22 | 2 | PAD2 | bottom | CFG_DIN | SPAD00 |
| 23 | 3 | PAD3 | bottom | CFG_LD | SPAD00 |
| 24 | 4 | PAD4 | bottom | RST_N | SPAD00 |
| 25 | 5 | VSS | bottom | VSS | PVSS01 (fixed) |
| 26 | 6 | PAD5 | bottom | CLK | SPAD00 |
| 27 | 7 | PAD6 | bottom | CFG_CKO | OTPD02 (4 mA out) |
| 28 | 8 | PAD7 | bottom | CFG_DOUT | OTPD02 |
| 29 | 9 | VDD | bottom | VDD | PVDD01 (fixed) |
| 34 | 14 | PAD12 | east | STATUS | OTPD02 |
| 38 | 18 | VSS | east | VSS | PVSS01 (fixed) |
| 42 | 22 | VDD | east | VDD | PVDD01 (fixed) |
| 48 | 28 | PAD24 | top | IO0 | BPT102 (bidir) |
| 49 | 29 | PAD25 | top | IO1 | BPT102 |
| 50 | 30 | PAD26 | top | IO2 | BPT102 |
| 52 | 32 | PAD27 | top | IO3 | BPT102 |
| 51 | 31 | VSS | top | VSS | PVSS01 (fixed) |
| 1 | 33 | PAD28 | top | IO4 | BPT102 |
| 2 | 34 | PAD29 | top | IO5 | BPT102 |
| 4 | 36 | PAD30 | top | IO6 | BPT102 |
| 3 | 35 | VDD | top | VDD | PVDD01 (fixed) |
| 5 | 37 | PAD31 | top | IO7 | BPT102 |
| 12 | 44 | VSS | west | VSS | PVSS01 (fixed) |
| 16 | 48 | VDD | west | VDD | PVDD01 (fixed) |

All other pins (6-11, 13-15, 17-20, 30-33, 35-37, 39-41, 43-47) are unused: the SCL placeholder pad stays, unconnected.
16 signals, 8 power pins (4 VDD, 4 VSS: the board should connect all of them), 28 unused.
Board note: CFG_DOUT (pin 28) and CFG_CKO (pin 27) feed Kriti's CFG_DIN and CFG_CLK when the two chips are chained.
