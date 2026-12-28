# Micon-Kit Part II / Space Micon Kit: technical notes

Micon-Kit Part II and Space Micon Kit (SNK, 1978): 8080A at 2.048 MHz, 8255, 240 x 208 picture with 1 bit a pixel.

The picture is 15.625 kHz, 59.64 Hz, vertical, turned clockwise (as MAME's ROT90).
No schematic of the board is known. The memory map, ports and tone pitch are from MAME's miconkit.cpp.

## Controls

| Control | Use |
| --- | --- |
| Spinner, mouse, paddle, analog stick, or left / right | paddle; the one moved last is used |
| Serve | serve the ball |
| Start 1P, Start 2P, Coin | Start 2P needs two credits |
| Pause | stops the game |

Player 2 uses the second controller. "P2 Controls: Shared with P1" gives both players the first one.
The games turn the picture round for player 2 (cocktail table). "P2 Picture: Upright" turns it back.

## Not on the original board

Flip Screen, P2 Picture: Upright, P2 Controls: Shared, Pause, Color Overlay: Off.

## ROMs

Not included. `micon2.zip` and `smiconk.zip` of MAME 0.276 go in `games/mame`.

## Differences from MAME

- Bit 2 of the input port is the 2 player start button. MAME has it as "Cabinet: Cocktail", which is the
  same as a start button held down. Both ways are in the DIP menu under "2P Start".
- The replay scores of Space Micon Kit are 800, 1200 and 1600 (table at 0350 of the program). MAME says 800, 1000 and 1200.
- The blanking signal the programs wait for is lines 240-261 here. MAME uses 2.5 ms that end at the first line
  in view, a guess, so moving objects would be redrawn while in view. The game flow is the same.
- The 8255 keeps its input latch after a read. MAME clears it, so in Space Micon Kit the paddle shows in the wrong
  place for one picture when it first appears.

## Credits

Framework: MiSTer-devel. The rest: rtype-cpu, GPL-2.0-or-later.
