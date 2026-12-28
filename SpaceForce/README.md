# Space Force / Meteoroids

Venture Line, 1980. An arcade core for MiSTer FPGA.

Venture Line's space games of 1980 and 1981, among them two with asteroids.

<img src="screenshot.png" alt="Space Force / Meteoroids" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Space Force / Meteoroids" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Meteoroids | `meteor` |
| Meteors | `meteors` |
| Space Force | `spcforce` |
| Space Force (set 2) | `spcforc2` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | X |
| Pause (added) | L |
| Service | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

All four games ran on a cabinet with a 15 kHz CRT without a fault.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours of all versions as imperfect.

**In this core:**

- **Colours** follow a newer version of MAME's source from October 2026, where they were corrected. The title is yellow, not cyan.
- **Sound:** the program waits for a signal of the sound chips. MAME gives it a random one, the core the real one.

**Still a guess or not solved:**

- A video of a real Meteors board shows moving stars behind the picture. How it makes them is not known, so they are missing here and in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- A real Meteors board shows moving stars behind the picture. How it makes them is not known, so they are missing.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/spcforce.cpp` | board description | Zsolt Vasvari | BSD-3-Clause |
| `src/devices/sound/sn76496.cpp` | sound | Nicola Salmoria | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
