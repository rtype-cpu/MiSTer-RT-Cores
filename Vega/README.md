# Vega

Olympia, 1982. An arcade core for MiSTer FPGA.

A space game by Olympia in two parts: leave the planet, then fight on the way. MAME lists this game as not working.

<img src="screenshot.png" alt="Vega" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Vega | `vega` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Start | Start |
| Coin 1 | Select |
| Coin 2 | X |
| Tilt | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Picture Rate**: 55 Hz, 49 Hz (original).
- **Game Speed at 55 Hz**: Smooth (+13%), Original (uneven).
- **CRT H Position and CRT V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Shorter Picture was on.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The original picture rate is 49 Hz. The menu's default is 55 Hz, which makes the game 13% faster unless Game Speed is set to Original.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/olympia/vega.cpp` | board description | Tomasz Slanina | BSD-3-Clause |

### Documents

* Vega schematics, four sheets

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig) and others, GPL
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
