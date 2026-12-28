; Small program for the Gigas memory map. Results end up in work RAM.
	org 0
	di
	im 1
	ld sp,0d000h
	jp start
	ds 38h-$
	push hl
	ld hl,(0c002h)
	inc hl
	ld (0c002h),hl
	pop hl
	ei
	ret
	ds 66h-$
	push af
	push hl
	ld hl,(0c000h)
	inc hl
	ld (0c000h),hl
	xor a
	ld (0e004h),a
	inc a
	ld (0e004h),a
	pop hl
	pop af
	retn
start:	ld hl,0c000h
	ld de,0c001h
	ld bc,0ff0h
	ld (hl),0
	ldir
	ld a,(0e000h)
	ld (0c010h),a
	ld a,(0e800h)
	ld (0c011h),a
	ld a,(0f000h)
	ld (0c012h),a
	ld a,(0f800h)
	ld (0c013h),a
	xor a
	out (0),a
	in a,(0)
	ld (0c014h),a
	ld a,1
	out (0),a
	in a,(0)
	ld (0c015h),a
	in a,(1)
	ld (0c016h),a
; character memory and the RAM behind the sprites keep what is written
	ld hl,0d000h
	ld b,0
fill:	ld (hl),l
	inc hl
	djnz fill
	ld a,(0d0a5h)
	ld (0c017h),a
	ld a,5ah
	ld (0dfffh),a
	ld a,(0dfffh)
	ld (0c018h),a
; protection port of Oigas
	ld a,0c5h
	out (5),a
	in a,(3)
	ld (0c019h),a
	ld a,60h
	out (5),a
	in a,(3)
	ld (0c01ah),a
	in a,(3)
	ld (0c01bh),a
	in a,(3)
	ld (0c01ch),a
; silence, then one tone on chip 1: 3 MHz / 32 / 100
	ld hl,0fc00h
	ld b,4
quiet:	ld (hl),9fh
	ld (hl),0bfh
	ld (hl),0dfh
	ld (hl),0ffh
	inc hl
	djnz quiet
	ld hl,0fc00h
	ld (hl),84h
	ld (hl),06h
	ld (hl),90h
	ld a,1
	ld (0e000h),a
	ld (0e001h),a
	ld (0e004h),a
	ei
	ld a,0aah
	ld (0c01fh),a
loop:	jr loop
