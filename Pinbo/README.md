# Pinbo / Lasso

Jaleco, 1984. An arcade core for MiSTer FPGA.

Jaleco's video pinball with a circus on the table, and SNK's western game Lasso on a board of the same family.

<img src="screenshot.png" alt="Pinbo / Lasso" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Pinbo / Lasso" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Lasso | `lasso` |
| Pinbo (bootleg) | `pinbos` |
| Pinbo (set 1) | `pinbo` |
| Pinbo (set 2) | `pinboa` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Left Flipper / Launch | A |
| Right Flipper | B |
| Start, 1 player | Start |
| Coin | Select |
| Start, 2 players | R |
| Coin 2 | L |
| Pause (added) | X |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Pinbo ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 59.19 Hz: coin, start, play, points and a long pause were fine. Lasso ran there at 15.69 kHz and 61.27 Hz: coin, start, moving, throwing the lasso and pause were fine. On another MiSTer the shot was seen too, up, down and to the left. A shot to the right and a hit on an animal have not been seen yet. On one 15 kHz tube turned clockwise, Pinbo fitted at H Position -4.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The line and picture rates have not been measured on a board. They follow from the crystals and the length of the music.
- On the board the game stands still while a coin switch is closed. Here every coin press is a short pulse.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/snk/lasso.cpp` | board description | Phil Stroffolino, Nicola Salmoria, Luca Elia | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Lasso operator's manual

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
