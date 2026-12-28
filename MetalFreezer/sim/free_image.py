#!/usr/bin/env python3
"""free_image.py <ROM image> <new image>: a test copy of the programs in which the game
doesn't depend on the exact moments of the sound processor. MAME starts the YM2151's timers a few microseconds earlier than jt51.
The game sends a sound one picture later when the sound processor is busy, and reads a
message each time a sound has ended, so this changes its course sooner or later. Without
this whole games can be compared. cap.lua makes the same changes in MAME with FREE=1.
It also takes random numbers (LD A,R) from the program itself: the refresh register
depends on the exact instruction at which an interrupt comes."""
import sys
CHANGES = {0x6856: 0x21,      # JP NZ,6890 (shared memory in use): LD HL,6890, not used
           0x6872: 0xAF}      # AND A (last command not taken yet): XOR A
RANDOM = 0x3FC5, 0x45E3, 0x50C6, 0x50CC, 0x50FA, 0x6140       # LD A,R: INC A, NOP
BANKED = 0x14C1C, 0x15039, 0x150B0, 0x15158                    # the same in the banks, not scrambled
SOUND = 0x20000, {0x0592: 0, 0x0593: 0, 0x0594: 0,    # CALL 0CCE (message: sound ended): nothing
                  0x059A: 0}                            # the same message kept for later: none
def swap(b): return b & 0xDD | (b >> 5 & 1) << 1 | (b >> 1 & 1) << 5
def opcode(a, b):
    bit = lambda n: a >> n & 1
    if bit(5) and not bit(3): b ^= 0x40
    if bit(10) and not bit(9) and bit(3): b ^= 0x20
    if bit(10) ^ bit(9) and bit(1): b ^= 0x02
    return swap(b) if bit(9) or not bit(5) or bit(3) else b
d = bytearray(open(sys.argv[1], 'rb').read())
old = {0x6856: 0xC2, 0x6872: 0xA7}
for a in RANDOM: CHANGES.update({a: 0x3C, a + 1: 0}); old.update({a: 0xED, a + 1: 0x5F})
for a, v in CHANGES.items():
    assert opcode(a, d[a]) == old[a]
    d[a] = next(b for b in range(256) if opcode(a, b) == v)
for a in BANKED:
    assert d[a:a+2] == b'\xED\x5F'
    d[a:a+2] = 0x3C, 0
for a, v in SOUND[1].items(): d[SOUND[0] + a] = v
open(sys.argv[2], 'wb').write(d)
