# Mini Golf

Atari, 1978. An arcade core for MiSTer FPGA.

Atari's miniature golf, a prototype of 1978. MAME runs it at under half speed and without sound.

<img src="screenshot.png" alt="Mini Golf" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Mini Golf (Atari, prototype) | `mgolf` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** the game has a known issue.

- **Mini Golf (Atari, prototype).** Only the hole-in-one fanfare plays. Other sounds are invented and off by default.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Putt (hold and let go) | A |
| Course Select | B |
| Start | Start |
| Coin 1 | Select |
| Coin 2 | R |
| Slam Switch | X |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pull Plunger With**: Button, Button or Stick Down.
- **Spinner Counts per Step**: 1, 2, 4, 8.
- **Dial Direction**: Normal, Reversed.
- **Sound**: Fanfare, Fanfare+INVENTED Sounds, Off.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the game as having no sound. It also runs at less than half speed there and takes only about one coin in four, which MAME does not mention.

**In this core:**

- **Speed and coins:** MAME asks for eight very short interrupts a picture, and more than half of them get lost. The timing PROM of the board shows two, and here none is lost.
- **Fanfare:** the program switches one output on and off in a counted loop. The notes and the tempo of the hole in one fanfare come from that.

**Still a guess or not solved:**

- The circuit of the other sounds is unknown. The menu can add invented ones, off by default.
- The greys and the travel of the plunger and the dial are guesses.

This core builds on the work of the MAME authors named below.

## Known issues

- No drawing or manual was found. The sounds beyond the fanfare are not known, and invented ones can be switched on in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/atari/mgolf.cpp` | board description | Stefan Jokisch | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
