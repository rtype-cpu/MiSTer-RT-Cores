# Cosmic Chasm

Cinematronics / GCE, 1983. An arcade core for MiSTer FPGA.

A vector game: shoot your way to the reactor, plant the bomb and get out. It began on the Vectrex.

<img src="screenshot.png" alt="Cosmic Chasm" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Cosmic Chasm (set 1) | `cchasm` |
| Cosmic Chasm (set 2) | `cchasm1` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | dial |
| Fire | A |
| Thrust | B |
| Shield | X |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2, Coin 3, Service, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Smooth Lines**: Off, On.
- **Wide Lines**: Off, On.
- **Dial Speed**: Normal, Slow, Fast, Very Fast.
- **Dial Direction**: Normal, Reverse.
- **Sound Mix**: Board, MAME.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. H Position -2 showed the whole picture.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The lines are drawn on a normal 15 kHz picture, so they are coarser than on a vector monitor.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/cinematronics/cchasm.cpp` | board description | Mathis Rosenhauer | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* "Manual of Electronics" for the High-Speed Vector Game System, Cinematronics: schematics of the game processor board 72-12033 and the audio board 72-12055

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
