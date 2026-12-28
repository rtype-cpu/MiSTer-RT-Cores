# Megadon / Eeekk! and other Epos games

Epos Corporation (Photar Industries license), 1982. An arcade core for MiSTer FPGA.

Epos' Tristar boards of 1982 to 1984 with Megadon, Eeekk!, The Glob, Revenger '84, IGMO and others.

<img src="screenshot.png" alt="Megadon / Eeekk! and other Epos games" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Megadon / Eeekk! and other Epos games" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Beastie Feastie | `beastf` |
| Catapult | `catapult` |
| Eeekk! | `eeekk` |
| IGMO | `igmo` |
| Megadon | `megadon` |
| Revenger '84 (newer) | `revngr84` |
| Revenger '84 (older) | `revenger` |
| Super Glob | `suprglob` |
| The Dealer | `dealer` |
| The Glob | `theglob` |
| The Glob (earlier) | `theglob2` |
| The Glob (set 3) | `theglob3` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way stick |
| Fire | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Test | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Save memory** keeps what the game stores, when the menu is opened or at once.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

All ten working versions came up on a cabinet with a 15 kHz CRT. Megadon and Eeekk! were played, with Shorter Picture on.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks two of these games as *not working*: **Catapult** and the older version of **Revenger '84**. Both have damaged ROM dumps. The other games have no such mark.

**In this core:**

- Nothing could be done for these two. **They don't run here either,** until somebody finds a good set of ROMs. The newer version of Revenger '84 works.

This core builds on the work of the MAME authors named below.

## Known issues

- Catapult's ROM dump is damaged, so it doesn't run.
- The Glob, Beastie Feastie and Eeekk! also exist as Pac-Man versions, which MiSTer's Pac-Man core plays.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/epos.cpp` | board description | Zsolt Vasvari | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* IGMO manual, Epos: schematics of the Tristar 8000. No schematics of the Tristar 9000 are known.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
