# Dai-Fugo

Seta Kikaku / Sega (Esco Trading Co license), 1983. An arcade core for MiSTer FPGA.

A Japanese card game for one or two players. The text is Japanese.

<img src="screenshot.png" alt="Dai-Fugo" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Daifugo (Japan) | `daifugo` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Play Card | A |
| Yes | B |
| No / Pass | X |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the protection as not emulated. The small processor that reads the coins and keys was never dumped, so MAME uses the changed program of a sister game.

**In this core:**

- **That processor is an imitation here,** written from what the main program expects. The game plays from the coin to the end.
- **Difficulty:** MAME has Normal and Hard the wrong way round. The order here is the one in the program.

**Still a guess or not solved:**

- Nobody can say that every detail is that of the real board. The other protection gives only the values the program asks for, as in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The program of the board's input processor was never read out. The core imitates it.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/seta/speedatk.cpp` | board description | Angelo Salese, Pierpaolo Prazzoli, Takahiro Nogi | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
