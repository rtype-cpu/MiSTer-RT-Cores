# Dive Bomber Squad: technical notes

An FPGA core for Konami's GX840 board (1989). The game was never released; one prototype board is known.
The program is unfinished, see "Known faults of the game".

Set: `divebomb` (Japan, prototype). The ROM files are not included.

## Installation

* `DiveBomber_*.rbf` to `_Arcade/cores/`
* the `.mra` file to `_Arcade/`
* `divebomb.zip` (MAME) to `games/mame/`

An SDRAM module (32 MB or larger) is required.

## Controls

8-way stick and three buttons for each player, start for each player, coin and service. The two players' controls are
wired separately, as in MAME. The game has no coin lockout.

* **Coin** is bit 0 of the system port. The program checks it for a stuck switch and uses the coin switches for it.
  **MAME lists this input as unknown.** Tested in MAME 0.276: held for 2 to 6 pictures it is a coin, for one picture or for
  7 and more it is ignored. A thumb is often slower than that, so one press of the button gives one pulse of four
  pictures, however long it is held (added). This differs from the board, where a switch that is held gives no credit.
* **Service** is bit 3, MAME's "Coin 1". The program gives one credit for it at once and ignores the coin switches.

The program does nothing with the other six bits of the port. Credits are not limited: after 99 they start again at 0.

## Menu

* **Flip Screen (added)** turns the picture by 180 degrees. The board has no such function that anybody
  knows of. The layers are read backwards; there is no frame buffer and no delay.
* **CRT Position (added)** moves the picture on a CRT. A new value is taken between two pictures.
* **Pause when OSD is open** and the pause button are additions as well. A pause takes whole pictures, so the game goes
  on exactly as it would have without it.
* DIP switches: "Lives" and "Cabinet" are named as in MAME. "Coinage" (DSW1, switches 1-4) is unknown in MAME; its 16 values
  come from the table in the program and were tested in MAME. Switches 5-8 load a second coinage that the program never uses.

## Video

256x224, vertical, 15.625 kHz, 59.19 Hz: 384 pixels at 6 MHz and 264 lines. **This is an assumption**, made
from the 24 MHz crystal and Konami's other boards. MAME simply uses 60 Hz.

## What is not known about the board

There is no schematic. This core follows MAME's `divebomb.cpp`, which marks these points as guesses:

* the clocks of the CPUs (6 MHz) and of the sound chips (3 MHz)
* the palette select of the front rotating layer
* the alignment of the layers
* most switches of DSW2, and what port 00 of the sprite CPU does

The sprites are made by a gate array (MN53060KGB) nobody has described. Here they are drawn into line buffers.

## Known faults of the game

MAME lists these and they have not been checked on the board: no sprites from level 4 on, occasional hangs when
one CPU overwrites a message before the other one has read it, bosses that cannot hurt the player, a broken
cocktail mode. The core does not patch the game. In levels 4 and 5 the plane and the cockpit are missing in the core exactly
as in MAME. No hang was found in 24 minutes of random play in MAME, so hangs could not be compared.

One overwritten message was seen in the simulation of a cocktail game. MAME loses the same message when its main CPU is
made a few clocks per picture faster, so this is a race in the game's program.

## Simulation

`sim/build.sh` builds the whole board with Verilator and GHDL, `mra/make_mra.py image divebomb.zip divebomb.rom`
makes the ROM image, `sim/tb.cpp` describes the tests.

The simulation was compared with MAME 0.276 from power-on: every fifth picture and every port write of the three CPUs, which
includes the sound chips and all messages between the CPUs. For this it gives the CPUs MAME's 100000 clocks per picture
(60 Hz).

The game takes its random numbers from the refresh counter of the sprite CPU, and its CPUs race each other with their
messages. MAME lets a CPU finish its instruction before it sees a message, so the two can be a few clocks apart, and in some
runs the enemies then differ. With a random routine that does not read the counter (changed in both), a minute of the
attract mode and a minute of play are the same from the first to the last frame. At the core's own 59.19 Hz the enemies can
differ from MAME's for the same reason.

## Credits

* MAME, `divebomb.cpp` by David Haywood and Phil Bennett, `k051316.cpp` by Fabio Priuli, Acho A. Tang and R. Belmont,
  and `sn76496.cpp`: the description of the hardware. No MAME code is used.
* T80 processor: Daniel Wallner, MikeJ, Sorgelig and others (BSD style licence, in the files).
  Changed here: an EI or RETN right before an NMI no longer enables the interrupt inside the NMI routine
* MiSTer framework (`sys`): Sorgelig and the MiSTer project (GPL-2.0-or-later)

## Licence

GPL-3.0-or-later, see `LICENSE`.
