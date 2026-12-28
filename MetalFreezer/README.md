# Metal Freezer

Seibu Kaihatsu, 1989. An arcade core for MiSTer FPGA.

A maze action game by Seibu Kaihatsu, the makers of Raiden: freeze the robots before they get you.

<img src="screenshot.png" alt="Metal Freezer" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Metal Freezer (Japan) | `metlfrzr` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Coin 2 | X |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on two cabinets with 15 kHz CRTs: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The size of the whole picture is taken from Raiden's board and not measured on this one.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/seibu/metlfrzr.cpp` | board description | Angelo Salese | BSD-3-Clause |
| `src/mame/seibu/t5182.cpp` | board description | Jonathan Gevaryahu | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt51`: YM2151 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen and Nuke.YKT

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
