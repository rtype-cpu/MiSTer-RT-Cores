# Attack UFO

Ryoto Electric Co., 1980. An arcade core for MiSTer FPGA.

An invaders game on a MOS 6560, the picture chip that later went into the VIC-20.

<img src="screenshot.png" alt="Attack UFO" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Attack UFO | `attckufo` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Colours** (added): Real machine, MAME.
- **Border** (added): Black, White.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on two cabinets with 15 kHz CRTs: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The number of picture lines is not certain: the documents disagree between 261 and 262.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/attckufo.cpp` | board description | Tomasz Slanina | BSD-3-Clause |
| `src/devices/sound/mos6560.cpp` | sound | Curt Coder | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* MOS 6560/6561 data sheet, February 1980
* "The MOS 6560/6561 VIC-I chip" by Marko Mäkelä

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
