# Rock'n Tread / Rock'n 2 / 3 / 4

Jaleco, 1999. An arcade core for MiSTer FPGA.

Jaleco's music game with a guitar and a drum: press the buttons as the notes reach the line. Five versions, one of them a prototype. An SDRAM module is needed.

<img src="screenshot.png" alt="Rock'n Tread / Rock'n 2 / 3 / 4" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Rock'n 3 (Japan) | `rockn3` |
| Rock'n 4 (Japan, prototype) | `rockn4` |
| Rock'n Tread (Japan) | `rockn` |
| Rock'n Tread (Japan, alternate) | `rockna` |
| Rock'n Tread 2 (Japan) | `rockn2` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick |
| Button 1 | A |
| Button 2 | B |
| Start | Start |
| Coin | Select |
| Service | X |
| Test | Y |
| Pause (added) | L |
| Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Shorter Picture** (added) sends the same picture in 6%, 12% or 16% less time per line, for tubes that hide its ends. It is off at first, and many arcade tubes need it: a line is a little longer than they show.
- **Stereo Mix**: None, 25%, 50%, Mono.
- **Save settings** keeps what the game stores, when the menu is opened or at once.
- **H Position** (added) moves the picture on a CRT.

## Tested

All five versions ran on a cabinet with a 15 kHz CRT with an earlier build. This version ran there with Rock'n Tread at 15.63 kHz and 59.41 Hz: a song and pause were fine. On one 15 kHz tube turned clockwise, the whole picture was visible with Flip Screen, Shorter Picture at 16% and H Position +3. At 12% it only just fitted.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Known issues

- Sprites appear one picture later than in MAME. Which is right is not known.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/jaleco/tetrisp2.cpp` | board description | Luca Elia | BSD-3-Clause |
| `src/mame/jaleco/jaleco_ms32_sysctrl.cpp` | board description | Angelo Salese, Alex Marshall | BSD-3-Clause |
| `src/mame/jaleco/ms32_sprite.cpp` | board description | Luca Elia, David Haywood, Paul Priest | BSD-3-Clause |
| `src/devices/sound/ymz280b.cpp` | sound | Aaron Giles | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

No schematics or manual of the board are named in the core's records.

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/sdram`: SDRAM controller, adapted from Sorgelig's sdram.v, GPL-3.0-or-later

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
