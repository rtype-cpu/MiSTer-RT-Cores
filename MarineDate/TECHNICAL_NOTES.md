# Marine Date: technical notes

Core for the arcade game Marine Date (Taito, 1981), boards MGN00001 to MGN00003.
Written from the behaviour of the game program and the notes in the MAME driver (marinedt.cpp).
No schematics of the whole game are known. The lower board has the numbers AA017779 and CLN00002 in the board list of
the MAME driver. By these numbers and its parts it is the processor board ("C.L.-CPU") of Taito's Crazy Balloon. The
drawings of that game are online, see
"The octopus and the reefs".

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
- **Octopus Touch**, MAME by default. Round (guess) is a repair made for this core, see "The octopus and the reefs".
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

## The octopus and the reefs

MAME's notes say that the octopus sometimes gets stuck and dies although moves are left. This was studied in
simulation on 2026-12-29 and 30, in 25 hours of play by random and planning players.

**What happens.** When he stops, his picture changes from swimming to resting. The resting pictures have pixels where
the swimming ones have none. If a new pixel touches a reef, the program (10D4) puts him back on the same spot in every
picture, although the water beside him is open. Shots hardly ever get him out. After a wait the shark comes, or deeper
down the mermaid pulls him free. That made 18 of 1964 lost lives, less than one an hour.
A second kind: he comes to rest at the side walls just under the surface and the program calls the shark (0F6C),
6 of 1964. It is not known whether that one is meant.

**What was tried.** [Crazy Balloon's drawings](https://www.arcade-museum.com/manuals-videogames/C/CrazyBalloon.pdf)
(pages 51 and 54 of the file) show how its PC3259 is wired. This processor board has places for three character ROMs.
Crazy Balloon fits only one, and only that one makes the signal MVID for the PC3259. Marine Date fits all three, but its
PC3259 chips sit on the middle board, of which no drawing is known. With one ROM only (mg11 here) parts of the reefs
become open water and some of the deaths stay. With the whole octopus in place of his
middle he is caught in his own foam. So neither is likely for this board, unless it was wired differently.

**Octopus Touch: Round (guess).** PROM mg16, which MAME does not use, holds a disc of 8 x 8 pixels with the place and
size of his head. With this option the disc touches the characters, in any plane, in place of the middle 9 x 9 pixels
of his picture. The touch between him and the second object stays as it is. In the same 25 hours nobody was shut in
at a reef, and of 5940 slow shots all over the 99 levels none ended so, against 38 with the MAME area.
The deaths just under the surface at a side wall stay.

This is a guess and a repair, not known original behaviour:

- No paper and no measurement links the PROM to the collision chip.
- Bit 2 of port 0D, which may be its switch, is never set. The program has a routine to set it (055A), but nothing
  calls it. The routine that clears it (0560) runs once at the start.
- It only shows that these deaths go away in simulation.

With the option on MAME, every port write and all of the work RAM and character RAM are the same as in the first
release (2026-12-27), in four simulated plays. The option uses status bit 14, which was free before, so saved settings keep their meaning.
A drawing of the middle board, or a check of the lines from PROM mg16 (4E) to the PC3259, would settle it.

## The plants of level 2

In the first third of a second of a level the two pink plants on the sea floor are not there yet. The program draws
them last: a counter (402B) starts at 0 with the level and they come when it reaches 16. A pause can freeze such a picture.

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
| PROM mg16 | not used, or the octopus's collision shape with Octopus Touch: Round | It holds a disc, 16 lines of 8. Bit 2 of port 0D could switch it on, but the program never sets that bit |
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
