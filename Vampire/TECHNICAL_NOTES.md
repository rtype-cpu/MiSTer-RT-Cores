# Vampire: technical notes

FPGA core for the arcade game Vampire (Entertainment Enterprises, 1983, perhaps a prototype), MAME set `vampire`.
It is a new implementation, built from the description of the hardware in MAME's `vampire.cpp` and from the game's own
two programs. ROMs are not included.

The monitor is vertical, turned clockwise. 8-way stick and one button (Hide). Two players take turns.

## Hardware

* 6809 at 2 MHz
* a blitter that draws one bit pictures from ROM with a list of up to 512 slots, and two pictures of
  256 x 256 dots with 16 colours: one is shown while the other is drawn
* 6502 at 2 MHz, AY-3-8910 at 1 MHz, 8253 timer
* 15.625 kHz and 59.64 Hz, 224 lines visible

## Added, not on the original board

* **Flip Screen** in the menu. The board turns the picture only for player 2 at a table cabinet.
* Pause, picture position

## Where the core differs from MAME, and why

* **Tempo of the music.** The sound program loads a period in counter 0 of the 8253 and a number of periods in
  counter 1, and pulses counter 0's output to load counter 1. So counter 1 counts counter 0. The program waits for
  bit 6 of A00C to go low, and its interrupt routine looks at the same bit: both are counter 1's output, inverted. MAME
  has counter 0's output there, which is low for only one clock in thousands. The program sees that by chance, so the
  notes in MAME have random lengths.
* **Player 2 at a table cabinet.** The program sets bit 7 of 07F8 for player 2 when the Cabinet switch is on Cocktail.
  MAME ignores the bit. The core turns the picture.
* **The blitter takes time.** In MAME it is done at once. Here it draws 24 million dots a second, worked out
  from the speed of the board's parts (see `rtl/blitter.sv`), not measured. The town is drawn again every 4 pictures, as
  in MAME; with half the speed it would be every 5.
* **Picture rate.** MAME uses 60 Hz as a placeholder. The core divides the 60 MHz oscillator of the video board
  by 10 for the dots, and has 384 x 262 of them.
* **Coin A switch.** MAME has the names of the last two settings swapped: the table in the program (9338) says
  1 coin 3 credits, then 4 coins 3 credits. The .mra has the right names.
* **DSW1 switch 7** is "Infinite Time (Cheat)" in MAME. It is the length of a night: the clock (2021 to 2023: 1/60 s,
  seconds, minutes) starts at minute 1 instead of 2, and the sun kills the vampire at minute 3.
* **DSW1 switch 6** is "unknown" in MAME. It selects a bonus life every 10000 points, or only at 10000.

## Not known

* No schematic or manual was found, and the two PALs of the video board are not dumped. The dot clock, the number of
  lines and the speed of the blitter are the most likely values, not measured ones.
* The sound program writes to A004 and 4000. A004 seems to switch the analog parts behind the AY-3-8910 (an MC14053
  and three CA3080). Neither MAME nor the core does anything with it, so the board may sound different.
* The load resistors and the mixing of the three sound channels are not known. The core uses the levels of an AY-3-8910
  with 1 kOhm, as MAME does, and adds the channels.
* Hiding (the button) leaves a pale blue cloud, which can turn black. That is the game's, and the same in MAME.
* After a hide the church can vanish from the town for the rest of that life, and now and then the game then stops for
  up to about 0.2 s and shows one picture with garbage. It comes from the program: its routine for the people (9F4E) runs past the
  end of their list and changes a byte (26C7) of the table of list addresses, so the church gets a wrong or empty list.
  The church vanishes and the garbage appears in MAME too. MAME's blitter takes no time, so the stop is not seen there; its
  length depends on the speed of the blitter, which is worked out, not measured.
* Small stray dots next to people who walk to the other side are in the game's data, not an error of the core.
* DSW1 switch 8 and DSW2 switches 2 to 7 do nothing. The program never reads them.
* The board has no service switch, no tilt and no coin lockout.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4). `make_scripts.py` writes the input scripts, `mame.sh` runs
MAME with `cap.lua`, `tb.sh` runs the core, `compare_run.py` compares the two and `one.sh` does all of it for one
script. `mame=1` gives the core MAME's picture rate, timer wiring, a blitter that takes no time and no turned picture.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/mc6809is.v`: 6809 by Greg Miller, changed to one clock with enables
* `rtl/T65`: 6502 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL, changed: the measured volume levels and 16 envelope steps of the AY-3-8910
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
