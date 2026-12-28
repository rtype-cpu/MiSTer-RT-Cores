# The picture of Taxi Driver, and where it differs from MAME 0.276

Everything here is read from the game's own program and from the way its ROMs are
filled. **None of it has been seen on a real board.** Addresses are those of the
main processor's program unless something else is said. "Tile" is a small picture
from a ROM, "pen" is one of the 16 colours.

## Layers, back to front

| Place | What | Tiles | Scroll |
| --- | --- | --- | --- |
| F000-F3FF | ground of the town | 8 x 8, ROM 40 | F786 / F787 |
| E400-E7FF, attributes E800-EBFF | town | 8 x 8, ROMs 30, 31, 32 | F784 / F785 |
| 8000-BFFF | traffic: police car, motorcycles | 4 x 4, ROMs IC88 and IC89 | F782 / F783 |
| C800, D000, D800 | three objects, 64 x 64 dots each | none, drawn by the program | own registers |
| E000-E3FF | the taxi | 8 x 8, ROM 1 | F780 / F781 |
| C000-C7FF | radar, 64 x 64 dots, top left | none, drawn by the program | none |
| EC00-EFFF | text | 8 x 8, ROM 50 | none |

The ROM names are those of MAME's set, which follow the labels on the chips: the
first digit is the layer. Everything has 4 bits per dot; the low half of a byte is
the left dot, and 0 is transparent.

The place of the traffic layer under the three objects is a choice, not a finding.

## 1. The traffic layer (missing in MAME)

MAME treats 8000-BFFF as work memory and lists IC88 and IC89 as not used.

* The program keeps two maps there, 8000 with 9000 and A000 with B000. Each is 64
  tiles wide and 64 high: 4096 codes and, 1000h higher, 4096 attributes.
* It clears them to code FF with attribute 0. That tile is empty in the ROM.
* The routine at 5A20-5A82 chooses pictures by vehicle and direction. It uses the
  attributes 0 to 7 with the codes 00 to 23h, which is a block of 6 x 6 tiles.
* Taking a tile number as code + 256 x attribute, 8 bytes per tile, those blocks
  of IC88 (first 2000h bytes) and IC89 (next 2000h) are whole vehicles, seen from
  above in four directions: attributes 0-3 a motorcycle, 4-7 a car.
* The vehicle's place is worked out from its place on the town map (FD00, FD01) and
  the corner of the visible part of the town (FC28, FC2A), just as for object 3.

## 2. Which of the two traffic maps is shown

Bit 2 of port C of the first 8255 (F402). MAME's comment says that it toggles
during the game and that its meaning is not known.

* The routine at 57F0-5814 turns the bit over in the copy of the port (F9A2) and in
  a flag (FBE0). The drawing routine then adds 2000h to its addresses depending on
  the flag (5A86-5A97).
* The copy is written to F402 at the start of the next picture (125E).
* So the program draws into the map that isn't shown and then shows it. Reading
  that code gives: 1 shows the map at A000.
* In 74 pictures in a row with a police motorcycle, the map chosen this way held the
  whole vehicle every time (24 tiles). The other map was empty or half drawn in 47 of
  them, so the other choice would flicker.

## 3. Objects of 4 bits

MAME draws the three objects with 2 bits per dot and 32 lines.

* The program mirrors an object with the routine at 4399-43A4. It reads backwards
  and swaps the two halves of every byte. That only mirrors a picture when each half
  is one dot.
* It copies 40 lines of 32 bytes for one vehicle (43CE), more than MAME shows.
* Read with 4 bits, the pictures in the program ROM from 7560 on are a fire engine, an
  ambulance with a red cross, a green truck (7920), the cab and the trailer of a tanker
  with FUEL on it (7B00, 7BC0) and a dragster (7C00). With 2 bits they are stripes.
* The radar at C000 has the same format. The program writes the pens 3, 7, 8 and 15.

## 4. Scroll registers in pairs

There are eight registers, F780-F787, and four layers that can scroll.

* F784/F785 move the town, as in MAME.
* When a game starts or a life is lost, the program clears F786/F787 (0B2E) and
  F784/F785 (0E2F) with the maps.
* MAME moves the ground (F000) with F782/F783, the pair next to it. It then has to
  clear the scroll by itself while the picture is hidden, because the ground would
  stand in the wrong place otherwise. With F786/F787 that isn't needed.
* F780/F781 are always written as 0, so the taxi's layer never moves.

## 5. Smaller things

* The program uses the attributes 0 to 2 for the town, one for each ROM. With the switch
  for 255 taxis its row of spare taxis is so long that it runs over into the layers
  behind the text and leaves tile numbers there that don't exist (BDBD, BCBC). The core
  uses two attribute bits as address lines, MAME takes the remainder. The two differ in
  one column, 265 dots at most. Which one the board does isn't known.
* At 0F95 the program writes F584 where it means F582, the switch of object 3. The
  core has the 8255s every 80h without looking at A2-A6, so the write ends in F580.
  That is a guess and has no effect that can be seen.
* The second processor's program only writes bits 0 and 1 of its port C. No line
  that could lock out coins is ever driven, and none is connected here.
* MAME leaves out the first column of the objects. No reason is known, so the core
  shows it.

## The freeze in the program

How the second processor gives the sound processor a command (04C3-04EE in its
program), and where that can go wrong:

1. It writes the command, sets bit 1 of its port C and waits at 04D6-04D8 until the
   sound program takes it. Then it clears bit 1.
2. The sound program answers twice through register 15 of the first AY-3-8910, first
   0F, then 0E about 22 microseconds later. Each time it selects the register and then
   writes the value.
3. The second processor waits at 04DD-04DF until it has seen the 0E.

The interrupt of the sound program (0038) selects register 7 and doesn't put the old
choice back. When it comes between "select" and "write", about 19 clocks or 5
microseconds, the answer goes to register 7. A lost 0F does no harm. **A lost 0E
does: the second processor stays at 04DD for good, and the main processor waits for it
at 0221-0224.** The interrupts still run, so the picture stays and the last sound goes on.

There is a command about every 3 seconds in play (58 in 172 seconds of three runs),
at very different moments after the interrupt, and the gap is 5 microseconds of 16667.
So it is rare. The README has the counts.

**Freeze Protection (added)** lets that one interrupt wait until the answer is written.
## Checking it

`mame_look` is an input of `rtl/board.sv` that is always 0 in the real core. With 1
the picture circuit makes MAME's choices, so that it can be compared with an
unchanged MAME. With 0 it is compared with a MAME that has the changes above.
