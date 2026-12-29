# Swinging Singles: technical notes

Swinging Singles (Yachiyo Denki, licensed to Entertainment Enterprises, 1983), a vertical maze game. MAME set `ssingles`.

**Adults only.** The game shows naked figures and sex scenes as cartoons. The program itself says "You must be 18 years or older".

**The game is marked "not working" in MAME**, and this core does not change that: the colour PROMs of the board have never been read, so
every colour is a guess, and MAME plays no speech because the speech chip is not known. This core does play the speech, see below.

Copy the .rbf to `_Arcade/cores`, the .mra file to `_Arcade` and your own `ssingles.zip` to `games/mame`. No ROM is part of this core.
No SDRAM is needed.

## Controls

| Button | |
|---|---|
| Stick | 4 ways |
| Shoot | in the maze and in the house: a shot in the direction of the last move, two fields far |
| Start 1P, Start 2P, Coin, Pause | |

Both controllers play for both players. With Cabinet on Cocktail and the picture turned for player 2, only the second controller moves.

First drive through the maze to the house. In the house fetch the key and take it to the door that blinks. After three rooms comes a bonus
scene, then the next maze.

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees. The board turns it only for player 2 of a cocktail cabinet.
* CRT Position, and Pause.
* Game Speed, see below.
* Colours: the two sets MAME has had. Both are made up.

## Switches

MAME calls most of them "Unknown". Their meaning was read from the program.

| Switch | Meaning |
|---|---|
| 1, bits 0, 1 | plays for a coin: 1, 2, 3, or Free Play |
| 1, bits 2, 3, 4 | not read |
| 1, bit 5 | Difficulty |
| 1, bit 6 | 3 or 5 lives |
| 1, bit 7 | Cabinet |
| 2, bits 0, 1 | 1, 2, 3 or 6 coins for a play on the second coin switch |
| 2, bits 2 to 7 | not read |

**Second coin switch.** Input 1C, bit 1. MAME says that it "must be low". The program does count coins there, but it writes a text to the screen
from inside its interrupt and then waits for the next interrupt, which it keeps out itself. One coin freezes the game, in MAME too. So this
core leaves the switch open, and switch block 2 is not in the menu.

## Speech

ROMs 5 to 8 hold three phrases. Nobody seems to have described their format before, and the chip is not named anywhere. The data explains itself:

* At 0010 a table of start addresses, high byte first, counted from E000 (the first ROM). Three are real, ten point to an empty phrase.
* A phrase starts with 1F, the number of samples in a frame (31). Then come frames of 16 bytes: 4 bits size and 31 samples of 4 bits.
* Size 1 to 7: a sample is a sign and 3 bits, shifted up by size - 1 and added to the last value. Size 8: 31 samples of silence with no data.
  Size F: end.

Read this way all three phrases (591, 588 and 409 frames) end exactly at their end marks, stay within 8 bits (-122 to +125) and come back to
the middle (4, 5 and 1). The last 4 KB of ROM 8 are the same as those of ROM 7; the speech does not reach them.

The program gives the number of the phrase on port B of the second sound chip (bits 1 and 2, bit 0 low starts it) and waits for bit 0 of
port A to be high before the next one.

## What is guessed

No drawing of the board is known.

| | this core | source |
|---|---|---|
| Colours | MAME's | the PROMs are not dumped, no photo or film of a running board was found |
| Speech | 8 kHz, its peaks as loud as one sound chip at full volume | the format is certain, speed and level are guesses |
| Clocks | crystal 14 MHz: Z80 3.5 MHz, sound chips 1.75 MHz, dots 7 MHz | the crystal is that of Computer Quiz Atama no Taisou, a board of the same maker |
| Sound chips | two AY-3-8910, equally loud | MAME |
| Protection at C000, C001 | the answers MAME gives | what the program checks |

## Differences from the board and from MAME

* **Not every picture is shown.** The program sets the 6845 to 53 characters in a line and 256 lines, that is 16.51 kHz and 64.49 Hz, too fast
  for a 15 kHz monitor. The game runs at that rate and draws into a memory for three pictures (`rtl/ssingles_frames.sv`). A second generator
  with 56 characters in a line, 15.625 kHz and 61.04 Hz, shows the newest complete one. A picture is always shown whole; 3.5 a second are not
  shown, which can be seen as a small step in a steady movement. The memory adds up to about one picture of delay.
* *Game Speed, Smooth 5% Slower* gives the game the monitor's rate. Then every picture is shown, but the game counts its time in pictures, so it
  and its music are 5.4 % slower. The pitch of the sounds stays right. Builds before 2026-12-29 had only this.
* The program leaves sound channels on with period 0, a tone of 109 kHz. The core takes the mean of 16 chip clocks so that it does not come back
  as a whistle.
* The picture is drawn line by line while the program runs. MAME draws all of it at the end.
* MAME plays no speech. Its second sound chip never says "ready", so there the program asks for a phrase only once, into the wrong register.

## Measured against MAME

All in simulation. 22 runs, 65,812 pictures: every dot, both picture memories, the work memory and every write to a port were the same as in MAME,
except for one picture that the program changed while it was being drawn. Every picture on the monitor was the same as the newest one the game had
finished, and with Flip Screen it was the exact half turn, over the whole game including the rooms and the bonus scene.

## Computer Quiz Atama no Taisou

MAME runs it (`atamanot`) from the same driver. It is another board with a second processor and a bank and protection system nobody has worked out,
so it does not run here.

## Building

Quartus 17.0.2, project `Arcade-SwingingSingles`. The simulation needs Verilator 5 and GHDL 4: `sim/build.sh <rom image>`, `sim/run_mame.sh`,
options at the top of `sim/tb.cpp`.

## Credits and licences

This core: GPL-3.0-or-later. Parts by others:

* T80 (Z80) by Daniel Wallner, MikeJ, Sean Riddle, Sorgelig and others, licence in its files
* jt49 (AY-3-8910) by Jose Tejada, GPL-3.0, with corrections
* MiSTer framework (`sys`) by Sorgelig and others
* Facts about the board and the colour tables: MAME, `yachiyo/ssingles.cpp`, BSD-3-Clause, by Tomasz Slanina and others
