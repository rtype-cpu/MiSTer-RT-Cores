# Time Attacker: technical notes

A core for Time Attacker (Shonan, about 1983), a vertical ball and bat game: MAME set `tattack`.
Put `tattack.zip` in `games/mame`. ROMs are not included.

## Controls

| Control | Use |
|---|---|
| Spinner, paddle, analog stick or pad left and right | Bat. The device that moved last counts |
| Serve | Serve the ball |
| Start 1P, Start 2P, Coin | The board has one coin input, no coin lockout, no service and no tilt switch |
| Pause | Added |

On an upright cabinet both players use the first controller's bat. With the Cabinet switch on Cocktail
the board turns the picture for player 2, who then has the second controller's bat and serve button.

Menu options that the board does not have are marked as added: Flip Screen turns the picture by 180 degrees.
Background chooses between blue and black, a jumper on the board.

## Output

15.625 kHz, 61.04 Hz, 256 lines, 200 x 232 dots. The monitor stands upright (MAME ROT270).

## How the board works

There is no complete schematic. This follows from the game's program, MAME's notes (T. Slanina, A. Salese)
and recordings of a board, whose tones are taps of a line counter that repeats every 256 lines.

- The Z80 is interrupted at every row of bricks, when the timer of the bat's knob runs out, and at the end of
  the picture. C000 bits 0 to 2 tell which. MAME lists these bits as switches 1-01 to 1-03.
- 4000 is the line counter with its two halves swapped. MAME reads the knob there.

## Differences from MAME 0.276

| | MAME | This core | Why |
|---|---|---|---|
| Bat movement | in steps, the halves of its position are swapped | one line at a time | 4000 is the line counter |
| Bricks | drawn from memory | sent row by row by the program | C003, C004 |
| Ball | 3 x 3, 2 dots lower | 4 x 4 | the program's hit tests and its shift for a turned picture |
| Bat | 16 lines, short 8 | 14, short 7 | the same |
| Cocktail, player 2 | only the text turns | the whole picture turns | the program moves ball, bat and text to suit |
| Picture rate | 60 Hz | 61.04 Hz | 8 MHz crystal, tones of the recordings |
| Coin and lost ball | a short sample | the tone lasts as long as the program holds it | C000 bit 0 |
| Victory tune | plays to its end | stops 0.3 s after the program ends it | 7910 data sheet |

## Guesses

- The melody chip (Epson 7910CQ) was never dumped. Its tune, Camptown Races, is a list of notes made by ear and measurement.
- The shape of the three effect tones and how they die away are fitted to recordings.
- Brick size and the places of the walls are MAME's.
- C000 bit 3 belongs to the medal output. What it is connected to is not known. It can be set in the switches menu.
- When a brick appears, goes or blinks, its first line can follow one picture late, because the program sends a row while its first line is drawn.
- In a turned picture the visible part stays centred. On the board it may move by a few dots.

## Simulation

`sim/build.sh` (GHDL, Verilator 5) builds the board. `sim/cap.lua` records MAME, `sim/tb.cpp` runs the core with the same
script of inputs, with the interrupts of MAME or of the board, and `sim/cmp.cpp` compares memory and pictures.

## Credits

Z80: T80 by Daniel Wallner and others. Framework: MiSTer by Alexey Melnikov (Sorgelig).
