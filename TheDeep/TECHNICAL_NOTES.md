# The Deep / Run Deep: technical notes

An FPGA core for the arcade games **The Deep** (Woodplace, 1987) and **Run Deep** (Cream, 1988), board DE-0298-1.

ROMs are not part of this. Put `thedeep.zip` (and `rundeep.zip`, if your set is not merged) into `games/mame`.
The core needs an SDRAM module of any size.

## The board

Z80 6 MHz, i8751 8 MHz (coins, ROM banks, screen direction, part of the program), R65C02 1.5 MHz with a YM2203
at 3 MHz, Data East BAC06 (background) and MXC06 (sprites), text layer from discrete logic. The i8751 runs its
own dumped program here, nothing of it is imitated.

## Picture

256 x 240 in 384 x 272, 15.625 kHz / 57.44 Hz, turned counter-clockwise. **Flip Screen** is the board's own
switch SW1:8.

## Controls

Two buttons: drop left and drop right. A press of Coin is always a coin of 87 ms: the board refuses a coin whose
switch stays closed for more than about nine pictures.

## Requests to the i8751

The Z80 asks the i8751 for work with a write that pulls the i8751's interrupt pin low, and the i8751 releases the pin
with P3.1. The pin stays high for as long as P3.1 is low, also when the next write comes in that moment. Builds before
20270101 let such a write end the release too early, and the i8751 never noticed a request again. Run Deep writes
every 17.5 us at its start and lost its ROM banks that way after about half of all starts. `wait=` and `dirty=` of
the simulation try other moments for the start and random memory contents. How the board itself joins the two signals
is not known.

## Not measured on a board

* The 384 x 272 frame is that of Data East's other boards with these chips and a 12 MHz crystal.
* The i8751's second interrupt comes once a picture. Which line is not known, half a picture after the
  Z80's NMI is used.
* A write to E100 is taken as "copy the sprites", as on Data East's other boards with an MXC06.
* The title of The Deep opens the sea from the middle with the BAC06's row scroll. MAME 0.276 has not
  connected that memory and shows the whole sea at once.
* The balance of FM and PSG sound.

## From others

* T80 by Daniel Wallner and others
* JT8051, JT65C02, JT12/JT03 and JT49 by Jose Tejada (GPL-3.0). JT8051 has one more input here, `p2_driven`, for
  a port that outside logic holds, and JT03 plays a tone period of 0 like 1, as the YM2203 does.
* MiSTer framework (`sys`)

The rest is GPL-3.0-or-later. MAME's driver by Luca Elia was the source for the memory map.

## Simulation

`sim/build.sh` (Verilator, GHDL), `sim/make_rom.py` for the ROM images, `sim/cap.lua` and `sim/mame.sh` for
MAME's pictures and sound writes to compare with.
