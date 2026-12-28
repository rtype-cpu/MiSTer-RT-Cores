# gen_scripts.py <folder> [board] : input scripts for run_mame.sh and tb, and jobs.txt (name pictures script switches)
# MAME 0.276 loses about half of the interrupts, so its games are slower and it takes only about one of four coins
# (one picture long there); so 16 are put in. "board" makes scripts for the timing of the board
import random, sys
d = sys.argv[1]; bd = len(sys.argv) > 2; pre = 'b_' if bd else 'm_'; jobs = []; CL = 6 if bd else 3
def job(name, frames, ev, dsw=0x40):
    if ev is None: jobs.append(f'{pre}{name} {frames} - {dsw:02x}'); return
    ev.sort(key=lambda e: e[0]); open(f'{d}/{pre}{name}.txt', 'w').write(''.join('%d %s %d\n' % e for e in ev))
    jobs.append(f'{pre}{name} {frames} {pre}{name}.txt {dsw:02x}')
def press(ev, at, f, n, v=1): ev += [(at, f, v), (at + n, f, 0)]; return at + n
def play(ev, at, end, seed, course=0):
    r = random.Random(seed); dial = 0; n = 0
    while at < end - 200:
        for _ in range(r.randint(0, 24)):
            dial = (dial + r.choice((16, 16, 16, 240))) & 255; ev.append((at, 'Dial', dial)); at += r.choice((1, 2, 3))
        at = press(ev, at + 10, 'P1_Button_1', r.choice((2, 5, 10, 20, 40, 70, 110, 170)), 255) + r.randint(30, 260); n += 1
        if course and n % course == 0: at = press(ev, at, 'Course_Select', 40) + 60
def start(ev, coins, two=False):
    at = 200
    for c in coins:
        for k in range(1 if bd else 16): at = press(ev, at, c, CL) + (100 if bd else 11)
    at = press(ev, at + 60, '1_Player_Start', 12) + 60
    if two: at = press(ev, at, '1_Player_Start', 12) + 60
    return at
job('demo', 6000, None)
for k, (n, two, co) in enumerate((('one', 0, 0), ('one2', 0, 6), ('two', 1, 0), ('two2', 1, 5))):
    ev = []; play(ev, start(ev, ['Coin_1'] if k % 2 == 0 else ['Coin_2', 'Coin_1'], two), 6400, 11 + k, co); job(n, 6400, ev)
for s in range(16):
    ev = []; at = start(ev, ['Coin_1'], 1); play(ev, at, 1800, 50 + s); job(f'dip{s:x}0', 1800, ev, s << 4)
for slot in (1, 2):
    ev = []; at = 200
    for n in (6, 30, 120) if bd else [3] * 40: at = press(ev, at, f'Coin_{slot}', n) + (200 if bd else 14)
    job(f'coin{slot}', at + 100, ev)
ev = []; at = press(ev, 200, 'Coin_1', CL) + 20; at = press(ev, at, 'Tilt', 10) + 30; at = press(ev, at, 'Coin_1', CL) + 200
for k in range(1 if bd else 12): at = press(ev, at, 'Coin_2', CL) + (150 if bd else 14)
job('slam', at + 60, ev)
ev = [(300, 'Service_Mode', 1), (303, 'Service_Mode', 0)]; at = 420
for f in ('1_Player_Start', 'Course_Select', 'Tilt', 'P1_Button_1', 'Coin_1', 'Coin_2'): at = press(ev, at, f, 25) + 25
for k in range(1, 9): ev.append((at, 'Dial', k * 16)); at += 12
ev += [(at, 'Service_Mode', 1), (at + 3, 'Service_Mode', 0)]; job('service', at + 300, ev)
open(f'{d}/{pre}jobs.txt', 'w').write('\n'.join(jobs) + '\n')
