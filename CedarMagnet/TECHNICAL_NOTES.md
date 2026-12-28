# A Day In Space / War Mission: technical notes

Arcade core for A Day In Space and War Mission (EFO, 1987). Written from the
programs on the disks, the wiring manual and the facts collected in MAME. No
schematics of the board are known.

- Five Z80 at 4 MHz: main board, two picture boards, object board, sound board
- Two AY-3-8910 and an MSM5205; everything is loaded from a floppy disk
- 248 x 192 picture on a vertical monitor, 15.625 kHz
- Needs an SDRAM module (32 MB or more)
- ROMs are not included: put `mag_day.zip`, `mag_war.zip` and `cedmag.zip` in
  `games/mame`

## Controls

Joystick 8-way. War Mission: button 1 guns, button 2 bombs, button 3 does nothing. A Day In Space: all three buttons fire.
Both: Start 1P, Start 2P, Coin 1, Coin 2, Pause, Test.
In A Day In Space the players take turns and both controllers work for either
player. War Mission is for two players at once. The board has no coin lockout
and no tilt switch.

## Settings

The board has no DIP switches. After loading, the program looks once at its
test button. "Restart with test and settings" in the menu holds the button for
it: the input test appears. The Test button then turns to the settings page. The game keeps settings and scores
on its disk. The core saves what the game wrote when the MiSTer menu is opened.
Reset starts the game again. The old picture stays for about 4 seconds then, partly
upside down: the memories keep it until the program clears them.

## Menu

- Picture rate: the board makes 50 pictures a second. Many monitors can't show
  that, so the core starts with 55 Hz (the same line rate, fewer lines).
- With 55 Hz the vertical blanking is shorter, so the picture and object boards
  run faster to be ready before the beam (6.67 and 5.71 MHz).
- Game speed: with 55 Hz the game runs 11 % faster and smoothly (the main processor
  runs at 4.44 MHz then, not 4 MHz, to have the same time for each picture), or at its
  original speed with one picture in ten shown twice.
- Flip screen: added, the board has no such switch.
- CRT Position, Shorter Picture (Off, 6%, 12%): added, for monitors that hide the ends
  of the picture. Every line is shown in 15/16 or 7/8 of its time, in the middle of its
  place. The line rate stays 15.625 kHz. The picture comes one line (64 us) later.
  Only without a scandoubler. H Position moves the picture along its length.

## Where the core differs from MAME (driver of December 2026)

- Both copy protections answer as the programs expect: the 7 bit shift register
  at port 7C and the damaged disk block. MAME patches the checks out.
- Settings and scores that the games write to their disk are kept.
- Port CC of a picture board can be read; War Mission turns colours with it.
- The blitter takes time and the picture is drawn line by line, so a moving
  object can show a thin strip of the next picture now and then.
- Sound is about half as loud as in MAME, the balance is the same.
- A new time constant for the sample clock is taken at the end of the count, as the
  Z80 CTC manual says. MAME starts the count again at every music step. The pitch
  or volume of a note can differ by a step because of that.

Taken over from MAME's driver of September 2026: the object processor's interrupt lasts
until its program writes to port 9C (the programs of both games do), its memory bank
is apart from the one the main board sees, a copied square ends with its block of
memory, and the main processor sees the vertical blanking at port 20, bit 4. In MAME
Super Contra and Cocomania need these. They were not run here, their disks are missing.

Taken from the programs, not measured on a board: 50.08 Hz with 312 lines,
5 MHz dots, the load of the sound chips (1 kOhm assumed).

A Day In Space overlooks a press of Start now and then, about one in four. The
program does that itself, also in MAME (52 of 200 presses at random moments; the
same 40 presses: MAME 7, this core 7 at 50 Hz and 14 at 55 Hz), and
holding the button longer does not help: release it and press again.

The credit text of War Mission can stay behind on the start screen. The program
does that itself, also in MAME, depending on the moment of the coin.
