# Equites

Alpha Denshi, 1984. An arcade core for MiSTer FPGA.

Alpha Denshi's 68000 board of 1984 and 1985, with Equites and three other games.

<img src="screenshot.png" alt="Equites" width="336">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Equites | `equites` |
| Equites (Sega) | `equitess` |
| Bull Fighter | `bullfgtr` |
| Bull Fighter (Sega) | `bullfgtrs` |
| Gekisou (Japan) | `gekisou` |
| The Koukou Yakyuu (horizontal) | `kouyakyu` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 8-way stick |
| Button 1 | A |
| Button 2 | B |
| Button 3 | X |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service | Y |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.
- **Music Pitch (FRQ)** moves the pitch of the music a little, like the trimmer on the board.
- **Test Mode at Reset** opens the board's test mode: switch it on, choose Reset, then switch it off again.
- **Save Records** keeps Gekisou's settings and records.

## Tested

Equites ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.19 Hz: coins, both starts, play, pause and flip. The other five versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The pitch of the bongos and the length of the cymbals are guesses.
- The dumps of The Koukou Yakyuu and of Gekisou's protection chip are marked as doubtful.

## Credits and licences

* The core is GPL-3.0-or-later.
* Memory maps, drawing rules, DIP switches and mixing levels: MAME `equites.cpp` and `ad_sound.cpp`
  (BSD-3-Clause, Acho A. Tang, Nicola Salmoria). MSM5232: `msm5232.cpp` (GPL-2.0+, Jarek Burczynski,
  Hiromitsu Shioya). ALPHA-8303: `alpha8201.cpp` and `hmcs40.cpp` (BSD-3-Clause, hap and others).
* `rtl/fx68k/`: 68000 by Jorge Cwik, GPL-3.0.
* `rtl/jt49/`: AY-3-8910 by Jose Tejada, GPL-3.0.
* `sys/`: MiSTer framework.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
