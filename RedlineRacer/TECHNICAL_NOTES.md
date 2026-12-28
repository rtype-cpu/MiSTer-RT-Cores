# Redline Racer: technical notes

A racing game by Cinematronics (1987) on the Leland main board with a second sound board (80186, three timer chips, eight converters), written from what is known of the boards and from what the programs do. MAME was used to compare the result with.

- `Redline Racer (2 players).mra` (redlin2p). The ROMs are not part of the core.
- Needs an SDRAM module.
- The monitor of this game is turned counter-clockwise. On a monitor turned clockwise set **Flip Screen (added)** to On. The board itself cannot turn the picture.

## Picture rate
The board makes 424 x 256 dots at 16.9 kHz and 66 pictures a second, too fast for a 15 kHz monitor. The core lets the game run at its own speed and shows its newest complete picture with a second generator at **15.70 kHz, 59.92 Hz**. A picture is never torn; about six a second are not shown. *CRT Settings, Picture Rate* gives the board's own rate, for a monitor made for it.

## Controls
Each player has a steering wheel that turns without end, a gas pedal and a start button.

| | |
|---|---|
| Left, Right, or the analog stick | turn the wheel. *Pad Steering* sets how fast |
| Mouse (first player), spinner, paddle | the wheel itself. *Mouse and Spinner* sets how far |
| Gas, or the right analog stick pushed up | the pedal: the button is full gas, the stick has the eight steps of the board |
| Start | joins the race |
| Coin | slot 1 from the first player, slot 2 from the second |

In the menus of the game the wheel chooses and the gas pedal or Start enters.

## Settings
There are no DIP switches. The service menu keeps them; the MiSTer menu saves them when it is opened.

## Differences from MAME
- Three timers of the sound board call the processor to change the loudness of five converters. MAME does not have them.
- The timer chips of the sound board run at 4 MHz. MAME says 7 MHz, but the program sets the same delay once with them and once with the timer of the processor, which counts at 2 MHz, and the numbers fit 4 MHz only.
- The picture rate is 14.31818 MHz / 2 / (424 x 256) = 65.96 Hz.

## Parts by others
T80 processor (Daniel Wallner, MikeJ and others), jt49 sound chip (Jose Tejada), z8086 (nand2mario, Apache License 2.0), an 8086 run by its microcode, MiSTer framework (Sorgelig and others). GPL v3.
