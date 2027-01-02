# Bandit

Data East USA, 1989. An arcade core for MiSTer FPGA.

An armed car race seen from above. A Data East USA prototype that was never sold.

<img src="screenshot.png" alt="Bandit" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Bandit (US prototype) | `bandit` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Bomb | B |
| Start, 1 player | Start |
| Coin 1 | Select |
| Service | R |
| Pause (added) | L |
| Start, 2 players, Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Five loads of five started.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect. Its notes doubt the order of the layers in the ending.

**In this core:**

- **The order of the layers** comes from the board's own priority PROM. MAME has it fixed in the program. No difference was seen in play.
- **Voices:** their filter follows the schematic of Heavy Barrel, a related Data East board with the same sound circuit. MAME does not model it. The difference is small.

**Still a guess or not solved:**

- The ending was never reached, so it is not checked. The black holes in the ground on the right-hand road are in the prototype's own maps.

This core builds on the work of the MAME authors named below.

## Known issues

- The board's protection processor is left out, because the program never talks to it.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/dec0.cpp` | board description | Bryan McPhail | BSD-3-Clause |
| `src/mame/dataeast/decbac06.cpp` | board description | Bryan McPhail, David Haywood | BSD-3-Clause |
| `src/mame/dataeast/decmxc06.cpp` | board description | Bryan McPhail, David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Heavy Barrel manual (related board), [sub board DE-0293-1, drawing LK-10082 sheet 15](https://www.arcade-museum.com/manuals-videogames/H/HeavyBarrel.pdf): filter of the voices
* RoboCop Technical Support Manual (related board), [main board DE-0297](https://www.arcade-museum.com/manuals-videogames/R/Robocop_Technical_Support_Manual.pdf): clocks, colours and processor waits, used as a check

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)
* `rtl/jtopl`: YM3526 and YM3812 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nuke.YKT and Andete

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
