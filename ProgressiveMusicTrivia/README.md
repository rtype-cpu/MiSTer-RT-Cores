# Progressive Music Trivia / Super Trivia Master

Enerdyne Technologies Inc., 1985. An arcade core for MiSTer FPGA.

Quiz games about music and other subjects for up to four players. Question sets 2 and 4 and Super Trivia Master have questions about sex and are for adults only.

<img src="screenshot.png" alt="Progressive Music Trivia / Super Trivia Master" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Progressive Music Trivia (Question set 1) | `promutrv` |
| Progressive Music Trivia (Question set 2) | `promutrva` |
| Progressive Music Trivia (Question set 3) | `promutrvb` |
| Progressive Music Trivia (Question set 4) | `promutrvc` |
| Super Trivia Master | `strvmstr` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Start 1 / A | A |
| Start 2 / B | B |
| Start 3 / C | X |
| Start 4 / Select | Y |
| Coin 1 | Select |
| Coin 2 | Start |
| Service | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Service Mode**: Off, On.
- **Save when OSD opens** keeps what the game stores, when the menu is opened or at once.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Question set 1 ran on a cabinet with a 15 kHz CRT. Its settings and credits were kept. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks **Super Trivia Master** as having wrong colours. Both colour PROMs are bad dumps. The music trivia games have no such mark.

**In this core:**

- **One PROM could be identified:** the bad copy fits the one of Progressive Music Trivia exactly, if three address lines were stuck while it was read. The core uses that one.

**Still a guess or not solved:**

- The second PROM can't be worked out from the bad copy, so the colours of the title and message pages are a guess. A photo of a real machine would settle it.

This core builds on the work of the MAME authors named below.

## Known issues

- Both colour PROMs of Super Trivia Master are bad dumps. One is replaced by that of Progressive Music Trivia, and the colours of some title pages are not certain.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/ettrivia.cpp` | board description | Pierpaolo Prazzoli | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Contents of the board's PALs, and photos of the board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
