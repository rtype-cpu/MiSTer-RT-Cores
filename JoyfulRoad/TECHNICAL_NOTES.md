# Joyful Road / Munch Mobile: technical notes

FPGA core for Joyful Road, SNK 1983, sold in the US by Centuri as Munch Mobile.
Built from the description of the hardware in MAME's `snk/munchmo.cpp` (0.289). It is a
new implementation and not a port of another core.

| Game | Set |
| --- | --- |
| Joyful Road (Japan) | joyfulr |
| Munch Mobile (US) | mnchmobl |

The monitor is vertical, turned clockwise. ROMs are not included.

## Hardware

15 MHz crystal. Main Z80 (3.75 MHz), sound Z80 and two AY-3-8910 (1.875 MHz each), a
background that scrolls, sprites of 16 x 32 dots of double width, four rows of characters
for the score, 320 x 240. The 8-way stick drives the car, the 2-way stick moves the hand.

## From the schematics

The Centuri service manual (011-4641) has the schematics of both boards. The core follows
them where MAME 0.289 differs:

* **Picture timing.** 474 dots of 7.5 MHz per line, 262 lines: 15.823 kHz, 60.39 Hz. MAME
  has 57 Hz. The horizontal sync is where the jumpers at 8K are drawn.
* **Scan direction.** With the flip signal INV off the board draws MAME's picture from its
  last dot to its first. The monitor is therefore turned clockwise for this core, while
  MAME's own picture has to be turned the other way.
* **Main processor.** One wait state in every instruction fetch. The interrupt and the NMI
  come 16 lines before the end of the picture, and switching the NMI off also ends it.
* **Sound processor.** Its NMI comes 22 lines after the main processor's.
* **Memory pages.** Two pages of sprite memory (2 KB chips), four of background and two of
  characters, chosen by bits 0 to 3 of register BF07. MAME has one page and writes to the
  others land in it or are lost. The games do use the others.
* **Sprite colours** come from latch bits 2 and 3 (CL2, CL3), not from the background's.
* **Background and sprites** are one line higher against the characters than in MAME.
* **INV** turns characters, background and sprites in the hardware, but not to the exact
  place: the program has to move things too. It does so for player 2 on a cocktail table.

Not in the core: the main processor also waits for its turn at the background memory, and at
the sprite memory while the picture is drawn. How long is not worked out. It is at most a few
clocks for each access. The DISP bit of the latch is never written by the games and does
nothing here. The board has no output for a coin lockout or a coin counter.

## Added, not on the board

Flip Screen in the menu (turns the finished picture by exactly 180 degrees, no frame
buffer), Pause and picture position. Every press of Coin or Service counts as one coin of 4
pictures, however short or long it is, also in Pause. Pause stops the game just before the main
interrupt, when the program has finished the picture.

## Known

* A sprite dot or two can be shown again two lines lower when the program changes bit 7 of BF07 in the
  middle of a line. The line buffer is wiped one dot off then. It is not known if the board does it.
* V Position ends at +2: the sync then begins in the first line after the picture. Beyond that it would begin before the
  picture has ended. A saved setting of 3 to 7 acts as 2; the other numbers mean the same as before.
* Not checked on the real board: the exact place of the picture with INV on.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `make_rom.py <zips> <folder>` ROM images
* `run_caps.sh` pictures, memory and sound writes from MAME 0.289 or later. Older versions
  have another blue level
* `test_video.py` the picture circuit on MAME's memory, against the
  model, and the model with MAME's rules against MAME's pictures
* `make_scripts.py` the inputs for the switch, coin, stick and two-player runs. joyfulr ignores
  the start button until about frame 850
* `compare_run.py` whole games from power-on: memory and writes to the latch, the picture
  registers and the sound chips against MAME, and the core's pictures against `model.py`
* `compare_time.py` when both write, in microseconds
* `mame/board_reference.patch` gives MAME the facts from the schematics that change how the
  program runs: timing, wait state, interrupts and memory pages. Whole games are compared
  with that. It does not change how MAME draws
* `compare_sound.py` loudness against MAME
* `compare_tones.py` loudness second by second, seven bands, the spectrum, and the volume and envelope
  steps of the sound chips with the test program of `ay_rom.py`
* `table_switches.py`, `table_bonus.py` what the game made of every DIP switch, in MAME and in the core
* `compare_flip_pause.py` Flip Screen as an exact half turn, a run with random pauses equal to one without
* `sync_test.cpp` full syncs at every picture position, none of them in the picture
* `test_position.py` the same on the whole board with Flip Screen off and on, and the picture unchanged
* `t80_nmi.sh` an NMI at every clock around EI and RETN

The table and flip programs take a folder with `mame/<set>/<run>/` and `sim/<set>/<run>*`.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
