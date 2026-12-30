# 3-D Bowling

Meadows Games, 1978. An arcade core for MiSTer FPGA.

Bowling in perspective, on a Meadows Games board of 1978. MAME lists this game as not working.

<img src="screenshot.png" alt="3-D Bowling" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| 3-D Bowling | `bowl3d` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** the game has a known issue.

- **3-D Bowling.** Silent unless you switch on the invented sounds.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Bowl Fast | A |
| Bowl Slow | B |
| Hook Left | Y |
| Hook Right | X |
| Start | Start |
| Start 2 Players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Player 2 Plays With**: Own Pad, Both Pads.
- **Player 2 Picture**: Upright, Turned (cocktail).
- **Overlapping Parts**: White, Brighter as on Board.
- **Sound**: Off, INVENTED Sounds.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. A two-player game was played to the end.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the game as having no sound. It also runs at half speed there, which MAME does not mention.

**In this core:**

- **Speed:** MAME gives the program one tick for every two pictures. The maker's drawing of the board shows one for each picture, so the bowler and the ball move twice as fast here.
- **Bowler:** MAME leaves out one bit of the figure number. There the bowler walks to the left with the back first.
- **Three PROMs that were never dumped** turned out not to be needed, going by the drawing.

**Still a guess or not solved:**

- The sounds are missing, because the full schematic of the sound board has not been found ([help wanted](#help-wanted-the-sound-board-schematic)). The menu can add invented ones, off by default.

This core builds on the work of the MAME authors named below.

## Known issues

- The original sounds are missing, because the full schematic of the sound board has not been found: [can you help?](#help-wanted-the-sound-board-schematic) The core is silent, and invented sounds can be switched on in the menu.

## Help wanted: the sound board schematic

One drawing is missing to give this game its real sounds:

- **"3-D Bowling Sound", Meadows Games drawing 025-0064, 2 sheets.** It shows the sound board, 024-0064.

It is in the original paper manual of the game, which has 21 pages with foldout diagrams. The [scan on arcade-museum.com](https://www.arcade-museum.com/manuals-videogames/M/Meadows-3D-Bowling-Schematics-partial.pdf) has only three of its pages (8, 10 and 14), and the sound circuit is not on them.

An original paper manual with this drawing was for sale [on eBay](https://www.ebay.com/itm/335657224775) on December 30, 2026. The listing doesn't show sheet 2, and it may be gone by now. If you buy that copy or own another one, a scan of both sheets is what is needed.

| Sheet | What is on it | State |
| --- | --- | --- |
| 1 | Rolling ball, ball return, pin sweeper, footsteps | Seen in a photo and mostly readable, but the top edge is cut off |
| 2 | Probably the other sounds, such as the crashing pins and the applause (a guess) | Never seen |

With both sheets, the invented sounds could be replaced by the real circuit. A flat scan or a sharp photo of both sheets is enough. A recording of a real machine would help too.

Do you have the manual, the board or a machine? Please [open an issue](https://github.com/rtype-cpu/MiSTer-RT-Cores/issues).

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/meadows/meadows.cpp` | board description | Juergen Buchmueller | GPL-2.0-or-later |

### Documents

* Meadows Games drawing 025-0068 "Game Board", in the manual of Gypsy Juggler
* Meadows Games drawings 025-0060 and 025-0061 (parts of 3-D Bowling's own, incomplete drawings)

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
