# Looping / Sky Bumper: technical notes

FPGA core for the arcade board of *Looping* (Video Games GmbH, 1982) and *Sky Bumper* (Venture Line, 1982).

| Game | Sets |
|---|---|
| Looping | looping, loopingu, loopingua, loopingub, loopinguc |
| Sky Bumper | skybump |

ROMs are not included. The `.mra` files name the zips they need. Both games turn clockwise (vertical, cw).

Controls: stick up and down, Fire, Speed.
Both coin slots are there, each has its own DIP switch for the price.

## Hardware

| Part | |
|---|---|
| Main processor | TMS9995, 12 MHz crystal |
| Protection | COP420, RC oscillator, about 23 us per instruction |
| Sound | TMS9980A at 8 MHz, AY-3-8910 at 2 MHz, TMS5220 speech at 640 kHz, one discrete voice |
| Video | 256 x 224, 384 x 264 total at 6.144 MHz: 16.0 kHz, 60.6 Hz |

*Flip Screen* in the menu inverts the two flip latches that the board has for the cocktail cabinet.

## Details taken from the schematics

* Every byte that the main processor reads from ROM costs a wait state, and the screen memory is only
  given to it while the beam is in a blank.
* The video board is a relative of Galaxian: 8 sprites and 8 shells, the first three sprites sit one line off,
  all sprites one pixel to the right. The games never use the shells.
* The speech chip stops the sound processor until it has taken a byte.
* The discrete voice: a square wave from the processor, an envelope capacitor, a volume divider and
  the switches to the two amplifiers. R24 has no value in the drawing, 1.8k is assumed.
* Both amplifiers are added up, the volume controls of the cabinet are not modelled.

## Known difference to MAME

In MAME the interrupt line of the speech chip can stay active after a reset command, and the sound
program then leaves out repeated phrases. Here they are spoken as often as the program asks for.

## Looping (US, set 4) resets itself

This version is left out of the game files. It asks the protection chip every 1.7 s of play and restarts when it gets the same answer eleven
times in a row. That happens about every 5 minutes here, as in MAME, whatever the clock of the chip is.
How often it happens on a real board is not known. The other versions stop asking after twelve questions,
the European one never asks.

## Simulation

Needs Verilator 5, GHDL 4, Python 3 and the ROM zips:

    python3 sim/make_rom.py <zip folder> <image folder>
    make -C sim MODE=0
    sim/obj_0/sim <image folder>/looping.img out 600 shot=60

`MODE=1` leaves out the wait states and uses MAME's sprite rules, for picture by picture comparison.
`sim/speech` compares the speech chip with MAME's, sample by sample.
`sim/checks/pause_pos.cpp` presses Pause and changes the picture position at random moments: the game must go
on exactly as in an undisturbed run, and no sync pulse may be lost or cut short.

`sim/cpu` tests the two processors: `gen9980.py` and `gen9995.py` write random programs that use every
instruction type and addressing mode the chips have (no interrupts, no IDLE), `writes99xx.lua` logs every write of
MAME's processor and `tb99xx.cpp` those of ours. Registers live in memory, so equal logs mean equal results.
The only difference is a signed division of 80000000 by the TMS9995, which overflows; MAME misses that.

## Sources and licences

* The core is GPL-3.0-or-later.
* `rtl/cpu/tms9995.sv`, `tms9980.sv` and `tms5220.sv` follow the MAME devices of the same names
  (BSD-3-Clause, see `licenses/`). Memory map, inputs and DIP switches: MAME `looping.cpp`.
* `rtl/cpu/t400/`: COP420 by Arnim Laeuger, BSD style licence in the files. Two lines for his test bench
  were taken out of `t400_pmem_ctrl.vhd` and `t400_stack.vhd`.
* `rtl/jt49/`: AY-3-8910 by Jose Tejada, GPL-3.0-or-later.
  Changed: volume levels and envelope steps measured on an AY-3-8910 (`COMP` 7), and register 13 restarts the envelope's counter.
* `sys/`: MiSTer framework.
