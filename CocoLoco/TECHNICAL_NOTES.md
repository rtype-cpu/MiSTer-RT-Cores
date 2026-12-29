# Coco Loco: technical notes

One core for the three known programs:

| MRA | Program | Players |
|---|---|---|
| Coco Loco | set 1, Petaco, board 112-020 | 1 to 4 in turns |
| Coco Loco (Recel) | set 2, Recel | 1 to 4 in turns |
| Coco Doble (Coco Loco set 3) | set 3, Petaco, board 112-025 | 1 or 2 at the same time, two joysticks |

ROMs are not included. The MRA files take them from `cocoloco.zip` (MAME 0.276 set).

## Controls

Coco Loco: put in a coin, press **Players / Speed Up** to choose the number of players, then **Start**. The same
button makes the player faster during the game, at the cost of the energy bar.
In the Recel version hold both buttons for about half a second in this menu, the program checks them twice.
Coco Doble: the speed button of player 1 (or Start 1P) starts one player, that of player 2 (or Start 2P) starts two.

The cabinet has two coin slots, 50 and 25 pesetas; the coin of 50 counts as two. A press gives one coin, however long it is.

## Picture

15.625 kHz, 256 x 256 dots, turned clockwise. The board runs at 50.08 pictures a second. The core
starts at 55.8 Hz, for monitors that can't show 50: the game keeps its speed and the last finished picture is shown.
*Picture Rate* also offers the 50.08 Hz of the board, and 55.8 Hz with the game following it (11 % faster).

*Shorter Picture* (in *CRT Position*) is for tubes that hide the text at the top and bottom: each line of the picture takes
44.8 instead of 51.2 us, 12.5 % less, and the line rate stays 15.625 kHz.

Flip Screen, CRT Position, Shorter Picture, Picture Rate and Pause are additions; the board has none of them.
A pause lasts whole pictures, so the game goes on exactly as if there had been none. A new CRT position takes effect in the middle of a picture.

## Differences from MAME 0.276

* Picture timing: MAME uses 384 x 262 dots (13.02 kHz, 49.70 Hz) and marks it as not accurate. No drawing of the board
  is known. This core takes 320 x 312, the 50 Hz television standard at the 5 MHz dot clock of the 20 MHz crystal.
* The coin of 25 pesetas, which MAME lists as missing, is there. All three programs and Petaco's card with the switch
  settings know it: it closes the coin line and the start line together, that of 50 only the coin line.
* The switches for the coins of the Recel program (switch block 1: 5, 6, 7 and block 2: 1, 2) are named after what the program does with them.
  Switch 8 of block 1 turns on its background sound during the game. MAME has it always on, so it is on here at the start.
* Coco Doble has the second joystick: the program chooses one with bits 5 and 4 of 8005. In MAME both players share one.
* The board keeps 3 bits of colour for a byte (11 RAM chips), so bit 0 of the colour register has no effect.
* The picture shows line 0 of the memory at the left edge; MAME leaves it out and starts one line later.
  With line 0 the maze and its text stand exactly in the middle, 15 dark lines on each side; in MAME there are 14 and 16.

## Simulation

`sim/build.sh` (Verilator 5) builds the test benches, `sim/run_mame.sh` records MAME, `sim/tb.cpp` compares every
write to the chips with its cycle, the whole RAM and the picture; `sim/tb_game.cpp` tests coins, joysticks and picture rates;
`sim/tb_robust.cpp` tests pauses and every CRT position.

GPL-3.0-or-later. The framework in `sys` is that of MiSTer-devel.
