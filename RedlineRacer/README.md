# Redline Racer

Cinematronics (Tradewest license), 1987. An arcade core for MiSTer FPGA.

Cinematronics' racing game seen from above, for one or two players side by side. An SDRAM module is needed.

<img src="screenshot.png" alt="Redline Racer" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Redline Racer (2 players) | `redlin2p` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | wheel |
| Gas | A |
| Start | Start |
| Coin | Select |
| Pause (added) | L |
| Service | not set, choose your own buttons |

**Initials:** they come right after the coin. The wheel chooses a letter and Gas confirms it. After a time limit the race starts by itself.

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Picture Rate**: 15.7 kHz 60 Hz, 16.9 kHz 66 Hz.
- **Pad Steering**: Normal, Slow, Fast.
- **Mouse and Spinner**: 1x, 1/2x, 2x, 4x.
- **Pause in this menu**: On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

A whole race ran on a cabinet with a 15 kHz CRT. The last column was cut at the right.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The board's own picture rate of 66 Hz is too fast for a 15 kHz monitor. The core shows the newest complete picture 60 times a second.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/cinematronics/leland.cpp` | board description | Aaron Giles, Paul Leaman | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Board drawings of the Leland / Cinematronics main board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* The 8086 processor is built on z8086 by nand2mario, Apache License 2.0, changed for this core, see the files and [the licence](licenses/Apache-2.0-z8086.txt). It runs Intel's original microcode (`rtl/ucode8086.hex`), as z8086 does. As z8086's author points out, the copyright status of that microcode is open.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
