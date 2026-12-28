# Oh! Paipee

Nichibutsu, 1989. An arcade core for MiSTer FPGA.

A mahjong puzzle game by Nichibutsu. The text is Japanese. The game is for adults only. An SDRAM module is needed.

<img src="screenshot.png" alt="Oh! Paipee" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Oh! Paipee (Japan 890227) | `ohpaipee` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Button 1 | A |
| Button 2 | B |
| Coin 1 | Select |
| Coin 2 | R |
| Service | Y |
| Pause (added) | L |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Blitter Speed** (added): Normal, Fast.
- **Service Switch**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. With Shorter Picture at 12% the whole picture was visible.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics as imperfect. It changes the program to skip the test of the protection, and turning the picture round is not perfect.

**In this core:**

- **Protection:** the unchanged program reads the protection chip and goes on.
- **Turned picture:** both layers turn. In MAME only one does.

**Still a guess or not solved:**

- How the protection chip is read and how long the board needs to draw are guesses.

This core builds on the work of the MAME authors named below.

## Known issues

- The speed at which the board draws pictures is not known. MAME's is used, a faster one is in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/nichibutsu/nbmj8900.cpp` | board description | Takahiro Nogi | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jtopl`: YM3526 and YM3812 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nuke.YKT and Andete

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
