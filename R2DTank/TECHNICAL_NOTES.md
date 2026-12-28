# R2D Tank: technical notes

FPGA core for the arcade board OVG-17A of R2D Tank (Sigma Enterprises, 1980).
Built from the game's own program, the notes in MAME's `r2dtank.cpp` and the schematics of
Sigma's Spiders, which uses the same chips. It is a new implementation and not a port of
another core.

On that monitor the top half of the score row was cut at the default position; CRT Position H +3 showed all of it,
with V left at 0. Other monitors may need another value.

One game, set `r2dtank`. ROMs are not included. The monitor is vertical, turned
counterclockwise (MAME ROT270). For a clockwise monitor set the DIP switch Flip Screen to On.
4-way stick and one button. Two players take turns; with the Cabinet switch on Upright every
connected control works for both, on Cocktail the second one is player 2.

## Hardware

* 6809 at 700 kHz for the game, 6802 at 895 kHz and two AY-3-8910 for the sound
* HD46505SP (6845): 45 x 276 characters and lines, 15.556 kHz, 56.36 Hz, 256 x 224 dots
* bitmap in eight 4116 (one bit per dot) and three more (one of 8 colours for 8 dots)

## Differences from MAME 0.276

No schematic of the board was found and nobody measured one for this core. These follow from the program:

* **The data bus to the PIA and the sound latches is inverted in both directions** (8226 bus
  drivers). MAME inverts only the writes and needs a hack in the answer of the sound processor
  so that the game doesn't stop at the end of a tune. With the inversion no hack is needed. The
  sound program clears bit 1 of every switch value, so that the 6809 never sees 0, which means
  that the tune has ended.
* **Two pictures.** Bit 5 of the sound PIA's port B selects which half of the memory is
  shown. The game draws the big tank of the title in the hidden half. MAME always shows the
  first half, so there the tank is seen while it is drawn, and its flashing in red and blue is missing.
* **A third set of switches** on port A of the second AY: flip screen, extra credit, number of
  enemy tanks. MAME reads the stick there. MAME's set B moves the picture: bits 2-4 up and down,
  bits 5-7 left and right, each from -4 to 3 characters of 8 dots. Bits 0 and 1 do nothing.
* **Vertical blanking.** The program waits for the start of the blanking. With MAME's
  polarity it waits for the end.
* **Test switch.** NMI starts a test of the memory, switches and buttons while no game is played.
  It is in the menu. MAME has no such input.

The effects of "Enemy Tanks" and "Unknown A3 (timer)" are read from the program and not confirmed
with a manual.

* **Commands during a tune.** The sound program plays its tunes with interrupts off and then throws away
  a command that is still waiting, by reading the port of its PIA. MAME doesn't connect the interrupt to
  the PIA and holds it until it is taken, so there one more sound starts after the tune. That happened
  twice in 92 seconds of play. The core has the interrupt on the PIA.
* **Battery memory for the coin counters.** Its data bus is inverted and in reverse bit order between writing
  and reading: the program writes a digit that way and reads it back plain. MAME stores it as written, so there the
  counters never count. Six digits, only for coin slot 1; the program doesn't count slot 2.
* **Coins.** The program stops the game until the coin switch opens again. That is fine for a coin
  but not for a button that is held, so the core turns each press into one pulse of 0.1 s.

Added: Pause, and picture position in steps of 2 dots and 1 line. A new position is taken over in the
middle of a picture, so that no sync pulse is cut.

There is no coin lockout on this board: the program has no output for one. The service switch
shows the coin counters, which are kept in the board's battery memory and saved when the menu opens. The
machine stands while they are read, also when the menu doesn't pause the game.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5).

* `mkscripts.py` writes the test runs (demo, play, two players, all switches, coins, service)
* `mame.sh` memory, pictures and chip writes from MAME (`cap.lua`; `BOARD=1` applies the inverted bus)
* `runs.sh` the same from the core, from power-on, and `compare_run.py` compares the two
* `results.py` makes the table in `RESULTS.txt`, `compare_held.py` compares short and long coin presses
* `compare_ay.py` compares the writes to the sound chips, `compare_sound.py` compares the loudness of soft and loud sounds, `raster.py` checks pictures against the core's own memory

* `save/` tests saving with MiSTer's own `hps_io`: load, coins, open the menu, save, load again, compared with
  MAME's saved file (`cap.lua` corrects the bus of the battery memory there)

Result: `sim/RESULTS.txt` has all numbers. In 29 runs (demo, play, two players at a table, every value of
every switch, coins held 0.1, 0.5 and 2 s in both slots, service) 2191 memory dumps were compared. They are equal except for bytes
that are being drawn at that moment, and one byte left in the hidden picture when a coin stops the
title. Every command to the sound processor comes within 0.02 ms of MAME's.

The picture is drawn line by line, as on a monitor, so objects that move while they are shown can
differ from MAME, which draws a whole picture at once.

The game shows a black screen for about 9 seconds after the start. The program waits that long.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/mc6809is.v`: 6809 by Greg Miller, BSD licence (`mc6809_LICENSE.md`), changed to one clock with enables
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a patch (COMP 7) for the 16 measured volume levels
  of the AY-3-8910 at 1 kOhm. The load resistors and the mixing on this board are not known; MAME takes the same
* `rtl/cpu6802.sv`, `rtl/pia6821.sv`, `rtl/crtc6845.sv`, `rtl/board.sv`: new

`releases/` is written by `mra/make_mra.py`.
