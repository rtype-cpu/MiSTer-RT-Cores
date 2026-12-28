# Looping / Sky Bumper

Video Games GmbH / Venture Line, 1982. An arcade core for MiSTer FPGA.

Fly a plane that can loop, and shoot your way through. Sky Bumper runs on the same board.

<img src="screenshot.png" alt="Looping / Sky Bumper" width="336">

Looping. A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Looping (Europe) | `looping` |
| Looping (US, set 1) | `loopingu` |
| Looping (US, set 2) | `loopingua` |
| Looping (US, set 3) | `loopingub` |
| Looping (US, set 4) | `loopinguc` |
| Sky Bumper | `skybump` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Fly | stick up and down |
| Fire | A |
| Speed | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Coin, second slot | X |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) uses the board's own flip, which has no switch there.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.

## Tested

Looping and Sky Bumper ran on a cabinet with a 15 kHz CRT at 16.0 kHz and 60.6 Hz: picture and controls were fine. The US versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- Looping (US, set 4) restarts itself about every 5 minutes. That is the original program.

## Credits and licences

* The core is GPL-3.0-or-later.
* `rtl/cpu/tms9995.sv`, `tms9980.sv` and `tms5220.sv` follow the MAME devices of the same names
  (BSD-3-Clause, see `licenses/`). Memory map, inputs and DIP switches: MAME `looping.cpp`.
* `rtl/cpu/t400/`: COP420 by Arnim Laeuger, BSD style licence in the files. Two lines for his test bench
  were taken out of `t400_pmem_ctrl.vhd` and `t400_stack.vhd`.
* `rtl/jt49/`: AY-3-8910 by Jose Tejada, GPL-3.0-or-later.
  Changed: volume levels and envelope steps measured on an AY-3-8910 (`COMP` 7), and register 13 restarts the envelope's counter.
* `sys/`: MiSTer framework.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
