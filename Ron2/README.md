# Futari Mahjong Ron II

Sanritsu, 1981. An arcade core for MiSTer FPGA.

Two-player mahjong with a speaking machine. MAME lists it as not working and has other colours. The text is Japanese.

<img src="screenshot.png" alt="Futari Mahjong Ron II" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Futari Mahjong Ron II (set 1) | `ron2` |
| Futari Mahjong Ron II (set 2) | `ron2a` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Press Tile | A |
| Pon | B |
| Chi | X |
| Kan | Y |
| Reach | L |
| Ron | R |
| Start, 1 player | Start |
| Coin | Select |
| Start, 2 players, Open Reach, Nine Tiles, Pause (added) | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Pause in this menu** (added): On, Off.
- **Z80 Clock**: 1.93 MHz, 3.87 MHz as MAME.
- **Voice Speed**: Normal, Slow, Fast, Faster.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Shorter Picture was on. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours as wrong and the sound as imperfect. It uses four fixed colours, and the spoken words are missing.

**In this core:**

- **Colours** come from the board's PROMs and were compared with photos of the screen.
- **Speech:** the program of the sound processor shows how the four words are stored and started. The core plays them.

**Still a guess or not solved:**

- The speed and loudness of the voice are guesses, on the board a trimmer set the speed. The processor speed is a guess too. Both are in the menu.

This core builds on the work of the MAME authors named below.

## Known issues

- The speed of the processor and of the voice are guesses. Both can be set in the menu.
- The voice comes from the ROMs of set 2 for both versions.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/sanritsu/ron.cpp` | board description | Angelo Salese, AJR | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Photos of boards and of the picture: colours

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
