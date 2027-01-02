# Sky Fox / Exerizer: technical notes

FPGA core for the Jaleco boards ER-8736 / ER-8737 of 1987: Sky Fox, in Japan Exerizer.
Built from the description of the hardware in MAME's `skyfox.cpp` and the games' own
programs. It is a new implementation and not a port of another core.

| Game | Set |
| --- | --- |
| Sky Fox | skyfox |
| Exerizer (Japan) | exerizer |
| Exerizer (bootleg) | exerizerb |

The monitor is vertical, turned clockwise. ROMs are not included. An SDRAM module is needed.

## Hardware

Main Z80 4 MHz, sound Z80 and two YM2203 1.79 MHz. 256 sprites of 8, 16 or 32 dots with
256 colours, 4096 stars from a ROM, 320 x 224.

## Flip Screen

A DIP switch, as on the board. The board turns the sprites. The star pictures stay as they
are, and the program turns the direction in which they move.

Added, not on the board: Pause and picture position.

## What is not known about the board

* **Picture timing.** 62.65 Hz was measured on a board. The core makes 62.67 Hz and
  15.98 kHz with 448 dots x 255 lines at 7.159 MHz (14.31818 MHz crystal / 2). These counts
  and this dot clock are a guess that fits the measurement.
* **The blanking bit** (E002 bit 0). The program waits for the bit to go to 0 and then to 1,
  copies the sprites (E00F) and sets the star control (E008). In MAME the bit is 0 in the
  blanking, so all this happens as the picture starts, and MAME has a note that this looks
  wrong. In the core it is 1 in the blanking, so the copy is done while nothing is shown.
  The speed of the game is the same.
* **The copy.** The board has 8 KB of RAM for the program and 2 KB on the video board. The
  core takes it that E00F copies sprites and star positions there. The time the copy takes
  from the processor is not known and left out.
* **Sprites per line.** The core draws all 256 if it must.
* **Sound balance:** the square waves are about 10 dB weaker against FM than in MAME. That follows the schematics
  of two related Jaleco boards with the YM2203, Argus (1986) and Psychic 5 (1987). Sky Fox writes its square waves
  louder against its own FM than three other Jaleco games do, which fits but is no proof. Its own amplifier is not known.

## Differences from MAME

* Black to white is stretched to the full range, MAME's brightest level is 204 of 255.
* The music sometimes plays on where MAME's stops, or the other way round. This is the program:
  it holds a command for 11 to 14 ms, and the sound program looks only once per step of the
  tune, every 15 to 18 ms, so it misses some. MAME does it too: with the start of the game moved by 0 to 23
  pictures it missed the same command 8 times of 24. Then its notes are those of the core.
* The picture turned by the DIP: MAME does not draw the part of a sprite that comes in again
  at the other edge. The unturned picture has it, so the core shows it in both.

## Tests

`sim/` has the simulation: `build.sh` (Verilator 5 and GHDL), `make_rom.py`, `mame.sh`,
`test_video.py` (picture circuit on MAME's memory), `compare_run.py` (whole games),
`compare_sound.py` (recordings), `run_all.sh` (all of it for a list of games and scripts).

`test_position.cpp` changes H and V Position at random moments (0 of 3,526 changes spoil a sync
pulse), and `obj/tb ... pauses=<seed>` switches Pause at random moments: the game goes on
exactly as without it.

The board has no coin lockout: with 24 coins in a row the program changes no output for it.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt12`, `rtl/jt49`: YM2203 by Jose Tejada, GPL-3.0, unchanged
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
