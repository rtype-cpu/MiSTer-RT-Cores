# Alien Invaders

Forbes?, 1980. An arcade core for MiSTer FPGA.

A small bar-top machine in the style of Space Invaders, in black and white behind coloured foil. MAME lists this game as not working.

<img src="screenshot.png" alt="Alien Invaders" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Alien Invaders | `alinvade` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** the game has a known issue.

- **Alien Invaders.** Silent unless you switch on the tone that MAME made up.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Picture Size**: Full, Board (small).
- **Colours**: Foil, White.
- **Sound (guess by MAME)**: Off, On.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME plays this game, but marks its protection as not emulated and its sound as imperfect. A PROM of the board was never read out.

**In this core:**

- **The missing PROM:** the program shows what it most likely did. It was a part of the picture circuit, not a lock. The core gives the same harmless bytes as MAME.
- **Two players:** MAME lacks some memory, so the second player's shields come back damaged. The core has that memory.

**Still a guess or not solved:**

- **Sound is off by default,** because nobody knows how the board made it. The menu has the tone that MAME made up.
- The processor speed, the picture rate and the colours of the screen foil are guesses.

This core builds on the work of the MAME authors named below.

## Known issues

- The sound follows MAME, which has to guess it.
- The contents of one small PROM were never read out.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/alinvade.cpp` | board description | David Haywood, Mariusz Wojcieszek | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
