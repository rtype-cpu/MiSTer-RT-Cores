# 3-D Bowling: technical notes

**Not working properly in MAME: no sound (MAME's own flag), and the game runs at half speed (our finding, see below).**
MAME set `bowl3d`, no clones. This core is written from Meadows' own drawing of the game board, not from MAME. What is guessed is
listed below, apart from what is known.

ROMs are not included. The MRA takes them from `bowl3d.zip` (MAME 0.276 set).

## Playing

One coin is for one or two players (switch: a coin for each). Press **Start**, or **Start 2 Players** (Start on the second pad does the same).
Steer the bowler with **left and right**, then roll the ball with **Bowl Fast** or **Bowl Slow**. While the ball rolls, **Hook Left** and
**Hook Right** bend its way. If you wait too long, the machine bowls for you.

*Player 2 Plays With: Both Pads* lets both players use the same pad; they take turns.

A press gives one coin, however long it is. The program shows its thanks for about 0.4 seconds; a second coin within that time is lost, as
on the board. The board has no coin lockout.

After a coin the demo plays on for 0.8 to 2.7 seconds until the instruction page comes. The program looks at Start only then; a press that ends earlier does nothing.

The program has a fault that you may notice: a coin put in while the instruction page waits, with at least two credits then, can start a game for two players by itself.
The way back from the coin interrupt (001B to 001F) loses a register when it falls between two instructions of the loop that waits for Start (0198 to 01A5).
By the cycles this happens to about one coin in five. MAME with the original ROMs does it too, and the core keeps it.

| Switch | |
|---|---|
| Machine Bowls After | 120, 3, 4 or 5 seconds |
| Coins | 1 for two players, or 1 for each player |
| Beer Frame | names one of the frames 1 to 9 at random, for players who bowl for a beer |
| Extended Play | a credit for a score of at least 250, 275 or 300 points |
| Applause in Demo | MAME: "Unused". Lets the applause through to the sound board also without a game |
| ROM Check at Start | MAME: "Unused". Off skips the check sum of the program ROMs |

## Picture

15.625 kHz, 59.64 Hz, 256 x 224 dots, one colour, turned clockwise. *Flip Screen*, *CRT Position* and Pause are additions; this board has none of
them. *Player 2 Picture: Turned (cocktail)* turns the picture for the second player. The program tells the board whose turn it is, and the older
Meadows board 025-0060 turned the picture with that signal; the board used here only takes it to a connector.

*Overlapping Parts: Brighter as on Board*: characters, bowler and ball reach the monitor through three equal resistors, so places where two of them are lit are brighter.

## Sound

Off by default. The drawing of the sound board (024-0064) is 025-0064, "3-D Bowling Sound", two sheets. No complete copy was found, and no recording is known. The program sets one bit for each sound,
so the moments are real: ball fast, ball slow, pins, gutter, sweeper, applause, a step, the ball coming back. *INVENTED Sounds* makes a noise at each of these moments; how
they sound comes from us, not from the machine.

The program has a mistake there: for a ball in the gutter it means to set bit 6, but uses the wrong register (at 0A7A) and sets nearly all bits at once. What the real
board made of it is unknown. The invented sounds play the gutter only.

## Known, and from where

Drawing 025-0068 ("Game Board", in the manual of Meadows' Gypsy Juggler). The ROMs of 3-D Bowling are named after their places, A5, A13, E15 and H8
to H12, and these are the places of the ROMs on that drawing. Parts of 3-D Bowling's own, incomplete drawings (025-0060 and 025-0061) show an older set of boards with the same circuits spread over several.

* Crystal 5 MHz, 320 dots a line, 262 lines; place and length of both sync pulses.
* Processor 2650 at 625 kHz. Its SENSE input goes high once a picture, for six lines.
* The coin switch sets a flip-flop, which the program clears.
* The picture memory makes the processor wait until the beam doesn't need it.
* Bowler and ball are down counters that start with the line and the picture; bit 4 of their figure number turns them the other way round in one direction, bit 5 in the other.
* 0C02 reads the dot counter, the program's source of chance.

### The "missing" ROMs

MAME lists three undumped PROMs. None of them is needed:

* `82s123.r8`: on the older boards the PROM that decodes the addresses. Board 025-0068 has ordinary decoder chips (74LS138, 74LS139) in its place. The core
  uses the address map of that drawing, which agrees with every access of the program.
* `82s115.a6` and `82s115.c6`: on drawing 025-0060 these are the character generator, whose job `b3d.e15` has here. They are no sound ROMs,
  and the "sound processor" at J8 is that board's main processor.

## Guessed

* That 3-D Bowling with these ROMs really used board 025-0068. The places of the ROMs, the address map and every access of the program fit; nobody has shown us the board.
* All sounds.
* The picture is white. A coloured foil on the monitor is possible, we found no trace of one.
* How much brighter overlapping parts are.
* The names of the last two switches: they describe what the program does with them.
* What the signal for player 2 did on this board. It lights MiSTer's user LED.
* The two small square dots of 0D02, 0D03, 0D06 and 0D07 are not built: the program always keeps them out of the picture.

## Differences from MAME 0.276

* **Speed.** MAME turns the SENSE input over once a picture, so the program sees one rising edge in two pictures. On the board it is one in each. MAME's bowler and ball
  move half as fast. See the next section for the proof.
* **Bowler.** MAME ignores bit 4 of the figure number. There the bowler walks to the left with the back first and the ball arm on the wrong side.
* **Coins.** MAME holds the interrupt as long as the coin key is down, which counts coins again and again.
* MAME has no waiting for the picture memory, about 60 Hz with another number of lines, and no brighter overlaps.

### How sure is the speed?

Very sure, although we have seen no film of a real machine. The instruction page says *COMPUTER BOWLS BALL AFTER 3 SECONDS* (or 4, 5, 120, by switch), and the
program counts that time with the same SENSE edges that move bowler and ball. Measured from the start of its counter to the ball (`sim/seconds.py`):

| Screen says | At the drawing's timing (this core) | MAME 0.276 |
|---|---|---|
| 3 seconds | 3.2 s | 6.4 s |
| 4 seconds | 4.0 s | 8.1 s |
| 5 seconds | 4.9 s | about 9.8 s (calculated) |
| 120 seconds | 109.6 s | 218 s |

The drawing says the same: the flip-flop for SENSE is set and cleared once in every picture. So there is no menu option for MAME's speed.

## Simulation

`sim/build.sh` (Verilator 5) builds the test benches. `sim/mame.sh` records MAME, `sim/suite.py` writes the input scripts of the comparison, `sim/own_scripts.py` those of the core alone.
`sim/tb.cpp` compares every write to the outputs, bowler and ball with its time, the whole memory and the picture, once with MAME 0.276 as it is and once with a MAME
changed to the drawing by `sim/mame_board.patch`. `sim/beam.cpp` checks every dot of every picture against the times of MAME's
writes, also in pictures that change while they are drawn. `sim/tb_own.cpp` runs the finished core with its own timing: sync, pause, coins, inputs, sound.

GPL-3.0-or-later. The framework in `sys` is that of MiSTer-devel.
