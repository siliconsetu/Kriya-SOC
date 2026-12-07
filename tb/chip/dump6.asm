; Kriya chip GLS helper: dumps RAM[0x40..0x45] to the IO pins. RAM has no reset, so it keeps the previous program's
; results across a program reload. Each byte goes to PORT_OUT (DIR = 0xFF), then STATUS (CTRL bit 0) toggles as a strobe.
trf #130
trf x0
trf #129
trf x1
trf #131
trf x3
trf #255
st [x0]
trf #64
trf x2
ld [x2]
st [x1]
trf #1
st [x3]
trf #65
trf x2
ld [x2]
st [x1]
trf #0
st [x3]
trf #66
trf x2
ld [x2]
st [x1]
trf #1
st [x3]
trf #67
trf x2
ld [x2]
st [x1]
trf #0
st [x3]
trf #68
trf x2
ld [x2]
st [x1]
trf #1
st [x3]
trf #69
trf x2
ld [x2]
st [x1]
trf #0
st [x3]
.halt:
b .halt, x6
