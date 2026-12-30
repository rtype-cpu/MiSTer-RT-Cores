# Marine Date

Taito, 1981. An arcade core for MiSTer FPGA.

An octopus looks for its partner through a sea maze. Built for a trackball.

<img src="screenshot.png" alt="Marine Date" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Marine Date | `marinedt` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** the game has a known issue.

- **Marine Date.** Silent unless you switch on the invented tune. The octopus may die by mistake, as in MAME; setting *Octopus Touch* to *Round* should prevent most of that.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Ink | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | L |
| Service | Y |
| Pause (added) | X |
| Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Stick Speed**: Normal, Slow, Fast, Fastest.
- **Trackball Speed**: 1x, 1/2x, 2x, 4x.
- **Octopus Touch**: MAME, Round (guess).
- **Music (invented sound)**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: play and pause were fine, both settings of *Octopus Touch* worked, and settings are saved.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME 0.289 marks this game as *not working*, with imperfect colours and no sound. Its newest source no longer calls it not working. The notes say that the octopus sometimes gets stuck and dies when it should not.

**In this core:**

- The game itself follows MAME's newest source, checked in whole games.
- **Score:** the background behind the score is black here. The colour PROM has shades only for the play field.
- **Settings:** a switch that MAME calls unknown was found to set the score for the extra life.

**Still a guess or not solved:**

- **There is still no original sound.** The sound board is analogue and no schematic was found. The menu can add an invented tune, off by default.
- **The octopus** can get stuck and die by mistake, as MAME's notes describe. In simulation this is rare: when he stops right at a reef, his resting picture may touch it, and then hardly any shot gets him out until the shark comes. By default the core uses the same collision area as MAME 0.289. The area on the real board is not known.
- **Octopus Touch: Round** is a guess made for this core, off by default, and not known original behaviour. He then touches the reefs with a small disc the size of his head, taken from a PROM of the board (mg16) that MAME doesn't use. In simulation the deaths at a reef were gone. He can still get stuck just under the surface at a side wall. One thing speaks against the guess: the game never switches on the bit that may belong to this PROM.
- The colours and the exact place of the objects are MAME's estimates.

This core builds on the work of the MAME authors named below.

## Known issues

- The sound board is not documented, so the core is silent. An invented tune can be switched on in the menu.
- The colours follow MAME, which matched them by eye.
- The octopus can get stuck and die although he has shots left. *Octopus Touch* on *Round* should prevent most of that, see above.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/marinedt.cpp` | board description | Angelo Salese | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Crazy Balloon drawings, Taito: its processor board has the same numbers as the lower board of Marine Date. No schematics of the whole game are known

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
