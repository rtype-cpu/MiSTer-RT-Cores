R=../rtl
V=$(R)/cpu/tms9995.sv $(R)/cpu/tms9980.sv $(R)/dpram.sv $(R)/looping_main.sv $(R)/looping_video.sv $(R)/looping_sound.sv $(R)/looping_mix.sv $(R)/looping_core.sv $(R)/$(SP) $(wildcard $(R)/jt49/*.v) cop420.v
SP=cpu/tms5220.sv
MODE=1
OUT=obj_$(MODE)
$(OUT)/sim: $(V) sim.cpp $(R)/cpu/tms99_alu.svh
	verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial fast --noassert -CFLAGS "-O3 -march=native" --top looping_core -GMAME_MODE=$(MODE) -I$(R)/cpu -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --Mdir $(OUT) -o sim pub.vlt $(V) sim.cpp
cop420.v: $(R)/cpu/cop420.vhd
	mkdir -p gw; ghdl -a --std=08 -fsynopsys --workdir=gw $(R)/cpu/t400/t400_opt_pack-p.vhd $(R)/cpu/t400/t400_pack-p.vhd $(R)/cpu/t400/t400_io_pack-p.vhd $(R)/cpu/t400/t400_mnemonic_pack-p.vhd $(R)/cpu/t400/generic_ram_ena.vhd $(filter-out %-p.vhd %generic_ram_ena.vhd,$(sort $(filter-out %t400_core.vhd,$(wildcard $(R)/cpu/t400/*.vhd)))) $(R)/cpu/t400/t400_core.vhd $<
	ghdl --synth --std=08 -fsynopsys --workdir=gw --out=verilog cop420 > $@
obj_prt/tb: $(V) protection/tb.cpp
	verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial fast --noassert -CFLAGS "-O3 -march=native" --top looping_main -I$(R)/cpu -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --Mdir obj_prt -o tb protection/pub.vlt $(R)/cpu/tms9995.sv $(R)/dpram.sv $(R)/looping_main.sv cop420.v protection/tb.cpp
obj_pp/pause_pos: $(V) checks/pause_pos.cpp
	verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial fast --noassert -CFLAGS "-O3 -march=native" --top looping_core -I$(R)/cpu -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --Mdir obj_pp -o pause_pos pub.vlt $(V) checks/pause_pos.cpp
