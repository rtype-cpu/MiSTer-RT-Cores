# Tunnel Hunt: technical notes

FPGA core for Tunnel Hunt (developed by Atari in 1979, sold by Centuri in 1982). 6502 CPU, two POKEYs,
and a picture made of moving frames, two "shells" and one motion object, without any picture memory.

| Game | Set |
|---|---|
| Tunnel Hunt | tunhunt |
| Tunnel Hunt (Centuri) | tunhuntc |

ROMs are not included. The `.mra` files name the zips they need.

## Controls

An analog stick, or the directions, plus Fire, Shield, Start and Coin. There are also Coin 2, Pause and
Tilt, which have no button until you choose one. Tilt is the board's slam switch: it throws away coins that are
just being counted and takes none for about a third of a second. *Self test* in the menu is the test switch of the coin door.
The board has no service credit button.

The game learns the range of its stick while the stick is moved. *Teach stick at start* moves it to both
ends once, in the first seven seconds after power-on and after the self test, so that the middle is
the middle. Turn it off to do that by hand, as on the cabinet.

## Video

12.096 MHz crystal, 384 pixels per line, 262 lines: 15.750 kHz, 60.11 Hz. 239 lines are visible. Some
edges fall between two pixels, so the core puts out 512 half pixels per line. The core sends 15 kHz only.

The cabinet shows its monitor in a mirror, so the board's own picture is a mirror image.
The core turns it around for a monitor without a mirror:

* default: for a monitor turned clockwise,
* *Flip Screen*: for a monitor turned counterclockwise,
* *Mirror (original cabinet)*: the board's own picture, for a cabinet with the mirror.

## Additional functionality over original hardware

* Turning the picture for a monitor without a mirror, and Flip Screen. The default way counts the rows
  backwards in the board's own circuits, Flip Screen reads each line backwards. Neither stores a picture.
* Directions in place of the analog stick, with three speeds, and *Teach stick at start*.
* **One press, one coin.** The program counts a coin only if its switch opens again within 0.9 seconds, so on
  the board, and in MAME, a coin button held for 2 seconds gives nothing. The core turns each press into a pulse of
  about 60 ms. Presses that follow quickly wait for their turn (up to 7).
* Pause. The board has none. The shells (the cross, the diamond and the noise in explosions) move on by themselves
  until the program sets their place again, so in Pause the core gives them the same start in every picture.
* Picture position.

## What to know

* **"Cyan" in the self test is a pale blue.** That is what the colour PROMs hold. The game has a real cyan too:
  the enemy ship is cyan (00D0D0) at first, then blue, green, yellow and white as the levels go up. In MAME it
  is yellow-green, a colour MAME's source marks with a question mark.
* **Bonus coins:** the manual says that 5 coins give 2 extra credits. The program gives 1, and the switch is named after that.
  It also takes 2 coins for 1 play where the manual says "2 Coins, 2 Plays".
* The program changes some objects while the picture is drawn, as on the board. In those pictures the
  turned picture shows the change in other rows than the board's own picture.
* The noise in the explosions comes from a shift register that runs with the picture, so it is never the same twice.

## Open questions

* The repeated titles follow from the schematics and the program (see below). No video of a real board has been compared yet.
* The exact colours and the loudness follow from part values and have not been measured on a board. White at full
  brightness is set to 255. The base current of Q6 is left out: with it the dark shades would be brighter, by how
  much depends on the transistor. The hues stay the same.

## Simulation

`sim/test_controls.sh`, `sim/test_pokey.sh` and `sim/test_sound.sh` need Verilator 5 and no ROMs. The rest needs the real ROMs:

    python3 sim/make_rom.py <folder with tunhunt.zip> <output folder>
    sim/build.sh
    sim/obj/tb tunhunt.bin 600 out script=sim/scripts/play.txt
    sim/test_pause.sh <full path of tunhunt.bin>

It writes pictures, sound, RAM and every register write, see the top of `sim/tb.cpp`. `sim/test_pause.sh` stops a play run at ten places and checks that 60
pictures in Pause are the same. `sim/test_colours.py` compares the colours of the self test with the names in the manual.

### Comparison with MAME

`sim/mame_log.lua` saves the register writes, the RAM and the pictures of a MAME run with the same inputs, and
`sim/compare.py`, `sim/compare_ram.py` and `sim/compare_pics.py` compare them with the core.
The board divides the crystal by 8 for the CPU and the POKEYs: 1.512 MHz. MAME runs the CPU at 2.016 MHz, so there
the program gets more done in each picture. For the comparison the core runs at MAME's speed too (`sim/objm`).

For each register the values written are compared in order, without the watchdog and the interrupt answer:

| Run | Pictures | tunhunt | tunhuntc | Different |
|---|---|---|---|---|
| Play, 76 s in one go | 4,600 | 1,336,778 | 1,336,778 | 0 |
| Game over and initials | 2,300 | 568,728 | 568,728 | 0 |
| Attract mode with title | 2,900 | 681,169 | 681,169 | 0 |
| Self test | 450 | 10,721 | 10,724 | 0 |
| Every setting of every switch, 8 runs | 5,780 | 1,528,794 | 1,528,794 | 0 |
| 28 coins of 6 credits each, past the end of the credit counter | 1,000 | 242,423 | 242,423 | 0 |
| Free Play with coins | 700 | 175,305 | 175,305 | 0 |

A picture of the core is 64 processor cycles shorter than MAME's (60.11 and 60.00 Hz). Sometimes the program is ready just
before the interrupt in one and just after it in the other. That picture then has no new values in one of the two: 204 writes in
each of the long play runs and 60 in the attract mode, and both go on equally afterwards.

The sound output was compared as well: the POKEY writes of a MAME run, played on the core's POKEYs and output circuit at MAME's
1.2096 MHz (`sim/test_replay.sh`, `sim/compare_sound.py`). Over 31.5 s the loudness follows MAME's within 0.5 dB (median) and the
spectrum within 0.7 dB from 40 Hz to 10 kHz. On the board the POKEYs run at 1.512 MHz, so everything sounds a quarter higher than in MAME.

RAM is equal too, except byte 02B5. It keeps a read of the fire button, where the board drives only the top bit.
The other bits are what is left on the bus in the core and 0 in MAME. The program uses only the top bit.

At its own clock, with its own random numbers, the core ran 200 s of coins and play and 200 s of attract mode without a break:
20 coins gave 20 credits, four games, no watchdog reset.

The self test of tunhuntc reports a bad ROM, in the core and in MAME: this set has four other bytes in the line with the year, but
not a new checksum.

The pictures differ from MAME, which has not worked out all of the board's circuits. The core follows the schematics.
For the comparison the register writes of a MAME run are put into the core's picture circuit (`sim/test_show.sh`, `sim/picture_list.py`).
Of 61,184 pixels differ, apart from the colours:

| Pictures | Median | 95 % below | Worst |
|---|---|---|---|
| Attract mode, 229 in a row | 1,224 | 1,994 | 5,966 |
| Play, 229 out of 76 s | 1,405 | 3,531 | 8,702 |
| Play, new colours one picture early as in MAME | 1,387 | 2,363 | 4,937 |
| The same, with MAME's five bits and three rows for the motion object too | 1,387 | 2,270 | 3,510 |

The worst pictures are those in which the program changes the colour of the tunnel: MAME shows a new colour at once, but new places one picture
later. The next worst are ships and explosions close by, see the motion object below. The third and the fourth
row of the table are tests of these reasons, not the core. What is left are the edges, and explosions a pixel or two away.

* Colours: MAME's hues are made up. The core uses the colour PROMs and the resistors behind them.
* Shells: the cross of the gun sight and the diamond are swapped in MAME, it takes the shells from the wrong PROMs.
* The tunnel lines are one pixel further along the line, and one row shorter at their edge.
* The motion object is one or two pixels away from MAME's place. Its runs have six bits of length (sheet 7, P6 and P7), MAME uses five,
  so long runs are too short there. At slope 1 each line of it is four rows high (sheets 5 and 7), in MAME three.
* The title: the program counts a slope down from 48 to 1 and shows the object from the first row to the last all the time.
  The board's memory for the slope has 4 bits with a sign (B6, 2101A-2) and the row counter of the object starts again after 256,
  so on the way the title shows several times side by side, for negative slopes mirrored. In the game the program works out the
  last row from the slope instead (128 rows for slope 2, up to 255 for slope 1), and a ship never shows twice.
  MAME uses the whole number and shows one narrow title that grows.
* MAME connects switches 1 and 2 of bank B3 to the wrong inputs.

## Sources and licences

* The core is GPL-3.0-or-later.
* Circuits: the schematics and the text of Centuri's service manual. No schematics or ROM contents are in this repository.
* Memory map, ROM names and starting points: MAME `tunhunt.cpp` (BSD-3-Clause).
* `sys/`: MiSTer framework.
