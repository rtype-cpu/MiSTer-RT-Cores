# Progressive Music Trivia / Super Trivia Master: technical notes

Our own core, written from the program, the board's dumped PALs, board photos and tests against MAME.
15.625 kHz, 61.04 Hz, 288 x 224, vertical (counterclockwise, MAME ROT270). Flip Screen in the menu is an addition.

| Game | MAME set | State |
|---|---|---|
| Progressive Music Trivia (Question set 1 to 4) | promutrv, promutrva, promutrvb, promutrvc | works |
| Super Trivia Master (1986) | strvmstr | plays; MAME flags it for **wrong colours** (see below) |

Sets promutrva, promutrvc and Super Trivia Master have a "sex" question category: **adults only**.

## Super Trivia Master: known gap
Both colour PROMs are marked as bad dumps in MAME.
- stm63.prm holds 8 equal values in a row. All 256 are what ic63.prm of Progressive Music Trivia gives when its
  address lines A0-A2 are stuck at 0. The .mra therefore loads ic63.prm, so it needs promutrv.zip too.
- stm64.prm equals ic64.prm in palettes 0 and 1 (all game screens). Palettes 2 and 3 differ and are used as dumped.
  The attract mode's message and title pages use palette 3, so their colours are not certain.

ROMs are not included.
