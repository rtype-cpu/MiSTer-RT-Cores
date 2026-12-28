# Gigas / Free Kick / Omega: technical notes

FPGA core for the Nihon System board of 1986-1987 and the games that use it.
Built from the description of the hardware in MAME's `freekick.cpp`, it is a new
implementation and not a port of another core.

## Games

| Game | Sets | Monitor |
| --- | --- | --- |
| Gigas | gigas, gigasb, oigas | vertical |
| Gigas Mark II | gigasm2, gigasm2b | vertical |
| Omega | omega, omegaa | vertical |
| Free Kick | freekick, freekicka, freekickb1, freekickb2, freekickb3 | vertical |
| Perfect Billiard | pbillrd, pbillrds, pbillrdsa, pbillrdbl | horizontal |
| Counter Run | countrunb, countrunb3 | horizontal |

`countrun` (its CPU module has never been read out) and `countrunb2` don't run in
MAME either and are left out. ROMs are not included.

## Controls

Gigas, Omega and Free Kick were played with a dial. A spinner, a paddle or the
stick (left and right) turns it. Perfect Billiard and Counter Run use a stick.
Button 1, Button 2, Start 1P, Start 2P, Coin, Coin 2 and Pause can be assigned.

The games refuse a coin when the switch stays closed too long. The core therefore
turns each press of a coin button into one pulse of 0.1 second, like a real coin.

## Picture

256 x 224, 15.6 kHz and 59.4 Hz; Omega and the Perfect Billiard bootleg have a
different crystal and run at 16.0 kHz and 60.8 Hz. The boards have a Flip Screen
switch of their own (DIP switches in the menu), and the core turns the picture the
way the board does. No other flip was added.

Not on the original board: the coin pulse, Pause, picture position, dial speed and dial direction.
Pause stops and restarts the game at the same point of the picture, so the game
doesn't notice it.

## Open questions

* The interrupt comes every 8.19 ms, as measured on a board (128 lines). MAME
  rounds this to 120 Hz.
* MAME lists the divisors of the 18.432 MHz crystal (Omega) as unknown. The core
  uses the same ones as MAME.
* For the Perfect Billiard bootleg MAME takes the CPU and sound from an 18.432 MHz
  crystal but leaves the picture at 59.4 Hz. The core runs the whole board from that
  crystal, so the picture is 60.8 Hz. No measurement is known.
* The notes on the Gigas bootleg's board list an 18.432 MHz crystal, but MAME runs
  it like Gigas with 12 MHz. The core does the same.
* With Flip Screen on, MAME draws the sprites of Gigas, Omega and Perfect Billiard
  16 lines away from the background, and says itself that this is unfinished. The
  core turns both together. The games write the same sprite and character data with
  the switch on and off, so they don't make up for an offset.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5 and GHDL).

* `obj/tb rand 24` random pictures against a separate model
* `test_mc8123.sh <folder with mc8123.cpp>` the decryption against MAME's source
* `test_parts.sh` sound chip and dial
* `selftest/run.py` memory map, interrupts and a tone, with two small programs
* `selftest/run_mame.py` random pictures against MAME, no game ROMs needed
* `../mra/make_mra.py images <zips> roms`, `run_caps.sh` and `compare_run.sh`
  every game against MAME: pictures and everything written to the sound chips, in
  attract mode and play, turned, with two players and with every DIP switch value

## Sources and licences

The core is GPL-2.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, from the MiSTer SMS core, BSD style
  licence in the files
* `rtl/mc8123.sv`: the MC-8123 decryption after MAME's `mc8123.cpp`, BSD-3-Clause,
  by Nicola Salmoria and others
* `rtl/pll`: from the MiSTer NES core, with other frequencies

`releases/` is written by `mra/make_mra.py` from `mra/games.json`.
