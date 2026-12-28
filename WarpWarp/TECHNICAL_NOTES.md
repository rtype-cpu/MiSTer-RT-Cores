# Warp & Warp / Gee Bee / Bomb Bee / Cutie Q: technical notes

FPGA core for Namco's first arcade boards (1978 to 1981). 8080A CPU at 2.048 MHz,
a 34 x 28 character screen on a monitor turned on its side, one "ball" and discrete sound.

Builds and `.mra` files for Downloader and update_all:
[MiSTer-RT-Cores-DB](https://github.com/rtype-cpu/MiSTer-RT-Cores-DB).

| Game | Sets | Control |
|---|---|---|
| Gee Bee | geebee, geebeea, geebeeb, geebeeg | paddle |
| Bomb Bee | bombbee | paddle |
| Cutie Q | cutieq | paddle |
| SOS | sos | 2-way stick |
| Navarone | navarone | 2-way stick |
| Kaitei Takara Sagashi | kaitei, kaitein | 2-way stick |
| Warp & Warp | warpwarp, warpwarpr, warpwarpr2 | 4-way stick |

ROMs are not included. The `.mra` files name the zips they need.

## Controls

The paddle games take a paddle, spinner, mouse, analog stick or the left and right
directions. Whichever is moved last is used. *Paddle Speed* sets the speed of directions,
spinner and mouse. Every connected control works for the player whose turn it is.

## Video

6.144 MHz pixels, 384 x 264 total, 272 x 224 visible: 16.0 kHz, 60.6 Hz.
The cocktail flip is the board's own latch: set *Cabinet* to Cocktail and the game turns
the picture for player 2.

## Additional functionality over original hardware

* **Flip Screen** turns the whole picture by 180 degrees. The board can't do this by itself:
  its latch turns the characters only, and only the game sets it.
* **Colour Film** draws the coloured film that Gee Bee and Navarone cabinets had on the glass.
* Pause, paddle speed and direction, picture position.

## Open questions

* **Sound pitch.** The sounds are made from the line counter. The emulation that this core
  follows steps it at 8 kHz. The line rate is 16 kHz, so the real board may sound an octave
  higher. *Sound Pitch (test)* switches between the two until a recording settles it.
* The decay times are estimates from part values, and so is the watchdog time.
* The place of the sync pulses is not known, so the picture is centred.
* The games switch the ball off and on again in the interrupt. Cutie Q, Bomb Bee and SOS take up
  to 139 lines for that, which reaches into the picture. Whether the real board hides the ball
  meanwhile, for example in the launch lane of Cutie Q, is not known. The core keeps drawing the
  ball for 180 lines after it is switched off, so it is always seen, as in MAME.
* A coin is refused while the game has the coin lockout on, for example in Free Play. Gee Bee (Europe)
  and Gee Bee (UK) have no lockout, as in MAME.

## Simulation

Needs Verilator 5 and Python 3, no ROMs:

    sim/build.sh && sim/test_video.py && sim/test_sound.py && sim/test_controls.sh && sim/test_cpu.sh

`sim/obj/tb` also runs a real ROM image and writes frames and sound, see the top of `sim/tb.cpp`.

### Comparison with MAME

`sim/make_rom.py <zips>` makes the ROM images. `sim/mame_frames.lua` saves every picture and
register write of a MAME run, `sim/obj/tb ... log=1 align=1` does the same for the core, with the
same input script. `sim/compare_log.py`, `sim/compare.py` and `sim/compare_sound.py` compare them.

Result for 31 seconds of attract mode of all 13 sets and 25 to 28 seconds of play of 8 games:
every register write has the same order, value and time (within 8 CPU clocks). The pictures are
equal, except where the program changes the screen while it is being drawn: the core shows that,
MAME draws only at the end of the frame. Pitch and decay of the sounds agree. The noise in the
music channel differs: MAME takes a new noise value only when the note counter steps.

## Sources and licences

* The core is GPL-2.0-or-later.
* Memory maps, registers, colours and DIP switches: MAME `warpwarp.cpp` (BSD-3-Clause, Chris Hardy
  and others). Sound behaviour and decay times: `geebee.cpp` and `warpwarp_a.cpp`
  (GPL-2.0+, Juergen Buchmueller). Film colours: `geebee.lay`, `navarone.lay` (CC0-1.0).
* `rtl/cpu8080.sv`: 8080A processor, written for this core from Intel's data sheet. On random
  programs with interrupts, its bus was the same as that of 1801BM1's vm80a in all 40 million
  clock states compared. No code from vm80a is used.
* `sys/`: MiSTer framework.
