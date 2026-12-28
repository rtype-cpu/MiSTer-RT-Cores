# Flipper Jack

Jackson Co., Ltd., 1983. An arcade core for MiSTer FPGA.

A video pinball by Jackson.

<img src="screenshot.png" alt="Flipper Jack" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Flipper Jack | `flipjack` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Left Flipper | A |
| Right Flipper | B |
| Shoot | X |
| Shake | Y |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Stick = Shoot and Shake**: On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours as imperfect. It loads one colour PROM without using it.

**In this core:**

- **That PROM** is used here. It gives the letters FLIPPER in the title a plain red shadow. In the game itself nothing changes.
- **Shaking the table** moves the picture, as the program asks for. MAME leaves this out.

**Still a guess or not solved:**

- The use of the PROM is a conclusion from its data and has not been checked on a board.

This core builds on the work of the MAME authors named below.

## Known issues

- The clocks are MAME's. Nobody has measured them on a board.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/flipjack.cpp` | board description | Angelo Salese, hap, AJR | BSD-3-Clause |
| `src/devices/sound/ay8910.cpp` | sound | Couriersud | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
