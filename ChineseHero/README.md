# Chinese Hero / Dynamic Ski

Taiyo System, 1984. An arcade core for MiSTer FPGA.

A fighting game from the makers of Shanghai Kid, and a ski race on a smaller version of its board.

<img src="screenshot.png" alt="Chinese Hero / Dynamic Ski" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Chinese Hero / Dynamic Ski" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Chinese Hero | `chinhero` |
| Chinese Hero (older, set 1) | `chinhero2` |
| Chinese Hero (older, set 2) | `chinhero3` |
| Chinese Heroe (Taito) | `chinherot` |
| Dynamic Ski | `dynamski` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Punch | A |
| Jump-Kick | B |
| Tumbling | X |
| Button 4 | Y |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2, Service | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Chinese Hero and Dynamic Ski ran on a cabinet with a 15 kHz CRT without a fault, Dynamic Ski with two players too. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The crystal of the Dynamic Ski board is not known. The speed follows MAME.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/shangkid.cpp` | board description | Phil Stroffolino | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* [Chinese Hero Operation and Service Manual](https://www.arcade-museum.com/manuals-videogames/C/ChineseHero.man.pdf), Kitco / Taiyo System, 1984, with the schematics of both boards: waits of the two processors, filter of the samples, colour resistors, layer PROM and switch names, where MAME has none or other ones

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
