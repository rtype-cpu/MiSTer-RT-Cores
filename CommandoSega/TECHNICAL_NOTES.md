# Commando (Sega): technical notes

Commando (Sega, 1983), a vertical arcade game. Runs the set `commsega` of MAME 0.276. It is not the Commando of Capcom.

Copy the .rbf to `_Arcade/cores`, the .mra file to `_Arcade` and your own `commsega.zip` to `games/mame`. No ROM is part of this core.

## Controls

4-way joystick, Fire 1 and Fire 2. Start 1P, Start 2P, Coin 1, Coin 2 and Pause are separate buttons.
With Cabinet on Upright both joysticks play. With Cocktail the second player uses the second joystick and the picture turns for them.
The program counts a coin once, when the button is let go, however long it was held. The board has no service or tilt switch.

The Coin A switches also set the bonus life: 30000 or 50000 points. That is a fault of the program.
The switch DSW1:4 belongs to code for endless lives, which nothing in the program calls. It has no effect.

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees. The board has no switch for it. The picture comes one line later.
* CRT Position, and Pause. A pause begins and ends at the interrupt, so it changes nothing in the game.
* A coin stays for two pictures at least, so a very short press counts, also one while the game is paused.

## What is known about the board

The game runs on the board Konami made for Loco-Motion, Jungler and Tactician. No schematic of the Commando board was found.
The Centuri service manual of Loco-Motion has the full schematic. The two boards have the same timing PROMs.

| | this core | source |
|---|---|---|
| Processor | Z80, 3.072 MHz | 18.432 MHz crystal, schematic |
| Sound | Z80 and two AY-3-8910, 1.789772 MHz | 14.31818 MHz crystal, schematic |
| Dot clock | 6.144 MHz | schematic |
| Picture | 384 dots x 264 lines, 256 x 224 visible, 16.000 kHz, 60.61 Hz | schematic, timing PROM |
| Interrupt | NMI at the first line after the picture | schematic |
| Objects | 8 of 16 x 16 dots and 16 bullets of 4 x 4 in a line | schematic, layout PROM |

## Differences from MAME, taken from the schematic

* The processor waits when it reads the memory of the picture or a switch while the picture circuit uses it. MAME has no waits.
* Objects 2 to 7 of a line sit where MAME has them. The last two (objects 0 and 1) are one line higher. Of the bullets, all but
  the last four are one line lower.
* Where objects or bullets overlap, the first one in the order of the circuit stays: 10 to 15, 0, 1. In MAME it is the
  highest number, for both.
* An object at the right end of the line comes back at the left edge.
* A bullet has the plain colour of the palette PROM. MAME draws it twice, which darkens it to 60 %.
* The interrupt of the sound processor comes when the program takes the signal away. MAME takes the other edge.
* The tone counters of the sound chips start at 0 when the program shortens a period. MAME keeps the rest. Only the phase differs.
* The board starts the game again after 15 pictures without a sign of life, MAME after about 3 seconds.
* The picture is drawn line by line while the program runs. MAME draws all of it at the end.

The board can also show stars and put filters on the sound channels. This program uses neither, so they are left out.
The music stops with the first soldier shot and starts again later. MAME calls that a fault. It is what the program does.

The place of the sync pulses is chosen so that the picture is in the middle.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, see the files. `sys` is the MiSTer framework.
