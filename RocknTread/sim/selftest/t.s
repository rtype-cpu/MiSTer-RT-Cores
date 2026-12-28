	.org 0
	.long 0x10fffc, start
	.rept 23
	.long bad
	.endr
	.long i1, i2, bad, i4, bad, bad, bad
	.org 0x200
start:	move.w #0x2700,%sr
	move.w #0,0x900010
	lea 0x10f000,%a5
	moveq #0,%d7
| memory test of every RAM area: own address pattern, words then bytes
	lea tab,%a0
1:	move.l (%a0)+,%d0
	beq 3f
	move.l %d0,%a1
	move.l (%a0)+,%d1
	move.l %a1,%a2
	move.l %d1,%d2
2:	move.w %a1,%d3
	eor.w #0x5aa5,%d3
	move.w %d3,(%a1)
	lea 0x42(%a1),%a1
	sub.l #0x42,%d2
	bhi 2b
	move.l %a2,%a1
	move.l %d1,%d2
4:	move.w %a1,%d3
	eor.w #0x5aa5,%d3
	cmp.w (%a1),%d3
	bne bad
	move.b #0x33,1(%a1)
	move.b %d3,%d3
	and.w #0xff00,%d3
	or.w #0x33,%d3
	cmp.w (%a1),%d3
	bne bad
	lea 0x42(%a1),%a1
	sub.l #0x42,%d2
	bhi 4b
	addq.w #1,%d7
	bra 1b
3:	move.b #0x5c,0x200400
	cmp.w #0xff5c,0x200400
	bne bad
	move.b #0x21,0x200401
	cmp.w #0xff21,0x200400
	bne bad
	move.w #0x0014,0xa44000
	cmp.w #0x0214,0xa44000
	bne bad
	clr.l (%a5)
	clr.l 4(%a5)
	clr.l 8(%a5)
| palette: colour n = n
	lea 0x300000,%a0
	moveq #0,%d0
5:	move.w %d0,(%a0)
	addq.l #4,%a0
	addq.w #1,%d0
	bpl 5b
| priority: text always on top
	lea 0x200000,%a0
	move.w #0x1fff,%d0
6:	move.w #0x34,%d1
	cmp.w #0x1000,%d0
	bcs 61f
	moveq #0,%d1
61:	move.w %d1,(%a0)+
	dbra %d0,6b
	lea 0x800000,%a0
	move.w #0xfff,%d0
	moveq #0,%d1
7:	move.w %d1,(%a0)+
	move.w %d1,(%a0)+
	addq.w #1,%d1
	dbra %d0,7b
	bsr spritelist
	move.w #0xffff-3+1,0xba0018
	move.w #8,0xba0000
	move.w #0x2000,%sr
| a note on voice 0, 16 bit... 8 bit PCM at address 0x400000 (bank 5)
	lea notes,%a0
8:	move.w (%a0)+,%d0
	bmi 9f
	move.b %d0,0xa40001
	move.w (%a0)+,%d0
	move.b %d0,0xa40003
	bra 8b
9:	stop #0x2000
	move.l 4(%a5),%d0
	cmp.l #20,%d0
	bne 9b
| report through the settings memory
	move.l (%a5),0x900000
	move.l 4(%a5),0x900004
	move.l 8(%a5),0x900008
	move.w %d7,0x90000c
	move.b 0xa40003,%d0
	move.w %d0,0x90000e
	move.w #0x600d,0x900010
	bra .
bad:	move.w #0xbad0,0x900010
	move.l %a1,0x900014
	bra .
spritelist:
	lea 0x100000,%a0
	move.w #0x1fff,%d0
1:	clr.w (%a0)+
	dbra %d0,1b
	lea 0x100000,%a0
	lea slist,%a1
	move.w #15,%d0
2:	move.w (%a1)+,(%a0)+
	dbra %d0,2b
	rts
slist:	.word 0x0004,0x0000,0x1003,0x1f3f,0x0020,0x0010,0,0
	.word 0x0005,0x0810,0x2001,0x0f1f,0x0064,0x00c8,0,0
i1:	addq.l #1,(%a5)
	move.w #0,0xba002c
	rte
i2:	addq.l #1,4(%a5)
	move.w #0,0xba001e
	rte
i4:	addq.l #1,8(%a5)
	move.w #0,0xba001a
	rte
	.align 2
tab:	.long 0x100000,0xe000, 0x300000,0x20000, 0x500000,0x10000, 0x600000,0x10000, 0x800000,0x4000, 0x804000,0x4000, 0x808000,0x2000, 0x900000,0x4000, 0
notes:	.word 0xff,0x80, 0,0xff, 2,0xff, 3,8, 0x20,0x40, 0x40,0, 0x60,0, 0x23,0x40, 0x43,1, 0x63,0, 1,0xc0
	.word -1
