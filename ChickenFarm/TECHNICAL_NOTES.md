# Chicken Farm: technical notes

A vertical ticket game for one player: look through the eggs and send each one to the pan, the trash or the nest. The board
is the video board of I.C.E. / The Game Room (Lethal Justice, Egg Venture). ROMs are not included; the MRA file takes them
from `cfarm.zip` (MAME 0.276 set).

## Controls

| Button | |
|---|---|
| Eat (red) | pan on the left, also stick left |
| Trash (blue) | bin in the middle, also stick up or down |
| Farm (yellow) | nest on the right, also stick right |
| Coin | one pulse of 0.1 s for each press |
| Service | a free game |
| Test | test screen with the inputs and switches; the same button leaves it |
| Ticket Notch | the switch in the ticket dispenser, by hand. Not needed, see below |

Any of the three game buttons starts a game. All controllers do the same.

The ticket dispenser is part of the core: it gives a ticket every 0.4 seconds while its motor runs. With
*Ticket Dispenser: Empty* the game shows its ticket error; set it to Full and press Test to go on.

## The board

| Part | |
|---|---|
| Processor | TMS34010 at 40 MHz (5 million states a second, here 5.0176) |
| Memory | 512 KB RAM, 1 MB program, 6 MB pictures |
| Pictures | drawing chip that copies rectangles, two pages of 512 x 256 dots, 32768 colours |
| Sound | three M6295 at 2 MHz |

No schematic of the board is known. The operator's manual has the connector list and the wiring of the cabinet.

Boards of this family exist with a dot crystal of 11.2896 MHz (16.105 kHz, 61.24 Hz, as in MAME) and of 11.0592 MHz
(15.776 kHz, 59.99 Hz). *Picture Rate* chooses: 60.0 Hz is made with 15 more dots in every line (15.768 kHz, 59.95 Hz)
and is the default, 61.2 Hz is the other crystal. The game counts pictures, so it runs 2 % slower at 60 Hz.

Flip Screen, CRT Position, Picture Rate and Pause are additions; the board has none of them. Position and rate are taken over
once for each picture, and a pause starts and ends at one place of the picture, so the game goes on as if there had been none.

## Differences from MAME 0.276

* The processor has the timing of the real chip with its cache and memory cycles; MAME counts states for each instruction.
  The program shows a new picture every third frame and needs less than half of that time, so this can't be seen.
* The speed of the drawing chip is not known. The core uses MAME's assumption of one dot for each period of 32 MHz.
* The program reads some of its RAM before it writes it, and stops with a black picture when that is not 0. MAME starts with
  all RAM 0. The core clears the RAM after each reset, before the processor starts (46 ms).

## Parts by others

The processor is TMS34010_sv by Kevin Coleman with the timing work of Chris Watson (MIT licence, `rtl/tms34010`), without
changes. `sys` is the MiSTer framework.

## Simulation

`sim/build.sh`, `sim/tb.cpp` (the board), `sim/mame.lua` (the same data from MAME), `sim/compare.py`.
