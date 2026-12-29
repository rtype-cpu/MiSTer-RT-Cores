# Sky Army: technical notes

Arcade core for Sky Army (Shoei, 1982), written from the game program and the
facts collected in MAME. No schematics of the board are known.

- Z80 at 3.072 MHz, two AY-3-8910 at 1.536 MHz
- 256 x 240 picture on a vertical monitor, 16.0 kHz, 60.6 Hz
- ROMs are not included: put `skyarmy.zip` in `games/mame`

## Controls

Joystick 8-way, Fire, Bomb, Start 1P, Start 2P, Coin, Pause. The players take
turns; both controllers work for either player. The board has one coin switch
and no service or tilt input.

The switches (lives, bonus life, coinage, flip screen, cabinet) are in the DIP
menu. Flip Screen is a switch of the original board.

## Picture position

The picture fills all 240 lines. On a vertical monitor these lines run from side
to side, so a tube that does not show the outer lines loses the last digit of
SCREEN and CREDIT at the right. V Position in the CRT Position menu brings it
in, and takes as much away at the left: try higher values with Flip Screen off,
lower (negative) ones with Flip Screen on. H Position moves the picture up and
down as the player sees it.

## Not known from the board

- The exact place of the sync pulses. They are placed to centre the picture.
- What output 7 of the latch at A000 does. The program sets it to 0 while it
  plays the sound. It is not connected here.
- The sound clock. The note table of the program is the one for 1.79 MHz from
  the data sheet of the AY-3-8910; the 1.536 MHz here plays everything 2.6
  semitones lower than that table is meant to sound.
- What happens to sprites that cross the edge of the picture. As in MAME they
  do not come back at the other side.

## Simulation

`sim/` compares the board with MAME: pictures, memory, register writes, sound.

Uses T80 (Daniel Wallner and others) and JT49 (Jose Tejada).
