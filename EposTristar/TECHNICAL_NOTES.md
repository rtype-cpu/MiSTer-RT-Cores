# Megadon / Eeekk! and other Epos games: technical notes

FPGA core for the Epos Tristar 8000 and Tristar 9000 arcade boards (1982 to 1984). Z80 CPU,
a 272 x 236 bitmap screen in 16 colours on a monitor turned on its side, and one AY-3-891x sound chip.

| Game | Sets | Board | Control |
|---|---|---|---|
| Megadon | megadon | 8000 | 2-way stick |
| Catapult | catapult | 8000 | 8-way stick, damaged ROM dump, does not run, no game file |
| Super Glob, The Glob | suprglob, theglob, theglob2, theglob3 | 8000 | 4-way stick |
| Eeekk! | eeekk | 8000 | 4-way stick |
| IGMO | igmo | 8000 | 8-way stick |
| The Dealer | dealer | 9000 | card buttons, stick down is Cancel, up is Stand |
| Revenger '84 | revngr84, revenger | 9000 | 4-way stick, revenger is a damaged dump |
| Beastie Feastie | beastf | 9000 | 4-way stick |

ROMs are not included. The `.mra` files name the zips they need.

## Video

| | Tristar 8000 | Tristar 9000 |
|---|---|---|
| Crystal | 11 MHz | 22.1184 MHz |
| Pixel clock | 5.5 MHz | 5.5296 MHz |
| Rates | 15.625 kHz, 60.56 Hz | 15.709 kHz, 60.89 Hz |

352 x 258 total. The counts, sync pulses and interrupt of the Tristar 8000 come from its schematic,
which is printed in the IGMO manual.

The Tristar 9000 can turn its picture by 180 degrees with the *Flip Screen* DIP switch.

## Additional functionality over original hardware

* **Flip Screen** on the Tristar 8000 games. That board has no flip of its own.
* **Shorter Picture** (6% or 12%) for monitors that show the ends of the picture outside the glass. All pixels
  stay, drawn in less time, line rate and frame rate don't change. Without effect while the scandoubler is on.
* Pause and picture position. The board stops and goes on at one point of the picture, so a pause
  leaves no trace in the game. Coins put in meanwhile are counted afterwards.

## Saved memory

The Tristar 9000 has battery backed memory for scores and settings. It is saved when the OSD
opens or with *Save memory now*. The board stands still while it is saved.

## Details taken from the Tristar 8000 schematic

* The CPU waits for its slot when it uses the screen memory, so screen drawing is slower than in MAME.
* The interrupt comes with the vertical sync, 4 lines after the picture ends.
* The watchdog resets the board after 15 screens without a sign of life.

## Open questions

* No schematic of the Tristar 9000 is known. Its video counts, interrupt and watchdog are taken from
  the Tristar 8000. Its CPU runs without wait states.
* The three sound channels are added up evenly. The board ties the three outputs together, which may
  sound a little different when several play at once.

## Simulation

Needs Verilator 5, GHDL 4, Python 3 and the ROM zips:

    python3 sim/make_rom.py <zip folder> <image folder>
    sim/build.sh
    sim/obj/tb <image folder>/megadon.bin 600 out/megadon every=50

See the top of `sim/tb.cpp` for the options. `sim/test.sh` builds three tests: `test_position` changes the
picture position at random and measures every sync pulse, `test_pause` plays a game with random pauses,
`test_shorter` compares every picture behind *Shorter Picture* with the board's own.

## Sources and licences

* The core is GPL-3.0-or-later.
* Memory maps, ports, colours, DIP switches and the Tristar 9000 scrambling: MAME `epos.cpp`
  (BSD-3-Clause, Zsolt Vasvari).
* `rtl/T80/`: Z80 processor, Copyright (c) 2001-2002 Daniel Wallner and others, BSD style licence in the files.
  `T80pa.vhd` has one changed line, see its header.
* `rtl/jt49/`: AY-3-8910 by Jose Tejada, GPL-3.0-or-later. Changed: the volume steps of the AY-3-8910
  and the restart of the envelope.
* `sys/`: MiSTer framework.
