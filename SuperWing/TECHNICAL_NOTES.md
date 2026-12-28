# Super Wing: technical notes

Super Wing (Wing, 1985), a vertical video pinball game. MAME set `superwng`. **The game is marked "not working" in MAME**, and this
core does not change that: one program ROM of the only known dump is damaged and the two colour PROMs have never been read.

Copy the .rbf to `_Arcade/cores`, the .mra files to `_Arcade` and your own `superwng.zip` to `games/mame`. No ROM is part of this core.

## Two .mra files

* `Super Wing (not working in MAME).mra` is the normal one. It uses the ROMs exactly as they were dumped. The first table and the
  bonus round play. When the game goes on to the second table it crashes, exactly as in MAME: a screen full of rubbish, then the
  title again. ROM 6.8s holds the program of that table and its dump is bad.
* `Super Wing (reconstructed ROM 6.8s, not working in MAME).mra` changes 221 bytes of ROM 6.8s while it is loaded. The second table then
  plays. **This is a reconstruction worked out from the program, not a dump of a real chip.** All bytes and the reason for each are at the
  end of this file. A good dump of 6.8s would make this file unnecessary.

## Controls

| Button | |
|---|---|
| Left Flipper, Right Flipper | also stick left and right (added) |
| Shoot | hold it to pull the plunger, let go to shoot; also stick down (added) |
| Tilt | nudges the table |
| Start 1P, Start 2P, Coin 1, Coin 2 | |
| Pause | added; L3 on the pad unless set otherwise |
| Payout | button inside the cabinet, only used with Payout Mode "Credits on Button" |

With Cabinet on Cocktail the second player uses the second controller and the picture turns for them.

A coin button gives the game one pulse of 0.1 s however long it is held (added). The program takes away all credits when coin switch 1
stays closed for 0.4 s, a guard against cheating.

## Added, not on the board

* Flip Screen: turns the whole picture by 180 degrees. The board turns it only for player 2 of a cocktail cabinet.
* CRT Position, and Pause. Coins put in during a pause are given to the game after it.
* Coin Hopper: an imitation of a hopper that is never empty. Without it the payout settings stop the game with "HOPPER EMPTY", as in
  MAME. Set it to None for MAME's behaviour. It does nothing in the default setting of the switches.

## Switches

MAME calls most of them "Unknown". Their meaning was read from the program.

| Switch | Meaning |
|---|---|
| 1, bit 0 | which level the coin sensor of the hopper gives |
| 1, bit 1 | Tilt: with "Yes" the third of three quick nudges ends the ball, with "Never" they do not |
| 1, bit 2 | lamps and targets go back with each new ball, or stay |
| 1, bit 3 | Cabinet |
| 1, bits 4, 5 | scores that win a credit: the first one, then again each time so much is added. Only with a Payout Mode |
| 1, bit 6 | payout by plain pulses or by a hopper with sensor |
| 1, bit 7 | 3 or 5 balls |
| 2, bits 0 to 3 | coins and plays of both slots |
| 2, bits 4, 5 | what a win pays |
| 2, bits 6, 7 | scores for an extra ball, the first and then each |

## What is guessed

No drawing of the board is known.

| | this core | source |
|---|---|---|
| Processors | Z80 at 3.072 MHz (game) and 1.536 MHz (sound) | MAME, from the crystal of 18.432 MHz; the dividers are a guess |
| Sound chips | two AY-3-8910 at 1.536 MHz, equally loud | MAME, dividers and levels are a guess |
| Dot clock and picture | 6.144 MHz, 384 dots x 264 lines, 16.000 kHz, 60.61 Hz, sync 32 dots and 8 lines | guess, as on Crazy Climber, whose crystal and picture size are the same. MAME: 60 Hz |
| Sound tempo | 4 ticks in each picture, from the line counter (242.4 Hz) | 240 Hz in MAME, a guess there too |
| Colours | the 64 values MAME made up | both PROMs (82s123.11j and 11m) are not dumped |
| Weights of the colour outputs | 1k, 470 and 220 ohm | MAME, a guess |
| PROM tbp24s10.11c | not used | its purpose is not known, MAME does not use it either |
| Coin hopper | a coin every 0.3 s | made up, the program accepts anything from about 0.13 s to 4 s |
| A185, bit 4 of the colour memory | no effect | purpose not known |
| ROM 6.8s | second .mra: 221 bytes | see below |

The colours are data in the .mra files (last part of the ROM image). Once somebody reads the two PROMs they can replace it without a new core.

## Differences from MAME

* Picture rate 60.61 Hz instead of 60 Hz. The sound tempo follows it. The speed of the ball does not: the program moves it in a loop
  that runs freely.
* The picture is drawn line by line while the program runs. MAME draws all of it at the end.

## Tests

`sim/` holds the test bench. It runs the core next to a log of MAME 0.289 and compares every write to the ports and to the sound chips,
all memory at the end of each picture, and the picture itself. `sim/tb.cpp` and `sim/mame_log.lua` say how to use it. `sim/pause.sh` plays
with random pauses and coins, `sim/controls.sh`, `sim/timing.sh` and `sim/chips.sh` test the buttons, the sync and the general chips alone.

## Licences

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others, `rtl/jt49` by Jose Tejada (GPL 3), see the files. The table of colours comes from MAME's
`superwng.cpp` (BSD-3-Clause, by its authors). `sys` is the MiSTer framework.

## The reconstructed bytes of ROM 6.8s

The dump has weak cells: where the low six bits of the address are 39, bits 1 and 4 nearly always read 0; at 19 bit 0, at the start of the ROM
also bit 4; at 0A and 3E bit 1, in the first part only. 467 bytes have such a cell. Each was checked against the same
routine in the good ROMs of the first table, against the picture of the table, or by what the instruction must be. 246 were right as dumped,
221 had lost a bit. Weakest decision: 2539, a colour, by likeness with the first table.

| Address | Dump | Here | Reason |
|---|---|---|---|
| 000A | FD | FF | wall shape 00 row 5: same dot in the rows above and below |
| 003E | FD | FF | wall shape 01 row 15: same dot in the rows above and below |
| 00B9 | 2D | 3F | wall shape 05 row 12: no hole in the wall |
| 00D9 | EE | FF | wall shape 06 row 12: edge follows the drawing |
| 0139 | ED | FF | wall shape 09 row 12: same dot in the rows above and below |
| 013E | 0D | 0F | wall shape 09 row 15: same dot in the rows above and below |
| 0179 | ED | FF | wall shape 0B row 12: same dot in the rows above and below |
| 01D9 | 2E | 3F | wall shape 0E row 12: same dot in the rows above and below |
| 01FE | FD | FF | wall shape 0F row 15: no hole in the wall |
| 020A | 04 | 06 | wall shape 10 row 5: row of 2 dots between 4 and 0 |
| 028A | FD | FF | wall shape 14 row 5: same dot in the rows above and below |
| 02B9 | 0D | 0F | wall shape 15 row 12: as table 1 |
| 02CA | 0D | 0F | wall shape 16 row 5: same dot in the rows above and below |
| 02D9 | 2E | 3F | wall shape 16 row 12: same dot in the rows above and below |
| 0319 | EE | FF | wall shape 18 row 12: same dot in the rows above and below |
| 033E | FC | FE | wall shape 19 row 15: mirror image of the left half |
| 034A | 0D | 0F | wall shape 1A row 5: same dot in the rows above and below |
| 0399 | 00 | 01 | wall shape 1C row 12: same dot in the rows above and below |
| 03BE | 3D | 3F | wall shape 1D row 15: same dot in the rows above and below |
| 03D9 | E0 | F0 | wall shape 1E row 12: mirror image of the other triangle |
| 03F9 | ED | FF | wall shape 1F row 12: same dot in the rows above and below |
| 0439 | 0D | 0F | wall shape 21 row 12: same dot in the rows above and below |
| 0459 | E0 | F0 | wall shape 22 row 12: round lane guide, 14 16 16 16 14 dots like the others |
| 0479 | 01 | 03 | wall shape 23 row 12: round lane guide, 14 16 16 16 14 dots like the others |
| 0499 | EC | FC | wall shape 24 row 12: same dot in the rows above and below |
| 04B9 | ED | FF | wall shape 25 row 12: same dot in the rows above and below |
| 04BE | 05 | 07 | wall shape 25 row 15: same dot in the rows above and below |
| 04FE | FC | FE | wall shape 27 row 15: edge follows the drawing |
| 0519 | 7E | 7F | wall shape 28 row 12: same dot in the rows above and below |
| 053E | FD | FF | wall shape 29 row 15: same dot in the rows above and below |
| 05B9 | ED | FF | wall shape 2D row 12: same dot in the rows above and below |
| 05BE | FD | FF | wall shape 2D row 15: same dot in the rows above and below |
| 05CA | FD | FF | wall shape 2E row 5: same dot in the rows above and below |
| 05F9 | 0D | 0F | wall shape 2F row 12: edge falls by one dot in each row |
| 0659 | 7E | 7F | wall shape 32 row 12: same dot in the rows above and below |
| 0679 | ED | FF | wall shape 33 row 12: same dot in the rows above and below |
| 067E | FD | FF | wall shape 33 row 15: same dot in the rows above and below |
| 06CA | 01 | 03 | wall shape 36 row 5: same dot in the rows above and below |
| 06F9 | 01 | 03 | wall shape 37 row 12: same dot in the rows above and below |
| 073E | FD | FF | wall shape 39 row 15: same dot in the rows above and below |
| 074A | FD | FF | wall shape 3A row 5: same dot in the rows above and below |
| 0779 | 2C | 3C | wall shape 3B row 12: round shape as in 2B and 43, this one is not used |
| 077E | 01 | 03 | wall shape 3B row 15: same dot in the rows above and below |
| 07B9 | 6D | 7F | wall shape 3D row 12: same dot in the rows above and below |
| 07F9 | ED | FF | wall shape 3F row 12: same dot in the rows above and below |
| 07FE | 05 | 07 | wall shape 3F row 15: same dot in the rows above and below |
| 0819 | FE | FF | wall shape 40 row 12: same dot in the rows above and below |
| 0839 | E8 | F8 | wall shape 41 row 12: same dot in the rows above and below |
| 083E | FD | FF | wall shape 41 row 15: same dot in the rows above and below |
| 084A | 0D | 0F | wall shape 42 row 5: same dot in the rows above and below |
| 088A | 01 | 03 | wall shape 44 row 5: same dot in the rows above and below |
| 0899 | FE | FF | wall shape 44 row 12: same dot in the rows above and below |
| 08BE | FD | FF | wall shape 45 row 15: same dot in the rows above and below |
| 0999 | FE | FF | wall shape 4C row 12: no hole in the wall |
| 09B9 | ED | FF | wall shape 4D row 12: no hole in the wall |
| 09CA | 05 | 07 | wall shape 4E row 5: same dot in the rows above and below |
| 09F9 | 05 | 07 | wall shape 4F row 12: as table 1 |
| 0A0A | FD | FF | wall shape 50 row 5: same dot in the rows above and below |
| 0A19 | FE | FF | wall shape 50 row 12: no hole in the wall |
| 0A39 | ED | FF | wall shape 51 row 12: same dot in the rows above and below |
| 0A3E | FD | FF | wall shape 51 row 15: same dot in the rows above and below |
| 0A59 | FE | FF | wall shape 52 row 12: same dot in the rows above and below |
| 0A79 | ED | FF | wall shape 53 row 12: same dot in the rows above and below |
| 0A7E | FD | FF | wall shape 53 row 15: same dot in the rows above and below |
| 0A8A | 7D | 7F | wall shape 54 row 5: same dot in the rows above and below |
| 0A99 | FE | FF | wall shape 54 row 12: same dot in the rows above and below |
| 0AB9 | ED | FF | wall shape 55 row 12: same dot in the rows above and below |
| 0ABE | FD | FF | wall shape 55 row 15: same dot in the rows above and below |
| 0AD9 | FE | FF | wall shape 56 row 12: same dot in the rows above and below |
| 0AF9 | ED | FF | wall shape 57 row 12: same dot in the rows above and below |
| 0AFE | FD | FF | wall shape 57 row 15: same dot in the rows above and below |
| 0B0A | FD | FF | wall shape 58 row 5: same dot in the rows above and below |
| 0B19 | FE | FF | wall shape 58 row 12: same dot in the rows above and below |
| 0B39 | ED | FF | wall shape 59 row 12: same dot in the rows above and below |
| 0B3E | FD | FF | wall shape 59 row 15: same dot in the rows above and below |
| 0B59 | FE | FF | wall shape 5A row 12: same dot in the rows above and below |
| 0B79 | ED | FF | wall shape 5B row 12: same dot in the rows above and below |
| 0B7E | FD | FF | wall shape 5B row 15: same dot in the rows above and below |
| 0B8A | FD | FF | wall shape 5C row 5: same dot in the rows above and below |
| 0C79 | 00 | 10 | wall shape 63 row 12: light in the drawing has this dot, as in the other cells |
| 0CF9 | 01 | 03 | wall shape 67 row 12: edge follows the drawing |
| 0D39 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 0D59 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 0D79 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 0D99 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 0DB9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 0DF9 | ED | FF | wall shape 6F: same dot in the rows above and below |
| 0E59 | 0C | 0D | map: empty shape |
| 0E99 | 0C | 0D | map: empty shape: nothing is drawn there |
| 0F19 | 0C | 0D | same stretch in the undamaged ROMs of table 1 |
| 0F59 | 0C | 0D | same stretch in the undamaged ROMs of table 1 |
| 0F99 | 0C | 0D | same stretch in the undamaged ROMs of table 1 |
| 1019 | 08 | 09 | character row 0 column 25: fits the drawing around it |
| 1039 | 0C | 0E | character row 1 column 25: fits the drawing around it |
| 1079 | 6D | 7F | character row 3 column 25: blank |
| 10B9 | 6D | 7F | character row 5 column 25: blank |
| 10D9 | 84 | 85 | character row 6 column 25: fits the drawing around it |
| 10F9 | 6D | 7F | character row 7 column 25: blank |
| 1139 | 6D | 7F | character row 9 column 25: blank |
| 1159 | 7E | 7F | character row 10 column 25: blank |
| 1199 | 44 | 45 | character row 12 column 25: box of the pyramid of round lamps (44 over 45) |
| 11B9 | C8 | DA | character row 13 column 25: round lamp in the middle, the program colours these two cells 4E at 6609 |
| 11D9 | DA | DB | character row 14 column 25: round lamp in the middle, the program colours these two cells 4E at 6609 |
| 1219 | 44 | 45 | character row 16 column 25: box of the pyramid of round lamps (44 over 45) |
| 1239 | 6D | 7F | character row 17 column 25: blank |
| 1259 | 7E | 7F | character row 18 column 25: blank |
| 1279 | E8 | FA | character row 19 column 25: fits the drawing around it |
| 1299 | 7E | 7F | character row 20 column 25: blank |
| 12D9 | 7E | 7F | character row 22 column 25: blank |
| 1319 | 7E | 7F | character row 24 column 25: blank |
| 1339 | 20 | 32 | character row 25 column 25: fits the drawing around it |
| 1359 | 7E | 7F | character row 26 column 25: blank |
| 1379 | AD | AF | character row 27 column 25: fits the drawing around it |
| 1399 | 10 | 11 | drawing of the launcher: 10 11 12, as 56 57 58 in table 1 |
| 13B9 | ED | FF | map: empty, as table 1 in the same drawing |
| 13D9 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 13F9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 1439 | E0 | F0 | same stretch in the undamaged ROMs of table 1 |
| 1479 | E8 | F8 | same stretch in the undamaged ROMs of table 1 |
| 14B9 | 68 | 78 | same stretch in the undamaged ROMs of table 1 |
| 16B9 | EC | FC | same stretch in the undamaged ROMs of table 1 |
| 1779 | EC | FE | same stretch in the undamaged ROMs of table 1 |
| 17D9 | EA | EB | same stretch in the undamaged ROMs of table 1 |
| 1819 | 72 | 73 | same stretch in the undamaged ROMs of table 1 |
| 1859 | 50 | 51 | same stretch in the undamaged ROMs of table 1 |
| 1899 | 50 | 51 | same stretch in the undamaged ROMs of table 1 |
| 18B9 | 00 | 10 | map: same as table 1 |
| 18D9 | FE | FF | map: empty |
| 18F9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 1959 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 1979 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 19B9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 19D9 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 1A19 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 1A39 | 2D | 3F | same stretch in the undamaged ROMs of table 1 |
| 1A59 | 00 | 01 | same stretch in the undamaged ROMs of table 1 |
| 1A79 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 1AD9 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 1B39 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 1B99 | FE | FF | same stretch in the undamaged ROMs of table 1 |
| 1BB9 | E8 | F8 | same stretch in the undamaged ROMs of table 1 |
| 1BF9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 1C99 | 44 | 45 | colour row 4 column 25: fits the drawing around it |
| 1CD9 | 5C | 5D | colour row 6 column 25: fits the drawing around it |
| 1D79 | 4D | 4F | colour row 11 column 25: box of the pyramid of round lamps (44 over 45) |
| 1D99 | 4E | 4F | colour row 12 column 25: box of the pyramid of round lamps (44 over 45) |
| 1DB9 | 4C | 4E | colour row 13 column 25: round lamp in the middle, the program colours these two cells 4E at 6609 |
| 1DF9 | 4D | 4F | colour row 15 column 25: box of the pyramid of round lamps (44 over 45) |
| 1E19 | 4E | 4F | colour row 16 column 25: box of the pyramid of round lamps (44 over 45) |
| 1EB9 | CD | DD | colour row 21 column 25: fits the drawing around it |
| 1EF9 | 4D | 5D | colour row 23 column 25: fits the drawing around it |
| 1F99 | FE | FF | map: empty |
| 1FD9 | FE | FF | map: empty |
| 1FF9 | ED | FF | map: empty |
| 2019 | 0E | 0F | program: jump table: 670E is the RET before the routine, 670F its start |
| 2039 | 0C | 1C | program: 1C characters in each row, as in the loop before it |
| 2059 | 08 | 09 | program: ADD HL,BC, as in the loop before it |
| 2099 | 00 | 01 | program: LD BC,0100 |
| 20B9 | 61 | 71 | program: LD (HL),C in the loop, as table 1 at 60B2 |
| 20F9 | EC | FE | same stretch in the undamaged ROMs of table 1 |
| 2119 | 84 | 85 | program: the ball's Y is read from 7885 everywhere |
| 2159 | 04 | 05 | program: 5 points like the three bumpers before it |
| 2179 | 64 | 74 | program: JP 6374 like the other blocks |
| 2199 | 20 | 21 | program: LD HL,4030: the four drop targets lie at 3030 4030 5030 6030 |
| 2219 | 62 | 63 | program: CALL 639C like all others |
| 2339 | 28 | 3A | program: the lanes are kept in 783A, 7828 is not used |
| 2379 | 68 | 78 | program: LD A,B |
| 23B9 | 20 | 32 | program: LD (7841),A, as table 1 at 6379 |
| 2479 | 64 | 76 | program: the three lamps lie at rows 9, 11, 14, columns 24, 22, 21, like their switches 34BC 44AC 5CA4 |
| 24B9 | 8C | 8E | program: characters 8F over 8E, as in the table's own map at 52A4 and 52C4 |
| 24F9 | 0D | 1D | program: CALL 661D like the ones around it |
| 2539 | 40 | 42 | program: colour 2 for a target not hit, lit is 14h more, as table 1 at 6555 (02 and 16) |
| 2579 | ED | FF | program: LD DE,FFE0, one row up |
| 25B9 | 8C | 8E | program: LD HL,8E78: the four boxes of column 24, rows 10 to 17 |
| 2639 | EC | FC | program: DJNZ, short loop, as table 1 at 6649 |
| 26F9 | 20 | 30 | program: JR NC,66FE |
| 2739 | 2D | 2F | program: JR C to the next comparison |
| 2779 | 49 | 5B | program: JR C to the next comparison |
| 27B9 | 20 | 30 | program: JR NC,+8 like its neighbours |
| 28F9 | 45 | 57 | program: the ball's Y goes to D, LD D,A, as table 1 at 69E8 |
| 2939 | 28 | 2A | program: the eight figures are all 1C wide: 2A to 46 |
| 2979 | EC | FE | program: CP 6A: 6A to 86 |
| 2A39 | A5 | B7 | program: OR A before RET Z, as table 1 at 6AEE |
| 2A79 | 69 | 6B | program: CALL 6B10 like the other seven |
| 2AB9 | 69 | 6B | program: CALL 6B31 like the other seven |
| 2AF9 | 01 | 11 | program: LD DE,86EA like the other seven |
| 2B39 | C4 | C6 | program: ADD A,0F, as table 1 at 6B5A |
| 2BF9 | C9 | CB | program: BIT 2,B in the row 0, 1, 2, 3 |
| 2C39 | 45 | 57 | program: JR 6C91 like the other routines |
| 2C79 | C5 | D5 | program: PUSH DE, the routine ends with POP DE |
| 2CB9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2CF9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2D39 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2D79 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2DB9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2DF9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2E39 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2E79 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2EB9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2EF9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2F39 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2F79 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2FB9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 2FF9 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 3039 | ED | FF | same stretch in the undamaged ROMs of table 1 |
| 3079 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 30B9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 30F9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 3139 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 3179 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 31B9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 31F9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 3239 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 3279 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 32B9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 32F9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 3339 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 3379 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 33B9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 33F9 | EF | FF | same stretch in the undamaged ROMs of table 1 |
| 3439 | EF | FF | same stretch in the undamaged ROMs of table 1 |
