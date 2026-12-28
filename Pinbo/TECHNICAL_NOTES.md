# Pinbo / Lasso: technical notes

An FPGA core for two arcade boards of one family:

* **Pinbo** (Jaleco, 1984), both sets and the bootleg
* **Lasso** (SNK, 1982)

| | Pinbo | Lasso |
|---|---|---|
| Processors | 6502 at 750 kHz, Z80 at 3 MHz | three 6502 at 705.6 kHz |
| Sound | two AY-3-8910 at 1.5 MHz | two SN76489 at 2.82 MHz |
| Picture | 256 x 224, vertical (clockwise), 8 x 8 tiles, 64 sprites, 3 planes | 256 x 224, vertical (clockwise), 32 sprites, 2 planes, a bitmap for the rope |
| Line and picture rate | 15.625 kHz, 59.19 Hz | 15.69 kHz, 61.27 Hz |

The rates are not measured on a board. They follow from the crystals and the length of the music.

## Controls

Pinbo: button 1 is the left flipper and the launcher, button 2 the right flipper. The program also reads the stick in the bonus scenes and where a name is entered.
Lasso: stick with four directions, button 1 throws the lasso, button 2 shoots.
Both: two coin slots, start for one and for two players. Neither board has a service or tilt switch.

## Added by this core

* Flip Screen in the menu. The boards turn the picture only for the second player of a cocktail cabinet.
* Every press of a coin button gives one pulse of 50 ms. On the board the game stands still as long as the coin switch is closed.
* Lasso: of two directions at once only the last one counts, like on its stick for four directions.
* CRT position and pause. A pause begins and ends between two pictures, so the game goes on exactly as without it.

## ROMs

Not included. The .mra files name the files of the MAME sets `pinbo`, `pinboa`, `pinbos` and `lasso`.

## Parts by others

T80 (Daniel Wallner, MikeJ, Sorgelig and others) and the MiSTer framework (Sorgelig and others). See the headers of the files.
Facts about the boards: the MAME driver `lasso.cpp` and the operator's manual of Lasso.

GPL-3.0-or-later
