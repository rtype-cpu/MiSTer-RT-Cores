. sim/j/lib.sh; mkdir -p sim/objvid; sed -i 's/-CFLAGS -O3/-CFLAGS "-O3 -march=haswell"/; s/--name dt7_vid/--name dt7_vid_$$/' sim/vid/run.sh; bash sim/vid/run.sh
