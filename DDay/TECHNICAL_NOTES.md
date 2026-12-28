# D-Day (Jaleco): technical notes

FPGA core for D-Day, Jaleco 1984 (developed by ELS), boards DD-8416 and DD-8417.
Built from the description of the hardware in MAME's `jaleco/dday.cpp` (0.289), the
game's own program and the contents of the PROMs. It is a new implementation and not a
port of another core. It is not the Olympia / Centuri game of the same name.

| Game | Set |
| --- | --- |
| D-Day (Jaleco, set 1) | ddayjlc |
| D-Day (Jaleco, set 2) | ddayjlca |

The monitor is vertical, turned clockwise. ROMs are not included.

## Hardware

12 MHz crystal. Main Z80, sound Z80 (3 MHz each), two AY-3-8910 (1.5 MHz), Intel 8257
that copies the sprite list, 128 sprites of 16 x 16 dots (the board has room for 256),
a background that scrolls, a text layer, 256 x 224.

## Flip Screen

**Additional functionality over original hardware.** The board can turn its picture, but
only the program does it, for player 2 on a cocktail table. That works too, with the
Cabinet switch at Cocktail. The program moves the sprites itself when it does so, which
means that the board's signal alone does not give a correct picture. "Flip Screen (added)"
in the menu therefore turns the finished picture, line by line, without a frame buffer and
without delay.

Also added: Pause and picture position. The game stops at any dot and goes on when the beam is back at the
same dot, so a pause changes nothing in the game. A new position starts with the next picture.

## A lost sound command

The sound program reads a command from memory and clears it in a second step. A command that
arrives in between is lost, so now and then an effect is missing. That is the game's own
program, and MAME does it too, at other moments: a few microseconds decide. With the gap
closed in test copies (`sim/fixrandom.py ... gap`) core and MAME can be compared exactly.

## What is not known about the board

* **Picture timing.** Only the crystal is known. The core uses 6 MHz dots, 384 dots x 264
  lines: 15.625 kHz and 59.19 Hz. MAME uses 60 Hz.
* **The processors' and sound chips' clocks** follow MAME 0.289.
* **The protection** is a Mitsubishi M54828P, a frequency counter that drives a display. The
  program sets four inputs and reads two segments. The core has MAME's table of answers.
* **The 8257.** The program sets the channels the other way round than the data sheet has it,
  so the board must have the chip's read and write lines swapped. MAME does the same.
* **Volume steps** of the sound chips follow MAME.

## Differences from MAME

* The text's two columns at the top and the two at the bottom of the turned picture are not
  see-through. MAME makes 17 dots solid instead of 16. The core uses whole columns.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `make_rom.py <zips> <folder>` ROM images
* `run_caps.sh` pictures, memory and sound writes from MAME 0.289 or later
* `test_video.py` the picture circuit on MAME's memory, against MAME's pictures
* `fixrandom.py`, `compare_run.py` whole games from power-on: memory and writes to the ports
  and the sound chips against MAME. The random numbers of the game depend on the exact
  moment, so both sides run with ROM copies that have a fixed sequence (tests only)
* `mame/reference_timing.patch` gives MAME the core's picture timing and exact time steps.
  Without it MAME stops the processor about 22 us too long for every sprite copy and runs
  at 60 Hz, and games drift apart by a few pictures. With it both write the same values
  in the same order, at most a few hundredths of a millisecond apart
* `compare_pix.py` the running core's pictures against MAME's own, `compare_sound.py` loudness,
  `report.sh` all of it for a list of runs

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
