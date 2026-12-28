# Grand Cross: technical notes

A core for Excellent System's pinball board ES-9209B (1994).

| Game | Set |
| --- | --- |
| Grand Cross (v1.02F) | gcpinbal |
| Power Flipper Pinball Shooting (v1.33) | pwrflip |

In Power Flipper the 2-player start button takes credits on the title screen
without starting a game. MAME 0.277 does the same; the reason is not known.
Holding a start button at power-on opens the test screens (first a grid).

## Video

320x224, 15.98 kHz, 59.63 Hz, for a monitor turned on its side (MAME ROT270).
The numbers come from what the games write to the timing registers (448 dots
by 268 lines) and the board's 14.31818 MHz crystal. The order of sync and
porches is an interpretation.

- **Flip Screen** (DIP switches) is the board's own switch SW2:5. It turns the
  picture 180 degrees on every output.
- **H Position (added)** moves the sync by up to 16 dots; 0 is the board's timing.
- **Orientation (HDMI)** turns the picture for a normal screen. It does not
  touch the analog output.

## Controls

Two flippers, an item button and a tilt on each side, two starts, two coins,
service. Left and right on the stick work the first flippers as well.
Keyboard as in MAME: Ctrl, Alt, Space, Shift, Z, X, C, V; 1 and 2 start, 5 and
6 coin, 9 service. P pauses.
A pause begins and ends with the vertical blanking interrupt, so the game goes on
as if it had not been paused.

Both pads work the same controls, except that start and coin of a second pad
are start 2 and coin 2. Coin 2 can also be assigned to a button of its own on
either pad; it has none by default. The games reject a coin contact that stays
closed for more than 10 frames, so a press of a coin button always gives one
84 ms pulse, however long it is held.

Coins are refused while the board's coin lockout is on.

## Settings and scores

The board's EEPROM (scores) is saved in the MiSTer's nvram folder when the
menu is opened, or with "Save settings now". The file has the layout of
MAME's nvram file.

## Memory

An SDRAM module of any size holds all ROMs (9 MB).

## Differences from MAME 0.277

- Backgrounds use six colour bits, and sprites can be mirrored left to right.
  MAME ignores both, which shows in Power Flipper.
- Register D80076 hides layers. The games use it for a wipe and while they
  build a screen; MAME ignores it.
- The interrupt enable bits in D80020 work.

## Building

Quartus 17.0, project GrandCross.qpf. `mra/make_mra.py` writes the .mra files.

## Simulation

Verilator 5, in `sim/`:

| Test | What it checks |
| --- | --- |
| build_video.sh, tb_video | the picture from saved memory |
| build_mem.sh, tb_mem | the SDRAM side with a chip model |
| build_board.sh, tb_board | the whole board with the games' ROMs |

## Sources and licence

GPL-3.0-or-later, see LICENSE.

- Board description: MAME's `excellent/gcpinbal.cpp`, `excellent_spr.cpp`,
  `es8712.cpp` (David Graves, R. Belmont, David Haywood) and `msm5205.cpp`,
  BSD-3-Clause
- 68000: fx68k by Jorge Cwik, GPL-3.0, from jotego/fx68k 3f00371
- M6295: jt6295 by Jose Tejada, GPL-3.0, from jotego/jt6295 f55e8e2
- SDRAM controller: after Sorgelig's sdram.v, GPL-3.0-or-later, the version
  of Arcade-JalecoMS32_MiSTer by Paul Priest, 6e0b0a4. The SDRAM timing
  constraints follow that core too.
- `sys/`: MiSTer framework (MiSTer-devel/Template_MiSTer d6324f2)
