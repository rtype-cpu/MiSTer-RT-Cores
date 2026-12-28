# Trivia ? Whiz

Merit, 1985. An arcade core for MiSTer FPGA.

Quiz games by Merit for up to four players. Edition 2, its other version and Edition 3 (Vertical) have questions about sex and are for adults only.

<img src="screenshot.png" alt="Trivia ? Whiz" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Trivia ? Whiz (6221-02, Vertical) | `trvwzv` |
| Trivia ? Whiz Edition 2 (6221-05) | `trvwz2` |
| Trivia ? Whiz Edition 2 (6221-05, Alt Sex trivia) | `trvwz2a` |
| Trivia ? Whiz Edition 3 (6221-04, U5-0E, Vertical) | `trvwz3v` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Answer A | A |
| Answer B | B |
| Answer C | X |
| Answer D | Y |
| Answer E | R |
| Coin 1 | Select |
| Coin 2 | Start |
| Pause (added) | L |
| Books, Service | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Line Rate**: 15.8 kHz, 16.2 kHz (original).
- **Books (coins and games)**
- **Service (clears scores)**
- **Save when OSD opens** keeps what the game stores, when the menu is opened or at once.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Edition 2 ran on a cabinet with a 15 kHz CRT: 13 of 13 coins counted, and saving works. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The board's own line rate is 16.2 kHz. The menu's default is 15.8 kHz.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/merit/merit.cpp` | board description | Pierpaolo Prazzoli | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
