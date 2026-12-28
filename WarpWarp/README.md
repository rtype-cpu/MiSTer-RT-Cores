# Warp & Warp / Gee Bee / Bomb Bee / Cutie Q

Namco, 1978 to 1981. An arcade core for MiSTer FPGA.

Namco's first arcade boards: the ball games Gee Bee, Bomb Bee and Cutie Q, the shooters SOS and Navarone, Kaitei Takara Sagashi, and the maze shooter Warp & Warp.

<img src="screenshot.png" alt="Warp & Warp / Gee Bee / Bomb Bee / Cutie Q" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Bomb Bee | `bombbee` |
| Cutie Q | `cutieq` |
| Gee Bee (Europe) | `geebeeb` |
| Gee Bee (Japan) | `geebee` |
| Gee Bee (UK) | `geebeea` |
| Gee Bee (US) | `geebeeg` |
| Kaitei Takara Sagashi | `kaitei` |
| Kaitei Takara Sagashi (Namco license) | `kaitein` |
| Navarone | `navarone` |
| SOS | `sos` |
| Warp & Warp | `warpwarp` |
| Warp Warp (Rock-Ola set 1) | `warpwarpr` |
| Warp Warp (Rock-Ola set 2) | `warpwarpr2` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 4-way stick, 2-way stick or paddle, depending on the game. A spinner, mouse or analog stick works as a paddle |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service, Pause (added), Coin 2 | not set, choose your own buttons |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Colour Film**: On, Off.
- **Monitor**: Colour, Black & White.
- **Paddle Speed**: Normal, Fast, Faster, Slow.
- **Paddle Direction**: Normal, Reversed.
- **Sound Pitch**: Low, High.
- **Service Mode**: Off, On.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

All 13 versions ran on a cabinet with a 15 kHz CRT with an earlier build, and nothing was cut off. This version ran there with Warp & Warp.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of **Navarone** and **SOS** as imperfect, without saying what is wrong. The other games have no such mark.

**In this core:**

- Navarone and SOS: the sound follows MAME, and nothing was added for these two.

**Still a guess or not solved:**

- It has not been compared with a real machine. Whether these two boards had extra sound parts is not known.
- All tones may be an octave too low, in MAME and here. *Sound Pitch (test)* in the menu doubles them, for every game of this core.

This core builds on the work of the MAME authors named below.

## Known issues

- The pitch of the sounds is not certain. The core follows MAME, but the real board may sound an octave higher. The Sound Pitch setting switches between the two.
- The decay times of the sounds are estimates.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/namco/warpwarp.cpp` | board description | Chris Hardy | BSD-3-Clause |
| `src/mame/namco/geebee.cpp` | board description | Juergen Buchmueller | GPL-2.0-or-later |
| `src/mame/namco/warpwarp_a.cpp` | sound | Juergen Buchmueller | GPL-2.0-or-later |

MAME's licence text is in [licenses](licenses).

### Documents

* Intel 8080A data sheet: the processor is written from it

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Grabulosaure, Mike Simone, bellwood420, Kitrinx and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/cpu8080.sv`: 8080A processor, written for these cores

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
