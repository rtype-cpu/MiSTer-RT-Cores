#!/usr/bin/env python3
"""results.py <folder with the .res files of runs.sh>: one table of all comparisons with MAME."""
import glob, os, re, sys
what = {'demo': 'power-on, title and demo, no input', 'play': 'one player, random stick and fire', 'two': 'two players, cocktail table',
 'coin': 'coin slots 1 and 2 held 0.1, 0.5 and 2 s, switch wired straight', 'short': 'slots 1, 2 and both, core with its 0.1 s pulse, MAME pressed 0.1 s',
 'service': 'Service in the title and held during the game'}
tot = [0] * 3; det = []
print('%-8s %-9s %-9s %-34s %s' % ('run', 'memory', 'pictures', 'sound commands (equal, apart)', 'what'))
for f in sorted(glob.glob(sys.argv[1] + '/*.res'), key=lambda f: (os.path.basename(f)[:3] == 'pos', os.path.basename(f)[:3] == 'dip', f)):
    s = open(f).read(); n = os.path.basename(f)[:-4]
    m = re.search(r'(\d+) of (\d+) memory dumps equal, (\d+) pictures', s)
    if not m or n == 'held': continue
    a, b, p = map(int, m.groups()); tot = [tot[0] + a, tot[1] + b, tot[2] + p]
    c = re.search(r'snd\w*: first (\d+) of (\d+)/(\d+) writes equal, at most ([\d.]+) ms', s)
    t = what.get(n) or ('switch bank B = %s%s (picture position)' % (n[3], n[3]) if n[:3] == 'pos' else 'switch values, see scripts/%s.txt' % n)
    print('%-8s %-9s %-9s %-34s %s' % (n, f'{a}/{b}', f'{p}/{b}', f'{c[1]} of {c[2]}/{c[3]}, {c[4]} ms' if c else 'none', t))
    det.append(s.rstrip())
print(f'\ntotal    {tot[0]}/{tot[1]}  {tot[2]}/{tot[1]}\n\nFull output of compare_run.py\n'); print('\n'.join(det))
