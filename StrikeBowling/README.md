# Strike Bowling

Taito, 1982. An arcade core for MiSTer FPGA.

Taito's bowling game with a trackball: aim, then roll the ball up the lane.

<img src="screenshot.png" alt="Strike Bowling" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Strike Bowling | `sbowling` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** the game has a known issue.

- **Strike Bowling.** Music plays, but the ball, the gutter and the pins are silent.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | trackball |
| Button | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service | X |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Outer Edges**: Hidden, Shown.
- **Ball Speed**: Normal, Fast, Faster, Slow.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. The rolling ball, the gutter and the pins are silent there.

**In this core:**

- The core plays the music. In the game for two players at a table the pins and the ball now line up with the lane.

**Still a guess or not solved:**

- **The sounds of the ball and the pins are missing here too.** Their circuit is not documented and no recording is known.

This core builds on the work of the MAME authors named below.

## Known issues

- The rolling ball, the gutter and the pins make no sound. Those were analogue circuits and no drawing of them is known. MAME lacks them too.
- The music's quiet notes are softer than in MAME.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/sbowling.cpp` | board description | Jarek Burczynski, Tomasz Slanina | GPL-2.0-or-later |

### Documents

* AY-3-8910 data sheet: volume steps
* Intel 8080A data sheet: the processor is written from it

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/cpu8080.sv`: 8080A processor, written for these cores

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
