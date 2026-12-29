#!/bin/sh
# From MiSTer's commands to the pins of the board, for all inputs. Needs Verilator 5, no ROMs
cd "$(dirname "$0")" || exit 1
mkdir -p gen; echo '`define BUILD_DATE "000000"' > gen/build_id.v
# the unused PS/2 part of hps_io names registers that aren't declared; Quartus takes that, Verilator doesn't
sed 's/^always@(posedge clk_sys) begin : uio_block/reg kbd_rd, kbd_we, mouse_rd, mouse_we; reg [7:0] kbd_data, mouse_data; reg [8:0] kbd_data_host, mouse_data_host;\n&/' ../sys/hps_io.sv > gen/hps_io.sv
verilator --cc --exe --build -Wno-fatal -Wno-lint -Wno-MULTIDRIVEN --x-assign 0 --x-initial 0 --top-module test_top -DMISTER_FB=1 -I.. -Igen \
	-Mdir obj_top -o tt test_top.sv ../Arcade-BirdieKing.sv gen/hps_io.sv ../rtl/controls.sv "$PWD/test_top.cpp" > obj_top.log 2>&1 || { grep -A3 Error obj_top.log | head -40; exit 1; }
obj_top/tt ../releases/*.mra
