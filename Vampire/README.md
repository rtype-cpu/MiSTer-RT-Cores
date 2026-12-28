# Vampire

Entertainment Enterprises, Ltd., 1983. An arcade core for MiSTer FPGA.

Hunt people in a town as a vampire and hide from them. Perhaps a prototype.

<img src="screenshot.png" alt="Vampire" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Vampire (prototype?) | `vampire` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Hide | A |
| Hide 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | X |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics, the colours and the sound as imperfect. The notes of the music have random lengths there.

**In this core:**

- **Music:** the program waits for one of two timers in a row. MAME gives it the first one. With the second one every note has its right length.
- **Drawing** takes time, as on a real chip. In MAME it is done at once.

**Still a guess or not solved:**

- The speed of the drawing chip, the number of lines and the mix of the sound channels are estimates. No schematic was found.

This core builds on the work of the MAME authors named below.

## Known issues

- Hiding can make the church vanish from the town and stop the game for a moment. That is the original program.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/vampire.cpp` | board description | Tomasz Slanina | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/mc6809is.v`: 6809 by Greg Miller, BSD licence, see [mc6809_LICENSE.md](rtl/mc6809_LICENSE.md)
* `rtl/T65`: 6502 by Daniel Wallner, Mike Johnson (MikeJ), Wolfgang Scherr (WoS) and Morten Leikvoll, with fixes by ehenciak, foft, ost and SzGy, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
