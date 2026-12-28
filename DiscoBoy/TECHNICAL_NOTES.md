# Disco Boy / DJ Girl: technical notes

Arcade core for Disco Boy (Soft Art, 1993), its Promat version and DJ Girl,
written from the game programs and the facts collected in MAME. No schematics or
manual of the board are known. The game is for adults only.

- Z80 at 6 MHz, second Z80 at 5 MHz with YM3812 and MSM5205 (400 kHz)
- 384 x 240 picture on a vertical monitor, 15.625 kHz, 59.19 Hz
- needs an SDRAM module (any size)
- ROMs are not included: put `discoboy.zip` in `games/mame`

## Controls

Two players at once: joystick 8-way, Shoot and Jump each. Start 1P, Start 2P,
Coin 1, Coin 2 and Pause work from both controllers. The board has no service
coin, tilt or coin lockout. Service Mode is a DIP switch.

The board has no flip switch. "Flip Screen (added)" in the menu turns the picture
by 180 degrees.

CRT Position moves the picture. If the tube hides both ends of a line (the top
and bottom of this tall picture), use "Shorter Picture (added)": the 384 dots of a
line are shown in 15/16 (6%) or 7/8 (12%) of their time, in the middle. Line rate,
picture rate, sync pulses and the game itself do not change. On the vertical cabinet
where the core was tried, with a monitor turned clockwise, the best setting was
Flip Screen On, Shorter Picture 6% and V Position 3.

## Where the core is not like MAME

- Tile number 2000 (hex) is taken from the second tile ROMs. MAME takes it from
  the first ones, which puts a copyright sign into some background pictures.
- Picture rate: MAME guesses 60 Hz. A board with the same two crystals (12 and
  10 MHz) and the same kind of picture was measured at 59.09 Hz (Poker Ladies
  bootleg, noted in MAME). 264 lines at 15.625 kHz give 59.19 Hz.
- Music pitch: MAME guesses 2.5 MHz for the YM3812. The core uses 3.75 MHz, the
  menu has MAME's pitch too. The tempo is the same. Why:
  - The sound program and many of its tunes are those of the Pang bootleg with a
    YM3812 (pangba in MAME): the same command plays the same notes on the chip.
    Compared with Mitchell's own Pang (YM2413, 4 MHz verified in MAME), these
    tunes have the right key at 3.55 MHz. 2.5 MHz is six semitones too low,
    3.75 MHz one too high. (Some sound effects are the same as Pang's at 4 MHz.)
  - The board has crystals of 12 and 10 MHz only. On a bootleg with the same two
    (Poker Ladies, by Playmark) the FM chip, there a YM2413, was measured at
    3.75 MHz, made from the 10 MHz.
  No recording or photograph of a Disco Boy board was found, so this is not proven.

## Not known from the board

- Pixel clock and sync position. The picture is as wide as on the Mitchell boards.
- The mix of music and samples (MAME's is used).
- How many sprites the board can show on a line. The core shows all 127.
- Whether a change of the sprite ROM bank shows at once (as in the core) or with
  the next picture. It matters for one picture when a stage changes.
- What port 06 and bits 3 and 6 of port 07 do.

Uses T80 (Daniel Wallner and others) and JTOPL (Jose Tejada).
