# Galaxy Game

Computer Recreations, Inc, 1971. An arcade core for MiSTer FPGA.

The coin-operated Spacewar of the Stanford student union, one of the first two arcade games ever. It ran on a PDP-11 minicomputer. The game has no sound.

<img src="screenshot.png" alt="Galaxy Game" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Galaxy Game | `galgame` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Torpedo | A |
| Thrust | B |
| Hyperspace | X |
| 1 Player | Start |
| 2 Players | Y |
| Coin 10c | Select |
| Coin 25c | R |
| Pause (added) | L |
| Gravity Switch, Sun Switch, Speed Switch | not set, choose your own buttons |

## Settings

- **HDMI Rotate**: On, Off.
- **Picture**: Square, Stretched (added).
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Texts**: Fit to lines (added), Original size.
- **Colour**: White, Green (added).
- **Stick Up/Down** (added): Off, Thrust/Hyperspace.
- **Coins Count For**: Own side, Both players (added).
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off. No hit was scored in the test.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The lines are drawn on a normal 15 kHz picture instead of a point display.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/galgame.cpp` | board description | Mariusz Wojcieszek | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* DEC PDP-11/20 Processor Handbook, 1972

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
