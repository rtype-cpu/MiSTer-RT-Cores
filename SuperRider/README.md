# Super Rider

Taito (Venture Line license), 1983. An arcade core for MiSTer FPGA.

Ride a motorbike along split roads and jump over what is in the way.

<img src="screenshot.png" alt="Super Rider" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Super Rider | `suprridr` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Accelerate | A |
| Jump | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Service | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, both starts, play and a long pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. Its notes suspect a separate sound circuit, because the program writes to three odd addresses.

**In this core:**

- **Those writes** are most likely slips in the program. The addresses have two digits swapped against its list of sounds to play, so these sounds would be missing on the real board too.

**Still a guess or not solved:**

- The clocks of the sound chips are taken from related boards.

This core builds on the work of the MAME authors named below.

## Known issues

- The manual names one button, but the program needs two: Accelerate and Jump.
- Fading notes at the end of a turn get quiet a little faster than in MAME.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/suprridr.cpp` | board description | Aaron Giles | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Super Rider manual sheet: switches and connector

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
