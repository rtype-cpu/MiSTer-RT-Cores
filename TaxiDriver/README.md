# Taxi Driver

Graphic Techno, 1984. An arcade core for MiSTer FPGA.

Pick up passengers and take them through a city full of traffic.

<img src="screenshot.png" alt="Taxi Driver" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Taxi Driver | `taxidriv` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Drive | 4-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in 6% or 12% less time per line, for tubes that hide its edges. Try 12% with H Position -6 if rows are cut off.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.
- **Freeze Protection** (added, on by default) avoids a rare lock-up of the original program.

## Tested

Ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 59.19 Hz for 22 minutes: coin, start, driving, crashes and the end of a game.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect. A whole layer is missing there: the police cars and the other traffic. The radar and the large vehicles are drawn with too few colours.

**In this core:**

- **Traffic:** the program fills a map for it, and two ROMs that MAME does not use hold the pictures. The core draws them.
- **Radar, ambulance and trucks** have all their colours and lines.

**Still a guess or not solved:**

- This was read from the program. No photo or film of a real machine was found to check it, and which object covers which is a guess.

This core builds on the work of the MAME authors named below.

## Known issues

- The traffic layer, which MAME leaves out, is worked out from the program. It was not checked against a real board.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/taxidriv.cpp` | memory map, inputs, clocks | Nicola Salmoria | BSD-3-Clause |
| `src/devices/sound/ay8910.cpp` | volume levels of the AY-3-8910 | Couriersud | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of this board were found. The traffic layer and the 4-bit objects were worked out from the game's own program, see [docs](docs).

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changed: 16 envelope levels and MAME's volume curve, marked in the files
* `rtl/pll`: from the MiSTer NES core, with other frequencies

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
