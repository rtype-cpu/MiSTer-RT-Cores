# Block Fever

Nintendo, 1978. An arcade core for MiSTer FPGA.

Nintendo's ball and paddle game of 1978.

<img src="screenshot.png" alt="Block Fever" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Block Fever | `blockfvr` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | paddle |
| Serve | A |
| Start, 1 player | Start |
| Start, 2 players | X |
| Coin | Select |
| Game Select | Y |
| Pause (added) | L |

## Settings

- **Color Overlay**: On, Off.
- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **P2 Picture** (added): Cocktail, Upright.
- **P2 Controls**: Own, Shared with P1.
- **Line Rate**: 16.0 kHz, 15.7 kHz (added).
- **Game Select**: A, B, C.
- **Spinner Speed**: 100%, 200%, 400%, 50%.
- **Spinner Direction**: Normal, Reversed.
- **Pad Speed**: Normal, Slow, Fast, Faster.

## Tested

Ran on a cabinet with a 15 kHz CRT: coins, start, play and pause were fine. Nothing was cut off.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound as imperfect. The game plays there.

**In this core:**

- **Tones** are taken from the picture counters of the board. They come within 0.1% of the pitches that MAME has as measured.

**Still a guess or not solved:**

- No schematic was found. The shape of the tones is taken from MAME.

This core builds on the work of the MAME authors named below.

## Known issues

- The shape of the tones follows MAME and is not known from the board.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/nintendo/blockfvr.cpp` | board description | smf | BSD-3-Clause |

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig) and others, GPL

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
