# Mighty Guy: technical notes

Arcade core for Mighty Guy (Nichibutsu, 1986), written from the game programs
and the facts collected in MAME. No schematics of the board are known.

- Z80 at 6 MHz, second Z80 at 2.5 MHz with YM3526 at 4 MHz and Nichibutsu 1412M2
- 256 x 224 picture on a vertical monitor, 15.625 kHz, 59.41 Hz
- ROMs are not included: put `mightguy.zip` in `games/mame`

## Controls

Joystick 8-way, two buttons, Start 1P, Start 2P, Coin 1, Pause, Coin 2, Service
Coin, Test. The players take turns; both controllers work for either player.
The board has no coin lockout and no tilt input.

The switches are in the DIP menu. Flip Screen is a switch of the original board.
The eighth switch of the first block is meant for starting areas 5 to 8, but an
error in the program makes it read a wrong table, so it is left out.

## Protection

The music and effect data are stored coded in the ROM of the 1412M2. The core
does the decoding, tempo timer and sample playback of that chip itself. How the
registers work was found by others from the game programs (MAME). The tempo and
sample rates are estimates, not measured on a board.

## Not known from the board

- Picture rate and sync position: 384 x 263 at 6 MHz, as on the sister board
  Galivan, was taken. MAME uses 60 Hz.
- Tiles over sprites: a tile with bit 7 set covers the sprites where its colour
  is 12 to 15 after the colour table. MAME leaves out the second table row.
- Bits 3 and 4 of port 42, and the mix of music and samples.

Uses T80 (Daniel Wallner and others) and JTOPL (Jose Tejada).
