# The Hand / Got-Ya: technical notes

An FPGA version of the arcade board of *The Hand* (T.I.C., 1981) and *Got-Ya*
(the same game, licensed to Game-A-Tron).

The board logic is written from the Got-Ya schematics and from tests against
the game's own ROMs. ROM files are not included.

## Controls

4-way stick, Rock, Scissors, Paper, Start 1P, Start 2P, Coin, Pause. The board
has one coin input, no coin lockout and no tilt input. With the cabinet switch
on Upright both sticks work for both players, as on a cabinet with one set of
controls. On Cocktail each player has a stick and the picture turns for
player 2. "Service Mode" and "Sound Test" are switches in the DIP menu.
"Game Type" is MAME's name for a switch that the program reads in one place
only: with Service Mode and Sound Test on, Right and Left pick a sound and Down
plays it if this switch is on Endless.

"Flip Screen (added)" and "CRT Position" are additions; the board has neither.

## Picture

15.625 kHz, 59.19 Hz, 288 x 224 dots, vertical. All from one 12 MHz crystal;
the Z80 runs at 3 MHz.

*Shorter Picture* (in *CRT Position*) is an addition, off by default, for tubes
that hide the text at the top and bottom of the turned picture. The 288 dots of
a line are sent in 15/16 (6%) or 7/8 (12%) of their time, in the middle of
their old place. Both rates and the sync pulses stay, and the game does not
notice. *Flip Screen* and *CRT Position* are additions as well.

## Sound

All effects, jingles and voices come from a Hitachi HD38880 speech chip. The
core runs the ROM sequencer of the sound board and decodes the speech ROMs.

What is certain: the sequencer's pages, the addresses, the frame layout, the
length of every phrase, the pitch.

What is estimated from recordings, because no source is known:

* the reflection coefficient and amplitude tables of the chip's 48-bit mode
* the low-pass filter behind the chip
* the step rate of the sequencer, and that a new command cuts off the old one
* the tune of the Epson 7910 melody chip: notes, tempo, envelope and loop
  length are measured, since its ROM is not dumped

## Not known from the schematics

* the PAL that makes wait states for video RAM; the core has none
* whether the interrupt comes at the start or the end of the vertical blank;
  the core uses the start
* the direction of the flip signal in normal play

## Simulation

`sim/build.sh` builds the Verilator bench, `sim/mkrom.py` makes the ROM image,
`sim/cmp_ram.py` and `sim/cmp_pix.py` compare a run with MAME captures.

## Licence

GPL-2 or later. `rtl/tv80` is the TV80 core with its own (MIT) licence, `sys`
is the MiSTer framework.
