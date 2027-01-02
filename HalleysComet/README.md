# Halley's Comet

Taito America (Coin-It license), 1986. An arcade core for MiSTer FPGA.

Taito's shooter of 1986 about the comet that came that year.

<img src="screenshot.png" alt="Halley's Comet" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Halley's Comet '87 | `halleysc87` |
| Halley's Comet (Japan) | `halleyscja` |
| Halley's Comet (Japan, prototype) | `halleyscjp` |
| Halley's Comet (Japan, rev 1) | `halleyscj` |
| Halley's Comet (US) | `halleysc` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Fire | A |
| Hyperspace | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Coin 2, Service, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Switches marked "hold Start"** (Invincible, Endless Lives, Start Area, Free Play) are the board's own. The game looks at Start once, a quarter of a second after a reset, so Start must already be down then: hold Start and press the MiSTer's user button.
- **Colours**: Board PROM, As in MAME.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

The US version ran on two cabinets with 15 kHz CRTs. The score digits and the status bar were partly cut. On one 15 kHz tube turned clockwise, Shorter Picture fixed that, with both positions at 0. The other versions have only run in simulation.

Hyperspace needs the small ships that fly behind yours, and a game starts with none. It uses one up each time.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect. Its notes list wrong colours of the score, wrong places inside the comet and objects that are not wiped properly.

**In this core:**

- **The picture circuit** follows Taito's own schematics of 1984, which MAME does not use. Stars, nebulas, the comet's wall and the score come before or behind the ship by the board's own priority circuit, as films of two real cabinets show.
- **Colours** use the schematic's three colour PROMs and resistors, which MAME leaves out. The inside of the comet is deep blue, not grey-violet.
- **Sound** has the amplifiers and the filter of the schematic. In MAME all voices are equally loud.
- **The coin and picture interrupts** come from the line counter as on the schematic, in lines 0 and 128. This differs from MAME, which has the picture interrupts in lines 56 and 112.

**Still a guess or not solved:**

- Three custom chips are only boxes on the schematic: the exact sync pulses and the blitter's modes are as in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- Ben Bero Beh, which used the same board, is horizontal and not included.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/halleys.cpp` | board description | Phil Stroffolino, Acho A. Tang | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* [Halley's Comet schematics](https://archive.org/download/new_arcade_pcb_schematics_2026/Halley_s%20Comet%20Schematics.pdf), Taito, October 1984 (W51 00035A to 00038A): picture, colours, interrupts, sound
* Films of two real cabinets ([one](https://www.youtube.com/watch?v=wFL0_sj9IKA), [two](https://www.youtube.com/watch?v=wLc4D2iA51Y)): to check the picture

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/mc6809`: 6809 by Greg Miller, BSD licence

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
