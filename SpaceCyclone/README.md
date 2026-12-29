# Space Cyclone

Taito, 1980. An arcade core for MiSTer FPGA.

An early Taito shooter with speech.

<img src="screenshot.png" alt="Space Cyclone" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Space Cyclone (Japan) | `scyclone` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Shot and Blast Sounds**: the made-up sounds, on or off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT without a fault. With Shorter Picture on, the whole picture was visible.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect: shots, explosions and the saucer are silent. It also marks that the picture doesn't turn for the second player at a cocktail table.

**In this core:**

- **Cocktail table:** the program sets a bit when player 2 plays, which MAME ignores. The core turns the picture then, as other Taito boards do.
- **Missing sounds:** the program shows when each of the two sound chips has to play, but the parts around the chips are not known. The core plays sounds that were made up for it.
- **Collisions** are collected while the picture is drawn, as on a board. MAME looks once at the finished picture.

**Still a guess or not solved:**

- The shot, explosion and saucer sounds are a guess and can be switched off. Nobody has compared them with a real machine.
- The speed of the speech is the number that MAME took from a recording.

This core builds on the work of the MAME authors named below.

## Known issues

- No schematic of the board was found.
- The sounds of shots, explosions and the saucer are made up, because the parts around the sound chips are not known. They can be switched off in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/scyclone.cpp` | board description | David Haywood | BSD-3-Clause |
| `src/devices/sound/hc55516.cpp` | sound | Aaron Giles, Jonathan Gevaryahu | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
