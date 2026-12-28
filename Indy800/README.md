# Indy 800

Kee Games (Atari), 1975. An arcade core for MiSTer FPGA.

Eight cars, eight steering wheels and no processor at all: Kee Games' racing table of 1975, rebuilt chip by chip. MAME lists it without a picture.

<img src="screenshot.png" alt="Indy 800" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Indy 800 | `indy800` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way horizontal stick |
| Gas | A |
| Brake | B |
| Horn | X |
| Coin | Select |
| Start (Panel) | Start |
| Pause (added) | L |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Player 1 drives**: Near Side (3 or 7), 1 Blue, 2 Red, 3 White, 4 Light Blue, 5 Green, 6 Yellow, 7 Peach, 8 Purple.
- **Play Time**: 120 s, 96 s, 71 s, 170 s.
- **Games start by**: Coins, Panel (Start).
- **Panel: Cars let in**: Paid, All Eight.
- **Volume Switch**: Full, 1/2, 1/4, 1/8.
- **Test Jumper**: Off, Dots, White, Black.
- **Pad Steering**: Full, 3/4, 1/2, 1/4.
- **Analog Stick**: On, Off.
- **Spinner Speed**: 100%, 200%, 50%, 25%.
- **Spinner Direction**: Normal, Reversed.
- **Pause in Menu**: Off, On.
- **CRT H Position and CRT V Position** (added) move the picture on a CRT.

## Tested

Ran on a cabinet with a 15 kHz CRT: driving works, laps count, and nothing was cut off. Other cars, the end of a game and sound have not been tried there.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks this game as *not working*. It has only the list of ROMs: no circuit, no picture, no sound. The game has no processor and no program, only logic chips.

**In this core:**

- **The circuit was built from the schematics in the manual,** chip by chip: the central board and eight equal car boards.
- **To check it,** the manual's circuit was also typed into a private copy of MAME, and the pictures were compared.
- **Two of the four PROMs were never dumped.** They were made again from the manual's drawings of the track, the check points and the score places.

**Still a guess or not solved:**

- A real PROM may differ in a dot. Sound levels, colours and the speed of the wheel are estimates.

This core builds on the work of the MAME authors named below.

## Known issues

- Two of the four PROMs were never read out. The track and the check points are recreated from the drawings in the manual, so a real PROM may differ in a dot. The data are in the game file.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/atari/atarittl.cpp` | board description | Fabio Priuli, Scott Stone, Couriersud, Felipe Sanches, Andrei I. Holub | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Indy 800 manual TM-026, Kee Games / Atari: schematics of the central board and the car boards, and the drawing of the track

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
