# Field Combat

Jaleco, 1985. An arcade core for MiSTer FPGA.

Lead an army over the battlefield and turn the enemy's soldiers to your side.

<img src="screenshot.png" alt="Field Combat" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Field Combat | `fcombat` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Army | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Line Rate**: 15.7 kHz, 14.9 kHz (board).
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on two cabinets with 15 kHz CRTs: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The menu's default line rate is 15.7 kHz. The board's own is 14.9 kHz.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/jaleco/fcombat.cpp` | board description | David Haywood, Tomasz Slanina | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
