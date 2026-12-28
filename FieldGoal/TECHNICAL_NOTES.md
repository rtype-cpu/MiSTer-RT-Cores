# Field Goal: technical notes

MAME (compared with 0.276) shows this game, but without any sound. This core was made from Taito's own drawings in the
service manual, so it has all the sounds.

| MRA | Program |
|---|---|
| Field Goal | set 1, `fgoal` |
| Field Goal (Set 2) | set 2, `fgoala` |

ROMs are not included. The MRA files take them from `fgoal.zip` (and `fgoala.zip` if there is one) of the MAME 0.276 set.

## Controls

A ball breaks three rows of helmets at the top. The player at the bottom is moved with a spinner, a mouse, a paddle, an
analog stick or left/right; the one that moved last counts. The game has no fire button: the ball starts by itself.
Coin, Start 1P, Start 2P and Tilt are buttons, Pause is an addition. After power on the game shows TILT! for some seconds, that is normal.
With *Cabinet: Table* the program turns the picture and the control for player 2, who sits at the other side.
Every press of Coin gives one coin, however short or long it is. A pause begins and ends in the middle of a picture, so the
game goes on as if nothing had happened.
The coin lockout coil belongs to the separate credit board and isn't driven by the program, so the core has none.

## Picture

15.727 kHz, 60.03 Hz, 256 x 240 dots, turned clockwise (ROT90). CRT Position, Flip Screen, Pause and Processor Clock are
additions; the board can't turn its picture.

## Known from the drawings and different from MAME 0.276

* Sound: all of it.
* Processor: 1.438 MHz (3 + 4 ticks of the 10.065 MHz crystal) as the jumpers J4 to J6 are drawn, which fits the 68A00 in the
  parts list. MAME has 1.0065 MHz with a question mark. The board can be set for that too, see *Processor Clock*.
* Interrupts: two for each picture, in lines 128 and 256 (64V falls). MAME has a third one in line 0, because its timer
  goes on after line 256.
* Both together make the ball about twice as fast as in MAME: in the first demo 1.5 dots across for each picture, MAME 0.7.
  With the 1.01 MHz setting it is 1.0.
* The picture has 262 lines (MAME 263).
* The bitmap comes 8 dots after the start of the line, so its last 8 columns are never seen. The game keeps them empty.
* Access to the picture memory waits for its turn, the paddle value is a line number from 16 to 252 taken once for each picture.
* A colour without its strong bit is black. MAME gives all colours a grey floor.

## Guessed, please correct

* **Sound level and tone**: no recording of the game was found to compare with. All volume controls of the board
  are guesses: VR1 and VR2 fully up, VR3 to VR5 half, VR6 fully up, VR8 at 1 kohm (DOWN then has 328 Hz).
* The curve and the largest output of the MC3340 and the 566 outside its rated range (LAUGH), the gain of its transistor (100),
  the input resistance of the MB3712 power amplifier (20 kohm).
* Two labels of SX1 are hard to read: OUT (128V, 61 Hz) and GOAL (4V, 1966 Hz).
* The jumper J4: its line has no dot at QA inverted in the drawing. The processor clock depends on it.
* Brightness of the colours: calculated with a monitor input of 1 kohm.
* If the ball is in the first 8 columns its window is lower (deduced from the comparators). It never got there in any test.
* Set 2 reads address 8003, where no drawing shows anything. The core answers 0, like MAME.
* The switch "Unknown" does what MAME's list says: nobody knows. The game does run differently with it.

## Simulation

`sim/build.sh` (Verilator 5) builds the test benches. `sim/mame.lua` records MAME, `sim/tb_mame.cpp` runs the board with MAME's
interrupts and clock and compares memory and picture. `sim/tb_own.cpp` runs it with its own timing, `sim/tb_pos.cpp`
tests all picture positions, `sim/tb_snd.cpp` only the sound.

GPL-3.0-or-later. The framework in `sys` is that of MiSTer-devel.
