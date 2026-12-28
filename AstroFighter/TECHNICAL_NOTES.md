# Astro Fighter: technical notes

FPGA core for Data East's first arcade board (1979 to 1980). 6502 CPU at 662 kHz, a
256 x 256 one bit picture with one colour for every 8 x 2 pixels, and discrete sound,
on a monitor turned on its side.

| Game | Sets | Control |
|---|---|---|
| Astro Fighter | astrof, astrof2, astrof3, astroft, astroff, astroff2 | 2-way stick |
| its copies: Astro Battle, Astro Fire, Asterion, Astro Combat, Star Fighter, Super Star Battle | abattle, abattle2, afire, asterion, acombat, acombato, acombat3, acombat4, strfight, sstarbtl | 2-way stick |
| Space Fighter Mark II | spfghmk2, spfghmk22 | 2-way stick |
| Saturn: Space Fighter 3D | satsf3d | 2-way stick |
| Tomahawk 777 | tomahawk, tomahawk1 | 4-way stick |

ROMs are not included. The `.mra` files name the zips they need.

## Video

5.2975 MHz pixels, 336 x 263 total, 256 x 248 visible: 15.77 kHz, 59.95 Hz. These numbers
come from the counters in the Gremlin drawing 800-3014.

The board has a latch that runs both picture counters backwards. Only the program can set it,
for player 2 of a cocktail table (*Cabinet* switch). **Flip Screen** works on the same counters, so
it needs no frame buffer. It turns the picture by exactly 180 degrees; the board's own flip also
moves it by 8 lines.

## Sound

* **Astro Fighter and its copies**: the circuit of the Gremlin sound board 800-3017 is worked out
  part by part: timers, oscillators, noise, envelopes, filters, and the delay line with echo.
  No recordings are used.
* **Tomahawk 777**: only the UFO under water, the one effect whose circuit is documented.
* **Space Fighter and Saturn: no sound.** No drawing or recording of their sound was found.

## Additional functionality over original hardware

* Flip Screen by menu (the board turns the picture only for player 2 of a cocktail table), pause, picture position.

## Open questions

* **Refresh rate.** The emulation uses 280 lines (56.3 Hz). The drawing gives 263 (59.95 Hz). The
  core follows the drawing. The games count frames, so they run 6% faster than in the emulation.
* **Player's shot.** The drawing gives 0.1 uF for the timing capacitor, a low 240 Hz tone. With
  0.01 uF it would be 2.4 kHz. *Shot Sound (test)* switches until a recording settles it.
* The amount of echo depends on a trimmer on the board, and is an estimate.
* The colour PROM of Saturn is marked as a bad dump, so its colours may be wrong.
* *Colour PROM Wire Mod* gives the colours of boards with a wire added at the colour PROM.

## Simulation

Needs Verilator 5. `sim/build.sh` builds `sim/obj/tb`, which runs a ROM image and writes frames,
sound and register writes, see the top of `sim/tb.cpp`. `mra/make_mra.py rom DIR OUT` makes the
images from the zips. `sim/tb_sound.cpp` plays the sound circuit alone.

## Sources and licences

* The core is GPL-2.0-or-later.
* Memory maps, protection, colours and switches: MAME `astrof.cpp`; SN76477 figures: `sn76477.cpp`
  (both BSD-3-Clause; Lee Taylor, Zsolt Vasvari).
* Picture timing and sound circuit: Gremlin's Astro Fighter owner's manual.
* `rtl/cpu6502.v`, `rtl/alu6502.v`: 6502 processor, (C) Arlet Ottens, free for any use; its interrupt
  timing is changed here, see the notes in the file.
* `sys/`: MiSTer framework.
