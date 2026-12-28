# Joinem / Uncle Poo / Super Triv / Lover Boy: technical notes

Own core for four games on the board that came out of Jack the Giantkiller:

| Game | Maker | Picture |
|---|---|---|
| Joinem | Global Corporation, 1983 | vertical, clockwise |
| Uncle Poo | Diatec, 1983 | vertical, clockwise, 240 lines |
| Lover Boy | G.T Enterprise, 1983 | vertical, clockwise. **Adults only** |
| Super Triv (English and French questions) | Nova du Canada, 1985 | vertical, anticlockwise |

15.625 kHz, 59.19 Hz, 256 x 224 (Uncle Poo 256 x 240).

## Controls

| | Joinem, Uncle Poo | Lover Boy | Super Triv |
|---|---|---|---|
| Move | stick, 8 ways | stick | - |
| Buttons | Joinem: 1, 2, only its test mode reads them. Uncle Poo: 1 shoots, 2 held changes his speed. MAME has neither | 1 | answers 1 to 4 |
| Start | 1P, 2P | 1P, 2P | 1P, 2P: the same as answer 1 of player 1 and of player 2 |
| Coins | slot 1, slot 2 | slot 1; the program never looks at slot 2 | one slot |

Players take turns, in Super Triv both play at once. With the cabinet switch on Cocktail the second player has the second controller,
otherwise both controllers work for both. In Super Triv each player always has an own controller. Each press of a coin button, short or long, is one coin of
0.1 s. None of the four games has a service coin, a tilt input or a coin lockout.

The menu has the switches of the board, the position of the picture and "Flip Screen (added)": the
picture then leaves the core turned by 180 degrees. The board itself can also turn the picture, but
only the program does that, for the second player of a cocktail cabinet.

Which setting a turned monitor needs, the same core file for all:

| Game | Monitor turned clockwise | Monitor turned counterclockwise |
|---|---|---|
| Joinem, Uncle Poo, Lover Boy | Off (default) | On |
| Super Triv | On | Off (default) |

Pause and the open menu stop the game between two pictures, so it goes on exactly as without the pause.

## How the board works here

The clocks, the sync, the sound half and the wait of the processor come from the schematic in the
manual of Jack the Giantkiller. Different from MAME 0.276:

* Sound processor, sound chip and timer run on one line of 1.5 MHz. MAME gives the processor 3 MHz.
* The timer that the sound programs read has three open bits, which read 1. Joinem and Uncle Poo wait for
  the value F6, which this wiring gives 293 times a second. MAME reads 0 there and uses another timer.
* Super Triv takes bit 4 of port A of the sound chip for its timer. MAME gives it a bit of the sound command,
  so notes hang there for seconds. Here they end. Which timer line the board has on this bit is worked out from
  the tunes (293 Hz), there is no schematic of the changed board.
* A write to 6000-6FFF switches filter capacitors to the three outputs of the sound chip. MAME ignores it.
* Joinem, Uncle Poo and Lover Boy: the interrupt that sets the speed of the game is four for each picture,
  236.7 Hz. Nobody has a schematic of this later board, MAME guesses 250 Hz.
* Super Triv: the processor waits when it uses the characters outside of the blanking, as on the
  schematic of Jack.

Taken from MAME because nothing better is known: the scrambling of the Super Triv program, the map of its
question board, and Lover Boy's two changed bytes. That board has an unknown protection; the .mra changes
the two bytes at 0012 as MAME does.

`pr3.5f` of Super Triv is known to be a bad dump.

## ROMs

Not included. The .mra files use `joinem.zip`, `unclepoo.zip`, `loverboy.zip`, `striv.zip` and `strivf.zip`
of MAME 0.276. Changes to the .mra files go into `mra/make_mra.py`.

## Simulation

`sim/build.sh` needs Verilator 5 and GHDL 4. The test compares every write to the board, both memories and
every picture with a run of MAME (`sim/run_mame.sh`).

## Licence

GPL-3.0-or-later. T80 by Daniel Wallner and others, `sys` by Sorgelig, sound chip from our own earlier core.
