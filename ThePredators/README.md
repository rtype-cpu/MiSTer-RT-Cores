# The Predators

Williams / Q Video System, 1986. An arcade core for MiSTer FPGA.

A space shooter by Williams for four players on four monitors, a prototype.

<img src="screenshot.png" alt="The Predators" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| The Predators (prototype) | `predtors` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 49-way stick |
| Fire | A |
| Pod | B |
| Thrust | X |
| Left Coin | Select |
| Pause (added) | L |
| Center Coin, Right Coin, Slam, Advance | not set, choose your own buttons |

## Settings

- **Player shown**: 1 Hawk, 2 Falcon, 3 Eagle, 4 Condor.
- **Controller 1 plays**: Player shown, Player 1.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect. It draws the lines with a simplified routine that its own source calls inaccurate.

**In this core:**

- **Lines:** a newer version of MAME, from November 2026, replaced that routine. Two PROMs of the board, with sine and cosine tables, set how fast each line moves across and down. That is Peter Wilhelmsen's work in MAME, and the core uses the same method with the board's PROMs.
- **Speech:** its low pass filter follows the schematic of Williams' System 11, a related board with the same sound section. MAME does not model it.

**Still a guess or not solved:**

- It was compared with that version of MAME only, on the game's test pages. Whether every line matches a real machine is not proven. The newer MAME still marks the graphics as imperfect.
- The speed of the drawing circuit is an estimate, as in MAME, and the meaning of some control bits is not certain.
- The schematic of the game's own sound board is not known.

This core builds on the work of the MAME authors named below.

## Known issues

- The menu picks which of the four players' screens is shown.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/williams/predators.cpp` | board description | Angelo Salese, David Haywood, Philip Bennett, Peter Wilhelmsen | BSD-3-Clause |
| `src/devices/sound/hc55516.cpp` | sound | Aaron Giles, Jonathan Gevaryahu | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Road Kings Instruction Manual, Williams (related board): [System 11 processor board, drawing 16-8947 revision C, sheet 3](https://arcarc.xmission.com/Pinball/Williams/Road%20Kings/Manuals/Road%20Kings%20Instruction%20Manual.pdf), filter of the speech

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
