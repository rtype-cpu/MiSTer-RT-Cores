# Mahjong Block Jongbou 1 and 2

SNK, 1987. An arcade core for MiSTer FPGA.

Break blocks to collect mahjong tiles, then win the hand. The game is for adults only. The switch Show Girls turns the pictures off in the first game, and the game files start with it off.

<img src="screenshot.png" alt="Mahjong Block Jongbou 1 and 2" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Mahjong Block Jongbou 1 and 2" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Mahjong Block Jongbou (Japan) | `jongbou` |
| Mahjong Block Jongbou 2 (Japan) | `jongbou2` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Shot | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pad Speed**: 4, 6, 8, 3.
- **Spinner/Mouse Speed**: 1x, 2x, 4x, 0.5x.
- **Spinner/Mouse Direction**: Normal, Reverse.
- **Player 2 Controls**: Own, Same as Player 1.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Both games ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. On one 15 kHz tube turned clockwise, at 15.63 kHz and 59.19 Hz, the picture was steady and all of it was visible at the default settings. Flip Screen turned the first game exactly over. In Jongbou 2 it decides which player sits at the bottom. Two players have not been tried.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The picture timing and the tempo of the sound follow MAME.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/alpha/alpha68k_n.cpp` | board description | Pierpaolo Prazzoli, Bryan McPhail, Stephane Humbert, Angelo Salese | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
