# Trivia ? Whiz: technical notes

Merit CRT-200 / CRT-205 board, vertical sets: Edition 2 (6221-05, two sets of questions), Edition 3 (6221-04) and the first edition (6221-02).

Z80 at 2.5 MHz, 6845, AY-3-8912 at 1.25 MHz, 512 x 256 dots at 10 MHz: 16.23 kHz, 60.6 Hz on the board, monitor turned clockwise. ROMs are not included.

## Controls

Five buttons for each player: Answer A to E. In the betting screen A bets a quarter, C half and E everything. A coin for each player, then A to D choose the number of players. With Cabinet on Upright every pad works the same five buttons; on Cocktail pad 2 is the other side of the table.

- **Books** shows coins and games. It leaves again with any answer button. Held for two seconds on that screen it clears the RAM.
- **Service** clears the high scores.
- Coins, games and high scores are kept: the board's RAM is saved when the menu opens, as soon as the machine stands still.

## Line rate

The board makes 16.23 kHz and 60.57 pictures a second (77 x 8 dots, 268 lines). That is too fast for many 15 kHz monitors, so the core adds two characters to the dark part of every line: 15.82 kHz and 59.04 pictures a second. This is the default. The game counts pictures, so its clocks run 2.5% slower then; the pitch of the sound stays the same. Line Rate in the menu has the board's own rate too.

## Differences from MAME

- The picture turns for player 2 of a table. The character ROMs hold every character a second time, turned by 180 degrees, and port C bit 4 selects these.
- DIP 5 and 6 are the coin lockout: at 2 or at 10 credits, and on or off. MAME calls them unknown. The core refuses coins while the lockout is on.
- DIP 8 is the cocktail type: with Single Side the picture never turns. MAME calls it unknown. The first edition (6221-02) never reads this switch.
- DIP 1, MAME's Demo Sounds, does nothing in Edition 2 and 3: the only routine that reads it is never called. The first edition does use it.
- The picture is dark while the program clears the screen (port C bit 3).
- One coin press is one coin, however short or long. The program does not look at its coin switches for up to 0.7 s while a page of the title screens changes, and for up to 3.6 s in a game, so a coin in such a moment is lost on the board and in MAME. The core holds each coin until the program has read it, and up to 7 more behind it. This is an addition.
- Pause begins and ends at the bottom of a picture, and changes of position take effect between two pictures.
- The sync pulses stay in one place. The board moves them by 16 lines for a turned picture.
- Flip Screen in the menu is an addition.

The first four were found in the program and the ROMs, not measured on a board. No schematic was available.

## Simulation

`sim/build.sh <rom image>` builds it. `sim/mame.sh` with `sim/cap.lua` and `sim/tb.cpp` write the same logs, `sim/compare.py` compares them, `sim/make_scripts.py` makes the inputs.

T80 by Daniel Wallner and others, jt49 by Jose Tejada (with the volume levels and envelope steps of the AY-3-8912 added), framework by Sorgelig. License: GPL 3.
