#!/usr/bin/env python3
"""Second list of long runs: set mod kind pictures in1 inputs.   usage: writes_list.py > list2.txt
Kinds: w_... every hardware write is compared, sound board too; d_... the same without the sound board, for each switch value;
two, cocktail: pictures, for the versions that night_list.py leaves out."""
from night_list import play, G, L
L('equitess', 0, 'cocktail', 5400, 0x08, play('cocktail', 5400, 1))
for s in ('equitess', 'bullfgtrs'): L(s, G[s][0], 'two', 5400, G[s][1], play(s + '2', 5400, 1))
for s, (m, i, v) in G.items():
    L(s, m, 'w_two', 3700, 0x08 if m == 0 else i, play('cocktail' if m == 0 else s + '2', 3700, 1))
    L(s, m, 'w_play', 3700, i, play(s[:6], 3700, 0))
for s, (m, i, v) in G.items():
    for x in [i] + v if v else []: L(s, m, f'd_{x:02X}', 1700, x, play(s, 1700, 0))
