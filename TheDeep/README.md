# The Deep / Run Deep

Woodplace, 1987. An arcade core for MiSTer FPGA.

Drop depth charges on submarines before their torpedoes reach your ship. An SDRAM module is needed.

<img src="screenshot.png" alt="The Deep / Run Deep" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Run Deep | `rundeep` |
| The Deep (Japan) | `thedeep` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Drop Left | A |
| Drop Right | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2 | X |
| Service | Y |

## Settings

- **H Position and V Position** (added) move the picture on a CRT.
- **Flip Screen** is the board's own switch and turns the picture by 180 degrees.

## Tested

The Deep ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. A few dots were cut at the left and right. The newest build (20270101) ran on a MiSTer over HDMI, not yet on a CRT: Run Deep started 20 times, each time with a clean background, and both games were played. On one 15 kHz tube turned clockwise, about 8 dots were cut at the left.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The picture rate, 57.44 Hz, is taken from Data East's boards with the same chips. It has not been measured on this one.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/thedeep.cpp` | board description | Luca Elia | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)
* `rtl/jt65c02`: 65C02 by Jose Tejada, GPL-3.0
* `rtl/jt8051`: 8051 by Jose Tejada, GPL-3.0

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
