# Parallel Turn

Jaleco, 1984. An arcade core for MiSTer FPGA.

A skiing game: race down the slope, jump, and stay clear of trees and other skiers.

<img src="screenshot.png" alt="Parallel Turn" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Parallel Turn | `pturn` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Steer | 8-way stick |
| Run | A or X |
| Jump | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.19 Hz. A whole game was played with the build before this one. This build, which corrects the volume of fading notes, had a check of title, demo and flip.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours as imperfect. The game plays there.

**In this core:**

- **Snow:** the program asks for background colour set 1, and MAME shows set 25 instead. The core does the same. Set 1 itself would put yellow specks in the snow, while Jaleco's own flyer shows even snow.

**Still a guess or not solved:**

- Why the board shows another colour set is not known, there is no schematic.
- The exact shades have not been checked against a real board.

This core builds on the work of the MAME authors named below.

## Known issues

- The exact picture rate of the board is not known. 59.19 Hz is an assumption.
- The protection chip gives the fixed answers that the program needs.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/jaleco/pturn.cpp` | memory map, picture, protection answers | Tomasz Slanina, Tatsuyuki Satoh | BSD-3-Clause |
| `src/devices/sound/ay8910.cpp` | volume levels of the AY-3-8910 | Couriersud | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Jaleco's flyer: its photos were used to check the colour of the snow

No schematics or manual of this board were found.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, changed: volume levels from Matthew Westcott's public domain measurement of the chip, for 1 kOhm loads (the board's aren't known), and envelope restart
* `rtl/pll`: from the MiSTer NES core, with another frequency

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
