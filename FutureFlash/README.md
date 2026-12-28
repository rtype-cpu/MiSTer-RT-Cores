# Future Flash / Laser Base

Hoei, 1980. An arcade core for MiSTer FPGA.

Hoei's space shooter with a trackball: fly freely over a planet and shoot the enemies that come down. Laser Base is the version licensed to Amstar.

<img src="screenshot.png" alt="Future Flash / Laser Base" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Future Flash (set 1) | `futflash` |
| Future Flash (set 2) | `futflasha` |
| Laser Base (set 1) | `laserbas` |
| Laser Base (set 2) | `laserbasa` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | Trackball, mouse, analog stick or pad |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | B |
| Coin 1 | Select |
| Coin 2 | X |
| Service Coin | Y |
| Pause (added) | L |

**Starting a game:** after the coin, wait until PUSH BUTTON is on the screen and then press Start. A press before that is lost. MAME does the same.

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Stick Speed**: Normal, Slow, Fast, Fastest.
- **Trackball Speed**: 1x, 1/2x, 2x, 4x.
- **Service Mode** and **Service Test**: the board's own tests. On the board the DIP switches choose the test.
- **CRT H Position and CRT V Position** (added) move the picture on a CRT.

## Tested

Future Flash ran on a cabinet with a 15 kHz CRT at 15.43 kHz and 56.33 Hz: coin, start, moving, fire and pause were fine. Set 2 and Laser Base have only run in simulation. On one 15 kHz tube turned clockwise, the picture fitted at H Position -3.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks these games with imperfect graphics, colours and sound. Its notes say that the interrupt timing was measured on a broken board.

**In this core:**

- **Interrupts and memory:** they follow the schematics. The processor waits for its turn at the picture memory, which MAME leaves out.
- **Sky colour:** the schematics take the backdrop from the other half of the palette. The sky of Laser Base and of Future Flash set 2 is purple here and blue in MAME.
- **Scrolling layer:** a part that wraps round inside a line stays on its row. MAME moves it down one row.
- **Cocktail table:** the second player has their own trackball. MAME has one for both.

**Still a guess or not solved:**

- **Sound:** the timers follow the schematics, but the analogue part is not drawn there. Its mix is MAME's, and the outputs that switch some of the sounds are ignored, as in MAME.
- One interrupt is not in the schematics. It is taken from MAME, and the program needs it.

This core builds on the work of the MAME authors named below.

## Known issues

- The analogue part of the sound is not in the known schematics, so the mix of the voices follows MAME.
- Built for a trackball. Stick, mouse and pad work too, and their speed can be set.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/laserbas.cpp` | board description | Tomasz Slanina, Morten Shearman Kirkegaard, Samuel Neves, Peter Wilhelmsen | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Future Flash service manual, Hoei: schematics on six sheets, switch tables and test list

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
