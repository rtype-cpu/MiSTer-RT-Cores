# Space Guerrilla

Omori Electric Co., Ltd., 1979. An arcade core for MiSTer FPGA.

Omori's space shooter with scenery and colours, rare for 1979.

<img src="screenshot.png" alt="Space Guerrilla" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Space Guerrilla | `spaceg` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Player 2** (added): Cocktail, Upright.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. On one 15 kHz tube turned clockwise, the picture fitted at H Position -3.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics and the sound as imperfect. Some dots are left behind on the screen, and the sounds are Space Invaders samples.

**In this core:**

- **Drawing:** the chip that mixes new dots with old ones has all its functions here. The pictures are the same as in MAME.
- **Sound:** the core makes its own sounds, in the manner of the parts on the board. When each one starts and stops follows the program.

**Still a guess or not solved:**

- **How the sounds should sound is not known.** No drawing of the sound boards and no recording was found. Either would be very welcome.

This core builds on the work of the MAME authors named below.

## Known issues

- The sound is an approximation.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/omori/spaceg.cpp` | board description | Jarek Burczynski, Tomasz Slanina | GPL-2.0-or-later |
| `src/devices/sound/sn76477.cpp` | sound | Zsolt Vasvari | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
