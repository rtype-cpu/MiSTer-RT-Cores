# Chinese Hero / Dynamic Ski: technical notes

FPGA core for the board of Chinese Hero (Nihon Game / Taiyo, 1984) and its smaller
relative Dynamic Ski. Built from the description of the hardware in MAME's
`shangkid.cpp`, the games' own programs and the contents of the board's PROMs.
It is a new implementation and not a port of another core.

## Games

| Game | Sets | Monitor |
| --- | --- | --- |
| Chinese Hero | chinhero, chinhero2, chinhero3, chinherot | vertical, clockwise |
| Dynamic Ski | dynamski | vertical, clockwise |

Shanghai Kid / Hiryu no Ken use a later board with a horizontal monitor and are left
out. ROMs are not included.

## Controls

Chinese Hero: 4-way stick, Punch, Jump-Kick, Tumbling and a fourth button that is on
the board's connector; two can play at the same time. Dynamic Ski: stick left and
right, two buttons, players take turns.

## Picture

288 x 224. Chinese Hero 16.0 kHz and 60.6 Hz, Dynamic Ski 15.6 kHz and 59.2 Hz.

Flip Screen in the menu is **additional functionality over original hardware**: both
boards can turn their picture, but only the program does it, for player 2 of a
cocktail table. The menu switch inverts that same signal. Also added: Pause and
picture position.

MAME does not turn the picture for player 2 of Dynamic Ski's cocktail table. The core
does. The way it works follows from the program, which mirrors the sprites' position in
one direction only; with that the turned picture is exact.

## Differences from MAME

The board's PROMs are used for the sprites' zoom, for which dots of a sprite are
visible and for which background colours cover a sprite. MAME approximates these, so
a few sprites differ by some dots.

## Open questions

* The number of dots and lines outside the picture is assumed (384 x 264 in all).
* The crystal of Dynamic Ski is unknown. 12 MHz is assumed, which gives MAME's 3 MHz
  for the processor and 2 MHz for the sound chip.
* The balance between the sound chip and the speech / drum samples and the volume steps
  of the sound chip follow MAME.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `make_rom.py <zips> <folder>` ROM images
* `run_caps.sh` pictures, memory and sound writes from MAME
* `test_video.py` the video circuit against a separate model, on MAME's memory
* `norandom.py`, `run_all.sh`, `compare_run.py` whole runs from power-on: memory and
  sound writes against MAME

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py`.
