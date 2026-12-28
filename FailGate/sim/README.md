Simulation, needs Verilator 5, GHDL and MAME 0.276.

- `build.sh board|mame rom.bin`: the test program with the core's own rules, or with the timing and drawing order of MAME
- `mame_frames.lua` / `tb.cpp`: write pictures, memory, register writes and sound of a run with the same inputs
- `compare.py`: core with MAME rules against MAME. `check_board.py`: own rules against a separate model of the picture
