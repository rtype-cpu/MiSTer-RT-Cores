# Super Free Kick: technical notes

Super Free Kick (Haesung, 1988), a vertical arcade game played with a dial. Runs the sets `sfkick`, `sfkicka` and
`spinkick` (Hec's Spinkick) of MAME 0.276.

Copy the .rbf to `_Arcade/cores`, the .mra files to `_Arcade` and your own `sfkick.zip` to `games/mame`. No ROM is part of this core.

## Controls

The dial is turned by a spinner, a mouse, an analog stick or left and right on a pad; speed and direction are in the menu
(page Dial). Shoot is one button, or the left mouse button. Start 1P, Start 2P, Coin 1, Coin 2 and Pause are separate buttons.
The board has one dial, both players use it. Player 2 has their own Shoot button. With Cabinet on Cocktail the picture turns for player 2.
The board has no service or tilt switch and no coin lockout. Each press of a coin button gives one coin, also in a pause (rtl/coin.sv).

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees. The board has no switch for it.
* Shorter Picture (6% or 12%, off by default): for monitors that hide the first and last dots of a line, which on this
  upright picture are the top and the bottom. All 256 dots are shown in less time, in the middle of the line. Line and
  picture rate stay the same; with 6% every second dot is a little narrower. Not used together with the scandoubler.
* CRT Position, and Pause. Pause stops the game at one fixed place of the picture, for whole pictures, so that the game
  goes on exactly as if it had not been paused.

## The board

CBK1029, close to an MSX2 computer. No schematic is known; the parts are taken from a parts list and photos described in MAME.

| | this core | source |
|---|---|---|
| Processors | two Z80, 21.47727 / 6 = 3.58 MHz | MAME |
| Video chip | V9938 with 128 KB, written for this core | chip manual, timing of the memory accesses as measured by the openMSX project |
| Sound chip | YM2203, 3.58 MHz | MAME |
| Picture | 1368 clocks x 262 lines, 256 x 212 visible, 15.700 kHz, 59.92 Hz, not interlaced | registers set by the program |

## Differences from MAME

* The V9938 shares its memory between the picture, the sprites, the processor and its own copy commands. This core gives
  each access the place in the line that the chip gives it, so the copy commands take as long as on the chip. MAME runs
  them in blocks at the start of a line, at a fixed speed.
* The picture is drawn dot by dot while the program runs. MAME draws a whole line at its start.
* The video memory is 128 KB as on the board (four 4464). MAME has 512 KB; the program does not use more than 128 KB.
* Empty addresses read FF. MAME gives 00 for some of them; the program does not depend on it.
* Writing the palette number forgets a half written colour, as on the chip.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, `rtl/jt12` and `rtl/jt49` are by Jose Tejada, see the files.
In `rtl/jt12/jt12_top.v` the volume steps of the three tone channels are set to 3 dB. `sys` is the MiSTer framework.
