# Results: the core in simulation against MAME

MAME version: 0.276 (unknown) (`mame_version.txt`). Everything ran in Verilator, nothing here was seen on
a MiSTer or a real board. The whole program runs, from reset, with the same inputs in the same pictures.

**Longest single run: `one`, 9500 pictures, 158.3 seconds**: demo, coin, start and more than 60 seconds of play.

| Run | Switches | Pictures | Writes | different | PIA reads | different | moved in time or missing | RAM samples | bytes different | unexplained | Pictures compared | all equal | Cells | differing | unexplained |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| one | 0c | 9500 | 13725 | 0 | 803016 | 0 | 0 | 9499 | 13 | 0 | 9492 | 2853 | 4802952 | 17139 | 0 |
| oneb | 0c | 7200 | 7690 | 0 | 1006560 | 0 | 0 | 7199 | 6 | 0 | 7192 | 3202 | 3639152 | 11602 | 0 |
| two | 0c | 7000 | 12577 | 0 | 493501 | 0 | 0 | 6999 | 19 | 0 | 6992 | 1624 | 3537952 | 13610 | 0 |
| twor | 0c | 6000 | 8490 | 0 | 695019 | 0 | 0 | 5999 | 15 | 0 | 5992 | 2139 | 3031952 | 11503 | 0 |
| coins | 0c | 2400 | 889 | 0 | 586354 | 0 | 0 | 2399 | 5 | 0 | 2392 | 1884 | 1210352 | 1415 | 0 |
| coinplay | 0c | 1300 | 993 | 0 | 289483 | 0 | 0 | 1299 | 4 | 0 | 1292 | 888 | 653752 | 1230 | 0 |
| sw00 | 00 | 1000 | 230 | 0 | 287639 | 0 | 0 | 999 | 3 | 0 | 992 | 809 | 501952 | 751 | 0 |
| sw01 | 01 | 1000 | 234 | 0 | 286851 | 0 | 0 | 999 | 3 | 0 | 992 | 807 | 501952 | 748 | 0 |
| sw02 | 02 | 1000 | 238 | 0 | 286423 | 0 | 0 | 999 | 3 | 0 | 992 | 806 | 501952 | 767 | 0 |
| sw03 | 03 | 1000 | 234 | 0 | 286717 | 0 | 0 | 999 | 4 | 0 | 992 | 807 | 501952 | 764 | 0 |
| sw04 | 04 | 1000 | 230 | 0 | 287639 | 0 | 0 | 999 | 3 | 0 | 992 | 809 | 501952 | 751 | 0 |
| sw05 | 05 | 1000 | 234 | 0 | 286851 | 0 | 0 | 999 | 3 | 0 | 992 | 807 | 501952 | 748 | 0 |
| sw06 | 06 | 1000 | 238 | 0 | 286423 | 0 | 0 | 999 | 3 | 0 | 992 | 806 | 501952 | 767 | 0 |
| sw07 | 07 | 1000 | 234 | 0 | 286717 | 0 | 0 | 999 | 4 | 0 | 992 | 807 | 501952 | 764 | 0 |
| sw08 | 08 | 1000 | 230 | 0 | 287639 | 0 | 0 | 999 | 3 | 0 | 992 | 809 | 501952 | 751 | 0 |
| sw09 | 09 | 1000 | 234 | 0 | 286851 | 0 | 0 | 999 | 3 | 0 | 992 | 807 | 501952 | 748 | 0 |
| sw0a | 0a | 1000 | 238 | 0 | 286423 | 0 | 0 | 999 | 3 | 0 | 992 | 806 | 501952 | 767 | 0 |
| sw0b | 0b | 1000 | 234 | 0 | 286717 | 0 | 0 | 999 | 4 | 0 | 992 | 807 | 501952 | 764 | 0 |
| sw0c | 0c | 1000 | 230 | 0 | 287639 | 0 | 0 | 999 | 3 | 0 | 992 | 809 | 501952 | 751 | 0 |
| sw0d | 0d | 1000 | 234 | 0 | 286851 | 0 | 0 | 999 | 3 | 0 | 992 | 807 | 501952 | 748 | 0 |
| sw0e | 0e | 1000 | 238 | 0 | 286423 | 0 | 0 | 999 | 3 | 0 | 992 | 806 | 501952 | 767 | 0 |
| sw0f | 0f | 1000 | 234 | 0 | 286717 | 0 | 0 | 999 | 4 | 0 | 992 | 807 | 501952 | 764 | 0 |
| set0990_00 | 00 | 1400 | 1294 | 0 | 291097 | 0 | 0 | 1399 | 5 | 0 | 1392 | 901 | 704352 | 1426 | 0 |
| set0990_04 | 04 | 1400 | 1290 | 0 | 290811 | 0 | 0 | 1399 | 5 | 0 | 1392 | 897 | 704352 | 1432 | 0 |
| set1490_00 | 00 | 1400 | 1290 | 0 | 290811 | 0 | 0 | 1399 | 4 | 0 | 1392 | 897 | 704352 | 1433 | 0 |
| set1490_04 | 04 | 1400 | 1290 | 0 | 290811 | 0 | 0 | 1399 | 5 | 0 | 1392 | 897 | 704352 | 1433 | 0 |
| one8 | 0c | 1000 | 230 | 0 | 287639 | 0 | 0 | 999 | 3 | 0 | 992 | 809 | 501952 | 751 | 0 |
| **Total** | 27 runs | 56000 | 53502 | 0 | 9915622 | 0 | 0 | 55973 | 136 | 0 | 55784 | 29907 | 28226704 | 75094 | 0 |

(The table is made by `sim/summary.py` from the `.txt` files here, the last line is its sum.)

## What is compared

* **Writes**: every write to the video chip and to the 6821, address, value and order, and also the
  moment: the difference in cycles stays the same from start to end (moved in time = 0). None left out.
* **PIA reads**: every read of the 6821 with its value.
* **RAM**: 0000-0FFF and 1C00-1FFF, 5120 bytes, once per picture. A different byte counts as explained only
  if the program writes MAME's value to it in the very cycle of the sample. The colour RAM is part of it.
* **Pictures**: the 184 x 176 window as 506 characters, colour numbers dot by dot. MAME draws all lines at
  once when the program reads the line counter, the core draws a line when the beam is there. So a dot
  row may be equal to MAME's picture before or after. A character that has a row in none of these counts as
  explained only if its number, colour or shape was written in the last two pictures.
  "Unexplained" is what is left.
* 8 pictures of a run, at its start and end, are not in the picture count, the comparison needs MAME's pictures before and after.

The runs use MAME's line length (65.31 cycles, option `timing=mame`), so that the moments can be compared.
The core itself has the 65 cycles of the chip. What that changes: see "Timing of the board".

## Runs

| Run | What |
|---|---|
| one | demo, one player game, still going at the end |
| oneb | demo, a one player game up to its end, high score, demo again |
| two | two player game, both players in turn |
| twor | two player game with other, random inputs; player 2 moves and shoots |
| coins | 150 coins, the counter stops at 99, then a start |
| coinplay | coins during a game |
| sw00 to sw0f | start of a game with each of the 16 switch settings |
| set0990, set1490 | score set to 990 and 1490 in RAM in both, then shot past 1000 and 1500, both values of the bonus switch |
| one8 | same as sw0c, with 8 clocks per dot as in the core; the others take 5 to save time |

Presses in all runs together: 1_Player_Start 25, 2_Players_Start 2, Coin_1 183, P1_Button_1 1775, P1_Left 527, P1_Right 557, P2_Button_1 848, P2_Left 187, P2_Right 204. That is every input MAME lists.

Bonus ship (MAME's RAM, the core has the same RAM):

```
set0990_00 picture:score/ships 871:0000/3 1099:1000/3 1136:1010/3 1179:1020/3 1240:1050/3 1314:1060/3 1362:1070/3
set0990_04 picture:score/ships 871:0000/3 1099:1000/4 1136:1010/4 1179:1020/4 1240:1050/4 1314:1060/4 1362:1070/4
set1490_00 picture:score/ships 871:0000/3 1099:1500/4 1136:1510/4 1179:1520/4 1240:1550/4 1314:1560/4 1362:1570/4
set1490_04 picture:score/ships 871:0000/3 1099:1500/4 1136:1510/4 1179:1520/4 1240:1550/4 1314:1560/4 1362:1570/4
```

Outputs of port A in MAME's log (address=value@picture):

```
one 9500 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=10@3203
oneb 9500 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=10@3203 00=00@6766
two 7000 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=20@653
twor 6000 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=20@653
coins 2400 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=10@1803
coinplay 1300 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=10@653
sw00 1000 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=10@653
sw0f 1000 01=00@6 03=00@6 00=30@6 02=00@6 01=04@6 03=04@6 00=00@6 00=10@653
```

## Timing of the board

Everything above has MAME's lines of 65.31 cycles. The core has the 65 of the chip. Result: **the same writes
with the same values in the same order**, but the game may be some pictures later or earlier:

* The program waits for line 208 between its steps. The chip gives the number of the line divided by two, so 208 is
  there for two lines. A step that takes less than two lines passes twice in one picture. Two lines are
  130.6 cycles in MAME and 130 in the chip, so a few steps miss that. From switching on to a started
  game that is 358 double passes in MAME and 347 in the core: 11 pictures later, the 11 below.
* A game that is played with recorded inputs goes another way after that, because the inputs come at other moments of
  the game. So `two` can only be compared up to the start of the play. That is why the table uses MAME's lines.

```
Start of a game without playing (script sw, switches 0c), 1000 pictures:
writes: MAME 206, board timing 178; the first 178 have the same order and values
of these, picture number ours minus MAME: +0: 31, +11: 143, +12: 4
MAME's timing:   steps of the program (line 208 seen) 1200; pictures from one to the next: 0:358 1:815 2:18 3:1 6:1 8:1 9+:5; work longer than 16965 and up to 17045 cycles 0, longer 26
board's timing:  steps of the program (line 208 seen) 1200; pictures from one to the next: 0:347 1:826 2:18 3:1 6:1 8:1 9+:5; work longer than 16965 and up to 17045 cycles 0, longer 26

Demo without any input, 3000 pictures:
writes: MAME 579, board timing 579; the first 579 have the same order and values
of these, picture number ours minus MAME: +0: 435, +1: 143, +2: 1

Recorded two player game (script two), 3500 pictures:
writes: MAME 5156, board timing 5776; the first 45 have the same order and values
of these, picture number ours minus MAME: -1: 4, +0: 31, +16: 10
first difference: MAME ('100d', 'fe', 917, 15641590) ours ('100d', '00', 934, 15860300)
```

## RAM at the start

A real board starts with anything in its RAM. Runs `fill00`, `fill55` and `fillff` start with RAM, colours
and characters full of that value. All three start the game with the same pictures looked at (5, 60, 300, 640, 780,
850, 990) and 202 writes. This was looked at by eye, MAME cannot be compared here, it starts with 0.

## Flip

Runs `fl0` and `fl1`: the game of `twor` with and without flip. Every 30 pictures the board is stopped until
the picture is still, then all 201 x 252 dots are saved, border included.

```
still pictures 100, of these different from each other 89; dots compared 5065200, border dots 1826800; pictures that differ after turning back 0, dots that differ 0
```

## Sound

MAME plays sine waves, so the waves cannot be compared, only the registers (above) and the pitch:

```
values tried 512, wrong 0; voices silent with bit 7 off 4 of 4
noise at value fe: 31203 changes in 2000000 cycles, low 49.9 % of the time, highest output 225
```
