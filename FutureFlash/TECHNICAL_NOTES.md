# Future Flash / Laser Base: technical notes

Space shooter with a trackball on Hoei's XBC-101 and XBC-102 boards: Z80 at 2.778 MHz, two picture layers
of 256 x 224 in 16 colours each, two 8253 timers for sound.
Picture 15.43 kHz, 56.3 Hz, vertical (turned counter-clockwise, ROT270 in MAME).
Sets: futflash, futflasha, laserbas, laserbasa.

## Controls
Move, Fire, Start 1P, Start 2P, Coin 1, Coin 2, Service Coin, Pause.
Moving works with a trackball, mouse, analog stick or pad. In an upright cabinet both pads work the one
trackball; with the Cabinet switch on Cocktail each player has their own.
The board has no tilt input and no coin lockout, only coin counters.

## Menu
- Flip Screen (added): turns the picture by 180 degrees. The board turns it only for player 2 in a cocktail
  cabinet. This shows each picture one frame later.
- CRT H/V Position: moves the picture on a CRT.
- Pause when OSD is open: the game waits while the menu is shown. Buttons pressed during a pause do nothing.
- Stick Speed, Trackball Speed.
- Service Mode with Service Test: the board's own tests. On the board the DIP switches choose the test, so this
  menu line replaces them while Service Mode is on.

## ROMs
Not included. The .mra files expect MAME's futflash.zip; the other sets are looked for in it too.

## Sources

Sources: the service manual (schematics on 6 sheets, switch tables, test list), MAME's laserbas.cpp (interrupt
enable, protection chip, sound mixer), and the game program.

## Clocks
Crystal 16.668 MHz. Pixel = /3 = 5.556 MHz, CPU = /6 = 2.778 MHz, timers = /12 = 1.389 MHz.
The CRT controller is set to 45 characters by 274 lines: 360 pixels per line, 15.433 kHz, 56.33 Hz.
MAME 0.276 has the pixels at 6 MHz and the CPU at 4.17 MHz; MAME's later source agrees with the schematics.

## Where the board differs from MAME
1. Picture memory: the CPU has one slot in every 24 crystal clocks and is held until it comes. MAME has no waits.
2. Interrupts: at the start of vertical sync (line 248) and when the fixed layer's address passes the middle
   (line 128, or line 96 when the picture is flipped). MAME: lines 0 and 128. The NMI at line 240 is not on the
   schematics; it is taken from MAME, and the program needs it.
3. Backdrop colour: from colours 16-31 (sheet 6: C4 is high whenever the fixed layer is empty). MAME uses 0-15.
   futflash has black either way. The other three sets select 9 and write purple (62) straight into colour 25
   (program 1D19), so their sky is purple on the board and blue in MAME.
4. HSET, fine horizontal scroll, is not in MAME. The game always sets 4, which is no shift.
5. When the scroll column wraps inside a line, the wrapped part stays on the same row. MAME moves it down one row.
   The polarity drawn on the schematic would give a broken picture, so it is taken as a misprint.
6. SCL blanks the edge columns of the scrolling layer. Not in MAME; the game does not use it.
7. Scroll, flip and backdrop registers are held from vertical sync until the picture starts. The layer select for
   the CPU is taken before that latch, otherwise the program's interrupt routine would write to the wrong layer.
8. A second trackball for cocktail cabinets. MAME has one for both players.
9. Port 22 bits 2-7 read 1. MAME: 0. The program ignores them.
10. DIP switch 2: the manual says On = Difficult. The program agrees (more enemies when the bit is 0).
    MAME has the names the other way round.

## Not known
- The analog part of the sound is not on the schematics. The mix (six 4-bit staircases, equal levels) is MAME's.
- The 60 outputs on ports 20-22 that gate sounds are ignored, as in MAME.
- Protection chip Z1: MAME's equations.

## CPU
The T80 took two clocks too long to accept an NMI: its automatic interrupt-acknowledge waits were used for NMI too.
Fixed in rtl/T80/T80.vhd.
A second fault, same file: an NMI taken right after EI or RETN let the interrupt flag turn on inside the NMI routine, so
a normal interrupt could break into it. The flag now stays off during an NMI (build_2).

## Coin lockout
None on the board. The wiring diagram has only Counter 1 and Counter 2. The program's outputs on port 20 are the two
counters (bits 0 and 3) and the two Start lamps (bits 1 and 2). So the core never blocks a coin.

## Tests
The core with MAME's timing (mame_mode: no waits, interrupts at lines 0 and 128) against MAME's current source,
same inputs on both sides. Compared: 1 KB work RAM every frame, 64 KB picture RAM every 13th frame, every write to a
port with its time, and a screenshot every 97th frame. Times agree within 0.007 lines.

| run | frames | port writes | result |
|---|---|---|---|
| demo | 2600 | 101725 | same |
| one player | 2754 | about 100900 | same, until a ball move in the script falls on the moment the program reads the ball |
| one player again (play1b), other input timing | 3400 | 128901 | same to the end |
| two players, cocktail | 3900 | 159466 | same |
| coin0 to coin3, all values of both coin switches | 900 each | 27981 to 28040 | same |
| dip6: Difficult, 30000, demo sounds on | 1700 | 65502 | same |
| futflasha, laserbas, laserbasa with a game | 1000 each | 26465 to 26473 | same |
| service tests 1 to 8 | 720 each | 97 to 38762 | same; in the sound test the random-number byte FC1D differs in 71 frames, all writes are the same |
| one player with the clock enables of the real build | 620 | 9472 | same |

"Same" for memory means apart from unused stack bytes and single bytes caught while being written.
MAME draws the whole picture at the end of the frame and the core draws as the beam passes, so objects moving at that
moment differ in screenshots. Drawing the core's picture memory MAME's way gives the same picture at
every screenshot except two in the picture-RAM test (1 and 2 pixels), which writes to that memory all the time.
Switches: Cabinet (player 2's picture turned), Difficulty (first wave 9 enemies, or 34 on Difficult), Bonus Life (extra
fighter at 10000, or not until 30000, with the score set by the testbench), Demo Sounds, and all coin values take effect.
"Free Play" for coin slot 2 is the manual's name: the program gives one credit per coin and does not count the coin.
Coins: presses of 6, 28 and 113 frames (0.1, 0.5 and 2 s) on both slots and 6 and 28 on Service, one credit step each.
Sound, 60 s of play1b in half-second pieces against MAME as released: the pieces slide against each other and the
correlation falls as low as 0.3 after 15 s. MAME's 8253 waits up to one clock extra at every counter write, so its voices
drift apart (about 80 ppm). With that one delay taken out of MAME, the core and MAME keep a fixed offset of 3 to 5 samples of
48 kHz up to second 59: correlation 0.99 to 1.00 for most of it, 0.91 to 0.98 from 23 to 38 s and 0.63 to 0.89 in
the last 3 s, where one voice has another phase. Levels agree within 1% up to there. Which of the two has that phase
right is not known.

The core with the board's own timing was run for 1130, 3000 and 4000 frames (directions, one player, two players)
and 10800 frames (192 s, demo and several games), and checked by eye. Flip Screen and the controls have their own test (sim/small.cpp, 80 checks).

Quartus 17.0.2: all timing met (game clock setup slack 12.1 ns of 30), 10408 ALMs (25%), 297 of 553 RAM blocks.

Longer runs: a 17000-frame game (302 s, rounds 1 to 8 and two extra games) matches MAME in all 704808 port writes and
339 of 339 pictures. Extra fighters were given by the same memory write on both sides, and the core got the same value
as MAME at each read of the controls. Pictures every 10 frames: one player 339 of 339, two players 388 of 389 (2 pixels
caught while being drawn). Flip Screen on against off, whole game, every picture after power-on: 9991 exact half turns.

## Second build
Repeated with the changed CPU (demo, one player, two players, coin0 to coin3, dip6): all 567594 port writes the same.
Other three sets, 66 s of play with two players each, and four switch settings each that together hold every value of every
switch: all port writes the same, pictures the same except single ones 1 or 2 pixels off, caught while being drawn.
Flip Screen on against off for all four sets, every picture after the first: exact half turns.
Test trap: with -in the script must not also set the switches, or a change in the middle of a read comes one read early
and the game takes another course (tb.cpp, fixed).

## Pause and picture position (third build)
A pause starts and ends at line 230, so it lasts whole pictures and every divider and interrupt is where it was.
340 pauses at random moments (128 with a coin held down, others just before or after a coin, two thirds with buttons and
coins pressed during the pause): not one clock of game time differs from a machine that was never paused.
CRT H/V Position: all 256 positions right; 1000 changes at random moments leave every sync pulse 26 pixels or 4 lines long.
Before the change 116 of them were cut or stretched. New values are taken over at line 100. Test: sim/pause.cpp.
One player (play1b, 3400 frames) against MAME again: all 128901 port writes the same.

## Start on a cabinet
Start does nothing at first after a coin. MAME does the same: with one coin a short press works from about 140 pictures
(2.5 s) after the coin is let go, when PUSH BUTTON is on the screen. Earlier ones are ignored, one still held then counts
when let go.
