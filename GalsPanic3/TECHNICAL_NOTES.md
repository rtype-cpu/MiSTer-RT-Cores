# Gals Panic 3: technical notes

Arcade core for Gals Panic 3 (Kaneko, 1995), all four versions known to MAME
(Euro, Japan, Korea, Hong Kong). Written from the game program and the facts
collected in MAME. No schematics or manual of this board are known. The game is
for adults only.

- 68000 at 14.318 MHz, YMZ280B at 16.667 MHz (mono)
- three GRAP2 picture chips with 512 x 512 pixels each, a priority memory and the
  CG24173 + CG24143 sprite chips
- "Toybox" protection chip, replaced by the description of its commands in MAME
- 320 x 240 picture on a vertical monitor (turned clockwise), 15.563 kHz, 59.63 Hz
- needs an SDRAM module of 32 MB or more
- ROMs are not included: put `galpani3.zip` in `games/mame`

## Controls

Two players at once: joystick 8-way and one button each. Start 1P, Start 2P,
Coin 1, Coin 2, Service Coin, Test, Tilt and Pause work from both controllers.
However long a coin button is held, the game sees one short pulse. The board has
no coin lockout. Pause begins and ends between two pictures, so the game goes on
exactly as it stood. Test Mode, Flip Screen and Demo Sounds are DIP switches.

The settings of the test mode and the scores are kept by the protection chip. They are
saved when the menu is opened.

## Where the core is not like MAME

- Picture rate: MAME has 60 Hz and 512 lines, both guesses. Jackie Chan, a Kaneko
  board of the same year with the same crystal, timing chip and sprite chips, was
  measured at 15.5561 kHz and 59.601 Hz. 460 x 261 at 7.159 MHz gives 15.563 kHz
  and 59.63 Hz.
- Interrupts: MAME has them at lines 240, 0 and 128 of its 512 lines. The core has
  them at the end of the picture, 11 lines before it (where the scroll values of
  the program put the start of the counters) and at line 128.
- Pictures are unpacked with the width and height the program gives. MAME ignores
  them and always writes to the end of the memory. With the sizes, all 186
  packed pictures end exactly where the next one begins in the ROMs.
- MAME unpacks only pictures 512 pixels wide. The program also has a smaller one.
- Unpacking takes time and the program can see that the chip is busy. In MAME the
  busy bit changes with every reading. The speed is that of the core, the one of
  the board is not known.
- Flip Screen works. MAME does not turn the layers.
- Reading the picture chips' registers gives what was written. MAME gives 0, or
  another register.

## Not known from the board

- The order and mixing of the layers and sprites are MAME's.
- The filters and level of the sound.
- The time after which the watchdog resets the board. The core has no watchdog.
- How many sprites the board can draw in one picture. The core draws all of them
  in the vertical blanking, 4 pixels per clock, which is enough for the large
  zoomed letters before a stage.

Uses fx68k (Jorge Cwik).
