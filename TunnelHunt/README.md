# Tunnel Hunt

Atari, 1981. An arcade core for MiSTer FPGA.

Atari's flight through a tunnel drawn from moving frames, without any picture memory. Atari designed it, Centuri sold it.

<img src="screenshot.png" alt="Tunnel Hunt" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Tunnel Hunt | `tunhunt` |
| Tunnel Hunt (Centuri) | `tunhuntc` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | analog |
| Fire | A |
| Shield | B |
| Start | Start |
| Coin | Select |
| Pause (added) | L |
| Coin 2, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Mirror (original cabinet)**: Off, On.
- **Digital stick speed**: Medium, Slow, Fast.
- **Teach stick at start**: On, Off.
- **Self test**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

The Atari and the Centuri version ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. On one 15 kHz tube turned clockwise, only the end of the copyright text was cut.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The colours and the loudness follow from part values and have not been measured on a board.
- The game was made for an analog stick. A normal stick works, and its speed can be set.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/atari/tunhunt.cpp` | board description | Phil Stroffolino | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Tunnel Hunt service manual, Centuri: schematics, sheets 1 to 8

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
