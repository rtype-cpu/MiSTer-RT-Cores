# Submarine: technical notes

Core for the arcade game Submarine (Sigma Enterprises, 1985), boards F-020 and F-021.
Written from the behaviour of the game program and the notes in the MAME driver (sub.cpp).
No schematics are known.

- Main processor Z80 at 3.072 MHz, sound processor Z80A at 4 MHz, two AY-3-8910 at 2 MHz
- 256 x 224 picture on an upright monitor turned counter-clockwise, 16.0 kHz, 60.6 Hz
- The Flip Screen DIP switch turns the picture for a monitor turned the other way

ROMs are not included. The .mra file needs `sub.zip` as MAME names it.

## Controls

Torpedo, Bomb, Start 1P, Start 2P, Coin, Coin 2, Pause. Either controller works for either player.
The board has no service, tilt or coin lockout.

## Where the core differs from MAME 0.276

| | MAME | here | why |
|---|---|---|---|
| Second coin slot | not connected | Coin 2 | the program counts coins on bit 7 of F040 (008D) |
| Extra submarines | four unknown switches | First Extra Sub 20000 to 50000 (switches 1-3 and 1-4), Next Extra Sub 40000 to 70000 points later (1-1 and 1-2) | tables 15E5 and 15ED of the program. From 100000 points on the program gives one at every full 100000 only. |
| Sprite lines | first line E0 - Y | E1 - Y, for the last five sprites E0 - Y | the program corrects the last five by one line (0402), and the flipped picture only is the exact opposite of the normal one with E1. In MAME five bricks of the title are one line off. |
| Sprites at the screen edge | vanish | leave smoothly | 8 bit counters |
| Flipped sprites | 1 pixel off | exact | as above |
| Score area | 33 pixels | 32 pixels | whole columns |
| Sound pitch | AY at 1.536 MHz | 2 MHz | the note table is in tune (A4 = 440 Hz) at 2 MHz, and the board has a 16 MHz crystal |
| Picture rate | 60 Hz | 60.6 Hz | 18.432 MHz / 3 / 384 / 264, not measured on a board |

The program never uses switches 2-3, 2-4 and 2-8.

Not known: what port B of the second AY-3-8910 controls (the program sets bits 0 to 2 with some
effects; MAME ignores it too), the resistors at the outputs of the AY-3-8910 (the levels are those for 1 kOhm,
as in MAME, and the channels are added linearly), the main processor clock, the order of the sprites, the sync position.

## Simulation

`sim/build.sh` needs Verilator 5 and GHDL. `sim/mame_frames.lua` records the same things in MAME, and
`sim/compare.py` compares them. The input `mame` gives the board the clocks, frame length and sprite
positions of MAME for that; it is 0 in the core.

## Licence

GPL-3.0-or-later. T80 by Daniel Wallner and others (BSD), JT49 by Jose Tejada (GPL-3) with
the measured volume levels of the AY-3-8910 added,
framework by Alexey Melnikov and others (GPL).
