# Tank Busters: technical notes

FPGA core for the arcade board of Tank Busters (Tehkan / Valadon Automation, 1985,
boards 6009-A and 6009-B). Built from the description of the hardware in MAME's
`tankbust.cpp`, the manual's pinout and switch tables, and the game's own programs.
It is a new implementation and not a port of another core.

ROMs are not included (MAME set `tankbust`).

## Hardware

* Z80 at 7.159 MHz for the game, Z80 at 3.580 MHz and two AY-3-8910 / YM2149 at
  0.895 MHz for the sound, all from one 14.31818 MHz crystal
* 320 x 240, 15.70 kHz, 59.92 Hz, monitor turned clockwise
* scrolling background, 64 sprites of 32 x 32, fixed text, 128 colours from PROMs
* 8-way stick, fire and turret buttons, two players in turns
* four coin slots: 1/2, 1, 3 and 7 credits, or twice as many (switch 3)

## What the board does and MAME leaves out

* **Table cabinet.** The manual has a wire "upright/table" and controls for player 2.
  The program reads the wire at bit 6 of E800 and the controls at E804, and sets E005
  during player 2's turn, together with other text, scroll and sprite positions: the
  board turns the picture. Set Cabinet to Table for this.
* **Picture off.** The program sets E006 to 0 while it builds a screen. The core shows
  black in that time, MAME shows the half built screen for a moment.
* **Tempo of the sound.** The sound program waits for a counter on port B of the first
  sound chip. MAME steps it with every read, which makes the music too slow (its source
  says that a recording fits a third more speed). Here it is a counter from the crystal.

## Flip

No switch on the board turns the picture for player 1. Flip Screen in the menu is
**additional functionality over original hardware**: an exact half turn, without a frame
buffer. Also added: Pause and picture position. The pause begins and ends after the last
dot of a picture, so no interrupt is lost or added, and a new picture position counts from
the next picture on, so no sync pulse is cut.

## Open questions

* No drawing of the board is known. The number of dots and lines outside the picture
  (456 x 262 in all) is chosen, not measured.
* Tempo counter: 218.5 steps per second, the power-of-two division of the crystal that
  comes nearest to that recording.
* E803 gives the program random numbers. The core has a 17 bit shift register there that
  never stops. It can't be a plain counter: the program draws places for new tanks in a
  loop of fixed length, and with a counter that loop can go on for ever.
* Colour resistors and the order of the PROM outputs follow MAME.
* The time of the watchdog (3 seconds here).
* Ports 4000 and 4040-4045 of the sound program look like a further sound device that
  no known board has.
* The place of the turned picture is taken to be an exact mirror. The program's own
  numbers fit that within one line.

## Tests

`sim/` has the simulation. `build.sh <rom image>` builds it (Verilator 5 and GHDL 4).

* `make_rom.py <zips> <folder>` ROM image
* `run_all.sh` whole runs from power-on against MAME: pictures, memory and everything
  written to the sound chips. `rate=1` makes the picture rate exactly 60 Hz and `rules=1`
  uses MAME's random numbers, sound counter and interrupts, so that both can be compared.
* `compare_states.py` the picture circuit fed with MAME's memory
* `compare_sound.py` loudness in pitch bands
* `tb pauses=100` random pauses, `compare_pause.py` compares with the same run without them
* `scripts/long.txt` five minutes of random play with the own rules of the core
* `tb_sync.cpp` the sync pulses while the picture position changes

The game's own work often takes nearly a whole picture. Whether it is ready in time can
hang on a few clocks, and if not, the game is one picture late from there on. MAME does
the same when it is moved by a few clocks: `CYCLE` and `DELAY` in `cap.lua` do that.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a small change for this chip's volume levels,
  16 envelope steps and period 0
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py`.
