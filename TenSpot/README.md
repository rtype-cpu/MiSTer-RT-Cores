# Ten Spot

Thomas Automatics, 1982. An arcade core for MiSTer FPGA.

One cabinet with ten games of the Galaxian type and a second board to pick one. MAME runs the games one at a time and lists the machine as not working. Here the menu board runs too.

<img src="screenshot.png" alt="Ten Spot" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Ten Spot | `tenspot` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Shield | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | X |
| Next Game | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Show Game Name** (added): After a change, Off.
- **Fire picks next game** (added): Off, On.
- **Processor waits for video**: On, Off (as MAME).
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

All ten games came up on a cabinet with a 15 kHz CRT, and three of them were played.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks this game as *not working*. The cabinet holds ten games and a small menu board that picks one. MAME has no menu board, picks the game with a button of its own and shows wrong pictures for some of them.

**In this core:**

- **Menu board:** it runs its own program here. How it is connected was worked out from that program.
- **Pictures:** one PROM, unexplained in MAME, turns out to choose the right pictures for each of the ten games. With it all ten look right.

**Still a guess or not solved:**

- How the menu board notices that a game is being played is a guess.
- How the cabinet showed the choice is not known, so the name of the game on the screen is an addition.

This core builds on the work of the MAME authors named below.

## Known issues

- How the menu board is wired to the game board was worked out from its program.
- How the cabinet showed the chosen game is not known. The core writes its name on the screen.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/galaxian/galaxian.cpp` | board description | Aaron Giles, Couriersud, Stephane Humbert, Robbbert | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Galaxian parts manual, Midway, February 1980: schematics

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
