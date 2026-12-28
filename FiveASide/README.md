# Five a Side Soccer

Konami, 1995. An arcade core for MiSTer FPGA.

Konami's table football game for two trackballs, on a PowerPC board. An SDRAM module is needed.

<img src="screenshot.png" alt="Five a Side Soccer" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Five a Side Soccer (ver UAA) | `fiveside` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | Trackball |
| Kick | A |
| Fast Roll (added) | B |
| Start, 1 player | Start |
| Start VS | R |
| Coin | Select |
| Pause (added) | L |
| Service, Test | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Lines**: 200 blended, 400 interlaced.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Mouse or Trackball**: Player 1, Player 2.
- **Trackball Speed**: Normal, Half, Double.
- **Stick Speed**: Run, Walk, Dash.
- **Player 2 Stands**: Next to P1, Opposite.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. With Shorter Picture on, nothing important was cut.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The game tests its ROMs for about 20 seconds before the demo starts.
- The board shows 400 lines. The menu has them blended to 200 or interlaced.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/konami/ultrsprt.cpp` | board description | Ville Linde | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
