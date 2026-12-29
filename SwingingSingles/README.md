# Swinging Singles

Yachiyo Denki / Entertainment Enterprises, 1983. An arcade core for MiSTer FPGA.

A maze game with cartoon sex scenes. The game is for adults only. MAME lists this game as not working.

<img src="screenshot.png" alt="Swinging Singles" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Swinging Singles | `ssingles` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Shoot | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **Game Speed** (added): As on the Board, Smooth 5% Slower. See Known issues.
- **Colours (both guessed)**: MAME 0.289, MAME 0.276.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT at the full game speed: coins, start, steering, shooting and pause were fine. The picture was steady and never torn, with a small extra step in movement about three times a second. V Position was at +2. Not tried on the cabinet: a two-player game, the house, and the setting *Smooth 5% Slower* in this build.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours as wrong and the sound as imperfect, because the speech is silent.

**In this core:**

- **Speech:** the format of the speech ROMs was worked out, so the core plays the phrases.

**Still a guess or not solved:**

- **All colours are a guess.** The colour PROMs were never read out and no photo of a running board was found. The menu has both sets that MAME has used.
- The speed and loudness of the speech are guesses.

This core builds on the work of the MAME authors named below.

## Known issues

- The colour PROMs were never read out, so all colours are guesses.
- The board's own picture rate of 64.5 Hz is too fast for a 15 kHz monitor. The game runs at that speed, and the core shows its newest complete picture 61 times a second, so three or four pictures a second are not shown. With *Game Speed* on *Smooth 5% Slower* every picture is shown, but the game and its music are 5% slower than on the board.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/yachiyo/ssingles.cpp` | board description | Tomasz Slanina | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
