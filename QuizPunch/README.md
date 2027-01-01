# Quiz Punch 1 and 2

Space Computer, 1988. An arcade core for MiSTer FPGA.

Quiz games from Korea. MAME lists both as not working: the first stops in its protection, and the texts are drawn wrong. The text is Korean.

<img src="screenshot.png" alt="Quiz Punch 1 and 2" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Quiz Punch (Korea) | `quizpun` |
| Quiz Punch 2 (Korea) | `quizpun2` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Answer 1 | A |
| Answer 2 | B |
| Answer 3 | X |
| Answer 4 | Y |
| Start, 1 player | Start |
| Coin | Select |
| Start, 2 players | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Both games ran on a cabinet with a 15 kHz CRT at 15.24 kHz and 59.29 Hz, with Flip Screen off and on: coins, start and the answer buttons were fine. On that tube the first and last text rows were cut; in Quiz Punch 2, Shorter Picture at 12% showed them.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks both games as *not working*. Quiz Punch stops in its protection, and both show wrong characters instead of Korean text.

**In this core:**

- **Protection:** the core runs the protection chip's own program. The main processor and that chip talk through two memories, one for each direction. MAME has one, so messages overwrite each other and the game stops.
- **Korean text** is put together the way the program lays it out.

**Still a guess or not solved:**

- **Quiz Punch 2** has one bad question ROM. A part of the questions is missing and can't be made again, so a wrong or cut question can appear.
- How the sound processor gets its commands and some of the timing are guesses.

This core builds on the work of the MAME authors named below.

## Known issues

- The very first start takes about 5 seconds, because the core restarts the board once, as a real one needs it.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/quizpun2.cpp` | board description | Luca Elia | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
