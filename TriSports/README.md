# Tri-Sports

Bally Midway, 1989. An arcade core for MiSTer FPGA.

Pool, bowling and golf on one cabinet with a trackball, by Bally Midway. An SDRAM module is needed.

<img src="screenshot.png" alt="Tri-Sports" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Tri-Sports | `trisport` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | trackball |
| Start-Set | A |
| Select | B |
| Coin 1 | Select |
| Coin 2 | Start |
| Service Coin | X |
| Tilt | Y |
| Test Switch | L |
| Pause (added) | R |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Interlace**: Original, Off (added).
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Trackball Speed**: 1x, 1/2x, 2x, 4x.
- **Stick Speed**: Normal, Slow, Fast, Fastest.
- **Pause in this menu** (added): On, Off.
- **Service Mode**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Shorter Picture was on.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The board's picture is interlaced. The menu can switch that off, at the cost of the finest detail.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/bally/mcr68.cpp` | board description | Aaron Giles, Bryan McPhail | BSD-3-Clause |
| `src/devices/sound/hc55516.cpp` | sound | Aaron Giles, Jonathan Gevaryahu | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Schematics of the same board type (Pigskin 621AD)
* 6840 timer data sheet

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jt51`: YM2151 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen and Nuke.YKT
* `rtl/mc6809is.v`: 6809 by Greg Miller, BSD licence, see [mc6809_LICENSE.md](rtl/mc6809_LICENSE.md)

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
