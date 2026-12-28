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
- A blitter that draws, moves and scales objects into several bitmap layers, 32 colours a layer
- 256x240 visible of 320x262 at 4.992 MHz: 15.6 kHz, 59.54 Hz
- Needs an SDRAM module (any size)

The Flip Screen DIP switch is the board's own and turns the whole picture by 180 degrees.

**Shorter Picture** (CRT Position menu, off by default) is an addition, the board has nothing like it. Its 256 dots take
51.3 us of each line, and some tubes cut off the score or the credits. Switched on, the same dots go out in 44.9 us.

Buttons: Fire, Hyperspace, Start 1P, Start 2P, Coin, Pause, Coin 2, Service (a free credit) and Tilt. The last three
have no default button.

## Where this core differs from MAME

There is no schematic to go by. MAME marks these games "imperfect graphics", and films of two real cabinets show
some of what is missing. What follows is fitted to those films. It is not a measurement.

- **See-through Comet Wall** (menu, on by default): the light grey parts of the ship disappear in front of the
  comet's inner wall. The exact rule of the board is not known.
- **Colours** (menu, Board PROM by default): the board has three colour PROMs that MAME does not use. With them
  colour 0 is black at any brightness, so the inside of the comet is deep blue and not grey-violet. The
  resistors after the PROMs are not known; their values were chosen so that the steps are even.
- **Hits**: the board raises an interrupt when objects touch. The core does the same. MAME fills in the hit when
  the program reads it. The order of hits can differ, so scores drift apart over a long game.
- **Sound commands** wait while the sound program has its interrupt switched off, as wired on the board.

- **Interrupts**: the program is woken twice per picture. The core does it at the start of the border and half a
  picture later. MAME does it at lines 56 and 112, places its source marks "fix this". When a wave loads, the work does
  not fit between two wake-ups, and the two then skip at different moments, which puts objects some dots apart.
  Nobody has measured the board. With MAME's moments in the core (`sim/mame_time.py`) 60 seconds of play are equal to
  MAME but for a few pictures, and MAME differs from itself as much when it is moved by a few microseconds.

Known to be missing: on a real board the nebulas change the brightness of the score behind them. Here, as in
MAME, they cover it.

## Simulation

`sim/` holds a Verilator model of the whole board, and scripts that record what the program writes in MAME and
compare. `sim/capture.sh` makes the recordings, `sim/build_replay.sh` feeds them to the drawing circuit and compares
the pictures, `sim/cmp_writes.py` compares the program's writes.

## Licences

The core is GPL-3.0-or-later (see `LICENSE`). It contains:

- `rtl/jt49`: YM2149 by Jose Tejada, GPL-3.0
- `rtl/mc6809`: 6809 by Greg Miller, BSD style, see `rtl/mc6809/LICENSE.md`. Changed here: a reset no longer lets
  the non-maskable interrupt in before the program has set its stack.
- `rtl/T80`: Z80 by Daniel Wallner and others, licence in the files
- `sys`: MiSTer framework, GPL-2.0-or-later and others, see the files

What the board does was learned from MAME's `taito/halleys.cpp` (BSD-3-Clause) by Phil Stroffolino and Acho A. Tang,
and from the game's own program.
