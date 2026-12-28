# Rotary Fighter / Space Stranger: technical notes

One core for two related boards with an 8080 family processor and a 256 x 256 bitmap:

| Game | Maker | Year | ROM set |
|---|---|---|---|
| Space Stranger | Yachiyo | 1978 | sstrangr |
| Space Stranger 2 (colour) | Yachiyo | 1979 | sstrangr2 |
| Rotary Fighter | Kasco | 1979 | rotaryf |

ROMs are not included.

Picture: 15.625 kHz, 59.64 Hz, vertical, monitor turned counter-clockwise. On a monitor turned
clockwise set **Flip Screen (added)** to On.

Controls: 2-way stick, Fire, Start 1P, Start 2P, Coin, Service Coin (Space Stranger only), Pause.
With the Cabinet switch on Upright both pads work for both players.

## Sources

* Space Stranger: the schematics of the Super Space Stranger service manual and the program.
* Rotary Fighter: the program, and the memory map in MAME's driver. No schematic is known.

## Where the core differs from MAME 0.276

Space Stranger, from the schematics:

* The processor waits for its turn at the picture RAM. MAME has no waits.
* An interrupt that comes while interrupts are switched off is lost. MAME keeps it.
* Interrupts come at line 96 of the picture and at its end. MAME spaces them half a picture apart.
* Port 44 bit 0 is a line counter bit, in MAME it is the vertical blanking.
* Service coin input.
* Port 42 bit 5 switches the amplifier. The demo is silent.
* Sounds are worked out from the circuits. MAME uses Space Invaders samples and its own effects.
* Space Stranger 2 flashes red when a base is lost, as videos of the board show (menu: Red Flash).

Rotary Fighter, from the program:

* The coin switch calls the coin interrupt. MAME calls it at every picture.
* Switches MAME calls unknown: Cabinet, High Score Reward, Reward Score.
* The seven colour strips on the tube (yellow, pink, blue, yellow, blue, pink, yellow) are placed as measured in
  two photos of one machine in play (from MAME pull request 16398), within about 2 dots: edges at dots 62, 92,
  121, 147, 177 and 203 from the top. MAME has 56, 88, 120, 152, 184 and 208. In the photos all three yellow
  strips look green, MAME makes the outer two yellow-green. Menu: *Overlay Strips*, Photos or MAME.
* The coinage switch gives 1 or 2 credits for one coin. MAME says 1 coin or 2 coins for one credit.

## Guesses

* Space Stranger: the trimmers for the sounds are taken as half way up. A few faint component values
  come from the Space Invaders board, which has the same circuits. The red flash is taken from the
  base explosion signal.
* Rotary Fighter: **all sounds**. The program shows when each sound plays, but not what it sounds
  like, so the core uses the Space Stranger circuits. Also guessed: 2 MHz processor clock, the same
  line and picture rate as Space Stranger, and four timer interrupts per picture (as in MAME).
* The colours of the foil on the black and white cabinets are MAME's. How a photo shows them depends on the camera.

## Added

Flip Screen, Color Overlay switch, Pause.

*CRT Position*: H Position moves the picture along the line in steps of 2 dots, which is up and down on
the upright monitor, V Position moves it sideways by a line. *Shorter Picture*, off by default, is for
tubes that hide the ends of a line: the 256 dots are sent in 15/16 (6%) or 7/8 (12%) of their time from a
one line buffer. Line rate, picture rate and the game stay the same.

GPL-2.0-or-later. The `sys` folder is the MiSTer framework.
