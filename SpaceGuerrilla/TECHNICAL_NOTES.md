# Space Guerrilla: technical notes

FPGA core for the boards of Space Guerrilla (Omori Electric, 1979). Built from the description of the
hardware in MAME's `spaceg.cpp`, its chip list, and the game's own program. It is a new implementation and
not a port of another core.

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Space Guerrilla | spaceg | vertical, counterclockwise | left, right, one button |

ROMs are not included. `releases/` is written by `mra/make_mra.py`.

## The board

* Z80 at 2.5 MHz (20 MHz crystal / 8), 12 KB of program, 2 KB of work RAM
* Bitmap of 256 x 256 dots, 256 x 224 of them on the screen, with one of 32 colour numbers for every 8 dots
* Writes to the bitmap go through a shifter and two 74181. The masks come from the two PROMs of the ROM set
* Palette of 64 colours out of 512 in an 82S09, loaded by the program
* One interrupt per picture
* The program turns the picture for player 2 (cocktail table). There is no switch for it

## Added, not on the board

These are marked with "(added)" in the menu.

* **Flip Screen**: turns the picture by exactly 180 degrees, on top of what the program does. No frame buffer is used
* **Player 2**: "Cocktail" is what the board does, each player has their own controller. With "Upright" the picture
  is not turned for player 2 and every controller works for both players
* **Pause**, as a button and while the menu is open. It begins and ends at the end of a picture, for whole pictures, and
  the sound is silent and stands still for as long. The game then goes on exactly as if there had been no pause
* **CRT Position**. H Position moves the picture by 2 dots a step, V Position by 1 line. H Position ends at 3: beyond that the
  sync pulse would touch the picture. A new position is used from the middle of the next picture on

### Changes since the version of 26 December 2026

* H and V Position take effect in the middle of a picture. Before, 32 of 1,000 changes at random moments lost, doubled or stretched
  one sync pulse
* H Position 4 to 7 of a saved setting now act as 3. Before, 5 to 7 put the sync pulse into the picture. The numbers in saved settings
  mean the same as before, and the default is the same
* A pause begins and ends with a picture. Before, the interrupt of a pause came late, and the random numbers of the game took another course
* With position 0 and without a pause nothing is different: every output at every clock is the same as before

## Colours

The core shows the three bits of red, green and blue as 00, 24, 49, 6D, 92, B6, DB, FF. This is the rule of MAME 0.289, and the pictures have the same
colours as MAME's. The resistors behind the palette RAM on the real board are unknown, so the real levels may differ. MAME 0.276 and older show other,
fixed colours that were guessed.

The board has outputs for two start lamps and a high score signal. The core has nothing connected to them, so
the switches 7 and 8 (score for the high score signal) do nothing that can be seen.

## What is verified and what is inferred

| | |
| --- | --- |
| Memory map, registers, palette format, inputs, switches | from MAME, whose current driver follows a drawing we have not seen |
| Interrupt of 60 Hz | verified on the board, says MAME |
| **Screen timing** | **inferred, not measured**: 320 x 262 dots at 5 MHz, 15.625 kHz and 59.64 Hz, the round numbers that fit the 20 MHz crystal. Where the sync pulses sit is a choice, too |
| Shifter masks | the contents of the PROMs are exactly the masks that MAME calculates. The address line A4 of the PROMs is taken to be low |
| Functions of the 74181 | the inverted output of the logic functions gives all three functions that MAME knows (0, 1 and D). The core has all 16. The program only ever selected 0, 1 and D in the runs below, so the other 13 do not matter |
| Waits of the processor for the picture memory | unknown, not modelled, as in MAME |
| Reading an address where nothing answers | gives 00, as in MAME. The program does this at 6FD2 and 6FEA, and at 9407 to set and clear the bit of the dive bomb. What the real bus gives there is unknown |

What the program does with its outputs, read from the program itself:

* 9402 bit 7 is not a coin lockout. It is the program's own note that two people play; it reaches the port
  with the first turn of player 2. No other output reacts to coins either: the program counts
  credits from 99 on to 00.
* 9402 bit 2 is high for 15 pictures when the score of the switches 7 and 8 is reached.
* 9405 bit 0 is high for 50 pictures when a player gets the extra life. MAME does not know this sound.
* 9407 bit 0 stays high as long as the swarm is there and goes low when the boss comes, and 9407 bit 1 stays high as
  long as the rocket flies. MAME plays one short sample for each.

## Sound

**No drawing of the sound boards and no recording of the game is known**, only the list of the parts: an SN76477,
a noise shift register, 555 timers, a counter. MAME uses samples of Space Invaders. The core makes its own sounds
in the manner of those parts and contains no samples. When each sound starts and stops follows the program. How it
sounds, and how loud it is, is made up. Recordings or a drawing of the boards OEC-5 and IOC2-A are very welcome.

At power-on the program sets the resting levels of the sound bits, which look like the start of three sounds. The core
starts sounds only while 9406 bit 4 is high, which the program sets for the length of a game. That this bit
switches the sound on is an assumption.

## Tests

`sim/` has the simulation of the whole board from power-on (Verilator 5 and GHDL 4).

* `build.sh`, `make_rom.py <zips> <folder>` simulation and ROM image
* `make_scripts.py <folder>` the inputs of all runs; `cap.lua` runs them in MAME and saves every write, memory and pictures
* `compare.py` one run of the core against MAME
* `test_controls.cpp`, `test_sound.cpp` controls, and each sound by itself
* `test_position_pause.cpp` picture position, pauses, coins, and two versions of the core against each other. Built like `tb.cpp`

MAME 0.276 has a fixed palette for this game and does not turn the picture. The driver of March 2026 has both.
`compare.py` therefore plays MAME's log of writes through the rules of the newer driver, and checks this model
against MAME 0.276 itself (bitmap, colour numbers, and the pictures with the old palette). The turned
picture of player 2 can only be compared with the model.

Results of the version in this repository (`results_20261227b`, handed over next to it):

* Against MAME 0.289 itself (its own pictures, not a model): 425 seconds of demo, play, two players and Flip Screen. 385,233 of 385,233 register
  writes, and bitmap, colour numbers and work RAM in 2,550 of 2,550 samples are equal. 1,740 of 2,550 pictures are equal as they are, and 2,548 with the core's
  own time for each write: MAME draws a picture at one moment, the core dot by dot as the board does. Dot for dot the same result as the version before
* Against the version before, on the core's own timing: 6,900 pictures (demo, play, two players, Flip Screen). All outputs at every clock,
  all writes and the memory are equal
* All 256 values of H and V Position, with Flip Screen off and on: every sync pulse whole, 320 dots in every line, 262 lines in every picture, no sync in
  the picture, at least 2 dots between the picture and the sync
* 1,000 changes of the position at random moments: no pulse lost, doubled or cut. When H Position changes, one line is up to 22 dots longer or shorter
* 100 pauses of 0.001 to 3 seconds at random moments: every one goes on exactly like the run without a pause (compared for 100 pictures), and the
  sync goes on. 20 pauses with sound: silent while it stands still, then the same sound as without the pause
* 172 presses of the coin button of 0.02 to 2 seconds: one credit each, as in MAME
* With all 40 million clocks per second: 12 pauses and 420 pictures, the same results

Results of the version of 26 December 2026 (`results_20261226`), all from power-on:

* 21 runs, 1035 seconds of the game, the longest 190 seconds: demo, play, a long game to the dive bombs, a game of two players with
  turned pictures, coins, every input, and 13 settings of the switches that have every value of every switch
* **10,900,987 of 10,900,987** writes to registers, palette, colours and bitmap (with the reads that load the palette) are the
  same and in the same order as in MAME, at most 0.0012 ms apart
* Every 10th picture was compared, with the memory: bitmap and colour numbers are equal in 6,210 of 6,210 samples, the work RAM too
  except for undocumented Z80 flags left on the stack in 107 of them
* 6,170 of 6,210 pictures are equal dot for dot. The other 40 differ in 1 to 15 dots, 102 in all, in bytes that the program writes at the moment the board
  reads them. With the core's own time for each write all 6,210 are equal
* 526 of the pictures are turned for player 2 or by the menu
* With all 40 million clocks per second: 7 seconds, 32,267 of 32,267 writes and 42 of 42 pictures. The own timing gives 59.637 pictures per second and 15.625 kHz

In 9 of the runs the test puts a score or lives into the work RAM, the same in MAME and in the core, to reach late stages.
The test bench puts the interrupt and the changes of the inputs at the moments of MAME, 60 per second. This was needed for an exact comparison: the program counts in
its idle loop for its random numbers and reads the controls there.

Not tested: the original board, and this version on a real MiSTer and monitor.

## Sources and licences

The core is GPL-3.0-or-later (see LICENSE).

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/sn76477.sv`, `rtl/dpram.sv` and the frame of the project: from the Dai 3 Wakusei core of the same author, GPL-3.0-or-later
* Facts about the board: MAME, `omori/spaceg.cpp` (GPL-2.0+) and `sound/sn76477.cpp` (BSD-3-Clause)
