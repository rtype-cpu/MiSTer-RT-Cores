# Jolly Jogger / Frog & Spiders: technical notes

FPGA core for the Taito board of Jolly Jogger (1982) and Frog & Spiders (1981). Built
from the description of the hardware in MAME's `jollyjgr.cpp`, the photographed parts
list of the board and the games' own programs. It is a new implementation and not a
port of another core.

## Games

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Jolly Jogger | jollyjgr | vertical, clockwise | 4-way stick |
| Frog & Spiders | fspiderb | vertical, clockwise | left / right, two buttons |

ROMs are not included. `releases/` is written by `mra/make_mra.py`.

## Picture

256 x 224, 15.625 kHz and 59.19 Hz. The counts (384 x 264 dots at 6 MHz) follow from the
18 MHz crystal and the frame rate of 59.1864 Hz that was measured on a board.

Turning the picture:

* Jolly Jogger has its own Flip Screen switch (Dip Switches; it needs Cabinet = Upright).
* Frog & Spiders only turns the picture for player 2 of a cocktail table.
* Flip Screen in the core's menu turns both games by exactly 180 degrees and is
  **additional functionality over original hardware**. No frame buffer is used.

Also added: Pause and picture position. Both take effect in the middle of a picture, so no
sync pulse is cut and a paused game goes on exactly where it was. After the program has shut the coin slots (9 credits
or free play) a new coin is ignored, as on the board.

## Settings

Cabinet is set to Upright in both games. MAME's default for Frog & Spiders is Cocktail,
which turns the picture for player 2. In Cocktail each player uses their own controller,
in Upright both controllers work for both players.

The test mode of Jolly Jogger moves to its next page with Tilt (not mapped by default).

## Open questions

* MAME's notes say that the colours and the exact look of the bullets in Frog & Spiders
  are unknown (white for the player, yellow for the spiders). The core follows MAME.
* When the board itself turns the picture, its first three sprites are taken to be drawn one
  line late in both directions, as in MAME, so they move by two lines against the rest.
* No drawing of the board is known. Where the sync pulses sit in the blanking is chosen
  to centre the picture, and possible waits of the processor for the picture memory are
  not modelled, as in MAME.

## Tests

Results on 2026-12-26 and 27 against MAME 0.264, both on the same interrupt times (`sim/tb.cpp`,
`mame=N`), 10 to 30 seconds each, one sample every half second:

* Demo, play, two players in a cocktail cabinet, the board's Flip Screen, test mode, coins up to
  the limit, free play: the picture memory is equal in 697 of 700 samples. The others differ
  by one byte that was just being written. All commands to the sound chip are the same.
* Every value of every Dip Switch, 41 runs of 15 seconds with coins, start and play: the picture
  memory is equal in 1228 of 1230 samples, the other two differ by one byte being written. One
  run (Frog & Spiders, Coin B at 9 coins) needs the interrupt 10 CPU cycles later than the others
  (`cal=10`), otherwise the random numbers, which depend on the exact cycle, take another course.
* The picture circuit fed with the memory of MAME: 1512 of 1512 pictures equal, and exactly
  turned with Flip Screen on. 76 of them are random memory, for all combinations of the picture
  register.
* Finished pictures of the running games, 8 scenes of 118 pictures: 704 of 944 are equal to
  MAME's. In the others the program changes the memory while the beam is on its way: MAME draws
  each picture at once, the core line by line. `compare_beam.py` draws every picture again with
  MAME's rules, each dot from the memory at the moment the beam gets there: this explains every
  dot of all 960 pictures.
* 30 seconds of play in both games, every picture, also with the core's Flip Screen on: every dot of
  all pictures is explained in the same way. Of 1770 turned pictures 1681 (Jolly Jogger) and 475
  (Frog & Spiders) are exact half turns; the others change while they are drawn.
* 1000 random changes of the picture position in each game: every sync pulse keeps its length and
  none is missing or doubled. 100 random pauses in 30 seconds of each game: the same pictures, memory,
  register writes and sound as without them.
* Sound: soft and loud passages are both about 1 dB louder than MAME's (volume steps of a real
  AY-3-8910, 1 kOhm load assumed as in MAME).

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `make_rom.py <zips> <folder>` ROM images
* `run_caps.sh` pictures, memory and register writes from MAME, `fuzz.lua` random ones
* `test_video.py` the picture circuit fed with MAME's memory, against MAME's picture
* `random_moments.sh` Pause and picture position changed at random moments, every sync pulse counted
* `run_all.sh`, `compare_run.py`, `compare_pictures.py`, `compare_sound.py` whole runs from
  power-on against MAME, `compare_lines.py`, `compare_beam.py` with every picture saved; `make_scripts.py` writes the inputs of some of them

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0
