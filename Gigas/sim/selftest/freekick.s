; Small program for the Free Kick memory map. Results end up in work RAM.
	org 0
	di
	im 1
	ld sp,0e000h
	jp start
	ds 38h-$
	ei
	ret
	ds 66h-$
	retn
start:	ld a,0a5h
	out (0ffh),a
	in a,(0ffh)
	ld (0d010h),a
	ld a,89h
	ld (0ec03h),a
	ld a,34h
	ld (0ec00h),a
	ld a,92h
	ld (0ec01h),a
	ld a,(0ec02h)
	ld (0d011h),a
	ld a,9bh
	ld (0f003h),a
	ld a,(0f000h)
	ld (0d012h),a
	ld a,(0f001h)
	ld (0d013h),a
	ld a,(0f002h)
	ld (0d014h),a
	ld a,(0f800h)
	ld (0d015h),a
	ld a,(0f801h)
	ld (0d016h),a
	ld a,(0f802h)
	ld (0d017h),a
	ld a,(0f803h)
	ld (0d018h),a
	ld a,5ah
	ld (0e8ffh),a
	ld a,(0e8ffh)
	ld (0d019h),a
	ld a,(0ec00h)
	ld (0d01ah),a
loop:	jr loop
