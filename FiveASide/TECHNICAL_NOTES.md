# Five a Side Soccer: technical notes

An FPGA core for Konami's Five a Side Soccer (1995), a cocktail table game for one or two players, each with a trackball and a kick button. The board is the Konami GX479 "Ultra Sports" board: a PowerPC 403GA at 25 MHz, a 68000 at 8 MHz for the sound, a K054539 sound chip and a picture of 512 by 400 dots.

## Install

* `FiveASide_*.rbf` goes to `_Arcade/cores`
* `Five a Side Soccer (ver UAA).mra` goes to `_Arcade`
* `fiveside.zip` goes to `games/mame`

An SDRAM module is needed (32 MB is enough). The game tests its ROMs for about 20 seconds before the demo starts.

## Controls

* Ball: mouse or trackball, stick or pad. Menu: *Mouse or Trackball* chooses the player, *Stick Speed* how fast the ball rolls with a pad.
* **A** Kick, **B** Fast Roll (added: the ball rolls faster while it is held), **Start** 1P play, **R** VS play, **Select** Coin, **L** Pause. Service and Test have no button by default.
* Start on the second pad is VS play.
* The two players sat face to face at the table. *Player 2 Stands: Opposite* turns player 2's ball around for a real table.

## Settings

The board has no switches. Press Test (assign a button first): roll the ball to choose a line, Kick to enter it, 1P Start and VS Start change a value. GAME MODE goes back to the game. Settings are saved when the MiSTer menu is opened, or with *Save Settings*.

## Picture

The board's picture has 400 lines. On a 15 kHz screen the core shows 200 lines without interlace (15.74 kHz, 60.07 Hz), two lines of the board mixed into one. *Lines: 400 interlaced* shows all of them (15.74 kHz, 59.95 Hz); some tubes do not hold an interlaced picture, so it is only sent when chosen, and never before the ROMs and settings are loaded. On HDMI all 400 lines are always shown.

The monitor stands on its side and turns clockwise. The board has no flip switch; *Flip Screen* is added.

*Shorter Picture* (added, off by default) is for tubes that hide the top and bottom of the picture: all 512 dots are shown in 6, 12 or 16 % less of the line, in the middle of it. Line and picture rate stay the same. Some dots are then a little narrower than others.

## Different from MAME

* MAME shows the picture 60 times a second with all lines at once. Here it has the timing of a 15 kHz screen.
* The program changes pages and then asks the board whether the page has changed. The page follows at once here, as in MAME: a rule with waiting for the end of the picture was tried and made a help screen flicker.
* The processor waits for memory as with a slow program ROM, so the black pause while a new screen is prepared is a few pictures longer than in MAME.
* The echo of the sound chip follows the chip and not MAME. This game does not use it.

* The sound is four times as loud as the chip's own level, which is low.

## Thanks

The 68000 is fx68k by Jorge Cwik (GPL 3). The frame of the core is MiSTer's template.
