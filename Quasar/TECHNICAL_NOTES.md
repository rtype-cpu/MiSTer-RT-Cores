# Quasar: technical notes

Quasar (1980) by Zaccaria / Zelco.

| Game | Set | Picture |
|---|---|---|
| Quasar (set 1) | quasar | turned to the right (CW) |
| Quasar (set 2) | quasara | turned to the right (CW) |

The .mra files are in `releases`. No game files are included; the ROM zip is the one of MAME.

## The board

- Signetics 2650A at 1.79 MHz (14.318 MHz / 8), 15 KB of program
- Three Signetics 2636 chips for the objects, the tone of the first one is used
- 32 x 32 characters of 8 x 8 dots, one shell per line, coloured effects behind both
- One interrupt per screen
- A sound board with an 8035 at 6 MHz, an LM1408 converter and a 555 timer

The output is 15.77 kHz / 50.5 Hz, 312 lines, as on the board (its sync chip is a Signetics 2621, the PAL version).

## Controls

Stick, Fire, Forward (thrust in the second phase), Start 1P, Start 2P, Coin A, Coin B, Pause, Service, Tilt. The players take turns. With the switch "Cabinet" at Upright both sticks work for both, with Cocktail each player has a stick.

## Added, not on the board

- Flip Screen: turns the picture by exactly 180 degrees, for monitors mounted the other way round. The board has no such function. No frame buffer is used.
- Screen rate 55.5 Hz: 284 lines instead of 312, for CRTs that can't hold 50 Hz. The game runs about 10% faster. While the game loads the rate is always 55.5 Hz.
- Game speed "As MAME": the processor's blanking lasts 55 lines.
- Shorter Picture: sends the dots of a line 12/11 as fast, for tubes that cut the end of the lines (the three scores at the bottom end up about 19 dots higher). Off at first. Line rate, screen rate and the speed of the game don't change.
- Pause (it starts and ends after a complete screen, the game goes on exactly where it was), and H/V position for CRTs

## Where the core follows the circuit diagram and not MAME

The diagrams are in the original manual. MAME 0.289 differs in these points; with `mame_rules` set, which only the simulation does, the core behaves like MAME.

- A shell is one dot, and behind the characters. MAME paints 2 x 2 dots over them.
- Any dot of a character counts for a collision. MAME counts those of colour 0 only.
- The blanking lasts 65 lines (4.12 ms). The program does some of its work only during the blanking, so parts of the game run faster than in MAME, which uses 3.5 ms: the beam of phase 3 by about a quarter. MAME's value was chosen by comparing with a video of a board. The menu item "Game speed" has both.
- The picture has 236 x 247 dots. MAME shows 232 x 240 of them.
- The 555 on the sound board makes the sound of the enemy's shot. MAME doesn't have it.
- Only the tone of the first 2636 goes to the amplifier. MAME plays those of all three.

## What is certain and what is not

- The program side and the picture are compared with MAME, see `sim`.
- The sound comes from calculated circuits, with the part values of the diagram. No recording of a real board was compared.
- The brightness of the effects is that of MAME (20, 40 and 60%). The resistors in the diagram give about 33, 45 and 65%.
- "Count enable", bit 7 of the second input port, is wired to 0 in the diagram of the cabinet.

## Simulation

`sim/build.sh` builds the simulation (Verilator 5), `sim/make_rom.py` joins the ROM files, `sim/rec.sh` records a game with a MAME patched by `sim/mame_log.py`, `sim/obj1/tb` compares the core with the recording, `sim/obj0/tb0` runs the core as it is built, `sim/obj2/tbs` plays the sounds of a recording into a .wav file, `sim/obj4/tbp` tests the pause at random moments and every picture position.

## Sources and licences

The core is GPL-3.0-or-later (see LICENSE). The two processors, the 2636 and the board are written for this core.

- `sys`: MiSTer framework, GPL
- Facts about the board: the original manual with its circuit diagrams; MAME, `zaccaria/quasar.cpp`, `cpu/s2650`, `cpu/mcs48` and `machine/s2636.cpp`, BSD-3-Clause; the manuals of Signetics and Intel
