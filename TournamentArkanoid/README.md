# Tournament Arkanoid

Taito America (Romstar license), 1987. An arcade core for MiSTer FPGA.

Taito's bat and ball game in its tournament version.

<img src="screenshot.png" alt="Tournament Arkanoid" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Tournament Arkanoid (US, older) | `arkatour` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | spinner |
| Fire | A |
| Fast | B |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Coin 2 | R |
| Service | Y |
| Pause (added) | L |
| Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Spinner Speed**: 100%, 200%, 400%, 50%.
- **Spinner Direction**: Normal, Reversed.
- **Pad Speed**: Normal, Fast, Faster, Slow.
- **P2 Controls**: Own, Shared with P1.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- A spinner is best. With a pad, Fast makes the bat move faster.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/arkanoid.cpp` | board description | Brad Oliver, Stephane Humbert | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Schematics of Taito's Arkanoid board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
