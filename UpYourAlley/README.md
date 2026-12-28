# Up Your Alley / Alley Master

Cinematronics, 1987. An arcade core for MiSTer FPGA.

Two bowling games by Cinematronics with a big player and an analog stick. An SDRAM module is needed.

<img src="screenshot.png" alt="Up Your Alley / Alley Master" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Up Your Alley / Alley Master" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Alley Master | `alleymas` |
| Up Your Alley | `upyoural` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | analog |
| Arrow Left | A |
| Arrow Right | B |
| Man Left | X |
| Man Right | Y |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Pause (added) | L |
| Coin 2, Service | not set, choose your own buttons |

**Initials in Up Your Alley:** the marker follows the stick only while you hold it, and goes back to ERASE when you let go. Press Start to confirm.

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Narrow Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Picture Rate**: 15.7 kHz 60 Hz, 16.9 kHz 66 Hz.
- **Pad Stick Speed**: Normal, Slow, Fast.
- **Trackball Speed**: 1x, 1/2x, 2x, 4x.
- **Throw**: Down then Up, Up then Down.
- **Pause in this menu**: On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Both games ran on a cabinet with a 15 kHz CRT. Score and letters were whole.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The board's own picture rate of 66 Hz is too fast for a 15 kHz monitor. The core shows the newest complete picture 60 times a second.
- Up Your Alley starts with an empty player list, as its service menu leaves it. The program needs that once.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/cinematronics/leland.cpp` | board description | Aaron Giles, Paul Leaman | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Board drawings of the Leland / Cinematronics main board 81-12170

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
