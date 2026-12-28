# Gomoku Narabe Renju: technical notes

FPGA core for the arcade game Gomoku Narabe Renju (Nichibutsu, 1981), set `gomoku`.
It is a new implementation, built from the description of the hardware in MAME's `gomoku.cpp`
and from the game's own program and PROMs. ROMs are not included.

The monitor is vertical, turned clockwise. 8-way stick and one button (Place Stone).
One player against the machine, two in turns, or two against each other.
At a table cabinet the second Start press after Start 2P chooses: Start 1P in turns, Start 2P against each other.

## Hardware

* Z80 at 1.536 MHz
* 32 x 32 characters over a board that three PROMs draw; a small RAM holds stones and cursors
* four voices from one adder: three with short waveforms, one that plays samples (counting aloud, the click of a stone)
* 16.000 kHz and 60.61 Hz, 256 x 224 dots

## Added, not on the original board

* **Flip Screen**: no switch on the board turns the picture for player 1
* **Line Rate** 15.7 kHz: each line is 2% longer, for monitors that dislike 16.0 kHz. The game then runs at 59.5 Hz.
* Pause, picture position. Position and Line Rate changes and pauses start at one fixed point of the picture, away from the syncs, so every sync pulse stays whole
* With the Cabinet switch on Upright both sticks work for both players.

## Where the core differs from MAME, and why

* **Speech and stone click.** MAME sets their speed and volume by hand. The program writes both: 6018-601D is what
  is added to the phase, 6818-681D the phase, 681E the volume, as for the other voices. The speech speed equals MAME's
  number; the click is a third faster than in MAME, and both fade as the program says.
* **Latch output 7** (MAME: "start LED?") goes low when a sample is loaded and high when it may play. It clears the
  mark that the FF at the end of a sample sets. Output 6 switches the sound on.
* **Bit 3 of port 7800.** At 1, as in MAME, the program overwrites the speed of voice 3 with a number from its tunes,
  mostly 0, and no sample could play. So the bit must be 0 at least while one plays. The core has 0 all the time.
* **Increments** have 24 bits, MAME uses 12. The tunes that were tried need no more than 12.
* **Player 2 at a table cabinet.** The program sets latch output 1 for player 2 when the Cabinet switch is on Cocktail.
  MAME stores it and does nothing. The core turns the picture.
* **Interrupt.** Latch output 0 holds the interrupt flip-flop clear. MAME ignores it.
* **Colours of board and stones.** MAME picks them by hand. The core drives PROM 1L with five signals (board, line,
  something here, black, white). The result is the same.
* **Picture rate.** MAME uses 60 Hz and 256 lines as a placeholder. The core uses 384 dots x 264 lines at a third of
  the crystal, which is what MAME assumes for Wiping, a later game of the maker with the same crystal. Not confirmed.

## Not known

* No schematic or manual was found. The clock of the Z80 is MAME's guess.
* How the board places the PROM picture when it is turned. The core turns everything together.
* What a cursor looks like where it touches a stone of the other colour. The core shows the cursor, as MAME does.
* The flyer shows a red cursor. PROM 1L has no red, so the flyer may show an earlier version.
* What bit 3 of port 7800 is. If it is 1 between samples, the program gives voice 3 a fixed speed and the volume of
  voice 2 while tunes play. The core is silent there, as MAME is.
* PROM 9K has the strobes of the sound circuit. Its order is built in here, the PROM is not loaded.
* The board has no tilt and no coin lockout. The service coin counts like coin slot 2.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4), `sim/make_rom.py` the ROM image, `sim/mkscript.py` the
inputs. `sim/mame.sh` saves pictures, memory, sound writes and sound from MAME (`cap.lua`), `obj/tb` the same from the
core (`mame=1` for MAME's timing and rules), `sim/compare_run.py` compares.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
