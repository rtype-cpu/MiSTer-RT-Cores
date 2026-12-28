# Black Hole (EFG Sanremo): technical notes

Black Hole (EFG Sanremo, about 1981), a vertical ladder game in the style of Space Panic: dig holes, let the monsters fall in
and fill the holes again. It is not the Galaxian type Black Hole, which has its own core.

**MAME 0.276 marks this game (`blackhol`) as not working.** The game itself runs there and here. The sound is missing in both.

Copy the .rbf to `_Arcade/cores`, the .mra file to `_Arcade` and your own `blackhol.zip` to `games/mame`. No ROM is part of this core.

## Controls

4-way joystick, Dig (A) and Fill (B). Start 1P, Start 2P, Coin 1, Coin 2 and Pause are separate buttons.
The board has one set of controls for both players, so both joysticks do the same.
To dig, stand still on an upper floor and press Dig. The ground floor cannot be dug.

The game has no test mode, and no service, tilt or coin lockout is known.

## Switches

| Switch | |
|---|---|
| 1, 2 | lives: 1, 2, 3, 4 |
| 3 | oxygen: slow, fast |
| 4 | bonus life at 5000 points: off, on (MAME: unknown) |
| 5, 6, 7 | coins, see the menu. `2C 1P*`: only the first credit costs two coins, a fault of the program |
| 8 | the program does not read it |

The program reads the switches when it starts and after each game over. Use Reset after a change.

## Known, and from where

| | this core | source |
|---|---|---|
| Processor | 8080A, 2 MHz | 20 MHz crystal. A photo of the board shows a 74160 and a 7442 next to it, which make 10 steps |
| Memory map, inputs | | MAME |
| Interrupt | RST 7, once a picture | MAME, the program has its routine there |
| Tiles | 32 x 32 of 8 x 8 dots, 28 rows in view, 3 ROMs | MAME, photo of the second board (three 74166) |

## Guessed

* The picture timing: 5 MHz dots, 320 a line, 262 lines, so 15.625 kHz and 59.64 Hz. It is what other 8080 boards with this
  crystal do. MAME has 60 Hz, also a guess.
* The place of the sync pulses: chosen so that the picture is in the middle.
* The moment of the interrupt: the first line after the picture, as in MAME.
* Which ROM is which colour: as in MAME.
* The coin input: the program adds a coin each time it sees Coin 1 low and then writes FF to port 1. So the board must hold one
  press in a flip-flop until bit 7 of that port clears it. MAME makes each press one picture long instead.
* That the processor never waits for the picture memory.

## Missing: sound

The board has discrete sound parts and an LM380 amplifier. Nobody has recorded or described the sounds, so this core is silent.
The program starts its sounds with port 1 bits 5 and 6 (steps, digging, coin) and port 2 bits 0 to 5 and 7. The core leaves them open.

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees, for a monitor turned clockwise.
* Shorter Picture, for tubes that hide an end of the picture: the 256 dots of a line are sent in 48 (6%) or 44.8 (12%) in place of
  51.2 us, in the middle of their old place. Every dot stays, and line rate, syncs and the game are the same. Off is the timing above.
* CRT Position (H Position: 2 dots a step) and Pause. A pause always lasts whole pictures, so the game goes on exactly as if there had been none.
  A coin put in during a pause counts when the game goes on.
* With two directions held at once the newer one counts. The board needs a real 4-way joystick, else the program goes left.

## Licence

Framework: MiSTer-devel. The rest, with the 8080 processor: rtype-cpu, GPL-2.0-or-later.
