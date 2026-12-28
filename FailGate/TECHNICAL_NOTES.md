# Fail Gate: technical notes

Arcade core for Fail Gate (Success / Seibu Kaihatsu, 1991), written from the
game programs and the facts collected in MAME. No schematics or manual of the
board are known.

- Z80 at 6 MHz, sound Z80 and YM2151 at 3.58 MHz
- 256 x 224 picture on a vertical monitor, 15.31 kHz, 59.8 Hz
- Needs an SDRAM module
- ROMs are not included: put `failgate.zip` in `games/mame`

## Controls

Joystick 8-way, Shock Wave (button 1), Thrust (button 2), Start 1P, Start 2P, Coin 1, Coin 2, Service, Pause.
Two players at the same time. The Start and Coin buttons of the second pad are
those of player 2. Service adds one credit; the board has no tilt input and no
coin lockout.

## Added, not on the board

- Flip Screen: turns the picture by 180 degrees, for a monitor that is turned
  the other way. The program has code for a turned picture but no switch for it.
- Each coin press gives one short pulse. The game stops with COIN ERROR when a
  coin switch stays closed for half a second.
- Pause, and moving the picture on a CRT.

## Where it differs from MAME (0.276)

- Service credit input: in the program, missing in MAME.
- Coin switches: one setting is 1 coin 2 credits, MAME lists 1 coin 3 credits
  twice.
- Switches 2-4 to 2-7 are "unknown" in MAME. The program uses 2-4 and 2-5 for the
  energy of a pickup and 2-6 and 2-7 for how sharply enemies follow the player.
  2-2 and 2-3 set the energy at the start.
- Sprites are shown from a copy of the list, made when the program says that the
  list is complete. MAME shows the memory itself.
- Sprites with bit 7 of the attribute stick out at the left edge. MAME leaves
  them out.
- 256 lines at 15.31 kHz, 59.8 Hz instead of 60 Hz.

## Not known from the board

- The exact line rate. Two other boards of the same maker and years were measured
  at 15.37 kHz / 60 Hz and 15.26 kHz / 59.6 Hz with 256 lines. This core has
  the 6 MHz pixels with 392 per line that fit between them.
- The place of the sync pulses. They are placed to centre the picture.

## Simulation

`sim/` compares the running game with MAME (pictures, memory, register writes,
sound) and the core's own rules with a separate model of the picture.

Uses T80 (Daniel Wallner and others) and JT51 (Jose Tejada).
