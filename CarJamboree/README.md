# Car Jamboree

Omori Electric Co., Ltd., 1983. An arcade core for MiSTer FPGA.

Drive around an arena, push the other cars and pick up what they lose.

<img src="screenshot.png" alt="Car Jamboree" width="336" height="448">

A MiSTer screenshot of the demo.

## Versions

| Game | MAME set |
| --- | --- |
| Car Jamboree | `carjmbre` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Speed | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin A | Select |
| Pause (added) | L |
| Coin B, Service | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT at 16.00 kHz and 60.61 Hz: coins, start, steering and pause were fine. Cars stay whole on the ramps and go under the score panel. Two players and Flip Screen have not been tried on a cabinet with this build.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours and the graphics as imperfect. Its notes say that the colours are probably wrong.

**In this core:**

- **Order of the moving objects:** the first builds of this core drew them in the wrong order, so a part of the player's car could vanish on a ramp. Now the order is that of MAME since version 0.287, and the score panel is in front of the cars.
- **Colours** are plain sums of the three colour resistors. MAME stretches them, which makes the half bright colours darker.

**Still a guess or not solved:**

- The colours come from the board's PROMs, with the resistor values of Popper, a related board. Whether they are right was not looked into. No picture of a real board was found, and a photo of one would help.
- How the board puts the score panel in front is not known.
- The first two letters of the title, which MAME doubts, are as in MAME. That was not looked into either.

This core builds on the work of the MAME authors named below.

## Known issues

- MAME's notes doubt the colours. The core follows MAME.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/omori/carjmbre.cpp` | board description | hap | BSD-3-Clause |
| `src/mame/omori/popper.cpp` | board description | Dirk Best | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
