# Alien Invaders

Forbes?, 1980. An arcade core for MiSTer FPGA.

A small bar-top machine in the style of Space Invaders, in black and white behind coloured foil. MAME lists this game as not working.

<img src="screenshot.png" alt="Alien Invaders" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Alien Invaders | `alinvade` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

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
- **Picture Size**: Full, Board (small).
- **Colours**: Foil, White.
- **Sound (guess by MAME)**: Off, On.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The sound follows MAME, which has to guess it.
- The contents of one small PROM were never read out.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/alinvade.cpp` | board description | David Haywood, Mariusz Wojcieszek | BSD-3-Clause |

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig) and others, GPL

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
