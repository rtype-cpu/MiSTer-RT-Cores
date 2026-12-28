#!/bin/sh
# Needs GHDL and Verilator 5. Makes sim/obj/V8, sim/obj/V3 and sim/obj/cmp
export CCACHE_DISABLE=1
cd "$(dirname "$0")" && mkdir -p obj || exit 1
(cp ../rtl/T80/*.vhd obj && cd obj && sed -i -E "s/: *(T80_MCode|T80_ALU|T80_Reg|T80)\s*$/: entity work.\1/I" T80.vhd T80s.vhd && sed -i -E "s/^\s*(alu|mcode|Regs) : entity/ i_\1 : entity/" T80.vhd && ghdl --synth --std=93 -fsynopsys -fexplicit --workdir=. --out=verilog T80_Pack.vhd T80_MCode.vhd T80_ALU.vhd T80_Reg.vhd T80.vhd T80s.vhd -e T80s) > obj/t80s.v 2> obj/ghdl.log || { tail -5 obj/ghdl.log; exit 1; }
sed -i 's/\bdo\b/q_o/g; s/_\\reg /_reg /g' obj/t80s.v
# the Z80 gets a clock of its own from tb.cpp, only when it is enabled: the same behaviour, but faster
sed -e 's/T80s #.*cpu/T80s cpu/' -e 's/\.CLK(clk), \.CEN(cen_cpu)/.CLK(clk_cpu), .CEN(1'"'b1"')/' -e 's/^\tinput *clk, .*/\tinput clk_cpu, clk,/' ../rtl/board.sv > obj/board.sv
{ echo '`verilator_config'
for v in halt c000 c001 bat_reg ball_x ball_y iorq_n m1_n mreq_n rd_n a; do echo "public_flat_rd -module \"board\" -var \"$v\""; done
echo 'public_flat_rd -module "dpram" -var "mem"'; echo lint_off; } > obj/pub.vlt
# V8 runs at the core's 8 clocks per dot, V3 at 3, V1 at 1 (no picture, enough to compare memory)
for d in ${D:-8 3 1}; do
verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -MAKEFLAGS OPT_SLOW=-O1 -Wno-fatal -Wno-lint -Wno-style --top-module board -GDIV=$d -Mdir obj/v$d -o ../V$d --x-initial 0 --x-assign fast --noassert -CFLAGS "-O3 -march=native -std=c++17 -DDIV=$d" \
	obj/pub.vlt obj/board.sv ../rtl/dpram.sv ../rtl/sound.sv ../rtl/video_timing.sv obj/t80s.v tb.cpp > obj/ver$d.log 2>&1 || { grep -E 'rror' obj/ver$d.log | head; exit 1; }
done
g++ -O2 -std=c++17 -o obj/cmp cmp.cpp && echo built
