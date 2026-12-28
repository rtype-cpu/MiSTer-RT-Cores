# Dai-Fugo: technical notes

Dai-Fugo (大富豪), a card game for one or two players on a vertical screen, by Seta Kikaku for Sega and Esco, 1983.
MAME set `daifugo`.

**Partly an imitation, here and in MAME.** The board has an 8741, a small processor of its own that reads the coins and the
keys. Its program was never dumped. MAME 0.289 runs the game with the changed program of a sister game's 8741 and marks it
"protection not emulated". It doesn't have MAME's "not working" flag, but it is not the original board there either. This core has
an 8741 imitation that was written from what the main program expects and from what that sister chip does. The game can be
played with it from the coin to the end, but nobody can say that every detail is that of the real board. What is imitated is
listed below.

Copy the .rbf to `_Arcade/cores`, the .mra to `_Arcade` and your own `daifugo.zip` to `games/mame`. No ROM is part of this core.

## Controls

The board has a panel for each player: eight keys A to H below the cards, Yes, and No, which is also Pass. A card is played
as soon as its key is pressed.

With a stick: left and right choose a letter that is in the picture, which is then shown inverted. The first touch only shows
the marker.

| Button | |
|---|---|
| 1 | play the marked card |
| 2 | Yes |
| 3 | No / Pass |
| more | Start 1P, Start 2P, Coin 1, Coin 2, Pause |

Keyboard, as in MAME where it has the key: A to H cards, M Yes, N No / Pass, 1 and 2 start, 5 and 6 coins, P Pause.

The second player sits at the other side of the table and sees the cards of that side upright. For that player's stick left
and right change places.

## Switches

| Switch | | |
|---|---|---|
| 1, 2 | Difficulty | Easy, Normal, Hard, Hardest |
| 3 | Coinage | 1 coin 1 credit, 1 coin 2 credits |
| 4 | Flip Screen | the board's own |
| 5 | CPU Cards | not open, open: the cards of the computer player opposite are shown |
| 6 | Time | 300, 400 |
| 7, 8 | not used by the program | |

## Added, not on the board

* Playing with a stick, and the marker
* A second Flip Screen in the menu. The board has its own as switch 4; both together cancel each other
* CRT Position, and Pause

## The board

No schematic and no video of a real machine was found. What follows comes from the parts list in MAME and from the program.

| | this core | source |
|---|---|---|
| Crystal | 12 MHz | parts list |
| Z80 | crystal / 4 = 3 MHz | as MAME, which guesses it |
| Sound | AY-3-8910 at crystal / 8 = 1.5 MHz | as MAME, which guesses it. The notes of the game are then 7 cents beside concert pitch, so it fits, but 1.4 to 2 MHz could be tuned too |
| Picture | dots crystal / 2, 376 x 266, 272 x 224 visible, 15.957 kHz, 59.99 Hz | the program sets the picture controller to these numbers |

Memory: 0000-6FFF program, 8000 and 8001 the 8741, 8464-867F protection, 8800-8FFF work memory, A000-A3FF tile numbers,
B000-B3FF attributes (bits 0-4 colours, 5-6 tile number bits 8 and 9, 7 tiles from ROM). Ports: 00 and 01 picture controller, 24
watchdog, 40 and 41 sound chip. Its port B reads the switches, bit 7 of its port A turns the picture. Port 60 is written once,
its use is unknown.

## Imitated

* **The 8741.** The main program shows which commands it sends and what it does with the answers. The meaning of the commands
  comes from the 8741 of a later game of the same maker (Hanaawase), which gets the same ones. It answers 11 ms after the
  question with the number of the key that is down and with one credit at a time. A credit counts when the coin has gone
  through. A coin that stays longer than 16 answers, about a quarter of a second, is thrown away. The core's coin button always
  gives a coin of 0.1 s, however long it is held.
* **The numbers of the keys.** Those of the cards, Yes, No and the starts are what the main program compares with, so these are
  certain. Other keys the panel may have had are not known.
* **The protection at 8464-867F.** The program wants certain values at 8465, 8469 and 8471 and a certain sum of 8630-867F, or it
  stops or misbehaves on purpose. This core gives exactly those, as MAME does. What really sits there is not known.

## Guessed

* The clocks of the Z80 and the sound chip, see above
* The strength of the colours: resistors of 1 k, 470 and 220 Ohm, as in MAME
* The strength of the sound: levels of an AY-3-8910 with 1 kOhm at its outputs, as in MAME, and a plain sum of the channels
* The time after which the watchdog starts the board again: 3 s, as in MAME
* The names of the switches: the program shows what they do, not what the manual called them

## Differences from MAME 0.289

* Difficulty: MAME has Normal and Hard the wrong way round. The table in the program (5FE0) puts them in this order
* MAME calls switch 5 "300/Not Open" and "400/Open". The program uses two switches for that: 5 shows the cards of the computer
  player opposite, and does it in the position MAME calls Not Open, and 6 is the time, which MAME calls unknown. The time
  is 400 and the cards are shown with the switches as MAME sets them
* The numbers on the screen, the sound and the memory are the same as MAME's, see `COMPARISON.txt` of the release

## Would help

A dump of the real 8741, a photo of the control panel or the instruction card, or a video with sound of a real machine.

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others and `rtl/jt49` by Jose Tejada, see the files; jt49 has a change for the
volume levels and the 16 envelope steps of the AY-3-8910. `sys` is the MiSTer framework.
