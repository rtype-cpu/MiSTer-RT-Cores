#!/bin/bash
# build_short.sh [older rtl folder]: the reference machine is that version, or this one with the option off
cd "$(dirname "$0")"; mkdir -p obj_short/old; O=obj_short/old; R=video; X=
if [ -n "$1" ]; then for m in video crtc tile_layer sprite_line; do sed -E 's/^(module )(video|crtc|tile_layer|sprite_line)\b/\1old_\2/; s/^\t(crtc|tile_layer|sprite_line) /\told_\1 /' "$1/$m.sv" > $O/$m.sv; done; X="$O/video.sv $O/crtc.sv $O/tile_layer.sv $O/sprite_line.sv"; grep -q "shorter," $O/video.sv || sed -i "/signed \[4:0\] hpos,/a input logic [1:0] shorter," $O/video.sv; R=old_video; fi
{ sed -n '/^module csync/,/^endmodule/p' ../sys/sys_top.v; sed -n '/^module sync_fix/,/^endmodule/p' ../sys/sys_top.v; } > $O/csync.v; S=../sys
sed "s/{R_in,G_in,B_in}),/{R,G,B}),/; s/({R_in,G_in,B_in})/({R,G,B})/" $S/video_mixer.sv > $O/video_mixer.sv
sed "s/ctr = 0;/ctr;/" $S/gamma_corr.sv > $O/gamma_corr.sv
verilator --cc --exe --build -j 4 -O3 --no-assert --x-assign 0 --x-initial 0 -Wno-lint -Wno-style -Wno-fatal -Wno-MULTIDRIVEN -Wno-PINMISSING "-DREF=$R" --Mdir obj_short --top-module short_top short_top.sv $O/{csync.v,gamma_corr.sv,video_mixer.sv} $X \
	../rtl/{video,short_line,crtc,tile_layer,sprite_line}.sv $S/{arcade_video.v,video_freezer.sv,scandoubler.v} tb_short.cpp -CFLAGS -O2 -o tb_short
