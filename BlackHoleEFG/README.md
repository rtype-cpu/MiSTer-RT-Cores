# Black Hole (EFG Sanremo)

EFG Sanremo, 1981. An arcade core for MiSTer FPGA.

A ladder game from Italy in the style of Space Panic: dig holes, let the monsters fall in and fill the holes again. It is not the other Black Hole, which runs on Galaxian boards.

<img src="screenshot.png" alt="Black Hole (EFG Sanremo)" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Black Hole (EFG Sanremo) | `blackhol` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** the game has a known issue.

- **Black Hole (EFG Sanremo).** No sound at all: nobody has documented the sound circuit.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Dig | A |
| Fill | B |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin 1 | Select |
| Coin 2 | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The scores at the top were half cut, so H Position has to be set for each monitor.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME plays this game without sound and calls one switch unknown.

**In this core:**

- **The unknown switch** gives a bonus life at 5000 points. The program shows it, and the menu names it.
- **Coins:** the program adds a coin each time it looks and sees the coin line low, and then clears it. So a press is held here until the program clears it. MAME makes each press one picture long instead.

**Still a guess or not solved:**

- **There is still no sound.** The program starts its sounds with a few output bits, but what they sounded like is not known.
- The picture timing is that of other boards with this processor and crystal, 59.64 Hz. MAME has 60 Hz, also a guess.
- Which colour each of the three picture ROMs stands for is taken from MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- There is no sound. The board has a sound circuit, but nobody has described or recorded it.
- The controls are 4-way. The board needs a real 4-way joystick, and the core adds that the newer of two directions counts.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/efg8080.cpp` | board description | hap | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Photos of the board: the clock of the processor and the picture circuit
* Intel 8080A data sheet: the processor is written from it

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/cpu8080.sv`: 8080A processor, written for these cores

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
