# Monkey Magic: technical notes

Ball and paddle game on Nintendo's TZF-MP and TZF-SOU boards: 8085A at 3.072 MHz, 32 x 16 characters in 8 colours, one ball.
Picture 256 x 192, 16.000 kHz / 60.6 Hz, vertical (monitor turned clockwise).

## Controls
Serve, Start 1P, Start 2P, Coin, Pause (added).
The knob works with a spinner, mouse, paddle, analog stick or pad; what was moved last counts. The left mouse button serves.
The board has one coin switch, and no service button, tilt or coin lockout. Service mode is a DIP switch.
Each press of the coin button is kept until the game has read it, so a short press or one during a pause counts once (added).
MAME lists one more input, "Debug?". It jumps to a sixth ROM that no board has, so it is left out.

## Menu
- Flip Screen (added): turns everything round. The board only turns the picture for the other player.
- P2 Picture (added): Upright keeps player 2's picture the same way up as player 1's.
- P2 Controls: Shared lets player 2 use player 1's knob and button.
- Line Rate (added): 15.7 kHz makes each line 2% longer for monitors that dislike 16.0 kHz; the game then runs at 59.4 Hz.

## Sound is a guess
No schematic was found, and MAME only plays recordings. The core makes the eight sounds itself: a square wave with a slow
oscillator, a fading curve and a coupling capacitor, with numbers measured on those recordings. No recording is in the core.

## Where the core differs from MAME 0.276
- Sound, see above.
- The ball is drawn as the beam passes, so a change in mid picture shows from that line on.
- No fault was found in MAME's picture: the program itself corrects the ball by 3 dots for player 2, which fits
  the way MAME and the core draw it.

## Checked against MAME 0.276 (simulation)
See COMPARISON.txt: about 100,000 pictures, no difference in RAM, picture RAM and ports apart from a flag bit on the stack.
