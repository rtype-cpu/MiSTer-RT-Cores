# Ten Spot: technical notes

Core for the arcade game Ten Spot (Thomas Automatics, 1982): one cabinet with ten games of the Galaxian type
and a second small board that lets the player pick one. Written from the Galaxian drawings (Midway parts
manual, February 1980), the ten game programs, the program of the menu board and the notes in the MAME driver
(galaxian.cpp). No drawing of the menu board is known.

**Status in MAME: "not working".** MAME runs the ten games one at a time with an invented button; the
menu board is not connected there. Here it runs its own program. How it was wired to the game board
is deduced from that program, see the table of guesses.

- Game board: Z80 at 3.072 MHz, 32 x 32 characters in 32 columns that scroll one by one, 8 objects, 8 shots, star field,
  Galaxian sound worked out from the parts on the drawing
- Menu board: Z80 at 3.072 MHz with its own 2 KB program
- 256 x 224 picture on an upright monitor turned counter-clockwise, 16.0 kHz, 60.6 Hz

ROMs are not included. The .mra file needs `tenspot.zip` as MAME names it.

## The games

0 Survival, 1 Moon Cresta, 2 Space Cruiser, 3 Mission Rescue, 4 Uniwars, 5 Batman Part 2, 6 Defend UFO,
7 King and Balloon, 8 Omega, 9 Battle of Atlantis.

## Playing

Buttons: Fire, Shield (only Batman Part 2), Start 1P, Start 2P, Coin 1, Coin 2, Next Game, Pause.

**Next Game** goes to the next game while no game is being played. The menu board takes it when the game
has been quiet for about four seconds. Its number and name are shown on the screen for some seconds.
Coins that have not been used yet go along to the next game. Each coin is one credit in either slot.
After a game is over the menu board also waits for the quiet four seconds before it takes a start button. Survival beeps for some
seconds after a coin, so there it can take longer. In Moon Cresta a player who does not shoot can be quiet for
more than four seconds: Next Game then changes the game in the middle of play.

Options of this core that the board does not have:

- **Flip Screen (added)** turns the finished picture for a monitor turned the other way.
- **Show Game Name (added)**: number and name of the game after a change. How the cabinet showed its choice is
  not known; the only photo found shows no display.
- **Fire picks next game (added)**, off by default.

## What was found out about the menu board

- PROM u1.u1, "no idea" in MAME, makes the ten games fit on one board. It turns the top two bits of
  each character and object number and the three latches 6000 to 6002 into the address of the picture
  ROMs. Its two highest inputs belong to the slot: 0 for Moon Cresta, 1 for Uniwars and all games with small
  picture ROMs, 2 for Batman Part 2, 3 for an empty slot. The menu program reads the same two lines at C000 and
  skips slots with 3. All ten games look right with it.
- Port 6000 of the menu board: bits 0 to 3 the game, bit 4 a coin pulse for the game (half a second for each
  credit), bit 6 resets the game board at a change. Port 8000: start 1, start 2, coin counter.
- Port 4000: next game, start 2, start 1, two coin switches, and a line that tells that a game is being played.
- Each game has six switches of its own, as the six on the Galaxian drawing.

## Guessed, not known from the board

| What | Here | Why |
|---|---|---|
| Line "a game is being played" | the game makes sound | It must be 1 at least once in four seconds of play and 0 while the game waits. The lamp latches cannot do it, some of the games never write them. The sound latches can |
| Coins and starts of the game board | from the menu board only | It counts the credits and sends them on as pulses, so the coin switches cannot go to both |
| Coin input of the games | coin 1 | Works in all ten games, coin 2 gives 3 or 5 credits |
| Coinage switches | one coin, one credit | Anything else would not fit the credits that the menu board counts |
| Clock and interrupt of the menu board | 3.072 MHz, vertical blanking | Its timers fit pictures |
| Coin lock, bit 7 of port 6000 | not connected | The level makes no sense: locked at the start and with 99 credits, open after a start |
| Writes to A000 to A03F | no effect | 64 bytes at each change, never read back |
| Display of the choice | text on the screen | See above |
| Up of player 2, and Shield | bits 6 and 7 of port 6000 | From the programs |
| Sync position | as on the Galaxian drawing | |

## Differences from MAME, on purpose

- The processor waits while it wants the picture memory during the picture, as on the drawing. MAME does not do that. The menu
  has a switch for it.
- The noise of explosion and shot is taken from the shift register every fourth line, as on the drawing (3.96 kHz);
  MAME takes it every second line.
- The stars are shown as in MAME: the second clock comes a third of a pixel after the first, so the picture has 768
  points on a line.

## On hardware

First run on a cabinet on 2026-12-27: all ten games come up, credits go along, Moon Cresta was played.
On 2026-12-28 Battle of Atlantis was played on a second cabinet, and Batman Part 2 was started there with a shot and the
Shield. Sound, two players and playing the other seven games have not been tried yet.

## Simulation

`sim/build.sh` needs Verilator 5 and GHDL. With `game=n` one game runs alone and its ports come from a script,
for the comparison with a MAME that can start each of the ten games (`cmp` gives the moment of the interrupt and of the
stars as in MAME). Without it the menu board runs.

## Licence

GPL-3.0-or-later. T80 by Daniel Wallner and others (BSD), framework by Alexey Melnikov and others (GPL).
