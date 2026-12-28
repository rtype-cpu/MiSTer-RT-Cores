# Joshi Volleyball

Allumer / Taito, 1983. An arcade core for MiSTer FPGA.

Women's volleyball against the computer or a second player in turn. MAME lists this game as not working.

<img src="screenshot.png" alt="Joshi Volleyball" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Joshi Volleyball | `josvolly` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Serve / Receive | A |
| Attack | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin 1 | Select |
| Coin 2 | L |
| Pause (added) | X |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **Crowd and Ball Sounds**: On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks this game as *not working*. It can be played there, but too fast, and without the crowd and the sound of the ball. MAME's notes also list incomplete graphics and small processors that are only partly connected.

**In this core:**

- **Speed:** measured in a [video of a real board](https://www.youtube.com/watch?v=qM_YWJIHQ9o). The picture rate, the processor speed and the tempo of the music follow it.
- **Crowd and ball:** MAME loads a ROM and leaves it silent. It holds eight short recordings. The sound program shows how they are played, and the sound of the video then showed the same pieces in the same order.

**Still a guess or not solved:**

- Loudness of these sounds against the music was measured only roughly. The connection between the small processors follows MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The speed, the crowd and the sound of the ball follow a video of a real board.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/taito/gsword.cpp` | board description | Steve Ellenoff, Jarek Parchanski, Vas Crabb | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* [Video of a real board](https://www.youtube.com/watch?v=qM_YWJIHQ9o) by OBS GAME RESEARCH: speed and sound

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
