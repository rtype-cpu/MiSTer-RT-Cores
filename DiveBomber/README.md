# Dive Bomber Squad

Konami, 1989. An arcade core for MiSTer FPGA.

Konami's dive bomber game with rotating ground layers, a prototype that was never sold.

<img src="screenshot.png" alt="Dive Bomber Squad" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Kyuukoukabakugekitai - Dive Bomber Squad (Japan, prototype) | `divebomb` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** the game has a known issue.

- **Kyuukoukabakugekitai - Dive Bomber Squad (Japan, prototype).** Never finished by its maker: the plane is missing from level 4 on, and bosses can't hurt you.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Button 3 | X |
| Start, 1 player | Start |
| Start, 2 players | Select |
| Coin | R |
| Service | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on two cabinets with 15 kHz CRTs: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The program was never finished: from level 4 on the plane and the cockpit are missing, as in MAME, and bosses can't hurt the player.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/konami/divebomb.cpp` | board description | David Haywood, Phil Bennett | BSD-3-Clause |
| `src/devices/video/k051316.cpp` | picture | Fabio Priuli, Acho A. Tang, R. Belmont | BSD-3-Clause |
| `src/devices/sound/sn76496.cpp` | sound | Nicola Salmoria | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
