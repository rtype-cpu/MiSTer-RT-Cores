# Notes

No schematic of this board was found. Sources: the operator's manual, the program itself, MAME's champbwl driver.

## Where the core differs from MAME
| | MAME | this core | why |
|---|---|---|---|
| 4 ms interrupt | none, one interrupt per picture | 4 per picture besides the one at vertical blanking | The program has two interrupt routines and tells them apart by bits 6 and 7 of F002, which MAME returns as 0. Its test screen counts them as "INT(16M)" and "INT( 4M)". The 4 ms routine reads the switches and the ball. |
| Fastest ball | 7 counts a picture | 7 counts for each of the 4 or 5 reads of a picture | The program adds up the counts of all reads between two pictures. With MAME's single read and the factory setting (Track Ball Speed 10) a throw by hand is hardly possible. |
| F002 write, F004 write | F002 nothing, F004 clears the interrupt | F002 clears the 4 ms interrupt, F004 the vertical one | order of the writes in the two routines |
| Lines of the 4 ms interrupt | - | 0, 64, 128, 192 | **a guess**, the spacing used by other Seta boards; not measured |
| Lines in a picture | 57.5 Hz | 272 lines, 57.44 Hz | 8 MHz dots, 512 per line |
| Coin switch held | COIN ERROR after 4.4 s | after 1.0 s on the board; the core makes one short pulse of each press | the program counts 255 samples |
| Coin lockout | bit 3 is slot 1, bit 2 slot 2; a lamp only | bit 2 is slot 1, bit 3 slot 2; a locked slot takes no coin | names in the program's test screen |
| Trackball X | right counts down | right counts up | the ball in the game and in the test screen goes the way the hand goes |
| Sprites | drawn once per picture from a copy | read while the picture is drawn, 512 per line at most | how the chips work; seen only in the RAM test at power-on |

## Sprites on one line
The program parks unused sprites on one line outside the picture. When the picture turns for the other side of a table
cabinet about 475 of them are on four visible lines for two pictures. They are empty; the core does not fetch a repeat of
an empty row again, so everything else on the line is still drawn. Only the RAM test at power-on, where all 512 sprites
show the same dots on one line, is more than one line has time for.

## Interrupts
The vertical routine often runs longer than 4 ms, so one of the four 4 ms interrupts is then merged with the next:
the test screen counts 3 of them for each picture. The ball counters keep the movement meanwhile.

## Ball speed in the two versions
The program divides the added counts by a number made from Track Ball Speed (byte 8013, factory 10): 1.5 times it for the
throw in the normal version, 2.5 times it in the location test version (4 times it sideways). The location test version
therefore needs a harder throw at the same setting.

## Memories and pause
A port that reads the address the other port writes in the same clock gets the new byte. When the program and the sound
chip write the same status byte in one clock, the program's write counts. Pause takes hold and lets go only between two
pictures, so the game goes on exactly where it was. The battery RAM is saved only while the game stands still.

## Shorter Picture (not on the board)
For tubes that cut the ends of the lines. The 384 dots of a line are sent in 15/16 (6%) or 7/8 (12%) of the time, in the
middle of their old place; some dots are then 5 clocks of 48 MHz long instead of 6, so their widths are not all equal.
A line keeps its 3072 clocks, so both rates stay the same, and the game sees nothing of it. The positions and this
setting are taken at one place: line 247, dot 505, after its line pulse and before any picture pulse. Made after the same
option of our Space Cyclone core. With Scandoubler Fx or a scan doubler it has not been tried.

## Reset during the power-on test
The program tests the battery RAM by writing over it and keeps the contents in the work RAM meanwhile (0133-02B9). A reset
in that moment (about 0.1 s, soon after the start) loses them, as it would on the board; the next start says "ROM VERSION
NO. ERROR, CLEAR PRESS THE START SW", and Start goes on with factory scores and settings. Loading from the menu cannot
cause it: MiSTer sends the whole battery RAM during its last reset.

## Memory start-up
The SDRAM is started after 341 us of steady PLL lock plus 250 us: all rows closed, 8 refreshes, then the mode.
Builds before 2026-12-27f counted from the first clock edge and could lose the mode command when the lock came late.

## Not known
- The exact lines of the 4 ms interrupt, and what a write to F006 does (probably the watchdog; not built).
- Loudness and filter of the output amplifier.
