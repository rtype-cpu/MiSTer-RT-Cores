# Super Speed Race

Midway (Taito license), 1979. An arcade core for MiSTer FPGA.

Midway's version of Taito's racing game, with a steering wheel, a pedal and a gear lever. The score panel is drawn beside the road.

<img src="screenshot.png" alt="Super Speed Race" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Super Speed Race | `sspeedr` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Gas | A |
| Shift | B |
| Low Gear | X |
| High Gear | Y |
| Coin | Select |
| Pause (added) | L |
| Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Score and Time Display**: On, Off.
- **Colors**: Board, MAME.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Steering Speed**: Normal, Slow, Fast, Very Fast.
- **Steering Direction**: Normal, Reversed.
- **Analog Stick**: Turns the Wheel, Is the Wheel.
- **Gear after Reset**: Low, High.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Shorter Picture was on, and nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- There is no start button. A coin starts the race.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/sspeedr.cpp` | board description | Stefan Jokisch | BSD-3-Clause |
| `src/mame/taito/nl_sspeedr.cpp` | board description | Colin Douglas Howell | CC0-1.0 |

MAME's licence text is in [licenses](licenses).

### Documents

* Super Speed Race manual, Midway: schematics of the mother board A082-90004, game logic board A084-90704-C762, audio board A084-90900-C762 and display board A084-91335-C762

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
