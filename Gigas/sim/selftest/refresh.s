; Counts the refresh register R over single instructions and over the start of
; both interrupts. Oigas picks its demo stage with it. Results at C010h.
R_OF: macro
	xor a
	ld r,a
	endm
STORE: macro
	ld a,r
	ld (de),a
	inc de
	endm
	org 0
	di
	im 1
	ld sp,0d000h
	jp start
	ds 38h-$
	ld a,r			; the loop below adds 2 at a time: bit 0 shows the acknowledge cycle
	ld (0c002h),a
	ld a,1
	ld (0c004h),a
	pop hl
	jp after_int
	ds 66h-$
	ld a,r
	ld (0c003h),a
	pop hl
	jp after_nmi
start:	ld de,0c010h
	ld ix,0c800h
	ld iy,0c800h
	ld hl,0c800h
	R_OF
	STORE
	R_OF
	nop
	STORE
	R_OF
	ld bc,1234h
	STORE
	R_OF
	bit 0,(hl)
	STORE
	R_OF
	ld b,(ix+1)
	STORE
	R_OF
	set 1,(ix+2)
	STORE
	R_OF
	res 1,(iy+2)
	STORE
	R_OF
	neg
	STORE
	R_OF
	push bc
	pop bc
	STORE
	ld b,3
	R_OF
	djnz $
	STORE
	push de
	push hl
	ld hl,0c900h
	ld de,0ca00h
	ld bc,5
	R_OF
	ldir
	ld a,r
	pop hl
	pop de
	ld (de),a
	inc de
	ld a,0ffh		; bit 7 stays as it was loaded
	ld r,a
	STORE
	ld ix,int_loop
	ei
	R_OF
int_loop: jp (ix)
after_int: di
	ld ix,nmi_loop
	xor a
	ld (0e004h),a
	inc a
	ld (0e004h),a
	R_OF
nmi_loop: jp (ix)
after_nmi: xor a
	ld (0e004h),a
	ld a,0aah
	ld (0c001h),a
	jr $
