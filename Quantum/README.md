# Quantum

General Computer Corporation (Atari license), 1982. An arcade core for MiSTer FPGA.

Atari's vector game of 1982: circle the particles with the trackball. Made by General Computer.

<img src="screenshot.png" alt="Quantum" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Quantum (prototype) | `quantump` |
| Quantum (rev 1) | `quantum1` |
| Quantum (rev 2) | `quantum` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | trackball |
| Start, 1 player | Start |
| Start, 2 players | R |
| Left Coin | Select |
| Right Coin | X |
| Aux Coin | Y |
| Pause (added) | L |
| Self Test | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Lines**: Sharp, Soft.
- **Trackball Speed**: Normal, Slow, Fast, Fastest.
- **Stick and Pad Speed**: Normal, Slow, Fast, Fastest.
- **Self Test**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The lines are drawn on a normal 15 kHz picture, so they are coarser than on a vector monitor.
- Built for a trackball. Stick and pad work too, and their speed can be set.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/atari/quantum.cpp` | board description | Hedley Rainnie, Aaron Giles, Couriersud, Paul Forgey | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Quantum schematics SP-221, Atari

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
