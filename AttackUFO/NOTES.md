# Notes: what the core does differently from MAME, and why

Kinds: **fact** (document, photo or the program itself), **choice**, **guess**.
MAME means version 0.276, `attckufo.cpp` and `mos6560.cpp`.

## Differences

| # | Point | MAME | Core | Kind and evidence |
|---|---|---|---|---|
| 1 | Length of a line | 17045.45 cycles per picture (60 Hz), 65.3 per line | 65 cycles, 260 dots | fact: 6560 data sheet and the VIC-I text give 65 cycles. Crystal 14.31818 MHz / 14 = 1.0227 MHz. Gives 15.734 kHz, 60.28 Hz |
| 2 | Lines | 261 | 261 | choice: the VIC-I text and MAME say 261, the data sheet of February 1980 says 262. Not measured on a board |
| 3 | Border | not drawn, only the 184 x 176 window | drawn, 201 x 252 visible | fact that the chip has one: the program writes colour 1 to it. Size from the VIC-I text |
| 4 | Border colour | - | black, white as an option | fact: photos of a running table show black round the window. Number 1 is white in the later chip |
| 5 | Colours | table of the later chip | from photos, MAME's as an option | fact for the hues of 0, 2 to 8 and 14, guess for the exact shades. 1 only seen as border. **9 to 13 and 15: guess**, not on the photos, taken from MAME. Of these only 11 matters: **the flying UFO**. 10 was seen once, 4 dots for one picture; the program also writes 1 and 15 for characters but no dot of them was on the screen |
| 6 | When a character is drawn | whole picture at once, when the program reads the line counter or at the end | when the beam is there | fact: how the chip works. Shows as single dot rows that are one picture earlier or later |
| 7 | Sound waves | sine waves | square waves from shift registers | fact for the later chip (VIC-I text, measurements known from the VIC-20), guess that the early one is equal, also for the order of the noise |
| 8 | Sound filter | none | 10 Hz high-pass | choice: takes the constant part away, as the coupling capacitor of any amplifier |
| 9 | Pots and light pen | pots FF, light pen 00 | the same | choice: the program never reads them |

The first point changes the speed a little: 60.28 instead of 60 pictures, and a few waits of the program
take one picture more (11 from switching on to the start of a game). Numbers in `results/README.md`.

## Place of the picture

* Place of the window: registers 0 and 1, which the program sets to 02 and 1C. MAME ignores them.
  The data sheet calls 03 and 19 centred for 22 x 23 characters. For the 23 x 22 of this game
  02 and 1C have the same centre across and one that is 2 lines lower.
* Vertical blanking lines 1 to 9 with sync in 4 to 6: from the later chip.
* **Guess:** the horizontal sync starts at dot 4 of 260, picture from dot 48. The lengths are those of
  the data sheet, the place was chosen so that the data sheet's centre is in the middle of the tube.
* The program waits in each picture for line 208 (register 4 = 68 hex), which is 24 lines before the
  lower end of the window. MAME's window has another place, there the same line is at another
  distance from the picture.

## The early chip

The board has an early 6560: 16 character colours, no multicolour mode, no reverse mode, 8-line
characters only. That comes from MAME; the program is made for it (it writes colours 8 and 14 as plain
colours).

## Colours: a real difference or swapped wires?

On the photos invaders and scores have other hues than in MAME (number: photo / MAME):
2 blue / red, 6 green / blue, 5 pale blue-white / green, 8 red / orange, 14 red / light blue,
4 blue / purple.

* The chip gives a luminance and a colour signal, there are no red, green and blue wires to swap.
* A wrong tint turns all hues by the same angle. Red to blue (2) and blue to green (6) would need the
  turn red > blue > green > red. The same turn makes 14 yellow-green, 8 purple and 5 red. The photos
  show red, red and pale blue-white.
* Both photos and the printed instruction card agree: 30 points red, 20 points green.

So the photos show another colour table and not a fault. What the photos cannot give is the colour of the UFO (11) and the exact
shade: the camera, the tube and its settings are in them.

## Inputs, outputs and coins

* 6821 port A: bits 0 to 3 switches, 7 coin, **4 and 5 outputs**. Port B: starts and controls.
* The program writes 00 to port A at the start, **10 hex (bit 4) when a one player game starts, 20 hex
  (bit 5) when a two player game starts, and 00 again when a one player game is over** (the end of a
  two player game is in no recording). Coins do not change
  them, neither does the limit of 99 credits, and coins count with the outputs off and with bit 4 on.
  So this is **not a lockout as far as the program shows; what they drive is unknown** (lamps of
  the two start buttons would fit, that is a guess). The core blocks no coins. The outputs are there
  as `out_a` of the board and lead nowhere.
* The program itself stops counting at 99 credits (26A9: compare with 99).
* The interrupt lines and C1, C2 of the 6821 are not built: the program writes only 00 and 04 to the
  control registers, interrupts off.

## Memory

* The core has 4 KB at 0000-0FFF as MAME does. The board seems to have five 2114 chips, which would
  mean nothing at 0800-0FFF and only 4 bits for the colours. The program does not touch 0800-0FFF
  in any run and writes nothing but colours to 0400-07FF, all from one place (2661). It reads colours back
  with the upper half set (22, 44, 88: both halves the same in the bytes looked at). With 4 bits there the
  upper half would read as something else, which the chip does not see. Not decided, MAME's layout kept.
* A read of an empty address gives 00, as in MAME.

## Added functions

Flip reads cells, character lines and dots in reverse order and mirrors the border, no frame buffer. The
tests compare every dot with the unturned picture.
