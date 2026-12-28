# Super Pinball Action

Tecmo, 1991. An arcade core for MiSTer FPGA.

Tecmo's follow-up to Pinball Action, with pin-up pictures as a prize. An SDRAM module is needed.

<img src="screenshot.png" alt="Super Pinball Action" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Super Pinball Action (Japan) | `spbactnj` |
| Super Pinball Action (US) | `spbactn` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Left Flipper | Y |
| Right Flipper | A |
| Shot/Shake L | X |
| Shot/Shake R | B |
| Start 1-4P | Start |
| Coin 1 | Select |
| Coin 2 | R |
| Service | L |
| Pause (added) | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Picture shakes too**: On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect. Some mixes of picture layers show random dots there.

**In this core:**

- **Those mixes** follow one fixed rule here, so there are no random dots.
- **Shaking the table** moves the picture, as the program asks for. MAME leaves this out.

**Still a guess or not solved:**

- The rule for the mixes and the size of the shake are guesses.

This core builds on the work of the MAME authors named below.

## Known issues

- The picture shakes when the table is nudged, as the program asks for. MAME leaves this out, and it can be switched off.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/tecmo/spbactn.cpp` | board description | David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jtopl`: YM3526 and YM3812 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nuke.YKT and Andete

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
