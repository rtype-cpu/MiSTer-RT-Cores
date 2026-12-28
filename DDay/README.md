# D-Day (Jaleco)

Jaleco, 1984. An arcade core for MiSTer FPGA.

Move the sights with the stick and sink the fleet before it reaches you. This is Jaleco's D-Day, not the Olympia / Centuri game of the same name.

<img src="screenshot.png" alt="D-Day (Jaleco)" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| D-Day (Jaleco, set 1) | `ddayjlc` |
| D-Day (Jaleco, set 2) | `ddayjlca` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Set 1 ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.19 Hz: title, demo, play, both coin slots, pause and flip. Set 2 has only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The exact picture rate of the board is not known. 59.19 Hz is worked out from its crystal.
- A sound effect is missing now and then. The original program loses it too.

## Credits and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
