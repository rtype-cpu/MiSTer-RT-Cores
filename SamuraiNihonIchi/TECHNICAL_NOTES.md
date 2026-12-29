# Samurai Nihon-Ichi / Mission 660 / VS Gong Fight: technical notes

FPGA core for the board of Samurai Nihon-Ichi (Kaneko / Taito, 1985), its successor used by
Mission 660 and The Alphax Z, and its predecessor used by VS Gong Fight. Built from the
description of the hardware in MAME's `tsamurai.cpp` and from the games' own programs. It is
a new implementation and not a port of another core.

## Games

| Game | Sets |
| --- | --- |
| Samurai Nihon-Ichi | tsamurai, tsamuraia, tsamuraih |
| Lady Master of Kung Fu / Nunchackun | ladymstr, ladymstra, nunchaku |
| Go Go Mr. Yamaguchi | yamagchi |
| Mission 660 | m660, m660j, m660b |
| The Alphax Z / The 26th Z | alphaxz, the26thz |
| VS Gong Fight / Ring Fighter | vsgongf, ringfgt, ringfgta |

All use a vertical monitor, turned clockwise. ROMs are not included.

## Picture

256 x 224, 15.6 kHz and 59.2 Hz. The number of dots and lines outside the picture is assumed
(384 x 264 in all); no measurement of a board was found.

* The last switch of Mission 660 and The Alphax Z turns the picture, as their manual says
  ("Screen: Normal / Reverse"). MAME lists that switch and does not act on it.
* Flip Screen in the menu is **additional functionality over original hardware**, for the
  games without that switch. Their boards can turn the picture, but only the program does it,
  for player 2 of a cocktail table. The menu switch inverts that same signal. The board of
  VS Gong Fight has no such signal at all.
* Also added: Pause and picture position.

## VS Gong Fight and its black boxer

With one player the player's boxer is black. MAME suspects a protection chip. It is an error
in the program or its dump: at 2DFB it loads C540, the challenger, where C500, the player, is
meant, so the challenger gets both colours. The two differ by one bit, and Ring Fighter does
it right. `VS Gong Fight (player colour fix).mra` changes that one byte while loading;
`VS Gong Fight.mra` leaves the program as it is.

## Assumptions

* The clock of the sound program of VS Gong Fight is about 180 Hz in MAME. Its source is not
  known. Here it comes every 88th line, three times per picture.
* The balance between the sound chip and the samples and the volume steps of the sound chip
  follow MAME and were not measured on a board.
* The protection chip gives the fixed answers found in MAME.
* The names "Bonus Life" and "Lives" of switches that MAME leaves open come from the programs.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `make_sets.py <zips> <folder>` test copies of the ROMs, without the Z80's R register as a
  source of random numbers, so that whole games can be compared
* `make_scripts.py` the inputs: play, two players on a cocktail table, every value of every switch
* `run_all.sh`, `compare_run.py` whole runs from power-on: pictures, memory and sound writes
  against MAME
* `compare_sound.py` loudness and likeness of the recordings
* `test_video.py` the picture circuit alone, on the memory of MAME captures

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added

`releases/` is written by `mra/make_mra.py`.
