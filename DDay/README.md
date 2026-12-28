# D-Day (Jaleco)

Jaleco, 1984. An arcade core for MiSTer FPGA.

Move the sights with the stick and sink the fleet before it reaches you. This is Jaleco's D-Day, not the Olympia / Centuri game of the same name.

<img src="screenshot.png" alt="D-Day (Jaleco)" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| D-Day (Jaleco, set 1) | `ddayjlc` |
| D-Day (Jaleco, set 2) | `ddayjlca` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Set 1 ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.19 Hz: title, demo, play, both coin slots, pause and flip. Set 2 has only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect: the music can go silent and the coin sound cuts off.

**In this core:**

- The sound program was followed step by step. It reads a command and clears it in a second step, so **a command that comes in between is lost in the original program too.** The core keeps this behaviour.

**Still a guess or not solved:**

- The clocks of the sound chips and their volume steps follow MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The exact picture rate of the board is not known. 59.19 Hz is worked out from its crystal.
- A sound effect is missing now and then. The original program loses it too.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/jaleco/dday.cpp` | memory map, picture, protection answers, clocks | Pierpaolo Prazzoli, Tomasz Slanina, Angelo Salese | BSD-3-Clause |
| `src/devices/sound/ay8910.cpp` | volume levels of the AY-3-8910 | Couriersud | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Data sheet of the Intel 8257 DMA controller

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added: volume levels from Matthew Westcott's public domain measurement of the chip
* `rtl/pll`: from the MiSTer NES core, with another frequency

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
