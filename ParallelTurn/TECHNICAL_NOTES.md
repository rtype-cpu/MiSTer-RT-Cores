# Parallel Turn: technical notes

FPGA core for the arcade boards PT-8418 and PT-8419 of Parallel Turn (Jaleco, 1984).
Built from the description of the hardware in MAME's `pturn.cpp` and from the game's own
program. It is a new implementation and not a port of another core.

One game, set `pturn`. The monitor is vertical, turned clockwise. 8-way stick, 3 buttons: run, jump and run. Both run buttons do the same.
ROMs are not included. Two players take turns. Every connected control works for both.

## Hardware

* Z80 at 4 MHz for the game, Z80 at 4 MHz and two AY-3-8910 at 2 MHz for the sound
* 256 x 224 dots
* one colour, a background from a ROM that scrolls sideways, 32 sprites of 32 x 32 dots,
  fixed foreground, 256 colours from three PROMs
* a custom chip that gives the program jump distances

## Flip

The board turns the picture for player 2 when the Cabinet switch is on Cocktail, and the core
does the same.

Flip Screen in the menu is **additional functionality over original hardware**: it inverts
that signal, because no switch on the board turns the picture for player 1. Also added: Pause
and picture position.

## What is not known about the board

* **Picture timing.** Nobody has published a measurement. The core makes 15.625 kHz and
  59.19 Hz (384 dots x 264 lines at 6 MHz). MAME uses 60 Hz as a placeholder. The video board
  has one crystal of unknown value, and a board owner reported that one of 8.000 MHz works.
* **The timer of the sound program.** It runs three times per picture, as in MAME, and is made
  from the lines (every 88). It sets the speed of the music.
* **The custom chip.** The core gives the answers the program needs (CA73, CA74), as MAME does.
* **Background colour set 1** is shown as set 25, as in MAME. The reason is not known.
* **Sprites at the left and right edge** are cut off, as in MAME.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL 4).

* `make_rom.py <folder with zips> <folder>` ROM image
* `mame.sh` pictures, memory and chip writes from MAME (`cap.lua`)
* `obj/tb` the same from the core, from power-on. With `rate=1` the picture is 1376 dots
  shorter, because MAME runs at exactly 60 Hz.
* `norandom.py` test copies in which the program's random numbers are fixed. They come from
  the processor's refresh counter, so without this two runs drift apart.
* `test_video.py` the picture circuit fed with MAME's memory
* `compare_run.py` compares the two, `compare_sound.py` the recordings

In four runs of 90 to 100 seconds and eight short ones with every switch setting, all writes to
the sound chips and the latch equal MAME's. Pictures differ only where the program changes them
while they are drawn, and where play drifts by a dot late in two of the runs.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, changed: the chip's own 16 volume levels (for
  1 kOhm loads, the board's aren't known) and envelope restart
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
