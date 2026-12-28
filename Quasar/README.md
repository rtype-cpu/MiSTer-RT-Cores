# Quasar

Zaccaria / Zelco, 1980. An arcade core for MiSTer FPGA.

A space game in several phases by Zaccaria, on the board that followed Galaxia.

<img src="screenshot.png" alt="Quasar" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Quasar (set 1) | `quasar` |
| Quasar (set 2) | `quasara` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Fire | A |
| Forward | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin A | Select |
| Pause (added) | L |
| Coin B, Service, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Screen rate**: Original 50.5 Hz, 55.5 Hz (added).
- **Game speed**: Circuit diagram, As MAME (added).
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Set 1 ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Set 2 has only run in simulation. On one 15 kHz tube turned clockwise, the whole picture was visible.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. The sound of the enemy's shot is missing.

**In this core:**

- **That sound** comes from a small timer on the sound board, which the core has from the circuit diagram in the original manual.
- **Picture and collisions** follow the diagram too.

**Still a guess or not solved:**

- **Speed:** with the timing of the diagram parts of the game run faster than in MAME, whose value was chosen from a video of a board. The menu has both.

This core builds on the work of the MAME authors named below.

## Known issues

- The original picture rate of 50.5 Hz is too slow for many monitors. The menu adds 55.5 Hz, which makes the game about 10% faster.
- Parts of the game run faster than in MAME, because the core follows the circuit diagram. MAME's speed is in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/zaccaria/quasar.cpp` | board description | Mike Coates, Pierpaolo Prazzoli | BSD-3-Clause |
| `src/devices/machine/s2636.cpp` | chip behaviour | Vas Crabb | BSD-3-Clause |
| `src/devices/cpu/s2650/s2650.cpp` | processor | Juergen Buchmueller | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Quasar manual, Zaccaria: circuit diagrams

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
