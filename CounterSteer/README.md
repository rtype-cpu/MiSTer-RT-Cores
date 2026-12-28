# Counter Steer

Data East Corporation, 1985. An arcade core for MiSTer FPGA.

A motorbike race on a road that turns and grows with the ride. MAME lists this game as not working.

<img src="screenshot.png" alt="Counter Steer" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Counter Steer (Japan) | `cntsteer` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way, analog stick |
| Full Throttle | A |
| Half Throttle | B |
| Jump | X |
| Start | Start |
| Coin | Select |
| Coin 2 | R |
| Service | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Game Speed**: Normal (1.5 MHz), Fast (2 MHz).
- **Steering with a pad**: Gradual, Direct.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT without a fault. The edges have not been checked on an upright cabinet.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The speed of the game is not known for certain. Game Speed in the menu has two values.
- The background doesn't flash when the time runs out, as it perhaps should.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/cntsteer.cpp` | board description | Bryan McPhail, Pierpaolo Prazzoli, David Haywood, Angelo Salese, R. Belmont | BSD-3-Clause |

### Documents

* Counter Steer flyer: handlebar and throttle

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig) and others, GPL
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/mc6809is.v`: 6809 by Greg Miller, BSD licence, see [mc6809_LICENSE.md](rtl/mc6809_LICENSE.md)

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
