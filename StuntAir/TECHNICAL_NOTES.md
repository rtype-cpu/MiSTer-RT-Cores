# Stunt Air: technical notes

FPGA core for the arcade board of Stunt Air (Nuova Videotron, 1983). No schematics are
known. It is built from the description of the hardware in MAME's `stuntair.cpp`, which
comes from tests on a real board, and from the game's own program. It is a new
implementation and not a port of another core.

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Stunt Air | stuntair | vertical, clockwise | 8-way stick, fast shot, slow shot |

ROMs are not included. The cabinet has one set of controls and two players take turns,
so every connected control works for both.

## Hardware

* two Z80 at 3.072 MHz, one for the game and one for the sound
* two AY-3-8910 at 1.536 MHz
* 256 x 224, 16.0 kHz, 60.6 Hz
* a scrolling layer and a text layer of 32 x 32 characters, 64 sprites
* 2 KB of battery RAM, which keeps the high scores and the credits
* a 32 byte PROM at 7a, not used by the core: probably an address decoder. Its first five
  bytes are FE FD FB F7 EF, the others FF, so it selects one of five things: that fits the five
  8 KB program ROMs.

Credits stop at 90. The program only writes the two coin counters to E000, the board has no
coin lockout: a coin at 90 credits is counted and gives nothing.

## Switches

* Clear Scores at Power On (switch A-1, not named in MAME): the program looks at it when it
  starts, but at the value that the battery RAM still has from the time before. So set it, let
  the game run for a moment and reset. The factory table comes back and the credits are gone.
* Clear Credits and Scores (bit 2 of the port with the coins, MAME doubts that it is a real
  switch) does the same.
* Infinite Lives is a switch of the board, not an addition. With the same inputs the ships go
  3, 2, 1 with the switch off and stay at 3 with it on (seen in MAME).

## Added to the original hardware

* Flip Screen: the board has no such switch. The core turns the picture by exactly 180
  degrees, without a frame buffer.
* Pause. It starts and ends at the same dot of the picture, so it takes whole pictures and the
  game goes on as if nothing had happened.
* Picture position. A new position is taken over in the middle of the picture, away from the
  sync pulses.
* A press of a coin button, short or long, reaches the board as a pulse of four pictures, about
  as long as a coin holds down its switch. The program can miss a tap of 20 ms, and it counts
  the first coin twice when the switch stays closed for eight pictures (the same in MAME).

## Open questions

No schematics and no measurements of the board are known, so these are assumptions:

* the number of dots and lines (those of other boards with an 18.432 MHz crystal and a
  256 x 224 picture)
* the clock of both processors: crystal / 6, as in MAME
* the interrupt that sets the speed of the music: 420 Hz, MAME's estimate from a recording
* the colour resistors: even steps, as in MAME
* where the colour of the text comes from: white, as in MAME
* text without bit 7 (INSERT COIN, START PLAYER 1, GAME OVER) and sprites: the core draws this
  text under the sprites. MAME draws it over them, but by a slip in its source: the choice of
  the layer is passed as the priority of the draw call and has no effect. In all the pictures
  compared so far no sprite touches such a letter, so the game does not tell which is right.
* the parts that port B of the first sound chip drives (the program writes to it with the
  drums). They are missing here and in MAME.
* the board has two amplifiers, MAME's notes call the sound stereo. Which chip goes where
  is not known, so both chips are on both sides.
* how long the watchdog waits: 3 seconds. The program never leaves it alone for more than
  0.07 seconds.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL 4).

* `make_rom.py <zips> <folder>` ROM image
* `mkscript.py` inputs for a run
* `run.sh` one run from power-on against MAME: pictures, memory, and what is written to the
  sound chips and the registers. The simulation then uses MAME's 60.0 Hz; `mame=0` gives
  the timing of the core.
* `loudness.py` compares the sound of a run with MAME's
* `sync_test.cpp` changes the picture position 1000 times at random and measures every sync pulse
* `tb ... pauses=<seed>` pauses at random, `tb ... coin=<value> hold=<us>` presses a coin button
  at random moments and prints the credits
* `model.py` works out the picture from the memory, to explain pictures that differ

### Results

Every 15th picture of eleven runs from power-on (demo, one player, two players, all switches)
was compared with MAME 0.276, with the interrupts at MAME's times: 1856 of 1860 are equal. In
the other four the program changes the scene or redraws the ship while the picture is being
drawn. The core draws line by line and MAME draws the whole picture at once; the memory of both
is the same there. All writes to the scroll register, the latches, the coin counters and the
sound command are equal.

The sound program has a race: its timer interrupt can come between choosing a register of a
sound chip and writing to it. So in three of the runs some sound writes come in another order
than in MAME.

The loudness follows MAME's with a correlation of 0.99, but only 0.72 to 0.88 between 100 and
400 Hz. There two channels play the same note, and their sum depends on how the two counters
stand to each other. Worked out from the same list of writes, a counter that starts again at 0
and one that keeps the rest (as in MAME) differ by the same amount, 0.80, and only in that
band. Which of the two the chip does is not decided here.

Battery RAM (kept, cleared by each of the two switches, 90 credits, a new high score) and the
turned picture (exactly 180 degrees) were tested too.

With random pauses in a played game all writes, the sound, the memory and the pictures stay the
same to the byte. After 1000 random changes of the picture position all sync pulses have their full
length. Both coin buttons give one credit per press when held for 20 ms to 2 s.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py`.
