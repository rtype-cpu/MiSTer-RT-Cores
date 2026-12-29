# Route 16 / Speak & Rescue

Sun Electronics, 1980 and 1981. An arcade core for MiSTer FPGA.

Two games by Sun Electronics, later known as Sunsoft: the maze chase Route 16, and Speak & Rescue, also known as Stratovox, one of the first games that talks.

<img src="screenshot.png" alt="Route 16 / Speak & Rescue" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Route 16 / Speak & Rescue" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Route 16 | `route16` |
| Route 16 (Centuri, Set 1) | `route16a` |
| Route 16 (Centuri, Set 2) | `route16b` |
| Route 16 (Centuri, Set 3) | `route16c` |
| Route 16 (Sun Electronics, Set 2) | `route16d` |
| Route 16 (bootleg) | `route16bl` |
| Route X (bootleg, Set 1) | `routex` |
| Route X (bootleg, Set 2) | `routexa` |
| Space Echo (Set 1) | `spacecho` |
| Space Echo (Set 2) | `spacecho2` |
| Speak & Help | `speakhlp` |
| Speak & Rescue | `speakres` |
| Speak & Rescue (bootleg) | `speakresb` |
| Stratovox (Set 1) | `stratvox` |
| Stratovox (Set 2) | `stratvoxa` |
| Stratovox (bootleg) | `stratvoxb` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Speed | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service | X |
| Pause (added) | L |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Route 16 and Speak & Rescue ran on a cabinet with a 15 kHz CRT: coins, start and play were fine. Route 16 was fully visible with Shorter Picture on. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of **Space Echo** and **Speak & Help** as imperfect. The other versions have no such mark. For Route 16, MAME changes the program so that it doesn't ask its protection chip.

**In this core:**

- **Route 16** runs with its unchanged program. The core answers in place of the protection chip.
- **Speech and explosion** go through the filters of the Stratovox schematics.

**Still a guess or not solved:**

- The chip itself was never read out, so the answers are worked out from what the program accepts.
- The speed of the speech in Space Echo and Speak & Help is MAME's guess.

This core builds on the work of the MAME authors named below.

## Known issues

- Route 16 asks a small protection chip whose program was never read out. The core gives the answers that the game accepts.
- How loud the explosion, the speech and the music are against each other was set with knobs on the board, so it is a guess.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/sunelectronics/route16.cpp` | board description | Zsolt Vasvari | BSD-3-Clause |
| `src/devices/sound/sn76477.cpp` | sound | Zsolt Vasvari | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Stratovox manual: complete schematics
* Route 16 manual: schematics, sheets 1 to 4 of 8

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
