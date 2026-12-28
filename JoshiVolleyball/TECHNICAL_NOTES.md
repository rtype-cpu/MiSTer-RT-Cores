# Joshi Volleyball: technical notes

Women's volleyball on a vertical screen (Allumer / Taito, 1983), MAME set `josvolly`: one player against the computer or two
players in turn.

**The game is marked as not working in MAME**, still so in 0.289. There it can be played, but too fast, and without the crowd
and the sound of the ball. What this core does differently is listed below, and so is everything that had to be guessed.
Speed and sound follow a video of a real board: https://www.youtube.com/watch?v=qM_YWJIHQ9o (OBS GAME RESEARCH).

Copy the .rbf to `_Arcade/cores`, the .mra to `_Arcade` and your own `josvolly.zip` to `games/mame`. No ROM is part of this
core.

## Controls

Stick with eight directions and two buttons: 1 serves and receives, 2 attacks.

Keyboard, as in MAME: arrows, left Ctrl, left Alt; player 2 R F D G, A, S; 1 and 2 start, 5 and 6 coins, P pause.

With Cabinet on Upright the program reads one set of controls for both players, so both pads play. With Cocktail each player
has their own, and the program turns the picture for player 2.

## Switches

| Switch | |
|---|---|
| Difficulty | four tables of the program, Easy is all off |
| Harder Every | 60, 90, 120 or 150 seconds until the next, harder step |
| Test Mode | shows memory, switches, buttons and sounds |
| Demo Sounds | Off is all switches off, as delivered in MAME |
| Cabinet | Upright or Cocktail |
| Coin 1 | 1, 2, 4 or 5 coins for a credit |
| Coin 2 | 1, 2, 4 or 5 credits for a coin |

Not in the menu: switches 1 and 2 of the first bank stop the link between the processors, 8 stops the start of a game, and
no use was found for switches 1 and 2 of the second bank. All have to stay off.

## Added, not on the board

* Flip Screen in the menu, CRT Position, and Pause
* Crowd and Ball Sounds can be switched off, for the sound as MAME has it
* The program throws out a coin that takes longer than two thirds of a second, as a cheat. A held button would be one, so each
  press here makes one coin of 0.1 s

## The board

Two Z80, two 8741A with the same program as link between them (one also reads the switches), 8255 for the controls, two
AY-3-8910, 8 bit samples in a ROM. No coin lockout was found; the two coin counters are at port C of the 8255.

Main processor: 0000-7FFF program, 9000-9FFF and A000-A7FF work memory with the sprites at A380 and A780, A980 bank of the
tiles, AA80 flip and colours, AB00 scroll, AB80 sprite flips, B000-B7FF picture, ports 7E and 7F first 8741.

Second processor: 0000-0FFF and 2000-3FFF program, 4000-43FF work memory, 8000-8003 8255, A000 and A001 second 8741, ports 00,
01 and 40, 41 sound chips, 81 lets the NMI through, C1 ends the interrupt.

## Measured in the video of a real board

| | video | this core | MAME |
|---|---|---|---|
| Pictures a second | 61.0 | 61.04 (15.625 kHz, 256 lines) | 60 |
| Interrupts of the main processor | one for each picture | the same | 120 a second |
| First balls of the intro until the title | 36.8 s | 36.8 s | 24.8 s |
| "1 PLAY START" until the court is seen | 2.18 s | 2.20 s | |
| One step of the intro, of a rally | 3 and 4 pictures | 3 and 4 pictures | |
| Steps of the music | 183.1 a second | 183.1 a second | 120 a second |

The steps give the clock of the main processor: with MAME's 4.5 MHz the intro would take steps of 2 pictures. With a full 3 MHz
the rallies would take 3, just so. The processor here stands still for one clock in 44; on the board it most likely
waits for the picture memory at times.

The music goes on one step with each NMI of the second processor. MAME gives one NMI for each byte from the first processor,
as a guess. Ten notes of the video take 1.966 s, and the coin jingle fades every 0.175 s: 360 and 32 steps, so 183.1 a second.
That is 1.5 MHz / 8192, and three to a picture. The core makes its NMI that way, from the first write to port 81 on.

## The recorded sounds

MAME loads the ROM aa0-14.4j and leaves it silent. It holds eight pieces of 1 KB, 8 bit samples: 0 to 2 a crowd, 3 to 7 the
hit of a ball. The program of the second processor writes to the ports of the sound chips, which MAME logs as unknown:

| Port | Use |
|---|---|
| A of the first chip | speed: 1.5 MHz / (192 - value) samples a second |
| B of the first chip | which piece, 0 to 7 |
| A of the second chip | bits 0-3 strength, bit 6 stops |

Its interrupt does nothing but choose the next piece, so the end of a piece must be what causes it. All this came from the
program first. The sound of the video then showed the same pieces in the same order (ROM and recording correlate with up to
0.96), and gave the speeds (0.05 % off at most), the uneven strength steps and the low pass at 3.6 kHz.

## Guessed, or not proven from the board

* The one clock in 44, see above: the amount is measured (between 1.5 and 2.4 %), the way it comes about is not
* Line rate: 61.0 pictures a second are measured, 384 dots of 6 MHz and 256 lines are what fits them
* Loudness of the recorded sounds against the music, and the low pass of the music (3.3 kHz): measured in the video, but only
  to about a fifth, and the way to the recording may have a part in it
* The six voices of the sound chips pull each other down, as with outputs tied together: how jingles fade in the video
  fits 2 kOhm to ground, the parts were not seen
* Port B of the second sound chip is written too, its use is unknown
* Clocks: 3 MHz for the second processor and 1.5 MHz for the sound chips, as in MAME (the recorded sounds confirm the
  1.5 MHz). The 8741 run at 6 MHz, the most the chip allows; MAME gives one of them 9 MHz
* The link between the two 8741: as in MAME. The NMI from a divider of the sound clock: its rate is measured, its source is not
* Names of the switches: the program shows what they do, not what the manual called them

## Differences from MAME 0.289

* Speed: one interrupt for each picture, 61.04 Hz, a slower main processor and an 8741 with a clock it can take
* The music plays at the speed of the video
* The recorded sounds are played, and the music has a low pass
* Sprites run off the edge of the picture one dot after the other; in MAME they disappear at once
* A coin button can be held

## Licence

GPL 3 or later. `rtl/T80` is by Daniel Wallner and others and `rtl/jt49` by Jose Tejada, see the files; T80 has a change for
the NMI, and jt49 has one for silent periods. `sys` is the MiSTer framework.
