# Beam Invader / Dora-chan: technical notes

One arcade core for two closely related boards, written from the game programs
and the facts collected in MAME. No schematic of either board is known.

| Game | MAME set | Status in MAME |
|---|---|---|
| Beam Invader (Teknon Kogyo, 1979) | beaminv | not working in MAME: no sound |
| Pacom Invader, set 1 and 2 (Pacom, 1979) | pacominv, pacominva | not working in MAME: no sound |
| CTA Invader (bootleg) | ctainv | not working in MAME: no sound |
| World Invader (bootleg, MAME 0.284 or later) | worldinv | not working in MAME: no sound |
| Dora-chan (Alpha Denshi / Craul Denshi, 1980) | dorachan | not working in MAME: no sound |

**The core is silent.** Nobody has documented the sound circuit of these boards
and there is no recording to go by, so nothing was invented.

- Z80 at 2.433 MHz, one bit per pixel, Dora-chan with a colour PROM
- 256 pixels on a vertical monitor, 15.596 kHz, 59.99 Hz
- ROMs are not included: put `beaminv.zip` and `dorachan.zip` in `games/mame`
  (the clones may be in their own zips)

## Controls

Fire, Start 1P, Start 2P, Coin, Pause. The boards have one coin switch and no
service, tilt or coin lockout.

The Invader games have a knob for each player: spinner, mouse, paddle, analog
stick or left/right on the pad. The control moved last sets the position. With
one knob for both players set P2 Knob to Shared with P1.

Dora-chan has a joystick and one button.

## Added options (not on the boards)

- **Flip Screen** turns the whole picture round. The games are made for a
  monitor turned counter-clockwise; a clockwise monitor needs this On.
- **P2 Picture**: the programs always turn the picture of player 2 round, for the
  far side of a cocktail table. Upright turns it back.
  The one picture in which the player changes can be part one way and part the other.
- **Color Overlay**: the coloured sheets as MAME draws them. Dora-chan has real
  colours and no sheet.
- **Shorter Picture** (in CRT Position): sends the 256 dots of a line in 15/16 (6%) or 7/8 (12%) of their time, in the
  middle of their old place, for tubes that hide the top and bottom of the game. Line and picture rates, sync pulses and
  the game stay the same. Off is the timing of the board.
- **CRT Position** (a new value is taken over once per picture, away from the sync), **Pause** (starts and ends between two pictures).

## Switches

The texts follow what the programs do. MAME 0.276 to 0.289 differ:

- Pacom Invader: bonus life at 1000, 1500, 2000, 2500 (MAME: 1500, 2000, 2500, 3000)
- World Invader: bonus life at 1000, 2000, 3000, 4000 and faster bombs at 49, 39,
  29 enemies or never (MAME has the texts of CTA Invader)
- Dora-chan: MAME calls all three switches Unknown. Switches 6
  and 7 reach the program but changed nothing on the screen in 100 seconds of play,
  switch 8 changes how the animals move.

## Guessed

- **Picture timing.** Only the 9.732 MHz crystal and "about 60 Hz" are known.
  312 pixels by 260 lines gives 59.99 Hz, and just 10 processor clocks per
  picture more than MAME has.
- **Processor clock**, a quarter of the crystal, as in MAME (marked there as not verified).
- **Interrupts** at both edges of the line counter bit 128, as in MAME (marked there as not verified).
  The programs read that bit in their interrupt routine, which fits.
- **Place of the sync pulses.** They are placed to centre the picture.
- **Protection of Dora-chan.** The real part is not known. As in MAME, the three
  command pairs that the program uses give the answers that it wants.
- **Visible lines**: 216, Dora-chan 240, as in MAME.
- **Colours of the sheets**, from MAME's layouts.
- **Outputs 1 and 3** drive lamps, coin counter and sound on the board. Which bit does
  what is not known for sure; only the start lamps are used (on the user LED).
- **Knob range**: the whole range for Beam Invader, 35 to 95 (hex) for the others,
  which is where the programs stop.

## Simulation

`sim/` compares the board with MAME: pictures, memory and every output with its time.
World Invader is newer than MAME 0.276; its ROMs were run there in the machine of
Beam Invader, and again as its own set in MAME 0.289, with the same result.

Uses T80 (Daniel Wallner and others) and the MiSTer framework.
