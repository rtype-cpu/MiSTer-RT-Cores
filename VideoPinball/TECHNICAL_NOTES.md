# Video Pinball / Solar War: technical notes

FPGA core for Atari's Video Pinball board (030845) of 1979. 6502 CPU, one white picture of
stamps and a ball on a monitor turned on its side, analogue sound.

| Game | Sets | Rotation |
|---|---|---|
| Video Pinball | videopin, videopina | CCW |
| Solar War | solarwar | CCW |

ROMs are not included. The `.mra` files name the zips they need.

## Controls

| Control | Does |
|---|---|
| A, B or left, right | Left and right flipper |
| X, down, or an analog stick pulled down and let go | Ball shooter: the longer or further, the harder |
| Y or up | Nudge |
| Start, Select, L | Start, coin, pause |
| R | Second coin slot |
| No button until you set one | Tilt |
| *Self test* in the OSD | Self test switch |

## Video

Pixel clock 6.048 MHz, 384 x 263 total: 15.750 kHz, 59.886 Hz. 304 x 240 visible.
Counts, blanking and sync come from the schematics and the sync PROM in the operation and
service manual. MAME shows 256 lines and draws the ball one pixel further left; the core
follows the schematics in both.

## Additional functionality over original hardware

The board has none of these:

* *Flip Screen*: turns the picture by exactly 180 degrees.
* *Table outline*: the walls and bumpers were printed on a panel in the cabinet, the monitor
  shows only the ball, the flippers and the scores. The outline is worked out from the
  places where the program lets the ball go. It is not the original artwork.
* *Playfield lamps*: the lamps behind that panel, in Video Pinball. Where the lamps of
  Solar War were is not known, so they are not shown.
* Pause and picture position.

## Coin lockout

Video Pinball switches the lockout coil off when it has enough credits, and coins are then
turned away. Solar War never switches it on, yet it has coin settings, so the core takes its
coins. MAME turns them away unless it is started with `-nocoin_lockout`.

## Open questions

* The loudness of the bell and bong against the notes follows the resistors in the schematics.
  MAME has them louder. A recording of a real cabinet would settle it.
* The shooter of the cabinet is a plunger with two light gates. A button held for 0.8 seconds
  counts as a full pull.

## Simulation

Needs Verilator 5, Python 3 and the ROM zips:

    python3 sim/make_rom.py "releases/Video Pinball.mra" <zip folder> videopin.bin
    sim/build.sh
    cd sim && obj/tb videopin.bin 600 out dsw=0x89

## Sources and licences

* The core is GPL-3.0-or-later. The board, sound and 6502 are written for it.
* Schematics: Atari, *Video Pinball Operation, Maintenance and Service Manual*.
* ROM names, switch meanings and the sync PROM check: MAME `videopin.cpp` (BSD-3-Clause,
  Sebastien Monassa and others).
* `sys/` and `rtl/pll*`: MiSTer framework and Intel PLL files.
