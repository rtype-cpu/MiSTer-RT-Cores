# Imola Grand Prix: technical notes

FPGA core for the arcade game Imola Grand Prix (Roberto Bacchilega, "RB BO", Bologna, about 1981 to 1983), MAME sets
`imolagp` and `imolagpo`. It was also sold in Spain as "Ferrari 1". It is a new implementation, built from the game's own
two programs, photos of a board and the description of the hardware in MAME's `imolagp.cpp`. ROMs are not included.

The monitor is vertical, turned clockwise. One player with a steering wheel, a pedal and a gear lever. There is no start
button: a coin starts the game.

## Controls

| Cabinet | MiSTer |
|---|---|
| Wheel (turns without end) | d-pad, left stick, spinner, mouse or paddle. *Analog Stick: Wheel* is for a real wheel, *Steering Speed* and *Steering Direction* are in the menu |
| Pedal, 4 positions | Gas, up, or a stick pushed up (more or less gas) |
| Gear lever, low and high | Shift Gear changes it, Low Gear and High Gear choose one. High after a reset |
| Coin 1, Coin 2 | Coin 1, Coin 2 |

The board has no service switch, no tilt and no coin lockout.

## Hardware

* Z80 at 3 MHz: the game. Z80 at 4 MHz: draws the picture. The first one sends 36 bytes a picture to the second
* two pictures of 256 x 256 dots, 15 colours: road and cars
* AY-3-8910 at 2 MHz, 8255
* 15.625 kHz and 61.04 Hz, 240 x 208 dots visible (upright)
* **Displays.** The cabinet had LED displays above the monitor for the score, the time, the credits, the result and the
  five best scores. The core shows them in a strip of 56 lines above the picture, as MAME's artwork does. The words and
  the gear are added. *Display Panel: Off* gives the picture of the monitor alone.

## Added, not on the original board

* **Flip Screen** in the menu. The board has no such switch.
* The gear in the display panel, pause, picture position

## Where the core differs from MAME, and why

* **Second switch.** The program of set 1 reads the second DIP switch at 5800 (set 2: 6000). MAME has the first switch
  there again, so in MAME the first switches count for both. The first three of the second switch are the credits for one
  coin in Coin 2, 1 to 8 (MAME has 1 to 8 coins for one credit there): nine coins gave 18, 27, 36 credits and so on.
* **Switches** that are "unknown" in MAME: the score for the first extended play and the points to the next one, and the
  length of a unit of time (57 or 40 pictures).
* **Sound level.** `rtl/jt49` has the volume steps of an AY-3-8910 with 1 kOhm loads, as MAME; the resistors of this board are
  not known.
* **One sound chip.** The registers that MAME calls `vreg` at 3000 and 3800 are the AY-3-8910 again: the program sets
  register 7 to make both of its ports outputs, uses port A for the scroll and keeps a counter in port B. The program
  reads this counter back for the skids on the road. MAME always answers 0, so its car is always pulled to one side; on
  the core it is pulled left and right in turn. The sound test (with the colors) also works that way only.
* **Pedal and gear.** What MAME has as three buttons is a pedal with four positions in a Gray code and a gear lever. The
  table in the program (00C0) has the speeds for them: 0, 8, 15, 28 in low gear and 0, 15, 30, 64 in high gear.
* **Wheel.** The steps to both sides change the pattern that the program reads. MAME does it to the left only; the
  program takes every other step for one to the right, so the result is the same.
* **Night stage.** The program chooses with a port which picture it writes to. In every stage the two lowest bits of the
  port number fit one rule: bit 0 low is the road, bit 1 low the cars. In the night stage the numbers are 81 (own car and
  head light: cars) and 82 (the other cars: road), and then the road picture has to be in front, or the light would hide
  the other cars. MAME writes both to the cars. The only visible difference: the line at the edge of the road is seen
  over the own car. This is a conclusion from the program, not a measurement.
* **Picture rate.** MAME uses 60 Hz. The core divides 16 MHz by 4 for the dots and has 256 x 256 of them.

* The memory test (DIP) ends with "ERROR YC" in set 1 and "ERROR YE" in set 2, in MAME too: the program does not find the
  sum it expects in that ROM. In set 2 one ROM was never dumped, so some pictures there are missing.

## Not known

* No schematic or manual was found. The speed of the first Z80 and of the sound chip and the brightness of the darker
  colours are MAME's guesses. The first Z80 must be slower than the second one, or data between them would be lost.
* Whether the road or the car is seen where a car's dots are off. As in MAME, the car covers it there.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4), `sim/both.sh` runs MAME and the core with the same input
and compares memory, displays and picture. `mame=1` gives the core MAME's picture rate and night stage.
`sim/drive.lua` with `sim/pilot.lua` is a driver for MAME that looks at the road and writes the script
`sim/scripts/drive.txt`: 100 seconds through the city, the night and the snow. `stages.txt` is 117 seconds through all six
stages; it writes a few values into the memory, the same in MAME and in the core, to get to the later stages. In both the
memory of both processors, both pictures and all displays are the same as in MAME in every fifth picture (2600). 5852 of 70
million dots of the picture differ in the second one, where a car is drawn again just as the beam passes.
MAME draws a line at once when it starts, the core reads every dot when the beam reaches it. `sim/writes.lua` and `wlog=1`
write down every write to the picture memory with its time; drawn again from these, MAME's picture is the memory at the start
of each line and the core's picture is the memory at the beam, without one wrong dot.
With Flip Screen the picture of 30 seconds of play is an exact half turn in every picture.
`sim/position/run.sh` tries every picture position. `sim/changes/run.sh` changes it 1000 times at any moment: every sync pulse
stays whole. In `tb.cpp` `pauses=` and `coins=` try pauses and coin presses at any moment. `sim/controls/run.sh` tries every control.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`.
