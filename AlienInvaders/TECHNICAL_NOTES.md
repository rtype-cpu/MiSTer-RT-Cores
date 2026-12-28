# Alien Invaders: technical notes

**This game is marked "not working in MAME".** MAME plays it, but flags unemulated protection and imperfect sound,
because one small PROM was never read out and nobody has described the sound. This core plays the game too, and the
mark stays: what is guessed is listed below.

A small bar-top machine in the style of Space Invaders: 6502, 6 KB of program, 128 x 128 black and white dots behind
coloured foil. ROMs are not included; the MRA takes them from `alinvade.zip` (MAME 0.276 set).

## Controls

Joystick left and right, **Fire** (A), **Start 1P** (Start), **Start 2P** (X), **Coin** (Select), **Pause** (L).
Two players take turns with the same controls. The board has one coin slot, no coin lockout and no flipped picture.

Switches: Lives 3 to 6 and Bonus Life at 10000 or 13200 points. MAME calls the same settings 2 to 5, which is the number of spare
ships shown at the start, and 13k.

## The PROM that was never read out

It sits at C000-CFFF and MAME takes it for a protection. The program shows what it most likely was: **a part of the
picture circuit.** The board has no address counter for the picture. The processor does that job:

* The interrupt program calls C400, C410, C420 ... CBF0, one after another, 128 calls for 128 lines.
* If the PROM holds instructions that do nothing and a return at the end, each call makes the processor step through
  16 addresses. Their lower 12 bits are 0400-0BFF, the picture memory. The PROM feeds the processor while the picture
  memory feeds the monitor.
* With 15 NOPs and an RTS one line takes exactly 64 processor cycles. At 1 MHz that is 64 us, 15.625 kHz, the line of a
  television. The ROM has the same 15 NOPs and RTS at E000, used as a delay.
* Before the first line the program reads bits 4-0 of 8000, subtracts 3 and enters the row of NOPs at E000 at that
  place. That cancels the 0 to 6 cycles an interrupt can be late, if these bits count processor cycles. In this core
  every picture then starts on the same cycle, and so it does in MAME when the counter is added there. MAME itself gives 0, and
  the start wanders.

So the core answers with 15 x EA (NOP) and 60 (RTS), over and over, the same bytes as MAME uses. **They are not a dump.** Other bytes that
do nothing in the same time would look the same.

## What is guessed

| What | This core | Based on |
|---|---|---|
| contents of the PROM | NOP x 15, RTS | the program, see above |
| processor clock | 1 MHz (MAME: 2 MHz) | 64 cycles for a line of 15.6 kHz |
| cycle counter in bits 4-0 of 8000-8004 | there (MAME: 0) | the use the program makes of it |
| picture rate | 262 lines, 59.64 Hz (MAME: 60) | see below |
| E800 | a write takes back the interrupt | written once in each interrupt |
| A000 | start of the vertical retrace | written 4.5 lines after the last line of the picture |
| colours and borders of the foil | those of MAME's layout | no photo found |
| sound | silent | see below |
| maker and year | Forbes?, about 1980 | MAME, arcade-museum.com |

Picture rate: the write to A000 always comes 134 lines after the interrupt. If it restarts a counter that asks for the next
interrupt 128 lines later, a picture has 262 lines, the American television standard. This is an explanation that
fits, not a measurement.

**Sound:** silent by default. The program writes a number for a tone to 2000 and switches it on and off with E400, but how
the board turned the number into a pitch is unknown. *Sound (guess by MAME)* in the menu gives the tone MAME invented.
It is off unless you switch it on.

## A fault in MAME that the core doesn't have

With two players the program puts the shields of the player who waits into 0D99-0DF0 and 0DF1-0E48. MAME has no memory
from 0E00 on, so the second player's shields come back damaged. The core has memory up to 0FFF.

## Picture

15.625 kHz, 59.64 Hz. The board draws 128 lines, half of a normal screen. The core spreads them over 240 lines and mixes
two neighbours where a line falls between them. *Picture Size: Board* shows the 128 lines unchanged and
small, each line 32 us long as on the board.

Additions that the board doesn't have: Flip Screen, CRT Position, Picture Size, Colours (white without the foil), Pause.
Position and size are taken over between two pictures, so changing them never cuts a sync pulse. Coins that come during a pause
or within 0.4 s of the last one wait and are counted one after the other; the board would lose them.

## Simulation

`sim/build.sh` (Verilator 5) builds the test benches, `sim/run_mame.sh` records MAME 0.276 (and can play by itself),
`sim/tb.cpp` compares every write of the processor with its cycle, the memory and the picture. For this the board runs with MAME's
2 MHz and 60 Hz; the test bench `real` runs it with the timing of the core.

GPL-3.0-or-later. The framework in `sys` is that of MiSTer-devel.
