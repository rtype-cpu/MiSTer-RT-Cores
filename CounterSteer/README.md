# Counter Steer

Data East Corporation, 1985. An arcade core for MiSTer FPGA.

A motorbike race on a road that turns and grows with the ride. MAME lists this game as not working.

<img src="screenshot.png" alt="Counter Steer" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Counter Steer (Japan) | `cntsteer` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way, analog stick |
| Full Throttle | A |
| Half Throttle | B |
| Jump | X |
| Start | Start |
| Coin | Select |
| Coin 2 | R |
| Service | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Game Speed**: Normal (1.5 MHz), Fast (2 MHz).
- **Steering with a pad**: Gradual, Direct.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT without a fault. On an upright cabinet, V Position -6 fits best. A sliver of the time's last digit and of the yellow bar at the right stays cut there, and top and bottom are complete.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks this game as *not working*, with imperfect graphics, sound and colours. That does not mean it won't start: the title, the demo and the races already ran in MAME. The mark stays because its authors list open faults, mainly that the game "looks too easy and fast".

**In this core:**

- **Speed:** MAME runs both processors at 2 MHz. This core uses 1.5 MHz, as on other Data East boards of that year with the same crystal and video circuit. The demo rides in the ROM are recordings of the steering. At 1 MHz the rider leaves the road, at 1.5 and 2 MHz the ride follows it.
- **Flags in the title:** older notes speak of wrong graphics. Checked against the graphics in the ROMs, they are drawn correctly, in MAME 0.289 and here.

**Still a guess or not solved:**

- 1.5 MHz is the best estimate, not proven. MAME's 2 MHz is in the menu.
- MAME's notes say the track should flash when time runs out. The program does nothing that would make it flash, and no video of a board was found.
- One sound in the sound test does not stop, as in MAME. The exact timing between the two processors is unknown.

This core builds on the work of the MAME authors named below.

## Known issues

- The speed of the game is not known for certain. Game Speed in the menu has two values.
- The background doesn't flash when the time runs out, as it perhaps should.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/cntsteer.cpp` | board description | Bryan McPhail, Pierpaolo Prazzoli, David Haywood, Angelo Salese, R. Belmont | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Counter Steer flyer: handlebar and throttle

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/mc6809is.v`: 6809 by Greg Miller, BSD licence, see [mc6809_LICENSE.md](rtl/mc6809_LICENSE.md)

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
