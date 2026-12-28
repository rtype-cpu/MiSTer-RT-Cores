# Video Pinball / Solar War

Atari, 1979. An arcade core for MiSTer FPGA.

Atari's pinball table on a screen. The walls and bumpers were printed on a panel in the cabinet, so the core can draw an outline of them.

<img src="screenshot.png" alt="Video Pinball / Solar War" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Solar War | `solarwar` |
| Video Pinball | `videopin` |
| Video Pinball (4 ROMs version) | `videopina` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Left Flipper | A |
| Right Flipper | B |
| Ball Shooter | X |
| Nudge | Y |
| Start | Start |
| Coin | Select |
| Pause (added) | L |
| Coin 2 | R |
| Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Table outline**: On, Off.
- **Playfield lamps**: On, Off.
- **Self test**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Video Pinball ran on a cabinet with a 15 kHz CRT without a fault. The top edge of the table was cut. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The table outline (added) is worked out from where the ball can go. It is not the original artwork.
- Where Solar War's lamps were is not known, so they are not shown.
- The bell and bong are quieter than in MAME. The core follows the resistors in the schematics.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/atari/videopin.cpp` | board description | Sebastien Monassa | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Video Pinball Operation, Maintenance and Service Manual, Atari: schematics, picture timing and sound

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
