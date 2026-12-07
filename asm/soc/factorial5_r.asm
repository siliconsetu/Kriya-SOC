; SoC version of factorial5.asm (rebased to RAM 0x40..0x43). 5! = 120: RAM[0x41] = RAM[0x42] = 120.
; The final 'ld [x1]' of the original was dropped: the program must fit the 64 B store (exactly 64 B).
trf #64
trf x0
trf #65
trf x1
trf #66
trf x2
trf #67
trf x3
trf #5
st [x0]
trf #1
st [x1]
.outer:
ld [x0]
cmp #1
beq .done, x6
trf #0
st [x2]
ld [x0]
st [x3]
.inner:
ld [x3]
cmp #0
beq .multiply_done, x6
ld [x1]
trf x5
ld [x2]
add x5
st [x2]
ld [x3]
sub #1
st [x3]
b .inner, x6
.multiply_done:
ld [x2]
st [x1]
ld [x0]
sub #1
st [x0]
b .outer, x6
.done:
.halt:
b .halt, x6
