# Birdie King / Birdie King 2 / Birdie King 3

Taito, 1982 to 1984. An arcade core for MiSTer FPGA.

Taito's golf games, played with a trackball: roll it for the direction and the strength of each stroke, and mind the crow.

<img src="screenshot.png" alt="Birdie King / Birdie King 2 / Birdie King 3" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Birdie King / Birdie King 2 / Birdie King 3" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_3.png" alt="Birdie King / Birdie King 2 / Birdie King 3" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Birdie King | `bking` |
| Birdie King 2 | `bking2` |
| Birdie King 3 | `bking3` |

The game is made for an upright monitor turned counter-clockwise for Birdie King, and clockwise for Birdie King 2 and 3. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Aim and stroke | Trackball or mouse, analog stick, or the directions on the pad |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service, Tilt, Pause (added), Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Trackball Speed** (added): Normal, Fast, Faster, Slow. It also sets the speed of the stick and the directions.
- **Sound**: Board, or Unfiltered (added), which leaves out the filters of the sound board.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Birdie King ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 59.19 Hz: coin, start, strokes made with the directions, and pause were fine, with Flip Screen on and off. Birdie King 2 and 3 ran on a MiSTer over HDMI with a coin, Start and several strokes, and have not run on a CRT yet. A real trackball has not been tried.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The loudness of the music against the other sounds is calculated from the part values of the schematics. It has not been compared with a real machine.
- On the first hole of Birdie King 3 the crow flies away after about 28 seconds, and the ball blinks while the game waits for your stroke. Both are the same in MAME.
- The boards of Birdie King and Birdie King 3 are assumed to have the same circuits as Birdie King 2, whose schematics are known.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/bking.cpp` | board description | Mike Balfour, Zsolt Vasvari | BSD-3-Clause |
| `src/mame/shared/taito68705.cpp` | microcontroller of Birdie King 3 | David Haywood, Vas Crabb | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Birdie King II manual, Taito 1983: schematics of all three boards

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/t80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.
* `rtl/mc68705p3.v`: 68705 from [Arcade-TaitoSystemSJ_MiSTer](https://github.com/MiSTer-devel/Arcade-TaitoSystemSJ_MiSTer), GPL-3.0. The file names no author. Its timer was changed for this core.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
