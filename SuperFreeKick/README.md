# Super Free Kick

Haesung / HJ Corp, 1988. An arcade core for MiSTer FPGA.

A football game played like Breakout with a dial, on a board close to an MSX2 computer.

<img src="screenshot.png" alt="Super Free Kick" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Hec's Spinkick | `spinkick` |
| Super Free Kick | `sfkick` |
| Super Free Kick (set 2) | `sfkicka` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Shoot | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin 1 | Select |
| Coin 2 | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Pad and Stick Speed**: Normal, Fast, Very Fast, Slow.
- **Spinner Sensitivity**: 1x, 2x, 4x, 0.5x.
- **Spinner Direction**: Normal, Reversed.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Shorter Picture was on. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- Best with a spinner. Its speed and direction can be set in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/msx/sfkick.cpp` | board description | Tomasz Slanina | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Yamaha V9938 chip manual

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)
* `rtl/vdp_slots.sv`: memory timing of the V9938 as measured by the [openMSX](https://openmsx.org) project

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
