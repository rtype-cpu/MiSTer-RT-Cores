# Galaxy Game: technical notes

Galaxy Game (Computer Recreations, Inc., 1971), the coin-operated Spacewar of the Stanford student union: a PDP-11/20 with 4K words of core memory, a KE11-A arithmetic unit, a KW11-L line clock and an X-Y point display. It has no sound.

The program is the original assembler listing (`sw97.lst`, MAME set `galgame`). The core reads the listing itself, nothing is converted.

## How it was made

* The processor and the arithmetic unit were written from DEC's PDP-11/20 Processor Handbook of 1972, with the instruction times of its tables. No code of other PDP-11 cores is used.
* The display registers were worked out from the program.
* MAME's driver was used as the reference to compare with.

## The picture

The original display draws single points on an X-Y tube. Here the points are added up in a picture of 480 x 240 with 16 levels, 15.86 kHz and 60.07 Hz, progressive. The whole picture is inside the 240 lines. The last complete picture stays until the next one is complete, so there is no flicker.

Each point is shared between the two lines nearest to it. Texts have less than one line per point, so they are drawn again to fit the lines ("Texts: Fit to lines (added)"); the original size is in the menu.

## Playing

Each player has an own coin switch (10 or 25 cents) and own games. In the setup menu of the game the four switches choose gravity, sun, speed and players. Moving a stick or pressing a button starts the game. The buttons "1 Player" and "2 Players" set the players switch and start.

For two players both sides need a game left, or use Free Play or "Coins Count For: Both players (added)".

## Different from MAME

* A point can be lit by writing X too (word 601 in the Y register selects it). The program draws the level lines of the ships and the fuel bars this way. MAME lights points only on Y: its fuel bars are missing, and lines that are more flat than steep are one step off. MAME also draws the word 601 as a point.
* Instruction times of the PDP-11/20 in place of a 3 MHz T-11. Drawing takes about one 60 Hz period, as on the original.
* The picture is held between two drawings. MAME shows full and nearly empty pictures in turn.
* Free Play is a switch of the original program (bit 2 of the coin word) that MAME leaves out.
* KE11-A as in the handbook: a left arithmetic shift keeps the sign, a right logical shift fills with zeros, division by zero leaves AC and MQ alone. The game never depends on it.

Licence: GPL v3 or later.
