# Jolly Jogger / Frog & Spiders

Taito Corporation, 1982. An arcade core for MiSTer FPGA.

Fence in the pastures while the wolves chase you, and catch spiders as a frog.

<img src="screenshot.png" alt="Jolly Jogger / Frog & Spiders" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Jolly Jogger / Frog & Spiders" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Frog & Spiders | `fspiderb` |
| Jolly Jogger | `jollyjgr` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Start, 1 player | Select |
| Service | L |
| Start, 2 players, Coin 1, Tilt, Pause (added), Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Both games ran on cabinets with 15 kHz CRTs: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- In Frog & Spiders the exact look of the shots is not known. The core follows MAME.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/jollyjgr.cpp` | board description | Pierpaolo Prazzoli | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Parts list of the board, from photos

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
