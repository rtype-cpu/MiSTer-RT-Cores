# Panic Road

Seibu Kaihatsu (Taito license), 1986. An arcade core for MiSTer FPGA.

A pinball game on a scrolling road, by Seibu Kaihatsu. MAME lists it as not working, because there the ball goes through walls and flippers. In this core it doesn't. An SDRAM module is needed.

<img src="screenshot.png" alt="Panic Road" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Panic Road (Germany) | `panicrg` |
| Panic Road (Japan) | `panicr` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Left Flipper | A |
| Right Flipper | B |
| Left Shake | X |
| Right Shake | Y |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks this pinball game as *not working*, because the ball can go through walls and flippers. The graphics are marked as imperfect.

**In this core:**

- **The walls:** the program reads the dots around the ball and compares them with a ring of the ball's size. MAME hands over the four dots of each byte in the opposite order, so the ring never fits. The rings in the program only make a circle the other way round, and that is how this core gives the dots. It also shifts them by four dots, to match the picture of the ball.

**Still a guess or not solved:**

- This was worked out from the program and the picture data, not measured on a board.

This core builds on the work of the MAME authors named below.

## Known issues

- The exact line rate of the board is not known. A note says 15.32 kHz, the core has 15.31.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/seibu/panicr.cpp` | board description | David Haywood | BSD-3-Clause |
| `src/devices/cpu/nec/necinstr.hxx` | processor | Bryan McPhail | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Photos of the board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt51`: YM2151 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen and Nuke.YKT
* The 8086 processor is built on z8086 by nand2mario, Apache License 2.0, changed for this core, see the files and [the licence](licenses/Apache-2.0-z8086.txt). It runs Intel's original microcode (`rtl/ucode8086.hex`), as z8086 does. As z8086's author points out, the copyright status of that microcode is open.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
