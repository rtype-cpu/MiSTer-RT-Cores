# Galaxy Gunners

Electronic Devices Italy, 1990. An arcade core for MiSTer FPGA.

A shooter from Italy for one or two players at the same time. An SDRAM module is needed.

<img src="screenshot.png" alt="Galaxy Gunners" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Galaxy Gunners | `galaxygn` |
| Galaxy Gunners (1990 year hack) | `galaxygnh` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Shot | A |
| Bomb | B |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin 1 | Select |
| Coin 2 | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Picture Rate**: 59.6 Hz, 57.4 Hz (more border).
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. About one letter stayed cut at the right.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect, without giving a reason.

**In this core:**

- No fault was found, and nothing was repaired. The game's own sound program plays the music chip, as MAME describes the board, and the tempo is within 0.1% of MAME's.

**Still a guess or not solved:**

- No recording of a real board was found, so the pitch, the loudness and the mix are MAME's and not proven.
- The core has a different processor for the sound than the board, set to the speed that gives MAME's tempo.

This core builds on the work of the MAME authors named below.

## Known issues

- In the busiest scenes the game slows down for a moment. The board's slow processor is modelled, MAME's is faster.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/edevices/fantland.cpp` | board description | Luca Elia | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/jt51`: YM2151 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen and Nuke.YKT
* The 8086 processor is built on z8086 by nand2mario, Apache License 2.0, changed for this core, see the files and [the licence](licenses/Apache-2.0-z8086.txt). It runs Intel's original microcode (`rtl/ucode8088.hex`), as z8086 does. As z8086's author points out, the copyright status of that microcode is open.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
