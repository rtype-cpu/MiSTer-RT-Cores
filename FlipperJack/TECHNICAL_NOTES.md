# Flipper Jack: technical notes

FPGA core for the board of Flipper Jack, a video pinball by Jackson (1983). Built from the
description of the hardware in MAME's `flipjack.cpp` and the game's own program. It is a
new implementation and not a port of another core.

ROMs are not included. `releases/` is written by `mra/make_mra.py`.

## Controls

Left Flipper, Right Flipper, Shoot (hold it to pull the plunger) and Shake, which pushes the
table; too much of it ends in TILT. In an upright cabinet both controllers work for both
players, in a cocktail cabinet (Dip Switches) each player has their own.

The game has buttons only, no stick. For cabinets with two buttons, stick down is Shoot and stick up is
Shake: **additional functionality over original hardware**, on by default, "Stick = Shoot and Shake" in
the core's menu turns it off.

## Picture

256 x 192 on a vertical monitor, 15.306 kHz and 59.79 Hz. The counts are those the program
sets in the HD6845S CRTC.

* The board turns its picture only for player 2 of a cocktail table. The core uses the board's
  own bit for that.
* Flip Screen in the core's menu turns the picture by exactly 180 degrees and is **additional
  functionality over original hardware**. No frame buffer is used.
* While the table is being shaken the program moves the CRTC's start address by one character,
  so the picture jumps by 8 dots. MAME leaves this out.
* The program sets the CRTC to no lines at all while it draws a new screen. The core then shows black,
  as an HD6845S should; MAME goes on showing the picture. Not checked on a board.

Also added: Pause and picture position.

## Differences from MAME, and open questions

* **Colours of the picture memory.** MAME draws its dots always white and loads the board's colour
  PROM without using it. The PROM is addressed by the colour code of the character and has a
  colour only for the codes 01 to 3F. Used for these dots it gives the letters FLIPPER on the title
  a plain red shadow, where MAME shows a mix of red and white, and it changes nothing in the
  game itself. This is a conclusion from the data and has not been checked on a board.
* **Clocks** are MAME's (4 MHz for the processors, 2 MHz for the sound chips, 6 MHz for the dots).
  Nobody has measured them on a board.
* **Sync.** The CRTC's horizontal pulse starts right after the picture and lasts 20 us. The core
  gives a normal pulse of 4.7 us that centres the picture instead.
* The two sound chips are mixed at the same level, as in MAME. No drawing of the amplifier is known.
* The volume steps are those of an AY-3-8910 with a load of 1 kOhm, as MAME assumes. The load on this
  board is not known; with 2 kOhm the middle volumes would be 0.7 to 1.0 dB louder.
* A write to register 13 also restarts the envelope's period counter, as in the model made from the chip's die
  (`lvd2/ay-3-8910_reverse_engineered`). MAME lets the counter run on, so long envelopes can step at another moment.
* The program gives pulses on two pins of the 8255, for a payout or a counter. They are not
  connected. The board has no output that shuts the coin slot, so none is imitated.
* Possible waits of the processor for the picture memory are not modelled, as in MAME.
* The switch that MAME calls "Bonus Life: None" gives a credit instead of a ball in the program
  (at 230B), so the .mra names it that way.

## Tests

Results against MAME 0.276, with the same inputs at the same times, from power-on, with this source unless noted:

* 14 runs of 10 to 70 seconds: demo, one player, a game up to GAME OVER, two players upright and
  cocktail, shaking up to TILT, coins, and every switch in both positions. All register writes and
  all commands to the sound chips are the same, in the same order and within 7 us.
* Five runs that were **set up by putting values into the memory** at the same moment in both: the
  score just below a bonus, and the last ball. The first bonus (150000 or 200000) and the next one
  come as a ball or a credit as the switches say, and entering a name works. Not reached by playing.
* A coin input held for 0.1, 0.5 or 2 seconds gives one credit in both.
* The memory at every picture: single bytes that change at that very moment, bytes of the processor's
  stack, and one digit of Match Play. The program takes that digit from the refresh register of the
  processor, which counts instructions, so an interrupt one instruction earlier or later changes it.
* Every picture of the 14 runs in the core's own colours (26472): 24047 are equal to MAME's, 34 have
  dots that MAME shows one picture earlier, 2391 are different. Those are the colours of the title
  (1876), pictures while the program has the display switched off (467), the shaken table (32), all
  three described above, and that digit (16).
* The same pictures against what the beam would find in MAME's memory on each line
  (`compare_beam.py`): 26470 of 26486 are equal to the dot; the other 16 are that digit.
* The picture circuit alone, fed with MAME's memory: 43 of 52 pictures equal; the other 9 are the title
  with its colours, and equal when these are left out.
* Flip Screen on in four whole runs (demo, play, shaking, two players cocktail): all 6196 pictures are
  turned by exactly 180 degrees, compared in the same way. Not switched while the game runs. Done with
  the source before the last change, which left the picture circuit as it was.
* Two complete two-player games of 98 seconds, upright and cocktail: all writes equal, 11763 of 11798
  pictures equal to the dot, the other 35 are the Match Play digit. Player 2's turns alone are 6009 pictures;
  10 of them have that digit.
* A sign of its own for each position of every switch, the same in both. Drop Target shows none on the screen,
  only in the memory.
* Shoot and Shake with the stick only (`STICK=1`), in play and up to TILT: the same writes and pictures again.
  `test_controls.cpp` tries every combination of the inputs.
* Sound: the spectrum follows that of MAME (correlation 0.98 to 0.99 in the middle of each run, 0.59 or more at the
  worst moment) at 98 to 101 % of its loudness. Not compared with a board.

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `make_rom.py` ROM image, `run_caps.sh` pictures, memory and register writes from MAME
* `run_core.sh`, `compare_run.py` whole runs from power-on with the same inputs, against MAME
* `compare_all.py`, `compare_beam.py` every picture of a run (`FIRST=1 EVERY=1`, for the second also `VIDEO=1`)
* `test_video.sh` the picture circuit fed with MAME's memory, against MAME's picture

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changed in December 2026: volume steps and the 16 envelope
  steps of the AY-3-8910 (curve 7), restart of the envelope's period (`ENV_RESET`). A tone or noise period of 0
  plays like 1. The levels come from Matthew Westcott's measurement of 2001, as given in MAME's `ay8910.cpp`
