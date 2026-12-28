# El Fin Del Tiempo: technical notes

El Fin Del Tiempo (Niemer / DIP S.A., 1981), a vertical arcade game from Spain. Runs the set `efdt` of MAME 0.276.

Copy the .rbf to `_Arcade/cores`, the .mra to `_Arcade` and your own `efdt.zip` to `games/mame`. No ROM is part of this core.

## Controls

8-way joystick, Fire and Laser. Start 1P, Start 2P, Coin 1, Coin 2 and Pause are separate buttons.
Two players take turns at the same controls. The board has no input for Service, Tilt or a second joystick.
The program counts a coin when it is released, however long the button was held.

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees. The board has no switch for it.
* CRT Position (a new value is taken over in the middle of the picture, so no sync pulse is cut), and Pause, which begins and ends between two pictures so that it changes nothing in the game.

## What is known about the board

No schematic is known. Sources: the program itself, MAME, photos of the board and its screen, and a video of a real board.

| | this core | source |
|---|---|---|
| Processors | Z80 3.072 MHz, 6802 894.9 kHz | crystals of 18.432 and 14.318 MHz, dividers from MAME |
| Sound chips | two AY-3-8910, 1.79 MHz | MAME |
| Picture | 384 dots x 264 lines, 256 x 224 visible, 16.000 kHz, 60.61 Hz | crystal and Galaxian's counters |
| Stars | Galaxian's generator, standing still, blinking in 4 steps of 1.23 s | photos and video |
| Sky | blue, fading from one side of the screen | photos and video |

## Differences from MAME

* Stars and sky: MAME draws neither.
* Coin 1, third value of the DIP switches: the program takes 2 coins for 1 credit. MAME says 1 coin, 3 credits.
* B401 and B402 are the coin counters. MAME says they are always 0.
* Shots are dashes of four dots, as on Galaxian and in the video. MAME draws one dot.
* An earlier sprite covers a later one, as on Galaxian. MAME has it the other way round.
* The fixed plane has a colour bit each for red, green and blue.
* Bit 1 of the colour PROM is left out: it is set in every colour, also in black.
* Timer and command each have their own flag for the sound processor. In MAME a tick is
  lost when a command comes, and clearing the timer flag also clears the command flag, so a command can get lost
  (9 of 322 in a two player game; music that should stop plays on, or does not start).
* 6000 and 7000 switch capacitors at the sound outputs. MAME ignores them. The program wrote only 0 (off)
  in all test runs.
* Picture rate 60.61 Hz, MAME uses 60 Hz.

Not certain: which stars show in each step of the blinking, brightness of the sky and of the fixed plane,
the values of the capacitors (taken from Konami boards of that time), and the exact length of a shot.

## Tested in simulation against MAME 0.276

With MAME's frame rate, sound flags and shots:

* Three games of 150 s through all stages, two players for 120 s, ten switch settings with coins in both slots held
  for 0.1, 0.5 and 2 s: every write of the main program to the hardware is the same (63437, 63323, 68551, 53716 and
  about 10630 for each switch setting).
* Pictures: 98.5 to 99.2 % are equal dot for dot. The others were caught by MAME in the middle of a change, as the
  core draws line by line.
* Sound: in the demo 174843 of 174845 writes are the same and in the same order. In play they are the same until a
  timer interrupt falls together with another event; from there on the order depends on a few cycles. MAME also
  misses 1 of 13 up to 9 of 322 commands, see above, so passages with or without music differ. This core with
  MAME's rules misses others, with the board's own rules none.
* Sound with MAME's interrupts and command flags given to the sound processor (`follow=1`): all 398173 writes of 150 s
  with one player and all 410917 of 120 s with two players come in the same order and within 9 us. 436 and 640 of them
  differ, all in bit 1 of port B of the first chip, which makes no sound: the chip returns its own output together
  with the pin, MAME the pin alone. On its own timing the core took 833 of 833 commands in 267 s.

With the board's own rules: 300 s of play without any change to the memory. With Flip Screen on, 1859 of 1859 pictures drawn while the
game stands still are exact half turns, in two games. In play 97.8 % are, the others hold a change made while they are drawn.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, see the files. `sys` is the MiSTer framework.
