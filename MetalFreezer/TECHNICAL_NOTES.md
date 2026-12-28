# Metal Freezer: technical notes

FPGA core for the arcade board of Metal Freezer (Seibu Kaihatsu, 1989). Built from the
description of the hardware in MAME's `metlfrzr.cpp` and `t5182.cpp` and from the game's
own program. It is a new implementation and not a port of another core.

One version of the game is known: Metal Freezer (Japan), set `metlfrzr`. Vertical monitor
(counterclockwise), 8-way stick, 2 buttons, two players take turns. ROMs are not included.

Each press of a Coin button is one short coin, however long it is held. (On the board, a contact that
stays closed for about a second counts as a jammed coin.) Coin 2 is the second slot, with a price of its own
(Coin B). The second player's Coin button also goes there.

## Hardware

* Z80 at 6 MHz, first 32 KB of the program scrambled
* Toshiba T5182 at 3.58 MHz: a Z80 with a program of its own, plays the sound and counts
  the coins
* YM2151 at 3.58 MHz, mono
* 256 x 224, 15.625 kHz, 59.6 Hz
* scrolling background with a part at the top that can stand still, 128 sprites, 256 colours

## Flip

Flip Screen is a switch on the board (SW1:3), and the board also turns the picture for the
second player of a table cabinet. MAME reads the switch but leaves the picture upright.

In a turned picture the game inverts the top bit of a sprite's position whenever the low
part is F0 to FF. The board must undo this, so the core does.

Added: Pause and picture position. Both take effect at line 200 of the picture, so that a pause
never loses or doubles an interrupt.

The game reads Flip Screen only once after power-on: use Reset after changing it.

## Open questions

* The size of the whole picture (384 dots x 262 lines) is that of Raiden, a later board of
  the same maker. It is not measured on this one.
* The moment at which the board picks up the sprites. The game writes them while the top of
  the picture is on the screen, so a picture can only show the list of the one before. The
  core copies the list at the end of the picture. The background's position is not delayed,
  so sprites trail a moving background by one picture. MAME draws them without this delay,
  and its source says that they are early by one or two pictures.
* Bits 5 and 6 of D700. MAME takes them for coin locks. The program sets each for 8 pictures
  after a coin, so they are coin counters, and the core never refuses a coin.
* Bit 1 of D606 and the two PROMs at 7f and 9c are not used. Their purpose is not known.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL 4).

* `make_rom.py` ROM image, `mame.sh` recordings of MAME
* `compare_run.py` whole runs from power-on against MAME: pictures, memory and everything
  written to the sound chip. With `rate=1` the simulation makes 60 pictures a second, as
  MAME does.
* `tb ... pauses=40` a run with pauses at random moments must equal the run without them
* `sdram_test.sh` the memory controller
* `controls_test.sh` every button of both pads
* `free_image.py` a test copy of the game for long runs, `compare_sound.py` loudness

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt51`: YM2151 by Jose Tejada, GPL-3.0
* `rtl/pll`: from the MiSTer NES core, with other frequencies
