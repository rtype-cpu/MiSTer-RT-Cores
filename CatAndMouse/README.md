# Cat and Mouse

Zaccaria, 1982. An arcade core for MiSTer FPGA.

Zaccaria's Cat'n Mouse, a chase on a board that grew out of Laser Battle.

<img src="screenshot.png" alt="Cat and Mouse" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Cat and Mouse (type 01 program) | `catnmousa` |
| Cat and Mouse (type 02 program) | `catnmous` |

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
| Coin B, Coin C, Service, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Screen rate**: Original 50.5 Hz, 55.5 Hz (added).
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

The type 02 version ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The score line at the bottom was slightly cut. Type 01 has only run in simulation. On one 15 kHz tube turned clockwise, the picture fitted at 55.5 Hz with Shorter Picture and V Position -7.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect, because nobody has traced the sound board. Its connections were worked out from the sound program, and some of them are guesses.

**In this core:**

- The core uses the same connections as MAME. The sound was not solved further.
- **Reset:** the game's sound reset also resets the sound chips and the chip that drives them, as MAME's source says the line does. MAME itself resets only the processor.
- **Processor speed and timing** follow the circuit diagram of the sister game Lazarian. The game keeps its pace, only the start-up test takes longer.

**Still a guess or not solved:**

- How loud each voice is, and the filters of the board, which are missing here and in MAME.
- The sound was compared with MAME only, not with a real board.

This core builds on the work of the MAME authors named below.

## Known issues

- The original picture rate of 50.5 Hz is too slow for many monitors. The menu adds 55.5 Hz, which makes the game about 10% faster.
- The connections of the sound board follow MAME. No circuit diagram of it is known.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/zaccaria/laserbat.cpp` | board description | Vas Crabb | BSD-3-Clause |
| `src/devices/cpu/s2650/s2650.cpp` | processor | Juergen Buchmueller | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Lazarian manual, Zaccaria: circuit diagrams of the sister board
* Signetics data sheets of the picture and sound chips
* Motorola 6800 data sheet

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
