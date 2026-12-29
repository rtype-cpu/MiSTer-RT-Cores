# The Hand / Got-Ya

T.I.C., 1981. An arcade core for MiSTer FPGA.

A maze game about rock, paper, scissors: pick the sign that beats the hand that chases you. The two versions differ in name and licence.

<img src="screenshot.png" alt="The Hand / Got-Ya" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Got-Ya | `gotya` |
| The Hand | `thehand` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Rock | A |
| Scissors | B |
| Paper | X |
| Start, 1 player | Start |
| Start, 2 players | Select |
| Coin | R |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in less time per line, for tubes that hide its edges.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

The Hand ran on a cabinet with a 15 kHz CRT without a fault. With Shorter Picture at 6%, the score row was fully visible. Got-Ya has only run in simulation. Two players have not been tried on a cabinet.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of both versions as imperfect. The voices, effects and jingles come from a speech chip that MAME doesn't imitate. It can only play recordings of them.

**In this core:**

- **Speech chip:** the core reads the speech ROMs the way the sound board does, and decodes them. The phrases, their lengths and their pitch are certain.

**Still a guess or not solved:**

- The tables that turn the data into a voice, and the filter behind the chip, are estimates from recordings.
- The background tune was rebuilt from recordings, because its chip was never read out.

This core builds on the work of the MAME authors named below.

## Known issues

- The voices are decoded with tables that were estimated from recordings, so they can sound a little different from the real chip.
- The background tune comes from a chip whose contents were never read out. Its notes and tempo were measured from recordings.
- Video memory wait states of the board are missing, because the chip that makes them was never read out.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/gametron/gotya.cpp` | board description | Zsolt Vasvari | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Got-Ya schematics

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/tv80`: Z80 by Guy Hutchison, after the T80 by Daniel Wallner, MIT licence

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
