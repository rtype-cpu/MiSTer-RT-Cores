# G.T. Block Challenger / TV Game 8080: technical notes

G.T. Block Challenger (Sun Electronics / Gifu Tokki, 1978), a vertical ball and paddle game, and TV Game 8080, a copy of it on
another board.

**MAME 0.276 marks both games (`blockch`, `tvgm8080`) as not working**, and this core keeps them marked so. They can be played there
and here. The real sounds are unknown in both.

Copy the .rbf to `_Arcade/cores`, the .mra files to `_Arcade` and your own `blockch.zip` to `games/mame` (for TV Game 8080
`tvgm8080.zip`, or a `blockch.zip` that holds both). No ROM is part of this core.

## Is this really Block Challenger?

Perhaps not. The board was sold as Block Challenger, but the flyer shows a different game: 22 groups of blocks that come closer, 8900
points at most, the score at the bottom, 1, 2, 3 or 5 balls. This program ends at 1920 points and has 3, 5, 7 or 9 balls. It may be
an older Sun Electronics game. MAME asks the same question. The name here is MAME's.

## Controls

A paddle, spinner, mouse, analog stick or the pad's left and right move the paddle; the one moved last counts. Pad and spinner speed are
in the menu. Serve is button A (or the left mouse button). Start 1P, Start 2P, Coin and Pause are separate buttons. A game for two
costs two credits. On Upright player 1 plays all his balls first, then player 2; on Cocktail they take turns ball by ball.

Cabinet switch on Upright: both controllers move the one paddle (of the second one only left, right and spinner, not its analog stick or paddle). On Cocktail: each player has his own, and the picture turns round for
player 2. Leave it on Upright unless your monitor lies flat in a table.

The board has no test mode; no service or tilt input is known.

## Switches

MAME calls six of these unknown. They were worked out from the program and tried in MAME.

| Switch | | MAME |
|---|---|---|
| Balls | 3, 5, 7, 9 | same |
| Replay Score Gives | a credit, or a pulse for a counter in the cabinet (then you see nothing) | "Replay" |
| Coinage | 1 coin 1 credit, 1 coin 2 credits | same |
| Replay Score | 399, 499, 599, 699 (TV Game: 400, 500, 600, 700) | Unknown 0_10, 0_20 |
| Second Replay Score | off, 960, 1440, 1919: one more pulse for the counter | Unknown 0_40, 0_80 |
| Obstacles, Barriers, Oil | extra blocks: moving ones at 481-960 and from 1441, two groups from 961 on, or always | same |
| Ball Speed | four speeds, TV Game two | Unknown 1_80, 3_80 |
| Paddles | 1 or 2 (not on TV Game) | same |
| Cabinet | upright, cocktail | same |

Use Reset after a change.

## Known, and from where

| | this core | source |
|---|---|---|
| Processor | 8080A, 2 MHz | 18 MHz crystal and 8224, from the board (MAME) |
| Memory map, ports, interrupt vector | | MAME, the program |
| Picture RAM | 96 x 64 cells of 4 x 4 dots, one bit | MAME, the program |
| Length of the paddle | 32, 16 after four hits, 8 after the ceiling | the program |
| Two players on a table | picture, ball and line counter run backwards for player 2 | the program: it corrects the ball by one step and reads the paddle from its other end. MAME has no such mode |

## Guessed

* The second interrupt, line 64 as in MAME. The program draws between the first and the second and moves the ball between the second and
  the first, so **the speed of the ball depends on this guess**. The menu has other lines to try.
* The first interrupt: first line after the picture, as in MAME.
* The picture timing: 9 MHz dots, 576 a line, 262 lines, so 15.625 kHz and 59.64 Hz. MAME only has 60 Hz. With 262 lines the ball is
  about 2 % slower than in MAME.
* The place of the ball: 2 dots higher than in MAME. There it bounces 2 dots before it reaches the ceiling; here it touches it,
  and both directions are treated alike.
* The place of the paddles (as MAME) and that they stand still while the picture is drawn.
* The green colour (as MAME): a foil on a black and white monitor, seen on the flyer. Menu: Color Foil.
* Added: a coin press counts however short it is, and also when it begins or ends during a pause (it is held for two to three pictures).
* The coin lockout: bit 3 of port 12 is on during a game and with two or more credits, when the program does not look at coins or needs
  no more. That fits a lockout coil. MAME ignores it. With Coin Lockout Off every coin counts, but the picture only shows up to 9.
* Bits 5 and 6 of port 12 as start lamps (user LED). Bit 4 is a pulse that fits the counter named on the flyer.
* Bit 4 of port 16: 1 between the second and the first interrupt. The program waits for it once, before it allows interrupts; at
  another moment it would mix up its two interrupts and crash. MAME has a fixed 1, which works there because it always starts at the
  same moment.
* Bit 5 of port 16 as a fixed 0, as MAME. It probably tells that the paddle starts above the picture.

## Sound

The program sends a number from 1 to 7 to a sound circuit nobody has described: side wall, brick, start, obstacle, ceiling, paddle,
serve. The core is silent. Sound (invented) in the menu gives simple beeps instead; **they are not the real sounds.**

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees, for a monitor turned clockwise.
* CRT Position and Pause.

## Licence

Framework: MiSTer-devel. The rest, with the 8080 processor (`rtl/cpu8080.sv`, written from Intel's data sheet): rtype-cpu, GPL-2.0-or-later.

## Tested

On a real MiSTer with a 15 kHz monitor (2026-12-28, both games, one player): no fault seen. At the right wall the paddle
goes most of the way out of the picture, as in MAME: the shortest one needs that range to reach every ball. The cocktail table and two players have only run in simulation. In simulation: 49 runs of both games against MAME 0.276 (101,840 pictures: demo, one and two players,
every switch, coins held 0.1, 0.5 and 2 s) with MAME's timing and inputs: every write of the program is the same, in the same order.
Then 5 minutes of play with the core's own timing, 1000 random changes of the picture position, 100 random pauses, coins from 0.02 to 2 s.
