# G.T. Block Challenger / TV Game 8080

Sun Electronics / Gifu Tokki, 1978. An arcade core for MiSTer FPGA.

A ball and paddle game of 1978 by Sun Electronics, later Sunsoft, and a copy of it on another board. MAME lists both games as not working.

<img src="screenshot.png" alt="G.T. Block Challenger / TV Game 8080" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="G.T. Block Challenger / TV Game 8080" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| G.T. Block Challenger | `blockch` |
| TV Game 8080 | `tvgm8080` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** all games of this core have a known issue.

- **G.T. Block Challenger.** Silent unless you switch on the invented beeps.
- **TV Game 8080.** Silent unless you switch on the invented beeps.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Paddle | Spinner, mouse, paddle, analog stick, or left and right on the pad |
| Serve | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Pause (added) | L |

**Paddle:** it can go most of the way out of the picture at the right wall. MAME gives it the same range, and the shortest paddle needs it to reach every ball. Whether the knob of the original stopped earlier is not known.

## Settings

- **Color Foil**: Green, None.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Spinner Speed**: 100%, 200%, 400%, 50%.
- **Spinner Direction**: Normal, Reversed.
- **Pad Speed**: Normal, Slow, Fast, Faster.
- **Coin Lockout (guess)**: On, Off.
- **Interrupt Line (guess)**: 64, 32, 96, 128.
- **Sound (invented)**: Off, On.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Both games ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The outer bricks were cut a little at the sides.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks both games as *not working*, with no sound and imperfect graphics. They can be played there.

**In this core:**

- **Switches:** MAME calls six of them unknown. The program shows that they set the replay scores and the speed of the ball, and the menu names them.
- **Cocktail table:** MAME has no such mode. The picture turns round for player 2 here, worked out from the way the program corrects the ball.
- **Ball:** it is drawn two dots higher than in MAME, so it touches the ceiling before it bounces.

**Still a guess or not solved:**

- **Sound:** the program sends numbers from 1 to 7 to a circuit nobody has described. The core is silent, and the beeps in the menu are invented.
- **Timing:** the line rate and the moment of the second interrupt are guesses. With this core's timing the ball is about 2% slower than in MAME.
- The green colour is that of the flyer, as in MAME.
- Whether this program is the real Block Challenger is not certain. MAME asks the same question.

This core builds on the work of the MAME authors named below.

## Known issues

- There is no original sound, because nobody has described the sound circuit. Invented beeps can be switched on in the menu.
- The speed of the ball depends on the moment of the second interrupt, which is a guess. The menu has other moments to try.
- This may not be the real Block Challenger. The board was sold under that name, but the flyer shows a different game.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/sunelectronics/blockch.cpp` | board description | hap | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Block Challenger flyer: the green foil on the screen
* Intel 8080A data sheet: the processor is written from it

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/cpu8080.sv`: 8080A processor, written for these cores

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
