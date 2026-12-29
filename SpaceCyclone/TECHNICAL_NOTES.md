# Space Cyclone: technical notes

FPGA core for the arcade game Space Cyclone (Taito, 1980), set `scyclone`.
It is a new implementation, built from the description of the hardware in MAME's
`scyclone.cpp` and from the game's own program. ROMs are not included.

The monitor is vertical, turned counterclockwise. 2-way stick and one button. Two players take turns.

## Hardware

* Z80 at 2.5 MHz for the game, MB14241 shifter
* 256 x 224 dots: a bitmap of three planes, one sprite of 32 x 32 dots, moving and blinking stars
* a flag that tells the program when the sprite touches a white dot
* Z80 at 2.5 MHz, a DAC for the music, an HC-55516 (or similar) for the speech, two SN76477
* 15.605 kHz and 59.56 Hz

## Added, not on the original board

* **Flip Screen**: no switch on the board turns the picture for player 1
* Pause (whole pictures, so the game loses nothing), picture position
* **Shorter Picture**: sends the dots of a line in 15/16 (6%) or 7/8 (12%) of the time, for tubes that
  cut the ends. Off gives the timing of the board. The line and picture rates are the same in all three

## Where the core differs from MAME, and why

* **Player 2 at a table cabinet.** The program sets bit 3 of port 03 while player 2 plays,
  with any cabinet. MAME ignores the bit. The core turns the picture when it is set and the
  Cabinet switch is on Cocktail, as other Taito boards do.
* **Coin lockout.** The program sets bit 1 of port 03 from 9 credits on. The core blocks
  the coin input then. MAME does not.
* **Collision flag.** MAME looks for a collision once, on the finished picture. The core
  collects it while the picture is drawn and hands it over at the end.
* **Picture rate.** MAME uses 60 Hz as a placeholder. The core divides the 9.987 MHz crystal
  as Taito's 8080 boards do: 320 dots x 262 lines at 4.9935 MHz.
* **Shots, explosions and the saucer have a sound.** Port 0E switches the two SN76477. High half:
  F a shot flies, D the ship explodes. Low half: 5 the saucer flies, 7 it is hit, D another
  large object. The parts around the chips are not known, so MAME is silent. The core makes
  sounds up. They are a guess and can be turned off in the menu.

## Not known

* No schematic was found. The two small PROMs (`de16.4a`, `de17.2e`) are not used, as in MAME.
* The stars move the other way for player 1 when Cabinet is Cocktail. The program does this.
* The bit clock of the speech, 14.4 kHz, is the number MAME took from a recording.
* DIP switches 6 to 8 have no known function. The program never reads them.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4).

* `make_rom.py <folder with zips> <folder>` ROM image
* `mame.sh` pictures, memory and sound writes from MAME (`cap.lua`)
* `obj/tb` the same from the core. `mame=1` uses the clocks of MAME.
* `compare_run.py` compares the two

Results against MAME 0.276, from power-on (`sim/scripts`):

| Run | Pictures | Picture from memory | Sound and port writes |
|---|---|---|---|
| demo | 2400 | all equal | all equal * |
| one player, to 40 s | 2400 | 2399 equal, 2 dots in the other | all equal |
| one whole game of 73 s, 5 ships | 4800 | all equal | all equal |
| two players, table | 2400 | all equal | all equal |
| two players, upright | 2400 | 2399 equal, 7 dots in the other | all equal |
| nine DIP settings, every value once | 9 x 600 | all equal | all equal |
| coins of 0.1, 0.5 and 2 s, lockout, tilt | 800 | 798 equal, at most 7 dots | all equal |
| saucer, other large objects, the ship hit (RAM bytes set to get there) | 8 runs, 8050 | 8042 equal, at most 8 dots | all equal |

Dots differ where the snapshot falls into the drawing of one byte. (*) The demo switches bit 2 of
port 03 in a waiting loop, about 100000 times in 40 s; the count differs by one.
MAME draws in one go, the core while the beam moves, so moving objects can be cut on the
screen as on the board. With 47 saved states the picture circuit gives the same picture as
MAME, also with Flip Screen.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
