# Gigas / Free Kick / Omega

Sega, 1986. An arcade core for MiSTer FPGA.

Nihon System's board of 1986 and 1987 with its bat and ball games: Gigas, Gigas Mark II, Free Kick, Omega, Counter Run and Perfect Billiard.

<img src="screenshot.png" alt="Gigas / Free Kick / Omega" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Counter Run (bootleg set 1) | `countrunb` |
| Counter Run (bootleg set 3) | `countrunb3` |
| Free Kick (NS6201-A 1987.10) | `freekick` |
| Free Kick (NS6201-A 1987.9) | `freekicka` |
| Free Kick (bootleg set 1) | `freekickb1` |
| Free Kick (bootleg set 2) | `freekickb2` |
| Free Kick (bootleg set 3) | `freekickb3` |
| Gigas (MC-8123, 317-5002) | `gigas` |
| Gigas (bootleg) | `gigasb` |
| Gigas Mark II (MC-8123, 317-5002) | `gigasm2` |
| Gigas Mark II (bootleg) | `gigasm2b` |
| Oigas (bootleg) | `oigas` |
| Omega | `omega` |
| Omega (earlier) | `omegaa` |
| Perfect Billiard | `pbillrd` |
| Perfect Billiard (MC-8123, 317-0030) | `pbillrds` |
| Perfect Billiard (MC-8123, 317-5008) | `pbillrdsa` |
| Perfect Billiard (bootleg) | `pbillrdbl` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | spinner |
| Button 1 | A |
| Button 2 | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Coin 2 | X |
| Pause (added) | L |

## Settings

- **Flip Screen**, the board's own switch under *DIP Switches*, turns the picture by 180 degrees, for monitors mounted the other way round. Use Reset after a change.
- **Spinner Speed**: Normal, Fast, Faster, Slow.
- **Spinner Direction**: Normal, Reversed.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Gigas ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- Best with a spinner. Its speed and direction can be set in the menu.
- The original version of Counter Run is not included, because its processor module was never read out.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/freekick.cpp` | board description | Tomasz Slanina, David Haywood | BSD-3-Clause |
| `src/devices/cpu/z80/mc8123.cpp` | processor | Nicola Salmoria, David Widel | BSD-3-Clause |
| `src/devices/sound/sn76496.cpp` | sound | Nicola Salmoria | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
