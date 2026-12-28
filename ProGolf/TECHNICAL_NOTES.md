# 18 Holes Pro Golf: technical notes

FPGA core for Data East's golf game of 1981, boards GGM-01 (DE-0086) and GGM-02 (DE-0087).
It is a new implementation, built from the hardware notes in MAME's `progolf.cpp` and the
game's own program.

| Game | Set |
|---|---|
| 18 Holes Pro Golf (set 1) | progolf |
| 18 Holes Pro Golf (set 2), DECO CPU-6 module | progolfa |

The monitor is vertical, turned counter-clockwise. ROMs are not included. No SDRAM module is needed.
The cassette version, Tournament Pro Golf, is another board and has its own core.

## Hardware

6502 at 1.324 MHz with scrambled opcodes, 6502 at 441 kHz with two AY-3-8910, all from one
10.595 MHz crystal. A map of 128 x 32 characters that scrolls, and over it a bitmap of 256 x 256
with three planes. An MC6845 makes the sync.

Controls: left and right aim, up and down choose the club, one button for the shot.
The board has two coin slots with their own price switches (*Coin 1* = Coin A, *Coin 2* = Coin B) and a service credit.
Switch 7 of the first bank is MAME's Service 1; the program looks at it only together with *Service Mode*, where it stops at once.

## Video

The game sets the 6845 to 43 characters by 296 lines, 5.2975 MHz dots: **15.40 kHz, 52.03 Hz**.

The board turns the picture for player 2 on a cocktail table (*Cabinet* switch).

## Additional functionality over original hardware

* **Flip Screen**: exactly 180 degrees, made in the picture counters like the board's own flip
* **Frame Rate 57 Hz**: 270 lines instead of 296, for monitors that don't hold 52 Hz. The game runs 10 % faster.
  `DEFAULT_57HZ=1` as a Verilog macro in the `.qsf` makes a build that starts with it
* **Narrow Picture at 57 Hz**: 280 lines of 332 dots instead of 270 of 344. That takes nearly the same time (56.99 Hz, 15.96 kHz), so
  the speed stays the same, the picture gets 3 % narrower across the lines and starts later after the sync. For tubes that hide the texts at the right edge
* Until the ROMs are loaded and 0.8 s longer the rate is always 57 Hz
* Pause (starts and ends just after a picture) and picture position (never pushes the sync into the picture)

## Where this core differs from MAME

* **Position.** MAME draws everything one character further, so the first column of the bitmap is
  outside and a column of the map that the program never clears is inside. The program clears
  exactly columns 0 to 31 for a still screen, so the core shows those.
* **Player 2 on a cocktail table.** MAME doesn't turn the picture. The core does. The program takes 7 off
  the scroll position while the picture is turned, so the board's map must be 7 dots further then.
* **Player 2's stick** has the same directions as player 1's, seen from that side of the table. MAME swaps them.
* **Set 2.** MAME runs it with the ball in the wrong place. The program of set 2 equals that of set 1
  except for eight bytes of data at the start and six opcodes: where set 1 has `LDA abs,X` (three times), set 2 has x7 after the known
  unscrambling, and where set 1 has `BEQ` (three times) it has xB. The 6502 has no such opcodes. So the
  CPU-6 module must turn x7 into `LDA abs,X` and xB into `BEQ`, and the core does that.
* **Coins.** Coin lines are 1 when a coin goes in, and Service sets both. The program shows it: it ignores
  an interrupt with both lines at 0 as a disturbance, and has a case of its own for both at 1.
* **Sound chips**: the measured volume steps, as in MAME. A mean over 16 clocks takes out the tones of period 0 and 1, which are above hearing.

## Not known about the board

* **Frame rate.** The notes in MAME give a measured 57 Hz with 15.45 kHz. The values that the program
  writes give 15.40 kHz and 52.03 Hz. The core follows the program.
* The sound amplifier may filter the sound; no schematic was found.

There is no coin lockout output.

## Tests

`sim/build.sh` (Verilator 5) builds the simulation, `sim/mame/run.sh` plays the same inputs in MAME and in
the core and compares every bus cycle of the main CPU, all sound writes and the pictures. MAME's values of the
blanking bit and its moments of the coin interrupt are played back, so both take the same path.
`sim/mame/sound.py` compares the recordings. `sim/sync_tb.cpp` checks the sync for all picture positions and while they change.

## Sources and licences

The core is GPL-3.0-or-later.

* Memory map, colours, clocks, switches: MAME `progolf.cpp`, BSD-3-Clause, Angelo Salese and
  Roberto Zandona', with board notes by Guru
* `rtl/cpu6502.v`, `rtl/alu6502.v`: 6502, (C) Arlet Ottens, free for any use; changed here: interrupt timing, separate
  opcode input
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0; changed here: volume steps and envelope of the AY-3-8910
* `sys/`: MiSTer framework, GPL
