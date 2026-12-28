# Car Jamboree: technical notes

FPGA core for the board of Car Jamboree (Omori Electric, 1983). Built from the description of
the hardware in MAME's `carjmbre.cpp` and `popper.cpp` (Omori's Popper of the same year has a
very similar picture circuit) and from the game's own program. It is a new implementation and
not a port of another core.

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Car Jamboree | carjmbre | vertical, clockwise | 4-way stick, one button (speed) |

ROMs are not included. `releases/` is written by `mra/make_mra.py`.

After power-on the program tests its memory for 29 seconds and shows moving garbage meanwhile.
That is how the game works, it is the same in MAME.

## Picture

256 x 224, 16.000 kHz and 60.61 Hz (18.432 MHz crystal, 384 x 264 dots at 6.144 MHz). The counts
are those MAME gives for Popper, they are not measured on a Car Jamboree board.

The board only turns its picture for player 2 of a cocktail table, it has no switch for it.
Flip Screen in the core's menu turns it by exactly 180 degrees and is **additional functionality
over original hardware**. No frame buffer is used.

Also added: Pause and picture position.

## Settings

"Game Repeating" is the name of switch 7 in the switch list; MAME calls it Allow Continue.
In Cocktail each player uses their own controller, in Upright both controllers work for both players.

## Where the core differs from MAME

* Background colour. The program writes the inverted number of the colour to 8805 and the same
  number shifted by one bit to 8806, so each address must hold one bit, like the 74LS259 latch of
  Popper. MAME up to 0.286 takes the whole byte at 8805 and ignores 8806; since 0.287 it reads
  the two bits as the core does. The game only uses the colours 0, 1 and 2, for which both give the same.
* Colours are the plain sums of the resistor network (1K, 470, 220 ohm). MAME then
  stretches the palette, which makes the half bright colours darker.

## Sprites and score panel

The program moves the first sprite to the end of its list, so the last one belongs in front. MAME up to 0.286
missed that and lost a part of the player's car on a ramp now and then; the first builds of this core did the
same. The core now does as MAME since 0.287 does. The characters 00-3F and 100-13F, which make the score panel, are in front
of the sprites. That also follows MAME since 0.287; how the board does it is not known.

## Open questions

* No drawing of the board is known. The resistor values are those of Popper. Where the sync pulses sit
  in the blanking is chosen to centre the picture. Possible waits of the processor for the
  picture memory are not modelled, as in MAME.
* Colours: MAME's notes call them probably wrong. Not investigated; the core uses the same PROMs and resistor
  values. No picture of a real board was found to judge by.
* The first two letters of the title look out of line with the rest. Not investigated, the core shows what MAME shows.
* The program keeps two equal sprite lists; the core shows the first, as MAME does.
* Reading 8800 is taken to be the watchdog. It is not built.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5.020 and GHDL 4).

* `make_rom.py <zips> <folder>` ROM image
* `make_scripts.py`, `run_caps.sh` inputs, and pictures, memory and register writes from MAME; `fuzz.lua` random ones
* `test_video.py` the picture circuit fed with MAME's memory, against MAME's picture
* `run_all.sh`, `compare_run.py`, `compare_pictures.py`, `compare_sound.py` whole runs from
  power-on against MAME
* `new_mame.py` the picture circuit against the drawing rules of MAME since 0.287. All 1,977 memories saved from
  MAME 0.264 give the same picture, 325 of them turned for player 2, also with Flip Screen

Results, 26 December 2026, MAME 0.264, 16 runs of 50 to 150 seconds from power-on (demo, one and two
players, both cabinets, every value of every switch, many coins), one sample every 30 pictures:

* picture memory and registers equal in 1,790 of 1,790 samples
* every sound command (557) and every byte to the sound chips (5,590,375) equal and in order
* 1,680 of 1,790 pictures equal (with the order of the sprites as in MAME 0.264). In the other 110 the program changes the memory while the beam is
  drawing; MAME draws the picture at once. With MAME's memory of that moment all 110 are equal
* loudness by tone range within 0.4 dB of MAME from 120 Hz to 16 kHz, within 1 dB below

Ten minutes in one run, three games with coins and play all the way (27 December 2026): no restart, no lost
interrupt or sound command on the core's own timing; in step with MAME no pause of the sound is longer than
MAME's. `pauses.py` lists the pauses of a recording. The options `watch`, `pauses` and `moves` of `tb` look for
restarts and lost interrupts and try random pauses and picture positions.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0
