# Koi Koi / Koi Koi Part 2: technical notes

Hanafuda (flower cards) on a vertical screen, both sets of the board from 1982:

* **Koi Koi Part 2** (Kiwako, set `koikoip2`): one player against the computer or two players against each other. MAME lists
  it as **adults only**. Its tiles hold nothing but cards and text, so that is probably about the gambling.
* **Koi Koi** (Chubukiko / Best Data System, set `koikoi`): one player, played for credits, with double up.

**Both games: not working in MAME.** `koikoi` has that flag and can't be played there. `koikoip2` runs in MAME 0.289, with
wrong colours and without the second player's keys, and no longer has the flag. What is wrong there and what this core does differently is listed below.
Written for MAME 0.289; older versions don't know `koikoip2`.

Copy the .rbf to `_Arcade/cores`, the two .mra files to `_Arcade` and your own `koikoip2.zip` and `koikoi.zip` to
`games/mame`. No ROM is part of this core. The core keeps Koi Koi's credits and books, as the battery of the board did;
MiSTer saves them when the menu is opened.

## Controls

The board has a panel with twenty keys for each player: eight for the cards in the hand and the rest for draw, yes, no and
so on.

With a stick: left and right choose a card, the number above or below that card is then shown inverted. The first button
plays it.

| Button | Koi Koi Part 2 | Koi Koi |
|---|---|---|
| 1 | play the chosen card | play the chosen card |
| 2 | draw a card from the deck | draw a card from the deck |
| 3 | Yes (スル): go on | Koi |
| 4 | No (シナイ): stop | Take Score |
| 5 | | Double Up |
| Stick up, down, or buttons | | Big, Small |
| Start 1 | one player | deal |
| Start 2 | two players | Bet |
| more | | Coin 2 and 3, Change Side, Credit Out, Books, Key Test, Memory Test (it also erases credits and books) |

Keyboard, as in MAME where it has the key: A to H cards, Z draw, left Shift yes / Koi, X no / Take Score, L Double Up, M Big,
N Small, 1 Start 1, 2 Start 2 / Bet, 5 6 7 coins, Y Change Side, 9 Memory Test, P Pause.

Koi Koi has one player, who may sit at either side of the table, so both sticks play.

## Switches

Koi Koi Part 2: time for one player 50, 70, 90, 110; time for two players 120, 150, 180, 210; one or two credits for a coin;
flip screen; service mode.

Koi Koi: 1, 2, 3, 4, 5, 6, 8 or 10 credits for a coin; flip screen (the panel of the other side then plays); payout free or
held at 90 to 30 percent; difficulty.

## Added, not on the board

* Playing with a stick, and the marker
* Flip Screen in the menu
* CRT Position, and Pause

## The board

No schematic is known. What follows comes from the parts list in MAME, from the programs, from the PAL dumps, from sister
boards and from a video of a real machine (https://www.youtube.com/watch?v=inc4tyuh4qk).

| | this core | source |
|---|---|---|
| Crystal | 15.468 MHz | parts list |
| Z80 | crystal / 6 = 2.578 MHz | measured on Mr. Jong, a board of the same family, and it fits the video best. MAME: / 4, "unverified" |
| Sound | AY-3-8910 at crystal / 8 = 1.934 MHz | MAME; the tuning in the video fits |
| Picture | dots crystal / 3, 330 x 256, 256 x 224 visible, 15.625 kHz, 61.03 Hz | measured on Bank Panic, of the same family; the video gives 61.0 Hz |

Memory: 0000-2FFF program, 6000-67FF work memory, 7000-73FF tile numbers, 7400-77FF attributes (bits 0-4 colours, 6 tile
number bit 8, 7 upside down), 8000 switches, 9000 coins and others.

9000 to 9007 written are eight outputs of one bit: 0 pays a credit out, 1 coin counter, 5 coloured table on, 6 turns the
picture, 7 interrupt on. 2 to 4 are written too, their use is unknown. No coin lockout was found.

The address lines are the control lines of the sound chip: port 7 chooses its register, 6 writes, 3 reads, 2 does nothing.
Its port A chooses the row of keys, port B reads the five keys of that row.

## The missing PROM and the PALs

* **PROM IC23** (which of 16 colours a dot gets) is dumped and used.
* **Colour PROM**: MAME has a table made by hand in place of a "prom that was never dumped". There may never have been one:
  the yellow PAL (IC8) makes colours by itself. Its dump of `koikoip2` is readable and gives the coloured strips behind the
  cards from the tile column. This core uses those equations.
* The red and brown PALs (IC10, IC11) are address decoders. Their job is done here by the addresses found in the programs.
* The pink and green PALs (IC9, IC15) are bad dumps in both sets, and all five are bad in `koikoi`. They most likely make
  the picture timing and the colours of the cards. The timing is that of the sister board, and the colours were measured in
  the video.

## Guessed, or measured without the board

* All colours other than the strips: from the video, which has its own faults
* Column 31 of the table is blue: the PAL has no term for it, the video shows it
* The score box is lilac on a purple strip and light blue on a blue one: seen in the video
* The clock of the Z80 and the picture timing: from sister boards. The video agrees: 60 s of the demo of the real machine
  match this core at 61.00 pictures a second in the first 14 s and in all 60 s. With MAME's crystal / 4 the match is weaker
  and the speed drifts
* The colours of `koikoi`: the same as those of `koikoip2`. No video of it was found
* The outputs 2 to 4, and the names of the switches: the program shows what they do, not what the manual called them
* Strength of the sound: the levels of an AY-3-8910 with 1 kOhm at its outputs, as in MAME, and a plain sum of the three
  channels. The resistors on the board are not known

## Differences from MAME 0.289

* `koikoi` can be played. Its inputs at 9000 are active high, and MAME holds them the wrong way round. Its keys have other
  numbers than those of Part 2.
* The keys are a plain matrix of rows and columns. MAME has a counter of reads in its place, and only player 1.
* Port 2 isn't a watchdog. Output 6 turns the picture and output 7 switches the interrupt; MAME has neither
* Switch 7 of Part 2 is Flip Screen, MAME calls it unknown
* 61.03 Hz, a slower Z80, and colours as described above

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others and `rtl/jt49` by Jose Tejada, see the files; jt49 has
a change for the volume levels and the 16 envelope steps of the AY-3-8910. `sys` is the MiSTer
framework.
