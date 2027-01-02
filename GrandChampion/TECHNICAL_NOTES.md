# Grand Champion: technical notes

FPGA core for Taito's Grand Champion (1981), written from the schematics in the game's manual,
with MAME's `grchamp.cpp` as a second source. It is a new implementation and not a port of
another core.

* Seen there with this build, set 1: both line rates, read as 15.76 and 16.0 kHz, switched twice during a race, picture steady and in the middle
  after each switch; Pause at both rates, and the race went on after it. The moment of the switch itself was not watched.
* Seen with the build before it (20261229), set 1: 16.00 kHz and 60.61 Hz, picture upright with Flip Screen on a monitor turned clockwise, a race that ends at TIME 0, no race
  without a coin in 3.5 minutes, a second coin gives exactly one race, and a race with only the gas held ends with TIME left, as in MAME, where it ends at the finish.
* Seen with an older build only (20261228): steering, gear lever, pauses, 12 minutes of play, and set 3. That build had the same picture and controls.
* Not tried: a real wheel and pedal, the extra race earned by driving, and the high score entry on its own.
* Set 2 (grchampa) shows scattered letters and restarts, in MAME too. Probably a bad copy of its ROMs.
* Sound was compared with MAME in simulation only. MAME has no engine sound and no fog. Here they are calculated from the parts in the
  schematics, and there was no recording of a real machine to compare with.

Earlier builds had two faults that are gone: the second processor never ran in the chip (up to f321aa0: one bit of a register had a start value
but no assignment), and a race with a standing car never ended (up to cc4f336, see "Which collisions count").

Sets: grchamp, grchampa, grchampb. Vertical monitor, turned counter-clockwise. ROMs are not included.

## Picture and controls

256 x 224, 16.000 kHz and 60.61 Hz, as the board makes it (18.432 MHz / 3, 384 x 264).

**Line Rate (added)** in the menu, for monitors that don't lock at 16.000 kHz:

| | Original (default) | 15.75kHz |
| --- | --- | --- |
| Dots x lines | 384 x 264 | 390 x 260 |
| Line rate | 16.000 kHz | 15.754 kHz |
| Picture rate | 60.606 Hz | 60.592 Hz |
| Game speed | as the board | 0.024% slower, 0.14 s in ten minutes |

The dot clock, both processors and the sound board keep their clocks, so pitch and tempo of the sound chips stay. Only the blanking changes: 6 dots
more in each line, 4 lines fewer in each picture. The 256 x 224 dots of the picture are the same, but on the tube it should be about 1.5% narrower along
the lines and about 1.5% larger across them. H Position and V Position work as before.

In simulation: at the original rate it does the same as the build before in every
picture, write and sample of a 90 s run. At 15.754 kHz the program writes sprites, scroll and the car's place in the blanking only, as at 16 kHz. Text and tiles are
sometimes written while the picture is drawn, at both rates. With Flip Screen the lines are drawn in the other order, so a collision in such a picture can
be found or missed: 2 of 5,400 pictures at 15.754 kHz, none at 16 kHz in the same run.

* Wheel: analog stick, spinner, paddle or left and right. Pedal: button, or right stick up.
* Gear lever: a button changes it; up is high, down is low. The lever stays where it is.
* Coins: Coin and Coin B are the two slots, each press counts once. There is no start button: a coin starts
  the game by itself after about two seconds and takes one credit off. At 9 credits the board refuses coins.
* Each press of Coin, Coin B and Service goes to the game as one pulse of 3 pictures (added), so that it counts once
  however short it is. A press during a pause counts once after the pause.
* In a pause the wheel and the pedal stay where they are.
* A race ends at TIME 0 or at the finish. At the finish a rank worse than the DIP switch "Extra Race" asks for (4th to 7th) means GAME OVER,
  also with TIME left; a good rank gives a free race. MAME does the same.
* Added, not on the board: Flip Screen (exact half turn, without a frame buffer), Line Rate, Pause, picture position,
  engine volume (a trimmer on the board).

## Where the core differs from MAME

| What | Board and core | MAME | Proof |
| --- | --- | --- | --- |
| Place of sprites | lines y to y+15 | 16 lines earlier | board: page 37, gate 2D; lamps of the starting light |
| Number of sprites | 8, 5C on top | 16, other order; loose digits "31" on the grid | board: pages 33, 35, 37; see below |
| "My radar" marker | drawn | missing | board: page 36 |
| Tile layers | 4 dots further | | board: pages 43, 44, 47 |
| Player's car, headlamp | 4 and 6 dots further | | board: page 32 |
| Text memory | processor waits for the blanking of the line | no wait | board: page 34 |
| Collisions | all three layers, also the hidden one | shown layer only | board: page 39 |
| Colour levels | from the resistors | linear | board: page 45 |
| Fog | white rising along the line | missing | board: page 45; its strength is calculated |
| Engines | two voices | missing | board: pages 51, 52; volume is a choice (trimmer) |
| Mute | silent until the program allows sound | ignored | board: page 53 |
| Sound chips | one wait state | none | board: page 49 |
| Sample volume | from the resistors | other table | board: page 50; the 3.3k branch is read as a choice |
| Coin lock | OUT9 bit 1 blocks coins at 9 credits | not connected | board: page 40 |
| Coin lock, set 3 | open, as this program never opens it (added) | not connected | own choice: its board is not known |
| Coin System, Extra Race | 1 = 2 way; 5th, 6th in order | swapped | board: manual page 3, program 08D1 and 0D63 |

**Which collisions count:** all three pairs (car/object, car/track, object/track), as in MAME. The program also sends 0 to 7 pulses on OUT1 to pin 23 of the
collision chip after each clear; what they do is not known and they are not used. Up to cc4f336 the core took them as a choice of the pairs. That was wrong:
with 3 pulses object/track did not count, a standing car touched a letter in every picture, and the program never came to its test for TIME 0.

The filters after the last amplifier (page 52) lift the bass: a pole at 72 Hz and a step of 2K to 22K. One part there, 390 ohm, is missing in
the parts list, and with it the sound would be far darker. *Sound Tone: Darker* in the menu plays it that way; the default is without.

**The loose digits "31" at the top of MAME's starting grid** are not on the board. MAME draws a second set of 8 sprites that takes line
and colour from 40-5F but picture and place from 60-7F. The program keeps 60-7C and 7E at 00, so each of these is sprite picture 0, two
digits, at the very edge (x 00) beside a real sprite. On the grid seven of them can be seen, partly on top of each other: 7C (line from 585C = 22),
60/64 (2F), 74/78 (30) and 6C/70 (40). The only bytes the program uses there are 7D and 7F, line and place of the "my radar" mark: at 370D it writes
E1 or 00 to 587D and a place made from 4180 to 587F. The board reads 60-7F only while 8H' and 2H are 1 (page 35, gate 3D gives A5), H' = H in the
blanking (page 33), and sprites are loaded only while 8H is 0 (page 37, decoders 1D and 1F: /OBJDATAL, /CNTRLD). So a sprite never comes from
60-7F, and the 128 dots of the blanking hold 8 sprites of 16 dots; the other half serves the radar mark. Test: from the same memory, MAME mode is equal to MAME in every dot,
the digits go when the pictures of 60-7F are blank, and random bytes in 60-7C and 7E change no dot in board mode.

## Tests

`sim/` has the simulation (Verilator 5, GHDL). `mame=1` makes it do what MAME does where the two differ,
so that everything else can be compared exactly. The core itself doesn't have this mode.

* `make_sets.py` test copies of the ROMs, without the Z80's R register as a source of random numbers
  (main program only: the sound program also takes one pitch from R, address 09A8, so that pitch can differ)
* `make_scripts.py` the inputs, `run_cap.sh` and `cap.lua` the runs in MAME
* `compare_run.py` pictures, memory and writes of a whole run against MAME
  (a long race can part from MAME: whether a rival counts as passed depends on microseconds; MAME parts from itself when
  its main loop is made 2.6 us longer)
* `compare_flip.py` a run with Flip Screen against one without
* `tb` with `pauses=40` pauses at any moment, `sync=1` every H and V Position; built with `-DCLASH_TEST` memories give
  random data when a cell is read in the clock of its own write
* `full/` the whole core as it is built, with the framework's `hps_io` and `arcade_video`; buttons, menu, ROMs and
  reset come over `HPS_BUS` as in a MiSTer. Tests of position changes, pauses, coins, reset and of what the framework
  samples: see the heads of `full/tb_full.cpp` and `full/tb_conn.cpp`
* `tb_controls.cpp` every button, wheel and pedal; `tb_nmi.cpp` the processor's interrupts around EI and RETN
* Before every build `check_drivers.sh`: no register bit without an assignment. A simulator keeps the start value of such a bit,
  Quartus takes 0 and gives no warning, so no simulation of the source can show the fault. After every build `check_map.py` on the
  Quartus map report: nothing new in it
* `compare_ay.py` loudness of the three AY chips alone
* `test_game.sh` does a race end: three short games on the board's own timing, no driving, finish at rank 11, finish at rank 1, each with the
  events of MAME in the same order. MAME mode alone can't show such a fault, it always counted all collisions
* `test_video.sh` the picture circuit alone, on the memory of MAME's runs

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files; changed: EI and RETN right before an NMI
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table (measured levels of the chip) and a restart of the envelope period added

`releases/` is written by `mra/make_mra.py`.
