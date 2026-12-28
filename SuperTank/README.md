# Super Tank

Video Games GmbH, 1981. An arcade core for MiSTer FPGA.

A tank maze game by the makers of Looping.

<img src="screenshot.png" alt="Super Tank" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Super Tank | `supertnk` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Coin 2 | R |
| Pause (added) | L |
| Tilt | not set, choose your own buttons |

## Settings

- **Picture rate**: 55 Hz, 50 Hz (original), 60 Hz.
- **Game speed**: Original, Follows picture.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. On one 15 kHz tube turned clockwise, only the frame line at the right was off the tube.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The original picture rate is 50 Hz. The menu's default is 55 Hz, for arcade monitors.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/videogames/supertnk.cpp` | board description | Norbert Kehrer | GPL-2.0-or-later |

### Documents

* Super Tank service manual, Video Games GmbH
* Texas Instruments 9900 Family Systems Design, 1978

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
