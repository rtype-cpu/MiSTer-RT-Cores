# Equites

Alpha Denshi, 1984. An arcade core for MiSTer FPGA.

Alpha Denshi's 68000 board of 1984 and 1985, with Equites and three other games.

<img src="screenshot.png" alt="Equites" width="336" height="448">

A MiSTer screenshot, taken during play.

<img src="screenshot_2.png" alt="Equites" width="336" height="448">

Bull Fighter, a MiSTer screenshot taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Equites | `equites` |
| Equites (Sega) | `equitess` |
| Bull Fighter | `bullfgtr` |
| Bull Fighter (Sega) | `bullfgtrs` |
| Gekisou (Japan) | `gekisou` |
| The Koukou Yakyuu (horizontal) | `kouyakyu` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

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

Equites ran on two cabinets with 15 kHz CRTs at 15.63 kHz and 59.19 Hz: coins, both starts, play, pause and flip. Bull Fighter and Gekisou ran on one of them. The other three versions have only run in simulation.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of all these games as imperfect, and the graphics of **Gekisou** too. It plays recordings for the drums.

**In this core:**

- **Drums:** the core makes the bongos, cymbal and hi-hat itself, without recordings. Their pitches and lengths follow the schematic of the sound board, which MAME does not model.
- **Bass and speech:** the bass notes die away, and the speech goes through its filters, as in the schematic. This differs from MAME.
- **Moving objects** no longer run one picture ahead of the background.

**Still a guess or not solved:**

- Two details of the sound board are left out: a small part of the bass drum and the depth of the vibrato. The pitch of the music was set by a trimmer on the board.

This core builds on the work of the MAME authors named below.

## Known issues

- The sound follows a redrawn schematic. It has not been compared with a real machine.
- The dumps of The Koukou Yakyuu and of Gekisou's protection chip are marked as doubtful.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/alpha/equites.cpp` | memory map, drawing rules, DIP switches | Acho A. Tang, Nicola Salmoria | BSD-3-Clause |
| `src/mame/alpha/ad_sound.cpp` | sound board and mixing levels | Acho A. Tang, Nicola Salmoria | BSD-3-Clause |
| `src/mame/alpha/alpha8201.cpp` | wiring of the protection chip | hap | BSD-3-Clause |
| `src/devices/cpu/hmcs40/hmcs40.cpp` | processor inside the protection chip | hap | BSD-3-Clause |
| `src/devices/sound/msm5232.cpp` | MSM5232 tone generator | Jarek Burczynski, Hiromitsu Shioya | GPL-2.0-or-later |
| `src/devices/cpu/i8085/i8085.cpp` | flags of the 8085 | Juergen Buchmueller, Roberto Fresca, Grull Osgo | BSD-3-Clause |
| `src/devices/machine/i8155.cpp` | timer of the 8155 | Curt Coder, AJR | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Intel MCS-80/85 Family User's Manual: machine cycles of the 8085
* Hitachi HMCS40 data book: the protection chip's processor
* Alpha Denshi sound board 59 MC 07, [schematic redrawn in 2008, revision 1.1](https://arcarc.xmission.com/Videogame/ADK/_General/Alpha%20Denshi-sound%20board.pdf): drums, bass, filters and levels
* Champion Baseball, drawing 834-5210-01 (related board): the number of lines, used as a check

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/fx68k`: 68000 by Jorge Cwik, GPL-3.0
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0, with a volume table added: volume levels from Matthew Westcott's public domain measurement of the chip

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
