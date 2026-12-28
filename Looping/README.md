# Looping / Sky Bumper

Video Games GmbH / Venture Line, 1982. An arcade core for MiSTer FPGA.

Fly a plane that can loop, and shoot your way through. Sky Bumper runs on the same board.

<img src="screenshot.png" alt="Looping / Sky Bumper" width="336" height="448">

Looping. A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Looping (Europe) | `looping` |
| Looping (US, set 1) | `loopingu` |
| Looping (US, set 2) | `loopingua` |
| Looping (US, set 3) | `loopingub` |
| Looping (US, set 4) | `loopinguc` |
| Sky Bumper | `skybump` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Fly | stick up and down |
| Fire | A |
| Speed | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Coin, second slot | X |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) uses the board's own flip, which has no switch there.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Looping and Sky Bumper ran on a cabinet with a 15 kHz CRT at 16.0 kHz and 60.6 Hz: picture and controls were fine. The US versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks one version, **Looping (US, set 4)**, as *not working*, because it restarts itself about every five minutes. All versions are marked as having imperfect sound.

**In this core:**

- **Speech:** in MAME the speech chip's signal can stay on after a reset command, and repeated phrases are then left out. Here they are spoken as often as the program asks.
- **Picture and processor waits** follow the schematics.

**Still a guess or not solved:**

- **Set 4 still restarts about every five minutes of play here too.** It keeps asking the protection chip and gives up when it gets the same answer eleven times. Whether a real board does this is not known. The other versions stop asking.
- One resistor is missing in the drawing, so the loudness of music against speech is a guess.

This core builds on the work of the MAME authors named below.

## Known issues

- Looping (US, set 4) restarts itself about every 5 minutes. That is the original program.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/videogames/looping.cpp` | memory map, inputs, DIP switches | Phil Stroffolino | BSD-3-Clause |
| `src/devices/cpu/tms9900/tms9995.cpp` | main processor | Michael Zapf | BSD-3-Clause |
| `src/devices/cpu/tms9900/tms9900.cpp`, `tms9980a.cpp` | sound processor | Michael Zapf | BSD-3-Clause |
| `src/devices/sound/tms5220.cpp` | speech chip | Frank Palazzolo, Aaron Giles, Jonathan Gevaryahu, Raphael Nabet, Couriersud, Michael Zapf | BSD-3-Clause |
| `src/devices/sound/tms5110r.hxx` | tables of the speech chip | Frank Palazzolo, Couriersud, Jonathan Gevaryahu | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* [Looping schematics](https://www.arcade-museum.com/manuals-videogames/L/Looping.pdf), Video Games GmbH, with the "I/O-Speech-Sound-Board" of March 1982: wait states, video board and the analogue sound part

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/cpu/t400`: COP420 by Arnim Laeuger, BSD style licence in the files. Two lines for his test bench were taken out of `t400_pmem_ctrl.vhd` and `t400_stack.vhd`.
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changed: volume levels from Matthew Westcott's public domain measurement of the chip, and register 13 restarts the envelope's counter.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
