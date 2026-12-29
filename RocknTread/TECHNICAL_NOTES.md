# Rock'n Tread / Rock'n 2 / 3 / 4: technical notes

A core for Jaleco's Rock'n Tread board (VJ-98344, 1999-2000).

| Game | Set |
| --- | --- |
| Rock'n Tread (Japan) | rockn |
| Rock'n Tread (Japan, alternate) | rockna |
| Rock'n Tread 2 (Japan) | rockn2 |
| Rock'n 3 (Japan) | rockn3 |
| Rock'n 4 (Japan, prototype) | rockn4 |

From power-on through the demo and into a song (63 s, buttons pressed), all five
sets write the same values in the same order as MAME 0.276 to the sound chip,
palette, scroll and rotation registers. With MAME's picture counter set to the
core's (it picks the colours of small effects), the pictures match or are
explained by the sprite frame, a sprite list copied while the game writes it, or
an input or counter read one frame apart. Not explained: 1 frame in Rock'n 4's
demo and 13 of 1398 in Rock'n 3's song (one small object after a button press).

Addresses with nothing behind them read 0, as in MAME. The I/O check in the
test menu of Rock'n Tread (rockn, rockna) needs that: it prints a text from
1280D0, where nothing is, until it finds a 0. With FFFF the game wrote over its
own memory and stopped. What the real board gives there is not known.

Builds and `.mra` files for Downloader and update_all:
[MiSTer-RT-Cores-DB](https://github.com/rtype-cpu/MiSTer-RT-Cores-DB).

## Video

320x224, 15.625 kHz, 59.4 Hz, for a monitor turned on its side (MAME
ROT270). The timing generator only accepts sizes that give a 15 kHz picture.

- **Orientation (HDMI)** turns the picture for a normal screen. It does not
  touch the analog output.
- **Flip Screen (added)** turns the finished picture 180 degrees on every
  output. The original board does not have this one, it is an addition for
  cabinets whose monitor is turned the other way.
- **H Position (added)** moves the picture along the scan line, 12 dots at
  most each way, by moving the horizontal sync. 0 is the board's own timing.
  Plus is down on a clockwise monitor. Line length and picture are unchanged.
  A 320-dot line is a little longer than many arcade tubes show, so moving it
  uncovers one end and hides more of the other.
- **Shorter Picture (added)** sends the same 320 dots in 6, 12 or 16 % less
  time, for tubes that hide the ends of the line: 7.5, 7 or 6 2/3 clocks of
  48 MHz a dot in place of 8, around the same middle. Every line is stored and
  sent one line later. Line length, horizontal sync and number of lines stay as
  they are, and the game does not notice. It works with Flip Screen and H
  Position, is off by default, and does nothing while the scandoubler is in use.

## Controls

Two buttons, four directions, start, two coin slots, service, test and pause.
Coin 2 has no default button. Both controllers do the same, the board has one
set of controls. Keyboard: arrows, Ctrl, Alt, 1 start, 5 coin, 6 coin 2,
9 service, F2 test, P pause.

**Pause (added)** stops the game as the vertical blanking begins and lets it go on at
the same point of a later picture: 68000, interrupts, the controller's timer
and the sound chip stand still together, so music and notes stay in step. The
picture and its syncs run on. Every reset ends the pause.

The 16 DIP switches are in the menu under their numbers. Switch 1-8 skips the
start-up tests. In Rock'n Tread 2 switch 1-1 looks for a board that links
cabinets (A60000); the core answers that there is none.

## Settings and scores

The board's battery memory is saved in the MiSTer's nvram folder when the
menu is opened, or with "Save settings now". The file has the layout of
MAME's nvram file.

## Memory

An SDRAM module of any size holds the program and graphics (10 MB). The
samples, up to 88 MB, are in DDR3.

## Building

Quartus 17.0, project RocknTread.qpf. `mra/make_mra.py` writes the .mra files.

## Simulation

Verilator 5, in `sim/`:

| Test | What it checks |
| --- | --- |
| build_video.sh, tb_video rand | layers, sprites and priorities against a separate model |
| tb_video cap | the same with memory captured from MAME (cap.lua) against MAME's picture |
| build_hpos.sh, tb_hpos | H Position: only the horizontal sync moves, 0 is the plain timing |
| build_hstep.sh, tb_hstep | H Position changed while the game runs, every value to every other: no sync lost, doubled or cut, also in MiSTer's composite sync |
| build_short.sh, tb_short | Shorter Picture beside a machine without it, through MiSTer's video output: the same dots at every size with both flips and five positions, the horizontal sync the same on every clock, also while the option, H Position and Pause change |
| build_ymz.sh, tb_ymz | the YMZ280B against a separate model |
| build_mem.sh, tb_mem | the SDRAM side with a chip model that follows the mode register (single word writes) |
| build_ddr.sh, tb_ddr | the DDR3 port shared by samples and HDMI rotation |
| build_inputs.sh, tb_inputs | every controller button and key, up to the word the 68000 reads, against MAME's input list |
| build_board.sh, selftest/run.sh | the whole board with a small 68000 test program |
| make_rom.py, tb_board, compare_frames.py | the whole board with the games' ROMs against MAME |
| build_full.sh, tb_full | the same with the real SDRAM side; also logs register writes, sound and saved settings |
| tb_full with PAUSE=, compare_pause.py | a run with pauses at random clocks against the same run without: pictures, register writes and their times, memory, sound |
| build_check.sh, tb_full | the same with block RAMs that give garbage when an address is read and written in one clock, and random SDRAM waits; every word the 68000 takes, every cache line, tile and sprite is compared with the ROM. INJECT=address makes one word wrong, to see the check fail |

## Sources and licence

GPL-3.0-or-later, see LICENSE.

- Board description: MAME's `jaleco/tetrisp2.cpp`, `jaleco_ms32_sysctrl.cpp`,
  `ms32_sprite.cpp` (Luca Elia, David Haywood, Angelo Salese and others) and
  `ymz280b.cpp` (Aaron Giles), BSD-3-Clause
- 68000: fx68k by Jorge Cwik, GPL-3.0, from jotego/fx68k 3f00371
- SDRAM controller: after Sorgelig's sdram.v, GPL-3.0-or-later, the version
  of Arcade-JalecoMS32_MiSTer by Paul Priest, 6e0b0a4. The priority mixer
  and the SDRAM timing constraints follow that core too.
- `sys/`: MiSTer framework (MiSTer-devel/Template_MiSTer d6324f2)
