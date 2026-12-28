# Mighty Guy

Nichibutsu, 1986. An arcade core for MiSTer FPGA.

A run and gun game by Nichibutsu.

<img src="screenshot.png" alt="Mighty Guy" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Mighty Guy | `mightguy` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2, Service Coin, Test | not set, choose your own buttons |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. A Nichibutsu chip that plays the music is only partly understood.

**In this core:**

- **That chip** is built into the core: it decodes the data, keeps the tempo and plays the samples. How it works was found by others, from the game programs.

**Still a guess or not solved:**

- The tempo and the speed of the samples are estimates, not measured on a board.

This core builds on the work of the MAME authors named below.

## Known issues

- The picture rate is taken from the sister board Galivan.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/nichibutsu/cop01.cpp` | board description | Carlos A. Lozano | BSD-3-Clause |
| `src/mame/nichibutsu/nb1412m2.cpp` | board description | Angelo Salese | LGPL-2.1-or-later |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jtopl`: YM3526 and YM3812 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nuke.YKT and Andete

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
