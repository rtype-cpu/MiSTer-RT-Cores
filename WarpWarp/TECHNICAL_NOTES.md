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

## Checked against the schematics

Warp & Warp: Rock-Ola game P.C.B. schematic, sheets 1 to 4. Gee Bee: Gremlin drawing 825-0001,
sheets 7 to 9. No schematics are known for the other games. Bomb Bee and Cutie Q are taken to work
like Warp & Warp. Navarone, Kaitei Takara Sagashi and SOS have the sound and sync of Gee Bee, but
keep MAME's interrupt and no processor waits. With the interrupt of Gee Bee, Kaitei Takara Sagashi
(Namco licence) gets two in each frame and runs at double speed, so its board probably differs there.

What the schematics show, and where MAME differs:

* **Sound pitch.** The line counter steps once per line, 16 kHz. MAME steps it at 8 kHz, so all
  sound effects are an octave higher here. The music of the colour games has its own divider and
  keeps its pitch.
* **Interrupt.** It comes when the beam leaves the last line of the ball. MAME raises it at the start
  of the vertical blanking. The ball is therefore always drawn before a game switches it off to
  acknowledge the interrupt. A game that moves the ball below the beam gets a second interrupt in
  that frame: in the simulation this happens now and then in Warp & Warp and Bomb Bee.
* **Processor waits.** The 8080 waits when it uses the video RAM or the character ROM while the
  picture is made. Gee Bee also has one wait state for its work RAM. MAME has none.
* **Noise.** The feedback comes from bits 1 and 15 of the shift register, in MAME from 1 and 11.
* **Music level.** A 74153 scans the four counter bits, so there are five levels. MAME has two.
* **Decay and mix.** They follow the resistors and capacitors. Music is twice as loud as sound.
* **Watchdog.** 8 frames (colour boards). Before, the core waited three seconds.
* **Sync pulses.** H sync is 32 pixels long and starts 32 after the picture, V sync is 8 lines
  long and starts 16 after the picture.

Size and place of the ball, the colour resistors, the totals of 384 and 264 and the music
divider were already as in the schematics.

## Open questions

* How Navarone, Kaitei Takara Sagashi and SOS make their interrupt is not known. Their ball is drawn
  for 180 lines after the game switches it off, because SOS needs up to 139 lines to acknowledge.
* None of this has been compared with a real board or a recording of one.
* The sheet gives R88 as 22k, the parts list as 22 ohm. With 22k the music could not charge its
  capacitor in the 11 ms it has, so the core uses the parts list.
* Two values are not in the drawings: the drop of the diodes D18 and D19 (0.5 V is assumed) and the
  volume control of a Gee Bee cabinet (10k is assumed).
* How loud Gee Bee's board is next to Warp & Warp's is not known. The level of the black and white
  games was set so that they are about as loud as Warp & Warp. Bomb Bee and Cutie Q play mostly on
  the quieter of the two channels and get twice the level; the mix of the channels stays the same.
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

The results below are from the build of December 2026, before the changes from the schematics. Since then
the interrupts, the waits and the sound differ from MAME on purpose.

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
