R = ../rtl
V = $(wildcard $(R)/cpu/*.sv) $(wildcard $(R)/*.sv)
MODE = 1
HALF = 1
OUT = obj_$(MODE)$(HALF)
$(OUT)/sim: $(V) sim.cpp pub.vlt
	verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial fast --noassert -MAKEFLAGS "OPT_FAST='-O3 -march=native' OPT_SLOW=-O1" --top nightmare_core -GMAME_MODE=$(MODE) -GHALF=$(HALF) -CFLAGS -DDIV=$$((4>>$(HALF))) -I$(R)/cpu -Wno-fatal -Wno-lint -Wno-style --Mdir $(OUT) -o sim pub.vlt $(V) sim.cpp

# the first seconds after the start
start: $(V) start_top.sv start.cpp
	verilator --cc --exe --build -j 4 -O3 --x-assign fast --x-initial fast --noassert -MAKEFLAGS "OPT_FAST='-O3 -march=native'" --top start_top -I$(R)/cpu -Wno-fatal -Wno-lint -Wno-style --Mdir obj_start -o start pub.vlt $(V) start_top.sv start.cpp
