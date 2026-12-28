# Imola Grand Prix

RB Bologna, 1981. An arcade core for MiSTer FPGA.

A racing game from Bologna that ran on two processors and kept its score on lamps above the monitor.

<img src="screenshot.png" alt="Imola Grand Prix" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Imola Grand Prix (set 1) | `imolagp` |
| Imola Grand Prix (set 2) | `imolagpo` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Gas | A |
| Shift Gear | B |
| Low Gear | X |
| High Gear | Y |
| Coin 1 | Select |
| Coin 2 | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Display Panel**: On, Off.
- **Steering Speed**: Normal, Slow, Fast, Very Fast.
- **Steering Direction**: Normal, Reversed.
- **Analog Stick**: Stick, Wheel.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The score counts.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics and the colours as imperfect. The car is always pulled to one side there, and the pedal and gear are three buttons.

**In this core:**

- **Steering:** the program keeps a counter in the sound chip and reads it back for the skids. MAME always answers 0. With the counter the car is pulled left and right in turn.
- **Pedal and gear** work as a pedal with four positions and a gear lever, as the table in the program shows.
- **Settings:** the second row of switches is read. MAME reads the first row twice.

**Still a guess or not solved:**

- The colours follow MAME, whose notes ask for a check on a board.

This core builds on the work of the MAME authors named below.

## Known issues

- The displays above the monitor are drawn into the picture.
- The speed of the first processor and the darker colours are MAME's guesses.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/imolagp.cpp` | board description | Phil Stroffolino | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Photos of a board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
