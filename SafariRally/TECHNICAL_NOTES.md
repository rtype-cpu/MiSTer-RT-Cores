# Safari Rally: technical notes

FPGA core for SNK's Safari Rally (1979), the board that came before Phoenix. 8080A CPU, two
layers of characters, one SN76477 sound chip, on a monitor turned on its side.

| Game | Set |
|---|---|
| Safari Rally (World), Taito license | safarir |
| Safari Rally (Japan) | safarirj |

ROMs are not included. The `.mra` files name the zips they need.

## What is known, and what is a guess

No drawing or manual of this board was found.

* **Memory map, colours, controls, switches**: from MAME. The core makes the same bus writes and the
  same pictures as MAME 0.276, see *Comparison with MAME*.
* **CPU clock: 2.0 MHz, inferred, not measured.** The board has an 18 MHz crystal. The clock chip made for the
  8080 (8224) divides by 9. MAME has 1.5 MHz with a question mark. *CPU Clock* in the OSD switches.
* **Picture timing: taken from Phoenix**, which has the same 11 MHz crystal and the same 256 x 208 picture:
  5.5 MHz pixels, 352 x 256 total, 15.625 kHz, 61.04 Hz (MAME: 60 Hz). The game counts pictures, so it
  runs 1.7% faster than in MAME.
* **Place of the syncs: assumed**, in the middle of the blank part. The one monitor it was tried on shows
  the score lines only with another *H Position*, see *Test on a CRT*. The default stays: one monitor says nothing about the board.
* **Sound: the chip is known, its wiring is a guess.** `rtl/sound.sv` says what speaks for each guess.
  All pitches and times are guesses. No recordings are used.
* If the board stopped the CPU while the screen reads the memory is not known. The core never does.

## Found in the program

* Switch 5 (MAME: "Unknown", bit 4 of 3C00) is never tested. It has no effect.
* Bits 3 and 7 of the controls are never tested. Both players use the same controls.
* 3400 gets one 00 at the start and nothing else, so there is no sign of a coin lockout or counter.
* A start button works only after the title screen has been up for some seconds: the program first
  adds up the letters of the maker's name on the screen.

## Bytes for the sound chip

All values the program writes to 3000, from the disassembly. Pictures are 1/61 s.

| Bytes | When |
|---|---|
| 00 | nothing sounds; every picture on the title screen |
| 16 and 05 in turn, one picture each | driving; 16 and 15 with the accelerator |
| 5F | steering, and while the car spins |
| 13, one picture | a dot is eaten |
| 12, 13 in turn, 4 pictures each | bonus life, 255 pictures |
| 15 14 13 12, one picture each, 16 pictures on, 16 off | the first big animal appears |
| 55 with 53 or 54 between, one picture each, 16 on, 16 off | the second big animal appears |
| 1F down to 00, 4 pictures each | passing very close to a big animal |
| 07 down to 00, 16 pictures each, bit 4 in turn | passing it less close |
| 14 to 11, 4 pictures each, again and again | end of a level |
| 95 for 2 pictures, C0 for 62, then DC, D4, CC, C4 in turn, 4 each | crash; the last C4 stays |

Bit 5 is never set. `rtl/sound.sv` explains what was concluded from this.

## Additional functionality over original hardware

* *Flip Screen (added)*: counts the visible picture backwards, exactly 180 degrees, no frame buffer.
* *Pause*: begins and ends at the first line of the blank part, so no picture is torn. A pause too short to
  reach one has no effect.
* *H Position*, *V Position*: the picture moves one step per picture until it is there (15 steps: 15 pictures), always
  during the blank lines. No sync pulse is lost or changes its length.

## Simulation

Needs Verilator 5, Python 3 with numpy, and the ROM zips:

    python3 sim/make_rom.py <zip folder> <image folder>
    sim/build.sh
    sim/obj/tb <image folder>/safarir.bin 600 out/game ppm=50 dsw=0x24

`sim/test_cpu.sh` counts the clock states of all 8080 instructions. `sim/mame_run.lua` and `sim/compare.py`
make the comparison with MAME.

`sim/obj/tb_real` runs the core at its real timing (2.0 MHz, 61.04 Hz). `sim/gen_events.py` makes random pauses and position
changes for it, `sim/check_pause.py` and `sim/check_sync.py` check the results:

* 100 pauses of 0.06 ms to 1 s in one game of 92 s: the same 645 241 bus writes at the same CPU clocks, the same 3621 pictures
  and the same syncs as without them.
* 1000 changes of *H Position* and *V Position* in 109 s: all 1 703 424 HSync pulses are 256 clocks of 44 MHz, all 6654 VSync
  pulses 22 528. For each step one line is up to 16 clocks (0.57%) longer or shorter, below the picture, and one picture up to
  one line and 16 clocks (0.39%). Calculated, not tried on a monitor.

Up to commit 3d70e5c a change of position could lose or stretch a sync pulse, and a pause could tear a picture.

## Comparison with MAME

`sim/obj/tb_mame` has MAME's timing (1.5 MHz, 60 Hz, no blank columns), starts the CPU at the same place
of the picture and stops it while a picture is drawn, because MAME draws a picture in one moment. Inputs change at the same pictures in both.

With MAME 0.276 and the real ROMs there was no difference, neither in a pixel nor in the order, address or
data of a bus write, in:

| Run | Pictures | Bus writes |
|---|---|---|
| World, title and a 1 player game | 5399 | 1 025 645 |
| World, title and a 2 player game with turns of both | 5399 | 1 036 959 |
| Japan, title and a 2 player game with turns of both | 5399 | 1 050 209 |
| World, end of a level and bonus life (dots and score set in the memory of both) | 1499 | 210 567 |
| World, every value of every switch, 4 runs | 4 x 799 | 492 032 together |
| World, every input alone and some together | 639 | 88 002 |
| Japan, one more set of switches | 799 | 124 255 |
| Japan, every number of lives, played until the game is over, 4 runs | 2299 to 3799 | 1 678 956 together |
| Japan, every acceleration, 4 runs | 4 x 999 | 611 384 together |
| Japan, every bonus life (score set in the memory of both), 4 runs | 4 x 999 | 669 500 together |
| Japan, switch 5 off and on, 2 runs | 2 x 999 | 338 948 together |
| World, coin held for 0.1, 0.5 and 2 seconds: one credit each | 419 | 56 095 |

The longest run is 90 seconds. *Flip Screen* gave exactly the turned picture in all of 1100 pictures, World and Japan.
In the Japan runs the game also did what the switch says: the number of cars, the score that gives the bonus car,
1, 1.5, 2 or 2.5 dots per picture with the accelerator. Switch 5 changed nothing.
Sound is not part of the comparison, apart from the bytes written to it: MAME plays recordings.

## Test on a CRT

One session on a MiSTer with an upright 15 kHz arcade monitor, World set, core built from commit 3d70e5c:

* Measured by the MiSTer: 256 x 208, 15.63 kHz, 61.04 Hz. The picture is steady and upright.
* Coin, start, left, right and accelerate work, pressed by a virtual joystick.
* Two MiSTer screenshots of games in play were the same as MAME 0.276 with the same key schedule, in every dot and
  colour: one 8 seconds into a game, one after 40 seconds of play, at the start of the next game. So were the title and
  the coin screen.
* That monitor does not show all 256 dots of the long side. With *H Position* 0 (default) most of the top score line is
  cut off and the bottom is complete. With 5 (10 dots further down) all score lines are visible, but the lowest 10 dots or so
  are hidden: one row of trees on the title screen.

Not tested there: *Flip Screen*, two players, Reset, sound, a real stick and buttons, the Japan set.

## Sources and licences

* The core is GPL-3.0-or-later.
* Memory map, colours, switches: MAME `safarir.cpp`, picture timing: `phoenix.h`, SN76477: `sn76477.cpp`
  (all BSD-3-Clause; Zsolt Vasvari, Richard Davies).
* `rtl/cpu8080.sv`: 8080A processor written from Intel's data sheet, GPL-2.0-or-later, from the Warp Warp core.
* `sys/`: MiSTer framework.
