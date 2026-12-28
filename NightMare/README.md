# Night Mare

E.F.O., 1982. An arcade core for MiSTer FPGA.

A Spanish maze game: help Chuby through the maze and past the insects, with ink as the weapon.

<img src="screenshot.png" alt="Night Mare" width="336" height="448">

A maze during play, with the colours of the original board. The picture was drawn by the core in simulation.

## Versions

| Game | MAME set |
| --- | --- |
| Night Mare (Spain) | `nightmare` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | stick |
| Ink | A |
| Jump | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Coin, second slot | X |
| Pause (added) | L |
| Service, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Refresh Rate**: the original rate is 50 Hz, which many arcade monitors don't hold. 54 Hz and 60 Hz are added and make the game about 8% and 19% faster.
- **Colors**: the original board's colours or MAME's.
- **Shorter Picture** (added) sends the same picture in 6% or 12% less time per line, for tubes that hide its edges.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.
- **Save Settings and Scores** saves both at once. They are also saved when the menu is opened.

## Tested

Ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.66 Hz, set to 60 Hz: full games, start of a two-player game, pause and flip.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The refresh rate of the original board is not known for certain. 50 Hz follows MAME.
- The speech is the only sound the game has.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/efo/nightmare.cpp` | board description, main crystal, how the two pictures are joined | Tomasz Slanina, Roberto Fresca | BSD-3-Clause |
| `src/devices/video/tms9928a.cpp` | video chips, and the MAME colour setting | Sean Young, Nathan Woods, Aaron Giles, Wilbert Pol, hap | BSD-3-Clause |
| `src/devices/sound/tms5220.cpp` | speech chip | Frank Palazzolo, Aaron Giles, Jonathan Gevaryahu, Raphael Nabet, Couriersud, Michael Zapf | BSD-3-Clause |
| `src/devices/sound/tms5110r.hxx` | tables of the speech chip | Frank Palazzolo, Couriersud, Jonathan Gevaryahu | BSD-3-Clause |
| `src/devices/cpu/cosmac/cosmac.cpp` | CDP1802 processors, for comparison | Curt Coder | BSD-3-Clause |
| `src/devices/machine/sda2006.cpp` | settings memory | Tomasz Slanina | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Night Mare service manual, Playmatic, 30 pages: schematics of the Video IV and Sound-3 boards and the monitor. Inputs, interrupts and clocks were checked against it, and the colours are worked out from it.
* Texas Instruments TMS9928A data manual, table 2-3: colour levels of the video chip

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
