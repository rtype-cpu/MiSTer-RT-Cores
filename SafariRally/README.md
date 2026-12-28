# Safari Rally

SNK, 1979. An arcade core for MiSTer FPGA.

Drive through the safari park, eat the dots and avoid the animals.

<img src="screenshot.png" alt="Safari Rally" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Safari Rally (World) | `safarir` |
| Safari Rally (Japan) | `safarirj` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Steer | stick |
| Accelerate | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT. Try H Position 5 if the score line is cut off.
- **CPU Clock** switches between 2.0 MHz (inferred) and MAME's 1.5 MHz.

## Tested

The World version ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 61.04 Hz: play, start of a two-player game, pause, flip and reset. The Japan version has only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. It plays recordings in place of the sound chip.

**In this core:**

- **Sound:** the core has the sound chip itself and plays no recordings. The program shows when each sound starts and stops.

**Still a guess or not solved:**

- **How the chip was wired is a guess,** so all pitches and lengths are too.

This core builds on the work of the MAME authors named below.

## Known issues

- The sound is a guess. The sound chip is known, but not how the board wires it.
- A start button works only after the title has been up for some seconds.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/phoenix/safarir.cpp` | memory map, colours, switches | Zsolt Vasvari | BSD-3-Clause |
| `src/mame/phoenix/phoenix.h` | picture timing, taken from Phoenix | Richard Davies | BSD-3-Clause |
| `src/devices/sound/sn76477.cpp` | SN76477 sound chip | Zsolt Vasvari, with thanks to Derrick Renaud | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Intel 8080A data sheet: the processor is written from it

No schematics or manual of this board were found.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/cpu8080.sv`: 8080A processor, GPL-2.0-or-later, from our Warp & Warp core

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
