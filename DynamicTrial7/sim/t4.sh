cd ~/dt7; export OBJ=objp255 ROM=romp.bin TMO=20000
sim/run.sh taps 780 script=/w/play/tap.txt n0=-1 dump=10 longpause=740,2 ptap=256 &
sim/run.sh lpause 900 script=/w/play/one.txt n0=-1 longpause=640,11 & wait
