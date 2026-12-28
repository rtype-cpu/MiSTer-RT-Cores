# Rotary Fighter / Space Stranger

Kasco, 1979. An arcade core for MiSTer FPGA.

Three invaders games by Kasco and Yachiyo on two related boards.

<img src="screenshot.png" alt="Rotary Fighter / Space Stranger" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Rotary Fighter / Space Stranger" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_3.png" alt="Rotary Fighter / Space Stranger" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Rotary Fighter | `rotaryf` |
| Space Stranger | `sstrangr` |
| Space Stranger 2 | `sstrangr2` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | Select |
| Coin | R |
| Pause (added) | not set, choose your own buttons |

## Settings

- **Color Overlay**: On, Off.
- **Red Flash (guess)**: On, Off.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.
- **Overlay Strips** (Rotary Fighter): Photos, MAME. The strips lie as in photos of a real machine, or as MAME has them.

## Tested

All three games ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 59.64 Hz: coins, start, play and pause were fine in Rotary Fighter, and both Space Stranger games ran with a two-player start. On some tubes the top and bottom rows are cut. Shorter Picture may help there, but that has not been tried. On one 15 kHz tube turned clockwise, Space Stranger 1 and 2 fitted at H Position -3.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of all three games as imperfect. It uses Space Invaders samples.

**In this core:**

- **Space Stranger 1 and 2:** the sounds are worked out from the circuits in the service manual of Super Space Stranger.

**Still a guess or not solved:**

- **All sounds of Rotary Fighter are a guess.** The program shows when each one plays, not what it sounds like, so the core uses the circuits of Space Stranger.

This core builds on the work of the MAME authors named below.

## Known issues

- The colour strips of Rotary Fighter are placed as in two photos of a real machine. Their exact shades are a guess.
- When a base is lost, Space Stranger 2 flashes red, as videos of the board show. Which signal starts the flash is a guess.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/midw8080/rotaryf.cpp` | board description | Barry Rodewald | BSD-3-Clause |
| `src/mame/yachiyo/sstrangr.cpp` | board description | Zsolt Vasvari | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Super Space Stranger service manual: schematics. None are known for Rotary Fighter.
* Two photos of a Rotary Fighter table in play, attached to [pull request 16398 of MAME](https://github.com/mamedev/mame/pull/16398): places of the colour strips

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
