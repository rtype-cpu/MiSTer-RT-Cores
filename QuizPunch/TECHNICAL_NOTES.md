# Quiz Punch 1 and 2: technical notes

Two Korean quiz games on a vertical screen, both on the same board with another protection chip:

* **Quiz Punch** (Space Computer, 1988, set `quizpun`)
* **Quiz Punch 2** (Space Computer, 1989, set `quizpun2`)

**Both games: not working in MAME.** They have that flag in MAME 0.289: Quiz Punch stops in its protection, and the texts are
drawn as wrong characters in both. What is wrong there and what this core does in its place is listed below.

Copy the .rbf to `_Arcade/cores`, the .mra files to `_Arcade` and your own `quizpun.zip` and `quizpun2.zip` to `games/mame`.
No ROM is part of this core. The games store their values in an EEPROM; MiSTer saves it when the menu is opened.

## Controls

Four buttons for each player, one for each answer, from the first answer to the fourth.

| Button | |
|---|---|
| 1 to 4 (A, B, X, Y) | answer 1 to 4. They also choose the character after the start |
| Start | one player |
| R | two players |
| Select | coin |
| L | pause (added) |

Keyboard, player 1: left Ctrl, left Alt, Space, left Shift. Player 2: A, S, Q, W. 5 coin, 1 one player, 2 two players, P pause.

## Switches

3 coins 1 credit, 2 coins 1 credit, 1 coin 1 credit, 1 coin 2 credits; 6, 7, 8 or 9 seconds to answer
(Quiz Punch 2: 6, 7, 8 or 13); 2, 3, 4 or 5 lives;
demo sounds on or off; service mode, which shows colour bars and is left with a reset.

## Added, not on the board

* Flip Screen in the menu, for a monitor turned clockwise. The board wants it turned counter-clockwise and has no such switch
* CRT Position, and Pause
* **Shorter Picture**, for tubes that hide the top or bottom row: the 384 dots of a line are sent in 45 (6%) or 42 (12%) in place of
  48 us, in the middle of their old place. Every dot stays, and line rate, sync and the game are the same. Off is the timing
  of the board. If one end is still hidden, H Position moves the picture: on a monitor turned clockwise, higher is lower down
* Every press of the coin button counts once: the program looks for a coin once in a picture, and not at all while it draws a screen,
  starts, or stands in a pause. The core keeps each press until the program has seen it
* **A restart at the very first start.** With an empty EEPROM the program writes its first values and then stands still for good:
  a real board had to be switched off and on again. The core does that by itself, so the first start takes about 5 seconds.
  Quiz Punch 2 starts by itself, but shows "backup error" for two seconds the first time

## The board

No schematic is known. This comes from the notes in MAME, from the programs and from the program of the protection chip.

| | |
|---|---|
| Processors | two Z80 at 4 MHz |
| Sound | YM2203 at 4 MHz |
| Protection, Quiz Punch | 68705P5, 4 MHz crystal, and a 93C46, in an epoxy block |
| Protection, Quiz Punch 2 | COP402 at 4 MHz / 16, with its own ROM, and a 93C46 |
| Picture | dots 8 MHz, 525 x 257, 384 x 224 visible, 15.238 kHz, 59.29 Hz. Measured on a board: 15.2526 kHz, 59.3148 Hz |

Memory: 0000-7FFF program, 8000-9FFF one of 32 parts of the questions, A000-BFFF text, C000-CFFF tiles, D000-D3FF colours,
E000-FFFF work memory. Ports: 40 end of interrupt, 50 sound command, 60 part of the questions, 70 pages of both layers,
80 switches, 90 answers, A0 coin and starts, E0 protection.

Text, 4 bytes a character; bits 4-7 of byte 2 are the colour, bits 2 and 3 the kind:

* bit 3: a Chinese character, number in the lower 12 bits, from u1 and u2
* bit 2: a Latin character, number in byte 0, from u26
* none: a Korean syllable. 18 bits hold the numbers of its first letter (7), vowel (6) and last letter (5), which are taken
  from u26, u27 and u28 and laid over each other

Tiles, 2 bytes each: bits 0-10 number, bit 11 turns the order of the 16 lines round (left and right on the turned monitor),
bits 12-15 colour.

The right answer to a question is marked in the question ROMs, and the games were played through with that: every one of
these answers was taken as right.

## Guessed, or not proven

* A command to the sound processor causes an NMI, as in MAME. The sound program fits, the wiring wasn't seen
* 525 dots x 257 lines are the whole numbers nearest to the measured rates
* The latches between the Z80 and the 68705 are two, one for each direction. With only one, as MAME has it, the program of
  the 68705 overwrites what the Z80 has just sent, and the game stops
* The colour of the text is number 1 of its 16. The program gives all 16 the same value, and lets only number 1 pulse
* Which of the four wires is the upper answer button: taken from the program, which counts answer 1 as the highest bit.
  MAME calls that one button 4
* The interrupt comes after the last visible line
* Unknown: two outputs of the 68705 (port B, 6 and 7). Inputs 0 and 4 to 7 of port A0 are not used by the programs
* Output 5 of the 68705's port B is a watchdog: its program pulses it when the Z80 asked for nothing for 0.93 s. Where it goes
  isn't known, and it is not connected in this core. As a reset of the Z80 it would break off every start after 0.84 s, and a
  coin while the title fades would restart the game and be lost
* Quiz Punch 2: its Z80 waits after a reset until the COP402 is ready, as in MAME
* Strength of the YM2203's tone part against its FM part: as in MAME, measured there
* The picture has no known photo of a running board next to it, so the colours are those of the plain 5 bit levels

**Quiz Punch 2 has one bad ROM.** `u118`, a quarter of the question data, fails the game's own check in the known dump. Its last
8 KB are a copy of the 8 KB before them, moved by two bytes. So the questions of one of these two
parts are missing. Where the game wants one of them it probably shows another question, or one that begins in the middle. The other
three parts of the ROM read as clean Korean text. No other dump is known, and the missing part can't be made from the rest.

## Differences from MAME 0.289

* Quiz Punch can be played: two latches, see above
* Korean and Chinese text, and the address line A12 of u26 to u28, which is inverted
* Switch 2, unknown in MAME, is Demo Sounds: with it on, the demo sends sound commands
* Picture rates as measured, and 224 lines in place of 256
* The restart with an empty EEPROM

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, `rtl/jt12` and `rtl/jt49` by Jose Tejada, see the files. `sys` is
the MiSTer framework.
