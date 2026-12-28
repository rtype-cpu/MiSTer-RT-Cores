# Galaxia / Astro Wars

Zaccaria / Zelco, 1979. An arcade core for MiSTer FPGA.

Two space shooters by Zaccaria. This Galaxia has nothing to do with Namco's Galaxian.

<img src="screenshot.png" alt="Galaxia / Astro Wars" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Astro Wars (set 1) | `astrowar` |
| Astro Wars (set 2) | `astrowara` |
| Galaxia (set 1) | `galaxia` |
| Galaxia (set 2) | `galaxiaa` |
| Galaxia (set 3) | `galaxiab` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin A | Select |
| Pause (added) | L |
| Coin B | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Screen rate**: 55.5 Hz (added), Original 50.5 Hz.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Galaxia (set 1) ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The fuel bar was slightly cut. Astro Wars has only run in simulation. On one 15 kHz tube turned clockwise, the FULL box at the right end of the fuel bar was off the tube.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound and the graphics as imperfect. It has only the simple tones, not the sound board.

**In this core:**

- **Sound:** the sound board is calculated from the circuit diagram and parts list in the Astro Wars manual.

**Still a guess or not solved:**

- The source of the noise, and whether Galaxia had the same sound board, are not in the documents.
- The width of the objects in Astro Wars is an estimate, and the pattern of the stars is MAME's guess.

This core builds on the work of the MAME authors named below.

## Known issues

- The original picture rate is 50.5 Hz. The menu's default is 55.5 Hz, which makes the game about 10% faster.
- The sound is calculated from the circuit diagram. No recording of a real board was compared.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/zaccaria/galaxia.cpp` | board description | David Haywood, hap | BSD-3-Clause |
| `src/devices/machine/s2636.cpp` | chip behaviour | Vas Crabb | BSD-3-Clause |
| `src/devices/cpu/s2650/s2650.cpp` | processor | Juergen Buchmueller | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Astro Wars manual, Zaccaria: circuit diagram and parts list of the sound board

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
