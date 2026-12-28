# Monkey Magic

Nintendo, 1979. An arcade core for MiSTer FPGA.

Nintendo's ball and paddle game of 1979: hit the monkey's face away.

<img src="screenshot.png" alt="Monkey Magic" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Monkey Magic | `mmagic` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | paddle |
| Serve | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **P2 Picture** (added): Cocktail, Upright.
- **P2 Controls**: Own, Shared with P1.
- **Line Rate**: 16.0 kHz, 15.7 kHz (added).
- **Spinner Speed**: 100%, 200%, 400%, 50%.
- **Spinner Direction**: Normal, Reversed.
- **Pad Speed**: Normal, Slow, Fast, Faster.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. It plays recordings.

**In this core:**

- **Sound:** the core makes the eight sounds itself. Their pitches and lengths were measured on MAME's recordings. No recording is in the core.

**Still a guess or not solved:**

- No schematic was found, so how the board made the sounds is a guess.

This core builds on the work of the MAME authors named below.

## Known issues

- The eight sounds are the core's own guess. No schematic of the sound circuit is known, and MAME only plays recordings.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/nintendo/mmagic.cpp` | board description | Dirk Best | GPL-2.0-or-later |

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
