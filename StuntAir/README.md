# Stunt Air

Nuova Videotron, 1983. An arcade core for MiSTer FPGA.

A flying game from Italy with a fast and a slow shot.

<img src="screenshot.png" alt="Stunt Air" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Stunt Air | `stuntair` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fast Shot | A |
| Slow Shot | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Save scores when OSD opens** keeps what the game stores, when the menu is opened or at once.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours, the graphics and the sound as imperfect. Its notes ask for tests on a real board.

**In this core:**

- The core follows MAME, with the same doubts. These three points were not solved.
- **Text over objects:** see-through text goes behind the moving objects here, and in front of them in MAME. In all the pictures compared they never met, so which is right is not known.

**Still a guess or not solved:**

- **Colours:** the shades and the white of the text are assumptions, as in MAME.
- **Graphics:** MAME's notes mention moving objects that sometimes flicker. That was not looked into.
- **Sound:** the program also drives some parts of the board that nobody has traced, so their sounds are missing here and in MAME. The speed of the music is MAME's estimate from a recording. The board is said to be stereo, but which chip is on which side is not known, so both play on both sides.

This core builds on the work of the MAME authors named below.

## Known issues

- The clocks and the speed of the music follow MAME, which took them from a recording.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/stuntair.cpp` | board description | David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
