# Championship Bowling: technical notes

Trackball bowling game for one to four players who take turns. Seta board P0-052A: Z80 at 4 MHz, X1-001A / X1-002A
sprite chips, X1-010 sound chip with 16 voices, colour PROMs, battery RAM for scores and settings.
Picture 15.625 kHz, 57.44 Hz, 384 x 240, vertical (monitor turned counter-clockwise, ROT270 in MAME).
Sets: champbwl, champbwla (location test).

## Controls
Hook Left, Hook Right, Player Change, Start 1P, Start 2P, Coin 1, Coin 2.
The ball: trackball, mouse (left and right buttons are the hooks, the middle one is Player Change), analog stick or
pad. Left and right place the bowler, push forward (up) to throw; a faster push is a faster ball.
Upright cabinet: both pads work the one set of controls. Table cabinet: pad 2 belongs to the players on the other
side, and the mouse works the ball of the side whose turn it is.
The program never reads the Service and Tilt lines of the connector, so they have no buttons.

## Menu
- DIP switches as on the board. **Screen: Reverse** turns the picture 180 degrees for a monitor turned clockwise.
- CRT H/V Position, Shorter Picture (added: for tubes that cut the ends, 6% or 12%, same rates), Stick Speed, Trackball Speed, Pause while the menu is open.
- Test Mode shows the board's tests and, after several presses of Start, the settings (Track Ball Speed, coins,
  timer, level). They are kept in the battery RAM.
- The battery RAM is saved when the menu opens.

## ROMs
Not included. The .mra files expect MAME's champbwl.zip.

NOTES.md lists where the core differs from MAME and what was tested.
