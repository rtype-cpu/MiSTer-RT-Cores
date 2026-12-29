# Beam Invader / Dora-chan

Teknon Kogyo, 1979. An arcade core for MiSTer FPGA.

Two related boards of 1979 and 1980: the invaders game Beam Invader with its versions, and the maze game Dora-chan.

<img src="screenshot.png" alt="Beam Invader / Dora-chan" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Beam Invader / Dora-chan" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Beam Invader | `beaminv` |
| CTA Invader | `ctainv` |
| Dora-chan (Japan) | `dorachan` |
| Pacom Invader (set 1) | `pacominv` |
| Pacom Invader (set 2) | `pacominva` |
| World Invader | `worldinv` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** all games of this core have a known issue.

- **Beam Invader.** No sound at all: nobody has documented the sound circuit.
- **CTA Invader.** No sound at all: nobody has documented the sound circuit.
- **Dora-chan (Japan).** No sound at all: nobody has documented the sound circuit.
- **Pacom Invader (set 1).** No sound at all: nobody has documented the sound circuit.
- **Pacom Invader (set 2).** No sound at all: nobody has documented the sound circuit.
- **World Invader.** No sound at all: nobody has documented the sound circuit.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | paddle |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Color Overlay**: On, Off.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **P2 Picture** (added): Cocktail, Upright.
- **P2 Knob**: Own, Shared with P1.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Spinner Speed**: 100%, 200%, 400%, 50%.
- **Spinner Direction**: Normal, Reversed.
- **Pad Speed**: Normal, Slow, Fast, Faster.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Beam Invader, Pacom Invader, CTA Invader, World Invader and Dora-chan ran on a monitor with a 15 kHz CRT without a fault.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks all six games as having no sound. They play otherwise.

**In this core:**

- The games play as in MAME, with corrected names for some settings, read from the programs.

**Still a guess or not solved:**

- **The core is silent too.** Nobody has documented the sound circuit of these boards. A recording or a schematic would help.

This core builds on the work of the MAME authors named below.

## Known issues

- The core is silent. Nobody has documented the sound circuit of these boards, so nothing was invented.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/beaminv.cpp` | board description | Zsolt Vasvari | BSD-3-Clause |
| `src/mame/misc/dorachan.cpp` | board description | Tomasz Slanina | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
