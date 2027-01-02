# Halley's Comet: technical notes

FPGA core for the arcade board Taito used for Halley's Comet (1986). Vertical games, monitor turned clockwise.

| Game | MAME set |
|---|---|
| Halley's Comet (US) | halleysc |
| Halley's Comet (Japan, rev 1) | halleyscj |
| Halley's Comet (Japan) | halleyscja |
| Halley's Comet (Japan, prototype) | halleyscjp |
| Halley's Comet '87 | halleysc87 |

Ben Bero Beh ran on the same board. It is a horizontal game and is not supported.

## Board

- 6809E at 1.664 MHz, Z80 at 3 MHz for the sound, YM2149 sound chips at 1.5 MHz
- A blitter that draws and moves objects into two bitmap planes of 256x256 dots, 16 colours each. Lines nobody sees hold
  a table with stars, nebulas and the background of the status bar for each line
- 256x240 visible of 320x262 at 4.992 MHz: 15.6 kHz, 59.54 Hz
- Needs an SDRAM module (any size)

The Flip Screen DIP switch is the board's own and turns the whole picture by 180 degrees.

**Shorter Picture** (CRT Position menu, off by default) is an addition, the board has nothing like it. Its 256 dots take
51.3 us of each line, and some tubes cut off the score or the credits. Switched on, the same dots go out in 44.9 us.

Buttons: Fire, Hyperspace, Start 1P, Start 2P, Coin, Pause, Coin 2, Service (a free credit) and Tilt. The last three
have no default button.

## Where this core differs from MAME

The source is Taito's own schematic set of October 1984 (W51 00035A CPU board, 00036A video board, 00037A RAM board,
00038A sound board). MAME marks these games "imperfect graphics" and does not use it. Three Fujitsu chips on the boards
(MB1551x) are only boxes on the schematic: the line counters and the blitter's modes are still as in MAME.

- **Picture memory**: MAME has six layers and a list of special drawing commands. The schematic has two planes with four
  bit planes each. A job names the bit planes it must not write, and which ROM each one comes from. With that all the
  special commands become ordinary ones. Stars, nebulas and the bar behind the status display come from a table in the
  hidden lines, read by the circuit of sheets 3 to 5.
- **Priority**: two priority encoders (IC82, IC93) and a register (FFA1) decide for each dot. The comet's inner wall
  hides the light grey parts of the ship, and the score shines through the nebulas, as on films of two real cabinets.
  An earlier version of this core had a rule fitted to those films. MAME does neither.
- **Colours**: three PROMs and eight resistors for each gun (1.8k, 820, 510, 360, 240, 180, 160 and 30 ohms). Colour 0 is
  black at any brightness, so the inside of the comet is deep blue and not grey-violet. A register (FFA0) dims each gun,
  which the program uses for flashes. MAME leaves the PROMs and the register out. MAME's colours are in the menu.
- **Data bus of the video board**: the schematic draws its driver (IC3) as not inverting, but only an inverted bus gives
  the picture of the filmed cabinets, for the registers as well as for the colours. Taken as a drawing fault.
- **Interrupts**: the schematic clocks the picture interrupt with 64V, that is every 128 lines, and the coin interrupt with
  32V after a coin has fallen. MAME places the first at lines 56 and 112 and marks them "fix this". The place of the
  six lines that an 8 bit counter cannot name is inside a custom chip, so the moments can be off by that much.
- **Sound**: the schematic gives each of the three YM2149 its own amplifier, 1.45, 2.5 and 12.2 times, and the third a
  filter that the program switches. In MAME all nine voices are equally loud. The Z80 waits one clock for each access.
- **When objects are drawn**: the board waits with a job until the beam is in another quarter of the picture. The core
  draws at once and puts the picture together once per frame, so a picture never shows half a change.
- **Hits**: the board raises an interrupt when objects touch. The core does the same. MAME fills in the hit when
  the program reads it. The order of hits can differ, so scores drift apart over a long game.
- **Sound commands** wait while the sound program has its interrupt switched off, as wired on the board.

## Simulation

`sim/` holds a Verilator model of the whole board, and scripts that record what the program writes in MAME and
compare. `sim/capture.sh` makes the recordings. `sim/board_model.cpp` is the picture circuit of the schematic in plain
C++. `sim/build_replay.sh` feeds the recordings to the core's circuit and compares it with that model.

## Licences

The core is GPL-3.0-or-later (see `LICENSE`). It contains:

- `rtl/jt49`: YM2149 by Jose Tejada, GPL-3.0
- `rtl/mc6809`: 6809 by Greg Miller, BSD style, see `rtl/mc6809/LICENSE.md`. Changed here: a reset no longer lets
  the non-maskable interrupt in before the program has set its stack.
- `rtl/T80`: Z80 by Daniel Wallner and others, licence in the files
- `sys`: MiSTer framework, GPL-2.0-or-later and others, see the files

What the board does was learned from Taito's schematics, from MAME's `taito/halleys.cpp` (BSD-3-Clause) by Phil Stroffolino and Acho A. Tang,
and from the game's own program.
