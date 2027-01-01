# Wiping / Rug Rats / Fire Battle

Nichibutsu, 1982. An arcade core for MiSTer FPGA.

Clean the house with a vacuum cleaner before the bugs undo it. Two more games run on the boards that followed.

<img src="screenshot.png" alt="Wiping / Rug Rats / Fire Battle" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Alone Shettle Crew | `shettle` |
| Fire Battle | `firebatl` |
| Rug Rats | `rugrats` |
| Wiping | `wiping` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Fire | A |
| Start, 1 player | R |
| Start, 2 players | Select |
| Coin | L |
| Pause (added) | X |
| Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Wiping, Rug Rats and Alone Shettle Crew ran on a cabinet with a 15 kHz CRT: coins, start and play were fine. Fire Battle has only run in simulation. On one 15 kHz tube turned clockwise, V Position 4 showed the last column of Wiping. The top text line was off that tube; Shorter Picture showed it with an earlier build.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks **Alone Shettle Crew** and **Fire Battle** as having a protection that is not emulated, and the colours of Fire Battle as imperfect. The other games have no such mark.

**In this core:**

- **Fire Battle** needs one value from an unknown chip to go on after a lost life. The game file gives it, so the program runs unchanged.
- **Background of Fire Battle:** plain grey, as in a recording of a real board.

**Still a guess or not solved:**

- What else the unknown chip does is not known. MAME's notes say that the player's ship should be darker, and it is not darker here either.

This core builds on the work of the MAME authors named below.

## Known issues

- Alone Shettle Crew and Fire Battle read a chip whose contents are not known. The game file supplies the one value Fire Battle needs.
- The schematics cover Wiping and Rug Rats only. Nothing has been compared with a real board, apart from Fire Battle's background.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/nichibutsu/shettle.cpp` | board description | the file names no author | BSD-3-Clause |
| `src/mame/nichibutsu/clshroad.cpp` | board description | Luca Elia | BSD-3-Clause |
| `src/mame/nichibutsu/wiping.cpp` | board description | Allard van der Bas | BSD-3-Clause |
| `src/mame/nichibutsu/wiping_a.cpp` | sound | Allard van der Bas | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Recording of a real Fire Battle board: background
* Rug Rats schematics by Nichibutsu, sheets WP-1 and WP-2: timing, interrupts, sound filter

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
