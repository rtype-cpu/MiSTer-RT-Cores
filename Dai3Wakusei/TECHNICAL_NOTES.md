# Dai 3 Wakusei / Warp-1 / Runaway: technical notes

Dai 3 Wakusei (Third Planet), Warp-1 and Runaway, three games of 1979 by Sun Electronics (Sunsoft) and Gifu Tokki.

| Game | Set | Picture |
|---|---|---|
| Dai 3 Wakusei | dai3wksi | turned to the left (CCW) |
| Warp-1 | warp1 | turned to the left (CCW) |
| Warp-1 (Taito) | warp1t | turned to the right (CW) |
| Warp-1 (bootleg, black and white) | warp1bl | turned to the left (CCW) |
| Runaway | runaways | turned to the left (CCW) |

The .mra files are in `releases`. No game files are included; the ROM zips are the ones of MAME.

## The board

- Z80 at 2.5 MHz (10 MHz / 4), 7 KB of program, 1 KB of RAM, 16K x 4 bit of screen memory
- 256 x 240 dots, one bit per dot; the colour depends on the place on the screen
- One interrupt per screen
- Up to six SN76477 sound chips
- The board turns the picture for player 2 (cocktail table)

The output is 15.6 kHz / 60.1 Hz.

## Controls

Stick (4 ways), Fire (High Speed in Runaway), Start 1P, Start 2P, Coin, Test, Pause. Hold Test while the game starts for the test screens. In Warp-1 hold Start until the game begins, it is not looked at all the time.

## Added, not on the board

- Flip Screen: turns the picture by exactly 180 degrees, for monitors mounted the other way round
- Player 2 picture "Upright": the picture is not turned for player 2
- Shorter Picture (menu CRT Picture): the board's picture is a little longer than many tubes show, which cuts off the bottom text line. This draws the same dots in 45 instead of 51 microseconds and shows all of them. On the cabinet used for testing, H Position -4 together with it shows both ends completely
- Pause, and H/V position for CRTs

## What is certain and what is not

- The program side is compared with MAME, screen memory and work RAM frame by frame: play, two players, switches and test screens.
- **Screen timing.** No circuit diagram is known. The core uses 320 x 260 at 5 MHz, the numbers of other boards of this maker with the same crystal.
- **Colours of Dai 3 Wakusei and Warp-1** are the tables of MAME.
- **Colours of Runaway.** MAME uses the table of Dai 3 Wakusei and marks it as wrong. The core has a table read from the photo of the screen on the original Gifu Tokki flyer: green at the top, blue-green in the middle, yellow below, green at the bottom edge, a yellow column in the middle and magenta text. The borders are good to about 8 dots. "Runaway colours: As MAME" in the menu brings the other table back. Better photos or a video of a real board are welcome.
- **Sound.** The chips are calculated from the part values and then set to the pitches and lengths of recordings of a Dai 3 Wakusei board. No recording is used in the core. Runaway has only four of the chips and sounds of its own; nothing is known about them, so it plays the sounds of Dai 3 Wakusei, as MAME does. That Warp-1 sounds the same is an assumption too. The black and white bootleg of Warp-1 starts its sounds with the opposite level. It never switches the invader movement sound on and instead changes bit 4 of the sound port all the time; what that did on its board is not known, so the movement is silent there, as in MAME.
- MAME says that a video of a real Warp-1 does not show the blinking red "fuel low" text. The core follows MAME.

## Simulation

`sim/build.sh` builds the simulation (Verilator 5 and GHDL), `sim/make_rom.py` joins the ROM files, `sim/obj/tb` runs it and can write pictures, sound, port writes and memory for every frame.

## Sources and licences

The core is GPL-3.0-or-later (see LICENSE).

- `sys`: MiSTer framework, GPL
- `rtl/T80`: T80 by Daniel Wallner and others, BSD style licence, see the file headers
- Facts about the board: MAME, `sunelectronics/dai3wksi.cpp` and `sound/sn76477.cpp`, BSD-3-Clause
