# Joinem / Uncle Poo / Super Triv / Lover Boy

Global Corporation, 1983. An arcade core for MiSTer FPGA.

Four games on a board that came out of Jack the Giantkiller: two maze games, a jumping game and a quiz.

<img src="screenshot.png" alt="Joinem / Uncle Poo / Super Triv / Lover Boy" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Joinem / Uncle Poo / Super Triv / Lover Boy" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_3.png" alt="Joinem / Uncle Poo / Super Triv / Lover Boy" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Joinem | `joinem` |
| Lover Boy | `loverboy` |
| Super Triv (English Questions) | `striv` |
| Super Triv (French Questions) | `strivf` |
| Uncle Poo | `unclepoo` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Button 3, Button 4 (Super Triv) | not set, choose your own buttons |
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

Joinem, Uncle Poo and Super Triv ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 59.19 Hz: coins, start and play were fine. Lover Boy has only been checked for its picture rate and title, with an earlier build.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of **Super Triv** as imperfect: notes hang for seconds. The other games have no such mark.

**In this core:**

- **Hanging notes:** the sound program waits for a timer. MAME gives it a bit of the last command instead. Here it gets a real timer line, and the notes end.

**Still a guess or not solved:**

- Which timer line the board uses was worked out from the tunes. There is no schematic of the changed board.

This core builds on the work of the MAME authors named below.

## Known issues

- The colours of Super Triv differ slightly from MAME's, because the core uses the resistor values instead of even steps.
- The speed of the music follows MAME's estimate.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/cinematronics/jack.cpp` | board description | Brad Oliver | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Jack the Giantkiller schematics: clocks, picture timing and sound. No drawing of the changed board is known.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
