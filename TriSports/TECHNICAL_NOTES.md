# Tri-Sports: technical notes

Bally Midway, 1989, MAME set `trisport`: pool, bowling and golf on one cabinet with a trackball, for one to four players taking turns.

The board (Bally Midway MCR 68000 with the "Sounds Good" follow-up sound board): 68000 at 8 MHz, 6840 timer, tile layer and
256 sprites, 6809 at 2 MHz with YM2151, 8 bit converter and HC55516 speech. 15.625 kHz, 59.52 fields a second, interlaced, upright screen turned counterclockwise.

## Controls

| | |
|---|---|
| Trackball | trackball or mouse, analog stick, directional pad (either pad: the players take turns) |
| Start-Set | A, left mouse button |
| Select | B, right mouse button |
| Coin 1, Coin 2 | Select, Start |
| Service Coin, Tilt | X, Y |
| Test Switch | L, turns the test mode on and off |
| Pause | R |

## Menu entries that the board does not have

* Flip Screen (added): turns the picture by half a turn, for screens that are turned the other way.
* Interlace, Off (added): 262 lines at 59.64 Hz, every picture on the same lines. Movement does not get slower, the finest detail of the original's 480 lines is lost.
* Shorter Picture, 6% or 12% (added): for tubes that cut the top or bottom. The same 512 dots of a line are sent in 48.0 or 44.8 us instead of 51.2,
  in the middle of the same place, one line later. The sync and everything the game sees stay the same. H Position then moves the picture: with
  Flip Screen on, on a screen turned clockwise, a higher H Position moves it up.
* CRT H and V Position, Trackball Speed, Stick Speed, Pause.

Every press of a coin button gives one coin pulse of at least 0.1 s, also when it is shorter or falls in a pause. The program looks at the coin switches
only thirty times a second and wants to see the same twice, so shorter presses would be lost. Moving the ball during a pause does nothing.

Scores, book-keeping and the settings made with "Battery Options" are in the board's battery memory: use Save in the menu.

## Differences from MAME 0.276, on purpose

1. The processor runs at 8 MHz (MAME: 7.7238 MHz).
2. 6840 single shot counts N+1 clocks, as in the data sheet. MAME counts N+2, and then the program's own check of the picture timing fails and it runs as if on free play.
3. 262.5 lines a field, 59.52 fields a second, interlaced. The sprite list is taken over once for every field.
4. A sprite that runs over the right end of a line goes on at the left end. The dots on the rail at one end of the pool table are drawn in this way; they are missing in MAME.
5. A line has time for a limited number of sprites.
6. Background and sprite memory are 8 bits wide and let the processor wait while they are being read.
7. The watchdog waits 1.6 s (MAX695 on the board), MAME 8 pictures. It matters after Tilt only: the program stops itself there and waits for the watchdog.
8. YM2151 timer A: an overflow in the same internal cycle (0.56 us) in which the program clears the flag is lost, as in the real chip (after Nuked-OPM, which was made from pictures of the chip). MAME never loses one. The sound program clears the flag all the time while it has little to do, so there its music clock runs up to about 4 % slower than in MAME.

## Undumped parts

The PALs of the board are not dumped. What they do comes from the schematics of the same board type (Pigskin 621AD) and from the program.

General parts by others: fx68k (Jorge Cwik), jt51 (Jose Tejada, with changes to its busy sign and timer flags), mc6809 (Greg Miller), sys (MiSTer framework). Everything else is in `rtl/` under GPL-3.0-or-later.
