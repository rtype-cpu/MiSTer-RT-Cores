# Himeshikibu / Android

Hi-Soft / Nasco, 1989. An arcade core for MiSTer FPGA.

A Japanese adventure of 1989 and the unreleased shooter Android on the same board. An SDRAM module is needed.

<img src="screenshot.png" alt="Himeshikibu / Android" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Android (prototype, early build) | `androidpo` |
| Android (prototype, later build) | `androidp` |
| Himeshikibu (Japan) | `himesiki` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Button 3 | X |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Himeshikibu and the later build of Android ran on a cabinet with a 15 kHz CRT, and nothing was cut off. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- In Android some notes are wrong. That is the original program.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/nasco/himesiki.cpp` | board description | Uki, David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
