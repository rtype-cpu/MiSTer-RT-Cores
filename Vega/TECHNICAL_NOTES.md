# Vega: technical notes

**MAME status: not working** (with imperfect graphics). It stays marked that way here.

8035 at 10.7 MHz, 8255, INS8154, AY-3-8910, DP8350 picture controller. Vertical, 596 x 240 dots.
Written from the board's four schematic sheets, MAME's driver and the program itself. All code for this board is new;
the sound chip is jt49 by Jose Tejada (GPL-3, in rtl/jt49).

## Controls
Stick: left, right, up (forward), down (back). Fire, Start, Coin 1, Coin 2, Tilt, Pause.
The game is for one player only. Both pads work. The board has no coin lockout.
Added: a very short tap of a coin button is made about 60 ms long, because the program misses presses under two pictures.
The board has one more input next to these; the program never reads it, so it is not connected.

## Picture rate and game speed
The board makes 312 lines at 48.99 Hz. The core starts at **55.38 Hz** and stays there: 276 lines, 15.29 kHz, with
the whole picture and 36 blank lines fewer. The menu option "49 Hz (original)" gives the board's own timing; it is off.

The game moves one step per picture, so at 55 Hz it runs **13% faster** than on the board. Its TIME counter goes down once
every 56 pictures: every 1.01 seconds at 55 Hz, every 1.14 seconds at 49 Hz.
"Game Speed at 55 Hz: Original (uneven)" keeps the board's average speed by leaving out 3 steps in 26; movement is less smooth.
The pitch of the sound is the same in all cases.

## Menu
- Flip Screen (added): turns the picture round. The board can't do this.
- CRT H Position, CRT V Position: 2 dots and 1 line per step.
- Shorter Picture (added): for tubes that cut the top lines with TIME and HI or the bottom. The 596 dots of a line are sent in 15/16 (6%) or
  7/8 (12%) of their time, in the middle of their old place. Line rate, picture rate and the game stay the same. If one end is
  still cut, CRT H Position moves the picture towards the other.
- Picture Rate, Game Speed at 55 Hz: see above.

## Switches
- Coin 1 (switches 1-3, "RIGHT" on the title screen) and Coin 2 (4-5, "LEFT").
- Extra Play at: with this score, 3000 or 4000, the game goes on once more when the time is up.
- Bomb Speed: High drops bombs twice as often in the monster stage.
- Switch 6, "Speed" in MAME, is never read by this program and is not in the menu.

## Different from MAME
- Crystal 10.7 MHz, as on the drawing. MAME uses 10.92 MHz, so its game and its sounds are 2% faster and higher.
- The background colour PROM r9 is used, as on the drawing. MAME leaves it out.
- Moving objects can take steps of 2 dots over the whole width, as on the drawing. MAME places them at half scale.
- The character PROM decides where the ship goes behind the text.
- The picture zooms by 2 for a moment when the rocket leaves the planet.
- The ship's drawings change every picture; in MAME every second one.

## Guessed
- **T1.** The drawing ties this processor input to a sound chip output that the program leaves at 0. With 0 the MLS
  counter can never rise and the game can't be finished, so the core gives it 1. MAME gives a random value.
- **Colour levels.** Worked out from the resistors of the schematic with a black level of 2.6 V (`tools/vega_colors.py`).
  Brown follows the drawing's R61 = 560 ohm. The black level is a choice: no photo of a real screen was found.
- **Order of rom5/rom6 and rom11/rom12.** Chosen by the picture; the wrong way round gives wrong outlines.
- **Phase of the 5.35 MHz dot clock** and of the zoom lines: may shift a colour edge by one dot or a line.
- **Border:** the left 30 and the right 6 dots show the background; the first text column takes its colour from its own character.
- **Sound:** the small filter on the board (above 30 kHz) is left out.
- PROM r11 is never read by this program (checked over five minutes of play).

## ROMs
MAME set vega, 16 files. Not included.

## Checked
See COMPARISON.txt in the release. Ran on a MiSTer with a vertical CRT at 55 Hz on 2026-12-27: good picture and all three stages, but the tube
hid the top lines. With Shorter Picture 12% and CRT H Position +7 the whole picture fits there. Nobody has listened to the sound yet.
