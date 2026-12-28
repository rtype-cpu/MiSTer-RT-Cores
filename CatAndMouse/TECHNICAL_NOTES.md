# Cat and Mouse: technical notes

Cat'n Mouse (Zaccaria, 1982), called Cat and Mouse in MAME.

| Version | Set | Picture |
|---|---|---|
| Type 02 program | catnmous | turned to the right (CW) |
| Type 01 program | catnmousa | turned to the right (CW) |

The .mra files are in `releases`. No game files are included; the ROM zips are the ones of MAME 0.289.

Laser Battle and Lazarian ran on an earlier version of the board, with a horizontal picture and another sound board (TMS3615 and SN76477). They are not supported.

## The board

- Signetics 2650A at 1.79 MHz (14.318 MHz / 8), 22 KB of program, one interrupt per screen
- 32 x 32 characters of 8 x 8 dots in 8 colours, one object of 32 x 32 dots from a ROM, one shell per line, two effects that colour an area line by line, twelve small objects from three Signetics 2636. An 82S100 PLA decides what is in front and makes the colours
- Sound board 1B11107: 6802, 6821 and two AY-3-8910

The output is 15.77 kHz / 50.54 Hz, 312 lines, as on the board (its sync chip is a Signetics 2621, the PAL version).

## Controls

Left, Right, Fire, Start 1P, Start 2P, Coin A, Coin B, Coin C, Service, Tilt, Pause. The players take turns; both sticks work for both.

The board has three coin counters but no coin lockout.

## Added, not on the board

- **Flip Screen**: turns the picture by exactly 180 degrees, for monitors mounted the other way round. The board only has a line for a separate "image commutation" board in cocktail cabinets. No frame buffer is used.
- **Screen rate 55.5 Hz**: 284 lines instead of 312, still with 42 lines of vertical reset, for CRTs that can't hold 50 Hz. The game runs about 10% faster. While a game loads, the output always has this rate.
- **Shorter Picture**: dots of 11 instead of 12 clocks. The picture gets 8% shorter along the line, at its end only (the bottom of the screen, with the two lines of text). Line rate, screen rate and game speed don't change. For CRTs that hide the edge; off by default.
- Pause, and H/V position for CRTs

## Differences to MAME

From the circuit diagram of Lazarian, the sister board:

- The processor runs at 1.79 MHz. MAME uses 3.58 MHz. The game keeps its speed, because it waits for the interrupt, but the start-up test takes twice as long (about 9 seconds).
- The interrupt and the SENSE input of the processor are the vertical reset of the 2621: 42 lines, starting 15 lines later than MAME's 65 lines of blanking. The program writes text only while SENSE is high, so texts build up more slowly than in MAME.
- The first 8 dots of each line show no characters.
- Shell and area effects lie 2 dots further to the right.
- Objects of the 2636 count from the vertical reset on; the ones that begin above the picture are cut, not left out.
- The 32 x 32 object wraps round at the edges. The last 3 of its 32 dots are cut; they are empty in the ROM.

Not certain:

- No circuit diagram of the sound board is known. The connections are MAME's, found by following the program.
- The horizontal position of the 2636 objects is MAME's. The delays inside the chip are not in the diagram.
- The board makes the processor wait for the 2636. The core doesn't. The program uses these chips little enough for this not to matter much.
- A watchdog, chosen by a jumper on the board, is left out.

## Simulation

`sim/build.sh` builds the simulation (Verilator 5), `sim/make_rom.py` joins the ROM files, `sim/rec.sh` records a game with a MAME patched by `sim/mame_log.py`. `sim/obj1/tb` follows the recording step by step with the times of MAME, `sim/obj0/tb0` runs the core as it is built, `sim/obj2/tbs` plays the commands of a recording on the sound board and compares what the sound chips get.

## Sources and licences

The core is GPL-3.0-or-later (see LICENSE).

- `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL
- `sys`: MiSTer framework, GPL
- `rtl/cpu6800.sv`, `rtl/s2650.sv`, `rtl/s2636.sv`: from our Fire Truck and Zaccaria Galaxia cores
- Facts about the board: the Lazarian manual with its circuit diagrams, the Signetics data sheets, and MAME (`zaccaria/laserbat.cpp`, BSD-3-Clause)
