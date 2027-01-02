# Sky Fox / Exerizer

Jaleco (Nichibutsu USA license), 1987. An arcade core for MiSTer FPGA.

Jaleco's space shooter in front of a star field that rushes past. An SDRAM module is needed.

<img src="screenshot.png" alt="Sky Fox / Exerizer" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Exerizer (Japan) | `exerizer` |
| Exerizer (bootleg) | `exerizerb` |
| Sky Fox | `skyfox` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2 | X |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Sky Fox and Exerizer ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The bootleg has only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The picture timing fits a measured rate of 62.65 Hz, but the number of lines is a guess.
- The balance of effects and music is not proven. It follows the schematics of two related Jaleco boards, which differs from MAME: the square wave voices are about 10 dB weaker. No schematic of Sky Fox itself is known.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/jaleco/skyfox.cpp` | board description | Luca Elia | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Argus, Jaleco 1986 (related board): [schematic drawn by JOTEGO](https://github.com/jotego/jtcores/tree/master/cores/argus/sch/argus), level of the square wave voices
* Psychic 5, Jaleco 1987 (related board): [schematic redrawn by ika-musume](https://github.com/ika-musume/ikacore_Psychic5/blob/main/resources/Psychic5_CPU.pdf), level of the square wave voices

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
