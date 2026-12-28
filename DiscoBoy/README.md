# Disco Boy / DJ Girl

Soft Art / Promat, 1993. An arcade core for MiSTer FPGA.

A two-player action game in which bubbles are popped with balls. The game is for adults only.

<img src="screenshot.png" alt="Disco Boy / DJ Girl" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| DJ Girl (Promat license) | `djgirl` |
| Disco Boy | `discoboy` |
| Disco Boy (Promat license) | `discoboyp` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Shoot | A |
| Jump | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2 | X |

## Settings

- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Music Pitch**: Normal, Low (as in MAME).
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT. It fitted best with Shorter Picture at 6% and V Position +3.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. Its notes say that the samples are too loud or too quiet.

**In this core:**

- **Pitch of the music:** many tunes are the same as in a copy of Pang. The core uses 3.75 MHz for the music chip, measured on another board with the same crystals. MAME's guess is six semitones lower than Pang. The menu has both.
- **Backgrounds:** one tile comes from the other ROM. In MAME a copyright sign appears in some pictures.

**Still a guess or not solved:**

- The balance of music and samples is still MAME's. No recording of a real board was found.

This core builds on the work of the MAME authors named below.

## Known issues

- The pitch of the music is not certain. The menu has the core's and MAME's.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/discoboy.cpp` | board description | David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jtopl`: YM3526 and YM3812 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nuke.YKT and Andete

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
