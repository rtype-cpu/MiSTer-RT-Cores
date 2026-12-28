# Cosmic Chasm: technical notes

FPGA core for the arcade game Cosmic Chasm (Cinematronics / GCE, 1983), MAME sets `cchasm` and `cchasm1`.
It is a new implementation, built from the schematics in Cinematronics' "Manual of Electronics" for the High-Speed
Vector Game System, with MAME's `cchasm.cpp` as a second source. ROMs are not included.

The monitor is vertical, turned counterclockwise. A dial, Fire, Thrust and Shield. Two players take turns.

## Hardware

* 68000 at 8 MHz, 64K ROM, 20K RAM, 6840 timer, watchdog
* refresh processor at 6 MHz: reads a list of lines out of the 68000's RAM and draws it on a 19 inch colour vector monitor
* audio board: Z80 at 3.58 MHz, Z80 CTC, two AY-3-8912
* the game draws a new picture 38.0 times a second

## From lines to a raster picture

The core steps the board's counters along each line and puts each point into a picture of 512 x 240 dots. One picture is
shown while the next is drawn. The raster is 692 x 270 dots at 10.667 MHz: **15.41 kHz, 57.09 Hz, 240 lines**, three
pictures for every two of the game. This is within the range of a 15 kHz monitor and keeps the movement even.

* **Smooth Lines** gives a point that falls between two scan lines to both of them.
* **Wide Lines** makes each point two dots wide.

## Controls

The dial counts like the game's shaft encoder: 256 counts are one turn of the ship. It works with a spinner, a paddle, a
mouse (buttons: Fire, Thrust, Shield), left and right on the pad, or the left analog stick. Speed and direction are in
the menu. Both controllers work for both players, as the board has one set of controls.

Service is the test button inside the coin door: it goes through the test pages. The program never looks at Tilt.

## Added, not on the original board

* **Flip Screen** in the menu
* **Sound Mix** in the menu: Board (the resistors of the schematic, default) or MAME (louder square waves)
* Pause, picture position, line options

## Where the core differs from MAME, and why

See `DIFFERENCES.md`.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4). `sim/cap.lua` records MAME, `sim/tb.cpp` runs the core with
the same inputs and `sim/compare.py` compares the drawing lists, the commands to the audio board and every write to the
sound chips. `mame=1` gives the core MAME's timing for that.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL, changed: levels and 16 envelope steps of the AY-3-8912, for outputs that
  are tied together

`releases/` is written by `mra/make_mra.py`.
