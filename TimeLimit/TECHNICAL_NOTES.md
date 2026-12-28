# Time Limit / Progress: technical notes

FPGA core for the arcade board of Time Limit (Chuo, 1983) and Progress (Chuo, 1984).
Built from the description of the hardware in MAME's `timelimt.cpp` and from the
games' own programs. It is a new implementation and not a port of another core.

## Games

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Time Limit | timelimt | vertical, clockwise | 4-way stick, 1 button |
| Progress | progress | vertical, clockwise | 8-way stick, 3 buttons |

ROMs are not included. Two players take turns. Every connected control works for both.

## Hardware

* Z80 at 3.072 MHz for the game, Z80 at 2.5 MHz and two AY-3-8910 for the sound
* 256 x 224, 16.0 kHz, 60.6 Hz
* coin lockout: with 9 credits the program turns further coins away
* scrolling background, 64 sprites, fixed foreground, 96 colours from three PROMs

## Flip

The board has two flip bits. Both programs set them together to turn the picture for
player 2 when the Cabinet switch is on Table, and the core does the same (MAME leaves
the picture upright).

Flip Screen in the menu is **additional functionality over original hardware**: it
inverts that signal, because no switch on the board turns the picture for player 1.
Also added: Pause and picture position.

## Open questions

* The clocks are those of The Pit, a board of the same family. They are not read from
  a Chuo board.
* The number of dots and lines outside the picture (384 x 264 in all) is also taken
  from that family.
* The game runs on every other picture. MAME does this because the speed then matches
  a video of a real board (MAME bug 8046). How the board does it is not known.
* The place of the sprites in a turned picture is assumed to be an exact mirror.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL 4).

* `make_rom.py <zips> <folder>` ROM images
* `run_all.sh` whole runs from power-on against MAME 0.276 or later: pictures, memory
  and everything written to the sound chips. The test bench stretches each picture by
  1024 dots (`rate=1`), because MAME runs at exactly 60 Hz.

Results for both games: demo (67 s), one player (90 s), two players at a table (90 s)
and every value of every switch. Every write to the sound chips, the latch and the
sound program equals MAME's, at most 0.9 ms apart. Pictures that differ were caught
while the program was changing them: MAME draws a picture at one moment, the core line
by line. The picture circuit fed with MAME's memory of those moments draws them equal.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py`.
