# Super Rider: technical notes

FPGA core for the arcade board of Super Rider (Taito / Venture Line, 1983), boards
SR-8327A-B and SR-8327B-B, MAME set `suprridr`. The monitor stands on its side
(turned clockwise), 15 kHz.

ROMs are not included. Copy `releases/Super Rider.mra` to `_Arcade`, the .rbf to
`_Arcade/cores` and `suprridr.zip` to `games/mame`.

## The board

- Z80 at 3.072 MHz for the game, Z80 at 2.5 MHz for the sound, two AY-3-8910 at 1.536 MHz
- a background and a foreground of 32 x 32 characters with 16 colours, each with its own
  scroll; the score lines (columns 0-3 and 31 of the background) stand still
- 48 sprites of 16 x 16 dots with 7 colours, in front of both
- 256 x 224 dots

## Controls

| | |
|---|---|
| Stick | 4 directions: along the road, and up or down where it splits. Against the riding direction is the brake |
| Accelerate | first button, together with the stick |
| Jump | second button, works only from half speed on |
| Start 1P, Start 2P, Coin, Service | Service gives a credit |
| Pause | added |

The players take turns, and both controllers work for both players. The program reads up
and down in many places, and the connector of the board has them, but MAME (0.276) does
not offer them. MAME has one coin slot, one service button and no tilt, and so has the core.
Without Accelerate the rider stays at the lowest of 6 speeds, and Jump does nothing below 3:
both buttons are needed.

## Switches

Names as on the manual sheet G2500236A.

| Switch | Values |
|---|---|
| Coinage | 2 coins 1 credit, 1 coin 1 to 7 credits |
| Timer Speed | 70% (fast), 80%, 90%, 100% (slow) |
| Bonus Points | 200000, 400000 |
| Cabinet | Upright, Table (the board turns the picture for player 2) |
| Test Mode | Hit, No Hit (the rider survives most hits) |

At 9 credits the program ignores further coins. It then also clears bit 2 of its output
latch and never sets it again. The connector has no coin lockout, so the core does nothing with it.

## Added, not on the board

- **Flip Screen** in the OSD turns the picture by 180 degrees with the flip lines the board
  itself uses for player 2, no frame buffer. There is no switch for it on the board.
- **Pause**, and pause while the OSD is open
- **CRT Position** moves the picture on a CRT

## Not known

- The pinout in the manual names one button per player, SHOOT (pins 21 and Y). The program
  reads two, bit 4 of A000 to accelerate and bit 5 to jump, and needs both. Where the second
  one is connected, and which of them SHOOT is, is not known.
- No measurements of a real board. The line and picture counts (384 dots, 264 lines:
  16.0 kHz and 60.6 Hz) come from The Pit and Round-Up, boards of the same family, and so
  does the vertical sync: The Pit's schematic starts it 16 lines after the picture and keeps it for 8 lines. The Pit has
  the same crystal, memory map and output latch, but another connector, so this is likely and not proven. The place
  of the horizontal sync was chosen to centre the picture. MAME uses 60 Hz and has no sync pulses.
- The loudness steps of the sound chips follow a measured curve that is up to 3 dB
  softer in the middle than the one in MAME; the loudest step is the same.
- Bit 3 of the output latch is set once at the start. In The Pit it switches the sound on.
- The program stores to 08DB, 08E8 and 08EF, which is ROM: almost certainly slips for
  80DB, 80E8 and 80EF, its list of sounds to play. Those sounds are missing on the board too.
- Input A800 bit 6 stops the game with the text "(C) DAIEI CO. LTD". Nothing is known to be
  connected there.

## Tests

`sim/` runs the whole board in Verilator from power-on and compares it with MAME 0.276:
pictures, memory, and every write to the sound chips, the sound code and the latch.
See `sim/run_all.sh`. Pictures and memory are compared every 10th frame.

| Run | Pictures equal | Sound chip, sound code and latch writes |
|---|---|---|
| Demo, 4000 frames | 392 of 400 | all 150 equal |
| One player, 5400 frames | 531 of 540 | all 13875 equal |
| Two players at a table, 5400 frames, 218 pictures turned for player 2 | 529 of 540 | all 10815 equal |
| Whole course and the start of the way back (No Hit), 5400 frames | 531 of 540 | all 14764 equal |
| 8 short runs with every value of every switch | 1144 of 1200 | all equal |
| Two players, upright cabinet; bonus at 200000 and at 400000 (3 short runs) | 389 of 410 | all equal |
| Coins and service at 9 credits | 103 of 110 | all equal |
| Coin held for 0.1, 0.5 and 2 s in the demo, the same with Service, and coins in a game, every frame | 1654 of 1880 | all equal |
| 100 frames of pause in a game, against a game without | 123 of 130 | all equal |

MAME draws a picture at one moment, the board line by line. All pictures that differ are
from moments when the program was changing the screen, 7 of them in every run from the memory
test at the start (every 10th frame compared), and are equal when the core draws them from the memory of MAME
(`sim/redraw.py`). A press gives one credit, however long it is, in the same frame as in MAME.
`sim/controls_tb.sv` checks that every button reaches its input bit. `sim/switches.py` reads from the memory of both that the game took every value of every switch. For the bonus
the score was set in memory (250000, then 450000), in MAME and the core alike; no played game reached 200000. Flip Screen is an exact half turn in 12 of 12 screens and in 139 of 150 pictures
of a game; the other 11 are from the memory test at the start. Not tested on a real board; the sound was compared by pitch and loudness, not by
ear.

### Ten minutes in one go

`sim/long.sh` runs 36,400 pictures from power-on while the bench plays by itself (`auto=1`: coins, one and two
player games, all directions, Accelerate, Jump) and counts restarts, interrupts and sound codes. `sim/trial.sh`
proves the counters with forced faults. `sim/long_report.py` and `sim/wav_pauses.py` list the pauses in the sound.
The core at its own 60.606 Hz equals MAME 0.276 set to the same rate (`PERIOD=16500000000000000`), and the core
with `rate=1` equals MAME at 60 Hz: all writes to the sound chips, sound codes and latch, and 121 of 121 pictures
in each. No restart, no lost interrupt. The game itself overwrites one stop code at the end of every game or turn,
in MAME too.

jt49 is built with `MUTE_NULL_PERIOD=0`. With 1 the noise generator stops at noise period 0: sound code
83, ten short bursts of noise at the start of every game or turn, uses that period and was silent or a soft click.
In MAME period 0 is the fastest noise. `sim/ay_replay.sh` and `sim/ay_compare.py` show it: with 0 all bursts are there.

## Build

Quartus 17.0.2, `quartus_sh --flow compile Arcade-SuperRider`. 11004 ALMs (26 %), 169 RAM
blocks (31 %), framework included. Timing is met in all four corners.

## Licences

The core is GPL-3.0-or-later, see `LICENSE`. Parts by others:

- T80 by Daniel Wallner, with changes by MikeJ, Sorgelig and others: licence in the files
- jt49 by Jose Tejada: GPL-3.0-or-later
- `sys/`, the MiSTer framework by Alexey Melnikov and others: GPL-2.0-or-later, see the files

The picture hardware was worked out from the behaviour described in MAME (`suprridr.cpp`).
