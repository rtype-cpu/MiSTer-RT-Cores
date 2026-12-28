# Marine Date: technical notes

Core for the arcade game Marine Date (Taito, 1981), boards MGN00001 to MGN00003.
Written from the behaviour of the game program and the notes in the MAME driver (marinedt.cpp).
No schematics are known.

**Status in MAME: "not working" in the game list this core was made from (MAME 0.276).** The source of
MAME 0.289 no longer marks it so: it says imperfect colours and no sound. This core was compared with 0.289.

- Z80 at 2.497 MHz, 32 x 32 characters, two objects of 32 x 32 pixels, a sea with a colour gradient
- PC3259 collision chip: watches the picture and keeps the place of the first touch
- 256 x 224 picture on an upright monitor turned clockwise, 15.6 kHz, 59.6 Hz
- Trackball: mouse or trackball, analogue stick or pad

ROMs are not included. The .mra file needs `marinedt.zip` as MAME names it.

## Playing

Roll the octopus to its girlfriend at the goal. A short push is a shot, as in golf: the octopus keeps
rolling, bounces off walls, and each level has a par. The harder the push, the longer it rolls.
Ink stops a shark.

Buttons: Ink, Start 1P, Start 2P, Coin 1, Coin 2, Service, Tilt, Pause.
With the Cabinet switch on Upright both controllers work for both players, on Cocktail each player has one.

Options of this core that the board does not have:

- **Flip Screen (added)** turns the finished picture for a monitor turned the other way.
- **Shorter Picture (added)**, under CRT Position, off by default: for tubes that hide the ends of a line, which are
  the top and bottom of this game. The 256 pixels of a line are sent in 15/16 (6%) or 7/8 (12%) of their time, in the
  middle of their old place. Both rates and the sync pulses stay, and the game does not notice. The picture comes one
  line later from a small buffer, and so does its sync.
- **Music (invented sound)**, off by default, see below.
- **Stick Speed** and **Trackball Speed**.

## Switch called "Unknown" in MAME

Switch 1 of the second block sets the score for the one extra life: 10000 points when off, 5000 when on.
The program compares the score with 9990 or 4990 at address 2D25, and in MAME the life is given at these
scores too. The .mra file calls it Bonus Life.

## Coin slot 2 with several coins for a credit

The settings 2 to 9 coins for a credit do not work in slot 2: the program always wants 24 coins, in MAME and
here. At address 22AB it has `3E 18` (ld a,18) where the same routine for slot 1 has `2E 14` (ld l,14). With
`2E 18` it would work, so this is either an error of the program or one wrong bit in the ROM copy (mg05).
The core runs the ROM as it is.

## Guessed, not known from the board

| What | Here | Why |
|---|---|---|
| Sound | silent | The sound board is analogue and no schematic was found |
| Music option | off | The notes are the ones the program sends to port 5. Pitch, sound and loudness are invented. There are no effects |
| Picture size | 320 x 262 clocks | From Taito's Crazy Balloon (same crystal, same PC3259 chip). MAME uses 328 x 263 and marks it as unverified |
| Sync position | centred | |
| Colours | as in MAME | The resistors are not known, MAME matched them by eye |
| Sea gradient | as in MAME | The place of each step is a guess; PROM mg17 holds the shades |
| Behind the upper score letters | black | PROM mg17 has shades for the 192 lines of the play field and black outside. In MAME the letters stand on bright blue |
| Moment of the interrupt | one processor clock before the vertical blank | Gives the same random numbers as in MAME, which are taken from the processor's R register |
| PROM mg16 | not used | It holds a rounded shape, 16 lines of 8. Bit 2 of port 0D could switch it on, but the program never sets that bit, in no test run either |
| Colours 10-1F of PROM mg14 | not used | Perhaps the same unused function |
| Collision area | the middle 9 x 9 pixels of the octopus | MAME's estimate, "experimental" |
| Place of the objects | 4 pixels, 1 line late | MAME's estimate. The program moves its limits by 5 pixels in the flipped picture, which fits |
| Port 0E | ignored | The program writes to it in every loop, so it is probably a watchdog. Its time is not known |

## Simulation

`sim/build.sh` needs Verilator 5 and GHDL. `sim/mame_frames.lua` records the same things in MAME, and
`sim/compare.py` compares them. The input `mame` gives the board the frame length of MAME for that; it is
0 in the core. `sim/unit_tests.sh` checks the sync at every picture position, the controls and the music.

## Licence

GPL-3.0-or-later. T80 by Daniel Wallner and others (BSD), framework by Alexey Melnikov and others (GPL).
