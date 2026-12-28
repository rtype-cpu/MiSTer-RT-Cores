# Super Wing

Wing, 1985. An arcade core for MiSTer FPGA.

A video pinball by Wing. MAME lists this game as not working.

<img src="screenshot.png" alt="Super Wing" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Super Wing | `superwng` |
| Super Wing (alternate) | `superwngr` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Left Flipper | L |
| Right Flipper | R |
| Shoot | A |
| Tilt | B |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin 1 | Select |
| Coin 2 | Y |
| Pause (added) | L3 |
| Payout | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **Coin Hopper** (added): Imitated, None.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. The second table has not been looked at yet.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks this game as *not working*, with wrong colours. After the bonus round, when the second table should begin, the game crashes back to the title.

**In this core:**

- **The cause is a damaged ROM dump** (6.8s), the program of the second table. `Super Wing (alternate).mra` repairs 221 bytes of it while the game loads, and the second table then plays.
- `Super Wing.mra` has the ROM as it was dumped and crashes at the same place as MAME.

**Still a guess or not solved:**

- The repair was worked out from the program. It is not a dump of a real chip.
- The two colour PROMs were never read out. The colours are the ones made up in MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- One program ROM of the only known dump is damaged, so the game crashes at the second table, as in MAME.
- `Super Wing.mra` has the ROMs as they were dumped. `Super Wing (alternate).mra` repairs 221 bytes of that ROM while it loads. The repair was worked out from the program, it is not a dump. Every byte is listed in the technical notes.
- The two colour PROMs were never read out. The colours are MAME's.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/wing/superwng.cpp` | board description | Tomasz Slanina | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
