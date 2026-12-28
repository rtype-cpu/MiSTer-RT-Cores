# Night Mare: technical notes

FPGA core for **Night Mare** (E.F.O., Spain, 1982), a 90 degree (clockwise) vertical game.
ROMs are not included; `releases/Night Mare (Spain).mra` names the files that are needed (MAME set `nightmare`).

## Board
- **Video IV** main board: CDP1802 at 3.605 MHz (10.816 MHz / 3), 24 KB program, 1 KB RAM,
  two E.F.O. 90501 video chips (close relatives of the TMS9928A) with 16 KB each. The two pictures are added together.
- **Sound-3** speech board: CDP1802 at 2.95 MHz, 32 bytes RAM, E.F.O. 90503 (TMS5220) at 640 kHz.
- **SDA2006** EEPROM: all settings (there are no DIP switches), the cocktail setting and the high scores.
  The settings are changed in the game's own service menu. MiSTer saves them when the OSD is opened.

## What is added and was not on the board
- **Flip Screen**: turns the picture by 180 degrees. The board itself can only turn it for player 2 of a cocktail table.
- **Refresh Rate 54 Hz and 60 Hz**: the original setting is 313 lines at 49.94 Hz, which many arcade monitors
  do not hold. The added settings leave out empty lines. The game follows the picture, so it runs about
  8 % and 19 % faster. The line rate stays 15.63 kHz.
  While the ROMs load the picture always runs at 60 Hz, so with 60 Hz saved in the menu no 50 Hz picture is ever sent.
- **Shorter Picture**: every line of the picture gets about 6 % or 12 % shorter, for tubes that hide the top and bottom of the
  upright picture. The line rate and the game stay the same. It works on the 15 kHz output only, not with the scandoubler.
- H/V position, pause. Both take effect at a fixed point of the picture, so no sync pulse is cut and a paused game goes on as if nothing had happened.

## Checked against the original schematics
The game's service manual (Playmatic, 30 pages, with the drawings of Video IV, Sound-3 and the monitor) agrees with the core on the
port numbers, the interrupt (from the video chip on ports 6 and 7), all inputs, the two coin counters (port 2 bits 4 and 5), and the
160 kHz (640 / 4) of the speech chip. There is no coin lockout. The manual also says that the test screen shows the sum of both pictures.
- **Colors**: the board makes red, green and blue from each video chip's Y, R-Y and B-Y with 1 % resistors, and joins the two chips
  through 470 ohms. That takes in less of the colour signals than MAME's formula, so the colours are softer. `rtl/video4_colours.sv` holds
  the result for typical chips, worked out by `sim/colours/colours.py`. MAME's colours are a menu choice (added).

## What is not known for certain
- The refresh rate. The manual does not give it. MAME assumes 313 lines at 50 Hz.
- The crystal: 10.738 MHz in the drawing (which names the video chips 90500), 10.816 MHz on the board described in MAME (90501). The core uses 10.816.
- How long the SDA2006 takes to store a word. The program waits for it on EF1 (the chip's pin L), 32 times after the first coin. Here, as in
  MAME, a word is stored at once.
- The sound level. The board also shuts the speech off about 50 ms after the sound processor's Q goes low, which only affects the last bit of a phrase; this is left out.
- Outputs J2 bits 1 to 3 of port 2 lead to a connector with nothing on it in the wiring diagram and are not connected.

## Tests
`sim/` holds the simulation and the scripts that compare it with recordings from MAME 0.276
(`cap.lua`). `make MODE=2` gives a version for the comparison only, which takes over MAME's order of events within one
instruction and one picture line. The FPGA uses `MODE=0`.

## Licence
GPL-3.0-or-later. The framework in `sys/` is from the MiSTer project. The speech chip follows MAME's BSD-licensed
description, see `licenses/`.
