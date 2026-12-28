# Safari Rally

SNK, 1979. An arcade core for MiSTer FPGA.

Drive through the safari park, eat the dots and avoid the animals.

<img src="screenshot.png" alt="Safari Rally" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Safari Rally (World) | `safarir` |
| Safari Rally (Japan) | `safarirj` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Steer | stick |
| Accelerate | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT. Try H Position 5 if the score line is cut off.
- **CPU Clock** switches between 2.0 MHz (inferred) and MAME's 1.5 MHz.

## Tested

The World version ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 61.04 Hz: play, start of a two-player game, pause, flip and reset. The Japan version has only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The sound is a guess. The sound chip is known, but not how the board wires it.
- A start button works only after the title has been up for some seconds.

## Credits and licences

* The core is GPL-3.0-or-later.
* Memory map, colours, switches: MAME `safarir.cpp`, picture timing: `phoenix.h`, SN76477: `sn76477.cpp`
  (all BSD-3-Clause; Zsolt Vasvari, Richard Davies).
* `rtl/cpu8080.sv`: 8080A processor written from Intel's data sheet, GPL-2.0-or-later, from the Warp Warp core.
* `sys/`: MiSTer framework.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
