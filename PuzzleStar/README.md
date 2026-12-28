# Puzzle Star / Sexy Boom

Sang Ho Soft, 1991. An arcade core for MiSTer FPGA.

Two puzzle games from Korea on a board close to an MSX computer. The game is for adults only.

<img src="screenshot.png" alt="Puzzle Star / Sexy Boom" width="336" height="448">

Drawn by the core in simulation.

## Versions

| Game | MAME set |
| --- | --- |
| Puzzle Star (Sang Ho Soft) | `pzlestar` |
| Sexy Boom | `sexyboom` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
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

Ran on a cabinet with a 15 kHz CRT without a fault. Part of the bottom frame was cut.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours and the sound of **Puzzle Star** as imperfect. The title has wrong colours, and MAME has to change the program, because it hangs. The other games have no such mark.

**In this core:**

- **The hang:** half of a program ROM with the music data is missing from MAME's memory map, so the music never ends and the program waits forever. With it the program runs unchanged.
- **Colours:** the video chip's manual says where moving objects take their colours from in this picture mode. The core follows the manual.

**Still a guess or not solved:**

- No schematic is known.

This core builds on the work of the MAME authors named below.

## Known issues

- Coins are counted once for each press, however long the button is held.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/msx/sangho.cpp` | board description | David Haywood, Tomasz Slanina, Mariusz Wojcieszek | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* V9958 and YM2413 chip manuals

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/opll`: IKAOPLL, a YM2413 by Raki, BSD licence
* `rtl/vdp_slots.sv`: memory timing of the video chip as measured by the [openMSX](https://openmsx.org) project

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
