; SoC version of smoke.asm: data RAM is at 0x40 (decimal 64) in the Kriya map. Result: RAM[0x40] = 42.
trf #64
trf x0
trf #21
trf x1
trf #21
add x1
st [x0]
ld [x0]
.loop:
b .loop, x6
