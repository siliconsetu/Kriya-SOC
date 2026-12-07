; Memory-map test. Results go to RAM 0x40..0x45:
;  [0] ROM window read of program byte 0   [1] ROM window after a write attempt (must be unchanged)
;  [2] read 0x50 (reserved)  [3] read 0x7F (reserved)  [4] read 0x84 (reserved)  [5] read 0xFF (reserved)
trf #64
trf x0
trf #65
trf x2
trf #66
trf x3
trf #67
trf x4
trf #68
trf x5
trf #69
trf x6
trf #0
trf x1
ld [x1]
st [x0]
trf #255
st [x1]
ld [x1]
st [x2]
trf #80
trf x1
ld [x1]
st [x3]
trf #127
trf x1
ld [x1]
st [x4]
trf #132
trf x1
ld [x1]
st [x5]
trf #255
trf x1
ld [x1]
st [x6]
.halt:
b .halt, x1
