# Mahjong Block Jongbou 1 and 2: technical notes

Block breaking with a bat and mahjong tiles, vertical. Alpha Denshi "68000 N" board: 68000 at 8 MHz, Z80 at 4 MHz,
AY-3-8910 at 2 MHz, 96 columns of 8 x 8 tiles. Picture 256 x 224, 15.625 kHz / 59.19 Hz. No SDRAM needed.
Adults only: there are girl pictures in the demo and between the rounds. The DIP "Show Girls" turns them off in the first game, and the .mra files start with it off (the board: on).

## Controls
Shot, Start 1P, Start 2P, Coin 1, Coin 2, Pause.
The dial works with a spinner, mouse, paddle, analog stick or left and right on the pad. The left mouse button shoots.
Player 2 has a dial and a shot button of their own. With one set of controls, choose Player 2 Controls: Same as Player 1.
The board has no service button, no tilt switch and no coin lockout.
Shot held while the game starts (or at Reset) leads into the board's own test of switches, sound and tiles.

## Menu
- Flip Screen (added): turns everything round. The board only turns the picture for player 2 on a cocktail table.
- Pad Speed: dots a picture. Spinner/Mouse Speed and Direction.
- H and V Position move the picture without shortening the sync.

## Switches of Jongbou 2
Its program uses switch 3 for the points at the start (30000 or 15000) and only one switch for the difficulty. It never
reads the switches Cabinet and Show Girls. MAME lists those of the first game.

## The small processor
Jongbou's Alpha 8511 was never read out. Kyros and Super Stingray have the same chip, and their programs exist.
Jongbou sends it the same commands, so the core follows the program of Kyros and not MAME's guesses:
- Jongbou asks for a step of 53 units and an interrupt every 4 steps. That is 442 interrupts a second; MAME has 960.
  The game reads the dial there.
- A coin counts once when the switch closes, however long it is held, and the next one after 27 ms open.
Not known: the clock of the chip on this board. 3 MHz were measured on a Kyros board.

## Not known, taken from MAME
The picture timing (59.19 Hz), the sound tempo (9600 interrupts a second), that port B of the AY goes nowhere, and the 1 kOhm load on its
three channels, added linearly.
No schematics or manual were found.
