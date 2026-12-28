# Space Bugger

Game-A-Tron, 1981. An arcade core for MiSTer FPGA.

Shoot bugs to the left and right from a lift in the middle. MAME lists this game as not working.

<img src="screenshot.png" alt="Space Bugger" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Space Bugger (set 2) | `sbuggera` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way vertical stick |
| Fire Left | A |
| Fire Right | B |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Line Rate**: 15.7 kHz, 16.2 kHz.
- **Colors (guess)**: RGB, BGR.
- **Blinking (guess)**: Off, On.
- **Sound Speed (guess)**: 187.5 kHz, 200 kHz.
- **CRT H Position and CRT V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the version used here as having wrong colours: they are random there. The other version has a badly dumped ROM and is not supported.

**In this core:**

- **Colours:** the board has no colour PROM, but each character has a colour byte. The program uses its first three bits as eight plain colours, and the next three fit a background colour.

**Still a guess or not solved:**

- This reading comes from the program. Which bit is red and which is blue is not known, so the menu can swap them.
- The speed and pitch of the sound are MAME's guesses or close to them.

This core builds on the work of the MAME authors named below.

## Known issues

- The colours, the blinking and the speed of the sound are guesses. All three can be changed in the menu.
- Only set 2 is included. A ROM of the main set is badly dumped.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/gametron/sbugger.cpp` | board description | David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
