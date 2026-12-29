# Samurai Nihon-Ichi / Mission 660 / VS Gong Fight

Kaneko / Wood Place, 1984 to 1986. An arcade core for MiSTer FPGA.

Seven games on boards by Kaneko and Wood Place: the sword fighter Samurai Nihon-Ichi, Lady Master of Kung Fu, also known as Nunchackun, Go Go Mr. Yamaguchi, the shooters Mission 660 and The Alphax Z, and the boxing games VS Gong Fight and Ring Fighter.

<img src="screenshot.png" alt="Samurai Nihon-Ichi / Mission 660 / VS Gong Fight" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Go Go Mr. Yamaguchi | `yamagchi` |
| Lady Master of Kung Fu | `ladymstra` |
| Lady Master of Kung Fu (rev 1) | `ladymstr` |
| Mission 660 (Japan) | `m660j` |
| Mission 660 (US) | `m660` |
| Mission 660 (bootleg) | `m660b` |
| Nunchackun | `nunchaku` |
| Ring Fighter | `ringfgta` |
| Ring Fighter (rev 1) | `ringfgt` |
| Samurai Nihon-Ichi | `tsamuraia` |
| Samurai Nihon-Ichi (bootleg, harder) | `tsamuraih` |
| Samurai Nihon-Ichi (rev 1) | `tsamurai` |
| The 26th Z (Japan, location test) | `the26thz` |
| The Alphax Z (Japan) | `alphaxz` |
| VS Gong Fight | `vsgongf` |
| VS Gong Fight (player colour fix) | `vsgongf` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |
| Service, Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (added) move the picture on a CRT.
- **Mission 660 and The Alphax Z** also have the board's own flip switch under *DIP Switches*. Use one of the two, not both.

## Tested

Samurai Nihon-Ichi (rev 1) ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.19 Hz: coins, start, play and pause were fine, and nothing was cut off. The other versions have only run in simulation. Two players have not been tried on a cabinet.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the colours of **VS Gong Fight**, **Ring Fighter**, **Nunchackun** and **Go Go Mr. Yamaguchi** as imperfect. For VS Gong Fight it also suspects a protection that is not emulated, because the player's boxer is black. The other games have no such mark.

**In this core:**

- **The black boxer** comes from one wrong byte in the program or its dump. Ring Fighter has the right value. `VS Gong Fight (player colour fix).mra` changes that byte while loading, and `VS Gong Fight.mra` leaves the program as it is.
- **Mission 660 and The Alphax Z** have a switch that turns the picture, as their manual says. MAME ignores it, the core obeys it.

**Still a guess or not solved:**

- The colours of Nunchackun, Go Go Mr. Yamaguchi and Ring Fighter are the same as in MAME. Whether they are right is not known.
- Whether real VS Gong Fight machines showed a black boxer is not known.
- The protection chip of the later games gives the fixed answers found in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The number of dots and lines around the picture is assumed. No measurement of a board was found.
- The balance between the sound chip and the samples follows MAME.
- In Nunchackun the Service button restarts the game. The original program does that too.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/tsamurai.cpp` | board description | Phil Stroffolino, Paul Swan | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
