# Field Combat: technical notes

Arcade core for Field Combat (Jaleco, 1985), written from the game program and
the facts collected in MAME. No schematics of the board are known.

- Two Z80 at 3.328 MHz, three YM2149 at 1.664 MHz
- 320 x 224 picture on a vertical monitor, 15.661 kHz, 58.00 Hz (default) or the board's 14.857 kHz, 58.04 Hz
- ROMs are not included: put `fcombat.zip` in `games/mame`

## Controls

Joystick 8-way, Fire, Army, Start 1P, Start 2P, Coin, Pause. The players take
turns; both controllers work for either player. The board has one coin switch
and no second slot, coin lockout, service or tilt input.

The switches (lives, bonus life, difficulty, cabinet, coinage) are in the DIP
menu. The board has no switch that turns the picture: Flip Screen in the menu
is an addition.

## Line rate

The board makes 14.857 kHz, which is too low for some 15 kHz monitors. The default of
this core is therefore not the board's timing: lines are 425 instead of 448 pixels long
and 14 empty lines are added below the picture, which gives 15.661 kHz. A picture takes
114750 instead of 114688 pixels, so the game runs 0.05 % slower than the board, about
two seconds in an hour. Pitch and processor speed do not change. "14.9 kHz (board)" in the
menu is the original timing. A change of this setting, the position or the picture length is
taken over two lines after the picture, so no sync pulse is ever cut or doubled.

## Shorter Picture

An addition in *CRT Position*, off by default, for tubes that hide the ends of a line, which are
the top and bottom of this game. The 320 pixels are sent in 15/16 (6%) or 7/8 (12%) of their
time, in the middle of their old place. Both rates and the sync pulses stay, and the game does
not notice. The picture comes one line later from a small buffer, and so does its sync.

## Different from MAME

- The unmarked chip at E400 / EE00. MAME always answers FF. The program accepts
  ten values, and these are the segments of the digits 0 to 9: the chip is a
  counter that drives a display. The program sends it 4096 pulses at a time and,
  as soon as nine scores are in the list, waits for another answer than the one
  it got at power on. With MAME's answer it waits forever and the game stands
  still at the title. Here the chip counts, and the game goes on. The number it
  starts with and the use of its second input are not known; the program can not
  tell.
- A coin counts when the switch closes. MAME counts it when the switch opens.
- Switches 6 and 7 of the first block are called Difficulty in MAME. The program never
  looks at them: a game runs exactly the same with all four values. They are in the menu
  with the note "no effect".
- The terrain map is used with the same 13 bit position as the background map.

## Not known from the board

- The exact place of the sync pulses. They are placed to centre the picture.
- Whether the background is 8 pixels from the characters, as in MAME, or 7. The
  program moves it by 14 pixels when the picture turns for player 2, which is 2 x 7.
- What happens to sprites that cross the edge of the picture. As in MAME they do
  not come back at the other side. The game does not do it in any test.

## Simulation

`sim/` compares the board with MAME: pictures, memory, register writes, sound.
`sync_tb.cpp` checks the sync pulses at every position, `psg_tb.cpp` the sound chips alone.

Uses T80 (Daniel Wallner and others) and JT49 (Jose Tejada). JT49 was changed in December 2026:
COMP = 7 has the output levels measured on a YM2149, and a fixed volume n is step 2n + 1.
