# Lady Frog / Touche Me: technical notes

Arcade core for Lady Frog (Mondial Games, 1990) and Touche Me (maker unknown,
same board, two sets). Written from the game programs and the facts collected
in MAME; no schematics or manual of the board are known.

- Two Z80, AY-3-8910, MSM5232 and an 8 bit DAC; 18 MHz and 8 MHz crystals
- 256 x 224 picture on a vertical monitor, 15.69 kHz, 59.87 Hz
- ROMs are not included: put `ladyfrog.zip` and `toucheme.zip` in `games/mame`
- SDRAM is needed (picture ROMs)

## Controls

Joystick 4-way, Fire, Start 1P, Start 2P, Coin, Pause. The players take turns
with the same stick and button on the board; both controllers work for either
player. The board has one coin switch and no service, tilt or coin lockout.

The programs stand still for as long as the coin switch is closed. The core makes
one short pulse of each press, so a long press doesn't stop the game, and presses
in a quick row or during a pause are counted one after the other. A pause starts and
ends with a whole picture, so the game goes on exactly where it was.

The board has no flip switch. `Flip Screen (added)` in the menu turns the
picture around. The other switches are in the DIP menu.

## Where the core follows the board's programs and not MAME

- DF03 bits 0 and 1 turn the picture. Touche Me set 1 uses them for player 2
  when the cabinet switch (SW2-1) says cocktail (on). MAME ignores the bits and
  lists the switch as unknown. Bit 5 is the palette bank.
- SW1-4, SW1-6, SW2-3 to SW2-5 of Touche Me set 1 are read by the program;
  MAME lists them as unknown. SW2-4 and SW2-5 change a delay.
- The coin switch of Touche Me set 2 means 4, 2, 3 or 1 coins for one credit. MAME has
  the names of set 1 there (1 coin 4 credits, 2 coins 1 credit, 1 coin 2 credits).
- D401 bit 0 tells whether the sound processor has taken the last command
  (MAME: always yes). The sound program can read both flags at D200 (MAME: 0).
- The timer interrupt of the sound processor is 8 MHz / 65536 = 122.07 Hz, as
  on Taito boards with the same sound part (MAME: 120 Hz, a guess).
- Video memory is 2K, seen twice (C000 and C800). MAME keeps C000-C07F apart.
  Touche Me draws the first row of its maze at C048, so MAME shows a grey strip
  beside the maze that is not there on the board.
- An interrupt in Z80 mode 0 reads FF from the open bus.
- Pixels are 6 MHz (18 MHz crystal). MAME has 8 MHz, which would fill only half
  of a line; the line and picture rates are the same.
- MAME shows x and y exchanged. The real picture has one direction mirrored
  against that, so the monitor is turned 90 degrees clockwise.

## Not known from the board

- The place of the sync pulses. They are placed to centre the 256 x 224 picture.
- The levels of the three sound sources against each other.
- What the volume writes to port A of the AY-3-8910 and to C800 and CA00 do. No
  volume chip is seen on the board, they do nothing here.

- Whether a sprite at line FF shows one line of dots at the edge of the picture
  (the game parks unused ones there). As in MAME it does not here.

## Simulation

`sim/` compares the board with MAME: pictures, memory, register writes, sound.
`chk_tb` (random pauses and coins), `move_tb` (sync while the position changes) and
`emu_tb` (the whole core with an SDRAM model, random resets) check what MAME can't show.

Uses T80 (Daniel Wallner and others) and JT49 (Jose Tejada). JT49 is changed: the
measured levels of an AY-3-8910, and a write to register 13 restarts the envelope's
counter, as in the chip.
