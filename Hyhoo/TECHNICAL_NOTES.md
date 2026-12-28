# Hayaoshi Taisen Quiz Hyhoo 1 and 2: technical notes

FPGA core for the arcade quiz games Hayaoshi Taisen Quiz Hyhoo and Hyhoo 2 (Nichibutsu, 1987), MAME sets `hyhoo` and
`hyhoo2`. It is a new implementation, built from the description of the hardware in MAME's `hyhoo.cpp` and `nb1413m3.cpp`
and from the programs of the two games. ROMs are not included.

The monitor is vertical, turned clockwise. One to four players answer questions at the same time, each with three
buttons (A, B, C) and a start button. There is no stick. The text is Japanese.

## Hardware

* Z80 at 5 MHz, AY-3-8910 at 1.25 MHz, 8 bit DAC for speech
* a blitter that copies rectangles from up to 2.75 MB of picture ROM to a frame buffer of 512 x 256 dots, either with a
  table of 16 colours or with 65536 colours in two passes (high bits, then low bits)
* gate array NB1413M3: inputs, NMI of 7812.5 Hz for the speech, access to the speech ROM
* 4 KB of battery RAM. The core saves it when the MiSTer menu opens.
* 15.625 kHz and 59.19 Hz, 224 lines visible

The core needs an SDRAM module.

## Controls

* A, B, C: the answers. Start: the start button of that controller's player, 1 to 4. Start 2P on any controller is the
  start button of player 2.
* Coin 1, Coin 2, Service, Test, Memory Reset. The Test switch is also in the menu, because the test screens need it to stay on.
* The board has no tilt input and no coin lockout.

## Added, not on the original board

* **Flip Screen** in the menu. The boards have no switch for it.
* **Blitter Speed**: Fast draws 0.4 us for each byte in place of MAME's 2.5 us. The speed of the board is not known.
* **Shorter Picture** (menu page CRT Position), for a monitor that hides the ends of a line: 6% (15/16) or 12% (7/8). The
  dots are sent in less time in a line of the same length, 3 or 4 clocks each. Off with a scan doubler.
* Pause, picture position
* A coin or service press lasts at least 0.08 seconds for the game. Hyhoo itself can miss a press of less than 34 ms.

## Where the core differs from MAME, and why

* **Interrupt.** Both programs read port D0 at the end of the interrupt routine and before they wait for the next
  interrupt; MAME calls it an unknown read. In the core this read clears the interrupt request, in MAME the request is
  cleared when the processor takes it.
* **The blitter takes time.** MAME draws at once and only reports "busy" for the time. The core draws during that time.
* **Picture rate.** MAME uses 60 Hz as a placeholder. The core has 640 x 264 dots of 10 MHz (half of the 20 MHz oscillator).
  The NMI rate is exactly half of the 15.625 kHz line rate that this gives.
* **Hyhoo has one coin slot.** Its own test screen calls MAME's Coin 2 "NOT USED", and the game ignores it. Hyhoo 2 has two.
* **Switches MAME does not know.** They are in the .mra files, with names given by me after what they do:
  * Hyhoo, A-8: when it is on, the game no longer shows the right answer in red after everybody has answered.
  * Hyhoo 2, all of bank B, which MAME lists as unused: B-1 shows the questions one after the other in place of the
    game, B-2 takes the first questions from another set, B-5 adds a test of the character ROM at the start, B-6 pays
    out a medal, B-7 and B-8 set the points needed for it (75, 80, 85 or 99). B-4 makes the program read another kind
    of control panel, so it is not offered. B-3 is not read.

## Not known

* No schematic or manual was found. The number of lines and the speed of the blitter are not measured.
* Hyhoo 2 writes a scroll position to port F0, but it is always 0, so the core has no scroll.

## Tests

`sim/build.sh` builds the simulation (Verilator 5 and GHDL 4). `cap.lua` records a run of MAME, `tb` a run of the core,
`compare_run.py` compares the two. `mame=1` gives the core MAME's picture rate and interrupt and a blitter that draws at once.

Results against MAME 0.276:

* Demo, games with 1, 2, 3 and 4 players (6000 pictures each), coins and test screens, both games: every write to the
  blitter, colour table, AY-3-8910, sound DAC and control port has the same value in the same order. Every finished
  picture is the same as MAME's of the same frame or the one beside it, apart from the very last one of a run, which has
  nothing after it to compare with.
* Each DIP switch by itself, and both or all positions of the switches with more than two, 2400 pictures each: the
  same. The exception is B-4 of Hyhoo 2: MAME does not know the way the program then reads the buttons.
* All controls through the MiSTer inputs, ROMs loaded through SDRAM: the same.
* 300 coin presses of 0.02 to 2 seconds, 34 of them in a pause: each counted once.
* Loudness against MAME: 1.02 to 1.05 in soft, middle and loud parts.
* With the core's own picture rate, interrupt and blitter time: 100 seconds of a game with 4 players and 300 seconds of
  games one after the other for each game, pictures looked at. No blit was started while another one was running. Flip Screen turns every
  finished picture by 180 degrees, and credits stay in the battery RAM.
* Six runs of 30 seconds of a game with random pauses (236 in all, two of them of 12 seconds): every write at the same time of the
  game and every picture the same as without pauses. A pause starts and ends at the start of the vertical blanking.
* A coin button pressed in a pause, or let go in one, gives exactly one credit.
* All picture positions with every Shorter Picture setting keep a steady sync, and 3000 changes at random moments left every
  sync pulse whole.
* 60 resets for each game at random moments with late SDRAM answers: the title came up each time, every byte read was right.

## Sources and licences

The core is GPL-3.0-or-later. T80 (Daniel Wallner, Sorgelig and others) and jt49 (Jose Tejada, GPL-3.0, with levels and envelope steps of the AY-3-8910 added) are not mine. `sys` is the MiSTer framework.
