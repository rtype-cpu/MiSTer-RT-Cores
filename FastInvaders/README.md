# Fast Invaders

Fiberglass, 1979. An arcade core for MiSTer FPGA.

An invaders game on two versions of a character board. MAME lists it as not working and draws only the characters. The rest is rebuilt from the original drawings.

<img src="screenshot.png" alt="Fast Invaders" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Fast Invaders (6845 version) | `fi6845` |
| Fast Invaders (8275 version) | `fi8275` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Tilt | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Narrow Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Game Speed**: Original, Smooth (faster).
- **Picture Rate**: 55 Hz, Original 50 Hz.
- **Shot Speed (guess)**: Normal, Slow, Fast, Very Fast.
- **CRT H Position and CRT V Position** (added) move the picture on a CRT.

## Tested

Both versions ran on a cabinet with a 15 kHz CRT. 2 to 3 lines were cut at the far left.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks both versions as *not working*, without sound. It draws the letters and invaders only: no cannon, no shots of the player, no shields, no collisions.

**In this core:**

- **Everything missing was built from the original drawings** of the board: the cannon, its shots, the shields, the collisions and the sound board.
- **ROM order:** three ROMs of the 6845 version sit in the wrong order in MAME. Only in the order used here does the program run on from one ROM into the next.
- **One small PROM** draws the lines, shields and cannon. MAME has its four outputs in reverse order.

**Still a guess or not solved:**

- No real machine or video was found to compare with. The speed of the player's shot, one part of the cannon, the volumes and a few sound parts are guesses.

This core builds on the work of the MAME authors named below.

## Known issues

- No real machine or video was at hand to compare with. The speed of the shots is a guess and can be set in the menu.
- The original picture rate is 50 Hz. The menu's default is 55 Hz.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/fastinvaders.cpp` | board description | David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Schematics of the board, Fiberglass
* Intel 8275 data sheet

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
