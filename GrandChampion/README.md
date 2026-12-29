# Grand Champion

Taito, 1981. An arcade core for MiSTer FPGA.

Taito's race of 1981 from above, through rain, fog, dark tunnels, towns and over bridges, with a wheel, a pedal and a gear lever.

<img src="screenshot.png" alt="Grand Champion" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Grand Champion" width="336" height="448">

Drawn by the core in simulation.

<img src="screenshot_3.png" alt="Grand Champion" width="336" height="448">

Drawn by the core in simulation.

## Versions

| Game | MAME set |
| --- | --- |
| Grand Champion (set 1) | `grchamp` |
| Grand Champion (set 3) | `grchampb` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Wheel | Analog stick, spinner, paddle, or left and right on the pad |
| Gas | A |
| Shift | B |
| Coin | Select |
| Coin B | R |
| Service | X |
| Pause (added) | L |

**Starting and driving:** there is no start button. A race starts by itself about two seconds after a coin. The gas can also be the right stick, up. Shift changes the gear, or use up for high and down for low. At the finish the game is over unless your rank is good enough for an extra race, even with TIME left.

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Line Rate** (added) is for monitors that do not lock at the 16.000 kHz of the board, which is a little above the usual 15.6 to 15.8 kHz. Original (the default) gives 16.000 kHz and 60.61 Hz. 15.75kHz gives 15.754 kHz and 60.59 Hz: the game then runs 0.024% slower, and the pitch of the sound stays the same.
- **Engine Volume**: Normal, Low, Very Low, High. On the board this is a trimmer.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Set 1 ran on a cabinet with a 15 kHz CRT at both line rates. The rate was switched twice during a race, and the picture was steady and centred after each switch. Pause was fine at both rates. Both ends of a race, at TIME 0 and at the finish, and steering, the gear lever and set 3 were seen there with earlier builds. Not tried: a real wheel and pedal, an extra race earned by driving, and the high score entry.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the graphics and the sound as imperfect. Its notes say that the engine noise is missing, that the radar is probably wrong and that the handling of collisions is not accurate.

**In this core:**

- **Fog and engines:** MAME has neither. Both are built from the circuits in the schematics.
- **Radar:** the marker for your own car is drawn. It is missing in MAME.
- **Objects:** there are 8, as on the board, and they are drawn 16 lines later than in MAME. MAME draws a second set, which leaves loose digits on the starting grid.
- **Colours and loudness of the samples** follow the resistors on the board.
- **Switches:** two of them, Coin System and Extra Race, are the other way round in MAME. The order here is that of the manual and the program.

**Still a guess or not solved:**

- **Strength of the fog and tone of the engines** are calculated, not measured.
- **Collisions:** what the pulses do that the program sends to the collision chip is not known. They are not used, as in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The fog and the sound of the engines are calculated from the schematics. There was no recording of a real machine to compare with.
- With Flip Screen on and Line Rate at 15.75kHz, a collision may rarely be judged differently: in simulation this happened in 2 of 5,400 pictures.
- Set 2 is left out. It shows scattered letters and restarts, also in MAME, probably because of a bad copy of its ROMs.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/grchamp.cpp` | board description | Ernesto Corvi, Phil Stroffolino | BSD-3-Clause |
| `src/mame/taito/grchamp_v.cpp` | picture | Ernesto Corvi, Phil Stroffolino, Hans Andersson | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Grand Champion manual, Taito: schematics and switch tables

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
