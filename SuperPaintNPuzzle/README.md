# Super Paint 'N Puzzle

Century Vending / Green Concepts International, 1994. An arcade core for MiSTer FPGA.

Colour a picture as it was before, or put a sliding puzzle in order. The machine has a touch screen and ten colour buttons. MAME lists this game as not working.

<img src="screenshot.png" alt="Super Paint 'N Puzzle" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Super Paint 'N Puzzle | `pntnpuzls` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Touch | A |
| Previous Color | X |
| Next Color | B |
| Coin 1 | Select |
| Coin 2 | L |
| Service Switch | R |
| Pause (added) | Start |
| White, Yellow, Green, Blue, Red, Pink, Light Blue, Light Green, Brown, Tan | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pointer** (added): On, When used, Off.
- **Mouse/Trackball Speed**: Normal, Slow, Fast, Fastest.
- **Stick Speed**: Normal, Slow, Fast, Fastest.
- **Loudspeaker Tones**: On, Off.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks this game as *not working*. Its clock runs at half speed and its samples play at the wrong speed.

**In this core:**

- **Timers:** the program gives them the usual numbers of a PC, so they were connected the way those numbers fit. A second then lasts a second, and the samples play at their own speeds.

**Still a guess or not solved:**

- The wiring comes from the program, not from a schematic. The processor speed and the loudness of the simple tones are guesses.
- The ticket and card dispensers are not imitated. Leave them switched off.

This core builds on the work of the MAME authors named below.

## Known issues

- The wiring of the timers and the sound was worked out from the program. The guesses are listed in the technical notes.
- A pointer for stick, mouse or trackball replaces the touch screen.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/misc/pntnpuzls.cpp` | board description | Angelo Salese, Carl | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/spk286`: 80286 by Aitor Gómez García, MIT licence

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
