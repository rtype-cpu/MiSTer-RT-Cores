# Where the core follows the board and MAME 0.276 does not

From the schematics in the "Manual of Electronics" (sheets of game processor board 72-12033 and audio board 72-12055).

| | Board, and this core | MAME |
|---|---|---|
| Time to draw a list | 6 clocks of 6 MHz for each instruction, one for each step, 31 more after each line (U1, U2) | the steps only |
| 68000 while the list is read | gives the bus to the refresh processor for each fetch | never stops |
| First fetch of a list | from FFFFFE, where the game keeps a JUMP to FFB000 | starts at FFB000 |
| JUMP | word address, data times 16 | data less B00 |
| Beam outside -512 to 511 | off | clipped at the edge of the picture |
| A start while a list is being drawn | cuts the running list off | starts another one next to it |
| Program ROM and audio registers | 2 wait states (jumper W2 at "slow") | none |
| 6840 | by VPA/VMA, in step with the E clock | at once |
| Interrupt from the audio board (level 1) | stays until the 68000 reads the high status byte | ends when it is accepted |
| Flags at F80004 | bits 5 and 4 open (1), bit 3 is the slam flag | 0, 0, always 1 |
| Z80 | 3.579545 MHz, one wait in each instruction fetch, two at 6000 to 7FFF | 3.584229 MHz, none |
| AY-3-8912 | two at 1.789772 MHz | AY-3-8910 at 1.818182 MHz |
| Channels of an AY | A, B and C tied together on one 1K resistor (R1, R2): two or three at once add up to less than their sum | a resistor for each channel |
| Loudness | one channel of an AY is 1.9 times as loud as one square wave of the CTC (R4, R5 75K, R7, R9 620K) | the square wave is 5 times as loud as a channel |
| Watchdog | 2^14 clocks of E times 8, 164 ms | the usual default |
| RAM at 5000 on the audio board | not fitted | there |

The game does not show most of these. What a player can notice: the sounds made with the square waves are much
softer against the others than in MAME (20 dB), and tempo and pitch differ slightly. The menu entry Sound Mix = MAME gives
the square waves MAME's loudness for comparison. It is off by default.

## Coins

The program looks at the coin switch every 5 ms. A coin needs 3 samples closed, then 4 open, and after 40 closed samples the
count starts again. A press that ends within 15 ms after a multiple of 0.2 s is therefore lost, on the board and in MAME.
A coin mechanism never does that, a button can. The core gives one pulse of 88 to 105 ms for each press, also when the game is paused meanwhile.

## Lists that are too long

With two players the messages PLAYER ONE, PLAYER TWO and GAME OVER PLAYER ONE / TWO zoom in between the turns. These lists
need up to 36 ms, but the program starts the next one after 26.3 ms. The end of the list is not drawn, so the GAME OVER
text is missing for about half a second. MAME draws every list to the end.
