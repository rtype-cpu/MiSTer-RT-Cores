# Futari Mahjong Ron II: technical notes

二人麻雀 RON II (Sanritsu, 1981): two player mahjong on a vertical screen, against the machine or against each other.
Sets `ron2` and `ron2a` of MAME 0.289.

**MAME status: listed as not working.** MAME 0.289 plays the game, but with wrong colors and imperfect sound. This core has
the colours of the real board, worked out from its PROMs and compared with photos, and the four spoken words that MAME
lacks. What is still a guess is listed below.

Copy the .rbf to `_Arcade/cores`, the .mra files to `_Arcade` and your own `ron2.zip` (with the folder of set 2 in it, or
`ron2a.zip` next to it) to `games/mame`. No ROM is part of this core. The voice ROM is taken from set 2 for both sets,
because the dump of it in set 1 is only the second half.

## Controls

The board has a mahjong panel for each player: A to N, Pon, Chi, Kan, Reach, Ron, and two that MAME does not name:
Open Reach, and Nine Tiles (call off the hand because of nine different ones and honours, only before the first discard).

With a stick (each player has their own): left and right choose a tile, whose letter turns red in the picture. The first
button presses it, and the marker goes back to N. Pon, Chi, Kan, Reach, Ron are the next five buttons. Open Reach and Nine
Tiles can also have buttons.

The game asks next to the tiles. "Tsumo, Pon, Chi" (ツモ・ポン・チーセヨ): N draws a tile, so just press the first button, or take
the discarded one with Pon or Chi. "Discard" (ステハイセヨ): choose a tile and press it.

With a keyboard (player 1), as in MAME: A to N, Alt Pon, Space Chi, Ctrl Kan, Shift Reach, Z Ron, 1 and 2 start, 5 coin.
Also O Open Reach, 9 Nine Tiles, P Pause. The marker goes away when a letter is typed.
Pause begins and ends below the last line of the picture, so it always lasts whole pictures and no interrupt gets lost.
A new CRT position counts from there too, so moving the picture never cuts a sync pulse.

The board has one coin switch, no lockout, no service button and no tilt. A coin counts once, however long it is held.
A coin dropped before the last one is counted, or during Pause, is kept and counted next. The board would lose it.

## Added, not on the board

* The marker and the play with a stick
* A short press is held for 0.3 s: while it waits, the program looks at the panel only once in 16 pictures
* Flip Screen: the board has no switch for it
* CRT Position, Shorter Picture (below), Pause, the other values of Z80 Clock and Voice Speed

## If both ends of the picture are cut

The picture is 256 dots of 328, 49.65 us of each line. On an upright screen that is the height, and some monitors do not show
all of it. Shorter Picture sends the same 256 dots faster, in 46.6 us (6%) or 43.5 us (12%), with all dots and the same sync.
It is not on the board, and it is off by default. H Position then moves the picture to the middle: with Flip Screen on, on a
monitor that turns clockwise, a higher H Position moves the picture down.

## The switches

Eight, all read by the program. MAME knows three of them.

| switch | |
|---|---|
| 2 Players | Against Each Other, or Take Turns against the machine |
| Your Time, 1 Player | 50, 70, 90, 110 s for the 30000 points (100 points in 10, 14, 18, 22 pictures) |
| Your Time, 2 Players | 120, 150, 180, 210 s (24, 30, 36, 42 pictures) |
| Loser of a Drawn Win Pays | All, or Own Share: a half or a third, as if there were four players |
| 2 Players Cost (set 1) | 1 or 2 credits; 2 is the manual's factory setting and the default here |
| Open Reach Scores (set 2, the same switch) | whether an open reach (オープンリーチ) counts as a scoring hand of its own. Read from the program. In set 2 a game of two players always costs 2 credits |
| Coinage | 1 or 2 credits for a coin |

## What is known about the board

No schematic is known. The chips come from photos of boards, the rest from the program, the PROMs and photos of the picture.

| | this core | source |
|---|---|---|
| Z80 (D780C) | 1.934 MHz | **guess**: crystal 15.468 MHz / 8. The chip is the 2.5 MHz type, and PROM 6C has a line with this period. MAME: 3.867 MHz (menu: Z80 Clock) |
| Picture | 5.156 MHz dots, 328 x 262, 256 x 224 visible, 15.720 kHz, 60.00 Hz | **guess**: the PROMs 6B and 6C make a cycle of 24 clocks for 8 dots, and only 41 x 262 of them give 60 Hz with this crystal. MAME: 61.04 Hz |
| Place of the sync | | **guess** |
| 8035, AY-3-8910 | 3.579545 MHz, and a third of it at the AY | crystal on the board; T0 of the 8035 as in MAME |
| Colours | red, blue and green from bits 0, 1, 2 of the PROMs 2N and 2M | read from the PROMs, fits all colours on the photos |
| A dot that has colour 0 in the upper layer | black, covers the lower layer | **guess** |
| Voice | delta modulation, 16 kHz, first bit is bit 7 | one bit chain (74LS151, 74LS74) and four pages table in the 8035's program. The rate is a **guess**: on the board a 555 with a trimmer sets it (menu: Voice Speed). Filter and loudness are **guesses** |

## Differences from MAME

* Colours. MAME uses four fixed ones.
* Port 2 of the 8035: bit 7 is BC1 and bit 6 BDIR of the AY-3-8910, bits 3 to 6 are the number of the sound. MAME misses
  the writes to the two ports of the AY that start the voice.
* Bit 6 of the number is also an output of the 8035, low nearly all the time. The program needs the bit from the Z80 all the
  same (sounds 8 to 11), so the Z80 wins here. **Guess**: how the board does it is not known.
* Port 0, written after each counted coin, lets go of a coin flip-flop: **guess**, from the program. Without it a coin would
  count again every 7 pictures. MAME makes a short pulse of the coin instead.
* The AY-3-8910 is reset together with the 8035, which stands still while nobody plays: **guess**.
* No waiting of the Z80 for the picture memory: **guess**.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, `rtl/jt49` by Jose Tejada, see the files. `sys` is the MiSTer
framework.
