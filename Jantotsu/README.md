# 4nin-uchi Mahjong Jantotsu

Sanritsu, 1983. An arcade core for MiSTer FPGA.

Mahjong for four, one or two of them players. The text is Japanese.

<img src="screenshot.png" alt="4nin-uchi Mahjong Jantotsu" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| 4nin-uchi Mahjong Jantotsu | `jantotsu` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Press Tile | A |
| Pon | B |
| Chi | X |
| Kan | Y |
| Reach | L |
| Ron | R |
| Start, 1 player | Start |
| Coin 1 | Select |
| Start, 2 players, Coin 2, Nagare, Yes, No, Pause (added) | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Pause holds the game's clock too.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- A pad plays with a marker, which the board doesn't have. The machine had a mahjong panel.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/sanritsu/jantotsu.cpp` | board description | David Haywood, Angelo Salese | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
