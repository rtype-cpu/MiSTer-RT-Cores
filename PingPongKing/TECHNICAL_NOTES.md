# Ping-Pong King: technical notes

An own core for the MAME set `ppking`. 15.625 kHz, 61.04 Hz, vertical (clockwise), 2 players one after the other.

ROMs are not included. `Ping-Pong King.mra` needs `ppking.zip`.

* `rtl/ppking_board.sv` the board: two Z80, 6809, YM2203, MSM5205
* `rtl/link8741.sv` the three 8741 chips that were never read, written new from what the programs expect
* `rtl/video.sv`, `rtl/video_timing.sv` the picture
* `sim/` test bench and the comparison with MAME

Parts by others: T80 (Daniel Wallner and others), jt12 and jt49 (Jose Tejada), mc6809is (Greg Miller), MiSTer framework.
The cable to a second cabinet is not made.

GPL-3.0-or-later.
