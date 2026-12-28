# Indy 800: technical notes

**MAME status: not working.** It stays marked that way here.
**Two of the four PROMs are recreated**, not dumped. See below.

Eight cars on one track, eight steering wheels around a table, no processor: only logic chips.
The board has a central part (picture timing, track, coins, scores) and eight equal car boards. The core does what those chips do, dot by dot,
at the board's own 14.318 MHz. All code for this board is new, written from the schematics in the manual TM-026.
MAME has the game in its list, but without a circuit and without a picture.

15.768 kHz, 59.95 Hz, 263 lines (240 shown), not interlaced. These are the board's own rates.

## The game
Drive around the track. Each check point gives points; every full lap starts the next ten. The leader's score blinks.
There are no computer cars: the game is for 1 to 8 people. Hitting the track's edge stops the car, hitting another car sends both sliding.
Before a game all cars turn around on the start line. After the first coin the strips behind the scores flash white for about seven seconds, until the
race begins: the board does that (it shows its SCORE RESET signal).

## Controls
| | Pad | Spinner | Keyboard (players 7 and 8) |
|---|---|---|---|
| Steering | left, right or the stick | spinner | arrows / A, D |
| Gas, Brake | A, B | A, B | up, down / W, S |
| Horn | X | X | right Ctrl / Q |
| Coin | Select | Select | 7 / 8 |
| Start (Panel) | Start | | |
| Pause | L | | |

Every player has an own coin slot: **insert a coin with your own pad**. A coin during the race puts your own car back on the start line; that is the board. The first coin starts a countdown; everybody who pays before it ends takes part.
Pads 1 to 6 are players 1 to 6. The seats go around the table, so the next player gets the next car.
Player 1 gets the car whose score stands upright at the near side of the screen: number 3 (white), or 7 (peach) with Flip Screen on.
"Player 1 drives" changes that.

## Menu
- **Flip Screen (added):** turns the picture round. The board can't do this and doesn't need it: the scores already face all four sides.
- **CRT H Position, CRT V Position:** 4 dots and 1 line per step.
- **Play Time:** the time control inside the machine. 120 s is the manual's setting.
- **Games start by:** "Coins", or "Panel (Start)" for the operator's panel, where Start begins the game.
- **Panel: Cars let in:** only those who paid, or all eight for free play.
- **Volume Switch:** the four steps of the switch on the sound board.
- **Test Jumper:** the test pictures of the board (dots, white, black).
- **Pad Steering, Analog Stick, Spinner Speed, Spinner Direction:** how fast the wheel turns. The board takes one step of the wheel per picture
  at most, and 128 steps turn the car once around.
- **Pause in Menu**

A coin or Start pressed during a pause counts as soon as the pause ends.

## The recreated PROMs
MAME's set lists 003188 and 003189 as never dumped. Both are in the .mra as data made for this core.
- **003189, the track** (256 x 4). The manual prints the track as single dots on a grid of 32 x 32, which is what the PROM holds. All 195 dots were read off that
  figure.
- **003188, check points and score places** (32 x 8). The manual draws the areas of the check points and of the eight scores against the counters' lines. The table follows
  those drawings. Bits that have no effect as far as the schematics show were left 0.

Check: with both PROMs in place there is one way round the track that passes all five check points in order, and test drives score as the manual says.
A real dump may still differ in a dot or a border.

## Guessed
- **Sound.** The sound boards are analogue. Engine, screech, crash and horn follow the parts of the drawing in simplified form. The engine's lowest and highest pitch depend on
  an adjustment inside the machine (taken at the middle), and the level of the noise is an estimate. The machine has a speaker for each side; the core mixes all.
- **Colours.** Worked out from the resistors in the drawing. A real monitor of the time may look different.
- **Wheels.** How far one step turns the car is known, how far players turned the wheel is not.

## Different from the circuit in MAME
The manual's circuit was also put into a private MAME to compare with (COMPARISON.txt). Pictures are equal, with two exceptions that depend on a few nanoseconds:
a check point can count one or two pictures earlier here, and at one single column of the screen a car in that MAME circuit could not move sideways any more. Here it
drives on.

## Not from the board
Flip Screen, Pause, the position controls, and the picture memory that Flip Screen needs. The picture comes one frame later than on the board with Flip Screen on.

## ROMs
MAME set indy800 (003186.p6 and 003187.f7). Not included.

## Checked
See COMPARISON.txt in the release. The first build (2026-12-26) ran on a MiSTer with a vertical CRT without a fault in picture, coin, steering and
pause. The build of 2026-12-27 is the same core, but a coin put in during a pause is no longer lost; it has not been on a MiSTer yet.

## Licence
GPL-3.0-or-later. The framework in `sys/` is the MiSTer project's.
