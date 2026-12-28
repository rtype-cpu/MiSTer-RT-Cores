# 4nin-uchi Mahjong Jantotsu: technical notes

4nin-uchi Mahjong Jantotsu (Sanritsu, 1983), four player mahjong on a vertical screen. One player against three computer
players, or two players against two. Runs the set `jantotsu` of MAME 0.276.

Copy the .rbf to `_Arcade/cores`, the .mra file to `_Arcade` and your own `jantotsu.zip` to `games/mame`. No ROM is part
of this core.

## Controls

The board has a mahjong panel for each player: A to N, Pon, Chi, Kan, Reach, Ron, Nagare, Yes, No.

With a stick (each player has their own): left and right choose a tile, whose letter turns red in the picture. The first
button presses it, and the marker goes back to N. Pon, Chi, Kan, Reach, Ron are the next five buttons. Up is Yes, down is
No, and they and Nagare can also have buttons.

The game asks in the corner next to the tiles. "Tsumo, Pon, Chi" (ツモ・ポン・チーセヨ): N draws a tile, so just press the first
button, or take the discarded one with Pon or Chi. "Discard" (ステハイセヨ): choose a tile and press it.

With a keyboard (player 1), as in MAME: A to N, Alt Pon, Space Chi, Ctrl Kan, Shift Reach, Z Ron, S Nagare, Y Yes, O No,
1 and 2 start, 5 and 6 coins. P is Pause. The marker goes away when a letter is typed.

The program counts a coin when the button is let go, however long it was held.

## Added, not on the board

* The marker and the play with a stick
* Flip Screen: the board has no switch for it
* CRT Position, and Pause

## What is known about the board

No schematic is known. Everything below comes from the parts list in MAME and from the program itself.

| | this core | source |
|---|---|---|
| Z80 | 4.608 MHz | crystal 18.432 MHz, division as in MAME |
| Sound | two SN76489A at 3.072 MHz, MSM5205 at 384 kHz, 6 kHz samples | the same |
| Picture | 6.144 MHz dots, 384 x 264, 256 x 224 visible, 16.000 kHz, 60.61 Hz | the usual use of this crystal, not measured |

## Differences from MAME

* Port 7 bit 0 switches the interrupt. MAME says unknown. The program takes the bit away at the start of its interrupt, sets
  it at the end, and first sets it when its start is done. In MAME the interrupt runs from the first picture on.
* Port 2 chooses a spoken word and stops the last one, port 3 starts it 0.7 ms later. In MAME port 2 starts it and port 3
  does nothing.
* Port 7 bit 1 off makes the picture black. MAME keeps the last picture.
* Picture rate 60.61 Hz, MAME uses 60 Hz.
* The switch for the time counts evenly: 30, 50, 70 ... 170 seconds for the 25000 points. MAME has 50 and 70, and 130 and
  150, the wrong way round. For two players the program has the same eight values, not MAME's 100 to 240.
* What MAME calls Difficulty is how long the computer players wait, in eight steps from 208 to 12 pictures. MAME names three
  of them.

* Speech page FF, in the word table of players 2 and 4, lies above the 8 KB of its ROM. The core reads the ROM again there
  (address line 13 is not connected), a quiet sound of 0.08 s. MAME has zeros there, which give a louder thump. A guess;
  it did not come up in any test game.

Not certain: bits 7 and 6 of port 1. The program takes its interrupt only when they read 10. MAME's background colours come
from the switches at that place; the program never uses the fourth picture plane, so the colour sets of the PROM fit that.

## Pause and position

A pause and a new H or V Position begin in the middle of a picture. A pause lasts a whole number of pictures and changes
nothing in the game; no sync pulse is cut when the position changes. `sim/tb_final.cpp` checks both.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, see the files. `sys` is the MiSTer framework.
