; SoC version of gcd.asm (rebased to RAM 0x40/0x41). GCD(48,18): RAM[0x40] = RAM[0x41] = 6.
trf #64
trf x0
trf #65
trf x1
trf #48
st [x0]
trf #18
st [x1]

.loop:
ld [x0]
trf x4
ld [x1]
cmp x4
beq .done, x3
bgt .b_greater, x3

ld [x1]
trf x5
ld [x0]
sub x5
st [x0]
b .loop, x3

.b_greater:
ld [x0]
trf x5
ld [x1]
sub x5
st [x1]
b .loop, x3

.done:
.halt:
b .halt, x3
