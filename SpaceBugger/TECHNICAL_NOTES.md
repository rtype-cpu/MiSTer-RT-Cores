# Space Bugger: technical notes

**MAME status: not working.** MAME plays the set used here (sbuggera), with random colours; its main set (sbugger)
is marked as not working because one ROM is badly dumped. This core plays sbuggera only.

8085A at 3 MHz, 8156, two SN76489, 64 x 16 characters of 8 x 16 dots. Vertical, 512 x 256.
All code for this board is new. No schematic is known.

## Controls
Stick up and down, Fire Left, Fire Right, Start 1P, Start 2P, Coin, Pause.
The machine has one set of controls for both players; here both pads work. The board has one coin switch and no
service button, tilt or coin lockout.

## Menu
- Flip Screen (added): turns the picture round. The board can't do this.
- CRT H Position, CRT V Position: steps of 8 dots and 1 line.
- Line Rate: 15.7 kHz (15.707 kHz, 58.17 Hz) or 16.2 kHz (16.198 kHz, 59.99 Hz). The game runs at the same speed with both.
- Colors, Blinking, Sound Speed: other readings of what is guessed, see below.

## Switches
MAME calls most of them unknown. Read from the program and seen in play:
- Difficulty: how fast the bugs move.
- Extended Play: after the last ship a coin within 12 seconds continues the game.
- Bugs Fire in Color Stage: whether the big bugs shoot in the stage that follows each wave.
- Barriers From Wave 5: "None" leaves you without cover from wave 5 on.
- Extra Enemy From Wave 3: an enemy that appears between the barriers.
The nine other switches MAME lists (PA 1, PA 7, PB 0-6) are never used by the program and are not in the menu.

## Guessed
- **Colours.** The board has no colour PROM. Each character has a colour byte; the program uses bits 0-2 as eight plain
  colours, so they are taken as red, green and blue. The order is not known: Colors BGR swaps red and blue.
- **Background colour.** After each wave the program fills all 1024 characters, blanks too, with colour byte 28h.
  Bits 0-2 are then 0, so bits 3-5 are taken as the background: black bugs on a magenta field. MAME shows no background.
- **Blinking.** Bits 6 and 7 are only set on a few stars, the number of the player whose turn it is, and some text.
  They may have meant blinking or brighter. Off by default; Blinking On makes them blink.
- **Picture timing.** 768 dots x 270 lines x 60 Hz gives 12.4416 MHz, and the board's crystal is 12.440 MHz, so 16.2 kHz
  is probably the original. The default is 15.7 kHz because it is easier on 15 kHz monitors.
- **Sound interrupt.** Its clock is taken as 187.5 kHz (3 MHz / 16, 1476 times a second); MAME guesses 200 kHz.
  It only changes how fast the sounds run. Sound Speed 200 kHz sounds as in MAME.
- **Sound chip clock.** 3 MHz, MAME's guess. It sets the pitch.
- **Volume balance** of the two sound chips: equal, as in MAME.

## ROMs
bug_d10.u32 is marked in MAME as a bad dump, missing in this set. Its code fits the other ROMs without a gap,
and nothing wrong was seen in play. ROMs are not included.

## Start after a coin
Start can seem dead for some seconds after a coin. The program first finishes the title or point table it is showing
(0.4 to 8.4 seconds in 66 tries) and only then looks at the Start buttons. After that it looks away for 0.23 seconds every
5.8 seconds. The original program does this in MAME too: 66 tries gave the same picture and result in both.
Press Start again, or hold it.

## Checked
See COMPARISON.txt in the release. Run on a MiSTer with a 15 kHz monitor on 2026-12-27: steady, upright with Flip Screen,
complete; coin, controls, explosions, score and pause work.
