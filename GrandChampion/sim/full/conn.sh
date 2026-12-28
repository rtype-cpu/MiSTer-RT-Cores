#!/bin/bash
# conn.sh <files with dots>: see tb_conn.cpp. After build.sh, whose copies of the framework it takes. OBJ as there.
cd "$(dirname "$0")" || exit 1
O=${OBJ:-obj}; R=${RTL:-../..}; S=$R/sys
verilator --cc --exe --build -j 1 -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-PROCASSWIRE --x-initial 0 --top-module arcade_video -GWIDTH=256 -GDW=24 -Mdir "$O/conn" -o conn -CFLAGS -O2 \
	"$S/arcade_video.v" "$O/src/video_mixer.sv" "$O/src/sync_fix.v" "$S/video_freezer.sv" "$S/gamma_corr.sv" "$S/scandoubler.v" "$S/hq2x.sv" tb_conn.cpp > "$O/conn.log" 2>&1 || { grep -m5 Error "$O/conn.log"; exit 1; }
"$O/conn/conn" "$@"
