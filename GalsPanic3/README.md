# Gals Panic 3

Kaneko, 1995. An arcade core for MiSTer FPGA.

Kaneko's third game about uncovering pictures by drawing lines. The game is for adults only. An SDRAM module of 32 MB or more is needed.

<img src="screenshot.png" alt="Gals Panic 3" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Gals Panic 3 (Euro) | `galpani3` |
| Gals Panic 3 (Hong Kong) | `galpani3hk` |
| Gals Panic 3 (Japan) | `galpani3j` |
| Gals Panic 3 (Korea) | `galpani3k` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2 | X |
| Service Coin, Test, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **H Position and V Position** (added) move the picture on a CRT.
- The settings of the test mode and the scores are saved when the menu is opened.

## Tested

The Euro version ran on a cabinet with a 15 kHz CRT turned clockwise: the test menu, settings that are kept after a reload, the Test button, coin, start and the first stage were fine. Two players and a monitor turned the other way have not been tried. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect.

**In this core:**

- **Pictures** are unpacked with the size the program gives, including a smaller one that MAME never draws.
- **Flip Screen** turns the backgrounds too.

**Still a guess or not solved:**

- The order and mixing of the layers are MAME's.

This core builds on the work of the MAME authors named below.

## Known issues

- The program of the protection chip was never read out. The core answers its commands as MAME describes them, with the decoding table from MAME: 256 numbers in `rtl/toybox.hex`.
- The speed at which the board unpacks pictures is not known.
- The moment of the game's interrupts is not known from the board. The core's and MAME's are guesses. When colours fade, the last few lines at one edge may change one picture early.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/kaneko/galpani3.cpp` | board description | David Haywood, Uki | BSD-3-Clause |
| `src/devices/sound/ymz280b.cpp` | sound | Aaron Giles | BSD-3-Clause |
| `src/mame/kaneko/kaneko_toybox.cpp` | protection chip and its decoding table | David Haywood, Luca Elia, Sebastien Volpe | BSD-3-Clause |
| `src/mame/kaneko/kaneko_grap2.cpp` | picture chips | David Haywood | BSD-3-Clause |
| `src/mame/kaneko/kaneko_rlespr.cpp` | sprites | David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
