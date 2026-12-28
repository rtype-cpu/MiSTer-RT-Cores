# Parallel Turn

Jaleco, 1984. An arcade core for MiSTer FPGA.

A skiing game: race down the slope, jump, and stay clear of trees and other skiers.

<img src="screenshot.png" alt="Parallel Turn" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Parallel Turn | `pturn` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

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

## Known issues

- The exact picture rate of the board is not known. 59.19 Hz is an assumption.
- The protection chip gives the fixed answers that the program needs.

## Credits and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, changed: the chip's own 16 volume levels (for
  1 kOhm loads, the board's aren't known) and envelope restart
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
