# Fighting Roller / Roller Aces

Kaneko, 1983. An arcade core for MiSTer FPGA.

A race on roller skates in which you jump over what is in the way and punch your rivals.

<img src="screenshot.png" alt="Fighting Roller / Roller Aces" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Fighting Roller / Roller Aces" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Fighting Roller | `fightrol` |
| Roller Aces (set 1) | `rollace` |
| Roller Aces (set 2) | `rollace2` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Jump | A |
| Punch | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Service | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Stereo Mix**: None, 25%, 50%, 100%.
- **H Position and V Position** (added) move the picture on a CRT.
- **Roller Aces (set 2)** is made for a monitor turned the other way, clockwise. It needs the opposite *Flip Screen* setting of the other two.

## Tested

Fighting Roller and Roller Aces ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 59.19 Hz: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. The program writes to 16 addresses that most likely start analogue sound effects, and these are silent there.

**In this core:**

- The music and all sounds of the three sound chips play. MAME also hides sprites at one position, which made a letter of the title blink. The core shows them.

**Still a guess or not solved:**

- **The analogue effects are missing here too.** Their circuit is not documented and no recording is known.

This core builds on the work of the MAME authors named below.

## Known issues

- The analogue sound effects are missing, as in MAME. No drawing or recording of them was found.
- The number of dots and lines around the picture is assumed. No measurement of a board was found.
- The road stands still until you push the stick up. That is how the game works.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/rollrace.cpp` | board description | Pierpaolo Prazzoli | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
