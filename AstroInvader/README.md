# Astro Invader / Kamikaze / Space Intruder

Konami / Shoei, 1979 and 1980. An arcade core for MiSTer FPGA.

Aliens drop out of their columns at the top: shoot them before they land. Konami's game under several names, with Space King 2 and Shoei's Space Intruder on related boards.

<img src="screenshot.png" alt="Astro Invader / Kamikaze / Space Intruder" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Astro Invader | `astinvad` |
| Astro Invader (bootleg) | `astinvadb` |
| Beta Force | `betafrce` |
| Kamikaze | `kamikaze` |
| Kosmo Killer | `kosmokil` |
| Space Intruder | `spaceint` |
| Space Intruder (Japan) | `spaceintj` |
| Space King 2 | `spcking2` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** turns the picture by 180 degrees, for monitors mounted the other way round. The board only does that for a cocktail table. Space Intruder is made for a monitor turned clockwise and needs the opposite setting of the other games.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Kamikaze ran on a cabinet with a 15 kHz CRT at 15.36 kHz and 60.0 Hz: coins, start, steering and pause were fine. With Shorter Picture on, the whole picture was visible. Astro Invader ran there too, with the newest build. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of all versions as imperfect, because it can only play recordings. It also marks the colours of **Space Intruder** as wrong.

**In this core:**

- **Sound:** the core calculates the analogue circuits and plays no recordings. For Astro Invader, Kamikaze and their copies the circuit and its part values follow the schematic of Stern's own sound board, which MAME does not model. Space King 2 and Space Intruder use the values of Space Invaders' sound board.

**Still a guess or not solved:**

- The part values of Space King 2 and Space Intruder are not known, and no sound has been compared with a real machine.
- The colours of Space Intruder are the same as in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The colours of Space Intruder follow MAME, which calls them almost certainly wrong.
- No manual of Space King 2 and Space Intruder is known. The place of their pictures on the screen is assumed.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/stern/astinvad.cpp` | board description | Lee Taylor | BSD-3-Clause |
| `src/mame/midw8080/mw8080bw_a.cpp` | sound | Nicola Salmoria, Tormod Tjaberg, Mirko Buffoni, Lee Taylor, Valerio Verrando, Zsolt Vasvari, Derrick Renaud | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Astro Invader service manual, Stern: picture timing, processor waits, interrupts and the description of each sound circuit
* Astro Invader Service Manual, Stern: [I/O sound board schematic (page 52) and video board schematic (page 54)](https://arcarc.xmission.com/Videogame/Stern/Astro%20Invader/Manuals/Astro%20Invader.pdf)

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
