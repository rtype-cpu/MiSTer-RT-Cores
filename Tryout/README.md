# Pro Baseball Skill Tryout

Data East Corporation, 1985. An arcade core for MiSTer FPGA.

Data East's baseball test in batting, pitching and fielding.

<img src="screenshot.png" alt="Pro Baseball Skill Tryout" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Pro Baseball Skill Tryout (Japan) | `tryout` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin 1 | Select |
| Coin 2 | R |
| Service | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **CRT H Position and CRT V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The picture rate and the tempo of the music are taken from Data East's sister boards. MAME's are different.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/tryout.cpp` | board description | Pierpaolo Prazzoli, Bryan McPhail | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* B-Wings schematics, Data East: picture and sound timing of the sister board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)
* `rtl/t65`: 6502 by Daniel Wallner, Mike Johnson (MikeJ), Wolfgang Scherr (WoS) and Morten Leikvoll, with fixes by ehenciak, foft, ost and SzGy, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
