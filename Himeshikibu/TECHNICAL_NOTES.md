# Himeshikibu / Android: technical notes

FPGA core for the Nasco / Hi-Soft board MK-P101 / MK-P102 (with ET-P103A for Himeshikibu).
Built from the description of the hardware in MAME's `himesiki.cpp` and the games' own
programs. It is a new implementation and not a port of another core.

| Game | Set |
| --- | --- |
| Himeshikibu (Japan), Hi-Soft 1989 | himesiki |
| Android (prototype, later build), Nasco 1987 | androidp |
| Android (prototype, early build), Nasco | androidpo |

The monitor is vertical, turned clockwise. ROMs are not included. An SDRAM module is needed.

## Hardware

Main Z80 8 MHz, sound Z80 4 MHz, YM2203 2 MHz. One background of 64 x 32 tiles, 64 sprites
of 16 x 16 dots, 24 more of 32 x 32 on the third board (Himeshikibu only), 1024 colours,
256 x 192.

## Flip Screen

* Himeshikibu has a DIP switch for it, as on the board.
* Android has no such switch. The menu's "Flip Screen (added)" turns the finished picture of
  any of the games. **This is an addition, the board can't do it.**

Also added: Pause and picture position. A pause begins and ends at the end of a picture. New
positions are taken over in the middle of a picture, so no sync pulse is cut.

## Controls and switches

The Coin button of pad 1 is coin 1, that of pad 2 is coin 2. Service gives a credit too.
Added: each press reaches the program for at least 3 pictures, and up to 7 presses made in a
pause are given to it afterwards.

MAME calls switch 1-2 of Android (later build) "Unknown". The program picks one of two
tables of the enemies' numbers with it, so it is probably the difficulty.

## What is not known about the board

* **Picture timing.** The video board has a 12 MHz crystal. The core uses 6 MHz dots, 384 dots
  and 264 lines, the usual counts for it: 15.625 kHz and 59.19 Hz. MAME has 60 Hz as a guess.
* **Processor speed.** The main Z80 is a 6 MHz part next to an 8 MHz crystal. MAME uses
  8 MHz, because Android skips many pictures at 6 MHz. So does the core.
* **When the board reads the sprites.** The core reads them line by line, one line ahead.
* **Sprites per line.** The core draws all 88 if it must.
* **An all-zero sprite** is not shown, as in MAME, which isn't sure about it either.
* **Memory that isn't there.** Android's sound program reads C629 and F75E-F7DE, where the board
  has no memory. As in MAME the core gives 00. Bit 7 of the answer decides if one extra key-on is
  sent at the end of a note.
* **Sound balance** of the square waves and FM follows MAME.

## Not faults of the core

* Android (early build): a tune can stay silent now and then. It depends on the moment of the stop command before it; the
  sound program itself does that, about 3 times in 1,000.
* Android: some notes are wrong. The sound program's NMI doesn't save a register.

## Tests

`sim/` has the simulation: `build.sh` (Verilator 5 and GHDL), `make_rom.py`, `mame.sh`,
`test_video.py` (picture circuit on MAME's memory), `compare_run.py` (whole games),
`long_play.py` and `long_check.py` (runs of 10 minutes), `mid_picture.py` (pictures that the program changed while they were being drawn, line by line).

Himeshikibu shuffles its cards with the Z80's refresh register, so each start deals others. For a
comparison MAME gets the core's numbers (FORCE in `cap.lua`).

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt12`, `rtl/jt49`: YM2203 by Jose Tejada, GPL-3.0, unchanged
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
