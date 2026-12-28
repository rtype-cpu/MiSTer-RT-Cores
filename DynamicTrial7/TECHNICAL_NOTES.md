# Dynamic Trial 7: technical notes

Toaplan, 1993, MAME set `dt7`: a prototype of a vertical racing game with guns for one or two players, each with an own screen.
**MAME marks this game as not working properly, and so does this core.** The program was never finished. What does not work on the
original program does not work here either (see below).

The board: two 68000 at 16 MHz with 64 KB of shared memory, V25 at 16 MHz as sound processor, two GP9001 graphics chips, two YM2151,
two OKI M6295, settings in a serial EEPROM. 15.625 kHz, 59.64 Hz, 320 x 240 dots, screens turned counterclockwise.

## Two .mra files

* **Dynamic Trial 7 (prototype, not working in MAME)**: the ROMs as they were found. Coins give no credit, because the coin
  routine reads its table from the wrong place. Free play works.
* **Dynamic Trial 7 (prototype, coin patch, not working in MAME)**: the same ROMs, with 17 bytes of the main program changed while loading.
  With it each coin gives one credit. No other part of the game is changed.

The coin rates are in two tables at 2B13C and 2B15C. The program reads them in four places (2B09E, 2B0A8, 2B0C6, 2B0D0) with an
instruction whose distance field has 8 bits with a sign. The distance, 9C for example, is too far for it and counts as negative, so
each read lands exactly 100h too low, in the middle of the program code. To every read the program also adds a number for the
country, from a table of 16 words at 2B11C. The patch adds the missing 100h there. One other place compares that number with 10h
to recognize Europe, so that value has to grow by 100h as well. All 17 changed bytes go from 00 to 01:

| Changed byte in main.11 | Word there | Before | After | Meaning |
|---|---|---|---|---|
| 2ABDD | 2ABDC | 0010 | 0110 | the number that stands for Europe, in a comparison |
| 2B11D, 2B11F | 2B11C, 2B11E | 0000 | 0100 | countries 0, 1: Korea |
| 2B121, 2B123 | 2B120, 2B122 | 0000 | 0100 | countries 2, 3: Hong Kong |
| 2B125, 2B127 | 2B124, 2B126 | 0000 | 0100 | countries 4, 5: Taiwan |
| 2B129, 2B12B | 2B128, 2B12A | 0000 | 0100 | countries 6, 7: South East Asia |
| 2B12D, 2B12F | 2B12C, 2B12E | 0010 | 0110 | countries 8, 9: Europe (second half of the tables) |
| 2B131, 2B133 | 2B130, 2B132 | 0000 | 0100 | countries 10, 11: USA |
| 2B135, 2B137 | 2B134, 2B136 | 0000 | 0100 | countries 12, 13: not used |
| 2B139, 2B13B | 2B138, 2B13A | 0000 | 0100 | countries 14, 15: Japan |

The file holds the low byte of each word first, so the high byte is at the odd address. The patch is the one described in MAME's
source, checked against the program.

## Controls

| | |
|---|---|
| Left, right | steer |
| A, B, X | accelerator, brake, weapon (buttons 1, 2, 3 of the board) |
| Up, down | connected; up does nothing in the race |
| Start | start |
| Select, Y | coin slot 1 and 2 of the player's own coin unit |
| L | service coin |
| | A coin press counts however short it is, and also when it is made during a pause (added) |
| R | pause (added) |
| Tilt, Test Switch | no default button; the test switch is in the menu too |

## Settings

The board has no DIP switches. Turn "Test Switch" on. Turning it off and on again goes to the next page: colours, inputs, menu. In the menu
buttons 1 to 3 move the arrow, Start selects or changes. Turn the switch off to leave. The settings are kept in the EEPROM: they are
saved when the MiSTer menu is opened, or with "Save settings".

* Items 2 and 3 turn the picture of player 1 and player 2 by half a turn: these are the flips of the board itself.
* "Handle, 2 pedals" stops the prototype at the title, "Goal De Shi-Nu" at the choice of the car. MAME does the same. Leave them as they are.
* "Invincible mode" also shows test marks on the track and a simple choice of the level. That is part of the prototype.
* The two coin rates of the menu are saved, but they do nothing: at the start the program works out the rates a moment before the
  settings have arrived from the EEPROM, so it always takes 1 coin for 1 credit. MAME and this core do the same. A fault of the prototype.
* USA with "Discount Continue": always 2 coins for 1 credit, whatever the coin setting says.
* The country is set in a hidden way on the settings page: hold Start of player 2 together with buttons of player 1
  (button 1 = 1, button 2 = 2, button 3 = 4, Start = 8, added up) and then turn the test switch off and on.
  0, 1 Korea (as delivered), 2, 3 Hong Kong, 4, 5 Taiwan, 6, 7 South East Asia, 8, 9 Europe, 10, 11 USA, 14, 15 Japan.

## Menu entries that the board does not have

* Screen: which of the two screens is shown. The board drives two monitors at the same time; a MiSTer has one picture output.
* Sound: the shown player, both mixed, or player 1 left and player 2 right.
  Both screens at once are not offered: on one upright monitor each picture would be squeezed to half its height, and the memory would
  have to feed two complete pictures at the same time.
* Flip Screen (added): turns the shown picture by half a turn, without touching the settings of the board.
* CRT H and V Position, Pause.

## Guesses and open points

There is no drawing of this board, and nobody has published measurements of one. These points are taken from MAME or are guesses:

1. The clocks: 16 MHz for the 68000s and the V25, 3.375 MHz for the YM2151s, 1.125 MHz for the M6295s. They follow other Toaplan boards.
2. The picture timing (432 x 262 dots at 6.75 MHz) is that of Toaplan's other GP9001 boards.
3. The sprites come one picture late, as MAME has it.
4. The ports 58008 and 5800A of the V25 are unknown. They read as 0.
5. The link between cabinets is not built. The other cabinet is absent.
6. The steering wheel and pedal inputs read as the resting position.
7. The balance between YM2151 and M6295 is a guess.
8. The time the V25 takes for each instruction follows MAME. Two rare instructions (ROL4 and ROR4) follow MAME and not recordings of a V20.
   Parts of the V25 that this program does not use are left out: DMA, macro service, one-shot timers and packed decimal instructions.
9. The V25 program is coded; the decoding table is MAME's.
10. The processors wait for the memory in about 0.1 to 0.4 % of their accesses. The board would not wait.
11. How the two 68000s share their memory at the same moment is not known. Here each access is complete, and none is lost.

## Where this core and MAME differ

* The game begins with a random number that depends on how long the processors wait for each other at switch-on. So two runs with the same
  buttons need not be the same race, on MAME, on this core or on a board.
* The core ends some loading a picture earlier than MAME, and the V25 looks at the buttons at its own pace. With the same random number
  and the buttons given in the same turn of the game, the main memory of both is the same, picture after picture.
* In a one-player race of 63 seconds the program once needs a picture more in MAME than in the core, at a very busy moment. Which of the two is
  closer to the board is not known.
* On the colour page of the service menu MAME leaves out one tile of the grid. The core draws it.

One difference on purpose: the picture is drawn line by line, as on a real tube. MAME draws it at the end. So text that the program
writes while the picture is being drawn can appear one picture earlier or later. The last digit of the clock in the race is such a case.

## Parts by others

fx68k (Jorge Cwik), jt51 (Jose Tejada), sys (MiSTer framework), each under its own licence. The V25 decoding table comes from MAME (BSD-3-Clause). Everything else is in `rtl/` under GPL-3.0-or-later.
No ROMs are included. The MiSTer needs `dt7.zip`.
