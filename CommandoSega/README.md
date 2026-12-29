# Commando (Sega)

Sega, 1983. An arcade core for MiSTer FPGA.

Aim at the planes and soldiers that attack you. It is not the Commando of Capcom.

<img src="screenshot.png" alt="Commando (Sega)" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Commando (Sega) | `commsega` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Fire 1 | A |
| Fire 2 | B |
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

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect: the music stops with the first soldier you shoot.

**In this core:**

- **That is what the program does,** also on a circuit that follows the board's schematic. The music starts again later, so nothing was changed.
- **Drawing order:** which object covers which, and the lines they start on, follow the schematic and differ a little from MAME.

**Still a guess or not solved:**

- It has not been compared with a recording of a real machine.

This core builds on the work of the MAME authors named below.

## Known issues

- The switch for the price of a coin also sets the bonus life. The original program does that itself.
- The place of the picture on the screen is a guess: the sync position was chosen so that the picture is in the middle.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/namco/rallyx.cpp` | board description | Nicola Salmoria | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Loco-Motion service manual, Centuri: full schematic of the board this game also runs on

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
