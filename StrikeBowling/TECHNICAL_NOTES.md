# Strike Bowling: technical notes

FPGA core for Taito's Strike Bowling (1982). 8080 CPU at 2 MHz, a bitmap of two planes over a
background from ROM, colours from two PROMs, AY-3-8910, on a monitor turned on its side.

The sounds of the ball and the pins are missing, see *Sound*.

ROMs are not included. The `.mra` file names the zip it needs.

## Controls

Roll the ball sideways to aim, then roll it up the lane to throw. The button changes the hand,
which turns the way the ball curves.

A trackball or mouse moves the ball directly. With a stick or pad, left and right aim and up throws.
The game takes throws from 5 to 14 trackball counts per picture; more is not faster. *Ball Speed*
sets what a held direction gives: 6 (Slow), 10 (Normal), 12.5 (Fast) or 16 (Faster). An analog
stick gives up to 16 at Normal.

With *Cabinet* on Cocktail the second controller moves the ball and has the button in player 2's
turn, and the game turns the picture for player 2. On Upright both controllers do the same.

With *Coin Slots* on 2 the second controller's coin goes into the second slot, which has its own
price (Coin B).

## Video

4.992 MHz pixels, 320 x 262 total, 240 x 224 visible: 15.6 kHz, 59.5 Hz. The board has the crystal of
Taito's Space Invaders board and the counts are taken from that one. *Outer Edges* shows all 256 dots
of a line. The outer 8 on each side, which MAME hides, only carry on the wall on one side and are black
on the other. Whether the real board shows them is not known.

## Sound

The AY-3-8910 plays the music. The ball rolling down the lane, falling into the gutter and hitting
the pins are analogue circuits on the board, switched by port 3. Their parts are not documented and
no recording is known, so **they are missing**, as in MAME.

## Additional functionality over original hardware

* **Flip Screen** turns the whole picture by 180 degrees. The board has a flip of its own, but only
  the game sets it, for player 2 on a cocktail table.
* Pause, ball speed, picture position. A pause lasts whole pictures, so the game goes on as if there had been none;
  movement of the ball in the meantime is dropped.

## Differences from MAME

* **Cocktail:** MAME turns the bitmap 32 lines out of step with the background, so player 2 sees the
  pins and the ball beside the lane. The board can't do that: the background ROM has only the 28 rows
  that are seen, so these must turn into each other, and then both line up.
* **Coin lockout:** the game closes the coin slots at 9 credits and after a tilt (port 4 bit 2). The
  core then refuses a coin. In MAME it is lost.
* **Colours:** the colours change at once when the game changes port 5. MAME keeps the old ones for
  what was drawn before. The board has no memory that could hold them.
* **Video Test** (a memory test) starts before the game has set port 5. The core starts with 0 there, and the
  colour PROMs then make the background white. MAME starts with the background page and the colours that belong
  to F0. Started like that the core shows the same. What the port holds after a reset of the real board is not known.
* The picture is drawn dot by dot, so an object can be half drawn for one picture, as on a real screen.

## Open questions

* Which interrupt comes at the end of the picture and which in the middle. The core has RST 1 at
  the end, as MAME. The Space Invaders board has it the other way round. The way it is, half as many
  objects are shown half drawn, which speaks for it but is no proof.
* The steps of the music's volume are those of the AY-3-8910 data sheet (3 dB). MAME uses other, measured ones,
  so quiet notes are louder there.
* The place of the sync pulses in the blank lines and dots. No schematic or measurement says it, so the core's place is
  an assumption: 28 blank dots before and after the horizontal pulse (24 dots long), which puts the picture in the middle.
  *CRT Position* moves it, H in steps of 2 dots, V in steps of 1 line; at every setting all pulses are whole and outside the picture.

## Simulation

Needs Verilator 5 and Python 3:

    sim/test_controls.sh                          no ROM needed
    sim/test_position.sh                          no ROM needed, sync pulses at all 512 position settings
    sim/make_rom.py <zips> <out>; sim/build.sh <out>/sbowling.bin

`sim/obj/tb` runs the board and writes pictures, sound and a log of what the program writes, see the
top of `sim/tb.cpp`. `sim/mame_capture.lua` writes the same from MAME, with the same input script, and
`sim/compare.py` compares the two.

### Comparison with MAME

Every run gives the same writes to screen memory, shifter, ports and sound chip as MAME 0.276, in the same
order, with the same values and within 2 CPU clocks:

| Run | Length |
|---|---|
| Demo | 72 s |
| One player | 150 s |
| Two players, Upright | 133 s |
| Two players, Cocktail | 100 s |
| A 300 game (12 strikes), with each setting of *Replay* | 195 s each |
| Games of 210 and 238 points, with the settings of *Replay* that they tell apart | 188 s each |
| All 16 prices of both coin slots | 16 x 24 s |
| Coins at full credits, service coin, tilt, *Year Display*, *Pin Rows*, *Ball Control Check*, *Video Test* | 5 to 24 s each |

Between 60 and 83 % of the pictures of the demo and the games are equal as they are. Nearly all others were drawn on by the program
while they were shown, which MAME leaves out. With the picture drawn at one moment, as MAME does (`freeze=1`),
these are equal:

| Run | Equal |
|---|---|
| Demo | 4,297 of 4,299 |
| One player | 8,997 of 8,999 |
| Two players, Upright | 7,985 of 7,999 |
| Two players, Cocktail, player 2's turn against MAME's upright picture | 7,986 of 7,999 |
| 300 game, first 50 s | 2,997 of 3,000 |
| *Year Display*, *Coin Slots*, *Pin Rows*, unused switches | 5,791 of 5,796 |

The rest are pictures in which the program was writing at that moment or changed port 5.

`sim/test_options.sh` checks Flip Screen, Outer Edges, pause and the picture position,
`sim/test_controls.sh` the ball, buttons and coins, `sim/test_position.sh` the sync pulses.

`sim/build_core.sh <folder> <rtl>` builds a second bench, `sim/tb_core.cpp`, with the core's own clocks, controls and pause
at 39.936 MHz. It reads the picture just before the clock edge at which `ce_pix` is high, as the MiSTer framework does.

## Sources and licences

* The core is GPL-3.0-or-later.
* Memory map, ports and colour circuit: MAME `taito/sbowling.cpp` (GPL-2.0-or-later, Jarek
  Burczynski, Tomasz Slanina).
* `rtl/jt49`: AY-3-8910 by Jose Tejada (GPL-3.0).
* `rtl/cpu8080.sv`: 8080A processor from the Warp & Warp core by the same author, written from Intel's
  data sheet.
* `sys/`: MiSTer framework.
