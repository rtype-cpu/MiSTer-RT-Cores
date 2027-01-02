# Astro Invader / Kamikaze / Space Intruder: technical notes

FPGA core for the Konami arcade board of 1979 and 1980 that Stern sold as Astro Invader, and for
Space Intruder by Shoei. Z80 CPU, a 256 x 224 one colour per character bitmap on a monitor turned
on its side, analogue sound.

| Game | Sets | Rotation |
|---|---|---|
| Kamikaze | kamikaze | CCW |
| Astro Invader | astinvad, astinvadb | CCW |
| Kosmo Killer, Beta Force | kosmokil, betafrce | CCW |
| Space King 2 | spcking2 | CCW |
| Space Intruder | spaceint, spaceintj | CW |

ROMs are not included. The `.mra` files name the zips they need.

## Video

Pixel clock 4.9152 MHz, 320 x 256 total: 15.36 kHz, 60 Hz. Counts, sync places, the waits of the
CPU and the two interrupts come from the Astro Invader service manual.
The line sync is made longer than on the board (4.9 instead of 1.6 us) for the sake of monitors.

*Flip Screen* in the OSD drives the flip line that the board has for cocktail tables.

## Additional functionality over original hardware

* *Flip Screen* also on an upright cabinet.
* *Shorter Picture*: sends the dots of a line 10/9 as fast, for tubes that cut the ends of the lines
  (the credits and the score titles). Line and screen rate don't change. Off by default.
* Pause and picture position.

## Open questions

* **Sound of Kamikaze and Astro Invader** (`rtl/sound_stern.sv`): worked out from Stern's "I/O Sound
  Board schematic diagram", page 52 of the service manual. Read with care: a 560K in the explosion
  filter is taken as 560 ohm and a 27M at the fire sound as 2.7M, because the circuits don't work with
  the values as drawn. The loudness of each sound was a trimmer on the board; all are fully open here.
  `sim/sound_stern_values.py` holds the values and makes the numbers in the source.
* Space King 2 and Space Intruder: no manual is known. Sync places are assumed. Their
  sound board is not known; they keep the circuits and values of the Space Invaders board (`rtl/sound.sv`).
* The colours of Space Intruder follow MAME, which calls them almost certainly wrong.

## Simulation

Needs Verilator 5, GHDL 4, Python 3 and the ROM zips:

    python3 sim/make_rom.py <zip folder> <image folder>
    sim/build.sh
    sim/obj/tb <image folder>/kamikaze.bin 600 out/kamikaze every=50 dsw=0x8b

`sim/sync_tb.cpp` changes the picture position at random moments and checks the sync pulses:

    cd sim && verilator --cc --exe --build --top-module video_timing -Mdir obj_sync -o sync_tb ../rtl/video_timing.sv sync_tb.cpp
    obj_sync/sync_tb 32 255 8

`sim/shorter_tb.cpp` does the same for *Shorter Picture* and compares its picture with the normal one:

    cd sim && verilator --cc --exe --build --top-module shorter_top -Mdir obj_shorter -o tb shorter_top.sv ../rtl/shorter.sv ../rtl/video_timing.sv ../rtl/dpram.sv shorter_tb.cpp
    obj_shorter/tb 32 255 8 0 0

## Sources and licences

* The core is GPL-3.0-or-later.
* Memory maps, ports, colours and switches: MAME `astinvad.cpp` (BSD-3-Clause, Lee Taylor).
* Sound of Kamikaze and Astro Invader: Stern, Astro Invader Service Manual, page 52.
* Sound of Space King 2 and Space Intruder: MAME `mw8080bw_a.cpp` and discrete sound (BSD-3-Clause, Derrick Renaud and others).
* `rtl/T80/`: Z80 processor, Copyright (c) 2001-2002 Daniel Wallner and others, BSD style licence in the files.
  `T80pa.vhd` has one changed line, see its header.
* `sys/`: MiSTer framework.
