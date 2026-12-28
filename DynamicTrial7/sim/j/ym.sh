. sim/j/lib.sh; export MARCH=haswell; [ "$1" = old ] && sed -i 's/else if (cen_y1) wr_h <= 0/else if (cen_y) wr_h <= 0/' core/rtl/board.sv; grep -n "wr_h <= 0" core/rtl/board.sv
rm -f sim/objps/tb; SOUND=1 POINT=255 ONAME=objps sim/build.sh; [ -x sim/objps/tb ] || exit 1; [ "$1" = build ] && exit
export OBJ=objps; core ym_$1$3 $2 script=/w/play/one.txt n0=-1 dump=10 ylog=1 wav=1
