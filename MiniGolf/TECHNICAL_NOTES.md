# Mini Golf: technical notes

**Not working properly in MAME: no sound (MAME's own flag), and it runs at under half speed (our finding, see below).** No drawing or manual of the board
was found, so this core rests on MAME's description, on the program itself and on the timing PROM. What is guessed
is listed below, apart from what is known.

ROMs are not included. The MRA takes them from `mgolf.zip` (MAME 0.276 set).

## Playing

Put in a coin (it gives a number of shots, not a game), press **Start**. Pressing Start again before the first shot brings in
the second player; the two take turns. Turn the dial to aim: a dot moves away from the ball in the direction of the shot. Pull the
plunger and let it go. The longer it was pulled, the harder the shot; about one second is nearly the maximum.
Holding **Course Select** goes on to the next course.

| Cabinet | MiSTer |
|---|---|
| Dial | spinner; stick left and right (a short push is one step of 1/64 circle, holding it turns faster and faster); analog stick |
| Plunger | *Putt* button: hold and let go. With *Pull Plunger With: Button or Stick Down* also the stick: down and let go, on an analog stick the way gives the strength |
| Course select, start, two coin slots | buttons |
| Slam switch (tilt) | button; blocks the coins for two seconds |
| Service switch | *Service Mode* in the DIP menu |

A press gives one coin, however long it is. The program itself knows no coin lockout.

**Sand comes and goes.** Most courses have one or two places for sand. The program rolls a number (00DC, a shift register that moves on with
every interrupt) and keeps it when it draws a course: bit 0 puts sand in the first place, bit 1 in the second. So the same course can have no
sand, one patch or two, a quarter of the time each. It is the same in MAME; there other interrupts give another number at the same moment.

## Picture

15.75 kHz, 60.11 Hz, 256 x 224 dots, turned counterclockwise. Cabinets with a monitor turned clockwise need
*Flip Screen*. Flip Screen, CRT Position and Pause are additions; the board has none of them.

## Sound

*Fanfare* (default): the fanfare for a hole in one, which also gives a free shot. The program switches one output up and down in a counted loop, so its notes
(G C E G E and so on) and its tempo are those of the board. They sound rough, because each interrupt stops the loop for a few milliseconds. *Fanfare+INVENTED Sounds* adds short sounds for coin, stroke, bounce, sand and
running out of time. The program sends one byte for each of them, but the circuit is unknown: they are invented, and off by default.

## Known, and from where

* Memory map, crystal of 12.096 MHz, tiles, sprites, inputs, switches: MAME 0.276.
* 0060-006F is a latch of 8 bits, address bit 0 is the value: the program writes to 0060/0061, 0068/0069 and 006C/006D in pairs.
  Bit 0 lets the plunger interrupt through, bit 4 is the loudspeaker (pitches of a chord), bit 6 the coin counter.
* 0046 acknowledges the interrupt: the program writes it first thing in every interrupt and before it turns them on.
* 0042 drives 8 lamps: a light running through seven, and one that blinks when Start can be pressed. The latter lights MiSTer's user LED.
* Two interrupts a picture, at lines 112 and 240: PROM 33756-01 (not used by MAME) switches at exactly these lines. Atari's coin
  routine in the program counts in steps that fit 120 a second: coins of 42 ms to 0.9 s are good, the coin counter gets
  pulses of 67 ms.

## Guessed

* 262 lines a picture. The PROM ends the picture after line 259; one or two more lines pass until the counter is back.
* The place of the picture between the sync pulses.
* The way of the plunger through its two light barriers: MAME's formula, made for Atari's Video Pinball.
* The three greys: MAME's (black, half, white).
* Loudness and filter of the fanfare; all the short sounds.
* The time of the watchdog (0044): 0.53 s; the program itself never leaves more than 0.08 s between two writes. It is needed: now and then a ball slips through a corner of the course,
  runs through the hidden part of the picture memory and the program crashes. MAME freezes then; here the game restarts.
* How far the original dial has to be turned for a step.

## Differences from MAME 0.276

MAME asks for eight interrupts a picture, each one processor cycle long. The processor looks for them only between two
instructions, so more than half get lost, also the one that drives the game: **the game in MAME runs at a bit less than half speed**
and takes only about one coin in four. Here every interrupt is taken, so the game is about twice as fast as in MAME.
The plunger interrupt can be turned off by the program, as on Video Pinball; MAME leaves it on.

## Simulation

`sim/build.sh` (Verilator 5) builds the test benches, `sim/run_mame.sh` records MAME, `sim/gen_scripts.py` makes the input
scripts, `sim/suite.sh` runs them all. `sim/tb.cpp` compares every write to 0000-007F with its cycle, the whole RAM and the picture;
`obj_ext` has the interrupts of MAME 0.276, `obj_board` those of the board and is compared with a MAME changed by
`sim/mame_board.patch`. `sim/tb_full.cpp` tests coin switches, dial, plunger, sound and picture position.

On a cabinet with a 15 kHz monitor (27 December 2026): steady picture, all controls and the pause work.

GPL-3.0-or-later. The framework in `sys` is that of MiSTer-devel.
