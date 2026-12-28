# Night Mare

E.F.O., 1982. An arcade core for MiSTer FPGA.

A Spanish maze game: help Chuby through the maze and past the insects, with ink as the weapon.

<img src="screenshot.png" alt="Night Mare" width="336">

A maze during play, with the colours of the original board. The picture was drawn by the core in simulation.

## Versions

| Game | MAME set |
| --- | --- |
| Night Mare (Spain) | `nightmare` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | stick |
| Ink | A |
| Jump | B |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Coin, second slot | X |
| Pause (added) | L |
| Service, Tilt | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Refresh Rate**: the original rate is 50 Hz, which many arcade monitors don't hold. 54 Hz and 60 Hz are added and make the game about 8% and 19% faster.
- **Colors**: the original board's colours or MAME's.
- **Shorter Picture** (added) sends the same picture in 6% or 12% less time per line, for tubes that hide its edges.
- **H Position and V Position** (CRT Position menu, added) move the picture on a CRT.
- **Save Settings and Scores** saves both at once. They are also saved when the menu is opened.

## Tested

Ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.66 Hz, set to 60 Hz: full games, start of a two-player game, pause and flip.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- The refresh rate of the original board is not known for certain. 50 Hz follows MAME.
- The speech is the only sound the game has.

## Credits and licences

GPL-3.0-or-later. The framework in `sys/` is from the MiSTer project. The speech chip follows MAME's BSD-licensed
description, see `licenses/`.

The full licence is in [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
