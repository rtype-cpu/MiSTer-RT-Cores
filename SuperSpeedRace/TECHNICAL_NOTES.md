# Super Speed Race: technical notes

FPGA core for the arcade game Super Speed Race (Midway 1979, under licence from Taito), set `sspeedr`.
It is a new implementation, built from the schematics in the Midway manual (mother board
A082-90004, game logic board A084-90704-C762, audio board A084-90900-C762, display board
A084-91335-C762). MAME's `sspeedr` was used to check it. ROMs are not included.

The monitor is vertical, turned counterclockwise. One player, a steering wheel without end stop,
a gas pedal and a gear lever with two places. A coin starts the race: the cabinet has no start button.

## Controls

| | |
|---|---|
| Wheel | spinner, mouse, paddle, analog stick or left and right of the pad |
| Gas | button Gas, up, or push an analog stick up (the pedal has 30 places) |
| Gear | Shift changes it, Low Gear and High Gear choose it (for a real lever) |
| Mouse buttons | left Gas, right Shift |
| Coin, Tilt, Pause | buttons |

Steering speed, direction, the way the stick steers, and the gear after a reset are in the menu.
The cabinet has one coin switch, no service button and no coin lockout.

## Hardware

* Z80 at 2.496 MHz with its own crystal, 512 bytes of memory
* no picture memory: counters draw the player's car, three other cars and the track while the beam moves
* 375 x 248 dots, 15.700 kHz, 59.47 Hz
* 26 LED digits and two lamps beside the monitor
* an analog sound board: engine from three oscillators, skid, crash noise and boom

**The score panel.** On the cabinet the five best scores, the score, the time and the lamps are
LEDs on a panel, not on the monitor. The core shows them in a strip above the picture, as MAME's
artwork does. The dots are a little narrower then, so that the strip fits into the same 15.7 kHz line.
With *Score and Time Display* off the picture is exactly the board's.

**The sound** is the circuit itself, solved 192,190 times a second from the part values of the
schematic (`tools/sndasm.py` is the list of equations). The volume control is at its loudest.

## Added, not on the original board

* **Flip Screen**: the board cannot turn its picture. The flipped picture is one picture later.
* The score panel in the picture, the gear shown in it, *Colors: MAME*
* Pause (taken at the end of a picture), picture position (taken over in a dark line, away from the sync pulses)
* **A coin waits.** The program does not look at the coin switch for two seconds after a race, nor
  just after a start. On the cabinet such a coin is lost. The core keeps it until the program looks,
  and several coins one after the other.
* **Shorter Picture** (menu page CRT Position), for a monitor that hides the ends of a line: 6% (15/16) or
  12% (7/8). The dots are sent faster, the line and picture rates stay.
* A change of the DIP switches *Service Mode* resets the game, because the program reads them only at the start.

## Where the board differs from MAME

The core follows the board.

* **Picture.** The picture lies 2 dots to the side, and its last dot is blanked: 375 wide, not 376.
  The picture rate is 59.47 Hz, not 59.39. The lower half of the scenery starts one line earlier.
  The edge of the ice lies 4 dots from the edge of the scenery. While that edge is just outside the
  picture the road is still ice, where MAME shows it dry for a few pictures.
* **Overlapping cars** mix their colours. In MAME the player's car is on top.
* **Colours.** A gun is off (0 V), on (1.8 V, a 2.7k resistor pulls it down) or fully on (5 V), so the colours are pure. MAME gives it a little light. (*Colors: MAME* shows those.)
* **Positions** written while the picture is drawn are ignored: the latches are held clear then.
* **Tilt** holds the processor in reset. MAME has no tilt switch.
* **Watchdog.** 15 clocks of a 555, about 0.11 s.
* **Noise.** The 17-stage shift register repeats after 131071 steps at about 8.1 kHz. In MAME the
  register loses bits and repeats after 559 steps, 0.14 s, at 4 kHz.
* **Skid.** MAME calculates the circuit in steps of 1/48000 s, which damps the filter. With ten times
  finer steps MAME gives the same loud 1 kHz squeal as this core.
* **Engine pitch.** The latches have pull-up resistors to 5 V. MAME gives them 4.1 V, so the engine
  is about a tenth lower there at full speed.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4), `sim/mame.sh` with `sim/cap.lua` takes
the same data from MAME, `sim/scripts` are the inputs. Results against MAME 0.276, from power-on.
For the comparison the core draws as MAME does (`mame=1`: colours of overlapping cars, the edges
named above); the picture is then compared dot by dot. The first picture is left out, MAME has not drawn it yet.

| Run | Pictures | Picture | Memory | Port and LED writes |
|---|---|---|---|---|
| demo | 900 | all equal | all equal | all equal |
| three races, DIP 28, 20, 3C | 3 x 1500 | all equal | all equal | all equal |
| coins of 0.1, 0.5 and 2 s, every coinage, time and extended time | 2800 | all equal | all equal | all equal |
| two full games with extended play and score table ** | 2 x 1700 | equal, but 5 pictures (ice, see above) | all equal | all equal |
| a whole race, coin to score table, untouched | 1075 (one in 4 of 4300) | all equal | all equal | all equal |
| RAM/ROM test | 600 | *** | 597 equal | all equal |
| pedal adjustment | 600 | *** | all equal | free running loop, order differs |

(**) the test sets the score and the time in memory to get there sooner.
(***) the program draws nothing in these modes. MAME shows a standing track, the board's cleared position latches another part of it.

With the board's own timing and drawing the core also ran for 10800 pictures (181.6 s) at 15.700 kHz and
59.469 Hz without a reset. With Flip Screen the game picture was the exact half turn of the picture before
in 296 of 296 pictures. The score panel is not delayed, so its digits can change one picture earlier.

`sim/check.cpp` (`TB=check.cpp OBJ=objc sim/build.sh`) checks what MAME cannot show:

* 1200 random changes of picture position, score display, Flip Screen and Shorter Picture at random clocks, half of them inside
  a sync pulse: every line and picture pulse had its full length and none fell into the picture.
* 146 pauses of random length (one of 10 s) at random clocks, with coins: pictures, memory, port writes and sound samples were the same as without.
* The monitor picture, read just before the clock edge with `ce_pix`, equalled the board's picture in every column.
* A coin press of 0.02 to 2 s, on the waiting screen, in a race and after a race: one credit each. Several coins in quick
  succession at the start or in a pause: all counted.

The sound was compared with MAME's own circuit simulator (`nltool`) run on `nl_sspeedr.cpp`, because
MAME 0.276 changes the level in its recordings. Engine: within 1 to 3 dB in every band up to 3 kHz, at six
speeds. Crash noise and boom: levels within 2 dB. Skid: the same with fine time steps.

## Sources and licences

The core is GPL-3.0-or-later.

* `sys/`: MiSTer framework, GPL
* `rtl/T80`: Z80 by Daniel Wallner and others, BSD style licence in the files
* `rtl/pll`: from the MiSTer NES core, with another frequency

`releases/` is written by `mra/make_mra.py`, the tables of the sound by `tools/mctable.py` and
`tools/sndasm.py`, the panel by `tools/panel.py`.
