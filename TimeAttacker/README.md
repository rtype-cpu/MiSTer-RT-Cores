# Time Attacker

Shonan, 1983. An arcade core for MiSTer FPGA.

A ball and bat game against the clock.

<img src="screenshot.png" alt="Time Attacker" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Time Attacker | `tattack` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Serve | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Background**: Blue, Black.
- **Spinner Speed**: Normal, Half, Double, Quadruple.
- **Spinner Direction**: Normal, Reverse.
- **Pad Speed**: Normal, Slow, Fast.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off. The bat is right at the bottom edge.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound and the colours as imperfect. The chip that plays the melody was never dumped, so there is no tune.

**In this core:**

- **Melody:** its tune, Camptown Races, is a list of notes made by ear and by measuring recordings of a board.
- **Tones** follow the same recordings. They fit a counter of picture lines.

**Still a guess or not solved:**

- The size of the bricks and the places of the walls are MAME's.

This core builds on the work of the MAME authors named below.

## Known issues

- The sound follows the program and recordings. No complete schematic is known.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/tattack.cpp` | board description | Tomasz Slanina, Angelo Salese | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* AMI S7910 data sheet

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
