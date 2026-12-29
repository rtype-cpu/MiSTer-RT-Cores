# Route 16 / Speak & Rescue: technical notes

FPGA core for the Sun Electronics board with two Z80 and two bitmaps: Route 16 (1981),
Speak & Rescue / Stratovox (1980) and their other versions, 16 sets in all. It is a new
implementation, written from the schematics in the Stratovox and Route 16 manuals, from
MAME's `route16.cpp` and from the programs. ROMs are not included.

The monitor is vertical, turned clockwise. Route 16: 4-way stick and one button (speed).
Speak & Rescue: 2-way stick and one button (fire). Two players take turns.

## Hardware

* two Z80 at 2.5 MHz with 1 KB of common RAM, each with its own bitmap of 256 x 256 dots in 4 colours
* one colour PROM for each bitmap; the two colours are ORed, so 8 colours
* AY-3-8910; Speak & Rescue also has an SN76477 for the explosion and an 8-bit DAC for the speech
* 320 dots x 260 lines at 5 MHz: 15.625 kHz and 60.1 Hz

## Added, not on the original board

* Shorter Picture (menu page CRT Position, Off by default), for tubes that hide the ends of a line, which are the top and bottom of these games.
  The dots of a line are sent in 15/16 (6%) or 7/8 (12%) of their time, one line later. The line rate stays 15.625 kHz. Off with a scandoubler.
* Pause, picture position. The board has a Flip Screen switch itself.

## Where the core differs from MAME, and why

* **Unchanged Route 16 programs.** An MB8841 on a small board answers the program at 3000
  and 3001. MAME changes the program so that it does not ask. The core answers, see below.
* **Wait states.** The board holds a processor for 2 or 3 clocks at every write to the video
  RAM (Stratovox sheets LS-CPU 1 to 3). MAME has no waits, so MAME is a little fast.
* **Interrupt.** The board pulls INT low from line 256 to 259. MAME raises it at line 248
  and holds it until it is taken.
* **Video RAM can only be written.** Its outputs go to the picture only. The programs never read it.
* **Orientation.** With Flip Screen off the board's own picture stands upright on a monitor that is turned
  clockwise. MAME draws it the other way round and says 270 degrees.
* **Speech and explosion** go through the filters of the Stratovox board. MAME has none for the speech.
* **OUT and memory writes are the same thing** for the address decoder, as on the board.
* The horizontal sync pulse is 24 dots long. On the board it is 8, too short for some monitors.
* The board mixes a small voltage from port A of the AY-3-8910 into the sound. Left out.

## Not known

* **The program of the MB8841 (`mb8841_322m.a6`, 2 KB) was never read out.** The core does not have it and does not
  imitate it. It gives answers that the program accepts: the bits it waits for go on and off, and the last byte
  is 8D. The program adds the complement of that byte, 72, to a jump address, and only 72 leads to a sensible
  place in all five sets. If someone reads the chip, this part should be replaced.
* The sheet with the colour circuit of Route 16 is missing in the known manual. That palette bit 1 switches a
  bitmap off, and that neither bitmap hides the other, comes from MAME and from the title picture.
* Speak & Rescue tests its volume knobs at start with a timer. No schematic shows it. The times are those of MAME.
* Space Echo and Speak & Help have an interrupt of 2880 Hz for the speech. The rate is MAME's guess.
* The loudness of music, explosion and speech against each other was set with knobs on the board.
* The coin input of a real Stratovox came from a Taito credit board. The core uses the direct input.
* The games for this board by Alpha Denshi and Nichibutsu (mahjong, horizontal) are not included.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4), `sim/mame.sh` runs MAME with `cap.lua` and
`sim/run.sh` the core with MAME's timing. `sim/compare_run.py` compares RAM, bitmaps, pictures and the writes to the sound chips.

Results, with the timing of MAME 0.276 and its changes of the Route 16 program:

* Speak & Rescue, three minutes, two players at a table: both bitmaps equal in all 180 saved frames, all 104,979 writes
  to the latches, the sound chip and the speech DAC equal and in order, at most 0.002 ms apart.
* Route 16, Speak & Rescue and Stratovox, one minute of play each: both bitmaps equal in all 60 saved frames.
* 30 runs of 17 seconds with all 16 sets and every value of every switch, one and two players, upright and cocktail,
  coin presses of 0.1, 0.5 and 2 seconds (one credit each) and the service switch. 20 of them have equal bitmaps in all 50 saved
  frames, 3 differ in one byte of one frame, 5 are Space Echo and 2 are Route 16, see below.
* Three Route 16 runs go their own way: two of the short ones after 13 and 14 seconds, the one of three minutes after 23. One case was traced to both processors using
  the same byte in the same clock, one to a button that changes in the same moment as it is read. MAME and the core then
  disagree about who was first.
* The same game against itself: when processor B of MAME starts 2, 3 or 7 clocks later (`BPATCH`), the three-minute Route 16 run
  parts at the same place, with the same 67 bytes, as MAME and the core do. Stratovox and Space Echo (three minutes, two players)
  part from the core after 62 and 60 seconds; MAME with processor B 39 clocks earlier (`BADDR`) parts from itself sooner than that.
  So a run that parts is no sign of a fault in the core by itself. The moments in Stratovox and Space Echo were not traced one by one.
* **Exact order.** MAME lets each processor run for 4 clocks at a time, so it is wrong about who was first when both use the same
  byte within some clocks. `sim/mame_order.py` changes the MAME 0.276 source so that both work clock by clock and a read comes one clock after
  a write of the same cycle, as on a Z80. Nothing else changes. With this MAME (`MAME=`, and `late=4` in the simulation) no run parts any more:
  * 3 minutes, two players at a table, Route 16, Speak & Rescue, Stratovox and Space Echo: both bitmaps equal in all 180 saved frames of each,
    all writes to the latches, the sound chip and the speech DAC equal and in order (Route 16 153,000, the others 84,000 to 103,000).
    Screens: 179, 178, 178 and 178 of 179; the others differ by at most 3 dots. Route 16 ran with `late=3`: once the script moves the stick in the very clock in which the game reads it.
  * 1 minute, one player, the 14 sets that had no such run before: 60 of 60 frames each, all writes equal, 823 of 826 screens.
  * 1 minute, two players at a table, all 16 sets: 60 of 60 frames each, all writes equal, 943 of 944 screens.
  * The switches in all 16 sets, 172 short runs, all equal. In every set a sign for every switch differs between its values, the same in MAME and the core (`sim/scripts/signs.py`, 94 of 94):
    lives, credits after two coins, attackers, bonus life, replenish, kidnapping, demo sounds, cabinet (the picture turns for player 2 or not), Flip Screen.
    Route 16 DIP 2 and 3 are not used. In Speak & Rescue the demo voices first speak after 154 seconds.
  * 8 bytes of RAM differ at the start of Route 16 and some bytes of the stack now and then: registers that the program never set, and a push that is under way at the moment of the comparison.
* Drawn screens: with `frozen=1` the core stops both processors for one frame and draws the picture as MAME does, in one go.
  Route 16 for one minute and Speak & Rescue for three minutes: 179 of 179 screens equal each. 22 runs with one switch changed:
  all 49 screens of each equal. The runs of the attacker switch: 74 of 74 on Speak & Rescue and Stratovox, 68 to 73 of 74 on Space Echo
  (a few dots, and one run that parts after 23 seconds).
* Bytes in RAM that show a switch was taken, the same in MAME and the core (`sim/scripts/dipbytes.py`): lives 4029; attackers 4124,
  which stays 0 in the waves before the attackers come (wave number in 4023); replenish and kidnapping 41D5 on Stratovox;
  bonus life 4028, which becomes FF at 6000 or 9000 points (score in 4021).
  The test wrote wave number and score into RAM, in MAME and in the core, to get there quickly. Space Echo ran with 00 in the empty socket, as in MAME.
* Speak & Rescue has such a moment at power-on. For the comparison processor B starts 2 clocks later (`bdelay=2`).
* Space Echo: 6 bytes of the picture differ all the time. Processor B has an empty ROM socket at 0800 and draws a bit of
  a house from there. An empty socket reads as FF in the core and as 00 in MAME.
* A few bytes of RAM differ in Route 16: the program saves registers that it never set.
* The picture on the screen differs from MAME's by some dots in motion, because MAME draws a frame in one go.
* The unchanged programs of all five Route 16 sets with the MB8841 start, take coins and play.
* Three minutes with the timing of the board, two players: Route 16 (unchanged program) and Speak & Rescue play on. Every picture has one
  interrupt, but Route 16 misses one now and then when a new game starts (5 in 10,800 pictures), because the program blocks
  interrupts for longer than the 4 lines of the pulse. MAME would hold it back. That the pulse is the same on Route 16 is taken from the Stratovox sheet.
* Position menu: 1000 changes at random moments, many of them inside a sync pulse: every line pulse and every picture pulse keeps its length,
  no sync in the picture (`sim/sync_change.cpp`). A new position is taken over once in a picture, at line 99.
* Pause: 100 pauses at random moments in Route 16, Speak & Rescue and Space Echo: RAM, bitmaps, pictures and all writes to the sound chips are the same as without a
  pause (`pauses=100`). A pause starts and ends at line 99, so it can begin up to one picture late.
* The picture read just before the edge of `ce_pix`, as the scaler reads it, has every column in its place (`pre=1`), 40 of 40 screens equal to MAME.
* Coin and service button of both players, 18 presses of 20 to 2000 ms at random moments in each of the 16 sets (`coins=1`): one credit for each of the 288 presses.
* Shorter Picture (added, `shorter=` in the simulation): 6 % and 12 % give the same RAM, bitmaps, pictures and writes to the sound chips as Off, 900 pictures of
  Route 16 and Speak & Rescue, also with 100 pauses. Every line has 256 dots, every picture 240 lines. 3000 changes of the positions and of this item at random moments: every sync pulse whole.
* Flip Screen turns the picture by exactly 180 degrees.
* The service switch at power-on shows the test picture of Route 16.
* Sound: the bands from 60 Hz to 8 kHz of the music follow MAME.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
