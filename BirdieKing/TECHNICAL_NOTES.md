# Birdie King / Birdie King 2 / Birdie King 3: technical notes

FPGA core for Taito's trackball golf games of 1982 to 1984: two Z80s at 3 MHz, 8 x 8 tiles, two balls,
the crow, two AY-3-8910 and a DAC on a monitor turned on its side. Birdie King 3 adds a 68705
microcontroller and an extra ROM.

| Game | Set | Monitor |
|---|---|---|
| Birdie King | bking | turned counter-clockwise |
| Birdie King 2 | bking2 | turned clockwise |
| Birdie King 3 | bking3 | turned clockwise |

ROMs are not included. The `.mra` files name the zips they need.

## Controls

Mouse or USB trackball, analog stick and directions all move the trackball, and can be mixed.
*Trackball Speed* sets the speed of all of them. A direction starts slowly, for aiming, and gets fast
when it is held, for the shot. With *Cabinet* on Upright there is one trackball, and the controls of
both players move it. On Cocktail each player has their own; a mouse works for both.

Coin 2 needs *Coin System* on 2 Way, as on the board. The default is 1 Way. Each press of Coin, Coin 2 or
Service gives the board one pulse of 2 pictures, however short or long it is. Quick presses are counted
and follow each other, also those during a pause. The lock at 9 credits is the board's own.

A pause (button or open menu) begins and ends at one place in the vertical blanking and lasts whole
pictures: the game goes on as if it had not been there. The picture stays, sync goes on. Start buttons and the
trackball do nothing during a pause.

Only the start buttons and Coin have a default button. Service, Tilt, Pause and Coin 2, and keys of a keyboard,
are assigned in MiSTer's own button menu.

## Video

6 MHz pixels, 384 x 264 total, 256 x 224 visible: 15.625 kHz, 59.19 Hz. H and V Position move by one
step per picture, so that the sync stays steady.
*Flip Screen* is the board's own DIP switch: the game turns its picture and the crow. Turned, the crow is
1 pixel away from an exact turn, because the program allows 8 pixels where the board needs 9. The board
can't turn the balls, so those of their pictures that aren't symmetric look 1 pixel different. On
Cocktail, Birdie King draws player 1 the other way round than on Upright; so does the original program.

## Additional functionality over original hardware

* *Sound: Unfiltered* leaves out the filters of the sound board.
* Pause, trackball speed, picture position.

## Differences from MAME

The core follows the schematics of Birdie King II where MAME 0.276 is different.

* **Place of the crow.** Not turned it is 5 pixels further right and 15 lines higher than in MAME, turned
  4 pixels further right. The program writes values that fit this: with MAME's places the crow jumps by
  15 lines when the screen is flipped, with the board's it doesn't.
* **Overlaps.** Tile, balls and crow go to the colour PROM together, so it decides the colour where they
  overlap. MAME draws them one over the other. They differ where a ball touches the crow or the other
  ball, and in Birdie King 3 for a ball on two of the tile colours.
* **Collisions** are found only in the visible picture. MAME also finds them in the 16 lines above and
  below it. The programs were never seen to act on those.
* A ball whose X register is 0 is not drawn. MAME draws it at the left edge.
* 59.19 Hz instead of 60 Hz. The CPU waits for the tile RAM, and the sound CPU for the sound chips.
* **DIP switches of the first game.** MAME lists those of Birdie King 2 for it. Its program uses them in
  another way (crow, holes awarded; no Free Play), so its .mra has other names for them. The values are
  the same.
* **DIP switches of Birdie King 2 and 3.** MAME's list says a double eagle gives 4 holes on the 0-1-2-4 setting.
  The programs give 3, so *Holes: Par to -3* (par, birdie, eagle, double eagle) has 0-1-2-3 there. Birdie King 3
  uses two switches that MAME calls unused. *3 Under Par Text* is the message for that score. *Bonus Hole Prize* is
  the number of holes for a ball near the pin on the bonus hole: 4-3-2-1 for a distance of 0, 1-2, 3-4 and 5-6, or
  3-2-1 for 0-3, 4-6 and 7-10. Both were read in the program and not yet seen on the screen.
* **Coins.** The board blocks both coin slots until the program has started and while there are 9
  credits, and the second one always when *Coin System* is on 1 Way. The core does the same. MAME also
  has the first part, but its second slot works on 1 Way too. The board's comparators that watch the coin
  meters are not in the core.
* Changes of the picture while it is being drawn show at once. MAME draws at the end of the frame.
* The second byte of each tile has only 4 bits. The programs don't use the others.
* The filters and mixing resistors of the sound board are included.
* Noise with period 0 sounds like noise with period 1, as in MAME. Birdie King often leaves the noise
  period at 0, so much of its noise is of this kind. Each sound chip is averaged over 1024 clocks before the filters: tones with the
  periods 0 to 2 lie above hearing (94 and 47 kHz), and without that they come back as a whistle at 48 kHz.
* The microcontroller's timer has its control register set by the mask option in the ROM, so it doesn't
  interrupt.

## Open questions

* Level of the sound chips against the DAC: calculated from part values, with 1 V for a full channel and
  4.5 V for the DAC.
* The amplifier input on the main board is drawn with 22 kOhm and 1 uF, which would leave only the lowest
  tones. This is not in the core.
* Birdie King and Birdie King 3 are assumed to have the same circuit as Birdie King II.

## Simulation

Needs Verilator 5, GHDL and Python 3 with numpy: `sim/build.sh`. Two tests need no ROMs: `sim/test_controls.sh` for the
trackball, and `sim/test_top.sh`, which sends what MiSTer's main program sends (buttons, sticks, mouse, menu,
game files) and looks at the pins of the board: every input, switch and button list of the three `.mra` files.

`sim/test_robust.sh` builds the whole top level with the real ROMs in the board: changes of H and V Position at any moment
(every sync pulse is measured), runs with pauses against the same run without, and coins of 0.02 to 2 s.

`sim/test_sound.sh` runs the sound board alone, without ROMs: level and strongest frequency of noise and tones with the shortest
periods. For a comparison with MAME's sound, build with `sim/build.sh snd` and record with `audio=1 raw=1`; `solo=0` to `5` (in MAME
`SOLO`) leaves only one channel of the two chips.

`sim/mame_capture.lua` records MAME: every picture, tile RAM, registers, port writes and sound chip
writes. `sim/obj_mame/tb` records the same from the core, with the same input script (`make_script.py`).

* `compare_log.py`: order, values and time of all writes, and the collision reads
* `compare.py`: draws every picture again from the recorded RAM and registers and compares all pixels.
  It draws MAME's captures by MAME's rules and the core's by the board's
* `compare_flip.py`: turned picture against normal picture
* `compare_sound.py`: pitch and volume

Results of the last comparison with MAME 0.276, for each of the three games:

* 26 to 29 runs of 7 to 103 s: attract mode, games of one and two players, Upright, Cocktail, Flip Screen, the
  other switches, both coin slots, service and tilt, self test, watchdog and reset. Every picture that doesn't change while it is drawn is
  the board renderer's, pixel by pixel.
* All port and sound chip writes have MAME's order and values. The programs take random numbers from the
  Z80 refresh register, so attract mode goes another way after about 10 s, as it does in MAME itself when
  that register is moved on by one. Long games with up to three holes finished agree to the end once MAME gets
  the same random numbers.
* Without the filters, MAME's tone is there in all 224 pieces of sound (0.1 s each). For half of them the volume is
  within 0.8, 1.3 and 0.9 dB (Birdie King, 2 and 3).

Birdie King has run on a MiSTer with two CRT monitors, one upright and one lying down: 15.63 kHz, 59.19 Hz, steady. On the
second one this build was tried both ways up (*Flip Screen* on and off), with a coin, five strokes made with directions, and a pause by
opening the menu. Birdie King 2 and 3 ran on a MiSTer over HDMI, with a coin, Start
and several strokes, but not on a CRT. Not tested on a MiSTer: how it sounds, and a trackball or mouse.

## Sources and licences

* The core is GPL-3.0-or-later.
* Schematics: Birdie King II manual, Taito 1983. Registers, colours, DIP switches and the Birdie King 3 sub
  board: MAME `bking.cpp` and `bking_v.cpp` (BSD-3-Clause, Mike Balfour, Zsolt Vasvari),
  `taito68705.cpp` (BSD-3-Clause, David Haywood, Vas Crabb).
* `rtl/t80/`: T80 by Daniel Wallner and others (BSD-style licence in the files), as in
  [Arcade-TaitoSystemSJ_MiSTer](https://github.com/MiSTer-devel/Arcade-TaitoSystemSJ_MiSTer) 98a4220.
* `rtl/jt49/`: [jt49](https://github.com/jotego/jt49) by Jose Tejada, GPL-3.0, 947e2e1.
* `rtl/mc68705p3.v`: from Arcade-TaitoSystemSJ_MiSTer 98a4220, GPL-3.0; the original names no author. The timer was changed (see the file).
* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig) and others, unchanged. Authors and licences are in the files.
