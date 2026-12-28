# Championship Bowling

Seta / Romstar, 1989. An arcade core for MiSTer FPGA.

Bowling with a trackball for one to four players, who take turns.

<img src="screenshot.png" alt="Championship Bowling" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Championship Bowling | `champbwl` |
| Championship Bowling (location test) | `champbwla` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Hook Left | A |
| Hook Right | B |
| Player Change | X |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | Y |
| Pause (added) | L |

## Settings

- **Screen** (Reverse), the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Stick Speed**: Normal, Slow, Fast, Fastest.
- **Trackball Speed**: 1x, 1/2x, 2x, 4x.
- **Pause in this menu**: On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. With Shorter Picture on, the whole ball was visible.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- Built for a trackball. A stick works, and its speed can be set in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/seta/champbwl.cpp` | board description | Pierpaolo Prazzoli | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Championship Bowling operator's manual

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
