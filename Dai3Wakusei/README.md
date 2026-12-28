# Dai 3 Wakusei / Warp-1 / Runaway

Sun Electronics, 1979. An arcade core for MiSTer FPGA.

Three games of 1979 by Sun Electronics, later known as Sunsoft.

<img src="screenshot.png" alt="Dai 3 Wakusei / Warp-1 / Runaway" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Dai 3 Wakusei | `dai3wksi` |
| Runaway | `runaways` |
| Warp-1 | `warp1` |
| Warp-1 (Taito) | `warp1t` |
| Warp-1 (bootleg, black and white) | `warp1bl` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Test | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Player 2 picture**: Turned (cocktail), Upright (added).
- **Runaway colours**: From the flyer, As MAME.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Dai 3 Wakusei ran on a cabinet with a 15 kHz CRT without a fault. On one tube turned clockwise, everything was visible with Flip Screen, Shorter Picture and H Position -4. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours of **Runaway** as wrong and those of the other games as imperfect. The sound is imperfect in all of them, MAME plays recordings.

**In this core:**

- **Runaway's colours** were read from the photo of the screen on the original flyer. The menu can bring MAME's colours back.
- **Sound** is calculated from the parts of the sound chips and tuned to recordings of a Dai 3 Wakusei board. No recording is in the core.

**Still a guess or not solved:**

- The colours of Dai 3 Wakusei and Warp-1 are MAME's. The colour borders in Runaway are good to about 8 dots.
- Nothing is known about Runaway's own sounds, so it plays those of Dai 3 Wakusei, as in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The screen timing is worked out from sister boards.
- The colours of Runaway are read from a photo on its flyer. MAME's are in the menu too.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/sunelectronics/dai3wksi.cpp` | board description | Hau, Derrick Renaud | BSD-3-Clause |
| `src/devices/sound/sn76477.cpp` | sound | Zsolt Vasvari | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Runaway flyer, Gifu Tokki: photo of the screen, for the colours

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
