# Field Goal

Taito, 1979. An arcade core for MiSTer FPGA.

Taito's American football take on Breakout: knock out the rows of helmets with the ball. MAME has no sound for it, here all sounds are there.

<img src="screenshot.png" alt="Field Goal" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Field Goal | `fgoal` |
| Field Goal (Set 2) | `fgoala` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Player | Spinner, mouse, paddle, analog stick, or left and right on the pad |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Tilt | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Spinner Speed**: 100%, 200%, 400%, 50%.
- **Spinner Direction**: Normal, Reversed.
- **Pad Speed**: Normal, Slow, Fast, Faster.
- **P2 Controls**: Own, Shared with P1.
- **Processor Clock**: 1.44 MHz, 1.01 MHz (as in MAME).
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT at 15.73 kHz and 60.03 Hz: coin, start, play, points and a long pause were fine. Set 2 has only run in simulation. On one 15 kHz tube turned clockwise, the picture fitted at H Position 4 and V Position -2.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME plays this game without any sound.

**In this core:**

- **Sound:** all of it, built from the circuits in Taito's service manual.
- **Processor:** 1.44 MHz, as the jumpers are drawn. MAME has 1.01 MHz with a question mark.
- **Interrupts:** two for each picture, as drawn. MAME has a third one, because its timer goes on after the last line.
- **Colours:** a colour without its strong bit is black. MAME gives all colours a grey floor.

**Still a guess or not solved:**

- One jumper that sets the processor speed is not marked clearly in the drawing. The menu has MAME's speed too.
- Two labels of the sound switch are hard to read, and the volume controls are guesses.
- One switch is still called unknown. The game does run differently with it.

This core builds on the work of the MAME authors named below.

## Known issues

- After power on the game shows TILT! for some seconds. That is the original program.
- The loudness and tone of the sounds have not been compared with a real board, because no recording was found. The settings of the board's volume controls are guesses.
- The ball moves about twice as fast as in MAME, because the processor speed follows the drawings. MAME's speed is in the menu.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/fgoal.cpp` | board description | Stefan Jokisch | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Field Goal service manual, Taito: schematics

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
