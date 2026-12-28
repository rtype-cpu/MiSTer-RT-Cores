# Joyful Road / Munch Mobile

SNK, 1983. An arcade core for MiSTer FPGA.

Drive with the stick and grab food along the road with the car's long arm.

<img src="screenshot.png" alt="Joyful Road / Munch Mobile" width="336">

Munch Mobile. A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Joyful Road / Munch Mobile" width="336">

Joyful Road. A MiSTer screenshot, taken during the demo.

## Versions

| Game | MAME set |
| --- | --- |
| Joyful Road (Japan) | `joyfulr` |
| Munch Mobile (US, Centuri) | `mnchmobl` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Drive | 8-way stick |
| Arm to the left | Y |
| Arm to the right | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Both games ran on a cabinet with a 15 kHz CRT at 15.83 kHz and 60.39 Hz: coin, start, driving, the arm and long pauses. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- V Position +3 to +7 starts the vertical sync a few lines before the picture ends.

## Credits and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
