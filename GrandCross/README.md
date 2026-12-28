# Grand Cross

Excellent System, 1994. An arcade core for MiSTer FPGA.

Two video pinball games on one board. An SDRAM module of any size is needed.

<img src="screenshot.png" alt="Grand Cross" width="336">

Grand Cross. A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Grand Cross (v1.02F) | `gcpinbal` |
| Power Flipper Pinball Shooting (v1.33) | `pwrflip` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| First flippers | L and R, or stick left and right |
| Second flippers | X and A |
| Items | Y and B |
| Start | Start |
| Coin | Select |
| Tilt, Service, Pause (added), Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** is the board's own DIP switch.
- **H Position** (added) moves the picture on a CRT.
- **Save settings** keeps the scores, when the menu is opened or at once.

## Tested

Both games ran on cabinets with 15 kHz CRTs at 15.98 kHz and 59.63 Hz: coins, start, play with both flippers, a whole game with name entry.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- In Power Flipper the 2-player start takes credits on the title screen without starting a game. MAME does the same.

## Credits and licences

GPL-3.0-or-later, see LICENSE.

- Board description: MAME's `excellent/gcpinbal.cpp`, `excellent_spr.cpp`,
  `es8712.cpp` (David Graves, R. Belmont, David Haywood) and `msm5205.cpp`,
  BSD-3-Clause
- 68000: fx68k by Jorge Cwik, GPL-3.0, from jotego/fx68k 3f00371
- M6295: jt6295 by Jose Tejada, GPL-3.0, from jotego/jt6295 f55e8e2
- SDRAM controller: after Sorgelig's sdram.v, GPL-3.0-or-later, the version
  of Arcade-JalecoMS32_MiSTer by Paul Priest, 6e0b0a4. The SDRAM timing
  constraints follow that core too.
- `sys/`: MiSTer framework (MiSTer-devel/Template_MiSTer d6324f2)

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
