# Attack UFO: technical notes

FPGA core for *Attack UFO* (Ryoto Electric Co., Japan, 1980): a 6502 and an early MOS 6560
video interface chip, the chip that later became known from the VIC-20.

| Game | Set | Rotation |
|---|---|---|
| Attack UFO | attckufo | CCW |

ROMs are not included. The `.mra` file names the zip it needs.

## Controls

| Control | Does |
|---|---|
| Left, right, A | Move and fire. Joystick 1 is player 1, joystick 2 is player 2 |
| Start, X, Select | Start 1 player, start 2 players, coin (either joystick) |
| L | Pause (added) |

The machine was a table for two: in a two player game the program turns the picture for player 2.

## Switches

| Switch | Values |
|---|---|
| Ships | 3, 4, 5, 6 |
| Bonus Ship | at 1500 or 1000 points |
| Unused | connected, does nothing that we have seen |

One coin per player. The program counts up to 99 credits and swallows further coins. There is
no sign of a coin lockout (see NOTES.md).

## Video and sound

Dot clock 4.0909 MHz, 260 dots x 261 lines: 15.734 kHz, 60.28 Hz, not interlaced. 201 x 252
visible, the game uses a window of 184 x 176 in it and the chip fills the rest with the border.
Three tone voices, one noise voice and a volume, all in the video chip.

## Additional functionality over original hardware

The board has none of these. They are marked "(added)" in the menu.

* *Flip Screen (added)*: turns the picture by exactly 180 degrees, without a frame buffer.
* *Colours (added)*: *Real machine* follows photos of a running table, *MAME* has MAME's colours.
* *Border (added)*: *Black* as on those photos, *White* as the colour number says in the later chip.
* *CRT Position (added)*: moves the picture.
* *Pause (added)*, also while the menu is open.

## Simulation

Needs Verilator 5 and Python 3, and MAME for the comparison. `sim/run_mame.sh` records a run of
MAME, `sim/tb.cpp` explains how to compare the board with it. The ROM image is the eight files
of `attckufo.zip` one after the other.

## Sources and licences

* The core is GPL-3.0-or-later. Board, video chip and 6502 are written for it.
* Memory map, clocks, switches and ROM names: MAME `attckufo.cpp` and `mos6560.cpp` (BSD-3-Clause), used
  as documentation, no code taken.
* MOS 6560/6561 data sheet; "The MOS 6560/6561 VIC-I chip" by Marko Mäkelä.
* `sys/` and `rtl/pll*`: MiSTer framework and Intel PLL files.
