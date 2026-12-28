# Taxi Driver

Graphic Techno, 1984. An arcade core for MiSTer FPGA.

Pick up passengers and take them through a city full of traffic.

<img src="screenshot.png" alt="Taxi Driver" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Taxi Driver | `taxidriv` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Drive | 4-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in 6% or 12% less time per line, for tubes that hide its edges. Try 12% with H Position -6 if rows are cut off.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.
- **Freeze Protection** (added, on by default) avoids a rare lock-up of the original program.

## Tested

Ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 59.19 Hz for 22 minutes: coin, start, driving, crashes and the end of a game.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The traffic layer, which MAME leaves out, is worked out from the program. It was not checked against a real board.

## Credits and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changed here: 16 envelope levels and
  MAME's volume curve, marked in the files
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py`.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
