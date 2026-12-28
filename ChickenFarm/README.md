# Chicken Farm

LAI Games, 1999. An arcade core for MiSTer FPGA.

A ticket game for one player: look through the eggs and send each one to the pan, the trash or the nest.

<img src="screenshot.png" alt="Chicken Farm" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Chicken Farm | `cfarm` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 3 buttons |
| Eat (Red) | A |
| Trash (Blue) | B |
| Farm (Yellow) | X |
| Coin | Select |
| Pause (added) | L |
| Service | R |
| Test | Y |
| Ticket Notch | not set, choose your own buttons |

## Settings

- **Picture Rate**: 60.0 Hz (15.8 kHz), 61.2 Hz (16.1 kHz).
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Ticket Dispenser**: Full, Empty.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The ticket dispenser is imitated by the core.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/ice/lethalj.cpp` | board description | Aaron Giles | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Chicken Farm operator's manual: connector list and wiring
* Texas Instruments TMS34010 User's Guide, 1988

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/tms34010`: TMS34010 by Kevin Coleman, with the timing work of Chris Watson, MIT licence

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
