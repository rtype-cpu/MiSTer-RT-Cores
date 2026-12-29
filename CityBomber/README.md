# City Bomber

Konami, 1987. An arcade core for MiSTer FPGA.

Konami's car chase after a robbery: drive through the traffic, shoot, and jump over the cars in your way. An SDRAM module is needed.

<img src="screenshot.png" alt="City Bomber" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| City Bomber (Japan) | `citybombj` |
| City Bomber (World) | `citybomb` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Steer, up is gas | stick, paddle or spinner |
| Shoot | A |
| Jump | B |
| Brake | X |
| Start, 1 player | Start |
| Start, 2 players | R3 |
| Coin 1 | Select |
| Coin 2 | L3 |
| Service | L |
| Gas (wheel mode) | R |
| Pause (added) | Y |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Spinner speed** and **Wheel turns** adjust a spinner or wheel. Set *Device Type* under *DIP Switches* to *Handle* for it.
- **Video memory waits**: as the board, or none, which is MAME's speed.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

The World version ran on a cabinet with a 15 kHz CRT without a fault: coins, start, driving, shooting, jumping and pause were fine, and nothing was cut off. The Japanese version has only run in simulation. The second stage, two players and the wheel have not been tried on a cabinet.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The board makes its processor wait while the picture is drawn. City Bomber's own drawing of that part was not found, so the rule comes from Konami's Nemesis board. *Video memory waits* switches it off.
- How loud the three sound chips are against each other follows MAME.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/konami/nemesis.cpp` | board description | Bryan McPhail | BSD-3-Clause |
| `src/devices/sound/k007232.cpp` | sample player | Nicola Salmoria, Hiromitsu Shioya | BSD-3-Clause |
| `src/devices/sound/k051649.cpp` | wavetable sound chip | Bryan McPhail | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Nemesis schematics, Konami: the lower board and the memory timing

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jtopl`: YM3526 and YM3812 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen, Nuke.YKT and Andete

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE).
