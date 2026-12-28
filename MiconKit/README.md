# Micon-Kit Part II / Space Micon Kit

SNK, 1978. An arcade core for MiSTer FPGA.

Two of SNK's first arcade games: break the bricks with ball and paddle. Part II adds moving obstacles, Space Micon Kit a second row of bricks.

<img src="screenshot.png" alt="Micon-Kit Part II / Space Micon Kit" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Micon-Kit Part II / Space Micon Kit" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Micon-Kit Part II | `micon2` |
| Space Micon Kit | `smiconk` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Paddle | Spinner, mouse, paddle, analog stick, or left and right on the pad |
| Serve | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Color Overlay**: On, Off.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **P2 Picture** (added): Cocktail, Upright.
- **P2 Controls**: Own, Shared with P1.
- **Spinner Speed**: 100%, 200%, 400%, 50%.
- **Spinner Direction**: Normal, Reversed.
- **Pad Speed**: Normal, Slow, Fast, Faster.

## Tested

Both games ran on a cabinet with a 15 kHz CRT: coins, start, serve, paddle and pause were fine. In these runs the ball never hit a brick. The score was cut at the top in Space Micon Kit, and the top score at the bottom in Part II.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- In Space Micon Kit the replay scores are 800, 1200 and 1600, as the program has them. MAME says 800, 1000 and 1200.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/snk/miconkit.cpp` | board description | hap | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Intel 8080A data sheet: the processor is written from it

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/cpu8080.sv`: 8080A processor, written for these cores

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
