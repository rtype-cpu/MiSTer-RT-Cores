# Galaxia / Astro Wars: technical notes

Galaxia (1979) and Astro Wars (1980), two games by Zaccaria / Zelco. Galaxia is not Namco's Galaxian: it runs on other hardware.

| Game | Set | Picture |
|---|---|---|
| Galaxia (set 1) | galaxia | turned to the right (CW) |
| Galaxia (set 2) | galaxiaa | turned to the right (CW) |
| Galaxia (set 3) | galaxiab | turned to the right (CW) |
| Astro Wars (set 1) | astrowar | turned to the right (CW) |
| Astro Wars (set 2) | astrowara | turned to the right (CW) |

The .mra files are in `releases`. No game files are included; the ROM zips are the ones of MAME 0.283 or newer.

## The board

- Signetics 2650A at 1.79 MHz (14.318 MHz / 8), 10 KB of program
- Three Signetics 2636 chips for the objects and tones, one in Astro Wars
- 32 x 32 characters of 8 x 8 dots, a scrolling part in Galaxia, one missile per line, a star field
- One interrupt per screen
- A sound board (1B1131) with noise, two 555 timers and an LM3900: shot, explosion, beep, and the tone of the first 2636 in three colours

The board's output is 15.77 kHz / 50.5 Hz, 312 lines (its sync chip is a Signetics 2621, the PAL version). The core starts at 55.5 Hz, so that it is safe on CRTs that can't hold 50 Hz; choose "Original 50.5 Hz" in the menu for the board's own rate and speed.

## Controls

Left, Right, Fire, Start 1P, Start 2P, Coin A, Coin B, Pause. The players take turns; both sticks work for both.

## Added, not on the board

- Shorter Picture: sends the dots of a line 12/11 as fast, for tubes that cut the ends of the lines (the ship and the credits). Line and screen rate don't change.
- Flip Screen: turns the picture by exactly 180 degrees, for monitors mounted the other way round. The board has no such function. No frame buffer is used.
- Screen rate 55.5 Hz (the default): 284 lines instead of 312. The game runs about 10% faster than on the board.
- Pause, and H/V position for CRTs

## What is certain and what is not

- The program side and the picture are compared with MAME 0.289, see `sim`.
- **Sound.** MAME has only the tones of the 2636. The core calculates the sound board from its circuit diagram and parts list in the Astro Wars manual. Six parts have other values in the list than in the diagram; the list is used. Not in the documents: the source of the noise (the core takes the star shift register once per line) and whether Galaxia used the same board (the beep's timer is fitted, but only Galaxia uses it). No recording of a real board was compared.
- **Width of the objects in Astro Wars.** The 2636 has a clock of its own there. The core makes its dots 4/3 as wide as the others, from the clocks of 4.77 and 3.58 MHz; MAME uses 256/196 and calls it a guess.
- **Stars.** The pattern is the one of MAME, which is a guess as well.
- MAME leaves out one collision bit of Galaxia because it causes trouble on the second level. The core follows MAME.

## Simulation

`sim/build.sh` builds the simulation (Verilator 5), `sim/make_rom.py` joins the ROM files, `sim/rec.sh` records a game with a MAME patched by `sim/mame_log.py`, `sim/obj1/tb` compares the core with the recording and `sim/obj0/tb0` runs the core as it is built, `sim/obj2/tbs` plays the sounds of a recording into a .wav file.

## Sources and licences

The core is GPL-3.0-or-later (see LICENSE). The processor, the 2636 and the board are written for this core.

- `sys`: MiSTer framework, GPL
- Facts about the board: MAME, `zaccaria/galaxia.cpp`, `cpu/s2650` and `machine/s2636.cpp`, BSD-3-Clause; the Signetics manuals; the Astro Wars technical manual of Zaccaria; the diagnostic ROMs and memory map of iz8dwf/zaccaria-2650-diag
