# Popper: technical notes

FPGA core for the arcade board of Popper (Omori Electric, 1983). Built from the
description of the hardware in MAME's `popper.cpp`, whose author had the schematics,
and from the game's own program. It is a new implementation and not a port of another core.

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Popper | popper | vertical, clockwise | 8-way stick, 1 button |

ROMs are not included. Two players take turns. Every connected control works for both.

## Hardware

* two Z80 at 3.072 MHz with 2 KB of shared memory, one for the game and one for the sound
* two AY-3-8910 at 1.536 MHz
* 280 x 224, 16.0 kHz, 60.6 Hz
* one layer of 48 x 32 characters with a second colour for their background, 512
  sprites (32 for each strip of 16 lines), 64 colours from two PROMs

## Flip

The board has its own Flip Screen switch (SW2:5), and the program turns the picture
for player 2 when the Cabinet switch is on Table. Nothing was added for this.

Added to the original hardware: Pause and picture position.

## Differences from MAME

* Sprites: the board looks only at the 32 sprites of the strip it is drawing. The
  program therefore writes a moving sprite into three strips. MAME draws a sprite
  whole when it finds it in one of them, the core line by line. This follows from
  what the program writes, not from the schematics.
* Colours: the levels are those of the resistors (1k, 470 and 220 ohm). MAME stretches
  its colours afterwards, which mixes some of each colour into the others.
* The second switch of SW2 is Continue: the game says so in its own switch list. MAME
  lists it as unused.

## Open questions

* The number of dots and lines outside the picture is MAME's, marked there as not verified.
* When the sound processor's interrupt comes: every 32 lines, as in MAME.
* The place of the sync pulses in the blanking, so the picture is centred.
* The program resets the watchdog at least every 0.08 s. How long the board waits is not
  known, the core waits 3 s.
* On the schematics the sound ROM is 8 KB, only 4 KB are dumped. The program never reads the rest.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL 4).

* `make_rom.py <zips> <folder>` ROM image
* `norandom.py` test copies without the random numbers taken from the processor's R
  register, so that long runs stay the same in both
* `mkscript.py` inputs for a run
* `run.sh` one run from power-on against MAME: pictures, memory, everything written to
  the sound chips and the latch
* `model.py` works out the picture from the memory, to explain pictures that differ

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py`.
