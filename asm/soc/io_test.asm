; IO register test. Testbench drives the input pins with 0x3C. Results go to RAM 0x40..0x45:
;  [0] PORT_IN before DIR (0x3C)   [1] PORT_IN after DIR=0xF0, OUT=0xA5 (0xAC)  [2] PORT_OUT (0xA5)
;  [3] PORT_DIR (0xF0)  [4] CTRL after writing 0x5A (0x5A)  [5] PORT_IN after a write attempt to 0x80 (0xAC)
; Finally CTRL=1 so that STATUS=1 at the end.
trf #128
trf x0
trf #129
trf x1
trf #130
trf x2
trf #131
trf x3
trf #64
trf x4
ld [x0]
st [x4]
trf #65
trf x4
trf #240
st [x2]
trf #165
st [x1]
ld [x0]
st [x4]
trf #66
trf x4
ld [x1]
st [x4]
trf #67
trf x4
ld [x2]
st [x4]
trf #68
trf x4
trf #90
st [x3]
ld [x3]
st [x4]
trf #1
st [x3]
trf #69
trf x4
trf #170
st [x0]
ld [x0]
st [x4]
.halt:
b .halt, x5
