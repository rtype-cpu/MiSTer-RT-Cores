# Counter Steer: technical notes

An FPGA core of the arcade board of Counter Steer, MAME set `cntsteer`.

**MAME marks this game as not working, and so does this core.** MAME's open points
are the speed ("looks too easy and fast"), the strength of the colours and a sound in the sound test that does not
stop. MAME also names the flashing track as open, see below. The board was never measured for this core either. The game can be
played from coin to game over, but the points under "Guessed" below may differ from the real machine.

## What it does

* Both 6809 processors, the 6502 for the sound, two YM2149 and the 8 bit DAC, the turning road map,
  32 sprites with their sizes and the text layer.
* 256 x 240 dots, 15.625 kHz and 57.44 Hz, on a vertical monitor (MAME ROT270). The core has only this
  one rate, also while the game loads.
* No SDRAM module is needed.

## Controls

| Input | Default button |
|---|---|
| Steering | left / right on the pad, or the left analog stick |
| Full throttle | A, or up on the pad |
| Half throttle | B |
| Throttle in four steps | left analog stick up |
| Jump | X |
| Start | Start |
| Coin 1, Coin 2, Service coin | Select, R, Y |
| Pause | L |

The machine has a handlebar with four contacts on each side and a throttle with four. A pad has only
"left" and "right", so the core moves the bar one contact at a time, 33 ms each, and back three times as
fast. *Steering with a pad: Direct* goes to the full lock at once. The analog stick picks the contacts
directly. Start and Jump are the same input for the game.

This is a machine for one player. There is no start button for a second one.

## Menu

* **Flip Screen (added)**: turns the picture by 180 degrees for a monitor that is turned clockwise. The
  board has no such switch, so this is an addition of the core.
* **Game Speed**: see "Guessed".
* **H / V Position**: moves the picture on a CRT. The sync stays whole at every value.

## Switches

| Switch | Meaning | MAME |
|---|---|---|
| Coin A, Coin B | coins for a credit | the same |
| Service Mode | test pictures | the same |
| Next Course | off: the player chooses the next course after a finished one. On: fixed order | "Unknown" |
| Race Time | on: two seconds less for the first course | "Difficulty" |
| Rivals | on: other riders and obstacles come at shorter intervals | "Unknown" |

The last three meanings were read out of the program and tried in it.

## Guessed

1. **Speed of the processors.** This is the largest guess. MAME runs both 6809 at 2 MHz and its authors note that
   the game "looks too easy and fast" and that half of it is more reasonable. *Normal* is 1.5 MHz, as on other boards of
   Data East of that year with the same crystal and video circuit. *Fast* is MAME's 2 MHz. What the ROMs say about it:
   * The demo rides are recordings of the steering. At 1.5 and 2 MHz the first one follows the road. At 1 MHz the program can't
     keep up and the rider leaves the road, so 1 MHz can't be right and is not in the menu.
   * The race time runs by pictures, but the bike moves by steps of the program. At 1.5 MHz a step takes about two pictures.
     The first course then has to be ridden at about 80 % of the highest speed to be finished in time, at 2 MHz at about 57 %.
2. **Picture rate.** MAME has a round 60 Hz. The core uses 12 MHz / 2 with 384 x 272, the values of Data
   East's related boards.
3. **Interrupt of the sound processor**, which sets the speed of the music: every 16 lines, 976 a second, as on
   the related boards. MAME has 960.
4. **Colours.** The three PROMs give three bits each for red, green and blue. The strength of the bits is MAME's guess.
   The resistors known from another game with the same circuit give nearly the same.
5. **Balance of the sound chips and the DAC**: MAME's.
6. **Steering and throttle.** The flyer shows a handlebar with the throttle on the right, turned back for the brake, and the
   jump button on the left. The program reads contacts. Which contact closes first was taken from the
   rides that are recorded in the ROM for the demo. How far a real handlebar turns for each is not known.
7. **Jump.** The recorded rides press two inputs together for it. MAME calls the second one "Unknown". Here Start and
   Jump both close the two. For a jump the program accepts the Start input and two more that MAME lists as "Unknown".
8. **Order in which the processors start** and how they wait for one another: as in MAME.
9. **Picture inside the frame.** The place of the sync pulses is that of the related boards.

No bootleg, prototype or other revision is known to MAME, so there was nothing to compare the ROMs with.

## MAME's open points, one by one

* **Scrolling and turning.** Older notes on this game say that the road runs backwards. In this core it doesn't, and neither does it in
  MAME 0.289. The program looks up in the course ROM on which tile the rider is. In the demo, the middle of the rider
  shows just that tile in 102 of 127 moments when it changes, in all five of the eight directions the demo rides in. By chance it would be about 32.
  `sim/scroll.py` measures it.
* **USA flag at the end of the title.** Older notes speak of wrong graphics there. The flags are drawn, wiped and moved
  up without a wrong tile, in MAME 0.289 and in this core.
* **Track flashing.** MAME's notes say the track should flash when the time is running out. The program has two flashes. One changes the
  colours of the track every four steps when the rider falls. The other depends on the place, not on the clock: in courses 1, 3 and 4
  the track flashes from marker "1", the start of the last stretch, until the goal, and stops if the time runs out. Course 2 never flashes,
  because its limits are the wrong way round in the game's own ROM. In simulation, all 2,525 compared pictures match MAME.
* **Signal between the two processors: open.** Each processor interrupts the other by a write and waits for an answer in the shared
  memory. The whole game runs with that, but a halt or a wait for the shared memory on the board would not be noticed.
  It would make the game slower, so it belongs to guess 1. With MAME's timing the core and MAME stay
  equal to the clock through whole races, if the test also copies three habits of MAME: the picture interrupt and the coin count from the very clock
  in which they come (in the core one clock later), and when both processors use the same byte in the same clock, the second one reads what the first one
  is just writing. Without these the two are one step of the game apart after some thousand pictures. What the board does within that clock is not known.
* **A sound that does not stop in the sound test: open.** The core gets the same sound commands as MAME and plays them the same way.

## ROMs

Not included. The `.mra` in `releases` expects `cntsteer.zip` as MAME 0.289 describes it.

## Building

Quartus 17.0.2, project `Arcade-CounterSteer.qpf`. `sim` holds the test bench for Verilator 5 and the scripts
that record MAME and compare it with the core.

## Licence and thanks

GPL-3.0 or later for the core. Parts by others, under their own licences:
MiSTer framework (`sys`), jt49 by Jose Tejada (GPL-3.0; the measured volume steps of the YM2149 are added in it), mc6809is by Greg Miller, see `rtl/`.
MAME's driver `cntsteer.cpp` was the source for the memory map.
