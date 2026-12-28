# Super Tank: technical notes

TMS9980A, AY-3-8910, 256x256 bitmap with 8 colours, vertical monitor.

## Controls
4-way joystick, Fire, Start 1P, Start 2P, Coin, Coin 2, Pause, Tilt. Both players play at the same time.

- Each coin press sends one short pulse. The game itself ignores coins held for 0.2 s or more (the service manual describes this for slow coin mechanisms).
- Tilt resets the board. The connector has a tilt pin, but the manual does not say what it does.
- The board has no service or test switch.

Default buttons from the .mra: A Fire, Start = Start 1P, X = Start 2P, Select = Coin, R = Coin 2, L = Pause. Tilt has none.

## Menu
- **Picture rate**: the board runs at about 50 Hz. 55 Hz is the default, so that monitors that need a faster picture work. 50 Hz (original) and 60 Hz can be chosen. The line rate is always 15.75 kHz.
- **Game speed**: Original keeps 50 game ticks a second at every picture rate. Follows picture gives one tick for each picture, so the game runs faster at 55 and 60 Hz.
- **V Position** has no effect at 60 Hz: with 262 lines there is no room to move the picture.
- **Flip Screen**: added, the board has no such switch.

## Differences from MAME 0.276
- Second coin slot (bit 0 of the input port) and DIP switch 8, which sets its price, work. MAME lists both as unknown or unused. Source: service manual and the game program.
- Taking an interrupt costs 32 CPU clocks, as the TI data book has it (9900 Family Systems Design, 1978, pages 4-105 and 8-81). MAME takes 36, and an interrupt that arrives while an instruction is being fetched also makes MAME start over, which the TI flow chart (page 8-68) does not show. This moves the drawing of the title by a few pixels in some pictures. With MAME's behaviour copied (parameter MAME_INT, for tests only) every picture of the title and demo is the same as in MAME.
- JH and JLE follow the TI data manual when the equal flag was set by COC, CZC or TB.

## Not known for certain
No schematics of the board are known. These follow MAME: CPU clock (20.79 MHz / 8), picture timing (330 x 315), and 2 MHz for the sound chip.

ROMs are not included.
