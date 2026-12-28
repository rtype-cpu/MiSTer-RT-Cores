# Chanbara: technical notes

FPGA core for the Data East board DE-0207-0 of 1985: Chanbara. Built from the description of
the hardware in MAME's `chanbara.cpp` and the game's own program. It is a new implementation
and not a port of another core.

There is one known set, `chanbara` (Japan). The monitor is vertical, turned counterclockwise.
ROMs are not included. No SDRAM module is needed.

## Hardware

MC68B09E at 1.5 MHz, one YM2203 at 1.5 MHz, 256 x 240, 15.625 kHz / 57.44 Hz (15.616 kHz /
57.41 Hz was measured on a board). The timer of the YM2203 makes the only interrupt, and its
two ports hold the scroll position, the flip bit and the ROM bank.

## Controls

Each player has two sticks with four directions: the left one moves, the right one swings the
sword. Here the right one is four buttons or the second stick of the gamepad.
The Coin button of the first gamepad is the first coin slot, that of the second gamepad the
second one. Service has no button until one is set under "Define buttons".

## Flip Screen

The board has a flip bit. The program sets it only for player 2 on a cocktail cabinet, and no
switch turns the picture. "Flip Screen (added)" in the menu turns it by exactly 180 degrees and
is **not on the board**. Neither are Pause and the picture position.

## What is not known about the board

* **The busy flag of the YM2203.** The program reads it 5 cycles after each write. If it is set
  by then, the interrupt takes so long that the timer misses a step, and the game's music is
  15 % slower than in a recording of a board (2700 us for each interrupt against 2346 us). That
  is what MAME does. In the core the flag shows some cycles later: 2321 us. `MAME_BUSY` in
  `rtl/board.sv` brings back MAME's way.
* **Sync position**: only the rates were measured.
* **Sprites at the edge.** Sprites that leave the picture are cut off as in MAME. The board may
  show a few dots of them at the other edge.
* **Square waves.** The program never uses the ones of the YM2203, only FM. Their level is set as in
  MAME.
* **Coins**: no coin lockout or coin counter output is known.

## Differences from MAME

* The speed of the music, see above. The shorter interrupt also leaves more time for the game,
  so it drops a step less often when much is going on.
* Black to white is stretched to the full range, MAME's brightest level is 238 of 255.
* The picture is drawn with the beam. MAME draws it in one go, so pictures caught while the
  program is still writing differ.

## Tests

`sim/` has the simulation: `build.sh` (Verilator 5), `make_rom.py`, `mame.sh` (needs MAME
0.277 or later, older ones have other video timing), `test_video.py` (picture circuit on
MAME's memory), `compare_run.py` (whole games from power-on), `compare_turn.py` (flip in play),
`test_sync.sv` (sync pulses while the picture is moved).

**Play runs.** The program's random numbers use the count of interrupts and what is left on
the stack, so a play run goes its own way after a while if one interrupt comes a few cycles
earlier. To compare long play runs, both sides get the same simple random number routine at
F132 (`ROMPATCH=f132:d65f864d3dc33b35dd5e39` for MAME, the same bytes at 7132 of the image for
the simulation) and the core is built with `MAME_BUSY=1`. The core itself never does this.

**Results** (MAME 0.277, every picture from power-on, none left out)

| Run | Pictures equal | Sound writes equal |
| --- | --- | --- |
| Picture circuit on MAME's memory, both flips | 524 of 524 | |
| Demo, 41 s | 2,379 of 2,398 | all 286 |
| One player, 60 s | 3,442 of 3,498 | all 16,534 |
| Two players, cocktail, 60 s | 3,419 of 3,498 | all 3,312 for the notes |
| Player 2's turn, turned picture, 63 s | 3,571 of 3,698 | all 19,955 |
| DIP switches, 4 runs of 19 s with every value | 4,291 of 4,352 | |

The pictures that are not equal were caught while the program was writing, most differ by less
than 100 dots. The last 16 of player 2's turn differ because an input came one picture late.

Pictures and inputs are numbered from power-on. Two things have to be lined up for the long
runs: the place of the beam when the program starts (`start=15056` in the simulation), and an
input after a picture that one side has more than the other while the program loads a screen.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/mc6809`: 6809 by Greg Miller, BSD, changed to clock enables
* `rtl/jt12`, `rtl/jt49`: YM2203 by Jose Tejada, GPL-3.0, unchanged
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
