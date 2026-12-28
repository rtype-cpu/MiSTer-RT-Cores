; Fills the picture memories with new random data every 10 pictures, for run_mame.py.
; VRAM, LATCH, FLIPBITS (number of flip bits) and PORTBANK come from run_mame.py.
	org 0
	di
	im 1
	ld sp,STACK
	jp start
	ds 38h-$
	ei
	ret
	ds 66h-$
	push af
	xor a
	ld (LATCH+4),a
	inc a
	ld (LATCH+4),a
	ld a,(COUNT)
	inc a
	cp 10
	jr c,nmi1
	xor a
nmi1:	ld (COUNT),a
	or a
	call z,fill
	pop af
	retn
fill:	push hl
	push de
	push bc
	ld hl,(SEED)
	ld de,167
	add hl,de
	res 3,h
	ld (SEED),hl
	ld a,l			; new flip setting and a few sound writes
	rrca
	rrca
	rrca
	ld (LATCH),a
	rrca
	ld (LATCH+1),a
	ld a,l
	ld (0fc00h),a
	ld (0fc02h),a
	ld de,1000h
	add hl,de
	ld de,VRAM
	ld bc,900h
	ldir
	pop bc
	pop de
	pop hl
	ret
start:	ld hl,0
	ld (SEED),hl
	xor a
	ld (COUNT),a
	inc a
	ld (LATCH+4),a
	ei
wait:	jr wait
