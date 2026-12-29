# Coco Loco

Petaco S.A., 1981. An arcade core for MiSTer FPGA.

A maze game from Spain for up to four players in turns. The third version, Coco Doble, lets two play at the same time.

<img src="screenshot.png" alt="Coco Loco" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Coco Doble (Coco Loco set 3) | `cocolocob` |
| Coco Loco | `cocoloco` |
| Coco Loco (Recel) | `cocolocoa` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Players / Speed Up | A |
| Start | Start |
| Coin 50 Pts | R |
| Coin 25 Pts | L |
| Pause (added) | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **Picture Rate**: 55.8 Hz (added), Board 50 Hz, 55.8 Hz+faster game.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Coco Loco ran on a cabinet with a 15 kHz CRT without a fault. With Shorter Picture on, the whole picture was visible. The other versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The original picture rate is about 50 Hz. The menu's default is 55.8 Hz with the game at its own speed. The board's 50 Hz is in the menu too.
- The picture timing of the board is not known for certain. The core uses the 50 Hz television standard.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/cocoloco.cpp` | board description | Roberto Fresca, Angelo Salese | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
