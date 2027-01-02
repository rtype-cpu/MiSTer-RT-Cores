# Equites: technical notes

FPGA core for Alpha Denshi's 68000 board of 1984 and 1985. 68000 at 3 MHz, a custom
protection chip (HD44801 microcontroller), one text layer, one scrolling background,
55 sprites, and the 59MC07 sound board (8085, MSM5232, AY-3-8910, two speech D/A outputs).

| Game | Sets | Monitor |
|---|---|---|
| Equites | equites, equitess | vertical |
| Bull Fighter | bullfgtr, bullfgtrs | vertical |
| Gekisou | gekisou | vertical |
| The Koukou Yakyuu | kouyakyu | horizontal |

ROMs are not included. The `.mra` files name the zips they need. All ROMs fit in the FPGA's
own memory, so no SDRAM is needed.

## Controls

8-way stick and up to three buttons. *Test Mode at Reset* closes both coin switches while the
game starts, which is how these boards enter their test. Switch it on, choose *Reset*, and
switch it off again afterwards.

Gekisou has no DIP switches. It keeps its settings and records in battery RAM, which the core
saves when the OSD opens or with *Save Records Now*.

## Video

6 MHz pixels, 384 x 264 total, 256 x 208 visible: 15.6 kHz, 59.2 Hz. The board has a flip
latch for the second player of a cocktail cabinet: set *Cabinet* to Cocktail and the game
turns the picture itself.

## Additional functionality over original hardware

* **Flip Screen** turns the whole picture by 180 degrees. On the board only the game sets the
  flip latch, and there is no switch for it.
* Pause, picture position.

## Open questions

* **Picture timing.** The crystal is 12 MHz. The totals of 384 x 264 are those
  drawn for the maker's Champion Baseball board (834-5210-01, sheet 1), not proven for this one.
* **First interrupt.** The game copies its scroll values there. It is placed two lines before
  the picture starts, just after the sprite list has been copied.
* **Analog sound** (`rtl/analog.sv`): bongos (504, 222 and 108 Hz), cymbal, hi-hat, the envelope of the
  bass notes, the filters behind the speech outputs and the mixing levels are worked out from the
  drawing "Sound Board No. 59 MC 07" (redrawn from the board, revision 1.1, 2008).
  `sim/analog_values.py` holds the part values. Left out: the kick through C106, whose sound depends on
  a diode's leakage, and the depth of the vibrato, which a PROM and a trimmer decide.
* **Music pitch.** The MSM5232 clock comes from an oscillator with a trimmer (FRQ). The standard
  value of each game is the emulator's. *Music Pitch (FRQ)* moves it a little.
* The start-up test waits for the first word of sprite RAM to change by itself. The core
  reads it as zero, as the emulator does.
* The program of the protection chip for Gekisou and The Koukou Yakyuu, and one program ROM
  of The Koukou Yakyuu, are marked as needing a new dump.

## Simulation

Needs Verilator 5, Python 3 and your own ROMs. `sim/make_rom.py` makes the images,
`sim/run_caps.sh` records references, `sim/test_video.py` compares pictures, and
`sim/build.sh` builds the whole board.

## Sources and licences

* The core is GPL-3.0-or-later.
* Memory maps, drawing rules, DIP switches and mixing levels: MAME `equites.cpp` and `ad_sound.cpp`
  (BSD-3-Clause, Acho A. Tang, Nicola Salmoria). MSM5232: `msm5232.cpp` (GPL-2.0+, Jarek Burczynski,
  Hiromitsu Shioya). ALPHA-8303: `alpha8201.cpp` and `hmcs40.cpp` (BSD-3-Clause, hap and others).
* `rtl/fx68k/`: 68000 by Jorge Cwik, GPL-3.0.
* `rtl/jt49/`: AY-3-8910 by Jose Tejada, GPL-3.0.
* `sys/`: MiSTer framework.
