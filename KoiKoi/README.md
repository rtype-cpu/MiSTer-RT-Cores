# Koi Koi / Koi Koi Part 2

Chubukiko / Best Data System, 1982. An arcade core for MiSTer FPGA.

Hanafuda, the Japanese flower card game, on two versions of a board from 1982. Koi Koi is played for credits, Part 2 against the computer or a second player. The text is Japanese.

<img src="screenshot.png" alt="Koi Koi / Koi Koi Part 2" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Koi Koi (Japan) | `koikoi` |
| Koi Koi Part 2 (Japan) | `koikoip2` |

The game is made for an upright monitor turned counter-clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Choose a card | Left and right |
| Play Card | A |
| Draw | B |
| Koi | X |
| Take Score | Y |
| Double Up | L |
| Start / Deal | Start |
| Coin 1 | Select |
| Bet | R |
| Small, Big, Coin 2, Coin 3, Change Side, Credit Out, Books, Key Test, Memory Test, Pause (added) | not set, choose your own buttons |

**Playing with a stick (added):** the board has a panel with twenty keys for each player. Here left and right choose a card, whose number is shown inverted, and Play Card plays it. In Part 2, Yes (スル) goes on and No (シナイ) stops. On a keyboard the cards are A to H, as in MAME.

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Pause in this menu** (added): On, Off.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

Koi Koi ran on a cabinet with a 15 kHz CRT at 15.63 kHz and 61.03 Hz: coins, start and 11 minutes of play were fine. Part 2 has only run in simulation, and two players have not been tried. On one 15 kHz tube turned clockwise, the picture fitted at H Position -4, with the top bar cut a little.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## Not working in MAME: how it was made to work

**In MAME 0.289:** MAME marks Koi Koi as *not working*: its inputs are read the wrong way round and its keys have other numbers than those of Part 2, so it can't be played. Both games are marked with wrong colours, and Part 2 lacks the keys of the second player.

**In this core:**

- **Inputs:** the program of Koi Koi expects its coin and service inputs the other way round. The core gives them to it that way.
- **Keys:** the panel is a plain matrix of rows and columns, with its own numbers in each game. Both players' keys are there.
- **Colours:** MAME uses a table made by hand in place of a PROM it takes for missing. There may never have been one, because a PAL on the board makes the colours of the strips by itself, and the core uses the equations of that PAL.
- **Flip screen:** MAME calls this switch of Part 2 unknown. The program shows what it does.

**Still a guess or not solved:**

- The other colours come from a video of a real machine, because the PALs that make them were badly read out.
- The processor runs at crystal / 6, as on a related board. MAME has crystal / 4 and calls it unverified. The video fits the slower speed best.

This core builds on the work of the MAME authors named below.

## Known issues

- All colours other than the strips behind the cards were measured in a video of a real machine. No video of Koi Koi is known, so it has the colours of Part 2.
- The speed of the processor and the picture timing are taken from related boards. They agree with the video.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/sanritsu/koikoi.cpp` | board description | Tomasz Slanina, David Haywood | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Video of a real Koi Koi Part 2 machine: colours, speed and picture rate
* The board's PALs, as read out for MAME: colours of the strips

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/T80`: Z80 by Daniel Wallner, with later work by MikeJ (Mike Johnson), Sean Riddle, TobiFlex and Sorgelig, BSD style licence in the files
* `rtl/jt49`: AY-3-8910 by Jose Tejada, GPL-3.0. Changes, if any, are marked in the files.

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
