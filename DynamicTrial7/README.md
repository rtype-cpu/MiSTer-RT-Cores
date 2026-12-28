# Dynamic Trial 7

Toaplan, 1993. An arcade core for MiSTer FPGA.

Toaplan's armed racing game with two screens, a prototype. MAME marks it as not working properly. An SDRAM module is needed.

<img src="screenshot.png" alt="Dynamic Trial 7" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Dynamic Trial 7 | `dt7` |
| Dynamic Trial 7 (alternate) | `dt7` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Accelerator | A |
| Brake | B |
| Weapon | X |
| Start | Start |
| Coin | Select |
| Coin Slot 2 | Y |
| Service Coin | L |
| Pause (added) | R |
| Tilt, Test Switch | not set, choose your own buttons |

## Settings

- **Screen**: Player 1, Player 2.
- **Sound**: Shown Player, Both Mixed, P1 Left P2 Right.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **Test Switch**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

A whole race ran on a cabinet with a 15 kHz CRT. The CREDIT row was off the tube. Brake, weapon, the second player and continue have not been tried there.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks this prototype as *not working*. It runs there, but coins give no credit, and its notes list doubts about interrupts, inputs and sound.

**In this core:**

- **Coins:** the program reads its coin table from an address that is off by 100h, so it gets program code instead. `Dynamic Trial 7.mra` corrects this with a change of 17 bytes that is described in MAME's source. The alternate game file leaves the ROM as it was.
- **The rest of the board** follows MAME's description and Toaplan's related boards. Races can be played.

**Still a guess or not solved:**

- The program was never finished. Two of the control types in its menu stop the game, and the saved coin rates do nothing, in MAME and here.
- Clocks, picture timing and the sound balance are guesses from other Toaplan boards. The link between cabinets is not built.

This core builds on the work of the MAME authors named below.

## Known issues

- The board drives two monitors. The menu picks which player's screen is shown.
- The program was never finished. `Dynamic Trial 7.mra` changes 17 bytes of the program while it loads, because without that the coins give no credit. `Dynamic Trial 7 (alternate).mra` has the ROMs as they were found, so coins do nothing there.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/toaplan/dt7.cpp` | board description | David Haywood, Andrea Bogazzi | BSD-3-Clause |
| `src/mame/toaplan/gp9001.cpp` | board description | Quench, David Haywood | BSD-3-Clause |
| `src/devices/cpu/nec/necinstr.hxx` | processor | Bryan McPhail | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jt51`: YM2151 by Jose Tejada, GPL-3.0. It builds on the work of Sauraen and Nuke.YKT

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
