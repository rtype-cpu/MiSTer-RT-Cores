# Trivia Master / Trivia Genius

Enerdyne Technologies Inc., 1985. An arcade core for MiSTer FPGA.

Quiz games for up to four players, who bet points on each answer. They run on Jaleco's Naughty Boy board. Trivia Genius and Trivia Master sets 1, 2 and 3 have questions about sex and are for adults only.

<img src="screenshot.png" alt="Trivia Master / Trivia Genius" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Trivia Genius | `trvgns` |
| Trivia Master (set 1) | `trvmstr` |
| Trivia Master (set 2) | `trvmstra` |
| Trivia Master (set 3) | `trvmstrb` |
| Trivia Master (set 4) | `trvmstrc` |
| Trivia Master (set 5) | `trvmstrd` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Answer A, start 1 player | A |
| Answer B, start 2 players | B |
| Answer C, start 3 players | X |
| Answer D, start 4 players | Y |
| Coin 1 | Select |
| Coin 2 | Start |
| Service | R |
| Pause (added) | L |

## Settings

- **Service Mode**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.
- **Orientation**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees with *Vert 180*, for monitors mounted the other way round. It only works with *Cabinet* on *Cocktail*. Use Reset after a change.

## Tested

Set 5 ran on a cabinet with a 15 kHz CRT without a fault. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- One colour chip of Trivia Master was never read out. The core uses its partner chip twice, as MAME does, so all colours are at full brightness.
- How loud the organ notes are and how long they ring comes from the chip's data sheet, not from a real machine.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/phoenix/naughtyb.cpp` | board description | Brad Oliver, Sal and John Bugliarisi, Paul Priest | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Schematics and parts list of the Jaleco boards NB-8201 and NB-8202
* Texas Instruments TMS3615 data sheet: the organ chip

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
