# Space Force / Meteoroids: technical notes

FPGA core for the arcade board of Space Force (Venture Line, 1980) and the other games
on it. Built from the description of the hardware in MAME's `spcforce.cpp` (version of
October 2026) and from the games' own programs. It is a new implementation and not a
port of another core.

## Games

| Game | Set | Monitor | Controls |
| --- | --- | --- | --- |
| Space Force | spcforce | vertical, counterclockwise | left, right, 2 buttons |
| Space Force (set 2) | spcforc2 | vertical, counterclockwise | left, right, 2 buttons |
| Meteoroids | meteor | vertical, counterclockwise | left, right, 2 buttons |
| Meteors | meteors | horizontal | left, right, 2 buttons |

ROMs are not included. Two players take turns. Space Force has a second set of controls
for player 2 when Cabinet is on Table. Everywhere else the controls of both players work
for both (added).

## Hardware

* 8085A with a 6.144 MHz crystal, 8035 at 3.072 MHz for the sound, three SN76496 at 768 kHz
* 256 x 224, 16.0 kHz, 60.6 Hz
* 32 x 32 characters of 8 x 8 dots, each moved by 0-15 dots right and up, 8 colours
* no coin lockout is known on this board

## Added

Not on the original board: Flip Screen, Pause and the picture position in the menu.
Flip Screen turns the picture by exactly 180 degrees. A new position counts from the next
vertical blanking on, so the sync pulses stay whole. Pause begins and ends between two
pictures, and the game then goes on exactly as without a pause.

## Open questions

No schematic was found. These points are guesses or are taken from MAME, which marks
the clocks and the screen timing as not verified:

* 6.144 MHz is the only known crystal. The clocks of the 8035 and of the sound chips and
  the 384 x 264 dots of the picture are derived from it.
* T0 of the 8035 is taken to be READY of the three SN76496. The sound program waits for
  it to go low and high again after every byte. MAME reads a random bit there.
* The interrupt and flip outputs of the LS259 on Meteors are at other places than on
  Space Force. This follows from what the program writes.
* Output 7 of the LS259 is switched all the time while the program waits. What it does
  is not known. It is connected to nothing.
* The board's own flip (player 2 at a table) turns 256 x 256 dots as in MAME, but only 224
  are shown. So the turned picture is 32 dots off centre and a spare ship of player 1 is
  cut off. A real board may show it centred.
* A video of a real Meteors board shows moving stars behind the picture. How the board
  makes them is not known, so they are **missing** here, as they are in MAME.
* The sound chips are added in equal parts, with a high pass of 7 Hz. The real values
  are not known.

## Tests

`sim/` has the simulation. `build.sh` builds it (Verilator 5).

* `make_rom.py <zips> <folder>` ROM images
* `make_scripts.py <folder>` input scripts and the list of runs
* `mame.sh` a run of MAME with `cap.lua`, `tb` the same run of the core,
  `compare_run.py` the comparison
* `check_differ.py`, `check_flip.py`, `check_sound.py` further checks
* `mame_reference.patch` what was changed in MAME: a log of the sound chips, and READY at T0

Results: 61 runs from power-on, 82100 pictures in all, every 10th or 20th compared. All four
sets: demo (61 s), two players (61 s), every value of every switch, every input, 99 credits
and free play; Space Force also with two players at a table.

* All pictures that differ were caught while the program was changing them: MAME draws a
  picture at one moment, the core line by line. Drawn from MAME's memory of that moment
  they are all equal. So are 200 pictures of random characters.
* Sound codes are equal in 60 runs. In the two player run of Meteoroids the game goes
  another way after about 40 s, because of the interrupt timing below. A core changed to
  MAME's timing stays equal to the end.
* In three of the four demos one step of the program comes a picture earlier or later than in
  MAME, for the same reason. With MAME's interrupt length two of them are equal to the end.
  Space Force also needs the interrupt 2 T states (0.65 us) later at that place (checked to 45 s).
* The sound program writes to the chips all the time, so a sound code that comes some
  microseconds earlier changes the order of the writes.
* Flip Screen: 200 of 200 pictures turned by exactly 180 degrees.
* Not reached in the runs: the bonus life.
* `sim/stress/`: the whole `emu` module with stubs for the framework, all four sets. 1000 changes
  of H/V Position, also in the middle of sync pulses: every pulse whole, one per line and picture.
  A change moves the next pulse once, in the blanking. 160 pauses by button and menu: picture
  still, no sound, then every write, sound and picture as in the run without a pause. A pause
  shorter than a picture may not be seen.
* Not tested: scandoubler and HDMI picture.

An interrupt takes 12 T states here, as in the data sheet of the 8085, and 11 in MAME.
The programs then wait at another place when the memory is saved, which shows in old
bytes of the stack.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
