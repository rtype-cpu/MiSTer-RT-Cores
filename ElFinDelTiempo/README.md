# El Fin Del Tiempo

Niemer, 1981. An arcade core for MiSTer FPGA.

A shooter from Spain.

<img src="screenshot.png" alt="El Fin Del Tiempo" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| El Fin Del Tiempo | `efdt` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Laser | B |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin 1 | Select |
| Coin 2 | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect. The stars and the blue sky are missing there.

**In this core:**

- **Stars and sky** were added from photos of the screen and a video of a real board.
- **Shots** are dashes of four dots, as in the video.
- **Sound commands** no longer get lost. In MAME a few are, and music then plays on or does not start.

**Still a guess or not solved:**

- No schematic is known. The brightness and the exact pattern of the stars and the sky are fitted to the photos and the video.

This core builds on the work of the MAME authors named below.

## Known issues

- Two players use the same controls in turn.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/efdt.cpp` | board description | ElSemi, Roberto Fresca. | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Photos of the board and its screen, and a video of a real board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
