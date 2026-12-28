# Taxi Driver: technical notes

FPGA core for the arcade game Taxi Driver (Graphic Techno, 1984). Built from the
description of the hardware in MAME's `taxidriv.cpp` and from the game's own program.
It is a new implementation and not a port of another core.

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Taxi Driver | taxidriv | vertical, clockwise | 4-way stick, 2 buttons |

ROMs are not included. Two players take turns. With the Cabinet switch on Upright every
connected control works for both, on Table player 2 has the second one.

## Hardware

* three Z80 at 4 MHz: game, controls and credits, sound; two AY-3-8910 at 1.25 MHz
* 256 x 208, 15.625 kHz, 59.19 Hz, 16 colours from one PROM
* four layers that scroll, three objects of 64 x 64 dots, radar and text

## What MAME leaves out

The board has a layer for traffic (the police) that MAME 0.276 doesn't draw, and its
objects and radar have 4 bits per dot where MAME uses 2. This core draws them. How that
follows from the program is in [docs/picture.md](docs/picture.md). It was **not** checked
against a real board.

## Added, not on the board

These are marked "(added)" in the menu.

* **Flip Screen** turns the picture. The program turns it only for player 2 at a table.
* **Pause**, by a button or while the menu is open.
* **H Position, V Position** move the picture on a CRT.
* **Shorter Picture**, see below. Off unless you turn it on.
* **Freeze Protection**, see below. On unless you turn it off.

## Shorter Picture

Some tubes hide the ends of the 256 dots of a line. On the turned monitor that is the top or the
bottom of the player's picture. **Shorter Picture** (menu page CRT Position) sends the same 256 dots
in less time:

| | Clocks for a dot | Clocks for the 256 dots |
| --- | --- | --- |
| Off | 8 | 2048 |
| 6% | 7 and 8 in turn | 1920 |
| 12% | 7 | 1792 |

* Line rate, picture rate and sync pulses stay the same. Off changes nothing at all.
* The picture is sent one line later, and so is the vertical sync, so its height on the screen stays.
* While it is on, a step of H Position is 2 dots of the normal size, not 1. The sync pulse stays where
  it is and the picture moves inside its line, so the two can never meet. 0 is the middle of the old place.
* The start of a line is at the player's top on a monitor turned clockwise. A lower H Position moves the
  picture towards the top, a higher one towards the bottom. Flip Screen turns the picture, not the line.
* A new setting counts between two pictures.
* With a scandoubler effect or a 31 kHz output the picture stays normal and the menu line is hidden.

`rtl/short_picture.sv` does it.

## The freeze, and Freeze Protection

The original program can lock up for good. Three wait loops hold each other:

* The **second** processor gives the sound processor a command and then waits at
  04DD-04DF for its second answer.
* The **sound** processor writes that answer to register 15 of the first AY-3-8910: it
  selects the register, then writes the value. Its own interrupt (0038) selects
  register 7. If the interrupt comes between the two, about 5 microseconds, the answer
  goes to the wrong register and is lost.
* The **main** processor waits for the second one at 0221-0224.

The protection lets the interrupt of the sound processor wait those few microseconds,
until the answer is written. It does nothing else. Turned off, the core does what the
program does. More in [docs/picture.md](docs/picture.md).

How often it happens was counted in MAME 0.276 with random driving (not a person's):

| Timing | Play | Locked up |
| --- | --- | --- |
| unchanged MAME | 10 min | 1 |
| processors exactly in step, as in this core | 60 min | 1 |
| one processor's interrupt 0.19 or 8 ms later, or its clock a little faster (7 cases) | 70 min | 0 |
| sound interrupt 1.64 ms later, where many answers come | 50 min | 5 |

So it is in the original program, and how often it strikes depends on when the sound
processor gets its interrupt. On the board that moment isn't known, and the numbers are
too small for more than "about once an hour, or several times".

In the simulated core the bad moment was forced once: without the protection the game
stopped for good, with it the game went on. In 138 seconds of play in which the
moment didn't come up, pictures, memory and all writes were the same with and without
the protection.

## Open questions

* The clocks follow from the crystals (10 and 8 MHz), their division is MAME's.
* 320 x 264 dots and lines in all, and the place of the sync pulses, are assumptions.
* All three processors get their interrupt when the picture ends, as in MAME. The board
  may do it at other moments for the second and third one.
* Traffic is drawn under the three objects. Nothing in the program shows the order.
* The table picture for player 2 is assumed to be an exact half turn.
* No line for a coin lockout is driven by the program, and none is connected.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL 4),
`run_all.sh` runs the core and MAME from power-on and compares pictures, memory and
everything written to the sound chips and between the processors.

MAME needs `sim/mame/taxidriv.patch`. Without its switches it draws and sounds the same
as unchanged MAME. The test bench then follows MAME in three things that the core itself
doesn't do: exactly 60 pictures a second (`rate=1`), the interrupts 3 microseconds later
(`late=120`), and one processor clock until one processor sees what another one wrote
(`sync=2`), two clocks for what the sound processor reads through its sound chip
(`ssync=4`).

22 runs from power-on, 8 minutes 44 seconds in all, the longest is 78 seconds of driving.
Every tenth picture was compared, in the coin run every fifth.

| Compared with | Equal pictures |
| --- | --- |
| MAME with the changes in docs/picture.md, whole runs | 3045 of 3207 |
| unchanged MAME, the picture circuit with `mame_look`, fed with MAME's memory | 3207 of 3207 |

In the whole runs all 1601439 writes that were compared, to the sound chips and between the
processors, were equal too. Of the 162 pictures that differ, 160 have the switch for 255
taxis on (see docs/picture.md). The other 2 changed while they were drawn, and MAME draws
a picture in one moment; with the memory of that moment the core draws them the same.

One of the 22 runs (`set`) changes counters of the program to bring the traffic sooner.
The loudness is within 0.2 dB of MAME (middle value of the 78 seconds).

Short runs with Coin 1, Coin 2 and Service held for 0.1, 0.5 and 2 seconds (`coin_1`, `coin_2`,
`service`) are equal to MAME too, 123 of 123 pictures each, and every press counts one credit.

`long` runs with the core's own timing and is not compared with MAME: 204 seconds, four games,
no processor stops. In it the bad moment of the freeze came up once by itself, and the
protection caught it. `tb check=1` measures the sync pulses: with every value of H Position
and V Position there is one full pulse per line and one per picture.

`more.sh` compares the core with itself, with its own timing:

* Flip Screen off and on, every picture of 30 seconds of play: 1800 of 1800 are the exact half turn. With two
  players at a table 978 of 980; the other 2 changed while they were drawn.
* 100 pauses at random moments, some within 50 ns of an interrupt, and pauses while Freeze Protection
  holds an interrupt back: the same writes in the same order, no interrupt lost or added.
* H and V Position changed 6778 times while the game ran: every sync pulse is whole, none is missing or
  doubled. `sync.sh` does the same with the picture counters alone.

Shorter Picture, with `tb dots=1` in the whole game and with `short.sh`, which has only the picture circuit and the
video output of the framework:

* Off: every output is the same as before the option was added, in every clock. 4 runs of 1400 pictures: standing still,
  with Flip Screen, with H and V Position moving, with 30 pauses.
* 6% and 12%, with Flip Screen off and on: all 679 compared pictures of play are the ones of Off, and no dot is wrong.
* All 768 values of size, H and V Position, and 16841 changes at random moments: every sync pulse is whole, none is missing or
  doubled, and no dot of the picture is inside one.
* 30 pauses, Coin 1, Coin 2 and Service with 6% and 12%: the same writes and interrupts as with Off.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changed here: 16 envelope levels and
  MAME's volume curve, marked in the files
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py`.
