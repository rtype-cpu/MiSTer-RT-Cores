# Mouser: technical notes

Mouser (UPL, 1983), a vertical arcade game. Runs the sets `mouser` and `mouserc` (Cosmos license) of MAME 0.276.

Copy the .rbf to `_Arcade/cores`, the .mra files to `_Arcade` and your own `mouser.zip` to `games/mame`. No ROM is part of this core.

## Controls

4-way joystick and Jump. Start 1P, Start 2P, Coin 1, Coin 2 and Pause are separate buttons.
With Cabinet on Cocktail the second player uses the second joystick and the picture turns for them.
The program counts a coin once when it is pressed, however long the button is held. The core keeps a
coin for at least seven pictures (added), because the program does not look at the coins while it sets up a scene.

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees. The board has no switch for it.
* CRT Position, and Pause. The game stops and goes on only between two pictures, so a pause changes nothing in it.

## What is known about the board

No schematic of Mouser is known. The picture circuit is derived from Crazy Climber's (Nichibutsu, 1980), whose schematic exists.

| | this core | source |
|---|---|---|
| Processors | two Z80, 4 MHz | oscillator noted from a board in MAME |
| Sound chips | two AY-3-8910, 2 MHz | MAME |
| Dot clock | 6.144 MHz | Crazy Climber schematic |
| Picture | 384 dots x 264 lines, 256 x 224 visible, 16.000 kHz, 60.61 Hz | Crazy Climber schematic |
| Sound tempo | 4 ticks for each picture, from the line counter | 240 Hz in MAME, a guess there |

## Differences from MAME

* Picture rate 60.61 Hz, MAME uses 60 Hz. The sound tempo follows it (242.4 Hz, MAME 240 Hz).
* The colour of a scrolled character is taken for each dot, as the hardware would do it. MAME takes one for the whole character and says so.
* The picture is drawn line by line while the program runs. MAME draws all of it at the end.

Not certain, and taken from MAME: a later sprite covers an earlier one. On Crazy Climber the earlier one wins. The program
puts the player into the last places on purpose, which fits MAME's order.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, see the files. `sys` is the MiSTer framework.
