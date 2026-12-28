# Ping-Pong King

Taito America Corporation, 1985. An arcade core for MiSTer FPGA.

Table tennis on the board of Taito's Gladiator.

<img src="screenshot.png" alt="Ping-Pong King" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Ping-Pong King | `ppking` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | X |
| Pause (added) | L |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Speech filter (sister board)**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. The three small processors for the coins and the link were never read out, and some coins get lost.

**In this core:**

- **Those three processors** were written new, from what the programs expect. Both coin slots work and no coin is lost.
- **Voice:** its loudness follows the program.

**Still a guess or not solved:**

- What is inside the real chips is not known. The balance of voice, music and effects is a guess.

This core builds on the work of the MAME authors named below.

## Known issues

- Three small processors on the board were never read out. The core has its own versions, written from what the programs expect.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/gladiatr.cpp` | board description | Victor Trucco, Steve Ellenoff, Phil Stroffolino, Tatsuyuki Satoh, Tomasz Slanina, Nicola Salmoria, Vas Crabb | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Schematics of the sister board P0-003: sound filters and levels

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/jt12`: YM2203 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nemesis and Alexey Khokholov (Nuke.YKT)
* `rtl/mc6809is.v`: 6809 by Greg Miller, BSD licence, see [mc6809_LICENSE.md](rtl/mc6809_LICENSE.md)

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
