# Joyful Road / Munch Mobile

SNK, 1983. An arcade core for MiSTer FPGA.

Drive with the stick and grab food along the road with the car's long arm.

<img src="screenshot.png" alt="Joyful Road / Munch Mobile" width="336" height="448">

Munch Mobile. A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Joyful Road / Munch Mobile" width="336" height="448">

Joyful Road. A MiSTer screenshot, taken during the demo.

## Versions

| Game | MAME set |
| --- | --- |
| Joyful Road (Japan) | `joyfulr` |
| Munch Mobile (US, Centuri) | `mnchmobl` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Drive | 8-way stick |
| Arm to the left | Y |
| Arm to the right | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Both games ran on a cabinet with a 15 kHz CRT at 15.83 kHz and 60.39 Hz: coin, start, driving, the arm and long pauses. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- V Position +3 to +7 starts the vertical sync a few lines before the picture ends.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/snk/munchmo.cpp` | memory map, picture, switches | Phil Stroffolino | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Munch Mobile service manual, Centuri, part number 011-4641: schematics of both boards. The picture timing, scan direction, interrupts, memory pages and sprite colours follow it.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added: volume levels from Matthew Westcott's public domain measurement of the chip
* `rtl/pll`: from the MiSTer NES core, with another frequency

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
