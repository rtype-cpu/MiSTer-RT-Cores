# the short checks again with the sound chips in: loading, 11 s of pause, positions of the picture, starts
. sim/j/new.sh
core load 3 slow=3 script=/w/play/none.txt n0=-1
core plain 900 script=/w/play/none.txt n0=-1 dump=10; core pause 900 script=/w/play/none.txt n0=-1 dump=10 longpause=700,11
python3 tools/samegame.py out/plain.hash out/pause.hash; cmp out/plain.mem out/pause.mem && echo "memory the same"
bash sim/vid/run.sh | tail -8
