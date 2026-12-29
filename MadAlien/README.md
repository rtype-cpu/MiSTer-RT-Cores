# Mad Alien

Data East, 1980. An arcade core for MiSTer FPGA.

Drive through a city and shoot the aliens. The core is written from the schematics in the operator's manual.

<img src="screenshot.png" alt="Mad Alien" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Mad Alien (set 1) | `madalien` |
| Mad Alien (set 2) | `madaliena` |
| Mad Alien (set 2, alt gfx) | `madalienb` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Steer | stick |
| Missile | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service | L |
| Pause (added) | X |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in 6% or 12% less time per line, for tubes that hide its edges. Try 12% with H Position 6 if the score is cut off.
- **Picture Rate** (added): 59.5 Hz in place of the board's own 54.7 Hz, for monitors that don't take that. The game counts pictures, so it runs about 9% faster at this setting. The pitch of the sounds stays the same.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Set 1 ran on two cabinets with 15 kHz CRTs, at the board's own 15.77 kHz and 54.74 Hz and at the added 15.96 kHz and 59.54 Hz: coins, driving, shooting, the tunnel and pauses. The picture was whole at both rates, and changing the rate during play worked. Set 2 has only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The board's own picture rate of 54.74 Hz is the default. Some displays may not accept it, use Picture Rate then.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/madalien.cpp`, `madalien_v.cpp` | CPU board, layout of the pictures | Norbert Kehrer | GPL-2.0-or-later |
| `src/mame/dataeast/madalien_a.cpp` | sound circuit, for comparison | Derrick Renaud | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* [Mad Alien operator's manual](https://archive.org/details/ArcadeGameManualMadalien), Data East: schematics of the motherboard, DSP-1, ROM I/O, back controller and sound board. The CPU board's schematic isn't in it.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* 6502 by Arlet Ottens
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added: volume levels from Matthew Westcott's public domain measurement of the chip

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
