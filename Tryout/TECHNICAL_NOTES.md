# Pro Baseball Skill Tryout: technical notes

Core for the 1985 Data East arcade game (MAME set `tryout`). Vertical, 15.625 kHz, 57.44 Hz.

## Controls

| Button | Use |
|---|---|
| Stick, Button 1, Button 2 | play |
| Start 1P / Start 2P | one or two players, taking turns (two players need two credits) |
| Coin 1 / Coin 2 / Service | each has its own price; Service is always one credit |
| Pause | added |

With Cabinet set to Upright either pad plays, as the cabinet has one panel. With Cocktail
the second player uses pad 2 and the picture turns round for that player.

`Flip Screen (added)` turns the whole picture by 180 degrees. The board has no switch for it.

`CRT H Position` and `CRT V Position` move the picture on a CRT, along and across the scan lines.

## Hardware

* 6502 at 2 MHz, 6502 and YM2203 at 1.5 MHz for the sound
* text layer, background with tiles in RAM (3 bits), 32 sprites of 16 or 32 lines

No schematic of this board is known to be on line. What is not in the program is taken from
MAME and from Data East's other boards of the same years.

## Differences from MAME 0.276

| | MAME | here | why |
|---|---|---|---|
| Picture rate | 60 Hz, a round number | 57.44 Hz (6 MHz, 384 x 272) | raster of B-Wings (schematics) and other 12 MHz Data East boards |
| Sound interrupt, tempo of the music | 1000 Hz, set by ear | 976.6 Hz | bit 3 of the line counter, as on those boards |
| Service | does nothing | one credit | the program reads it only in the coin interrupt, so it has to raise one |
| Vertical blank bit | low in vblank | high in vblank | the program copies the sprites right after it goes high |
| Cocktail, second player, pitching | slices of wrong background | clean | the program sets the scroll 4 pixels apart for the two sides, to make up for the board's turned background |
| DIP 5 | Unknown | difficulty | the program throws faster and shortens the timing |
| DIP 6 | Unknown | second price list | coin 1: 1, 2, 3, 5 credits; coin 2: 1, 2, 3, 4 coins a credit |

Not known from the board: the speed of the main processor (2 MHz as in MAME) and the colour of the
switched-off picture.

## Simulation

`sim/build.sh`, `sim/build_snd.sh` and `sim/build_vid.sh` need Verilator 5 and GHDL 4.
ROMs are not included.

## Credits

T65 (Daniel Wallner, MikeJ, Wolfgang Scherr and others), jt12 and jt49 (Jose Tejada), MiSTer framework (Sorgelig),
MAME driver by Pierpaolo Prazzoli and Bryan McPhail as reference.
