# Galaxy Gunners: technical notes

A vertical shooter from Italy for one or two players at the same time. MRA files: `Galaxy Gunners` and
`Galaxy Gunners (1990 year hack)`. ROMs are not included; the MRA files take them from `galaxygn.zip` (MAME 0.276 set).

## Controls

Eight-way stick, **Shot** and **Bomb**. Both coin slots and both start buttons can be reached from the first pad; the
start and coin buttons of the second pad are those of player 2. Pause stops the game (added).
The board has no service or tilt switch; the test menu is a DIP switch (*Service Mode*).

In *Free Play* a start uses up no credit, but the program still wants a first coin, in MAME too.

## The board

| Part | |
|---|---|
| Main processor | 8088 at 8 MHz, run here from its original microcode with the bus timing of the 8088 |
| Picture | 1024 sprites of 16 x 16 with 64 colours, nothing else; 352 x 256, turned clockwise |
| Sound processor | NEC V20 at 7.9955 MHz |
| Sound | YM2151 at 3 MHz |

15.625 kHz, 512 x 262 dots at 8 MHz, 59.64 pictures a second. No schematic or measurement of the board is known: MAME
uses 60 Hz, and the program counts 60 pictures for a second, so the picture rate is an assumption. The picture has 256
lines, so only 6 are left for the border; if a monitor cuts the picture, *Picture Rate: 57.4 Hz* adds 10 lines (the game
runs 4 % slower).

The picture is drawn into a frame buffer and shown one picture later than MAME shows it.
Flip Screen, CRT Position, Picture Rate and Pause are additions; the board has none of them. V Position moves the picture
by 1 line at most, by 6 at 57.4 Hz; there are no more free lines. A pause begins and ends with a picture, so the game goes
on exactly as without it.

## Differences from MAME 0.276

* The main processor has the speed of a real 8088, with its prefetch queue and 4 clocks for every byte. MAME's 8088 does
  the same work in about two thirds of the time. In the busiest scenes the program here misses a picture interrupt now
  and then (47 of 17,900 in a 5 minute game of two players, nearly all with the first big enemy on screen), a short
  slowdown that MAME does not show.
* The sound processor is an 8088 at 10 MHz in place of the V20 at 7.9955 MHz, which needs fewer clocks for the same
  work. The program uses no instruction that only the V20 has. At this speed the music has the tempo of MAME within
  0.1 %; at 8 MHz it would be about 1 % slower.
* The switches "Demo Sounds" and "Allow Continue" of the test menu do nothing in the program.

## Simulation

`sim/` has the test benches (Verilator 5, MAME 0.276 with `sim/mame.lua`). Results:

* `sim/cpu`: 204,000 recorded instructions of a real 8088 (SingleStepTests 8088 v2). The results of all but 4 are right, and those
  4 are jumps to themselves that the bench can't stop. 198,967 have the right level of every bus clock; the others are
  interrupts and division errors, one or two clocks longer.
* `sim/lock`: the main program in step with MAME. The whole memory is equal at every picture: demo (3,993 pictures), one and two players (8,993
  pictures each), every value of every switch (1,093 each), coins of 0.1, 0.5 and 2 s in both slots (one credit each).
* `sim/video`: pictures drawn from MAME's memory, 250 of the demo and 1,198 of two games of 150 s, all equal.
* `sim/snd`: writes to the YM2151 against MAME, one player, 2,600 pictures: 235 of 238 registers get the same values in the same
  order; in the other three a shot and a note of the same moment swap places twice. Tempo within 0.1 %. Two players: 230 of 238. In 0F, 18, 19 and 1B a shot and a note swap
  places; in 69, 71, 79 and 7A one note each of a fade-out is one volume step (0.75 dB) quieter, because the note was prepared just after
  a fade step and not just before it.
* 1990 year hack: 67 s of two players, memory equal at all 3,993 pictures, 265 of 265 sampled pictures equal.
* `sim/sync`: whole sync, clear of the picture, at all 512 settings of H and V Position and Picture Rate. A new setting is taken over in the middle of the
  picture: 2,000 changes at random moments, no pulse cut, doubled or missing.
* `sim/game/pause.sh`: 30 s of two players with 154 random pauses: memory at all 1,790 frame interrupts and all 23,246 writes to
  the YM2151 are the same as without pauses.
* `sim/game` with `MAME=`: every picture of the whole core, running freely, against MAME, 61 s from the first stage on. The loading
  before has delay loops, so the core is 5 to 8 pictures behind; the counters that differ by then (31 bytes) are set once or twice from MAME.
  Two players 3,614 of 3,654 pictures equal, the same with Flip Screen (half turns); one player 3,396 of 3,655, where the last
  245 differ because one step of the game came later in a busy moment and the game went another way. With the main processor
  at 16 MHz (`sim/fastrtl`, only for this test) 3,658 of 3,658 and 3,650 of 3,656.
* `sim/game`: the whole core with a model of the SDRAM; no late read. 17,900 pictures (5 minutes) of a two player
  game with its own timing, no hang; 6,900 pictures (2 minutes) of it at 57.4 Hz, no missed
  frame interrupt after the start; Flip Screen is an exact half turn (49 pictures); coins of 0.02 to 2 s in both slots
  give one credit each, in both sets. The picture read just before the pixel clock is the same as after it, 352 dots in every line.

Later tests (MAME 0.276, 2026-12-27):

* Resets (`RESETS=`, `sim/game`): 60 at random moments, 28 of them while the game starts, of 1 to 3000 clocks, with random extra SDRAM delays:
  60 came up with the memory of the first start, no wrong program word in 136 million. In the build that ran on the cabinet, resets
  of 1 and 2 clocks did not reach the processors; they now last at least 64 clocks. The SDRAM start-up waits for the PLL.
* YM2151 busy flag: a write is now held until the chip looks (`cen_p1`). Before, 13,290 of 23,903 data writes (one player, 67 s) and 16,567 of
  31,029 (two players) did not set busy; none was lost in either version (at least 78 us between data writes, 21 us needed).
  Now all set it; tempo 1.001 of MAME, 233 of 238 registers equal with one player, 229 with two.
* 1990 year hack in step with MAME: one and two players, 80 s each (4,793 pictures, memory equal at all, 10,081 and 10,127 register writes
  equal, 318 of 318 sampled pictures each), coins in both slots (793), 27 switch values (1,093 each; one sprite byte in one picture
  at Free Play). Running freely, two players, Hard, 1 coin 2 credits, 6 lives, bonus at 20000: 3,554 of 3,654 pictures equal in 61 s.
* Start of the SDRAM (`sim/start`, chip model `sim/sdram_strict.sv` written from a data sheet): the PLL locks 400 us late and the chip still has the mode of
  the core that ran before. The whole ROM goes through the loader, every byte is compared, then 120 pictures run. The build that ran on the cabinet
  started the chip before the lock: right after old bursts of 1 and 2, wrong after 4 and 8 (163,312 and 164,023 bytes, 3 % of the picture words) and after full page
  (184,014 bytes, the game does not start), and with an old latency of 3 (does not start). Now the start waits for the lock, has 8 refreshes, and is done once more when
  the ROMs begin to load: 0 wrong, no broken rule, and the same pictures and memory after every old mode. If the chip loses its mode while a game
  runs, loading the game again puts it right; before, it did not after a full page mode.
* Two players on the last source, running freely: 1,714 of 1,754 pictures equal in 29 s, the 40 others are those of the run before.

## On a cabinet

2026-12-27, build GalaxyGunners_20261227.rbf (md5 21cb6428224d6e22d88575b0abd2883d), vertical 15 kHz monitor turned clockwise, all settings at default:
15.63 kHz / 59.64 Hz, steady and upright, title and colours as in MAME; coin, start, shot, bomb, extra lives, continue and a pause of
94 s work. About one letter is cut at the right edge on this tube (256 lines). The sound was not reported.
Not tried there: Picture Rate 57.4 Hz, Flip Screen, the 1990 year hack.

2026-12-28, second run, build of the same name (sha256 c1de0022...): passed. 15.63 kHz / 59.64 Hz, 352 x 256, steady in four loads, upright with CFG all 00 and no DIP
file. Loaded right after the memory test core (full page): clean, first screenshot equal to MAME dot for dot; five screenshots 0.0 to 0.4 % different.
Two games on two stages, CONTINUE, GAME OVER, pauses of 2.5 s in play and 107 s on the CONTINUE page fine. Two players only started briefly.
Top, bottom and left whole, about one letter lost at the player's right (V Position 0). Not tried: sound.

## Credits

Processor from z8086 by nand2mario (Apache License 2.0), with the bus unit of the 8088 added. YM2151: JT51 by Jose Tejada (GPL-3.0).
Framework in `sys`: MiSTer-devel. The rest: GPL-3.0-or-later.
