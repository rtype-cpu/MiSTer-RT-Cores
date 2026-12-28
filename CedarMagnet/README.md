# A Day In Space / War Mission

EFO SA / Cedar, 1987. An arcade core for MiSTer FPGA.

Two shooters from Spain that the board loads from a floppy disk. An SDRAM module of 32 MB or more is needed.

<img src="screenshot.png" alt="A Day In Space / War Mission" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="A Day In Space / War Mission" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| A Day In Space | `mag_day` |
| War Mission | `mag_war` |
| War Mission (WM 09-04-87) | `mag_wara` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Fire 2 | B |
| Fire 3 | X |
| Start, 1 player | Start |
| Start, 2 players | Y |
| Coin 1 | Select |
| Coin 2 | R |
| Pause (added) | L |
| Test | not set, choose your own buttons |

## Settings

- **Picture rate**: 55 Hz, 50 Hz (original).
- **Game speed**: 55 Hz (smooth), 50 Hz (original).
- **Flip screen** (added): Off, On.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Test button (next page)**
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

A Day In Space and War Mission ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 55.41 Hz: coin, start, moving, fire and pause were fine. The games played in War Mission were under a minute each, with about 4 minutes of demo. Colours were compared by eye only. The other version of War Mission has only run in simulation. On one 15 kHz tube turned clockwise, the whole picture was visible with Shorter Picture at 12%.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics and the sound as imperfect. It has to take the copy protection out of the games, and its notes doubt the speed of the samples.

**In this core:**

- **Copy protection:** both checks get the answer that the programs expect, so the games run unchanged.
- **Samples:** the timer that sets their speed follows the chip's manual.
- **Scores** are saved, as the board saved them on its disk.
- **Moving objects:** the interrupt and the memory bank of their processor follow MAME's corrections of September 2026, which came after 0.289.

**Still a guess or not solved:**

- No schematics are known. The clocks and the loudness were taken from the programs or assumed.

This core builds on the work of the MAME authors named below.

## Known issues

- The original picture rate is 50 Hz. The menu's default is 55 Hz, for arcade monitors.
- A Day In Space misses a press of Start now and then. The program does that itself, also in MAME. Release the button and press again.
- In War Mission the credit text can stay behind on the start screen. That is the original program too.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/efo/cedar_magnet.cpp` | board description | David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Wiring manual of the machine

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
