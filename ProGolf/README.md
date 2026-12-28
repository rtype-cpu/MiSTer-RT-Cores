# 18 Holes Pro Golf

Data East Corporation, 1981. An arcade core for MiSTer FPGA.

Data East's golf game of 1981, seen from above. This is the version on a board of its own, not the cassette game Tournament Pro Golf, which has its own core.

<img src="screenshot.png" alt="18 Holes Pro Golf" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| 18 Holes Pro Golf (set 1) | `progolf` |
| 18 Holes Pro Golf (set 2) | `progolfa` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Shot | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | Y |
| Service | L |
| Pause (added) | X |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Frame Rate** (added): 57 Hz for arcade monitors, or the board's own 52 Hz.
- **Narrow Picture at 57 Hz** (added) makes the picture 3% narrower, for tubes that hide the texts at the right edge.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Set 1 ran on a cabinet with a 15 kHz CRT at 15.96 kHz and 56.99 Hz: coin, start and two strokes were fine. A whole hole, two players and set 2 have not been tried there. On one 15 kHz tube turned clockwise, all texts were whole with Narrow Picture on and H Position at 6.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks set 2 as *not working*: it puts the ball in the wrong place. Both sets are marked with imperfect timing and without the turned picture for player 2 at a table.

**In this core:**

- **Set 2:** its processor sits in a module that scrambles the program. Compared with set 1, two kinds of instructions were still wrong after the known unscrambling. With both corrected, the program of set 2 is the same as that of set 1.
- **Cocktail table:** the picture turns round for player 2, and the second stick has its directions as seen from that side.
- **Position:** MAME draws the picture one character too far to one side. The core shows exactly the part that the program clears.

**Still a guess or not solved:**

- **Picture rate:** the notes in MAME give a measured 57 Hz. The values the program writes give 52 Hz, and the core's 52 Hz setting follows the program.
- The amplifier of the board may filter the sound. No schematic is known.

This core builds on the work of the MAME authors named below.

## Known issues

- The board's own picture rate of 52 Hz is too slow for many monitors. The core starts at 57 Hz, which makes the game about 10% faster. The menu can switch back to 52 Hz.
- Coins are refused in the first 5 seconds after the start.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/progolf.cpp` | board description | Angelo Salese, Roberto Zandona' | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Board notes by Guru in MAME's `progolf.cpp`

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/cpu6502.v`: 6502 by Arlet Ottens, free to use

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
