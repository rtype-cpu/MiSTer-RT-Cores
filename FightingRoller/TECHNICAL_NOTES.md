# Fighting Roller / Roller Aces: technical notes

FPGA core for the board of Fighting Roller / Roller Aces (Kaneko, 1983). Built from the
description of the hardware in MAME's `rollrace.cpp` and from the games' own programs. It is
a new implementation and not a port of another core.

## Games

| Game | Set | Monitor |
| --- | --- | --- |
| Fighting Roller | fightrol | vertical, turned counter-clockwise |
| Roller Aces (set 1) | rollace | vertical, turned counter-clockwise |
| Roller Aces (set 2) | rollace2 | vertical, turned clockwise |

ROMs are not included.

Coin slot A is Coin on the first controller, coin slot B is Coin on the second one. Each slot has
its own price switches. The board has no output that blocks the coin slots.

## Missing: the analog sound effects

The program writes to EC00-EC0F, and MAME's notes take that for analog sound effects. How those
circuits work is not known: no schematic or recording was found so far. They are silent here,
as they are in MAME. Music and the other effects come from three AY-3-8910.

## Picture

256 x 224, 15.6 kHz and 59.2 Hz. The number of dots and lines outside the picture is assumed
(384 x 264 in all); no measurement of a board was found.

* Flip Screen in the menu is **additional functionality over original hardware**. The board
  can turn the picture, but only the program does it: for the monitor's direction and for
  player 2 of a cocktail table. There is no switch for it. The menu switch inverts those
  same signals.
* Also added: Pause, picture position, Stereo Mix.
  Pause takes hold and lets go at one fixed point of the picture, so the game goes on exactly where it stood.
  A new picture position is taken over once per picture, below it, so no sync pulse is cut short.
* MAME hides a sprite whose x or y is exactly 16. That looks like a workaround: a falling
  letter of the title blinks for one picture. The core shows such sprites.

## Assumptions

* The sound program is interrupted four times per picture, 240 times a second in MAME. The
  source of that clock on the board is not known. Here it comes every 66th line.
* D900 always reads 51, as in MAME. What the chip there does is not known.
* The volume steps of the sound chips and their places (two on the right, one on the left)
  follow MAME and were not measured on a board.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `make_sets.py <zips> <folder>` test copies of the ROMs, without the Z80's R register as a
  source of random numbers, so that whole games can be compared
* `make_scripts.py` the inputs: play, two players on a cocktail table, other switches
* `run_all.sh`, `compare_run.py` whole runs from power-on: pictures, memory and sound writes
  against MAME
* `compare_ticks.py` the sound chips' registers at each sound interrupt
* `test_flip.py` the picture with Flip Screen, against the normal one
* `compare_flip.py` play with Flip Screen on and off, every picture
* `compare_pause.py` play with random pauses against the same play without
* `test_position.sh` changes the picture position at random and measures every sync pulse
* `test_video.py` the picture circuit alone, on the memory of MAME captures

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added

`releases/` is written by `mra/make_mra.py`.
