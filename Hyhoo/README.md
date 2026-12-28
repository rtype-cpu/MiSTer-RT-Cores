# Hayaoshi Taisen Quiz Hyhoo 1 and 2

Nichibutsu, 1987. An arcade core for MiSTer FPGA.

Japanese quiz games for one to four players at the same time.

<img src="screenshot.png" alt="Hayaoshi Taisen Quiz Hyhoo 1 and 2" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Hayaoshi Taisen Quiz Hyhoo (Japan) | `hyhoo` |
| Hayaoshi Taisen Quiz Hyhoo 2 (Japan) | `hyhoo2` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| A | A |
| B | B |
| C | X |
| Start | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | L |
| Pause (added) | Y |
| Service, Test, Memory Reset | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Blitter Speed** (added): Normal, Fast.
- **Test Switch**: Off, On.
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
| `src/mame/nichibutsu/hyhoo.cpp` | board description | Takahiro Nogi | BSD-3-Clause |
| `src/mame/nichibutsu/nb1413m3.cpp` | board description | Takahiro Nogi | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
