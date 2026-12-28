# Mahjong Satsujin Jiken / Telephone Mahjong

Nichibutsu, 1988. An arcade core for MiSTer FPGA.

Two mahjong games by Nichibutsu, one of them with a murder mystery around it. The text is Japanese. An SDRAM module is needed.

<img src="screenshot.png" alt="Mahjong Satsujin Jiken / Telephone Mahjong" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Mahjong Satsujin Jiken / Telephone Mahjong" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Mahjong Satsujin Jiken (Japan 881017) | `msjiken` |
| Telephone Mahjong (Japan 890111) | `telmahjn` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Button 1 / Tile | A |
| Button 2 | B |
| Pon | X |
| Chi | Y |
| Kan | L |
| Reach | R |
| Ron | R2 |
| Start, 1 player | Start |
| Coin | Select |
| Start, 2 players | L2 |
| Pause (added) | R3 |
| Service, Test, Credit Clear, Memory Reset, Analyzer | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Narrow Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Blitter Speed** (added): Normal, Fast.
- **Test Switch**: Off, On.
- **Credit Clear**
- **Memory Reset**
- **Analyzer**
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Both games ran on a cabinet with a 15 kHz CRT without a fault.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The speed at which the board draws pictures is not known. MAME's is used, a faster one is in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/nichibutsu/nbmj8891.cpp` | board description | Takahiro Nogi | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jtopl`: YM3526 and YM3812 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nuke.YKT and Andete

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
