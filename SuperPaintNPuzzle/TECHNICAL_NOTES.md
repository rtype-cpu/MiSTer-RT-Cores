# Super Paint 'N Puzzle: technical notes

Arcade game of 1994 by Century Vending and Green Concepts International, on their "Video Puzzle V1.0" board. A vertical
game for a touch screen with ten colour buttons beside it: colour a picture as it was before, or put a sliding puzzle in order.

**MAME (0.289) marks this set, `pntnpuzls`, as NOT WORKING.** This core does not copy MAME there: the wiring of the timers
was worked out from the program. See "What is guessed".

Core by rtype-cpu. The processor is SPK286 by Aitor Gómez García (MIT licence, `rtl/spk286/LICENSE`, changes in
`rtl/spk286/CHANGES.md`). `sys` is the MiSTer framework. The rest is written for this board, GPL 3 or later.

## What you need

- An SDRAM module, 32 MB is enough.
- `pntnpuzls.zip` from the MAME set in `games/mame`. No ROMs are included. `microtouch.zip` is not needed.
- A monitor turned clockwise (MAME ROT90). For the other way there is Flip Screen in the menu; the board has no such switch.

Output: 15.625 kHz, 60.10 Hz, 320 x 200 dots, always, also while the ROMs load.

## Controls

A pointer takes the place of the finger. Stick, pad, analog stick, mouse and trackball move it.

| Button | Does |
| --- | --- |
| Touch (left mouse button) | touches the screen where the pointer is |
| Previous Color, Next Color (middle, right mouse button) | works the colour button next to the last one, in the order below |
| White, Yellow, Green, Blue, Red, Pink, Light Blue, Light Green, Brown, Tan | the ten buttons of the cabinet, if you have that many |
| Coin 1, Coin 2 | one coin for each press, however long it is held |
| Service Switch | one press opens the service menu, the next one closes it and saves (also in the core's menu) |
| Pause | stops the game |

In the Paint game the pointer is filled with the colour in use. A picture begins with red, or with the
button pressed last before it.

The first time the game says "WARNING!!! DATA LOSE": its battery memory is empty. Press any colour button (Next Color will
do). After that the settings are kept: open the core's menu once, or use "Save settings". Leave the game's
service menu first: only then does the program close its settings with a check sum.

Free play, coins for each credit, sound of the demo, difficulty and time are in the game's own service menu: red and tan move,
blue changes, brown goes to the next page. The board has no DIP switches.

## Added, not on the board

Pointer and its three settings, Flip Screen, H and V Position, Pause, Loudspeaker Tones off.

## What is guessed

Nobody could check these against a real board.

- **Timers.** MAME feeds the 8254 with 27.5 MHz and takes the sample interrupt from counter 2. The program writes
  1,843,200 / rate to counter 1 for its samples and 1,193,181 / tone, the numbers of a PC, to counter 2. So here all counters run
  at 1.8432 MHz, the crystal of the serial chip, counter 1 makes the sample interrupt (NMI, switched by bit 0 of port 304) and
  counter 2 the tones of a loudspeaker (bit 1). The samples then play at their own speeds.
- **Clock interrupt.** MAME takes it from the vertical sync, and seconds last twice as long as the program thinks. The program
  sets counter 0 to 112.5 Hz, uses every fourth interrupt and counts 30 of them as a second; that counter is used here.
- **Processor clock.** 13.75 MHz, half the 27.5 MHz crystal, no wait states. The chip is rated for 12.5 MHz, MAME says 12. The speed
  of the game comes from the timer, so only the drawing would be a little slower.
- **Loudness** of the loudspeaker tones against the samples, and that they go to the same speaker.
- **Ticket and card dispenser.** The program can work both. The core reports "all well, nothing there"; with tickets switched on in the
  service menu the game still plays, but a red "CALL HELP" flashes at the bottom, as in MAME. Leave tickets and cards at 00.
- **Touch panel.** Only the few commands that the program uses are answered, in the form that MAME's MicroTouch gives. The place is
  exact to the dot.
- **Raster.** The program always sets the 6845 to the same values; the core has them built in. A second picture size that the
  program contains is never used and does not exist here.
- Bits 1 and 2 of ports 300 and 302 and all of 30C: MAME calls them unknown, the program shows no use for a player.

Where the core differs from MAME on purpose: the timers above; after STI and POPF one more instruction runs before an interrupt, as on
the real chip; TEST with a constant clears the flag AF, as captures of a real 80286 show;
a sample interrupt never interrupts the one before it, but waits for its IRET, as Intel says (MAME loses a count of the sample
length there); the undefined flags after MUL and IMUL are those of the captures, and DIV leaves the flags alone.

## Building

Quartus 17.0.2, `Arcade-SuperPaintNPuzzle.qpf`. `sim` has the test bench for Verilator 5: the board against a log of MAME, instruction by
instruction, and on its own timing.
