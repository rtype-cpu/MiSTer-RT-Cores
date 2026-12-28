# Grand Cross

Excellent System, 1994. An arcade core for MiSTer FPGA.

Two video pinball games on one board. An SDRAM module of any size is needed.

<img src="screenshot.png" alt="Grand Cross" width="336" height="448">

Grand Cross. A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Grand Cross (v1.02F) | `gcpinbal` |
| Power Flipper Pinball Shooting (v1.33) | `pwrflip` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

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

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics of both games as imperfect. Turning the picture round is missing there.

**In this core:**

- **Power Flipper:** MAME ignores two things the program asks for: more colours for the backgrounds and mirrored objects. The core has both.
- **Layers:** the core hides layers when the games ask for it, for wipes and while a screen is built.
- **Flip Screen,** the board's own switch, works.

**Still a guess or not solved:**

- The exact timing of the picture is an interpretation of what the games write to the video chip.

This core builds on the work of the MAME authors named below.

## Known issues

- In Power Flipper the 2-player start takes credits on the title screen without starting a game. MAME does the same.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/excellent/gcpinbal.cpp` | memory map and board description | David Graves, R. Belmont, David Haywood | BSD-3-Clause |
| `src/mame/excellent/excellent_spr.cpp` | sprites | David Haywood | BSD-3-Clause |
| `src/devices/sound/es8712.cpp` | ES-8712 sample player | Quench, David Graves, R. Belmont | BSD-3-Clause |
| `src/devices/sound/msm5205.cpp` | ADPCM decoder | Aaron Giles | BSD-3-Clause |
| `src/devices/machine/eepromser.cpp` | write time of the settings memory | Aaron Giles | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* 68000: fx68k by Jorge Cwik, GPL-3.0, from jotego/fx68k 3f00371
* M6295: jt6295 by Jose Tejada, GPL-3.0, from jotego/jt6295 f55e8e2
* SDRAM controller: after Sorgelig's sdram.v, GPL-3.0-or-later, in the version of Arcade-JalecoMS32_MiSTer by Paul Priest, 6e0b0a4. The SDRAM timing constraints follow that core too.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
