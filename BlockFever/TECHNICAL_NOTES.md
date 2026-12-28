# Block Fever: technical notes

Ball and paddle game on Nintendo's TBF-CPU board: 8085A at 3.072 MHz, 32 x 16 characters, one ball.
Picture 256 x 192, 16.000 kHz / 60.6 Hz, vertical.

## Controls
Serve, Start 1P, Start 2P, Coin, Game Select (steps the A/B/C knob), Pause.
The knob works with a spinner, mouse, paddle, analog stick or pad; what was moved last counts.
The board has one coin switch, and no service button, tilt or coin lockout.

## Menu
- Flip Screen (added): turns everything round. The board only turns the picture for player 2.
- P2 Picture (added): Upright keeps player 2's picture the same way up as player 1's.
- Line Rate (added): 15.7 kHz makes each line 2% longer for monitors that dislike 16.0 kHz; the game then runs at 59.4 Hz.
- Game Select: the A/B/C knob.

## Where the core differs from MAME 0.289
- Tones are the line rate divided by 12, 24 and 48 (1333.3, 666.7, 333.3 Hz); MAME uses the measured 1332, 666 and 333 Hz.
  They run on between beeps as counters do; MAME restarts them.
- The ball is drawn as the beam passes, so a change in mid picture shows from that line on.

## Not known
No schematic was found. The tone waveform (square here and in MAME), the ball's placing when the picture is turned,
and what the "replay" lamp output drives are taken from MAME's driver, not from the board.

## Checked against MAME 0.289 (simulation)
20 runs, about 30,000 pictures: demo, one and two players, games A, B and C, the knob, coin presses of 0.1, 0.5 and 2 s,
a flashing block hit with both descend settings, a replay won at 400 points, every DIP value except that the
800, 1200 and 1600 point targets were not played up to. RAM (without the stack), picture RAM and ports equal at every picture;
dots equal except in pictures redrawn while the beam passes.
