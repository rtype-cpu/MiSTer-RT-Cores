# Wiping / Rug Rats / Fire Battle: technical notes

FPGA core for the Nichibutsu Wiping arcade board (1982) and the two boards by Graphic Research
that followed it. Two Z80, 288 x 224 pixels on a monitor turned on its side, 64 sprites and eight
voices of sampled sound.

| Game | Set | Year | Maker | Control |
|---|---|---|---|---|
| Wiping | wiping | 1982 | Nichibutsu | 4-way stick, 1 button |
| Rug Rats | rugrats | 1983 | Nichibutsu | 4-way stick, 1 button |
| Alone Shettle Crew | shettle | 1984 | New Digimatic | 4-way stick, 1 button |
| Fire Battle | firebatl | 1984 | Wood Place, Taito | 8-way stick, 2 buttons |

Wiping and Rug Rats have a second coin slot (button Coin 2), the other two boards have one.

ROMs are not included. The `.mra` files name the zips they need.

## Video

One 18.432 MHz crystal, pixel clock 6.144 MHz, 384 x 264 total: 16.0 kHz, 60.6 Hz. The totals are
from the schematics of Rug Rats and have not been measured on a board.

The boards turn their picture only for the second player of a cocktail cabinet.

## Additional functionality over original hardware

* **Flip Screen** turns the picture by 180 degrees.
* Pause and picture position.
* **Shorter Picture** (CRT Position menu, off by default): the 288 dots take 46.9 us of each line and some tubes cut off
  the top text line. Switched on, the same dots go out in 41.0 us.

## Details

* The sound PROMs hold a table of sample x volume. The core uses the PROMs themselves.
* On Alone Shettle Crew and Fire Battle a pending interrupt is cleared when the program switches it off, as well as when it is taken.

## Checked against the schematics

Rug Rats, Nichibutsu WP-1 and WP-2 (1983), two sheets. Wiping runs on the same board. What they
show, and where MAME differs:

* **Main interrupt.** It comes at the end of the vertical blanking. MAME raises it at the start.
* **Sound interrupt.** Two counters give one every 137 lines, 116.8 Hz. MAME guesses 120 Hz, so the
  music is 2.7 % slower here.
* **Interrupts stay** until the program switches them off in the latch. The processor does not take
  them back itself.
* **Watchdog.** 8 frames. Before, the core waited three seconds.
* **Sound filter.** 15k, the 5k volume control and 10 nF, 4.2 kHz. MAME has none.
* **Sync pulses.** H sync is 32 pixels long and starts 24 after the picture. V sync is 8 lines long
  and starts 16 after the picture.

The clock dividers, 384 x 264 total, the 288 x 224 picture and the colour resistors were already as
in the schematics.

## Open questions

* None of this has been compared with a real board or a recording of one.
* No schematic is known for Alone Shettle Crew and Fire Battle. Their interrupts are from MAME.
* Alone Shettle Crew and Fire Battle have a chip marked Z4 whose contents are not known. Both games
  read from it. Fire Battle needs one value to go on after a lost life, the `.mra` file supplies it.
  Whether anything else is missing is not known.
* Fire Battle writes a value to B003h that rises and falls with the lightning. What it does is not
  known, it has no effect here. MAME notes that the player's ship should be darker.
* Fire Battle never writes most of its background memory. Here it starts with F0h, which gives the plain
  grey seen in a recording of a real board.
* An interrupt that comes while the program has interrupts switched off is dropped here and kept in MAME.
  It matters for one picture now and then.

## Simulation

Needs Verilator 5, GHDL 4, Python 3 and the ROM zips:

    python3 sim/make_rom.py <zip folder> <image folder>
    sim/build.sh
    sim/obj/tb <image folder>/wiping.bin 0 600 out/wiping every=50 p6=0x27 p7=0x49

`sim/test_video.py` checks the picture against a separate model and needs no ROMs.
See the top of `sim/tb.cpp` for the options.

## Sources and licences

* The core is GPL-3.0-or-later.
* Memory maps, ports, graphics layouts, DIP switches and sound registers: MAME `wiping.cpp`, `wiping_a.cpp`
  (BSD-3-Clause, Allard van der Bas), `clshroad.cpp` (BSD-3-Clause, Luca Elia) and `shettle.cpp` (BSD-3-Clause).
* `rtl/T80/`: Z80 processor, Copyright (c) 2001-2002 Daniel Wallner and others, BSD style licence in the files.
  `T80pa.vhd` has one changed line, see its header.
* `sys/`: MiSTer framework.
