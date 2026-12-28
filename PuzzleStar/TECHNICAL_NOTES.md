# Puzzle Star / Sexy Boom: technical notes

One board of Sang Ho Soft (Korea, 1991/92) with three games: Puzzle Star, Sexy Boom and its Korean version Super Puzzle.
Vertical puzzle games for adults: the reward pictures show nudity. Runs the sets `pzlestar`, `sexyboom` and `sprpuzzle` of MAME 0.276.

Copy the .rbf to `_Arcade/cores`, the .mra files to `_Arcade` and your own `pzlestar.zip` and `sexyboom.zip` to `games/mame`.
No ROM is part of this core.

## Controls

A 4-way stick for each player. Start 1P, Start 2P, Coin 1, Coin 2 and Pause are separate buttons. The board has one coin switch,
both coin buttons work it, and each press gives one pulse of 60 ms however long the button is held. MAME lists no service switch, tilt switch or coin
lockout. The six inputs MAME lists as unknown are switches in the DIP menu.

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees. The board has no switch for it.
* CRT Position, and Pause. A pause lasts for whole pictures and stops the video chip's timers and copy commands too, so the game goes on
  exactly where it was.

## The board

No schematic is known; the parts are those in MAME.

| | this core | source |
|---|---|---|
| Processor | Z80, 21.47727 / 6 = 3.58 MHz | MAME |
| Video chip | V9958 with 128 KB, written for this core and the Super Free Kick core | chip manual, timing of the memory accesses as measured by the openMSX project |
| Sound chip | YM2413 (UM3567), 3.58 MHz | MAME |
| Memory map | slots of an MSX2+ computer (Puzzle Star), four pairs of registers (the others) | MAME and the programs |
| Picture | 1368 clocks x 262 lines, 256 x 212 visible, 15.700 kHz, 59.92 Hz, not interlaced | registers set by the program |

## Differences from MAME 0.276

* Puzzle Star, slot 0-1, 8000-BFFF: the upper half of the first program chip, with the music data. MAME has memory there, so the music
  never ends and MAME has to patch a wait loop out of the program. This core runs the program as it is.
* Sideways scrolling (registers 25 to 27) works in the picture modes with 256 colours and more. Sexy Boom uses it, MAME ignores it there.
* Sprites take their colours from the palette in the YJK modes, as the chip manual says. MAME uses the fixed colours of SCREEN 8.
* Blue in the YJK modes is rounded as measured on real chips, (5Y - 2J - K + 2) / 4. MAME leaves out the + 2.
* The video memory is shared between the picture, the sprites, the processor and the copy commands as on the chip, so copy commands take as
  long as on the chip. MAME runs them in blocks at a fixed speed.
* The picture is drawn dot by dot while the program runs. MAME draws a whole line at its start.
* Empty addresses read FF. MAME gives 00.
* Not built, because no program here uses them: the LINE and SRCH commands and the text modes.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, `rtl/opll` (IKAOPLL) is by Raki (Sehyeon Kim), BSD 2-clause, see its LICENSE.
`sys` is the MiSTer framework.
