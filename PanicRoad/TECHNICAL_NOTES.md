# Panic Road: technical notes

Arcade core for Panic Road (Seibu Kaihatsu, 1986, Taito license), a pinball game,
written from the game program, the PROMs and photos of the board, with the
descrambling of the picture ROMs from MAME. No schematics are known.

**This game is marked "not working" in MAME (0.276): there the ball goes through
walls and flippers. In this core the collision works.** See below.

- V30 at 8 MHz, Toshiba T5182 (a Z80 with its own ROM) and YM2151 at 3.58 MHz
- 256 x 224 picture on a vertical monitor, 15.31 kHz, 59.8 Hz
- Set `panicr` (Japan) and `panicrg` (Germany)
- Needs an SDRAM module
- ROMs are not included: put `panicr.zip` and `t5182.zip` in `games/mame`

## Controls

Left Flipper, Right Flipper, Left Shake, Right Shake, Start 1P, Start 2P,
Coin 1, Coin 2, Pause. Two players take turns, each with the own controls. The
Start and Coin buttons of the second pad are those of player 2. The board has no
service credit, no tilt switch and no coin lockout.

## The collision

The program reads the walls and flipper zones around the ball from 8000-bfff, four
pixels per byte, and compares them with a ring of the size of the ball. MAME gives
the leftmost pixel in the highest bits, so the order of the pixels is mixed up and
the ball falls through. The rings in the program only make a circle with
the leftmost pixel in the lowest bits. The program also adds four pixels to the
place it reads, which fits the picture of the ball only if the data come four
pixels further left. The core does both. In the turned picture of player 2
(cocktail) the program uses another place, and the core follows it.

This is worked out from the program and the picture data. It was not measured on a board.

## Added, not on the board

- Flip Screen: turns the picture by 180 degrees, for a monitor that is turned
  the other way. The board itself turns it only for player 2 in a cocktail cabinet.
- Each coin press gives one short pulse. The game stops with COIN ERROR when a
  coin switch stays closed too long, and does not go on until it is switched off.
- Pause (starts and ends with the blanking, so the game stays exact), and moving the picture on a CRT.

## Where it differs from MAME (0.276)

- The collision, as above.
- The processor is a V30, as on the board (Sony CXQ70116). MAME runs a V20, which is slower
  with words. So scenes that wait for the processor, such as the title, are shorter here than in MAME.
- The picture is turned for player 2 in a cocktail cabinet.
- The parts of the picture can be switched off by the program (d80a).
- The register addresses of the scroll chip move with bits 4 and 7 of d800.
- The second interrupt comes at line 28 as in the timing PROM, not at line 0. The
  program uses it only for the watchdog.
- MAME names the bonus switch 5k 10k up to 50k 100k. The program multiplies by 10,000, so the
  extra ball comes at 50,000 and then each 100,000 points, up to 500,000 and each 1,000,000.
- 256 lines at 15.31 kHz, 59.8 Hz instead of 60 Hz.

## Guesses, not known from the board

- Which of the bits 0 and 1 of d80a switches the sprites and which the background
  (taken from Fail Gate, a later board of the same maker). The program always switches both
  together, so it makes no difference in this game. The text bit is known.
- The exact line rate. A note from a board says 15.32 kHz and 60 Hz; the core has 6 MHz
  pixels with 392 per line. The place of the sync pulses.
- That scroll and sprites are taken once per picture, at the start of the blanking.
- The clocks of each instruction of the V30 are those in MAME, which are not measured for
  every case (waiting for the queue and the bus).
- That a timer of the YM2151 starts on the next step of 64 clocks (jt51), not at once
  as in MAME. Notes come a few ms earlier or later, the music is the same.
- Bit 5 of the sprite attribute (set for some sprites, no effect here) and the
  PROM d.9b (not used here).
- The collision, as far as said above.

## Simulation

`sim/` compares the running game with MAME (pictures, memory, register writes,
sound; for this MAME gets the right collision, and the core the instruction times of the V20) and the core's own rules with
a separate model of the picture.

Uses T80 (Daniel Wallner and others), JT51 (Jose Tejada) and an 8086 made from the
microcode by nand2mario (z8086), changed for this core.
