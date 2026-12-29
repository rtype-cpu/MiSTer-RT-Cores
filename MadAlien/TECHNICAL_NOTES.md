# Mad Alien: technical notes

Data East's Mad Alien (1980): `madalien`, `madaliena` and `madalienb`. Vertical, 256 x 256 at 15.77 kHz and
54.74 Hz. No SDRAM needed. ROMs are not included.

## The board

- Main 6502 at 1.324 MHz (10.595 MHz / 8), sound 6502 at 500 kHz and AY-3-8910 at 1 MHz from an own 4 MHz crystal.
- 6845 with the values the game writes: 336 dots x 288 lines.
- Characters in RAM, roadside pictures with two movable edges, a tunnel map and a headlight.
- Sound: the three channels go straight or through two band filters to the mixing point, two motors are made of
  555 timers, counters and resistors.

Written from the schematics in the operator's manual (motherboard, DSP-1, ROM I/O, back controller, sound). The CPU
board's own schematic was not found, so its part follows MAME and the game's program.

## Controls

Stick, Missile, Start 1P, Start 2P, Coin, Service, Pause. The coin and the service switch do the same on this board. As in the
upright cabinet, one stick works for both players; with the switch "Cabinet: Cocktail" player 2 uses the second one.
Coins are counted by the switch itself and the board has no output that could lock them out.

## Added, not on the board

- **Flip Screen** in the menu turns the picture by 180 degrees at any time. The board turns it only for player 2 at a
  cocktail table.
- **Shorter Picture**: 6% or 12% shorter along the lines, for tubes that don't show all 256 dots. The same dots come a little faster,
  one line later; the line and picture rates stay.
- **Picture Rate**: 59.5 Hz in place of the board's 54.7 Hz, for monitors that don't take that: 268 lines of 332 dots at 15.96 kHz
  instead of 288 of 336 at 15.77 kHz. The game counts pictures, so it and the tempo of its sounds run 8.8% faster; the pitch stays.
  Only 12 lines are dark in place of 32, so a CRT can hide some lines at the side where the picture begins.
- **CRT Position**, 4 dots a step along the lines (H) and 1 line a step (V), taken over once a picture away from both syncs, and **Pause**, which stops the board for whole pictures, so that
  the program doesn't notice it.
- A coin press lasts at least 50 ms for the board, and one that comes during a pause counts afterwards.

## Where it differs from MAME on purpose

| | Core | MAME | Source |
|---|---|---|---|
| Frame bit at 9001 | vertical sync | blanking | only frame signal wired to the CPU board. With it the game moves the road within the blanking, with MAME's it does so in the first picture lines |
| Vertical sync | 2 lines, as written to the 6845 | 16 lines | the schematic names an SY6545/HD46505, whose width is programmable |
| Motor, first resistors | counter outputs QA, QC, QD | QA, QB, and silence for 12 of the 16 counts | schematic; MAME's table has only 4 entries |
| Motor, second path | C24 is loaded by the mixing point, R63 counted once | not loaded, counted twice | schematic |
| Volume of the direct channels | all three the same | the second 0.7 times (siren, music), the third 0.2 times (beeps) as loud | MAME multiplies the switches' 270 ohm by the weight of the port bit |
| Explosions | filters get the sound chip's voltage | 2 times (player) and 32 times (enemy) as much | MAME multiplies by the weight of the port bit |

The monitor's sync is 8 lines long, about the 0.5 ms of the 74121 on the I/O board.
Not certain: R64 (1.5K read, 1.8K possible) and the enemy motor's 100K (160K or 180K possible).

## Tests

`sim/build.sh` builds the simulation with Verilator 5, `sim/mame/list.sh` plays the same games in MAME and in the
simulation and compares every bus cycle of the main CPU, all writes, and pictures. The values of 9001 bit 7, the moments of
the coins and the sound latches come from MAME's log, so that both take the same path. `mix=1` switches the sound to
MAME's circuit, to check everything else in it.

`sim/check.cpp` tests what MAME can't show: 1000 random changes of the CRT position and the shorter picture, the dots of the shorter picture, 100 random pauses, coin presses of 0.02 to
2 seconds.

Results against MAME 0.276 (19 minutes of game in 19 runs, all three versions, one and two players, every switch value):
every bus cycle equal in the 17 runs that follow MAME's log, 1,157 of 1,157 pictures equal where both stand still for the
picture, every write to the sound chip within 1 ms. With MAME's sound circuit the loudness is a constant 2.2 dB apart
(0.3 dB more or less), apart from the overdriven explosions.

## Sources and licences

GPL-3.0-or-later. Checked against MAME's madalien.cpp (Norbert Kehrer, GPL-2.0-or-later) and madalien_a.cpp (Derrick
Renaud, BSD-3-Clause). 6502 by Arlet Ottens, JT49 by Jose Tejada (GPL-3.0), MiSTer framework by Sorgelig (GPL).
Levels of the AY-3-8910: Matthew Westcott's public domain measurement.
