# Merlin's Money Maze: technical notes

Merlin's Money Maze (Zilec-Zenitone, 1986), a British cash payout game: find the way through the maze before the computer's marker reaches the entrance. MAME set `merlinmm`.

The machine is a Konami GX555 main board, the one of Ping Pong, with a board of Zilec's own in place of the program ROMs: 16 KB of ROM with the data lines the other way round, 2 KB of battery RAM, the coin tubes and the solenoids.

## How it was made

* The processor (T80) and the sound chip (SN76489A) are general parts. No code of another core for this board family was used.
* The picture, the interrupts and the clocks follow a schematic that others drew from a Ping Pong main board (published with the jtcores project). What was read there: the KiCad drawing and the board report of its `pinpon` folder, its README, and the line of its MRA settings that leaves out `merlinmm`. The code of that core was not read.
* Zilec's board was worked out from the program. No schematic or manual of it was found.
* The comparison with MAME 0.276 is in `COMPARE.txt`.

## The picture

Vertical, 16.000 kHz, 60.61 Hz, 264 lines of which 224 are visible. The rate never changes, not while loading and not in the menu. Flip Screen (added) turns the picture by 180 degrees, the original has no such switch.

## Controls

4-way stick, Start, four coin buttons (10p, 20p, 50p, 100p), Service, Pause (added).

After every start the game draws one maze and then sets the credit to zero (as in MAME): put coins in when the title is on the screen.

The program shuts the coin slots from £5.00 of credit on, until a game takes some of it. A coin pressed at a shut slot is refused, as on the machine. Each press counts once, however long; a very short one is made to last three pictures.

## What stands in for the cash parts

* **Coin tubes** are always full, so that wins are paid. With "Low" in the DIP menu the game stops at a win and waits for coins to pay with, as the machine would.
* **Payout solenoids** go nowhere.
* **Coin slots**: the core refuses coins when the program shuts them.
* **Cash door** is open as in MAME, because the Service button and the test mode only work with an open door. Playing is the same with both.
* **Service button** is the switch MAME calls "Door Open": short for a free credit, two seconds for the pages with the meters. The DIP switch "Cash Door: Closed" leaves them.
* **Coins Refill the Tubes** is the refill switch: coins are counted as refill and not as credit.
* **Battery RAM** (pots, meters) is saved to the SD card when the MiSTer menu opens. MiSTer waits until the machine stands between two pictures.

## Different from MAME

* 60.61 Hz and 16.000 kHz by the counters of the board. MAME has a round 60 Hz.
* The sound chip runs at 3.072 MHz. MAME has 2.304 MHz and calls it a guess; all notes are a fourth higher here.
* Eight NMIs for each picture (bit 4 of the line counter). MAME has one, so the steps of the sounds run eight times slower there.
* All 24 objects are drawn, MAME draws 20. The missing ones include the blinking "LO" in the corner of the picture, shown while the slots for 50p and 100p are shut.
* Objects 19 to 23 are one line nearer to the start of the picture than the others, because the line counter steps while the objects are read. With MAME's rule the L of "LO" would lose its stem.
* The picture is not cut at lines 32 and 231.
* The low-pass filter behind the sound chip (3.4 kHz) is there.
* The whole 2 KB of battery RAM are saved. MAME saves only the first half, without the pots and meters.
* The processor waits for its slot at the memories of the main board.

## Not known

* The watchdog is left out, its time is not known. The program serves it in each interrupt.
* What the unused switches of bank 1 and bank 2 were for. The program only shows them in the test mode.

Licence: GPL v3 or later.
